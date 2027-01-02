# FX3b: shared three-valued convergence_status; is_converged := status ==
# "converged". Red-proof: on the pin / FX3 head, a boundary RE-SD fit still
# returned is_converged() TRUE. After this change it is FALSE, while
# convergence_status() is "boundary". Print, summary, and check_drm show the
# status.

test_that("is_converged is TRUE only when status is converged (FX3b red-proof)", {
  set.seed(20261016)
  dat <- data.frame(y = rnorm(40, sd = 0.5), x = rnorm(40))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
  expect_identical(convergence_status(fit), "converged")
  expect_true(is_converged(fit))
  expect_true(converged(fit))

  printed <- paste(utils::capture.output(print(fit), type = "message"), collapse = "\n")
  expect_match(printed, "convergence_status: converged", fixed = TRUE)

  sm <- summary(fit)
  expect_identical(sm$convergence_status, "converged")
  sm_printed <- paste(utils::capture.output(print(sm), type = "message"), collapse = "\n")
  expect_match(sm_printed, "convergence_status: converged", fixed = TRUE)

  chk <- check_drm(fit)
  expect_identical(chk$value[chk$check == "convergence_status"], "converged")
  expect_identical(chk$status[chk$check == "convergence_status"], "ok")

  # On FX3 / the pin, a boundary RE-SD still returned is_converged() TRUE.
  # Mutate a clearly interior random intercept rather than relying on n=40
  # with tiny groups, which can already sit below 1e-4.
  set.seed(20261016)
  g <- factor(rep(seq_len(8), each = 25))
  u <- rnorm(nlevels(g), sd = 0.8)
  re_dat <- data.frame(
    y = rnorm(length(g), sd = 0.4) + u[g],
    x = rnorm(length(g)),
    g = g
  )
  re_fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = re_dat)
  expect_identical(convergence_status(re_fit), "converged")
  expect_true(is_converged(re_fit))
  boundary <- re_fit
  stopifnot(length(boundary$sdpars$mu) >= 1L)
  boundary$sdpars$mu[[1L]] <- 1e-8
  expect_identical(convergence_status(boundary), "boundary")
  expect_false(is_converged(boundary))
  expect_false(converged(boundary))
  chk_b <- check_drm(boundary)
  expect_identical(chk_b$value[chk_b$check == "convergence_status"], "boundary")
  expect_identical(chk_b$status[chk_b$check == "convergence_status"], "warning")
})

test_that("twin inflated-SE and rank predicates match the documented constants", {
  expect_identical(drmTMB:::drm_twin_rank_tol, 1e-8)
  expect_identical(drmTMB:::drm_twin_inflated_se_floor, 50)
  expect_identical(drmTMB:::drm_twin_inflated_se_ratio, 1000)
  expect_identical(drmTMB:::drm_twin_re_sd_boundary, 1e-4)
  expect_identical(drmTMB:::drm_twin_rho12_boundary, 0.98)
  expect_identical(drmTMB:::drm_twin_sentinel_loglik, -1e15)
  expect_identical(drmTMB:::drm_twin_relative_gradient_tolerance, 1e-4)

  expect_false(drmTMB:::drm_twin_inflated_se_is_true(c(0.1, 0.2, 0.15)))
  # SE >= 50 and >= 1000 x median of the sub-50 reference.
  expect_true(drmTMB:::drm_twin_inflated_se_is_true(c(0.1, 0.2, 500)))
  # min-SE fallback when every SE is >= 50: ratio against min(SE).
  expect_false(drmTMB:::drm_twin_inflated_se_is_true(c(80, 90, 100)))
  expect_true(drmTMB:::drm_twin_inflated_se_is_true(c(80, 90, 8e5)))
})

