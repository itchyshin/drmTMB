# Slope-specific SD regression beside an independent intercept on the same
# group, for lognormal and zero-truncated NB2 responses.

same_group_slope_data <- function(family, n_group = 100L, n_each = 28L) {
  set.seed(20261228L)
  g <- rep(seq_len(n_group), each = n_each)
  x <- rep(seq(-1.4, 1.4, length.out = n_each), times = n_group)
  w_group <- seq(-1.2, 1.2, length.out = n_group)
  b0 <- stats::rnorm(n_group, sd = 0.3)
  b1 <- stats::rnorm(n_group, sd = exp(log(0.5) + 0.45 * w_group))
  eta <- 0.8 + 0.3 * x + b0[g] + b1[g] * x
  y <- if (family == "lognormal") {
    stats::rlnorm(length(eta), eta, 0.4)
  } else {
    p0 <- stats::dnbinom(0, size = 1 / 0.4^2, mu = exp(eta))
    stats::qnbinom(
      p0 + stats::runif(length(eta)) * (1 - p0), size = 1 / 0.4^2, mu = exp(eta)
    )
  }
  data.frame(y = y, x = x, w = w_group[g], id = factor(g))
}

same_group_families <- list(
  lognormal = lognormal(), truncated_nbinom2 = truncated_nbinom2()
)

for (name in names(same_group_families)) {
  test_that(paste(name, "slope SD regression works beside a same-group intercept"), {
    dat <- same_group_slope_data(name)
    fit_one <- function(formula) {
      drmTMB(
        formula, family = same_group_families[[name]], data = dat,
        control = drm_control(se = FALSE)
      )
    }
    fit <- fit_one(bf(
      y ~ x + (1 | id) + (0 + x | id), sigma ~ 1,
      sd(id, dpar = "mu", coef = "x") ~ w
    ))
    target <- fit$model$random_scale$mu$dpars[[1L]]
    expect_true(is_converged(fit))
    expect_identical(fit$model$random$mu$n_cors, 0L)
    expect_identical(unname(fit$model$random_scale$mu$target_coef), 2L)
    n_group <- nlevels(dat$id)
    rows <- fit$model$random_scale$mu$re_sd_row0
    expect_true(all(rows[seq_len(n_group)] < 0L))
    expect_true(all(rows[n_group + seq_len(n_group)] >= 0L))
    expect_lt(abs(coef(fit, target)[["(Intercept)"]] - log(0.5)), 0.25)
    expect_lt(abs(coef(fit, target)[["w"]] - 0.45), 0.25)
    expect_equal(
      unname(predict(fit, dpar = target, newdata = data.frame(w = c(0.9, -0.7)))),
      exp(coef(fit, target)[["(Intercept)"]] +
        c(0.9, -0.7) * coef(fit, target)[["w"]]),
      tolerance = 1e-10
    )

    ordinary <- fit_one(bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ 1))
    constant <- fit_one(bf(
      y ~ x + (1 | id) + (0 + x | id), sigma ~ 1,
      sd(id, dpar = "mu", coef = "(Intercept)") ~ 1,
      sd(id, dpar = "mu", coef = "x") ~ 1
    ))
    expect_equal(
      as.numeric(logLik(constant)), as.numeric(logLik(ordinary)),
      tolerance = 1e-6
    )
  })
}

test_that("truncated NB2 SD regression still refuses wider random structures", {
  dat <- same_group_slope_data("truncated_nbinom2", n_group = 12L, n_each = 8L)
  dat$h <- factor(rep(1:4, length.out = nrow(dat)))
  expect_error(
    drmTMB(
      bf(y ~ x + (1 | id) + (1 | h), sigma ~ 1, sd(id) ~ w),
      family = truncated_nbinom2(), data = dat
    ),
    "both on the same group"
  )
  expect_error(
    drmTMB(
      bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ 1, hu ~ 1,
         sd(id, dpar = "mu", coef = "x") ~ w),
      family = truncated_nbinom2(), data = dat
    ),
    "Hurdle"
  )
})
