# Issue #1632: ordinary independent random intercepts and slopes on `sigma`
# and `nu` for `family = skew_normal()`.

skew_normal_re_draw <- function(mu, sigma, nu) {
  native <- skew_normal_public_to_native(mu = mu, sigma = sigma, nu = nu)
  delta <- nu / sqrt(1 + nu^2)
  n <- length(mu)
  native$xi + native$omega * (
    delta * abs(stats::rnorm(n)) + sqrt(1 - delta^2) * stats::rnorm(n)
  )
}

test_that("skew_normal supports (1 | g) on sigma with consistent extractors", {
  set.seed(20261632)
  n_g <- 30L
  n_each <- 16L
  g <- factor(rep(paste0("g", seq_len(n_g)), each = n_each))
  n <- length(g)
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  sd_sigma_true <- 0.45
  u_sigma_true <- stats::rnorm(n_g, sd = sd_sigma_true)
  u_sigma_true <- u_sigma_true - mean(u_sigma_true)

  mu <- 0.25 + 0.55 * x
  sigma <- exp(-0.30 + 0.15 * z + u_sigma_true[g])
  nu <- rep(2.0, n)
  dat <- data.frame(
    y = skew_normal_re_draw(mu, sigma, nu),
    x = x,
    z = z,
    g = g
  )

  fit <- drmTMB(
    bf(y ~ x, sigma ~ z + (1 | g), nu ~ 1),
    family = skew_normal(),
    data = dat
  )

  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$opt$convergence, 0)
  expect_true(isTRUE(fit$sdr$pdHess))
  expect_true(is.finite(as.numeric(stats::logLik(fit))))
  expect_true(all(is.finite(stats::vcov(fit))))

  expect_named(fit$sdpars$sigma, "(1 | g)")
  sd_hat <- unname(fit$sdpars$sigma[["(1 | g)"]])
  expect_gt(sd_hat, 0.15)
  expect_lt(abs(sd_hat - sd_sigma_true) / sd_sigma_true, 0.40)

  re_sig <- ranef(fit, "sigma")
  expect_equal(length(re_sig$terms[["(1 | g)"]]), n_g)
  expect_gt(stats::cor(re_sig$terms[["(1 | g)"]], u_sigma_true), 0.70)

  fixed_sigma <- as.vector(
    stats::model.matrix(~ z, dat) %*% coef(fit, "sigma")
  )
  contrib_sigma <- unname(re_sig$terms[["(1 | g)"]][as.integer(dat$g)])
  eta_sigma_expected <- fixed_sigma + contrib_sigma

  expect_equal(
    predict(fit, dpar = "sigma", type = "link"),
    eta_sigma_expected,
    tolerance = 1e-10
  )
  expect_equal(
    predict(fit, dpar = "sigma", type = "response"),
    exp(eta_sigma_expected),
    tolerance = 1e-10
  )
  expect_equal(
    stats::sigma(fit),
    exp(eta_sigma_expected),
    tolerance = 1e-10
  )
  expect_equal(
    suppressMessages(predict(fit, newdata = dat, dpar = "sigma", type = "link")),
    fixed_sigma,
    tolerance = 1e-10
  )
  expect_equal(
    stats::fitted(fit),
    predict(fit, dpar = "mu"),
    tolerance = 1e-10
  )

  sm <- summary(fit)
  expect_true("sd:sigma:(1 | g)" %in% sm$parameters$parm)
  expect_true(is.finite(sm$parameters["sd:sigma:(1 | g)", "std_error"]))

  printed <- capture.output(print(fit), type = "message")
  expect_match(paste(printed, collapse = "\n"), "sigma random-effect terms: 1")

  chk <- check_drm(fit)
  rep_row <- chk[chk$check == "sigma_random_effect_replication", , drop = FALSE]
  expect_equal(nrow(rep_row), 1L)
  expect_equal(rep_row$status, "ok")
})

