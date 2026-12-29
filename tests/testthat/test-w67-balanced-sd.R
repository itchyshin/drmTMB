# Gaussian random intercept, with one common x grid per group (#2095).
w67_data <- function(groups, truth, seed) {
  set.seed(seed)
  g <- factor(rep(seq_len(groups), each = 10L))
  x <- rep(seq(-1, 1, length.out = 10L), groups)
  u <- stats::rnorm(groups, sd = truth)
  y <- 0.5 * x + u[as.integer(g)] + stats::rnorm(length(x), sd = exp(0.3 * x))
  data.frame(y, x, g)
}

test_that("a flat variance score at zero can hide a better interior solution", {
  # The null residual sums of squares are 4, 33, 4 by x. The pooled
  # variance and the variance along the whitened group axis are both 41/12.
  x <- rep(-1:1, 4)
  g <- rep(1:4, each = 3)
  y <- c(1, .5, 1, 1, 3.5, -1, -1, -4.5, 1, -1, .5, -1)
  null <- drm_balanced_sd_ml(y, x, g, sd = 0)
  expect_equal(null$loglik, -6 * (log(2 * pi * 41 / 12) + 1))
  expect_equal(null$sigma[2], 0, tolerance = 1e-6)
  fit <- drm_balanced_sd_ml(y, x, g)
  # At scale slope log(2)/2, covariance eigenvalues after whitening
  # are 37/7 and twice 153/56. This gives a lower bound on the gain.
  gain <- 2 * log((41 / 12)^3 / ((37 / 7) * (153 / 56)^2))
  expect_gt(gain, 0)
  expect_gte(fit$loglik - null$loglik, gain - 1e-10)
  expect_gt(fit$sd, 0)
  at_fit <- drm_balanced_sd_ml(y, x, g, sd = fit$sd)
  expect_equal(at_fit$loglik, fit$loglik, tolerance = 1e-10)
})

test_that("fixed group SD selects the best of competing residual variances", {
  # Two local minima, separated by a maximum. Either end can win.
  best <- function(a) drm_balanced_sd_variance(a, .02, 2, 2, 1)
  expect_lt(best(14), .02)
  expect_gt(best(18), 2)
  for (a in c(14, 18)) {
    v <- best(a)
    expect_equal(2 / v + 2 / (1 + v) - .02 / v^2 - a / (1 + v)^2,
                 0, tolerance = 1e-8)
  }
})

test_that("the ML profile respects group ordering, units and the exact null", {
  d <- w67_data(10, .5, 1562)
  i <- sample.int(nrow(d))
  for (s in list(NULL, 0, .1)) {
    fit <- drm_balanced_sd_ml(d$y, d$x, d$g, sd = s)
    if (is.null(s)) expect_gt(fit$sd, 0) else expect_identical(fit$sd, s)
    for (scale in c(1e-40, 1e40)) {
      other <- drm_balanced_sd_ml(
        (d$y[i] + 7) * scale, d$x[i], as.character(d$g[i]),
        sd = if (!is.null(s)) s * scale
      )
      expect_equal(other$loglik + nrow(d) * log(scale), fit$loglik,
                   tolerance = 1e-10)
      expect_equal(other$sd / scale, fit$sd, tolerance = 1e-6)
      expect_equal(other$mu / scale, fit$mu + c(7, 0), tolerance = 1e-6)
      expect_equal(other$sigma - c(log(scale), 0), fit$sigma, tolerance = 1e-6)
    }
  }
})

test_that("shifting an irregular grid by a large constant preserves the profile", {
  d <- w67_data(10, .5, 129)
  x <- rep(c(1:9, 11), 10)
  ref <- drm_balanced_sd_ml(d$y, x, d$g)
  shifted <- drm_balanced_sd_ml(d$y, x + 1e15, d$g)
  expect_equal(shifted$loglik, ref$loglik, tolerance = 1e-10)
  expect_equal(shifted$sd, ref$sd, tolerance = 1e-7)
})

test_that("the balanced profile rejects unsupported or unidentified data", {
  d <- w67_data(10, .1, 17)
  for (bad in list(-1, NaN, Inf, TRUE, c(0, 1), numeric())) {
    expect_error(drm_balanced_sd_ml(d$y, d$x, d$g, sd = bad), "sd")
  }
  expect_error(drm_balanced_sd_ml(d$y, d$x, d$g[-1]), "length")
  expect_error(drm_balanced_sd_ml(d$y, d$x, replace(d$g, 1, NA)), "missing")
  expect_error(drm_balanced_sd_ml(replace(d$y, 1, Inf), d$x, d$g), "finite")
  expect_error(drm_balanced_sd_ml(d$y, d$x, rep(1, 100)), "groups")
  expect_error(drm_balanced_sd_ml(d$y[-1], d$x[-1], d$g[-1]), "grid")
  expect_error(drm_balanced_sd_ml(d$y, replace(d$x, 3, .9), d$g), "grid")
  expect_error(drm_balanced_sd_ml(d$y, rep(1, 100), d$g), "grid")
  expect_error(drm_balanced_sd_ml(1 + d$x, d$x, d$g), "residual")
})

