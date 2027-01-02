# Regression coverage for Julia-engine `predict(..., dpar = "zi")` on
# Zero-inflated Poisson and NB2 non-RE fits (Refs #2269).
#
# The bridge stores the base count family ("poisson" / "nbinom2") in
# `object$model$model_type` because DRM.jl treats `zi` as a formula dpar rather
# than a separate family tag. `predict.drmTMB_julia()` must resolve `zi` on its
# canonical logit link without mutating the stored fit or disturbing seeded
# simulation.

zi_predict_repro_data <- function() {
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
  dat
}

make_zi_julia_stub <- function(
  formula,
  family,
  model_type,
  data,
  coefficients,
  include_model = TRUE
) {
  out <- list(
    formula = formula,
    family = family,
    data = data,
    coefficients = coefficients,
    engine = "julia"
  )
  if (isTRUE(include_model)) {
    out$model <- list(model_type = model_type, dpars = names(coefficients))
  }
  structure(out, class = "drmTMB_julia")
}

test_that("predict(dpar = 'zi') works on constructed Julia ZIP and ZINB2 fits", {
  dat <- zi_predict_repro_data()
  dat_drop <- dat[stats::complete.cases(dat[, c("yp", "yn", "x", "z")]), , drop = FALSE]

  beta_mu <- c("(Intercept)" = 2.01, x = 0.49)
  beta_sigma <- c("(Intercept)" = 1.38, x = 0.32)
  beta_zi <- c("(Intercept)" = -0.92, z = 0.66)

  zip <- make_zi_julia_stub(
    formula = drmTMB::bf(yp ~ x, zi ~ z),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat_drop,
    coefficients = list(mu = beta_mu, zi = beta_zi)
  )
  zinb <- make_zi_julia_stub(
    formula = drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = dat_drop,
    coefficients = list(mu = beta_mu, sigma = beta_sigma, zi = beta_zi)
  )

  expected_link <- unname(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * dat_drop$z)
  expected_resp <- stats::plogis(expected_link)

  nd <- data.frame(x = c(-1.2, 0.0, 1.4), z = c(-1, 0, 1))
  nd_zi_only <- data.frame(z = c(-1, 0, 1))
  nd_link <- unname(beta_zi[["(Intercept)"]] + beta_zi[["z"]] * nd$z)
  nd_resp <- stats::plogis(nd_link)

  for (fit in list(zip, zinb)) {
    # Stored rows: link, response, and default type = "response"
    zi_link <- stats::predict(fit, dpar = "zi", type = "link")
    zi_resp <- stats::predict(fit, dpar = "zi", type = "response")
    zi_default <- stats::predict(fit, dpar = "zi")

    expect_length(zi_link, nrow(dat_drop))
    expect_equal(zi_link, expected_link, tolerance = 1e-12)
    expect_equal(zi_resp, expected_resp, tolerance = 1e-12)
    expect_identical(zi_default, zi_resp)
    expect_true(all(zi_resp > 0 & zi_resp < 1))

    # Fresh rows: full newdata and zi-only newdata
    expect_equal(
      stats::predict(fit, newdata = nd, dpar = "zi", type = "link"),
      nd_link,
      tolerance = 1e-12
    )
    expect_equal(
      stats::predict(fit, newdata = nd, dpar = "zi", type = "response"),
      nd_resp,
      tolerance = 1e-12
    )
    expect_equal(
      stats::predict(fit, newdata = nd_zi_only, dpar = "zi", type = "response"),
      nd_resp,
      tolerance = 1e-12
    )

    # Default dpar remains mu and mu predictions are unaffected
    expect_equal(
      stats::predict(fit),
      exp(unname(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * dat_drop$x)),
      tolerance = 1e-12
    )
  }

  # NB2 sigma predictions remain intact
  expect_equal(
    stats::predict(zinb, dpar = "sigma", type = "link"),
    unname(beta_sigma[["(Intercept)"]] + beta_sigma[["x"]] * dat_drop$x),
    tolerance = 1e-12
  )
  expect_equal(
    stats::predict(zinb, newdata = nd, dpar = "sigma", type = "response"),
    exp(unname(beta_sigma[["(Intercept)"]] + beta_sigma[["x"]] * nd$x)),
    tolerance = 1e-12
  )

  # Original stored base model_type is not mutated
  expect_identical(zip$model$model_type, "poisson")
  expect_identical(zinb$model$model_type, "nbinom2")

  # Seeded simulation keeps working and stays reproducible
  sim_zip_1 <- stats::simulate(zip, nsim = 2L, seed = 178L)
  sim_zip_2 <- stats::simulate(zip, nsim = 2L, seed = 178L)
  expect_identical(dim(sim_zip_1), c(nrow(dat_drop), 2L))
  expect_false(anyNA(sim_zip_1))
  expect_identical(sim_zip_1, sim_zip_2)

  sim_zinb_1 <- stats::simulate(zinb, nsim = 2L, seed = 178L)
  sim_zinb_2 <- stats::simulate(zinb, nsim = 2L, seed = 178L)
  expect_identical(dim(sim_zinb_1), c(nrow(dat_drop), 2L))
  expect_false(anyNA(sim_zinb_1))
  expect_identical(sim_zinb_1, sim_zinb_2)
})