test_that("skew_normal supports (1 | g) on nu with consistent extractors", {
  set.seed(20261633)
  n_g <- 24L
  n_each <- 30L
  g <- factor(rep(paste0("g", seq_len(n_g)), each = n_each))
  n <- length(g)
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  sd_nu_true <- 1.4
  u_nu_true <- stats::rnorm(n_g, sd = sd_nu_true)
  u_nu_true <- u_nu_true - mean(u_nu_true)

  mu <- 0.30 + 0.50 * x
  sigma <- exp(-0.20 + 0.10 * z)
  nu <- 2.0 + u_nu_true[g]
  dat <- data.frame(
    y = skew_normal_re_draw(mu, sigma, nu),
    x = x,
    z = z,
    g = g
  )

  fit <- drmTMB(
    bf(y ~ x, sigma ~ z, nu ~ 1 + (1 | g)),
    family = skew_normal(),
    data = dat
  )

  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$opt$convergence, 0)
  expect_true(is.finite(as.numeric(stats::logLik(fit))))
  expect_true(all(is.finite(stats::vcov(fit))))

  expect_named(fit$sdpars$nu, "(1 | g)")
  sd_hat <- unname(fit$sdpars$nu[["(1 | g)"]])
  expect_gt(sd_hat, 0.25)

  re_nu <- ranef(fit, "nu")
  expect_equal(length(re_nu$terms[["(1 | g)"]]), n_g)
  expect_gt(stats::cor(re_nu$terms[["(1 | g)"]], u_nu_true), 0.50)

  fixed_nu <- rep(unname(coef(fit, "nu")[["(Intercept)"]]), n)
  contrib_nu <- unname(re_nu$terms[["(1 | g)"]][as.integer(dat$g)])
  eta_nu_expected <- fixed_nu + contrib_nu

  expect_equal(
    predict(fit, dpar = "nu", type = "link"),
    eta_nu_expected,
    tolerance = 1e-10
  )
  expect_equal(
    predict(fit, dpar = "nu", type = "response"),
    eta_nu_expected,
    tolerance = 1e-10
  )
  expect_equal(
    suppressMessages(predict(fit, newdata = dat, dpar = "nu", type = "link")),
    fixed_nu,
    tolerance = 1e-10
  )
  expect_equal(
    stats::fitted(fit),
    predict(fit, dpar = "mu"),
    tolerance = 1e-10
  )

  targets <- profile_targets(fit)
  sd_row <- targets[targets$parm == "sd:nu:(1 | g)", , drop = FALSE]
  expect_equal(nrow(sd_row), 1L)
  expect_identical(sd_row$tmb_parameter, "log_sd_nu")

  sm <- summary(fit)
  expect_true("sd:nu:(1 | g)" %in% sm$parameters$parm)
  expect_true(is.finite(sm$parameters["sd:nu:(1 | g)", "std_error"]))

  printed <- capture.output(print(fit), type = "message")
  expect_match(paste(printed, collapse = "\n"), "nu random-effect terms: 1")

  expect_contains(
    drmTMB:::drm_emmeans_blocked_features(fit),
    "nu random effects"
  )

  chk <- check_drm(fit)
  rep_row <- chk[chk$check == "nu_random_effect_replication", , drop = FALSE]
  expect_equal(nrow(rep_row), 1L)
  expect_equal(rep_row$status, "ok")
})

