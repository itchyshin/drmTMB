# fitted_distribution() on engine = "julia" fits, on hand-built stubs (no Julia).

stub_julia_fit <- function(formula, family, model_type, data, coefs,
                           extra = list()) {
  structure(
    c(
      list(
        formula = formula,
        family = family,
        model = list(model_type = model_type),
        data = data,
        coefficients = coefs,
        engine = "julia"
      ),
      extra
    ),
    class = "drmTMB_julia"
  )
}

test_that("an ordinal bridge fit builds its distribution from the location", {
  dat <- data.frame(x = c(-1.2, -0.1, 0.4, 1.3))
  eta <- 0.8 * dat$x
  cut <- c(-0.3, 0.5)
  # The bridge stores the expected category score as the fitted `mu`.
  p1 <- plogis(cut[[1]] - eta)
  p2 <- plogis(cut[[2]] - eta)
  score <- p1 + 2 * (p2 - p1) + 3 * (1 - p2)
  fit <- stub_julia_fit(
    drmTMB::bf(y ~ x), drmTMB::cumulative_logit(), "cumulative_logit", dat,
    list(mu = c(x = 0.8)),
    list(ordinal = list(cutpoints = cut), bridge = list(dpars = list(mu = score)))
  )

  for (newdata in list(NULL, dat)) {
    law <- fitted_distribution(fit, newdata = newdata)
    expect_equal(law$params$mu, eta)
    expect_equal(law$p(rep(1, 4)), p1)
    expect_equal(law$d(rep(2, 4)), p2 - p1)
  }
  # The response table still reports the expected score.
  expect_equal(predict_parameters(fit, dpar = "mu")$estimate, score)
})

test_that("a meta_V bridge fit does not return a density without V", {
  dat <- data.frame(x = c(-1, 0, 1), y = c(-0.2, 0.3, 0.9), v = c(0.1, 0.2, 0.3))
  fit <- stub_julia_fit(
    drmTMB::bf(y ~ x + meta_V(v), sigma ~ 1), stats::gaussian(), "gaussian", dat,
    list(mu = c("(Intercept)" = 0.3, x = 0.4), sigma = c("(Intercept)" = -0.2))
  )

  expect_error(fitted_distribution(fit), "fitted-row distribution is not available")

  new <- data.frame(x = c(0.4, -0.2), V = c(0.02, 0.12))
  law <- fitted_distribution(fit, newdata = new)
  expect_equal(law$params$V_known, new$V)
  expect_equal(
    law$d(c(0.1, 0.2)),
    stats::dnorm(c(0.1, 0.2), 0.3 + 0.4 * new$x, sqrt(exp(-0.2)^2 + new$V))
  )
  expect_error(fitted_distribution(fit, newdata = new["x"]), "column")
})
