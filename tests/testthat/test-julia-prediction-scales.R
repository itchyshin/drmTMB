# Prediction-scale contracts for a Julia-bridge object.  These fixtures contain
# only post-marshalling R payloads, so they do not need JuliaCall or a fitted
# engine.

julia_prediction_scale_fixture <- function(
  formula,
  model_type = "gaussian",
  data,
  coefficients,
  dpars = NULL,
  fitted = NULL
) {
  structure(
    list(
      formula = formula,
      family = switch(
        model_type,
        gaussian = stats::gaussian(),
        gamma = stats::Gamma(link = "log"),
        poisson = stats::poisson(),
        stats::gaussian()
      ),
      model = list(model_type = model_type),
      data = data,
      coefficients = coefficients,
      dpars = dpars,
      fitted = fitted,
      engine = "julia"
    ),
    class = "drmTMB_julia"
  )
}

test_that("stored fixed-effect dpars use their canonical link scale", {
  dat <- data.frame(y = c(1, 2), x = c(-1, 1))
  eta <- c(-0.4, 0.7)
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gamma", dat,
    coefficients = list(mu = c("(Intercept)" = 0.15, x = 0.55),
                        sigma = c("(Intercept)" = -0.2)),
    dpars = list(mu = exp(eta), sigma = rep(exp(-0.2), 2L)),
    # A legacy response slot must not override the per-dpar bridge payload.
    fitted = rep(99, 2L)
  )

  expect_equal(predict(fit, dpar = "mu", type = "response"), exp(eta))
  expect_equal(predict(fit, dpar = "mu", type = "link"), eta)
  expect_equal(predict(fit, dpar = "sigma", type = "link"), rep(-0.2, 2L))
})

test_that("Gaussian sigma supports fixed-effect newdata predictions", {
  dat <- data.frame(y = c(-1, 0, 1), x = c(-1, 0, 1))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ x), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.3, x = 0.4),
                        sigma = c("(Intercept)" = -0.2, x = 0.5)),
    dpars = list(mu = c(-0.1, 0.3, 0.7), sigma = exp(c(-0.7, -0.2, 0.3)))
  )
  nd <- data.frame(x = c(-2, 0, 2))
  expected_link <- -0.2 + 0.5 * nd$x

  expect_equal(predict(fit, newdata = nd, dpar = "sigma", type = "link"), expected_link)
  expect_equal(predict(fit, newdata = nd, dpar = "sigma", type = "response"), exp(expected_link))
  expect_error(
    predict(fit, newdata = data.frame(x = NA_real_), dpar = "sigma"),
    "finite, non-missing"
  )
})

test_that("omitted default atom formula is admitted only for intercept-only coefficients", {
  dat <- data.frame(y = c(-1, 0, 1), x = c(-1, 0, 1))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.3, x = 0.4),
                        sigma = c("(Intercept)" = -0.6)),
    dpars = list(mu = c(-0.1, 0.3, 0.7), sigma = rep(exp(-0.6), 3L))
  )

  expect_equal(
    predict(fit, newdata = data.frame(x = c(4, -2)), dpar = "sigma", type = "link"),
    rep(-0.6, 2L)
  )
  fit$coefficients$sigma <- c("(Intercept)" = -0.6, x = 0.1)
  expect_error(
    predict(fit, newdata = data.frame(x = 1), dpar = "sigma"),
    "formula entry|intercept"
  )
})

test_that("newdata preserves factor and no-intercept scale designs", {
  dat <- data.frame(
    y = c(-1, 0, 1, 2),
    x = c(-2, -1, 1, 2),
    g = factor(c("a", "b", "a", "b"), levels = c("a", "b"))
  )
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ 0 + x, sigma ~ 0 + g), "gaussian", dat,
    coefficients = list(mu = c(x = 0.5), sigma = c(ga = -0.7, gb = 0.2)),
    dpars = list(mu = 0.5 * dat$x, sigma = exp(ifelse(dat$g == "a", -0.7, 0.2)))
  )
  nd <- data.frame(x = c(1, -1), g = factor(c("b", "a"), levels = c("a", "b")))

  expect_equal(predict(fit, newdata = nd, dpar = "mu", type = "link"), c(0.5, -0.5))
  expect_equal(predict(fit, newdata = nd, dpar = "sigma", type = "link"), c(0.2, -0.7))
})

