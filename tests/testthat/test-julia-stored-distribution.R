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
