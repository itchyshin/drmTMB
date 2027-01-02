test_that("constant responses must be reproducible on the location link", {
  values <- c(lognormal = 2, skew_normal = -2, gamma = 3, beta = 0.25)
  targets <- c(log(2), -2, log(3), qlogis(0.25))
  x <- c(-1, 0, 1, 2, 3)
  for (i in seq_along(values)) {
    spec <- list(
      model_type = names(values)[i], y = c(rep(values[i], 3), -9, NA),
      weights = c(1, 1, 1, 0, 1), X = list(mu = cbind(x), sigma = matrix(1, 5)),
      offset = list(mu = targets[i] - x)
    )
    screen <- function() drmTMB:::drm_constant_response(list(model = spec))
    expect_identical(screen()$reason, "constant_response")
    spec$offset <- NULL
    expect_null(screen())
    spec$X$mu <- matrix(1, 5)
    expect_identical(screen()$reason, "constant_response")
    spec$X$sigma <- cbind(x)
    expect_null(screen())
    spec$X$sigma <- matrix(1, 5)
    spec$y[1] <- spec$y[1] + 0.01
    expect_null(screen())
  }
})

test_that("constant-response transformations respect the response support", {
  screen <- function(type, y) {
    drmTMB:::drm_constant_response(list(model = list(
      model_type = type, y = rep(y, 3), X = list(mu = matrix(1, 3))
    )))
  }
  expect_null(screen("lognormal", 0))
  expect_null(screen("gamma", -1))
  expect_null(screen("beta", 0))
  expect_null(screen("beta", 1))
  expect_null(screen("beta_binomial", 1))
})

test_that("only observed trials constrain beta-binomial separation", {
  x <- c(-1, 0, 1, 1, -1)
  fit <- list(model = list(
    model_type = "beta_binomial", X = list(mu = cbind(intercept = 1, x, twice = 2 * x)),
    y = c(0, 2, 4, 0, NA), trials = rep(4, 5), weights = c(1, 1, 1, 0, 1)
  ))
  hit <- drmTMB:::drm_glm_ray_screen(fit)
  expect_identical(hit$reason, "beta_binomial_separation")
  expect_identical(hit$flagged, c("x", "twice"))
  expect_true(hit$conclusive)
  row <- drmTMB:::check_mle_existence(fit)
  expect_identical(row$status, "warning")
  expect_match(row$message, "beta-binomial")
  expect_false(grepl("mspl", row$message))
  fit$model$weights[4] <- 1
  expect_null(drmTMB:::drm_glm_ray_screen(fit))
})

test_that("a fitted beta-binomial model exposes separation in check_drm", {
  d <- data.frame(x = rep(-1:1, each = 4), s = c(rep(0, 4), 1, 2, 3, 4, rep(5, 4)))
  fit <- suppressWarnings(drmTMB(
    bf(cbind(s, 5 - s) ~ x, sigma ~ 1), family = beta_binomial(), data = d,
    control = drm_control(se = FALSE)
  ))
  rows <- check_drm(fit)
  expect_identical(rows$value[rows$check == "mle_existence"], "beta_binomial_separation")
})

test_that("missing counts do not impose zero-count constraints", {
  for (type in c("poisson", "nbinom2")) {
    fit <- list(model = list(
      model_type = type, X = list(mu = cbind(x = c(-1, 1, 1))),
      y = c(0, NA, 2), weights = c(1, 1, NA)
    ))
    expect_identical(drmTMB:::drm_glm_ray_screen(fit)$flagged, "x")
    fit$model$weights <- c(0, 0, 0)
    expect_null(drmTMB:::drm_glm_ray_screen(fit))
  }
})

test_that("a proven ray can have an incomplete coefficient list", {
  testthat::local_mocked_bindings(
    drm_detect_separation = function(...) {
      list(separated = TRUE, flagged = 1L, conclusive = FALSE)
    },
    .package = "drmTMB"
  )
  fit <- list(model = list(model_type = "poisson", X = list(mu = cbind(x = 1)), y = 0))
  row <- drmTMB:::check_mle_existence(fit)
  expect_identical(row$status, "warning")
  expect_match(row$message, "incomplete")
})

test_that("constant continuous fits warn even without standard errors", {
  for (family in list(lognormal(), skew_normal(), Gamma(link = "log"), beta_family())) {
    fit <- suppressWarnings(drmTMB(
      bf(y ~ 1, sigma ~ 1), family = family, data = data.frame(y = rep(0.3, 15)),
      control = drm_control(se = FALSE, parallel = "none")
    ))
    row <- drmTMB:::check_mle_existence(fit)
    expect_identical(row$value, "constant_response")
    expect_identical(row$status, "warning")
  }
})

test_that("a lower clamp on an excluded observation cannot prove unboundedness", {
  # Reuse the Gaussian #1469 example from test-mle-existence.R.
  set.seed(as.integer(20261016405 %% 2^31), kind = "Mersenne-Twister",
           normal.kind = "Inversion", sample.kind = "Rejection")
  x <- rnorm(8)
  d <- data.frame(y = 1 + 0.5 * x + exp(-0.4 + 0.3 * x) * rnorm(8), x = x)
  fit <- suppressWarnings(drmTMB(bf(y ~ x, sigma ~ x), family = gaussian(), data = d))
  expect_identical(drmTMB:::drm_unbounded_location_scale(fit)$reason,
                   "unbounded_location_scale")
  log_sigma <- fit$obj$report(fit$tmb_state$last.par.best)$log_sigma
  keep <- log_sigma >= fit$model$tmb_data$logsigma_clamp[1]
  expect_true(any(keep) && any(!keep))
  fit$model$weights <- as.numeric(keep)
  expect_null(drmTMB:::drm_unbounded_location_scale(fit))
})

test_that("invalid constraints cannot certify separation or overlap", {
  detect <- drmTMB:::drm_detect_separation
  expect_false(detect(cbind(x = c(1, Inf)), 0:1, 1:0)$conclusive)
  expect_false(detect(cbind(x = 1:2), 1, 1:0)$conclusive)
  expect_false(detect(cbind(x = 1:2), 0:1, c(1, -1))$conclusive)
})

test_that("constant-response screen rejects mismatched mu offset lengths", {
  spec <- list(
    model_type = "gamma", y = rep(3, 5),
    X = list(mu = matrix(1, 5), sigma = matrix(1, 5)),
    offset = list(mu = c(0.1, 0.2))
  )
  expect_null(drmTMB:::drm_constant_response(list(model = spec)))
  spec$offset <- list(mu = 0.5)
  expect_identical(drmTMB:::drm_constant_response(list(model = spec))$reason, "constant_response")
})