test_that("optimizer failure and skipped SEs keep the documented status", {
  dat <- data.frame(y = c(-0.2, 0.1, 0.4, 0.7, 1.0, 1.2), x = c(-1, -0.5, 0, 0.5, 1, 1.5))
  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1),
    family = gaussian(),
    data = dat,
    control = drm_control(optimizer = list(eval.max = 100, iter.max = 100))
  )
  failed <- fit
  failed$opt$convergence <- 1L
  expect_identical(convergence_status(failed), "not_converged")
  expect_false(is_converged(failed))
  chk <- check_drm(failed)
  expect_identical(chk$value[chk$check == "convergence_status"], "not_converged")
  expect_identical(chk$status[chk$check == "convergence_status"], "warning")

  se_skipped <- fit
  se_skipped$sdr <- NULL
  se_skipped$uncertainty <- list(
    status = "skipped",
    message = "TMB::sdreport() was skipped."
  )
  expect_identical(convergence_status(se_skipped), "converged")
  expect_true(is_converged(se_skipped))
  expect_false(is_converged(se_skipped, include_hessian = TRUE))
})

# Converged rule (SHINICHI-1753-1118): not_converged is split from degenerate,
# boundary is tested before the Hessian, cut-offs are unit-free, and Heywood
# folds into boundary with boundary_params (name, kind).
test_that("convergence_info reports the full field set", {
  set.seed(20261118)
  dat <- data.frame(y = rnorm(60), x = rnorm(60))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
  info <- convergence_info(fit)
  expect_named(
    info,
    c(
      "converged", "convergence_status", "boundary_params", "pd_hessian",
      "max_gradient", "optimizer_code",
      "optimizer_message"
    )
  )
  expect_true(info$converged)
  expect_identical(info$convergence_status, "converged")
  expect_identical(names(info$boundary_params), c("name", "kind"))
  expect_equal(nrow(info$boundary_params), 0L)
  expect_true(info$pd_hessian)
  expect_identical(info$optimizer_code, 0L)
  sm <- summary(fit)
  expect_true(sm$converged)
  expect_identical(sm$pd_hessian, TRUE)
  expect_error(convergence_info(1), "native")
})

test_that("boundary is tested before the Hessian and never reads degenerate", {
  set.seed(20261016)
  g <- factor(rep(seq_len(8), each = 25))
  u <- rnorm(nlevels(g), sd = 0.8)
  re_dat <- data.frame(
    y = rnorm(length(g), sd = 0.4) + u[g],
    x = rnorm(length(g)),
    g = g
  )
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = re_dat)
  broken <- fit
  broken$sdpars$mu[[1L]] <- 1e-8
  broken$sdr$pdHess <- FALSE
  expect_identical(convergence_status(broken), "boundary")
  bp <- convergence_info(broken)$boundary_params
  expect_identical(bp$kind, "re_sd")
  expect_identical(bp$name, "(1 | g)")
  expect_false(convergence_info(broken)$pd_hessian)
  # Without a boundary the same non-PD Hessian is degenerate.
  nonpd <- fit
  nonpd$sdr$pdHess <- FALSE
  expect_identical(convergence_status(nonpd), "degenerate")
  # A failed optimiser outranks a boundary.
  failed <- broken
  failed$opt$convergence <- 1L
  expect_identical(convergence_status(failed), "not_converged")
})

test_that("boundary cut-off is unit-free in y", {
  set.seed(20261016)
  g <- factor(rep(seq_len(8), each = 25))
  u <- rnorm(nlevels(g), sd = 0.8)
  re_dat <- data.frame(
    y = rnorm(length(g), sd = 0.4) + u[g],
    x = rnorm(length(g)),
    g = g
  )
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = re_dat)
  expect_identical(convergence_status(fit), "converged")
  # Rescale y and the SD together: the ratio, hence the status, is unchanged.
  scaled <- fit
  k <- 1e-6
  scaled$model$y <- fit$model$y * k
  scaled$sdpars$mu <- fit$sdpars$mu * k
  # The mu coefficient SEs carry the units of y too (inflated-SE rule is
  # unit-free): rescale the mu rows and columns of the covariance with y.
  mu_idx <- which(names(fit$opt$par) == "beta_mu")
  scale_vec <- rep(1, nrow(fit$sdr$cov.fixed))
  scale_vec[mu_idx] <- k
  scaled$sdr$cov.fixed <- fit$sdr$cov.fixed * tcrossprod(scale_vec)
  expect_identical(convergence_status(scaled), "converged")
  chk <- check_drm(scaled)
  expect_identical(
    chk$status[chk$check == "random_effect_sd_boundary"],
    "ok"
  )
  # A genuinely tiny SD relative to the response SD is still a boundary.
  tiny <- fit
  tiny$sdpars$mu[[1L]] <- 1e-6 * stats::sd(fit$model$y)
  expect_identical(convergence_status(tiny), "boundary")
})

