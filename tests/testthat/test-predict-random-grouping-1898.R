test_that("predict(newdata) rejects missing random-effect grouping levels", {
  set.seed(11261126)
  x1 <- stats::rnorm(50)
  d1 <- data.frame(
    y = stats::rpois(50, exp(0.5 + 0.3 * x1)),
    x = x1,
    g = factor(sample(1:5, 50, TRUE))
  )
  fit_re <- drmTMB(bf(y ~ x + (1 | g)), data = d1, family = poisson())
  nd_bad <- data.frame(x = 0, g = factor("NEW", levels = levels(d1$g)))
  expect_true(is.na(nd_bad$g))
  expect_error(
    predict(fit_re, newdata = nd_bad, type = "response"),
    "random-effect grouping column"
  )

  fit_fe <- drmTMB(bf(y ~ x + g), data = d1, family = poisson())
  expect_error(
    predict(fit_fe, newdata = nd_bad, type = "response"),
    "required predictor"
  )
})

test_that("predict(newdata) rejects unknown character random-effect grouping values", {
  set.seed(11261299)
  d <- data.frame(
    y = stats::rnorm(40),
    x = stats::rnorm(40),
    g = rep(c("a", "b", "c", "d"), 10),
    stringsAsFactors = FALSE
  )
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), data = d, family = gaussian())
  nd_bad <- data.frame(x = 0, g = "NEW")
  expect_error(
    predict(fit, newdata = nd_bad, dpar = "mu"),
    "random-effect grouping column"
  )
})

test_that("predict(newdata) rejects bad grouping for sigma random intercepts", {
  set.seed(11261300)
  d <- data.frame(
    y = stats::rnorm(60),
    x = stats::rnorm(60),
    z = stats::rnorm(60),
    id = factor(rep(1:6, each = 10))
  )
  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ z + (1 | id)),
    data = d,
    family = gaussian()
  )
  nd_mu_ok <- data.frame(x = 0, z = 0, id = factor("1", levels = levels(d$id)))
  expect_no_error(predict(fit, newdata = nd_mu_ok, dpar = "mu"))
  nd_sigma_bad <- data.frame(x = 0, z = 0, id = factor("9", levels = levels(d$id)))
  expect_true(is.na(nd_sigma_bad$id))
  expect_error(
    predict(fit, newdata = nd_sigma_bad, dpar = "sigma"),
    "random-effect grouping column"
  )
})

test_that("the unknown-group error names the value and needs no stored data", {
  set.seed(11261301)
  d <- data.frame(
    y = stats::rnorm(40),
    x = stats::rnorm(40),
    g = factor(rep(c("a", "b", "c", "d"), 10))
  )
  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1),
    data = d,
    control = drm_control(se = FALSE, keep_data = FALSE)
  )
  expect_null(fit$data)
  with_new_level <- data.frame(x = 0, g = factor("NEW", levels = c("a", "NEW")))
  for (nd in list(with_new_level, data.frame(x = 0, g = "NEW"))) {
    err <- expect_error(
      predict(fit, newdata = nd, dpar = "mu"),
      class = "drmTMB_newdata_group_level"
    )
    expect_match(conditionMessage(err), "Unknown level: \"NEW\"", fixed = TRUE)
  }
  expect_error(
    predict_parameters(fit, newdata = with_new_level, dpar = "mu"),
    class = "drmTMB_newdata_group_level"
  )

  population <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
  expect_equal(
    predict(fit, newdata = data.frame(x = 0, g = "a"), dpar = "mu"),
    population
  )
  # `sigma` has no random effect, so its predictions do not read `g`.
  expect_no_error(predict(fit, newdata = with_new_level, dpar = "sigma"))
})

test_that("numeric group ids are checked", {
  set.seed(11261302)
  d <- data.frame(
    y = stats::rnorm(40),
    x = stats::rnorm(40),
    g = rep(c(1, 2, 3, 100000), 10)
  )
  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1),
    data = d,
    control = drm_control(se = FALSE)
  )
  expect_no_error(predict(fit, newdata = data.frame(x = 0, g = 100000L)))
  expect_error(
    predict(fit, newdata = data.frame(x = 0, g = 5)),
    class = "drmTMB_newdata_group_level"
  )
})

test_that("date and date-time groups are checked by their labels", {
  set.seed(12251564)
  index <- rep(0:7, each = 6L)
  d <- data.frame(x = stats::rnorm(48))
  d$y <- 0.3 + 0.5 * d$x + stats::rnorm(8, sd = 0.6)[index + 1L] +
    stats::rnorm(48, sd = 0.4)
  groups <- list(
    as.Date("2026-05-01") + index,
    as.POSIXct("2026-05-01 06:30:00", tz = "UTC") + 3600 * index
  )
  for (g in groups) {
    d$g <- g
    fit <- drmTMB(
      bf(y ~ x + (1 | g), sigma ~ 1),
      data = d,
      control = drm_control(se = FALSE)
    )
    population <- predict(fit, newdata = data.frame(x = 0), dpar = "mu")
    new <- data.frame(x = 0, g = g[[1L]])
    expect_equal(predict(fit, newdata = new, dpar = "mu"), population)
    expect_equal(
      predict(fit, newdata = d, dpar = "mu"),
      predict(fit, newdata = d["x"], dpar = "mu")
    )
    new$g <- g[[1L]] + 1e7
    expect_error(
      predict(fit, newdata = new, dpar = "mu"),
      class = "drmTMB_newdata_group_level"
    )
  }
})

test_that("labelled bivariate covariance blocks are checked", {
  set.seed(11261303)
  n_id <- 30L
  id <- rep(seq_len(n_id), each = 8L)
  u <- matrix(stats::rnorm(4L * n_id, sd = 0.4), n_id)
  x <- stats::rnorm(length(id))
  d <- data.frame(
    x = x,
    id = factor(paste0("i", id)),
    y1 = 0.2 + 0.3 * x + u[id, 1L] + stats::rnorm(length(id), sd = exp(-0.5 + u[id, 3L])),
    y2 = -0.1 + 0.2 * x + u[id, 2L] + stats::rnorm(length(id), sd = exp(-0.5 + u[id, 4L]))
  )
  fit <- suppressWarnings(drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~ 1 + (1 | p | id),
      sigma2 = ~ 1 + (1 | p | id),
      rho12 = ~ 1
    ),
    family = biv_gaussian(),
    data = d,
    control = drm_control(se = FALSE)
  ))
  for (dpar in c("mu1", "mu2", "sigma1", "sigma2")) {
    expect_error(
      predict(fit, newdata = data.frame(x = 0, id = "NEW"), dpar = dpar),
      class = "drmTMB_newdata_group_level"
    )
  }
  expect_no_error(
    predict(fit, newdata = data.frame(x = 0, id = "NEW"), dpar = "rho12")
  )
})