test_that("only independently verified boundary failures can enter calibration", {
  d <- w67_data(10, 0, 202612291)
  fit <- drm_balanced_sd_ml(d$y, d$x, d$g)
  expect_identical(fit$sd, 0)
  reports <- data.frame(loglik = fit$loglik + c(-1e-9, 0, 0),
                        converged = c(FALSE, FALSE, TRUE))
  check <- function(free = reports, fixed = NULL, data = d) {
    drm_balanced_sd_refit(data$y, data$x, data$g, free,
                          sd = if (!is.null(fixed)) 0, fixed = fixed)
  }
  fixed <- data.frame(loglik = rep(fit$loglik, 2), converged = TRUE)
  result <- check(fixed = fixed)
  expect_identical(result$status, "boundary")
  expect_identical(result$sd, 0)
  expect_identical(result$lr, 0)
  expect_identical(result$free, reports)
  expect_identical(result$fixed, fixed)
  expect_true(is.na(check()$lr))
  for (bad in c(NA_real_, Inf, -Inf, fit$loglik + .01, fit$loglik - .01)) {
    changed <- reports
    changed$loglik[2] <- bad
    result <- check(changed, fixed)
    expect_identical(result$status, "unresolved")
    expect_true(is.na(result$lr) && is.na(result$sd))
  }
  fixed$converged[1] <- FALSE
  expect_identical(check(fixed = fixed)$status, "unresolved")
  fixed$converged[1] <- TRUE
  fixed$loglik[1] <- fixed$loglik[1] + 8e-7
  expect_identical(check(fixed = fixed)$status, "unresolved")
  interior <- w67_data(10, .5, 202612295)
  value <- drm_balanced_sd_ml(interior$y, interior$x, interior$g)$loglik
  reports$loglik <- value
  expect_identical(check(data = interior)$status, "unresolved")
  reports$converged[] <- TRUE
  expect_identical(check(data = interior)$status, "interior")
  expect_error(check(reports[0, ]), "report")
  expect_error(check(transform(reports, converged = 1)), "report")
  expect_error(drm_balanced_sd_refit(d$y, d$x, d$g, reports, sd = .1), "fixed")
})

test_that("TMB, direct Julia and JuliaCall reproduce the free and exact null ML fits", {
  reference <- read.csv(test_path("fixtures", "w67-balanced-sd", "reference.csv"))
  design <- expand.grid(groups = c(10, 30), truth = c(0, .1, .5))
  expect_identical(sort(unique(reference$id)), 1:7)
  for (i in 1:7) {
    d <- if (i == 7L) {
      data.frame(y = c(1, .5, 1, 1, 3.5, -1, -1, -4.5, 1, -1, .5, -1),
                 x = rep(-1:1, 4), g = rep(1:4, each = 3))
    } else {
      w67_data(design$groups[i], design$truth[i], 202612290L + i)
    }
    r <- reference[reference$id == i, ]
    expect_identical(r$engine, c("tmb", "direct", "julia"))
    free <- data.frame(loglik = r$free, converged = r$converged == "converged")
    fixed <- data.frame(loglik = r$null, converged = r$null_converged == "converged")
    fit <- drm_balanced_sd_refit(d$y, d$x, d$g, free, 0, fixed)
    expect_lt(max(abs(2 * (r$free - r$null) - fit$lr)), 1e-6)
    if (i <= 4) {
      expect_identical(r$converged, c("boundary", "not_converged", "not_converged"))
      expect_identical(fit$status, "boundary")
      expect_identical(fit$sd, 0)
    } else {
      expect_identical(fit$status, "interior")
      expect_lt(max(abs(r$estimate - fit$sd)), 1e-6)
      expect_gt(fit$lr, 0)
    }
    at_fit <- drm_balanced_sd_ml(d$y, d$x, d$g, fit$sd)
    expect_lt(max(abs(2 * (at_fit$loglik - r$free))), 1e-6)
  }
})

test_that("constrained ML agrees with dense Gaussian likelihood and nuisance scores", {
  d <- w67_data(30, .5, 2409)
  # Non-centred, irregular grid with identical values in each group.
  d$x <- (2 + d$x)^2
  dense <- function(par, sd) {
    x <- d$x[1:10]
    V <- diag(exp(2 * (par[3] + par[4] * x))) + sd^2
    U <- chol(V)
    residual <- matrix(d$y - par[1] - par[2] * d$x, nrow = 10)
    z <- backsolve(U, residual, transpose = TRUE)
    -sum(z^2) / 2 - ncol(z) * sum(log(diag(U))) - length(z) / 2 * log(2 * pi)
  }
  free <- drm_balanced_sd_ml(d$y, d$x, d$g)
  expect_lt(abs(dense(c(free$mu, free$sigma), free$sd) - free$loglik), 1e-9)
  for (s in c(0, 1e-9, .1, .5, 2)) {
    fit <- drm_balanced_sd_ml(d$y, d$x, d$g, sd = s)
    par <- c(fit$mu, fit$sigma)
    expect_lt(abs(dense(par, s) - fit$loglik), 1e-9)
    score <- apply(diag(1e-6, 4), 2, function(h) {
      (dense(par + h, s) - dense(par - h, s)) / 2e-6
    })
    expect_lt(max(abs(score)), 1e-4)
  }
})

test_that("the public native fit gives the same interior ML optimum", {
  skip_if_not_installed("drmTMB")
  d <- w67_data(30, .5, 202612296)
  native <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, engine = "tmb")
  fit <- drm_balanced_sd_ml(d$y, d$x, d$g)
  expect_identical(convergence_status(native), "converged")
  expect_lt(abs(as.numeric(logLik(native)) - fit$loglik), 1e-6)
  expect_equal(unname(native$sdpars$mu), fit$sd, tolerance = 1e-6)
  expect_equal(unname(native$coefficients$mu), fit$mu, tolerance = 1e-6)
  expect_equal(unname(native$coefficients$sigma), fit$sigma, tolerance = 1e-6)
})