test_that("rho12 near +/-1 is a boundary kind with its name", {
  rho_kind <- drmTMB:::drm_boundary_params_from_values(
    re_sd_values = numeric(),
    rho12_values = c(rho12 = 0.995)
  )
  expect_identical(rho_kind$kind, "rho12")
  expect_identical(rho_kind$name, "rho12")
})

test_that("inflated-SE rule is unit-free: y, 1000 y and 1e-6 y agree", {
  expect_false(drmTMB:::drm_twin_inflated_se_is_true(c(152, 0.09), c(1000, 1)))
  expect_true(drmTMB:::drm_twin_inflated_se_is_true(c(8e5, 0.09), c(1000, 1)))

  set.seed(20261119)
  n <- 80
  x <- stats::rnorm(n)
  dat <- data.frame(y0 = stats::rnorm(n) + x, x = x)
  dat$x2 <- x + 1e-4 * stats::rnorm(n)
  dat$x3 <- x
  status <- function(formula, s) {
    dat$y <- dat$y0 * s
    fit <- suppressWarnings(drmTMB(bf(formula, sigma ~ 1), data = dat))
    convergence_status(fit)
  }
  scales <- c(1, 1e3, 1e-6)
  good <- vapply(scales, function(s) status(y ~ x, s), character(1))
  expect_identical(good, rep("converged", 3L))
  # A rank-exact alias is caught by the rank screen at every scale.
  aliased <- vapply(scales, function(s) status(y ~ x + x3, s), character(1))
  expect_identical(aliased, rep("degenerate", 3L))

  # Near-collinear x2 passes the rank screen, so only the inflated-SE rule can
  # flag it. Refitting it at y * 1e-6 can make nlminb report failure first
  # (#2021), so fit once and rescale the stored fit with y instead.
  dat$y <- dat$y0
  fit <- suppressWarnings(drmTMB(bf(y ~ x + x2, sigma ~ 1), data = dat))
  expect_false(drmTMB:::drm_fixed_effect_rank_deficient(fit))
  expect_true(drmTMB:::drm_standard_errors_pathological(fit))
  expect_identical(convergence_status(fit), "degenerate")
  mu_idx <- which(names(fit$opt$par) == "beta_mu")
  for (k in c(1e3, 1e-6)) {
    scaled <- fit
    scaled$model$y <- fit$model$y * k
    scale_vec <- rep(1, nrow(fit$sdr$cov.fixed))
    scale_vec[mu_idx] <- k
    scaled$sdr$cov.fixed <- fit$sdr$cov.fixed * tcrossprod(scale_vec)
    expect_true(
      drmTMB:::drm_standard_errors_pathological(scaled),
      info = paste("k =", k)
    )
  }
})