test_that("stored structured predictions refuse an absent conditional payload", {
  dat <- data.frame(y = c(1, 2), x = c(-1, 1))
  formula <- list(entries = list(
    list(dpar = "mu", rhs = quote(0 + x), structured = list(list(type = "phylo"))),
    list(dpar = "sigma", rhs = quote(1), structured = list())
  ))
  fit <- julia_prediction_scale_fixture(
    formula, "gaussian", dat,
    coefficients = list(mu = c(x = 0.5), sigma = c("(Intercept)" = -0.2)),
    dpars = list(mu = c(-0.5, 0.5), sigma = rep(exp(-0.2), 2L))
  )

  expect_error(predict(fit, dpar = "mu", type = "response"), "conditional.*retain")
  expect_error(predict(fit, dpar = "mu", type = "link"), "conditional.*retain")
})

test_that("ordinary random effects are stripped for newdata and refused when stored", {
  dat <- data.frame(
    y = c(1, 2, 3, 4), x = c(-2, -1, 1, 2),
    g = factor(c("a", "a", "b", "b"))
  )
  formula <- list(entries = list(
    list(dpar = "mu", rhs = quote(0 + x + (1 | g)), structured = list()),
    list(dpar = "sigma", rhs = quote(1), structured = list())
  ))
  fit <- julia_prediction_scale_fixture(
    formula, "gaussian", dat,
    coefficients = list(mu = c(x = 0.5), sigma = c("(Intercept)" = -0.2))
  )

  expect_equal(
    predict(fit, newdata = data.frame(x = c(-1, 3)), dpar = "mu", type = "link"),
    c(-0.5, 1.5)
  )
  expect_error(predict(fit, dpar = "mu"), "conditional.*retain")
})

test_that("known sampling covariance markers are not fixed predictors", {
  dat <- data.frame(
    y = c(-1, 0, 1), x = c(-1, 0, 1), z = c(0, 1, 2),
    v = c(0.1, 0.2, 0.4)
  )
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x + meta_V(V = v), sigma ~ z), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.2, x = 0.5),
                        sigma = c("(Intercept)" = -0.4, z = 0.3))
  )
  nd <- data.frame(x = c(-2, 3), z = c(1, 4))

  expect_equal(predict(fit, dpar = "mu", type = "link"), c(-0.3, 0.2, 0.7))
  expect_equal(predict(fit, newdata = nd, dpar = "mu", type = "link"), c(-0.8, 1.7))
  expect_equal(predict(fit, dpar = "sigma", type = "response"), exp(-0.4 + 0.3 * dat$z))
  expect_equal(predict(fit, newdata = nd, dpar = "sigma", type = "response"), exp(-0.4 + 0.3 * nd$z))

  # `meta_known_V()` remains the deprecated compatibility alias. It must be
  # stripped through the shared parser predicate too, including fresh data
  # without a known-variance column.
  fit$formula <- suppressWarnings(
    drmTMB::bf(y ~ x + meta_known_V(V = v), sigma ~ z)
  )
  expect_equal(predict(fit, newdata = nd, dpar = "mu", type = "link"), c(-0.8, 1.7))
})

test_that("stored lognormal mu and guarded rho use coefficient-scale contracts", {
  dat <- data.frame(y = c(1, 2), x = c(-1, 1))
  lognormal_fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "lognormal", dat,
    coefficients = list(mu = c("(Intercept)" = 0.2, x = 0.4),
                        sigma = c("(Intercept)" = -0.3)),
    # DRM.jl's raw lognormal mu payload is exp(eta); native dpar = mu is eta.
    dpars = list(mu = exp(c(-0.2, 0.6)), sigma = rep(exp(-0.3), 2L))
  )
  expect_equal(predict(lognormal_fit, dpar = "mu", type = "link"), c(-0.2, 0.6))
  expect_equal(predict(lognormal_fit, dpar = "mu", type = "response"), c(-0.2, 0.6))

  rho_formula <- list(entries = list(
    list(dpar = "rho12", rhs = quote(1), structured = list())
  ))
  rho_fit <- julia_prediction_scale_fixture(
    rho_formula, "biv_gaussian", dat,
    coefficients = list(rho12 = c("(Intercept)" = 0.5)),
    dpars = list(rho12 = tanh(0.5))
  )
  expect_equal(predict(rho_fit, dpar = "rho12", type = "link"), rep(0.5, 2L))
  expect_equal(
    predict(rho_fit, dpar = "rho12", type = "response"),
    rep(0.999999 * tanh(0.5), 2L)
  )
})

