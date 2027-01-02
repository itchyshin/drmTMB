# The Gamma penalty on a random-intercept SD, for cumulative_logit() with
# REML = TRUE. The reference is the unpenalized REML objective of the same model
# plus the Gamma density written out here, minimised separately.

osp_data <- function(seed = 4, n_group = 10, n_each = 6, levels = 4L) {
  set.seed(seed)
  g <- rep(seq_len(n_group), each = n_each)
  x <- rnorm(length(g))
  w <- rnorm(n_group)[g]
  eta <- 0.5 * x + 0.5 * w + rnorm(n_group, 0, 1.5)[g]
  cuts <- stats::qlogis(seq_len(levels - 1L) / levels)
  y <- findInterval(eta + rlogis(length(g)), cuts)
  data.frame(
    y = factor(y, levels = 0:(levels - 1L), ordered = TRUE),
    x, w, g = factor(g), h = factor(rep_len(1:5, length(g)))
  )
}

osp_table <- function(prior = "gamma(2.5, 1.1)", coef = "g") {
  data.frame(prior = prior, class = "ranef_sd", coef = coef)
}

osp_fit <- function(data, ..., formula = bf(y ~ x + w + (1 | g))) {
  drmTMB(formula, family = cumulative_logit(), data = data, ...)
}

test_that("the penalized ordinal REML fit maximises REML plus the Gamma density", {
  for (levels in c(2L, 4L)) {
    d <- osp_data(levels = levels)
    plain <- osp_fit(d, REML = TRUE)
    pen <- osp_fit(d, REML = TRUE, priors = osp_table())
    at <- which(names(plain$opt$par) == "log_sd_mu")
    expect_length(plain$opt$par, 1L)
    density <- function(s) stats::dgamma(s, shape = 1.1, rate = 1.1 / 2.5, log = TRUE)
    target <- function(eta) as.numeric(plain$obj$fn(eta)) - density(exp(eta))
    best <- stats::optimize(target, c(-3, 3), tol = 1e-10)
    expect_equal(unname(pen$opt$par[[at]]), best$minimum, tolerance = 1e-4)
    expect_equal(pen$opt$objective, best$objective, tolerance = 1e-7)
    # logLik() is the restricted likelihood at the penalized estimate.
    expect_equal(
      as.numeric(logLik(pen)), -as.numeric(plain$obj$fn(best$minimum)),
      tolerance = 1e-6
    )
    expect_equal(pen$log_prior, density(exp(best$minimum)), tolerance = 1e-4)
    expect_equal(attr(logLik(pen), "df"), attr(logLik(plain), "df"))
    expect_equal(pen$opt$convergence, 0L)
  }
})

test_that("the constructor and the table give the same fit, for one or two intercepts", {
  d <- osp_data()
  a <- osp_fit(d, REML = TRUE, priors = osp_table())
  b <- osp_fit(d, REML = TRUE, priors = drm_priors(
    drm_prior_sd_gamma(group = "g", shape = 1.1, rate = 1.1 / 2.5)
  ))
  expect_equal(a$opt$objective, b$opt$objective)
  two <- osp_fit(d, REML = TRUE, priors = osp_table(coef = ""),
    formula = bf(y ~ x + (1 | g) + (1 | h)))
  expect_equal(nrow(two$resolved_sd_prior), 2L)
  expect_equal(two$opt$convergence, 0L)
  # Both penalties count.
  density <- stats::dgamma(two$sdpars$mu, shape = 1.1, rate = 1.1 / 2.5, log = TRUE)
  expect_equal(two$log_prior, sum(density), tolerance = 1e-6)
  plain <- osp_fit(d, REML = TRUE, formula = bf(y ~ x + (1 | g) + (1 | h)))
  expect_equal(
    two$opt$objective, as.numeric(plain$obj$fn(two$opt$par)) - sum(density),
    tolerance = 1e-6
  )
})

