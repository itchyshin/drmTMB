# Separation concerns the design, not the size of the optimiser's last step.
w77_expect_unavailable <- function(ci, terms) {
  expect_identical(ci$parm, paste0("fixef:mu:", terms))
  expect_identical(ci$conf.status, rep("wald_unavailable", length(terms)))
  expect_identical(ci$lower, rep(NA_real_, length(terms)))
  expect_identical(ci$upper, rep(NA_real_, length(terms)))
}

w77_grouped_binomial <- function() {
  d <- data.frame(x = rep(c(-1, 0, 0, 1), 18),
                  y = rep(c(0L, 3L, 1L, 4L), 18))
  d$failures <- 4L - d$y
  d
}

w77_counts <- function() {
  data.frame(x = rep(0:1, each = 60),
             y = c(rep(c(0L, 0L, 2L, 10L), 15), rep(0L, 60)))
}

test_that("a finite Hessian cannot rescue separated Bernoulli intervals (#2286)", {
  x <- seq(-1.4, 1.4, length.out = 72)
  d <- data.frame(x, y = as.integer(x > 0))
  fit <- suppressWarnings(drmTMB(
    bf(y ~ x), data = d, family = binomial(), control = drm_control(se = TRUE)
  ))
  chk <- check_drm(fit)
  expect_identical(chk$value[chk$check == "mle_existence"], "binomial_separation")
  one <- stats::confint(fit, parm = "fixef:mu:x", method = "wald")
  w77_expect_unavailable(one, "x")
  expect_identical(one$index, 2L)

  # Force the finite-curvature path even on platforms where the optimiser
  # stops later and the fitted Hessian is already singular.
  V <- diag(c(0.25, 1))
  fit$sdr$pdHess <- TRUE
  fit$sdr$cov.fixed <- V
  both <- stats::confint(fit, level = 0.9)
  w77_expect_unavailable(both, c("(Intercept)", "x"))
  expect_s3_class(both, "drm_confint")
  expect_identical(both$level, c(0.9, 0.9))
  expect_true(all(is.na(as.matrix(both))))
  expect_identical(rownames(as.matrix(both)), both$parm)

  tab <- summary(fit, conf.int = TRUE, method = "wald")$coefficients
  expect_identical(tab$conf.status, both$conf.status)
  expect_true(all(is.na(tab$conf.low) & is.na(tab$conf.high)))
  # At this valid level (1 + level) / 2 rounds to 1. Withhold the
  # interval before multiplying by the infinite critical value.
  extreme <- stats::confint(fit, parm = "mu:x", level = 1 - .Machine$double.eps / 2)
  w77_expect_unavailable(extreme, "x")
  expect_identical(fit$sdr$cov.fixed, V)
})

test_that("grouped binomial separation preserves the estimable intercept", {
  # At x = 0 there are 72 successes and 72 failures. The other rows
  # contribute no information on the intercept as the slope diverges.
  fit <- suppressWarnings(drmTMB(
    bf(cbind(y, failures) ~ x), data = w77_grouped_binomial(), family = binomial()
  ))
  ci <- stats::confint(fit, level = 0.8)
  w77_expect_unavailable(ci[2, ], "x")
  expect_identical(ci$conf.status[1], "wald")
  expect_equal(c(ci$lower[1], ci$upper[1]),
               stats::qnorm(c(0.1, 0.9)) / sqrt(36), tolerance = 1e-6)
  expect_identical(stats::confint(fit, parm = "mu:x")$conf.status,
                   "wald_unavailable")
  expect_identical(stats::confint(fit, parm = "fixef:mu:(Intercept)")$conf.status,
                   "wald")
})

test_that("a separating interaction is matched by its full coefficient name", {
  # Each main effect and the reference cell have overlap. Only the
  # interaction can escape to infinity without affecting those three cells.
  d <- expand.grid(a = 0:1, b = 0:1, trial = 1:24)
  d$y <- as.integer(d$trial <= 12 | d$a * d$b == 1)
  fit <- suppressWarnings(drmTMB(bf(y ~ a * b), data = d, family = binomial()))
  ci <- stats::confint(fit, parm = c("fixef:mu:a:b", "fixef:mu:a"))
  w77_expect_unavailable(ci[ci$parm == "fixef:mu:a:b", ], "a:b")
  expect_identical(ci$conf.status[ci$parm == "fixef:mu:a"], "wald")
  expect_true(is.finite(ci$lower[ci$parm == "fixef:mu:a"]))
})