test_that("legacy objects infer only verified family metadata and refuse offsets", {
  dat <- data.frame(y = c(1, 2), x = c(-1, 1))
  legacy <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.2, x = 0.5),
                        sigma = c("(Intercept)" = -0.4))
  )
  legacy$model <- NULL
  expect_equal(predict(legacy, dpar = "mu", type = "link"), c(-0.3, 0.7))

  legacy$formula <- drmTMB::bf(y ~ x + offset(x), sigma ~ 1)
  expect_error(predict(legacy, dpar = "mu"), "offset")
})

test_that("unsupported non-dpar coefficient blocks refuse prediction", {
  dat <- data.frame(y = c(1, 2), x = c(-1, 1))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gamma", dat,
    coefficients = list(mu = c("(Intercept)" = 0.2, x = 0.5),
                        sigma = c("(Intercept)" = -0.2)),
    dpars = NULL,
    fitted = c(1, 2)
  )
  fit$coefficients$sd_group <- c("(Intercept)" = 0.1)

  expect_error(predict(fit, dpar = "sd_group", type = "link"), "canonical prediction link")
})

test_that("simulate() on a stored Gaussian fixed-effect Julia fit does not need TMB designs", {
  n <- 4000L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ x), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.3, x = 0.4),
                        sigma = c("(Intercept)" = -0.2, x = 0.5)),
    dpars = list(mu = 0.3 + 0.4 * dat$x, sigma = exp(-0.2 + 0.5 * dat$x))
  )

  draws <- simulate(fit, nsim = 2L, seed = 1L)
  expect_equal(dim(draws), c(n, 2L))
  expect_false(anyNA(draws))
  expect_identical(draws, simulate(fit, nsim = 2L, seed = 1L))
  # Draws centre on the stored mu and have the stored sigma(x) spread.
  z <- (draws[[1L]] - (0.3 + 0.4 * dat$x)) / exp(-0.2 + 0.5 * dat$x)
  expect_lt(abs(mean(z)), 0.1)
  expect_lt(abs(stats::sd(z) - 1), 0.1)
})

test_that("simulate() on a stored zero-inflated Poisson Julia fit draws structural zeros", {
  n <- 4000L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, zi ~ 1), "poisson", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        zi = c("(Intercept)" = stats::qlogis(0.4))),
    dpars = list(mu = exp(0.5 + 0.3 * dat$x), zi = rep(0.4, n))
  )

  draws <- simulate(fit, nsim = 1L, seed = 1L)[[1L]]
  p0 <- 0.4 + 0.6 * mean(exp(-exp(0.5 + 0.3 * dat$x)))
  expect_lt(abs(mean(draws == 0) - p0), 0.03)
})

test_that("stored Julia fixed-effect simulate() returns n x nsim draws, reproducible by seed, for count and positive families", {
  n <- 50L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  check_shape <- function(fit, nsim = 3L) {
    a <- simulate(fit, nsim = nsim, seed = 11L)
    expect_equal(dim(a), c(n, nsim))
    expect_identical(names(a), paste0("sim_", seq_len(nsim)))
    expect_false(anyNA(a))
    expect_identical(a, simulate(fit, nsim = nsim, seed = 11L))
    expect_false(identical(a, simulate(fit, nsim = nsim, seed = 12L)))
    expect_equal(dim(simulate(fit, nsim = 1L, seed = 11L)), c(n, 1L))
    a
  }
  mu_pois <- exp(0.5 + 0.3 * dat$x)

  # Gaussian
  g <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.3, x = 0.4),
                        sigma = c("(Intercept)" = -0.2)),
    dpars = list(mu = 0.3 + 0.4 * dat$x, sigma = rep(exp(-0.2), n))
  )
  check_shape(g)

  # Poisson without `zi ~`: plain counts, no structural zeros added.
  p <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x), "poisson", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3)),
    dpars = list(mu = mu_pois)
  )
  pd <- check_shape(p)
  expect_true(all(unlist(pd) >= 0 & unlist(pd) == round(unlist(pd))))

  # Zero-inflated Poisson: same data scale, more zeros than plain Poisson.
  zp <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, zi ~ 1), "poisson", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        zi = c("(Intercept)" = stats::qlogis(0.4))),
    dpars = list(mu = mu_pois, zi = rep(0.4, n))
  )
  zd <- check_shape(zp, nsim = 200L)
  expect_gt(mean(unlist(zd) == 0), mean(unlist(pd) == 0) + 0.1)

  # Gamma: positive draws.
  gm <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gamma", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        sigma = c("(Intercept)" = -0.5)),
    dpars = list(mu = mu_pois, sigma = rep(exp(-0.5), n))
  )
  gd <- check_shape(gm)
  expect_true(all(unlist(gd) > 0))
})