test_that("predict(dpar = 'zi') preserves factor contrasts and handles legacy stubs without model_type", {
  dat <- data.frame(
    y = c(0L, 0L, 3L, 5L, 0L, 4L),
    x = c(-1, -0.5, 0, 0.5, 1, 1.5),
    grp = factor(c("a", "b", "a", "b", "c", "c"))
  )
  beta_zi <- c("(Intercept)" = -0.8, grpb = 0.5, grpc = -0.3)

  legacy_zip <- make_zi_julia_stub(
    formula = drmTMB::bf(y ~ x, zi ~ grp),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefficients = list(
      mu = c("(Intercept)" = 1.1, x = 0.2),
      zi = beta_zi
    ),
    include_model = FALSE
  )
  legacy_zinb <- make_zi_julia_stub(
    formula = drmTMB::bf(y ~ x, sigma ~ 1, zi ~ grp),
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = dat,
    coefficients = list(
      mu = c("(Intercept)" = 1.1, x = 0.2),
      sigma = c("(Intercept)" = 0.4),
      zi = beta_zi
    ),
    include_model = FALSE
  )

  nd <- data.frame(grp = factor(c("c", "a", "b"), levels = c("a", "b", "c")))
  expected_nd_link <- c(-0.8 - 0.3, -0.8, -0.8 + 0.5)

  for (fit in list(legacy_zip, legacy_zinb)) {
    expect_equal(
      stats::predict(fit, newdata = nd, dpar = "zi", type = "link"),
      expected_nd_link,
      tolerance = 1e-12
    )
    expect_equal(
      stats::predict(fit, newdata = nd, dpar = "zi", type = "response"),
      stats::plogis(expected_nd_link),
      tolerance = 1e-12
    )
  }
})

test_that("constructed Julia zi predictions match native TMB fits on dropped-response data", {
  dat <- zi_predict_repro_data()
  nd <- data.frame(x = c(-1.5, 0.0, 1.5), z = c(-1, 0, 1))

  tmb_zip <- drmTMB::drmTMB(
    drmTMB::bf(yp ~ x, zi ~ z),
    data = dat,
    family = stats::poisson(),
    missing = drmTMB::miss_control(response = "drop")
  )
  tmb_zinb <- drmTMB::drmTMB(
    drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
    data = dat,
    family = drmTMB::nbinom2(),
    missing = drmTMB::miss_control(response = "drop")
  )

  julia_zip <- make_zi_julia_stub(
    formula = tmb_zip$formula,
    family = stats::poisson(),
    model_type = "poisson",
    data = tmb_zip$data,
    coefficients = tmb_zip$coefficients
  )
  julia_zinb <- make_zi_julia_stub(
    formula = tmb_zinb$formula,
    family = drmTMB::nbinom2(),
    model_type = "nbinom2",
    data = tmb_zinb$data,
    coefficients = tmb_zinb$coefficients
  )

  for (pair in list(list(tmb = tmb_zip, julia = julia_zip), list(tmb = tmb_zinb, julia = julia_zinb))) {
    for (tp in c("link", "response")) {
      expect_equal(
        stats::predict(pair$julia, dpar = "zi", type = tp),
        stats::predict(pair$tmb, dpar = "zi", type = tp),
        tolerance = 1e-12
      )
      expect_equal(
        stats::predict(pair$julia, newdata = nd, dpar = "zi", type = tp),
        stats::predict(pair$tmb, newdata = nd, dpar = "zi", type = tp),
        tolerance = 1e-12
      )
    }
  }
})