test_that("the penalty holds an SD that REML alone sends to a huge value", {
  # Every group answers at one end, so plain REML has no finite SD.
  d <- data.frame(
    y = factor(rep(c(0, 1), each = 20), ordered = TRUE),
    g = factor(rep(1:8, each = 5)), x = rep(c(-2, -1, 0, 1, 2), 8)
  )
  plain <- suppressWarnings(osp_fit(d, REML = TRUE, formula = bf(y ~ x + (1 | g))))
  pen <- osp_fit(d, REML = TRUE, priors = osp_table(), formula = bf(y ~ x + (1 | g)))
  expect_gt(plain$sdpars$mu[[1L]], 20)
  expect_lt(pen$sdpars$mu[[1L]], 20)
  expect_equal(pen$opt$convergence, 0L)
})

test_that("REML = TRUE alone is unchanged and the penalty is reported", {
  d <- osp_data()
  plain <- osp_fit(d, REML = TRUE)
  expect_identical(plain$estimator, "REML")
  expect_null(plain$log_prior)
  pen <- osp_fit(d, REML = TRUE, priors = osp_table())
  expect_identical(pen$estimator, "MAP")
  expect_true(pen$REML)
  out <- paste(capture.output(print(pen), type = "message"), collapse = "\n")
  expect_match(out, "MAP \\(approximate, experimental\\)")
  expect_match(out, "restricted likelihood")
  out <- paste(capture.output(print(summary(pen)), type = "message"), collapse = "\n")
  expect_match(out, "approximate and experimental")
  expect_true(all(is.finite(sqrt(diag(vcov(pen))))))
  expect_equal(nrow(vcov(pen)), nrow(vcov(plain)))
  expect_length(predict(pen, dpar = "mu"), nrow(d))
  expect_equal(update(pen)$opt$objective, pen$opt$objective)
  expect_identical(summary(pen)$se_convention, summary(plain)$se_convention)
  quick <- osp_fit(d, REML = TRUE, priors = osp_table(), control = drm_control(se = FALSE))
  expect_equal(quick$opt$objective, pen$opt$objective)
})

test_that("inference that ignores the penalty is refused or warned about", {
  d <- osp_data()
  plain <- osp_fit(d, REML = TRUE)
  pen <- osp_fit(d, REML = TRUE, priors = osp_table())
  expect_error(confint(pen), "not implemented")
  expect_warning(suppressWarnings(AIC(pen), classes = "drmTMB_ic_reml_warning"), "penalized")
  expect_warning(
    suppressWarnings(AIC(pen), classes = "drmTMB_ic_map_warning"),
    "identical fixed effects"
  )
  expect_error(suppressWarnings(lrtest(pen, pen)))
  expect_error(suppressWarnings(anova(plain, pen)))
})

test_that("the preview names the target", {
  p <- drm_resolve_priors(bf(y ~ x + (1 | g)), cumulative_logit(), osp_data(), osp_table())
  expect_identical(p$class, "ranef_sd")
  expect_identical(p$group, "g")
  expect_identical(p$scale, "natural_sd")
  expect_equal(p$shape / p$rate, 2.5)
})

test_that("everything else is still refused", {
  d <- osp_data()
  expect_error(osp_fit(d, priors = osp_table()), "REML = TRUE")
  expect_error(osp_fit(d, REML = TRUE, priors = osp_table(), estimator = "mspl"), "MSPL")
  expect_error(
    osp_fit(d, REML = TRUE, priors = data.frame(prior = "normal(0,2)", class = "fixef", coef = "x")),
    "random-intercept SD"
  )
  expect_error(osp_fit(d, REML = TRUE, priors = osp_table(), formula = bf(y ~ x + (1 + x | g))))
  expect_error(osp_fit(d, REML = TRUE, priors = osp_table(), formula = bf(y ~ x + (1 | g), disc ~ x)))
  expect_error(osp_fit(d, REML = TRUE, priors = osp_table(), engine = "julia"), "engine = \"tmb\"")
  d$z <- as.numeric(d$y) + rnorm(nrow(d))
  expect_error(
    drmTMB(bf(z ~ x + (1 | g)), gaussian(), d, REML = TRUE, priors = osp_table()),
    "ML mode"
  )
  d$b <- as.integer(as.integer(d$y) > 2)
  expect_error(drmTMB(bf(b ~ x + (1 | g)), binomial(), d, REML = TRUE, priors = osp_table()), "ML mode")
})