test_that("stored Julia zero-inflated NB2 simulate() draws structural zeros", {
  n <- 4000L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  mu <- exp(0.5 + 0.3 * dat$x)
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1, zi ~ 1), "nbinom2", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        sigma = c("(Intercept)" = log(2)),
                        zi = c("(Intercept)" = stats::qlogis(0.4))),
    dpars = list(mu = mu, sigma = rep(2, n), zi = rep(0.4, n))
  )
  fit$family <- drmTMB::nbinom2()
  draws <- simulate(fit, nsim = 1L, seed = 1L)[[1L]]
  # Zero share should be zi + (1 - zi) * (plain NB2 zero share); same 0.03
  # tolerance as the ZIP test above.
  plain <- fit
  plain$formula <- drmTMB::bf(y ~ x, sigma ~ 1)
  plain_draws <- simulate(plain, nsim = 1L, seed = 1L)[[1L]]
  q <- mean(plain_draws == 0)
  expect_lt(abs(mean(draws == 0) - (0.4 + 0.6 * q)), 0.03)
})

test_that("simulate() refuses a stored Julia meta_V() fit without a known variance", {
  dat <- data.frame(y = c(-1, 0, 1), x = c(-1, 0, 1), v = c(1, 4, 9))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x + meta_V(V = v), sigma ~ 1), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.2, x = 0.5),
                        sigma = c("(Intercept)" = 0)),
    dpars = list(mu = 0.2 + 0.5 * dat$x, sigma = rep(1, 3L))
  )
  expect_error(simulate(fit, seed = 1L), "does not retain the known sampling variance")
})

test_that("simulate() on stored Julia hurdle fits draws the NB2 hurdle and refuses Poisson", {
  n <- 4000L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  mu <- exp(0.5 + 0.3 * dat$x)
  nb2 <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1, hu ~ 1), "nbinom2", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        sigma = c("(Intercept)" = log(0.5)),
                        hu = c("(Intercept)" = stats::qlogis(0.6))),
    dpars = list(mu = mu, sigma = rep(0.5, n), hu = rep(0.6, n))
  )
  nb2$family <- drmTMB::nbinom2()
  draws <- simulate(nb2, nsim = 1L, seed = 1L)[[1L]]
  # In a hurdle model the zero share is hu itself.
  expect_lt(abs(mean(draws == 0) - 0.6), 0.03)

  pois <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, hu ~ 1), "poisson", dat,
    coefficients = list(mu = c("(Intercept)" = 0.5, x = 0.3),
                        hu = c("(Intercept)" = stats::qlogis(0.6))),
    dpars = list(mu = mu, hu = rep(0.6, n))
  )
  expect_error(simulate(pois, seed = 1L), "hurdle Poisson")
})

test_that("simulate() still refuses Julia random-effect fits outside the supported routes", {
  re_stub <- function(model_type, rhs) {
    structure(
      list(
        model = list(model_type = model_type),
        formula = list(entries = list(list(
          dpar = "mu", rhs = rhs, structured = list()
        )))
      ),
      class = "drmTMB_julia"
    )
  }
  for (type in c("gaussian", "poisson", "nbinom2", "gamma")) {
    expect_error(
      simulate(re_stub(type, quote(x + (1 | g))), nsim = 2),
      "Marginal simulation is not implemented for this Julia random-effect model",
      fixed = TRUE,
      label = type
    )
  }
})