test_that("zi model-type normalization keeps plain count guards, RE refusal, and zi quantiles", {
  dat <- data.frame(
    y = c(0L, 1L, 0L, 4L),
    x = c(-1, 0, 1, 2),
    z = c(-1, 0, 1, 0),
    g = factor(c("a", "a", "b", "b"))
  )

  # Plain Poisson without zi formula still refuses a stray zi coefficient block
  plain_pois <- make_zi_julia_stub(
    formula = drmTMB::bf(y ~ x),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.2), zi = c("(Intercept)" = 0))
  )
  expect_error(
    stats::predict(plain_pois, dpar = "zi"),
    "canonical prediction link"
  )

  # Random effect on zi still refuses stored conditional prediction while
  # population-level newdata prediction works
  re_zip <- make_zi_julia_stub(
    formula = drmTMB::bf(y ~ x, zi ~ z + (1 | g)),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefficients = list(
      mu = c("(Intercept)" = 0.5, x = 0.2),
      zi = c("(Intercept)" = -0.4, z = 0.3)
    )
  )
  expect_error(
    stats::predict(re_zip, dpar = "zi"),
    "did not retain its random-effect payload"
  )
  expect_equal(
    stats::predict(re_zip, newdata = data.frame(z = c(-1, 1)), dpar = "zi", type = "response"),
    stats::plogis(c(-0.7, -0.1)),
    tolerance = 1e-12
  )

  # Quantile prediction sees the zero-inflated distribution rather than plain Poisson
  high_zi_zip <- make_zi_julia_stub(
    formula = drmTMB::bf(y ~ x, zi ~ 1),
    family = stats::poisson(),
    model_type = "poisson",
    data = dat,
    coefficients = list(
      mu = c("(Intercept)" = 3.0, x = 0.0),
      zi = c("(Intercept)" = 2.0)
    )
  )
  q_med <- stats::predict(high_zi_zip, type = "quantile", prob = 0.5)
  expect_equal(unname(q_med[, 1L]), rep(0, nrow(dat)))
})

test_that("live Julia ZIP and ZINB2 fits match TMB on predict(dpar = 'zi') and simulate()", {
  drm_skip_live_julia()
  testthat::skip_if_not_installed("JuliaCall")

  dat <- zi_predict_repro_data()
  nd <- data.frame(x = c(-1.5, 0.0, 1.5), z = c(-1, 0, 1))
  miss <- drmTMB::miss_control(response = "drop")

  zip_j <- drmTMB::drmTMB(
    drmTMB::bf(yp ~ x, zi ~ z),
    data = dat,
    family = stats::poisson(),
    engine = "julia",
    missing = miss
  )
  zip_t <- drmTMB::drmTMB(
    drmTMB::bf(yp ~ x, zi ~ z),
    data = dat,
    family = stats::poisson(),
    missing = miss
  )

  zinb_j <- drmTMB::drmTMB(
    drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
    data = dat,
    family = drmTMB::nbinom2(),
    engine = "julia",
    missing = miss
  )
  zinb_t <- drmTMB::drmTMB(
    drmTMB::bf(yn ~ x, sigma ~ x, zi ~ z),
    data = dat,
    family = drmTMB::nbinom2(),
    missing = miss
  )

  for (pair in list(list(j = zip_j, t = zip_t), list(j = zinb_j, t = zinb_t))) {
    for (tp in c("link", "response")) {
      expect_equal(
        stats::predict(pair$j, dpar = "zi", type = tp),
        stats::predict(pair$t, dpar = "zi", type = tp),
        tolerance = 1e-4
      )
      expect_equal(
        stats::predict(pair$j, newdata = nd, dpar = "zi", type = tp),
        stats::predict(pair$t, newdata = nd, dpar = "zi", type = tp),
        tolerance = 1e-4
      )
    }
    sim1 <- stats::simulate(pair$j, nsim = 2L, seed = 178L)
    sim2 <- stats::simulate(pair$j, nsim = 2L, seed = 178L)
    expect_identical(dim(sim1), c(238L, 2L))
    expect_false(anyNA(sim1))
    expect_identical(sim1, sim2)
  }
})
