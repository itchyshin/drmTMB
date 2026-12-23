# #1995: predict(newdata=) must reuse the factor coding the fit used.

make_contrast_data_1995 <- function() {
  set.seed(11)
  f <- factor(rep(c("a", "b", "c"), each = 15))
  d <- data.frame(
    y = 1 + 2 * (f == "b") + 4 * (f == "c") + stats::rnorm(45, sd = 0.05),
    f = f
  )
  d
}

test_that("predict(newdata=) matches predict() for sum and Helmert contrasts", {
  d <- make_contrast_data_1995()
  stats::contrasts(d$f) <- stats::contr.sum(3)
  fit <- drmTMB(bf(y ~ f, sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit, newdata = d)), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
  expect_equal(
    as.numeric(predict(fit, newdata = d)),
    as.numeric(stats::predict(stats::lm(y ~ f, d), newdata = d)),
    tolerance = 1e-4
  )
  stats::contrasts(d$f) <- stats::contr.helmert(3)
  fit_h <- drmTMB(bf(y ~ f, sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit_h, newdata = d)), as.numeric(predict(fit_h)),
    tolerance = 1e-10
  )
})

test_that("sigma ~ f newdata prediction reuses fit-time contrasts", {
  d <- make_contrast_data_1995()
  stats::contrasts(d$f) <- stats::contr.sum(3)
  fit <- drmTMB(bf(y ~ 1, sigma ~ f), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit, newdata = d, dpar = "sigma")),
    as.numeric(predict(fit, dpar = "sigma")),
    tolerance = 1e-10
  )
})