test_that("RE-SD / SE reference scale is sd(y) for response-scale families and 1 otherwise (SHINICHI-0724-1120)", {
  set.seed(20261120)
  y <- stats::rnorm(30, sd = 7)
  mock <- function(type, link = "identity") {
    list(
      model = list(model_type = type, y = y, y1 = y, y2 = y),
      family = list(link = link, links = list(mu = link, mu1 = link, mu2 = link))
    )
  }
  scale_of <- function(type, dpar = "mu") {
    drmTMB:::drm_re_sd_reference_scale(mock(type), dpar)
  }
  for (type in c("gaussian", "student", "skew_normal")) {
    expect_equal(scale_of(type), stats::sd(y), info = type)
  }
  for (type in c("biv_gaussian", "biv_student")) {
    expect_equal(scale_of(type, "mu1"), stats::sd(y), info = type)
    expect_equal(scale_of(type, "mu2"), stats::sd(y), info = type)
  }
  for (type in c("lognormal", "cumulative_logit")) {
    expect_identical(scale_of(type), 1, info = type)
  }
  expect_identical(scale_of("biv_lognormal", "mu1"), 1)
  expect_identical(scale_of("biv_lognormal", "mu2"), 1)
  # SE reference scales follow the same rule.
  expect_identical(
    drmTMB:::drm_se_reference_scales(mock("lognormal"), c("mu:(Intercept)", "sigma:x")),
    c(1, 1)
  )
  expect_equal(
    drmTMB:::drm_se_reference_scales(mock("gaussian"), c("mu:(Intercept)", "sigma:x")),
    c(stats::sd(y), 1)
  )
})

test_that("a lognormal fit with a large-variance response is not scaled by sd(y)", {
  set.seed(20261120)
  dat <- data.frame(x = stats::rnorm(60))
  dat$y <- exp(2 + 0.5 * dat$x + stats::rnorm(60, sd = 0.4))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = lognormal(), data = dat)
  expect_gt(stats::sd(fit$model$y), 1)
  expect_identical(drmTMB:::drm_re_sd_reference_scale(fit, "mu"), 1)
  expect_identical(convergence_status(fit), "converged")
})

test_that("gradient is tested before boundary; non-finite gradient is not_converged", {
  set.seed(20261120)
  dat <- data.frame(y = stats::rnorm(40), x = stats::rnorm(40))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
  expect_identical(convergence_status(fit), "converged")
  bad <- fit
  bad$gradient[1L] <- NA_real_
  expect_identical(convergence_status(bad), "not_converged")
  expect_identical(convergence_info(bad)$max_gradient, Inf)
  # A fit that is both boundary and off-stationary reports not_converged.
  both <- fit
  both$sdpars$mu <- c(`mu:sd1` = 1e-8)
  both$gradient <- both$gradient + 1
  expect_identical(convergence_status(both), "not_converged")
  # The Newton step in SE units is the reported max_gradient, finite here.
  expect_true(is.finite(convergence_info(fit)$max_gradient))
})

test_that("cars response scaled by 1e4 is not_converged when the gradient is large (#1452)", {
  set.seed(20261003)
  fml <- bf(dist ~ speed, sigma ~ speed)
  d2 <- cars
  d2$dist <- cars$dist * 1e4
  # User start values keep the fit on the original response scale (no internal
  # rescaling, #1751), where the optimizer stops with a large gradient.
  expect_warning(
    fit <- drmTMB(
      fml,
      family = gaussian(),
      data = d2,
      control = drm_control(
        logsigma_clamp = c(-30, 30),
        start = list("fixef:sigma:speed" = 0)
      )
    ),
    class = "drmTMB_gradient_not_small_warning"
  )
  expect_null(fit$model$rescale_y)
  expect_identical(fit$opt$convergence, 0L)
  expect_identical(convergence_status(fit), "not_converged")
  expect_false(is_converged(fit))
  expect_gt(convergence_info(fit)$max_gradient, 1e-3)
})

test_that("cars response scaled by 1e4 converges on the default path (#1751)", {
  d2 <- cars
  d2$dist <- cars$dist * 1e4
  fml <- bf(dist ~ speed, sigma ~ speed)
  control <- drm_control(logsigma_clamp = c(-30, 30))
  ref <- drmTMB(fml, family = gaussian(), data = cars, control = control)
  fit <- drmTMB(fml, family = gaussian(), data = d2, control = control)
  expect_false(is.null(fit$model$rescale_y))
  expect_identical(convergence_status(fit), "converged")
  expect_lt(convergence_info(fit)$max_gradient, 1e-3)
  expect_equal(
    unname(fit$coefficients$mu / 1e4), unname(ref$coefficients$mu),
    tolerance = 1e-5
  )
  expect_equal(
    unname(fit$coefficients$sigma - c(log(1e4), 0)),
    unname(ref$coefficients$sigma),
    tolerance = 1e-5
  )
})

