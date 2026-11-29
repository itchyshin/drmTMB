test_that("unseen random-effect levels in newdata warn and predict at population level (#1991)", {
  skip_on_cran()
  set.seed(112962)
  sites <- paste0("s", 1:8)
  theta <- seq(0, pi, length.out = 8)
  coords <- data.frame(x = cos(theta), y = sin(theta), row.names = sites)
  site <- rep(sites, each = 5)
  ds <- data.frame(y = rnorm(40), x = rnorm(40), site = factor(site), g = factor(site))
  lv <- c(sites, "sNEW")
  nd_new <- data.frame(x = 0, site = factor("sNEW", levels = lv), g = factor("sNEW", levels = lv))
  nd_old <- data.frame(x = 0, site = factor("s1", levels = lv), g = factor("s1", levels = lv))

  fit_o <- drmTMB(bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), data = ds)
  expect_warning(
    p <- predict(fit_o, newdata = nd_new, dpar = "mu"),
    class = "drmTMB_newdata_unseen_re_level"
  )
  fixed <- unname(sum(fit_o$coefficients$mu[c("(Intercept)", "x")] * c(1, 0)))
  expect_equal(unname(p), fixed)
  expect_no_warning(predict(fit_o, newdata = nd_old, dpar = "mu"))
  expect_no_warning(predict(fit_o, newdata = nd_new[, "x", drop = FALSE], dpar = "mu"))

  fit_s <- drmTMB(bf(y ~ x + spatial(1 | site, coords = coords), sigma ~ 1),
                  family = gaussian(), data = ds)
  expect_warning(predict(fit_s, newdata = nd_new, dpar = "mu"),
                 class = "drmTMB_newdata_unseen_re_level")
  expect_no_warning(predict(fit_s, newdata = nd_old, dpar = "mu"))
})