test_that("simulate() on live Julia fixed-effect and zero-inflated fits has the right shape and is seed-reproducible", {
  drm_skip_live_julia()
  set.seed(1807)
  n <- 120L
  dat <- data.frame(x = rnorm(n))
  dat$yg <- 0.5 + 0.3 * dat$x + rnorm(n)
  dat$yp <- stats::rpois(n, exp(0.5 + 0.3 * dat$x))
  dat$yz <- ifelse(stats::runif(n) < 0.4, 0L, dat$yp)
  fits <- list(
    gaussian = drmTMB(bf(yg ~ x, sigma ~ 1), data = dat, engine = "julia"),
    poisson = drmTMB(bf(yp ~ x), data = dat, family = poisson(), engine = "julia"),
    zip = drmTMB(bf(yz ~ x, zi ~ 1), data = dat, family = poisson(), engine = "julia")
  )
  for (nm in names(fits)) {
    a <- simulate(fits[[nm]], nsim = 3L, seed = 7L)
    expect_equal(dim(a), c(n, 3L), label = nm)
    expect_false(anyNA(a), label = nm)
    expect_identical(a, simulate(fits[[nm]], nsim = 3L, seed = 7L), label = nm)
  }
  expect_gt(
    mean(unlist(simulate(fits$zip, nsim = 50L, seed = 7L)) == 0),
    mean(unlist(simulate(fits$poisson, nsim = 50L, seed = 7L)) == 0)
  )
})

test_that("simulate() on a stored Julia fit is NA where the response was missing", {
  n <- 40L
  dat <- data.frame(y = rep(0, n), x = seq(-1, 1, length.out = n))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(y ~ x, sigma ~ 1), "gaussian", dat,
    coefficients = list(mu = c("(Intercept)" = 0.3, x = 0.4),
                        sigma = c("(Intercept)" = -0.2))
  )
  complete <- simulate(fit, nsim = 2L, seed = 1L)
  expect_false(anyNA(complete))

  gone <- c(3L, 17L)
  fit$data$y[gone] <- NA
  expected <- complete
  expected[gone, ] <- NA
  expect_identical(simulate(fit, nsim = 2L, seed = 1L), expected)
  expect_identical(simulate(fit, nsim = 2L, seed = 1L, re.form = NA), expected)

  # A mask the fit already carries (joint mi() fits) is not rebuilt.
  fit$missing_data <- list(
    response_policy = "include", observed_y = seq_len(n) != 5L
  )
  expect_identical(which(is.na(simulate(fit, seed = 1L)[[1L]])), 5L)
})

test_that("simulate() on a stored bivariate Julia fit masks each response separately", {
  n <- 40L
  dat <- data.frame(
    y1 = rep(0, n), y2 = rep(0, n), x = seq(-1, 1, length.out = n)
  )
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(
      mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1
    ),
    "biv_gaussian", dat,
    coefficients = list(
      mu1 = c("(Intercept)" = 0.1, x = 0.2),
      mu2 = c("(Intercept)" = 0.3, x = -0.2),
      sigma1 = c("(Intercept)" = -0.3), sigma2 = c("(Intercept)" = -0.1),
      rho12 = c("(Intercept)" = 0.2)
    )
  )
  complete <- simulate(fit, nsim = 2L, seed = 1L)
  expect_false(anyNA(complete))

  fit$data$y1[c(2L, 9L)] <- NA
  fit$data$y2[c(9L, 30L)] <- NA
  expected <- complete
  expected[c(2L, 9L), c("sim_1_y1", "sim_2_y1")] <- NA
  expected[c(9L, 30L), c("sim_1_y2", "sim_2_y2")] <- NA
  expect_identical(simulate(fit, nsim = 2L, seed = 1L), expected)
})

test_that("simulate() on a stored Julia cbind() fit is NA where either count was missing", {
  n <- 20L
  dat <- data.frame(s = rep(2, n), f = rep(3, n), x = seq(-1, 1, length.out = n))
  fit <- julia_prediction_scale_fixture(
    drmTMB::bf(cbind(s, f) ~ x), "binomial", dat,
    coefficients = list(mu = c("(Intercept)" = 0.1, x = 0.2))
  )
  fit$family <- stats::binomial()
  fit$model$trials <- rep(5, n)
  complete <- simulate(fit, nsim = 2L, seed = 1L)
  expect_false(anyNA(complete))

  fit$data$s[4L] <- NA
  fit$data$f[11L] <- NA
  expected <- complete
  expected[c(4L, 11L), ] <- NA
  # replicate() returns integer counts; masking with NA_real_ makes them double.
  expect_equal(simulate(fit, nsim = 2L, seed = 1L), expected)
})
