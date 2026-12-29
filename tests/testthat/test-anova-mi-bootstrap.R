# Joint Gaussian mi() anova() and parametric bootstrap refusal (refs #2263).

test_that("joint Gaussian mi() anova() returns an LRT table and bootstrap fails fast (refs #2263)", {
  i <- seq_len(32)
  z <- seq(-1.2, 1.2, length.out = length(i))
  x <- 0.15 + 0.65 * z + 0.15 * sin(i)
  w <- 0.10 - 0.35 * z + 0.17 * cos(i / 2)
  y <- 0.3 + 0.4 * z + 0.7 * x - 0.2 * w + 0.18 * cos(i)
  d <- data.frame(y, x, w, z)
  d$y[c(4L, 24L)] <- NA
  d$x[c(8L, 18L, 24L)] <- NA
  d$w[c(10L, 19L)] <- NA
  ctl <- miss_control(response = "include", predictor = "model")
  one <- drmTMB(
    bf(y ~ z + mi(x), sigma ~ 1),
    data = d,
    impute = list(x = x ~ z),
    missing = ctl
  )
  reduced <- drmTMB(
    bf(y ~ mi(x), sigma ~ 1),
    data = d,
    impute = list(x = x ~ z),
    missing = ctl
  )

  tab <- anova(reduced, one)
  expect_s3_class(tab, "anova")
  expect_identical(nrow(tab), 2L)
  expect_identical(rownames(tab), c("reduced", "one"))
  expect_identical(as.integer(tab$Df[[2L]]), 1L)
  expect_true(is.finite(tab$Chisq[[2L]]) && tab$Chisq[[2L]] >= 0)
  expect_true(
    is.finite(tab$`Pr(>Chisq)`[[2L]]) &&
      tab$`Pr(>Chisq)`[[2L]] >= 0 &&
      tab$`Pr(>Chisq)`[[2L]] <= 1
  )

  expect_error(
    anova(reduced, one, test = "bootstrap", nsim = 2, seed = 2301),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
  expect_error(
    drmTMB:::drm_lrtest(
      reduced,
      one,
      test = "bootstrap",
      nsim = 2,
      seed = 2301
    ),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
  expect_error(
    drmTMB:::drm_lrt_bootstrap_refit(
      reduced,
      reduced$data,
      drmTMB:::bootstrap_refit_control(NULL)
    ),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
})

test_that("joint missing-predictor bootstrap guard fires before simulation (refs #2263)", {
  stub_fit <- function(df, model = list(), missing_data = NULL) {
    structure(
      list(
        estimator = "ML",
        df = df,
        nobs = 30L,
        logLik = -20 + df,
        data = NULL,
        model = model,
        missing_data = missing_data
      ),
      class = "drmTMB"
    )
  }

  plain <- stub_fit(
    df = 3,
    model = list(
      missing_predictor = list(enabled = FALSE),
      missing_predictor2 = list(enabled = FALSE),
      missing_data = list(response_policy = "include", predictor_policy = "fail")
    ),
    missing_data = list(response_policy = "include", predictor_policy = "fail")
  )
  mi1 <- stub_fit(
    df = 4,
    model = list(missing_predictor = list(enabled = TRUE))
  )
  mi2 <- stub_fit(
    df = 5,
    model = list(missing_predictor2 = list(enabled = TRUE))
  )
  policy_only <- stub_fit(
    df = 6,
    missing_data = list(response_policy = "include", predictor_policy = "model")
  )

  expect_false(drmTMB:::drm_fit_has_missing_predictor(plain))
  expect_true(drmTMB:::drm_fit_has_missing_predictor(mi1))
  expect_true(drmTMB:::drm_fit_has_missing_predictor(mi2))
  expect_true(drmTMB:::drm_fit_has_missing_predictor(policy_only))

  # Aborts before checking fit$data or running any bootstrap draws, even when
  # only one fit in the comparison models a missing predictor.
  expect_error(
    drmTMB:::drm_lrt_bootstrap(plain, mi1, statistic = 1, nsim = 2L, seed = 1L),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
  expect_error(
    drmTMB:::drm_lrt_bootstrap(mi2, plain, statistic = 1, nsim = 2L, seed = 1L),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
  expect_error(
    drmTMB:::drm_anova_lrt(
      list(plain, stub_fit(df = 4), policy_only),
      c("m0", "m1", "m2"),
      test = "bootstrap",
      nsim = 2L,
      seed = 1L
    ),
    "joint predictor simulation",
    class = "drmTMB_joint_bootstrap_unavailable"
  )
})