test_that("skew_normal supports mu, sigma, and nu random intercepts together", {
  set.seed(20261634)
  n_g <- 24L
  n_each <- 30L
  g <- factor(rep(paste0("g", seq_len(n_g)), each = n_each))
  n <- length(g)
  x <- stats::rnorm(n)

  u_mu <- stats::rnorm(n_g, sd = 0.65)
  u_mu <- u_mu - mean(u_mu)
  u_sigma <- stats::rnorm(n_g, sd = 0.40)
  u_sigma <- u_sigma - mean(u_sigma)
  u_nu <- stats::rnorm(n_g, sd = 1.30)
  u_nu <- u_nu - mean(u_nu)

  mu <- 0.20 + 0.60 * x + u_mu[g]
  sigma <- exp(-0.25 + u_sigma[g])
  nu <- 2.0 + u_nu[g]
  dat <- data.frame(
    y = skew_normal_re_draw(mu, sigma, nu),
    x = x,
    g = g
  )

  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1 + (1 | g), nu ~ 1 + (1 | g)),
    family = skew_normal(),
    data = dat
  )

  expect_equal(fit$opt$convergence, 0)
  expect_true(is.finite(as.numeric(stats::logLik(fit))))
  expect_true(all(is.finite(stats::vcov(fit))))

  expect_setequal(names(ranef(fit)), c("mu", "sigma", "nu"))
  expect_gt(unname(fit$sdpars$mu[["(1 | g)"]]), 0.15)
  expect_gt(unname(fit$sdpars$sigma[["(1 | g)"]]), 0.10)
  expect_gt(unname(fit$sdpars$nu[["(1 | g)"]]), 0.15)

  re_all <- ranef(fit)
  fixed_mu <- as.vector(stats::model.matrix(~ x, dat) %*% coef(fit, "mu"))
  fixed_sigma <- rep(unname(coef(fit, "sigma")[["(Intercept)"]]), n)
  fixed_nu <- rep(unname(coef(fit, "nu")[["(Intercept)"]]), n)

  expect_equal(
    stats::fitted(fit),
    fixed_mu + unname(re_all$mu$terms[["(1 | g)"]][as.integer(dat$g)]),
    tolerance = 1e-10
  )
  expect_equal(
    predict(fit, dpar = "sigma", type = "link"),
    fixed_sigma + unname(re_all$sigma$terms[["(1 | g)"]][as.integer(dat$g)]),
    tolerance = 1e-10
  )
  expect_equal(
    predict(fit, dpar = "nu", type = "link"),
    fixed_nu + unname(re_all$nu$terms[["(1 | g)"]][as.integer(dat$g)]),
    tolerance = 1e-10
  )

  sm <- summary(fit)
  expect_true(all(
    c("sd:mu:(1 | g)", "sd:sigma:(1 | g)", "sd:nu:(1 | g)") %in%
      sm$parameters$parm
  ))

  sim_cond <- suppressMessages(stats::simulate(fit, nsim = 2L, re.form = NULL))
  sim_marg <- suppressMessages(stats::simulate(fit, nsim = 2L, re.form = NA))
  expect_equal(dim(sim_cond), c(n, 2L))
  expect_equal(dim(sim_marg), c(n, 2L))
  expect_true(all(is.finite(as.matrix(sim_cond))))
  expect_true(all(is.finite(as.matrix(sim_marg))))
})

