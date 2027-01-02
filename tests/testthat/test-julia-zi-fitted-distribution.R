# Zero-inflated Poisson and NB2 fitted_distribution() and plug-in quantiles
# on engine = "julia" (#2272).
#
# The Julia bridge keeps model_type "poisson"/"nbinom2" for a `zi ~` fit
# because zero inflation is a dpar rather than a separate family tag.
# fitted_distribution.drmTMB_julia() and predict.drmTMB_julia(type = "quantile")
# must resolve the zero-inflated count law on a local copy so density, CDF,
# quantiles, and parameters include `zi` on both fitted and fresh rows.

make_zi_julia_stub <- function(
  formula,
  family,
  model_type,
  data,
  coefs,
  bridge_dpars = NULL,
  missing_rows = NULL
) {
  fit <- list(
    formula = formula,
    family = family,
    model = list(model_type = model_type, dpars = names(coefs), data = data),
    data = data,
    coefficients = coefs,
    engine = "julia"
  )
  if (!is.null(bridge_dpars)) {
    fit$bridge <- list(dpars = bridge_dpars)
  }
  if (!is.null(missing_rows)) {
    fit$missing_rows <- missing_rows
  }
  structure(fit, class = "drmTMB_julia")
}

zi_julia_deterministic_data <- function(n = 240L, drop_missing = TRUE) {
  i <- seq_len(n)
  x <- seq(-1.7, 1.7, length.out = n)
  z <- rep(c(-1, 0, 1), length.out = n)
  mu <- exp(2.01 + 0.49 * x)
  u <- (((107L * i) %% 241L) + 0.5) / 241
  v <- (((83L * i) %% 241L) + 0.5) / 241
  zero <- u < stats::plogis(-0.92 + 0.66 * z)
  dat <- data.frame(
    x = x,
    z = z,
    yp = ifelse(zero, 0, stats::qpois(v, mu)),
    yn = ifelse(
      zero,
      0,
      stats::qnbinom(v, size = exp(1.38 + 0.32 * x), mu = mu)
    )
  )
  if (isTRUE(drop_missing)) {
    dat[c(3L, 14L), c("yp", "yn")] <- NA
  }
  dat
}

zi_poisson_closed_form_q <- function(prob, mu, zi) {
  vapply(
    prob,
    function(p) stats::qpois(pmin(pmax((p - zi) / (1 - zi), 0), 1), lambda = mu),
    numeric(length(mu))
  )
}

zi_nbinom2_closed_form_q <- function(prob, mu, sigma, zi) {
  size <- 1 / sigma^2
  vapply(
    prob,
    function(p) {
      stats::qnbinom(
        pmin(pmax((p - zi) / (1 - zi), 0), 1),
        size = size,
        mu = mu
      )
    },
    numeric(length(mu))
  )
}

# ---- offline (no Julia): pure-R unit tests on constructed julia-engine fits -

