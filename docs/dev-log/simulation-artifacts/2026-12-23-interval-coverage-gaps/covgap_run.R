# Interval-coverage gaps runner. Usage: Rscript covgap_run.R <cell_id> <rep_from> <rep_to> <outdir>
# Plan: docs/dev-log/2026-12-23-interval-coverage-gaps-campaign-plan.md
suppressMessages(library(drmTMB))
MASTER <- 20261223L
BOOT_R <- 199L

cells <- rbind(
  expand.grid(gap = "A", family = c("gaussian", "gamma", "lognormal", "beta"),
              n = c(30L, 50L, 100L, 200L), G = NA_integer_, sd_g = NA_real_,
              stringsAsFactors = FALSE),
  {
    b <- expand.grid(gap = "B", family = "gaussian", G = c(5L, 10L, 20L, 40L),
                     n_per = c(5L, 10L), sd_g = c(0.25, 0.5), stringsAsFactors = FALSE)
    b$n <- b$G * b$n_per
    b[, c("gap", "family", "n", "G", "sd_g")]
  },
  data.frame(gap = "C", family = "gaussian", n = c(100L, 50L, 125L, 250L),
             G = c(NA, 10L, 25L, 50L), sd_g = c(NA, 0.5, 0.5, 0.5),
             stringsAsFactors = FALSE)
)
cells$cell_id <- seq_len(nrow(cells))

simulate_cell <- function(cl) {
  n <- cl$n
  x <- rnorm(n); z <- rnorm(n)
  g <- NULL; u <- 0
  if (!is.na(cl$G)) {
    g <- factor(rep(seq_len(cl$G), length.out = n))
    u <- rnorm(cl$G, 0, cl$sd_g)[g]
  }
  truth <- if (cl$family == "beta") {
    c(mu0 = 0.2, mu1 = 0.5, s0 = -1.0, s1 = 0.3)
  } else {
    c(mu0 = 1.0, mu1 = 0.5, s0 = -0.5, s1 = 0.4)
  }
  if (cl$gap == "C") truth[c("s0", "s1")] <- c(-0.4, 0)
  eta <- truth[["mu0"]] + truth[["mu1"]] * x + u
  sg <- exp(truth[["s0"]] + truth[["s1"]] * z)
  y <- switch(cl$family,
    gaussian = rnorm(n, eta, sg),
    lognormal = exp(rnorm(n, eta, sg)),
    gamma = rgamma(n, shape = 1 / sg^2, scale = exp(eta) * sg^2),
    beta = {
      mu <- plogis(eta); phi <- 1 / sg^2
      pmin(pmax(rbeta(n, mu * phi, (1 - mu) * phi), 1e-10), 1 - 1e-10)
    })
  d <- data.frame(y = y, x = x, z = z)
  if (!is.null(g)) d$g <- g
  list(data = d, truth = truth)
}

family_object <- function(f) {
  switch(f, gaussian = gaussian(), lognormal = lognormal(),
         gamma = Gamma(link = "log"), beta = beta_family())
}

model_formula <- function(cl) {
  if (cl$gap == "A") return(bf(y ~ x, sigma ~ z))
  if (cl$gap == "B") return(bf(y ~ x + (1 | g), sigma ~ z))
  if (is.na(cl$G)) bf(y ~ x, sigma ~ 1) else bf(y ~ x + (1 | g), sigma ~ 1)
}

targets_for <- function(cl, truth) {
  t <- c("fixef:mu:(Intercept)" = truth[["mu0"]], "fixef:mu:x" = truth[["mu1"]],
         "fixef:sigma:(Intercept)" = truth[["s0"]])
  if (cl$gap != "C") t <- c(t, "fixef:sigma:z" = truth[["s1"]])
  if (!is.na(cl$sd_g)) t <- c(t, "sd:mu:(1 | g)" = cl$sd_g)
  t
}