# D4 (17 Dec 2026): the SD-prior score gate uses the scale-relative rule.
# The absolute max|g| > 1e-6 cutoff and that rule disagree in both directions.
test_that("SD-prior score uses the scale-relative rule where it disagrees with absolute 1e-6", {
  check <- drmTMB:::drm_sd_prior_check_score
  relative <- drmTMB:::drm_convergence_relative_gradient
  expect_identical(drmTMB:::drm_twin_relative_gradient_tolerance, 1e-4)

  # max|g| = 1e-5, |theta_i| <= 1, |objective| = 100.
  # Absolute 1e-6 rejects; relative gradient is 1e-7 and passes.
  pass <- list(
    par = c(beta_mu = 0.4, log_sd_mu = -0.2),
    objective = 100,
    convergence = 0L,
    message = "relative convergence (4)"
  )
  g_pass <- c(1e-5, -1e-5)
  expect_true(max(abs(g_pass)) > 1e-6)
  expect_equal(relative(g_pass, pass$par, pass$objective), 1e-7)
  expect_lte(relative(g_pass, pass$par, pass$objective), 1e-4)
  passed <- check(pass, g_pass)
  expect_identical(passed$convergence, 0L)
  expect_identical(passed$message, pass$message)

  # The cut is strict: relative gradient == 1e-4 stays successful.
  edge <- list(
    par = c(beta_mu = 0, log_sd_mu = 0),
    objective = 1,
    convergence = 0L,
    message = "relative convergence (4)"
  )
  g_edge <- c(1e-4, 0)
  expect_equal(relative(g_edge, edge$par, edge$objective), 1e-4)
  expect_identical(check(edge, g_edge)$convergence, 0L)

  # |theta| = 200 scales a 1e-6 component to relative gradient 2e-4.
  # Absolute 1e-6 would accept this score; the shared rule rejects it.
  scaled <- list(
    par = c(beta_mu = 200, log_sd_mu = 0),
    objective = 1,
    convergence = 0L,
    message = "relative convergence (4)"
  )
  g_scaled <- c(1e-6, 0)
  expect_false(max(abs(g_scaled)) > 1e-6)
  expect_equal(relative(g_scaled, scaled$par, scaled$objective), 2e-4)
  expect_gt(relative(g_scaled, scaled$par, scaled$objective), 1e-4)
  scaled_out <- check(scaled, g_scaled)
  expect_identical(scaled_out$convergence, 1L)
  expect_match(scaled_out$message, "score")

  # A plainly non-stationary score also fails: relative gradient 2e-4.
  g_far <- c(0.02, 0)
  expect_equal(relative(g_far, pass$par, pass$objective), 2e-4)
  far <- check(pass, g_far)
  expect_identical(far$convergence, 1L)
  expect_match(far$message, "score")

  # Empty and non-finite scores, and a missing objective, still fail.
  expect_match(check(pass, numeric())$message, "score")
  expect_identical(check(pass, numeric())$convergence, 1L)
  expect_match(check(pass, c(NA_real_, 0))$message, "score")
  no_objective <- pass
  no_objective$objective <- NULL
  expect_identical(check(no_objective, c(0, 0))$convergence, 1L)

  # Underflowed exp(2 * eta) still fails on the variance check, before the score.
  under <- list(
    par = c(log_sd_mu = -400),
    objective = 100,
    convergence = 0L,
    message = "relative convergence (4)"
  )
  under_out <- check(under, 0)
  expect_identical(under_out$convergence, 1L)
  expect_match(under_out$message, "variance")

  # An optimiser that already failed is left unchanged.
  already <- pass
  already$convergence <- 1L
  already$message <- "false convergence (8)"
  kept <- check(already, c(1, 1))
  expect_identical(kept$convergence, 1L)
  expect_identical(kept$message, "false convergence (8)")
})