test_that("skew_normal sigma/nu RE match manual joint NLL, linear predictors, and fixed-effect limit", {
  set.seed(20261635)
  n_g <- 10L
  n_each <- 12L
  g <- factor(rep(paste0("g", seq_len(n_g)), each = n_each))
  n <- length(g)
  x <- stats::rnorm(n)
  z <- stats::rnorm(n)
  w <- stats::rnorm(n)
  dat <- data.frame(
    y = skew_normal_re_draw(
      mu = 0.2 + 0.4 * x,
      sigma = exp(-0.3 + 0.1 * z),
      nu = rep(1.6, n)
    ),
    x = x,
    z = z,
    w = w,
    g = g
  )

  fit <- drmTMB(
    bf(
      y ~ x + (1 | g),
      sigma ~ z + (1 | g) + (0 + z | g),
      nu ~ w + (1 | g) + (0 + w | g)
    ),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = FALSE)
  )

  # Unintegrated joint TMB objective: exact match to pure-R formula on eta + NLL.
  joint_obj <- TMB::MakeADFun(
    data = fit$model$tmb_data,
    parameters = fit$model$start,
    map = fit$model$map,
    DLL = "drmTMB",
    silent = TRUE
  )
  probe <- joint_obj$par
  probe[names(probe) == "beta_mu"] <- c(0.25, 0.45)
  probe[names(probe) == "beta_sigma"] <- c(-0.35, 0.12)
  probe[names(probe) == "beta_nu"] <- c(1.5, 0.25)
  probe[names(probe) == "log_sd_mu"] <- log(0.35)
  probe[names(probe) == "log_sd_sigma"] <- log(c(0.25, 0.15))
  probe[names(probe) == "log_sd_nu"] <- log(c(0.40, 0.20))
  probe[names(probe) == "u_mu"] <- seq(-0.45, 0.45, length.out = n_g)
  probe[names(probe) == "u_sigma"] <- seq(-0.5, 0.5, length.out = 2L * n_g)
  probe[names(probe) == "u_nu"] <- seq(-0.35, 0.35, length.out = 2L * n_g)

  rep_probe <- joint_obj$report(probe)
  g_idx <- as.integer(dat$g)
  u_mu <- unname(probe[names(probe) == "u_mu"])
  u_sigma <- unname(probe[names(probe) == "u_sigma"])
  u_nu <- unname(probe[names(probe) == "u_nu"])

  mu_manual <- as.vector(fit$model$X$mu %*% c(0.25, 0.45)) + 0.35 * u_mu[g_idx]
  eta_sigma_manual <- as.vector(fit$model$X$sigma %*% c(-0.35, 0.12)) +
    0.25 * u_sigma[g_idx] +
    dat$z * 0.15 * u_sigma[n_g + g_idx]
  eta_nu_manual <- as.vector(fit$model$X$nu %*% c(1.5, 0.25)) +
    0.40 * u_nu[g_idx] +
    dat$w * 0.20 * u_nu[n_g + g_idx]

  expect_equal(as.numeric(rep_probe$mu), mu_manual, tolerance = 1e-12)
  expect_equal(as.numeric(rep_probe$log_sigma), eta_sigma_manual, tolerance = 1e-12)
  expect_equal(as.numeric(rep_probe$eta_nu), eta_nu_manual, tolerance = 1e-12)
  expect_equal(as.numeric(rep_probe$nu), eta_nu_manual, tolerance = 1e-12)

  nll_manual <- -sum(skew_normal_log_density_reference(
    dat$y,
    mu = mu_manual,
    sigma = exp(eta_sigma_manual),
    nu = eta_nu_manual
  )) -
    sum(stats::dnorm(u_mu, 0, 1, log = TRUE)) -
    sum(stats::dnorm(u_sigma, 0, 1, log = TRUE)) -
    sum(stats::dnorm(u_nu, 0, 1, log = TRUE))
  expect_equal(as.numeric(joint_obj$fn(probe)), nll_manual, tolerance = 1e-10)

  # Fixed-effect limit: marginal logLik as SD -> 0 matches fixed-effect fit.
  fit_fe <- drmTMB(
    bf(y ~ x, sigma ~ z, nu ~ 1),
    family = skew_normal(),
    data = dat
  )
  fit_re_limit <- drmTMB(
    bf(y ~ x, sigma ~ z + (1 | g), nu ~ 1 + (1 | g)),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = FALSE)
  )
  par_limit <- fit_re_limit$opt$par
  par_limit[names(par_limit) == "beta_mu"] <- unname(coef(fit_fe, "mu"))
  par_limit[names(par_limit) == "beta_sigma"] <- unname(coef(fit_fe, "sigma"))
  par_limit[names(par_limit) == "beta_nu"] <- unname(coef(fit_fe, "nu"))
  par_limit[names(par_limit) == "log_sd_sigma"] <- -25
  par_limit[names(par_limit) == "log_sd_nu"] <- -25
  expect_equal(
    -as.numeric(fit_re_limit$obj$fn(par_limit)),
    as.numeric(stats::logLik(fit_fe)),
    tolerance = 1e-6
  )
})