test_that("options(contrasts) changes after the fit do not change prediction", {
  d <- make_contrast_data_1995()
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  d2 <- data.frame(y = d$y, f = factor(d$f))
  fit <- drmTMB(bf(y ~ f, sigma ~ 1), data = d2, control = drm_control(se = FALSE))
  options(contrasts = c("contr.treatment", "contr.poly"))
  expect_equal(
    as.numeric(predict(fit, newdata = d2)), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
})

test_that("transformed factors reuse fitted contrasts even when column names match", {
  d <- make_contrast_data_1995()
  d$g <- as.character(d$f)
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)

  fit <- drmTMB(bf(y ~ factor(g), sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_identical(attr(fit$model$X$mu, "contrasts")[["factor(g)"]], "contr.sum")

  options(contrasts = c("contr.helmert", "contr.poly"))
  expect_identical(
    colnames(stats::model.matrix(~ factor(g), data = d)),
    colnames(fit$model$X$mu)
  )
  expect_equal(
    as.numeric(predict(fit, newdata = d)), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
  # newdata without the response column also works.
  expect_equal(
    as.numeric(predict(fit, newdata = d["g"])), as.numeric(predict(fit)),
    tolerance = 1e-10
  )
})

test_that("sparse fixed-effect fits reuse fit-time contrasts in newdata prediction", {
  d <- make_contrast_data_1995()
  stats::contrasts(d$f) <- stats::contr.sum(3)
  fit <- drmTMB(
    bf(y ~ f, sigma ~ 1), data = d,
    control = drm_control(se = FALSE, sparse_fixed = TRUE)
  )
  nd <- data.frame(f = factor(c("c", "a"), levels = levels(d$f)))
  expect_equal(
    as.numeric(predict(fit, newdata = nd)),
    as.numeric(predict(fit))[c(31L, 1L)],
    tolerance = 1e-10
  )
})

test_that("cumulative_logit mu and disc newdata prediction reuses fit-time contrasts", {
  set.seed(1995)
  d <- data.frame(f = factor(rep(c("a", "b", "c"), 40)), x = stats::rnorm(120))
  d$o <- factor(sample(1:4, 120, TRUE), ordered = TRUE)
  old <- options(contrasts = c("contr.helmert", "contr.poly"))
  on.exit(options(old), add = TRUE)
  fit <- drmTMB(
    bf(o ~ f + x, disc ~ f), family = cumulative_logit(), data = d,
    control = drm_control(se = FALSE)
  )
  options(contrasts = c("contr.treatment", "contr.poly"))
  for (dpar in c("mu", "disc")) {
    expect_equal(
      unname(predict(fit, newdata = d, dpar = dpar, type = "link")),
      unname(predict(fit, dpar = dpar, type = "link")),
      tolerance = 1e-10
    )
  }
})

test_that("sd() newdata prediction reuses fit-time contrasts", {
  set.seed(1996)
  d <- data.frame(id = factor(rep(1:12, each = 5)))
  d$f <- factor(rep(rep(c("u", "v", "w"), 4), each = 5))
  d$y <- stats::rnorm(60) + rep(stats::rnorm(12), each = 5)
  old <- options(contrasts = c("contr.helmert", "contr.poly"))
  on.exit(options(old), add = TRUE)
  fit <- drmTMB(
    bf(y ~ 1 + (1 | id), sigma ~ 1, sd(id) ~ f), data = d,
    control = drm_control(se = FALSE)
  )
  options(contrasts = c("contr.treatment", "contr.poly"))
  fitted_sd <- predict(fit, dpar = "sd(id)")
  nd <- d[match(names(fitted_sd), d$id), ]
  expect_equal(
    unname(predict(fit, newdata = nd, dpar = "sd(id)")), unname(fitted_sd),
    tolerance = 1e-10
  )
})

test_that("factor() terms keep the fitted levels on a partial newdata", {
  d <- make_contrast_data_1995()
  d$g <- as.character(d$f)
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  fit <- drmTMB(bf(y ~ factor(g), sigma ~ 1), data = d, control = drm_control(se = FALSE))
  expect_equal(
    as.numeric(predict(fit, newdata = d[c(40, 1), ])),
    as.numeric(predict(fit))[c(40L, 1L)],
    tolerance = 1e-10
  )
  # Three levels, one unfitted: the sum-coded column names would still match.
  expect_error(
    predict(fit, newdata = data.frame(g = c("a", "b", "z"))),
    "new level"
  )
})

test_that("julia newdata designs keep treatment coding after options() changes", {
  train <- data.frame(f = factor(rep(c("a", "b", "c"), 3)), y = 1:9)
  fit <- list(data = train, model = list(model_type = "gaussian"))
  entry <- list(dpar = "mu", rhs = quote(f))
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  expect_identical(
    colnames(drmTMB:::drm_julia_predict_design(fit, entry, train)),
    c("(Intercept)", "fb", "fc")
  )
})

test_that("factor() terms keep the fitted levels when the fit stores no data", {
  d <- make_contrast_data_1995()
  d$g <- as.character(d$f)
  d$id <- factor(rep(1:9, times = 5))
  old <- options(contrasts = c("contr.sum", "contr.poly"))
  on.exit(options(old), add = TRUE)
  fit <- drmTMB(
    bf(y ~ factor(g) + (1 | id), sigma ~ 1, sd(id) ~ factor(h)),
    data = transform(d, h = c("u", "v", "w")[(as.integer(id) - 1L) %/% 3L + 1L]),
    control = drm_control(se = FALSE, keep_data = FALSE, keep_model_frame = FALSE)
  )
  expect_equal(
    as.numeric(predict(fit, newdata = d[c(40, 1), ])),
    as.numeric(predict(fit, newdata = d))[c(40L, 1L)],
    tolerance = 1e-10
  )
  # As many levels as the fit, but not the same ones.
  expect_error(
    predict(fit, newdata = data.frame(g = c("b", "c", "z"))),
    "new level"
  )
  sd_all <- predict(fit, newdata = data.frame(h = c("u", "v", "w")), dpar = "sd(id)")
  expect_equal(
    unname(predict(fit, newdata = data.frame(h = "w"), dpar = "sd(id)")),
    unname(sd_all)[3L],
    tolerance = 1e-10
  )
  expect_error(
    predict(fit, newdata = data.frame(h = c("v", "w", "z")), dpar = "sd(id)"),
    "new level"
  )
})

test_that("a factor binary mi() predictor predicts newdata without a warning", {
  set.seed(1997)
  d <- data.frame(x = stats::rnorm(200))
  d$b <- stats::rbinom(200, 1L, stats::plogis(d$x))
  d$y <- 0.3 + 0.9 * d$b + 0.25 * d$x + stats::rnorm(200, sd = 0.5)
  d$b <- factor(ifelse(d$b == 1L, "yes", "no"))
  d$b[seq(1, 200, 7)] <- NA
  nd <- data.frame(x = c(0, 1), b = factor(c("no", "yes")))
  for (keep_data in c(TRUE, FALSE)) {
    fit <- drmTMB(
      bf(y ~ mi(b) + x, sigma ~ 1),
      data = d,
      impute = list(b = impute_model(b ~ x, family = stats::binomial())),
      missing = miss_control(predictor = "model"),
      control = drm_control(
        se = FALSE, keep_data = keep_data, keep_model_frame = FALSE
      )
    )
    expect_no_warning(pred <- predict(fit, newdata = nd))
    expect_equal(
      as.numeric(pred),
      as.numeric(cbind(1, c(0, 1), nd$x) %*% coef(fit, "mu")[c("(Intercept)", "mi(b)", "x")]),
      tolerance = 1e-10
    )
  }
})

test_that("student() and beta_binomial() fits can drop their model frames", {
  set.seed(1998)
  d <- data.frame(g = factor(rep(c("a", "b", "c"), 40)))
  d$y <- as.integer(d$g) + stats::rt(120, df = 5)
  d$s <- stats::rbinom(120, 10, 0.4)
  d$f <- 10 - d$s
  models <- list(
    list(bf(y ~ factor(g), sigma ~ 1, nu ~ 1), student()),
    list(bf(cbind(s, f) ~ factor(g), sigma ~ 1), beta_binomial())
  )
  for (model in models) {
    full <- drmTMB(
      model[[1L]], family = model[[2L]], data = d, control = drm_control(se = FALSE)
    )
    for (keep_data in c(TRUE, FALSE)) {
      fit <- drmTMB(
        model[[1L]], family = model[[2L]], data = d,
        control = drm_control(
          se = FALSE, keep_data = keep_data, keep_model_frame = FALSE
        )
      )
      nd <- data.frame(g = "c")
      expect_equal(predict(fit, newdata = nd), predict(full, newdata = nd), tolerance = 1e-8)
      expect_error(predict(fit, newdata = data.frame(g = c("b", "c", "z"))), "level")
    }
  }
})