# #1535: plain nbinom2 at the Poisson limit is a valid boundary maximum, not a
# degenerate fit. Same shared rule as the RE-SD boundary: status "boundary",
# is_converged() FALSE (converged only at an interior optimum).
test_that("nbinom2 with real overdispersion stays converged (#1535 guard)", {
  set.seed(1535)
  x <- rnorm(200)
  y <- rnbinom(200, mu = exp(0.5 + 0.3 * x), size = 2)
  fit <- drmTMB(drm_formula(y ~ x), family = nbinom2(), data = data.frame(y = y, x = x))
  expect_identical(convergence_status(fit), "converged")
  expect_true(is_converged(fit))
})

test_that("underdispersed nbinom2 counts are boundary with a dispersion row (#1535)", {
  set.seed(1535)
  dat <- data.frame(y = rbinom(200, 10, 0.5), x = rnorm(200))
  fit <- suppressWarnings(drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = dat))
  expect_lte(unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"]), -8)
  expect_true(drm_nb2_poisson_limit(fit))
  expect_identical(convergence_status(fit), "boundary")
  expect_false(is_converged(fit))
  bp <- convergence_info(fit)$boundary_params
  expect_identical(bp$name, "sigma")
  expect_identical(bp$kind, "dispersion")
  chk <- check_drm(fit)
  expect_identical(chk$status[chk$check == "convergence_status"], "warning")
  expect_identical(chk$value[chk$check == "convergence_status"], "boundary")
  # The likelihood matches the Poisson fit, which stays interior.
  pois <- drmTMB(bf(y ~ x), family = poisson(), data = dat)
  expect_equal(as.numeric(fit$logLik), as.numeric(pois$logLik), tolerance = 1e-6)
  expect_identical(convergence_status(pois), "converged")

  # One sigma coefficient that is a slope is not log(sigma).
  slope <- fit
  slope$model$X$sigma[, 1L] <- rep(c(-1, 1), 100)
  expect_false(drm_nb2_poisson_limit(slope))
  # A sigma offset moves log(sigma) away from the coefficient.
  offset <- fit
  offset$model$offset$sigma <- rep(2, 200)
  expect_false(drm_nb2_poisson_limit(offset))
  # Same sigma at a large mean: sigma^2 * mu is above 1, not negligible.
  large <- fit
  large$model$offset$mu <- rep(
    -2 * unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"]),
    200
  )
  expect_false(drm_nb2_poisson_limit(large))
  # Just above the cut.
  above <- fit
  above$opt$par[names(above$opt$par) == "beta_sigma"] <- -8 + 1e-6
  expect_false(drm_nb2_poisson_limit(above))
  at <- fit
  at$opt$par[names(at$opt$par) == "beta_sigma"] <- -8
  expect_true(drm_nb2_poisson_limit(at))
})

test_that("large-count nbinom2 with small real overdispersion is not boundary (#1535)", {
  # True log(sigma) is -8.2 at a mean of 1e7: the variance is 1.75 times the
  # Poisson variance, so log(sigma) <= -8 alone must not read as the limit.
  set.seed(1)
  x <- rnorm(400)
  y <- rnbinom(400, mu = 1e7 * exp(0.2 * x), size = exp(2 * 8.2))
  fit <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ 1), family = nbinom2(), data = data.frame(y = y, x = x))
  )
  log_sigma <- unname(fit$opt$par[names(fit$opt$par) == "beta_sigma"])
  expect_lte(log_sigma, -8)
  expect_gt(log_sigma, -9)
  expect_false(drm_nb2_poisson_limit(fit))
  expect_equal(nrow(convergence_info(fit)$boundary_params), 0L)
  # Only "not boundary" is asserted: whether the optimiser reports converged on
  # this case is decided by rounding noise and differs between machines.
  expect_false(identical(convergence_status(fit), "boundary"))
})