test_that("skew_normal complete-case filtering includes sigma/nu RE grouping and slope variables", {
  set.seed(20261636)
  n_g <- 12L
  n_each <- 14L
  n <- n_g * n_each
  g_sig <- factor(rep(paste0("gs", seq_len(n_g)), each = n_each))
  g_nu <- factor(rep(paste0("gn", seq_len(n_g)), times = n_each))
  s_sig <- stats::rnorm(n)
  s_nu <- stats::rnorm(n)
  x <- stats::rnorm(n)
  dat <- data.frame(
    y = skew_normal_re_draw(
      mu = 0.2 + 0.5 * x,
      sigma = exp(-0.3 + 0.1 * s_sig),
      nu = rep(1.8, n)
    ),
    x = x,
    g_sig = g_sig,
    g_nu = g_nu,
    s_sig = s_sig,
    s_nu = s_nu
  )
  # Introduce NAs strictly in variables used only inside sigma/nu RE terms.
  dat$g_sig[1L] <- NA
  dat$s_sig[2L] <- NA
  dat$g_nu[3L] <- NA
  dat$s_nu[4L] <- NA

  fit <- drmTMB(
    bf(y ~ x, sigma ~ 1 + (0 + s_sig | g_sig), nu ~ 1 + (0 + s_nu | g_nu)),
    family = skew_normal(),
    data = dat,
    control = drm_control(se = FALSE)
  )

  expect_equal(stats::nobs(fit), n - 4L)
  expect_true(all(c("g_sig", "s_sig", "g_nu", "s_nu") %in% fit$model$variables))
  expect_length(predict(fit, dpar = "sigma", type = "link"), n - 4L)
  expect_length(predict(fit, dpar = "nu", type = "link"), n - 4L)
})

test_that("skew_normal rejects unsupported correlated and labelled RE blocks on sigma and nu", {
  set.seed(20261637)
  n <- 48L
  dat <- data.frame(
    y = stats::rnorm(n),
    x = stats::rnorm(n),
    z = stats::rnorm(n),
    w = stats::rnorm(n),
    g = factor(rep(seq_len(6L), each = 8L))
  )

  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z + (1 + x | g), nu ~ 1), family = skew_normal(), data = dat),
    "Only independent"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z + (1 | p | g), nu ~ 1), family = skew_normal(), data = dat),
    "Only independent"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z + (1 + x | p | g), nu ~ 1), family = skew_normal(), data = dat),
    "Labelled residual-scale random-slope covariance blocks"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z, nu ~ w + (1 + x | g)), family = skew_normal(), data = dat),
    "Only independent"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z, nu ~ w + (1 | p | g)), family = skew_normal(), data = dat),
    "Only independent"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z, nu ~ w + (0 + x | p | g)), family = skew_normal(), data = dat),
    "Only independent"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z + (1 | g), sd(g, dpar = "sigma") ~ 1), family = skew_normal(), data = dat),
    "Skew-normal SD formulas"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z, nu ~ 1 + (1 | g), sd(g, dpar = "nu") ~ 1), family = skew_normal(), data = dat),
    "Skew-normal SD formulas"
  )
  expect_error(
    drmTMB(bf(y ~ x, sigma ~ z, `skew(g)` ~ x), family = skew_normal(), data = dat),
    "Latent skewness syntax"
  )
})

test_that("random slant needs a fixed slant term for a nonzero start", {
  d <- data.frame(y = sin(1:60), g = factor(rep(1:6, each = 10)))
  expect_error(
    drmTMB(bf(y ~ 1, sigma ~ 1, nu ~ 0 + (1 | g)),
           family = skew_normal(), data = d),
    "fixed slant term"
  )
})

test_that("each random slant needs fixed support on informative rows", {
  d <- data.frame(y = sin(1:60), g = factor(rep(1:6, each = 10)),
                  x = rep(c(0, 1), 30))
  d$z <- 1 - d$x
  expect_error(
    drmTMB(bf(y ~ 1, nu ~ 0 + x + (1 | g) + (0 + z | g)),
           family = skew_normal(), data = d),
    "fixed slant term"
  )
  d$w <- d$z
  expect_error(
    drmTMB(bf(y ~ 1, nu ~ 0 + x + (1 | g)), weights = w,
           family = skew_normal(), data = d),
    "fixed slant term"
  )
  d$y[d$x == 1] <- NA_real_
  expect_error(
    drmTMB(bf(y ~ 1, nu ~ 0 + x + (1 | g)), data = d,
           family = skew_normal(), missing = miss_control(response = "include")),
    "fixed slant term"
  )
})