test_that("Julia zero-inflated Poisson fitted_distribution() and quantiles include zi on fitted and fresh rows", {
  full_dat <- zi_julia_deterministic_data(n = 60L, drop_missing = TRUE)
  dat <- full_dat[stats::complete.cases(full_dat[, c("yp", "x", "z")]), , drop = FALSE]
  prob <- c(0.025, 0.5, 0.975)

  beta_mu <- c("(Intercept)" = 2.01, x = 0.49)
  beta_zi <- c("(Intercept)" = -0.92, z = 0.66)
  mu_fit <- exp(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * dat$x)
  zi_fit <- stats::plogis(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * dat$z)

  fresh <- data.frame(x = c(-1.2, 0, 1.1), z = c(-1, 0.5, 1.5))
  mu_nd <- exp(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * fresh$x)
  zi_nd <- stats::plogis(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * fresh$z)

  # Test both a bridge-like object with stored bridge$dpars and a minimal stub
  # without bridge$dpars (which reconstructs fitted-row dpars via predict()).
  stubs <- list(
    with_bridge_dpars = make_zi_julia_stub(
      formula = drmTMB::bf(yp ~ x, zi ~ z),
      family = stats::poisson(),
      model_type = "poisson",
      data = dat,
      coefs = list(mu = beta_mu, zi = beta_zi),
      bridge_dpars = list(mu = mu_fit, zi = zi_fit),
      missing_rows = list(n_dropped = 2L, n_input = 60L)
    ),
    without_bridge_dpars = make_zi_julia_stub(
      formula = drmTMB::bf(yp ~ x, zi ~ z),
      family = stats::poisson(),
      model_type = "poisson",
      data = dat,
      coefs = list(mu = beta_mu, zi = beta_zi)
    )
  )

  for (label in names(stubs)) {
    fit <- stubs[[label]]

    # Fitted rows
    fd <- fitted_distribution(fit)
    expect_s3_class(fd, "drm_fitted_distribution")
    expect_identical(fd$model_type, "zi_poisson", info = label)
    expect_identical(fd$status, "reference", info = label)
    expect_true(fd$discrete, info = label)
    expect_false(fd$has_atom, info = label)
    expect_identical(fd$atoms, c(0), info = label)
    expect_named(fd$params, c("mu", "zi"))
    expect_equal(fd$params$mu, mu_fit, tolerance = 1e-12, info = label)
    expect_equal(fd$params$zi, zi_fit, tolerance = 1e-12, info = label)

    expect_equal(
      fd$d(0),
      zi_fit + (1 - zi_fit) * stats::dpois(0, lambda = mu_fit),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd$d(dat$yp),
      ifelse(
        dat$yp == 0,
        zi_fit + (1 - zi_fit) * stats::dpois(0, lambda = mu_fit),
        (1 - zi_fit) * stats::dpois(dat$yp, lambda = mu_fit)
      ),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd$p(dat$yp),
      zi_fit + (1 - zi_fit) * stats::ppois(dat$yp, lambda = mu_fit),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(fd$p(-1), rep(0, nrow(dat)), info = label)

    expected_q <- zi_poisson_closed_form_q(prob, mu_fit, zi_fit)
    base_q <- vapply(prob, function(p) stats::qpois(p, lambda = mu_fit), numeric(nrow(dat)))
    q_fit <- predict(fit, type = "quantile", prob = prob)
    expect_true(is.matrix(q_fit), info = label)
    expect_identical(dim(q_fit), c(nrow(dat), length(prob)), info = label)
    expect_identical(colnames(q_fit), c("2.5%", "50%", "97.5%"), info = label)
    expect_false(attr(q_fit, "calibrated"), info = label)
    expect_identical(attr(q_fit, "prob"), prob, info = label)
    expect_equal(unname(q_fit[, ]), unname(expected_q), info = label)
    # Regression guard: must differ from plain Poisson quantiles.
    expect_gt(sum(unname(q_fit[, 1L]) != unname(base_q[, 1L])), 0L)
    expect_identical(
      predict(fit, dpar = "zi", type = "quantile", prob = prob),
      q_fit,
      info = label
    )

    # Fresh rows (no response column)
    fd_nd <- fitted_distribution(fit, newdata = fresh)
    expect_identical(fd_nd$model_type, "zi_poisson", info = label)
    expect_identical(fd_nd$atoms, c(0), info = label)
    expect_equal(fd_nd$params$mu, mu_nd, tolerance = 1e-12, info = label)
    expect_equal(fd_nd$params$zi, zi_nd, tolerance = 1e-12, info = label)
    expect_equal(
      fd_nd$d(0),
      zi_nd + (1 - zi_nd) * stats::dpois(0, lambda = mu_nd),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd_nd$p(c(0, 3, 10)),
      zi_nd + (1 - zi_nd) * stats::ppois(c(0, 3, 10), lambda = mu_nd),
      tolerance = 1e-12,
      info = label
    )

    expected_q_nd <- zi_poisson_closed_form_q(prob, mu_nd, zi_nd)
    base_q_nd <- vapply(prob, function(p) stats::qpois(p, lambda = mu_nd), numeric(nrow(fresh)))
    q_nd <- predict(fit, newdata = fresh, type = "quantile", prob = prob)
    expect_identical(dim(q_nd), c(nrow(fresh), length(prob)), info = label)
    expect_equal(unname(q_nd[, ]), unname(expected_q_nd), info = label)
    expect_gt(sum(unname(q_nd[, 1L]) != unname(base_q_nd[, 1L])), 0L)

    # Caller's fit object is never mutated; direct zi prediction stays fenced
    # (tracked separately in #2269).
    expect_identical(fit$model$model_type, "poisson", info = label)
    expect_identical(class(fit), "drmTMB_julia", info = label)
    expect_error(
      predict(fit, dpar = "zi"),
      "no canonical prediction link for Julia-engine"
    )
  }
})

test_that("Julia zero-inflated NB2 fitted_distribution() and quantiles include zi on fitted and fresh rows", {
  full_dat <- zi_julia_deterministic_data(n = 60L, drop_missing = TRUE)
  dat <- full_dat[stats::complete.cases(full_dat[, c("yn", "x", "z")]), , drop = FALSE]
  prob <- c(0.025, 0.5, 0.975)

  beta_mu <- c("(Intercept)" = 2.01, x = 0.49)
  beta_sigma <- c("(Intercept)" = -0.69, x = -0.16)
  beta_zi <- c("(Intercept)" = -0.92, z = 0.66)
  mu_fit <- exp(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * dat$x)
  sigma_fit <- exp(beta_sigma[["(Intercept)"]] + beta_sigma[["x"]] * dat$x)
  zi_fit <- stats::plogis(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * dat$z)

  fresh <- data.frame(x = c(-1.2, 0, 1.1), z = c(-1, 0.5, 1.5))
  mu_nd <- exp(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * fresh$x)
  sigma_nd <- exp(beta_sigma[["(Intercept)"]] + beta_sigma[["x"]] * fresh$x)
  zi_nd <- stats::plogis(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * fresh$z)

  stubs <- list(
    with_bridge_dpars = make_zi_julia_stub(
      formula = drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
      family = drmTMB::nbinom2(),
      model_type = "nbinom2",
      data = dat,
      coefs = list(mu = beta_mu, sigma = beta_sigma, zi = beta_zi),
      bridge_dpars = list(mu = mu_fit, sigma = sigma_fit, zi = zi_fit),
      missing_rows = list(n_dropped = 2L, n_input = 60L)
    ),
    without_bridge_dpars = make_zi_julia_stub(
      formula = drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
      family = drmTMB::nbinom2(),
      model_type = "nbinom2",
      data = dat,
      coefs = list(mu = beta_mu, sigma = beta_sigma, zi = beta_zi)
    )
  )

  for (label in names(stubs)) {
    fit <- stubs[[label]]

    # Fitted rows
    fd <- fitted_distribution(fit)
    expect_s3_class(fd, "drm_fitted_distribution")
    expect_identical(fd$model_type, "zi_nbinom2", info = label)
    expect_identical(fd$status, "reference", info = label)
    expect_true(fd$discrete, info = label)
    expect_false(fd$has_atom, info = label)
    expect_identical(fd$atoms, c(0), info = label)
    expect_named(fd$params, c("mu", "sigma", "zi"))
    expect_equal(fd$params$mu, mu_fit, tolerance = 1e-12, info = label)
    expect_equal(fd$params$sigma, sigma_fit, tolerance = 1e-12, info = label)
    expect_equal(fd$params$zi, zi_fit, tolerance = 1e-12, info = label)

    size_fit <- 1 / sigma_fit^2
    expect_equal(
      fd$d(0),
      zi_fit + (1 - zi_fit) * stats::dnbinom(0, size = size_fit, mu = mu_fit),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd$d(dat$yn),
      ifelse(
        dat$yn == 0,
        zi_fit + (1 - zi_fit) * stats::dnbinom(0, size = size_fit, mu = mu_fit),
        (1 - zi_fit) * stats::dnbinom(dat$yn, size = size_fit, mu = mu_fit)
      ),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd$p(dat$yn),
      zi_fit + (1 - zi_fit) * stats::pnbinom(dat$yn, size = size_fit, mu = mu_fit),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(fd$p(-1), rep(0, nrow(dat)), info = label)

    expected_q <- zi_nbinom2_closed_form_q(prob, mu_fit, sigma_fit, zi_fit)
    base_q <- vapply(
      prob,
      function(p) stats::qnbinom(p, size = size_fit, mu = mu_fit),
      numeric(nrow(dat))
    )
    q_fit <- predict(fit, type = "quantile", prob = prob)
    expect_identical(dim(q_fit), c(nrow(dat), length(prob)), info = label)
    expect_identical(colnames(q_fit), c("2.5%", "50%", "97.5%"), info = label)
    expect_false(attr(q_fit, "calibrated"), info = label)
    expect_equal(unname(q_fit[, ]), unname(expected_q), info = label)
    # Regression guard: median must differ from plain NB2 quantiles.
    expect_gt(sum(unname(q_fit[, 2L]) != unname(base_q[, 2L])), 0L)
    expect_identical(
      predict(fit, dpar = "zi", type = "quantile", prob = prob),
      q_fit,
      info = label
    )

    # Fresh rows
    fd_nd <- fitted_distribution(fit, newdata = fresh)
    expect_identical(fd_nd$model_type, "zi_nbinom2", info = label)
    expect_identical(fd_nd$atoms, c(0), info = label)
    expect_equal(fd_nd$params$mu, mu_nd, tolerance = 1e-12, info = label)
    expect_equal(fd_nd$params$sigma, sigma_nd, tolerance = 1e-12, info = label)
    expect_equal(fd_nd$params$zi, zi_nd, tolerance = 1e-12, info = label)

    size_nd <- 1 / sigma_nd^2
    expect_equal(
      fd_nd$d(0),
      zi_nd + (1 - zi_nd) * stats::dnbinom(0, size = size_nd, mu = mu_nd),
      tolerance = 1e-12,
      info = label
    )
    expect_equal(
      fd_nd$p(c(0, 4, 12)),
      zi_nd + (1 - zi_nd) * stats::pnbinom(c(0, 4, 12), size = size_nd, mu = mu_nd),
      tolerance = 1e-12,
      info = label
    )

    expected_q_nd <- zi_nbinom2_closed_form_q(prob, mu_nd, sigma_nd, zi_nd)
    base_q_nd <- vapply(
      prob,
      function(p) stats::qnbinom(p, size = size_nd, mu = mu_nd),
      numeric(nrow(fresh))
    )
    q_nd <- predict(fit, newdata = fresh, type = "quantile", prob = prob)
    expect_identical(dim(q_nd), c(nrow(fresh), length(prob)), info = label)
    expect_equal(unname(q_nd[, ]), unname(expected_q_nd), info = label)
    expect_gt(sum(unname(q_nd[, 2L]) != unname(base_q_nd[, 2L])), 0L)

    # Caller's fit object is never mutated; direct zi prediction stays fenced.
    expect_identical(fit$model$model_type, "nbinom2", info = label)
    expect_identical(class(fit), "drmTMB_julia", info = label)
    expect_error(
      predict(fit, dpar = "zi"),
      "no canonical prediction link for Julia-engine"
    )
  }
})

test_that("Julia ZI edge cases: intercept-only zi, omitted NB2 sigma, plain controls, and already-zi model_type", {
  dat <- zi_julia_deterministic_data(n = 24L, drop_missing = FALSE)
  fresh_x <- data.frame(x = c(-1, 0, 1))
  fresh_xz <- data.frame(x = c(-1, 0, 1), z = c(-1, 0, 1))
  prob <- c(0.1, 0.5, 0.9)

  # 1. Intercept-only zi ~ 1 on Poisson (newdata only carries x)
  zip_int <- make_zi_julia_stub(
    formula = drmTMB::bf(yp ~ x, zi ~ 1),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefs = list(
      mu = c("(Intercept)" = 1.5, x = 0.4),
      zi = c("(Intercept)" = -0.3)
    )
  )
  fd_int <- fitted_distribution(zip_int, newdata = fresh_x)
  expect_identical(fd_int$model_type, "zi_poisson")
  expect_equal(fd_int$params$zi, rep(stats::plogis(-0.3), nrow(fresh_x)))
  expect_equal(
    unname(predict(zip_int, newdata = fresh_x, type = "quantile", prob = prob)[, ]),
    unname(zi_poisson_closed_form_q(
      prob,
      exp(1.5 + 0.4 * fresh_x$x),
      rep(stats::plogis(-0.3), nrow(fresh_x))
    ))
  )

  # 2. Omitted sigma in NB2 formula (default intercept-only sigma block)
  zinb_bare <- make_zi_julia_stub(
    formula = drmTMB::bf(yn ~ x, zi ~ z),
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = dat,
    coefs = list(
      mu = c("(Intercept)" = 1.6, x = 0.3),
      sigma = c("(Intercept)" = -0.5),
      zi = c("(Intercept)" = -0.4, z = 0.5)
    )
  )
  fd_bare <- fitted_distribution(zinb_bare, newdata = fresh_xz)
  expect_identical(fd_bare$model_type, "zi_nbinom2")
  expect_equal(fd_bare$params$sigma, rep(exp(-0.5), nrow(fresh_xz)))
  expect_equal(
    unname(predict(zinb_bare, newdata = fresh_xz, type = "quantile", prob = prob)[, ]),
    unname(zi_nbinom2_closed_form_q(
      prob,
      exp(1.6 + 0.3 * fresh_xz$x),
      rep(exp(-0.5), nrow(fresh_xz)),
      stats::plogis(-0.4 + 0.5 * fresh_xz$z)
    ))
  )

  # 3. Plain (non-ZI) Poisson and NB2 remain plain base count laws
  plain_pois <- make_zi_julia_stub(
    formula = drmTMB::bf(yp ~ x),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefs = list(mu = c("(Intercept)" = 1.5, x = 0.4))
  )
  fd_plain_p <- fitted_distribution(plain_pois)
  expect_identical(fd_plain_p$model_type, "poisson")
  expect_identical(fd_plain_p$atoms, numeric(0))
  expect_named(fd_plain_p$params, "mu")
  expect_equal(
    unname(predict(plain_pois, newdata = fresh_x, type = "quantile", prob = 0.5)[, 1L]),
    stats::qpois(0.5, lambda = exp(1.5 + 0.4 * fresh_x$x))
  )

  plain_nb <- make_zi_julia_stub(
    formula = drmTMB::bf(yn ~ x, sigma ~ 1),
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = dat,
    coefs = list(
      mu = c("(Intercept)" = 1.5, x = 0.4),
      sigma = c("(Intercept)" = -0.5)
    )
  )
  fd_plain_nb <- fitted_distribution(plain_nb)
  expect_identical(fd_plain_nb$model_type, "nbinom2")
  expect_identical(fd_plain_nb$atoms, numeric(0))
  expect_named(fd_plain_nb$params, c("mu", "sigma"))
  expect_equal(
    unname(predict(plain_nb, newdata = fresh_x, type = "quantile", prob = 0.5)[, 1L]),
    stats::qnbinom(0.5, size = 1 / exp(-0.5)^2, mu = exp(1.5 + 0.4 * fresh_x$x))
  )

  # 4. Idempotency if model_type is already "zi_poisson" / "zi_nbinom2"
  already_zip <- make_zi_julia_stub(
    formula = drmTMB::bf(yp ~ x, zi ~ 1),
    family = stats::poisson(),
    model_type = "zi_poisson",
    data = dat,
    coefs = list(
      mu = c("(Intercept)" = 1.5, x = 0.4),
      zi = c("(Intercept)" = -0.3)
    )
  )
  expect_identical(fitted_distribution(already_zip)$model_type, "zi_poisson")
  expect_equal(
    predict(already_zip, newdata = fresh_x, type = "quantile", prob = prob),
    predict(zip_int, newdata = fresh_x, type = "quantile", prob = prob)
  )
})

test_that("Julia ZI fitted_distribution() and quantiles match TMB engine at identical fitted parameters", {
  dat <- zi_julia_deterministic_data(n = 240L, drop_missing = TRUE)
  drop <- miss_control(response = "drop")
  fresh <- data.frame(x = c(-1.4, -0.3, 0.6, 1.5), z = c(-1, 0, 1, 0))
  prob <- c(0.025, 0.5, 0.975)

  tmb_zip <- drmTMB(
    bf(yp ~ x, zi ~ z),
    data = dat,
    family = stats::poisson(),
    engine = "tmb",
    missing = drop
  )
  tmb_zinb <- drmTMB(
    bf(yn ~ x, sigma ~ x, zi ~ z),
    data = dat,
    family = drmTMB::nbinom2(),
    engine = "tmb",
    missing = drop
  )

  # Build Julia-engine objects holding the exact TMB fitted parameters while
  # keeping the bridge's base model_type ("poisson" / "nbinom2").
  dat_zip <- dat[stats::complete.cases(dat[, c("yp", "x", "z")]), , drop = FALSE]
  jul_zip <- make_zi_julia_stub(
    formula = bf(yp ~ x, zi ~ z),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat_zip,
    coefs = coef(tmb_zip),
    bridge_dpars = list(
      mu = predict(tmb_zip, dpar = "mu"),
      zi = predict(tmb_zip, dpar = "zi")
    ),
    missing_rows = list(n_dropped = 2L, n_input = nrow(dat))
  )

  dat_zinb <- dat[stats::complete.cases(dat[, c("yn", "x", "z")]), , drop = FALSE]
  jul_zinb <- make_zi_julia_stub(
    formula = bf(yn ~ x, sigma ~ x, zi ~ z),
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = dat_zinb,
    coefs = coef(tmb_zinb),
    bridge_dpars = list(
      mu = predict(tmb_zinb, dpar = "mu"),
      sigma = predict(tmb_zinb, dpar = "sigma"),
      zi = predict(tmb_zinb, dpar = "zi")
    ),
    missing_rows = list(n_dropped = 2L, n_input = nrow(dat))
  )

  cases <- list(
    zi_poisson = list(
      tmb = tmb_zip,
      julia = jul_zip,
      y = dat_zip$yp,
      dpars = c("mu", "zi")
    ),
    zi_nbinom2 = list(
      tmb = tmb_zinb,
      julia = jul_zinb,
      y = dat_zinb$yn,
      dpars = c("mu", "sigma", "zi")
    )
  )

  for (nm in names(cases)) {
    cs <- cases[[nm]]
    fd_t <- fitted_distribution(cs$tmb)
    fd_j <- fitted_distribution(cs$julia)
    expect_identical(fd_j$model_type, fd_t$model_type, info = nm)
    expect_identical(fd_j$atoms, fd_t$atoms, info = nm)
    for (dp in cs$dpars) {
      expect_equal(fd_j$params[[dp]], fd_t$params[[dp]], tolerance = 1e-12, info = paste(nm, dp))
    }
    expect_equal(fd_j$d(cs$y), fd_t$d(cs$y), tolerance = 1e-12, info = nm)
    expect_equal(fd_j$p(cs$y), fd_t$p(cs$y), tolerance = 1e-12, info = nm)
    expect_equal(
      predict(cs$julia, type = "quantile", prob = prob),
      predict(cs$tmb, type = "quantile", prob = prob),
      info = nm
    )

    fd_t_nd <- fitted_distribution(cs$tmb, newdata = fresh)
    fd_j_nd <- fitted_distribution(cs$julia, newdata = fresh)
    expect_identical(fd_j_nd$model_type, fd_t_nd$model_type, info = nm)
    for (dp in cs$dpars) {
      expect_equal(fd_j_nd$params[[dp]], fd_t_nd$params[[dp]], tolerance = 1e-12, info = paste(nm, "newdata", dp))
    }
    expect_equal(fd_j_nd$d(c(0, 1, 5, 12)), fd_t_nd$d(c(0, 1, 5, 12)), tolerance = 1e-12, info = nm)
    expect_equal(fd_j_nd$p(c(0, 1, 5, 12)), fd_t_nd$p(c(0, 1, 5, 12)), tolerance = 1e-12, info = nm)
    expect_equal(
      predict(cs$julia, newdata = fresh, type = "quantile", prob = prob),
      predict(cs$tmb, newdata = fresh, type = "quantile", prob = prob),
      info = nm
    )
  }
})

# ---- live Julia integration test (skips when Julia / DRM.jl is absent) -----

test_that("live Julia ZI Poisson and NB2 fitted_distribution() and quantiles match TMB on fitted and fresh rows", {
  drm_skip_live_julia()
  testthat::skip_if_not_installed("JuliaCall")
  testthat::skip_if_not_installed("callr")
  testthat::skip_if_not_installed("pkgload")

  pkg <- normalizePath(testthat::test_path("..", ".."), mustWork = TRUE)
  jl_path <- drm_test_drmjl_path()
  res <- callr::r(
    function(pkg, jl_path) {
      julia_home <- Sys.getenv("DRM_JL_JULIA_HOME", Sys.getenv("JULIA_HOME", ""))
      if (nzchar(julia_home)) Sys.setenv(JULIA_HOME = julia_home)
      options(drmTMB.DRM.jl.path = jl_path)
      Sys.setenv(DRM_JL_PATH = jl_path)
      suppressMessages(pkgload::load_all(pkg, quiet = TRUE))

      n <- 240L
      i <- seq_len(n)
      x <- seq(-1.7, 1.7, length.out = n)
      z <- rep(c(-1, 0, 1), length.out = n)
      mu <- exp(2.01 + 0.49 * x)
      u <- (((107L * i) %% 241L) + 0.5) / 241
      v <- (((83L * i) %% 241L) + 0.5) / 241
      zero <- u < stats::plogis(-0.92 + 0.66 * z)
      dat <- data.frame(
        x = x,
        z = z,
        yp = ifelse(zero, 0, stats::qpois(v, mu)),
        yn = ifelse(zero, 0, stats::qnbinom(v, size = exp(1.38 + 0.32 * x), mu = mu))
      )
      dat[c(3L, 14L), c("yp", "yn")] <- NA
      drop <- drmTMB::miss_control(response = "drop")
      fresh <- data.frame(x = c(-1.4, -0.3, 0.6, 1.5), z = c(-1, 0, 1, 0))
      prob <- c(0.025, 0.5, 0.975)

      run_pair <- function(formula, family, y_col) {
        ft <- drmTMB::drmTMB(formula, data = dat, family = family,
                             engine = "tmb", missing = drop)
        fj <- drmTMB::drmTMB(formula, data = dat, family = family,
                             engine = "julia", missing = drop)
        fd_t <- drmTMB::fitted_distribution(ft)
        fd_j <- drmTMB::fitted_distribution(fj)
        fd_t_nd <- drmTMB::fitted_distribution(ft, newdata = fresh)
        fd_j_nd <- drmTMB::fitted_distribution(fj, newdata = fresh)
        y_obs <- dat[[y_col]][!is.na(dat[[y_col]])]
        qt <- stats::predict(ft, type = "quantile", prob = prob)
        qj <- stats::predict(fj, type = "quantile", prob = prob)
        qt_nd <- stats::predict(ft, newdata = fresh, type = "quantile", prob = prob)
        qj_nd <- stats::predict(fj, newdata = fresh, type = "quantile", prob = prob)

        mixture_q <- function(fd_obj) {
          vapply(
            prob,
            function(p) {
              frac <- pmin(pmax((p - fd_obj$params$zi) / (1 - fd_obj$params$zi), 0), 1)
              if (identical(fd_obj$model_type, "zi_poisson")) {
                stats::qpois(frac, lambda = fd_obj$params$mu)
              } else {
                stats::qnbinom(frac, size = 1 / fd_obj$params$sigma^2, mu = fd_obj$params$mu)
              }
            },
            numeric(nrow(fd_obj$params))
          )
        }
        base_q <- if (identical(fd_j$model_type, "zi_poisson")) {
          stats::qpois(0.025, lambda = fd_j$params$mu)
        } else {
          stats::qnbinom(0.5, size = 1 / fd_j$params$sigma^2, mu = fd_j$params$mu)
        }
        check_col <- if (identical(fd_j$model_type, "zi_poisson")) 1L else 2L

        list(
          model_type_t = fd_t$model_type,
          model_type_j = fd_j$model_type,
          model_type_j_nd = fd_j_nd$model_type,
          atoms_j = fd_j$atoms,
          has_zi_j = "zi" %in% names(fd_j$params),
          has_zi_j_nd = "zi" %in% names(fd_j_nd$params),
          max_abs_d = max(abs(fd_j$d(y_obs) - fd_t$d(y_obs))),
          max_abs_p = max(abs(fd_j$p(y_obs) - fd_t$p(y_obs))),
          max_abs_d_nd = max(abs(fd_j_nd$d(c(0, 1, 5, 12)) - fd_t_nd$d(c(0, 1, 5, 12)))),
          max_abs_p_nd = max(abs(fd_j_nd$p(c(0, 1, 5, 12)) - fd_t_nd$p(c(0, 1, 5, 12)))),
          max_abs_q = max(abs(qj - qt)),
          max_abs_q_nd = max(abs(qj_nd - qt_nd)),
          max_abs_q_self = max(abs(unname(qj[, ]) - unname(mixture_q(fd_j)))),
          max_abs_q_nd_self = max(abs(unname(qj_nd[, ]) - unname(mixture_q(fd_j_nd)))),
          differs_from_base = sum(unname(qj[, check_col]) != base_q)
        )
      }

      list(
        zi_poisson = run_pair(drmTMB::bf(yp ~ x, zi ~ z), stats::poisson(), "yp"),
        zi_nbinom2 = run_pair(drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z), drmTMB::nbinom2(), "yn")
      )
    },
    args = list(pkg = pkg, jl_path = jl_path),
    error = "stack"
  )

  for (nm in c("zi_poisson", "zi_nbinom2")) {
    cell <- res[[nm]]
    expect_identical(cell$model_type_j, nm, info = nm)
    expect_identical(cell$model_type_j, cell$model_type_t, info = nm)
    expect_identical(cell$model_type_j_nd, nm, info = nm)
    expect_identical(cell$atoms_j, c(0), info = nm)
    expect_true(cell$has_zi_j, info = nm)
    expect_true(cell$has_zi_j_nd, info = nm)
    expect_lt(cell$max_abs_d, 1e-4)
    expect_lt(cell$max_abs_p, 1e-4)
    expect_lt(cell$max_abs_d_nd, 1e-4)
    expect_lt(cell$max_abs_p_nd, 1e-4)
    expect_lt(cell$max_abs_q, 1e-6)
    expect_lt(cell$max_abs_q_nd, 1e-6)
    expect_equal(cell$max_abs_q_self, 0)
    expect_equal(cell$max_abs_q_nd_self, 0)
    expect_gt(cell$differs_from_base, 0L)
  }
})
