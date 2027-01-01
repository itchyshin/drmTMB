# The reference level c has no measured response (#2279). Keeping it aliases
# the intercept even though neither of the two indicator columns is zero.
w75_factor_data <- function() {
  g <- factor(rep(c("b", "a", "c"), each = 6),
              levels = c("c", "b", "a", "unused"))
  x <- rep(c(-1, 0, 1, -1, 0, 1), 3)
  e <- rep(c(-.2, -.1, -.3, .2, .1, .3), 3)
  d <- data.frame(y = 1 + .3 * x + 1.7 * (g == "a") + e, x, g)
  d$y[d$g == "c"] <- NA_real_
  d$z <- sin(seq_len(nrow(d)))
  d$z[c(2, 11, 13)] <- NA_real_
  d
}

w75_joint <- function(d, form = bf(y ~ mi(z) + x + g, sigma ~ g),
                      policy = "drop", impute = list(z = z ~ g)) {
  drmTMB:::drm_julia_joint_prepare(
    form, gaussian(), d, impute = impute,
    missing = miss_control(response = policy, predictor = "model")
  )
}

test_that("joint Gaussian designs use the same factor basis as measured rows", {
  d <- w75_factor_data()[c(13:15, 1:6, 16:18, 7:12), ]
  original <- d
  rows <- which(!is.na(d$y))
  ref <- droplevels(d[rows, ])
  expected <- w75_joint(ref)$payload
  got <- w75_joint(d)
  p <- got$payload
  expect_identical(d, original)
  expect_identical(p$original_row, rows)
  expect_identical(got$spec$missing_data$predictors$z$original_row, rows[is.na(ref$z)])
  expect_identical(levels(got$spec$data$g), c("b", "a"))
  expect_identical(p$mu_names, c("(Intercept)", "mi(z)", "x", "ga"))
  expect_identical(p$sigma_names, c("(Intercept)", "ga"))
  expect_identical(p$predictor_names, p$sigma_names)
  for (field in c("X_mu", "X_sigma", "X_predictor")) {
    expect_identical(p[[field]], expected[[field]])
    expect_equal(qr(p[[field]])$rank, ncol(p[[field]]))
  }
  expect_equal(p$X_sigma[, 2], as.numeric(ref$g == "a"))
  expect_identical(p$observed_x, !is.na(ref$z))
})

test_that("include refuses unsupported response levels but keeps imputation information", {
  d <- w75_factor_data()
  for (form in list(bf(y ~ mi(z) + x * g), bf(y ~ mi(z), sigma ~ g))) {
    expect_error(w75_joint(d, form, "include"), "g.*c.*observed response",
                 class = "drmTMB_unobserved_factor_level")
  }
  # An observed z can inform z ~ g even on a row without y.
  kept <- w75_joint(d, bf(y ~ mi(z) + x), "include")
  expect_identical(kept$payload$original_row, seq_len(nrow(d)))
  expect_identical(kept$payload$predictor_names, c("(Intercept)", "gb", "ga"))
  expect_identical(kept$payload$observed_y, !is.na(d$y))
  expect_identical(kept$payload$observed_x, !is.na(d$z))
  dropped <- w75_joint(d, bf(y ~ mi(z) + x))
  expect_identical(dropped$payload$predictor_names, c("(Intercept)", "ga"))
})

test_that("the public Julia joint route refuses unsupported included rows before fitting", {
  d <- w75_factor_data()
  d$g <- droplevels(d$g)
  names(d)[names(d) == "g"] <- "site type"
  called <- FALSE
  local_mocked_bindings(
    drm_julia_call_joint = function(payload) {
      called <<- TRUE
      stop("Unexpected Julia call")
    },
    .package = "drmTMB"
  )
  err <- expect_error(suppressMessages(drmTMB(
    bf(y ~ x + mi(z), sigma ~ `site type`), data = d, engine = "julia",
    impute = list(z = z ~ x),
    missing = miss_control(response = "include", predictor = "model")
  )), "Could not prepare")
  expect_s3_class(err$parent, "drmTMB_unobserved_factor_level")
  expect_match(conditionMessage(err$parent), "site type")
  expect_false(called)
})

test_that("the support of each imputation regression is checked separately", {
  d <- w75_factor_data()
  d$w <- cos(seq_len(nrow(d)))
  d$w[c(1, 4)] <- NA_real_
  form <- bf(y ~ mi(z) + mi(w) + x)
  impute <- list(w = w ~ g, z = z ~ g)
  p <- w75_joint(d, form, impute = impute)$payload
  expect_identical(p$variable, c("z", "w"))
  for (X in p$X_predictor) {
    expect_equal(dim(X), c(12L, 2L))
    expect_identical(X[, 2], as.numeric(d$g[!is.na(d$y)] == "a"))
  }
  d$z[d$g == "c"] <- NA_real_
  expect_error(w75_joint(d, form, "include", impute), "g.*c.*z",
               class = "drmTMB_unobserved_factor_level")
  # w is measured in c, so w ~ g still uses that level even when z is missing.
  kept <- w75_joint(d, form, "include", list(z = z ~ x, w = w ~ g))
  expect_identical(kept$payload$predictor_names[[2]], c("(Intercept)", "gb", "ga"))
})