test_that("zero-weight counterexamples do not create binomial overlap", {
  x <- seq(-1.4, 1.4, length.out = 72)
  d <- data.frame(x = c(x, -0.2, 0.2), y = c(as.integer(x > 0), 1, 0),
                  w = c(rep(1, length(x)), 0, 0))
  fit <- suppressWarnings(drmTMB(bf(y ~ x), data = d, family = binomial(),
                                 weights = w))
  w77_expect_unavailable(stats::confint(fit), c("(Intercept)", "x"))
  d$w[] <- 1
  ordinary <- drmTMB(bf(y ~ x), data = d, family = binomial(), weights = w)
  ci <- stats::confint(ordinary)
  expect_identical(ci$conf.status, c("wald", "wald"))
  expect_true(all(is.finite(as.matrix(ci))))
})

test_that("overlap gives the usual Wald interval even on a large slope scale", {
  d <- data.frame(x = rep(c(0, 0.001), each = 40),
                  y = as.integer(rep(1:40, 2) <= rep(c(10, 30), each = 40)))
  fit <- drmTMB(bf(y ~ x), data = d, family = binomial())
  ci <- stats::confint(fit, parm = "fixef:mu:x")
  # Difference of two logits with variance sum(1 / cell count).
  expected <- (log(9) + stats::qnorm(c(0.025, 0.975)) *
                 sqrt(2 / 10 + 2 / 30)) / 0.001
  expect_identical(ci$conf.status, "wald")
  expect_equal(c(ci$lower, ci$upper), expected, tolerance = 1e-5)
})

test_that("the same screen handles count slopes without masking other terms", {
  d <- w77_counts()
  for (fam in list(poisson(), nbinom2())) {
    fit <- suppressWarnings(drmTMB(bf(y ~ x), data = d, family = fam))
    ci <- stats::confint(fit)
    w77_expect_unavailable(ci[ci$parm == "fixef:mu:x", ], "x")
    keep <- ci$parm != "fixef:mu:x"
    expect_true(all(ci$conf.status[keep] == "wald"))
    expect_true(all(is.finite(as.matrix(ci[keep, ]))))
    if (identical(fam$family, "poisson")) {
      expect_equal(c(ci$lower[1], ci$upper[1]),
                   log(3) + stats::qnorm(c(0.025, 0.975)) / sqrt(180),
                   tolerance = 1e-6)
    }
  }
  d$y[] <- 0L
  all_zero <- suppressWarnings(drmTMB(bf(y ~ x), data = d, family = poisson()))
  w77_expect_unavailable(stats::confint(all_zero), c("(Intercept)", "x"))
})

test_that("an inconclusive screen leaves available Wald limits alone", {
  d <- data.frame(x = seq(-1.4, 1.4, length.out = 72), y = rep(0:1, 36))
  fit <- drmTMB(bf(y ~ x), data = d, family = binomial())
  reference <- stats::confint(fit)
  expect_true(all(is.finite(as.matrix(reference))))
  testthat::local_mocked_bindings(
    drm_sep_max_iter = function(q) 0L, .package = "drmTMB"
  )
  expect_identical(drmTMB:::drm_glm_ray_screen(fit)$reason, "inconclusive")
  expect_identical(stats::confint(fit), reference)
})

test_that("native and live Julia Wald tables agree on which bounds exist", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  drm_test_local_julia_home()
  drm_test_local_drmjl_path(drm_test_drmjl_path())

  compare <- function(d, family, expected, form = bf(y ~ x)) {
    native <- suppressWarnings(drmTMB(form, data = d, family = family))
    julia <- drmTMB(form, data = d, family = family, engine = "julia")
    a <- stats::confint(native, method = "wald")
    b <- stats::confint(julia, method = "wald")
    expect_setequal(a$parm, b$parm)
    b <- b[match(a$parm, b$parm), ]
    expect_identical(a$conf.status, expected)
    expect_identical(b$conf.status, expected)
    for (bound in c("lower", "upper")) {
      expect_identical(is.na(a[[bound]]), expected == "wald_unavailable")
      expect_equal(a[[bound]], b[[bound]], tolerance = 1e-5)
    }
  }

  x <- seq(-1.4, 1.4, length.out = 72)
  compare(data.frame(x, y = as.integer(x > 0)), binomial(),
          rep("wald_unavailable", 2))
  partial <- c("wald", "wald_unavailable")
  compare(w77_grouped_binomial(), binomial(), partial, bf(cbind(y, failures) ~ x))
  compare(data.frame(x = rep(0:1, each = 40),
                     y = as.integer(rep(1:40, 2) <= rep(c(10, 30), each = 40))),
          binomial(), rep("wald", 2))
  compare(w77_counts(), poisson(), partial)
  compare(w77_counts(), nbinom2(), c(partial, "wald", "wald"))
})
