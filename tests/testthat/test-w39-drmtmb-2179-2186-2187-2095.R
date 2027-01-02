# These build inputs are present in source checkouts, but not installed packages.
w39_source <- function(...) {
  path <- test_path("..", "..", ...)
  skip_if_not(file.exists(path), "requires the package source tree")
  normalizePath(path)
}

test_that("configure only records Git state for the package checkout (#2179)", {
  skip_if_not(all(nzchar(Sys.which(c("sh", "git")))), "requires sh and git")
  scripts <- vapply(c("configure", "configure.win"), w39_source, character(1))
  root <- tempfile("unpacked package ")
  dir.create(root)
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  # Keep a calling Git hook's repository and index out of these temporary trees.
  withr::local_envvar(c(GIT_DIR = NA, GIT_WORK_TREE = NA, GIT_INDEX_FILE = NA,
                        GIT_CEILING_DIRECTORIES = dirname(normalizePath(root))))

  git <- function(..., input = NULL) {
    out <- system2("git", c("-C", shQuote(root), ...), input = input,
                   stdout = TRUE, stderr = TRUE)
    if (!is.null(attr(out, "status"))) stop(paste(out, collapse = "\n"))
    out
  }
  build <- function(path, script) {
    file.copy(scripts, path, overwrite = TRUE)
    old <- setwd(path)
    on.exit(setwd(old))
    expect_equal(system2("sh", script), 0L)
    dcf <- read.dcf("inst/build-provenance.dcf")
    expect_match(dcf[1, "BuildTimeUTC"], "^[0-9-]+T[0-9:]+Z$")
    dcf[1, ]
  }
  unpacked <- file.path(root, "drmTMB")
  dir.create(unpacked)
  check_unpacked <- function() {
    for (script in names(scripts)) {
      dcf <- build(unpacked, script)
      expect_identical(dcf[["GitSHA"]], "NA")
      expect_identical(dcf[["GitDirty"]], "NA")
      expect_match(dcf[["GitReason"]], "checkout")
    }
  }
  check_unpacked()

  # Import a synthetic empty revision without user identity, hooks or signing.
  git("init", "-q")
  git("symbolic-ref", "HEAD", "refs/heads/fixture")
  git("fast-import", "--quiet", input = c(
    "commit refs/heads/fixture", "committer Test <test@example.org> 1 +0000",
    "data 4", "test", "", "done"
  ))
  sha <- git("rev-parse", "HEAD")
  expect_match(sha, "^[a-f0-9]{40,64}$")
  expect_identical(git("-C", "drmTMB", "rev-parse", "HEAD"), sha)
  check_unpacked()

  linked <- file.path(root, "linked")
  git("worktree", "add", "-q", "--detach", shQuote(linked), "HEAD")
  expect_true(file_test("-f", file.path(linked, ".git")))
  # Only the temporary main checkout has a staged change.
  git("add", "-f", "drmTMB/configure")
  dir.create(file.path(root, ".git", "info"), showWarnings = FALSE)
  cat("\n/configure\n/configure.win\n/inst/\n",
      file = file.path(root, ".git", "info", "exclude"), append = TRUE)
  for (path in c(root, linked)) {
    for (script in names(scripts)) {
      dcf <- build(path, script)
      expect_identical(dcf[["GitSHA"]], sha)
      expect_identical(dcf[["GitDirty"]], if (path == root) "TRUE" else "FALSE")
    }
  }
})

w39_help <- function(file) {
  rd <- tools::parse_Rd(w39_source("man", file))
  text <- capture.output(tools::Rd2txt(rd, options = list(underline_titles = FALSE)))
  gsub("[[:space:]]+", " ", paste(text, collapse = " "))
}

test_that("coordinate help gives the Julia fixed range (#2187)", {
  help <- w39_help("spatial.Rd")
  expect_match(help, "DRModels[.]jl.{0,40}fixes the range at the median positive pairwise distance")
  expect_false(grepl("DRModels[.]jl.{0,40}estimates the range", help))
  article <- readLines(w39_source("vignettes", "spatial-models.Rmd"), warn = FALSE)
  expect_match(paste(article, collapse = " "),
               "DRModels[.]jl.{0,40}fixes the range at the median positive pairwise distance")
})

test_that("variance-ratio help explains optional and supplied labels (#2186)", {
  help <- w39_help("heritability.Rd")
  expect_match(help, "one structured component.{0,35}omit")
  expect_match(help, "must match the fitted label")
  expect_false(grepl("ignored .and unnecessary", help))
})

test_that("all three variance ratios validate even a single component (#2186)", {
  i <- seq_len(189)
  g <- (i - 1L) %% 9L + 1L
  h <- ((i - 1L) %/% 9L) %% 7L + 1L
  x <- sin(i * .73)
  y <- 1.2 + .47*x + .64*cos(g) + .43*sin(h) + .25*cos(i*.31) + .13*sin(i*1.13)
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = data.frame(y, x, g = factor(g)))
  expect_equal(fit$opt$convergence, 0)
  for (accessor in list(heritability, icc, repeatability)) {
    expect_equal(accessor(fit, component = "(1 | g)"), accessor(fit))
    expect_error(accessor(fit, component = "wrong"), "no structured component named")
  }
})