# One row per target for one arm; a failed call gives NA bounds, never a dropped row.
rows_for <- function(arm, truth, expr) {
  secs <- system.time(res <- tryCatch(withCallingHandlers(expr,
    warning = function(w) invokeRestart("muffleWarning")),
    error = function(e) e))[["elapsed"]]
  out <- data.frame(arm = arm, parm = names(truth), truth = unname(truth),
                    lower = NA_real_, upper = NA_real_, status = NA_character_,
                    error = NA_character_, secs = secs, stringsAsFactors = FALSE)
  if (inherits(res, "error")) {
    out$error <- conditionMessage(res)
  } else {
    i <- match(out$parm, res$parm)
    out$lower <- res$lower[i]; out$upper <- res$upper[i]
    if (!is.null(res$conf.status)) out$status <- res$conf.status[i]
  }
  out
}

one_rep <- function(cl, rep) {
  seed <- MASTER + cl$cell_id * 100000L + rep
  set.seed(seed)
  sim <- simulate_cell(cl)
  truth <- targets_for(cl, sim$truth)
  parms <- names(truth)
  estimators <- "ML"
  if (cl$family == "gaussian" && cl$gap != "C") estimators <- c("ML", "REML")
  out <- list()
  for (est in estimators) {
    # REML integrates out mu, so mu coefficients have no interval (plan amendment 1).
    truth <- targets_for(cl, sim$truth)
    if (est == "REML") truth <- truth[!startsWith(names(truth), "fixef:mu:")]
    parms <- names(truth)
    fit <- tryCatch(suppressWarnings(drmTMB(model_formula(cl), family = family_object(cl$family),
                                            data = sim$data, REML = est == "REML")),
                    error = function(e) e)
    if (inherits(fit, "error")) {
      r <- rows_for(paste0(est, "_wald"), truth, stop(fit))
      arms <- if (cl$gap == "C") c("ML_boot_percentile", "ML_boot_basic") else paste0(est, "_profile")
      rr <- do.call(rbind, c(list(r), lapply(arms, function(a) { r$arm <- a; r })))
      out <- c(out, list(cbind(rr, converged = FALSE)))
      next
    }
    conv <- isTRUE(fit$opt$convergence == 0)
    got <- list(rows_for(paste0(est, "_wald"), truth, confint(fit, parm = parms)))
    if (cl$gap != "C") {
      # One parm per call so one failed profile does not erase the others.
      got <- c(got, lapply(seq_along(parms), function(k) {
        rows_for(paste0(est, "_profile"), truth[k],
                 confint(fit, parm = parms[k], method = "profile"))
      }))
    } else {
      boot <- NULL
      pct <- rows_for("ML_boot_percentile", truth, {
        boot <- confint(fit, parm = parms, method = "bootstrap", R = BOOT_R, seed = seed + 1000000000L)
        boot
      })
      basic <- rows_for("ML_boot_basic", truth, {
        dr <- attr(boot, "bootstrap.diagnostics")
        tg <- drmTMB:::drm_profile_targets(fit)
        do.call(rbind, lapply(parms, function(p) {
          d <- dr[dr$parm == p & dr$draw_used, , drop = FALSE]
          q <- drmTMB:::bootstrap_basic_interval(d, tg[tg$parm == p, , drop = FALSE], c(0.025, 0.975))
          data.frame(parm = p, lower = q[[1]], upper = q[[2]], conf.status = paste0("n_ok=", nrow(d)))
        }))
      })
      got <- c(got, list(pct, basic))
    }
    out <- c(out, list(cbind(do.call(rbind, got), converged = conv)))
  }
  cbind(cell_id = cl$cell_id, gap = cl$gap, family = cl$family, n = cl$n, G = cl$G,
        sd_g = cl$sd_g, rep = rep, seed = seed, do.call(rbind, out))
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 4L) {
  cl <- cells[cells$cell_id == as.integer(args[1]), ]
  reps <- seq.int(as.integer(args[2]), as.integer(args[3]))
  dir.create(args[4], showWarnings = FALSE, recursive = TRUE)
  res <- do.call(rbind, lapply(reps, function(r) one_rep(cl, r)))
  out_file <- file.path(args[4], sprintf("cell%03d_%05d-%05d.rds", cl$cell_id, min(reps), max(reps)))
  # Write under a temporary name, check it reads back, then rename: a half-written file must not look done.
  tmp <- paste0(out_file, ".tmp")
  saveRDS(res, tmp)
  stopifnot(identical(dim(readRDS(tmp)), dim(res)))
  if (!file.rename(tmp, out_file)) stop("could not rename ", tmp)
  cat("done", nrow(res), "rows\n")
}
