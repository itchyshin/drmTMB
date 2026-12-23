# A one-level fixed-effect factor must abort in drmTMB and name the column,
# before model.matrix()'s contrasts error (#1731). A factor that still has
# two or more levels present in the data keeps the existing fit.

test_that("one-level factor predictor aborts and names the column (#1731)", {
  d <- data.frame(y = stats::rnorm(12), f = factor(rep("a", 12)))
  err <- expect_error(
    drmTMB(bf(y ~ f), data = d, family = gaussian(), control = drm_control(se = FALSE)),
    class = "drmTMB_one_level_factor"
  )
  msg <- conditionMessage(err)
  expect_match(msg, "f", fixed = TRUE)
  expect_false(grepl("contrasts can be applied", msg, fixed = TRUE))

  d$y <- stats::rpois(12, 2)
  err_pois <- expect_error(
    drmTMB(bf(y ~ f), data = d, family = poisson(), control = drm_control(se = FALSE)),
    class = "drmTMB_one_level_factor"
  )
  expect_match(conditionMessage(err_pois), "f", fixed = TRUE)
  expect_false(grepl("contrasts can be applied", conditionMessage(err_pois), fixed = TRUE))
})

test_that("unused levels that leave one level abort and name the column (#1731)", {
  d <- data.frame(
    y = stats::rnorm(12),
    f = factor(rep("a", 12), levels = c("a", "b"))
  )
  err <- expect_error(
    drmTMB(bf(y ~ f), data = d, family = gaussian(), control = drm_control(se = FALSE)),
    class = "drmTMB_one_level_factor"
  )
  msg <- conditionMessage(err)
  expect_match(msg, "f", fixed = TRUE)
  expect_match(msg, "a", fixed = TRUE)
  expect_false(grepl("contrasts can be applied", msg, fixed = TRUE))
})

test_that("a one-value character predictor aborts and names the column (#1731)", {
  d <- data.frame(y = stats::rnorm(12), f = rep("a", 12))
  err <- expect_error(
    drmTMB(bf(y ~ f), data = d, family = gaussian(), control = drm_control(se = FALSE)),
    class = "drmTMB_one_level_factor"
  )
  expect_match(conditionMessage(err), "f", fixed = TRUE)
})

test_that("a two-level factor still fits (#1731)", {
  d <- data.frame(
    y = stats::rnorm(20),
    g = factor(rep(c("a", "b"), each = 10))
  )
  fit <- drmTMB(
    bf(y ~ g, sigma ~ 1),
    data = d,
    family = gaussian(),
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(nobs(fit), 20L)
})

test_that("a one-level column inside a function call still fits (#1731)", {
  set.seed(1731)
  n <- 60L
  d <- data.frame(
    x = stats::rnorm(n),
    f = factor(rep("a", n)),
    g = factor(rep(c("u", "v"), length.out = n)),
    ch = "a"
  )
  d$y <- 0.3 + 0.5 * d$x + stats::rnorm(n)
  loglik <- function(formula) {
    fit <- drmTMB(
      formula,
      data = d,
      family = gaussian(),
      control = drm_control(se = FALSE)
    )
    as.numeric(stats::logLik(fit))
  }
  by_g <- loglik(bf(y ~ g, sigma ~ 1))
  by_x <- loglik(bf(y ~ x, sigma ~ 1))
  expect_equal(loglik(bf(y ~ interaction(f, g), sigma ~ 1)), by_g, tolerance = 1e-8)
  expect_equal(loglik(bf(y ~ factor(paste(ch, g)), sigma ~ 1)), by_g, tolerance = 1e-8)
  # A constant offset only moves the intercept.
  expect_equal(
    loglik(bf(y ~ x + offset(ifelse(ch == "a", 0.1, 0)), sigma ~ 1)),
    by_x,
    tolerance = 1e-8
  )
  expect_equal(
    loglik(bf(y ~ x + offset(as.numeric(f)), sigma ~ 1)),
    by_x,
    tolerance = 1e-8
  )
})

test_that("a one-level factor in an interaction or without intercept aborts (#1731)", {
  set.seed(1731)
  d <- data.frame(y = stats::rnorm(12), x = stats::rnorm(12), f = factor(rep("a", 12)))
  formulas <- list(
    bf(y ~ x:f, sigma ~ 1),
    bf(y ~ x * f, sigma ~ 1),
    bf(y ~ 0 + f, sigma ~ 1),
    bf(y ~ x, sigma ~ f)
  )
  for (formula in formulas) {
    expect_error(
      drmTMB(formula, data = d, family = gaussian(), control = drm_control(se = FALSE)),
      class = "drmTMB_one_level_factor"
    )
  }
})

test_that("a predictor left with one level after NA-response rows drop aborts (#1731)", {
  set.seed(1731)
  d <- data.frame(y = stats::rnorm(12), f = factor(rep(c("a", "b"), each = 6)))
  d$y[d$f == "b"] <- NA
  d$ch <- as.character(d$f)
  d$count <- ifelse(is.na(d$y), NA, 2L)
  cases <- list(
    list(bf(y ~ f), gaussian()),
    list(bf(y ~ ch), gaussian()),
    list(bf(y ~ 1, sigma ~ f), gaussian()),
    list(bf(count ~ ch), poisson())
  )
  for (case in cases) {
    err <- expect_error(
      drmTMB(case[[1L]], data = d, family = case[[2L]], control = drm_control(se = FALSE)),
      class = "drmTMB_one_level_factor"
    )
    expect_match(conditionMessage(err), "the fit uses", fixed = TRUE)
  }
})

test_that("one level left after NA-predictor rows drop aborts (#1731)", {
  set.seed(1731)
  d <- data.frame(y = stats::rnorm(12), x = stats::rnorm(12), ch = rep(c("a", "b"), each = 6))
  d$x[d$ch == "b"] <- NA
  expect_error(
    drmTMB(bf(y ~ x + ch), data = d, family = gaussian(), control = drm_control(se = FALSE)),
    class = "drmTMB_one_level_factor"
  )
})

test_that("kept missing responses still count towards the levels (#1731)", {
  set.seed(1731)
  d <- data.frame(y = stats::rnorm(20), f = factor(rep(c("a", "b"), each = 10)))
  d$y[c(1, 11)] <- NA
  fit <- drmTMB(
    bf(y ~ f, sigma ~ 1),
    data = d,
    family = gaussian(),
    missing = miss_control(response = "include"),
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
})