# #2095 uses the balanced #1562 design. Each column of Y is a group with
# the same x values. Marginal covariance is diag(sigma^2) + v * 11',
# where v is the group variance. Optimize v directly so zero is attainable.
# The determinant lemma and rank-one inverse keep bootstrap refits cheap.
w39_ml <- function(Y, X, sd = NULL) {
  G <- ncol(Y)
  objective <- function(p, gradient = FALSE) {
    v <- if (is.null(sd)) p[5] else sd^2
    log_sigma <- drop(X %*% p[3:4])
    w <- exp(-2 * log_sigma)
    r <- Y - drop(X %*% p[1:2])
    denom <- 1 + v * sum(w)
    s <- colSums(w * r) / denom
    z <- w * (r - rep(v * s, each = nrow(Y))) # inverse covariance times r
    if (gradient) {
      return(c(-crossprod(X, rowSums(z)),
               crossprod(X, G * (1 - v * w / denom) - rowSums(z^2) / w),
               if (is.null(sd)) (G * sum(w) / denom - sum(s^2)) / 2))
    }
    (length(Y) * log(2 * pi) + G * (2 * sum(log_sigma) + log(denom)) +
       sum(r * z)) / 2
  }
  fit <- optim(c(0, 0, 0, 0, if (is.null(sd)) 0.01), objective,
               gr = function(p) objective(p, TRUE), method = "L-BFGS-B",
               lower = c(rep(-Inf, 4), if (is.null(sd)) 0),
               control = list(factr = 1e4))
  if (fit$convergence != 0 || !is.finite(fit$value)) stop(fit$message)
  # L-BFGS-B can return a variance a few ulps below its lower bound.
  if (is.null(sd) && fit$par[5] < -1e-12) stop("negative fitted variance")
  list(nll = fit$value, mu = drop(X %*% fit$par[1:2]),
       sigma = exp(drop(X %*% fit$par[3:4])),
       sd = if (is.null(sd)) sqrt(max(0, fit$par[5])) else sd)
}

# Independently refit all nuisance parameters with dense covariance blocks.
w39_dense <- function(Y, X, sd) {
  nll <- function(p) {
    L <- t(chol(diag(exp(2 * drop(X %*% p[3:4]))) + sd^2))
    z <- forwardsolve(L, Y - drop(X %*% p[1:2]))
    length(Y) / 2 * log(2 * pi) + ncol(Y) * sum(log(diag(L))) + sum(z^2) / 2
  }
  fit <- optim(numeric(4), nll, method = "BFGS",
               control = list(reltol = 1e-12, ndeps = rep(1e-5, 4)))
  expect_equal(fit$convergence, 0)
  fit$value
}

w39_lr <- function(null, free) {
  lr <- 2 * (null$nll - free$nll)
  # Treat roundoff at the optimum as a tie. A better constrained fit is a failure.
  if (lr < -1e-7) stop("constrained fit improves on unrestricted ML")
  if (lr < 1e-7) 0 else lr
}

w39_tail <- function(observed, draws, alpha = 0.05) {
  # Bound the plus-one p-value by putting all failed pairs in either tail.
  failed <- sum(!is.finite(draws))
  hits <- sum(draws[is.finite(draws)] >= observed)
  bounds <- (1 + hits + c(0, failed)) / (1 + length(draws))
  keep <- if (bounds[1] > alpha) TRUE else if (bounds[2] <= alpha) FALSE else NA
  list(bounds = bounds, failed = failed, keep = keep)
}

test_that("calibration counts ties, bounds failures and detects invalid LR (#2095)", {
  expect_equal(w39_tail(1, c(0, 1, 2))$bounds, c(.75, .75))
  uncertain <- w39_tail(1, c(rep(0, 18), NA_real_))
  expect_equal(uncertain$bounds, c(.05, .10))
  expect_true(is.na(uncertain$keep))
  expect_false(w39_tail(1, rep(0, 19))$keep)
  expect_error(w39_lr(list(nll = 1), list(nll = 2)), "improves")
})