test_that("factor cleanup respects contrast coding, formula scope and single levels", {
  d <- w75_factor_data()
  d$other <- d$g
  d$g <- ordered(d$g, levels = c("b", "a", "c", "unused"))
  contrasts(d$g) <- contr.treatment(levels(d$g))
  p <- w75_joint(d)
  expect_true(is.ordered(p$spec$data$g))
  expect_identical(levels(p$spec$data$other), levels(d$other))
  expect_identical(colnames(contrasts(p$spec$data$g)), "a")
  expect_identical(p$payload$mu_names[4], "ga")
  contrasts(d$g) <- "contr.sum"
  p <- w75_joint(d)
  expect_identical(attr(p$spec$data$g, "contrasts"), "contr.sum")
  expect_equal(p$payload$X_sigma[, 2], rep(c(1, -1), each = 6))
  contrasts(d$g) <- contr.sum(4)
  expect_warning(w75_joint(d), class = "drmTMB_contrasts_dropped")

  d$g <- as.character(d$g)
  expect_error(w75_joint(d, policy = "include"), class = "drmTMB_unobserved_factor_level")
  p <- w75_joint(d, bf(y ~ mi(z) + x + g - g), "include", list(z = z ~ x))
  expect_false(any(startsWith(p$payload$mu_names, "g")))
  d$y[d$g == "a"] <- NA_real_
  expect_error(w75_joint(d, bf(y ~ mi(z) + x)), "g.*at least two",
               class = "drmTMB_one_level_factor")
})

test_that("finite-state mi() levels stay under the predictor model's control", {
  d <- w75_factor_data()
  d$z <- ordered(rep(c("lo", "mid", "hi"), 6), levels = c("lo", "mid", "hi"))
  d$z[c(2, 4, 8)] <- NA
  impute <- list(z = impute_model(z ~ g, family = cumulative_logit()))
  p <- w75_joint(d, impute = impute)$payload
  expect_identical(p$levels, levels(d$z))
  expect_identical(p$original_row, which(!is.na(d$y)))
  expect_equal(nrow(p$X_mu_state), 3L * sum(!is.na(d$y)))
  expect_identical(p$sigma_names, c("(Intercept)", "ga"))
  expect_identical(p$predictor_names, "ga")
  d$z[d$z == "hi" & !is.na(d$y)] <- "mid"
  expect_error(w75_joint(d, impute = impute), "empty observed categor")
})

test_that("the ordinary measured-row design agrees with least squares (#2279)", {
  d <- w75_factor_data()
  kept <- drmTMB:::drm_observed_factor_data(d, "y", "g")
  expect_identical(kept$original_row, which(!is.na(d$y)))
  expect_identical(kept$data, droplevels(d[!is.na(d$y), ]))
  fit <- drmTMB(bf(y ~ x + g), data = kept$data)
  expect_equal(nobs(fit), 12L)
  expect_equal(coef(fit, "mu"), coef(lm(y ~ x + g, d)), tolerance = 1e-6)
  expect_equal(predict(fit, newdata = data.frame(x = .4, g = c("b", "a"))),
               c(1.12, 2.82), tolerance = 1e-6)
  expect_error(predict(fit, newdata = data.frame(x = .4, g = "c")), "unknown factor level")
  expect_error(drmTMB:::drm_observed_factor_data(d, "y", "g", policy = "include"),
               class = "drmTMB_unobserved_factor_level")
  d$g[18] <- "unused"
  expect_error(drmTMB:::drm_observed_factor_data(d, "y", "g", policy = "include"),
               "unsupported levels.*c.*unused")
})

test_that("include accepts a transformed response and still checks factor support", {
  d <- w75_factor_data()
  form <- bf(log(y) ~ mi(z) + x + g)
  # Every level is measured: the response need not be a data column.
  full <- d
  full$y[is.na(full$y)] <- 1
  p <- w75_joint(full, form, "include", list(z = z ~ x))$payload
  expect_identical(p$original_row, seq_len(nrow(full)))
  expect_equal(p$y, log(full$y))
  expect_error(w75_joint(d, form, "include"), "g.*c.*observed response",
               class = "drmTMB_unobserved_factor_level")
  expect_error(w75_joint(full, form), "data column")
})
