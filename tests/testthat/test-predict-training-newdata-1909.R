test_that("training newdata predicts conditionally for mu and sigma (#1909)", {
  skip_on_cran()
  set.seed(271127701)
  dat <- data.frame(
    y = rnorm(96),
    x = rnorm(96),
    z = rnorm(96),
    id = factor(rep(1:8, each = 12))
  )
  b <- rnorm(8, sd = 1)
  dat$y <- 0.2 + 0.3 * dat$x + b[as.integer(dat$id)] +
    rnorm(96, sd = exp(-0.2 + 0.1 * dat$z))
  fit <- drmTMB(
    bf(y ~ x + (1 | id), sigma ~ z + (1 | id)),
    family = gaussian(),
    data = dat,
    control = drm_control(se = FALSE, parallel = "none")
  )
  msgs <- capture_messages(
    predict(fit, newdata = dat, dpar = "mu")
  )
  expect_length(msgs, 1L)
  expect_match(msgs[[1]], "matches the training")
  d_mu <- max(abs(
    predict(fit, dpar = "mu") -
      suppressMessages(predict(fit, newdata = dat, dpar = "mu"))
  ))
  d_sg <- max(abs(
    predict(fit, dpar = "sigma") -
      suppressMessages(predict(fit, newdata = dat, dpar = "sigma"))
  ))
  expect_lt(d_mu, 1e-9)
  expect_lt(d_sg, 1e-9)
})