test_that("four response-scale group SD intervals near zero (#2095)", {
  withr::local_seed(20261227)
  G <- 10L
  x <- seq(-1, 1, length.out = 10)
  X <- cbind(1, x)
  g <- factor(rep(seq_len(G), each = length(x)))
  y <- .5 * x + rnorm(G, sd = .1)[g] + rnorm(length(g), sd = exp(.3 * x))
  Y <- matrix(y, ncol = G)
  dat <- data.frame(y, x = rep(x, G), g)
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = dat, REML = FALSE)
  zero <- drmTMB(bf(y ~ x, sigma ~ x), data = dat, REML = FALSE)
  expect_equal(fit$opt$convergence, 0)
  expect_equal(zero$opt$convergence, 0)
  expect_true(fit$sdr$pdHess)
  estimate <- unname(fit$sdpars$mu["(1 | g)"])
  free <- w39_ml(Y, X)
  expect_lt(abs(free$nll + as.numeric(logLik(fit))), 1e-6)
  expect_lt(abs(free$sd - estimate), 1e-5)
  expect_lt(w39_lr(w39_ml(Y, X, estimate), free), 1e-7)

  target <- "sd:mu:(1 | g)"
  expect_warning(wald <- confint(fit, parm = target, method = "wald"), "boundary")
  expect_warning(profile <- confint(fit, parm = target, method = "profile"), "boundary")
  expect_identical(wald$conf.status, "wald_at_boundary")
  expect_true(profile$profile.boundary)
  expect_identical(profile$conf.status, "profile")
  expect_equal(profile$lower, 0)
  expect_equal(c(wald$scale, profile$scale), rep("response", 2))
  se <- sqrt(fit$sdr$cov.fixed["log_sd_mu", "log_sd_mu"])
  expect_equal(c(wald$lower, wald$upper), estimate * exp(c(-1, 1) * qnorm(.975) * se))

  # The ordinary two-sided profile uses the chi-squared(1) reference.
  grid <- sort(c(seq(0, .6, .1), .8, estimate))
  nulls <- lapply(grid, function(d) w39_ml(Y, X, d))
  lr <- vapply(nulls, w39_lr, numeric(1), free = free)
  dense <- vapply(grid, function(d) w39_dense(Y, X, d), numeric(1))
  expect_lt(max(abs(dense - free$nll - lr / 2)), 1e-6)
  # Profile the actual TMB objective as well. At zero remove the random
  # effect exactly, since a finite log-SD cannot represent zero.
  tmb_nll <- vapply(grid, function(d) {
    if (d == 0) return(-as.numeric(logLik(zero)))
    par <- fit$opt$par
    fixed <- names(par) == "log_sd_mu"
    par[fixed] <- log(d)
    at <- function(p) replace(par, !fixed, p)
    refit <- optim(par[!fixed], function(p) fit$obj$fn(at(p)),
                   function(p) fit$obj$gr(at(p))[!fixed], method = "L-BFGS-B",
                   control = list(factr = 1e4))
    expect_equal(refit$convergence, 0)
    refit$value
  }, numeric(1))
  expect_lt(max(abs(tmb_nll - dense)), 1e-6)
  expect_lt(abs(2 * (tmb_nll[grid == estimate] + as.numeric(logLik(fit)))), 1e-7)
  expect_identical(lr <= qchisq(.95, 1), grid <= profile$upper)
  expect_lt(abs(w39_lr(w39_ml(Y, X, profile$upper), free) - qchisq(.95, 1)), 1e-3)

  # A small, paired smoke test, with no claim about coverage. Reuse standard
  # normals across candidates, changing the fitted mean and both scales.
  B <- 39L
  draws <- lapply(seq_len(B), function(i) {
    list(u = rep(rnorm(G), each = length(x)), e = matrix(rnorm(length(Y)), ncol = G))
  })
  simulate_y <- function(model, z) model$mu + model$sd * z$u + model$sigma * z$e
  boot_sd <- vapply(draws, function(z) w39_ml(simulate_y(free, z), X)$sd, numeric(1))
  percentile <- unname(quantile(boot_sd, c(.025, .975)))
  expect_equal(percentile[1], 0)
  expect_gt(percentile[2], estimate)

  # Invert tests point by point. Keep holes and unresolved points (NA)
  # visible instead of taking the range of all accepted candidates.
  calibrated <- vapply(seq_along(grid), function(j) {
    pairs <- lapply(draws, function(z) {
      sample_y <- simulate_y(nulls[[j]], z)
      tryCatch(w39_lr(w39_ml(sample_y, X, grid[j]), w39_ml(sample_y, X)),
               error = conditionMessage)
    })
    failed <- vapply(pairs, is.character, logical(1))
    messages <- paste(unique(unlist(pairs[failed])), collapse = ", ")
    pairs[failed] <- list(NA_real_)
    stats <- unlist(pairs)
    tail <- w39_tail(lr[j], stats)
    expect_equal(tail$failed, 0, info = paste("candidate SD", grid[j], messages))
    tail$keep
  }, logical(1))
  included <- cbind(wald = grid >= wald$lower & grid <= wald$upper,
                    profile = grid <= profile$upper,
                    percentile = grid >= percentile[1] & grid <= percentile[2],
                    calibrated = calibrated)
  expect_false(anyNA(included))
  expect_true(all(included[grid == estimate, ]))
  expect_identical(unname(included[1, ]), c(FALSE, TRUE, TRUE, TRUE))
  expect_false(calibrated[length(grid)])
  expect_true(all(is.finite(c(wald$lower, wald$upper, profile$upper, boot_sd))))
  expect_true(all(boot_sd >= 0))
})
