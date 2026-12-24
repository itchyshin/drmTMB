# Issue #1661: same nobs is not the same rows.

row_identity_data <- function() {
  set.seed(1661)
  data.frame(y = rnorm(40), x = rnorm(40), x1 = rnorm(40), x2 = rnorm(40))
}

test_that("anova() refuses two fits that drop different rows", {
  d <- row_identity_data()
  dC <- d[-(1:5), ]
  dD <- d[-(6:10), ]
  mC <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = dC)
  mD <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dD)
  expect_identical(nobs(mC), nobs(mD))
  expect_error(
    anova(mC, mD),
    regexp = "same rows",
    class = "drmTMB_lrt_row_mismatch"
  )
})

test_that("anova() and lrt_boundary() refuse different missing-row sets", {
  d <- row_identity_data()
  dA <- d
  dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[8] <- NA_real_
  reduced <- drmTMB(
    bf(y ~ x1 + x2, sigma ~ 1),
    family = gaussian(),
    data = dA
  )
  full <- drmTMB(
    bf(y ~ x1 + x2 + x, sigma ~ 1),
    family = gaussian(),
    data = dB
  )
  expect_identical(nobs(reduced), nobs(full))
  expect_error(anova(reduced, full), class = "drmTMB_lrt_row_mismatch")
  expect_error(lrt_boundary(full, reduced), class = "drmTMB_lrt_row_mismatch")
})

test_that("anova() still compares nested fits on one row set", {
  d <- row_identity_data()
  reduced <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = d)
  full <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d)
  tab <- anova(reduced, full)
  expect_true(is.finite(tab$Chisq[[2L]]))
  expect_identical(nobs(reduced), nobs(full))
})

test_that("a different observation count still names the counts", {
  d <- row_identity_data()
  reduced <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = d)
  full <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d[-1L, ])
  expect_error(anova(reduced, full), "different numbers of observations")
  expect_error(lrt_boundary(full, reduced), "same observations")
})

# Reduced and full fits on `dA` and `dB`, with the same formulas as above.
row_identity_pair <- function(dA, dB, ...) {
  list(
    reduced = drmTMB(
      bf(y ~ x1 + x2, sigma ~ 1),
      family = gaussian(),
      data = dA,
      ...
    ),
    full = drmTMB(
      bf(y ~ x1 + x2 + x, sigma ~ 1),
      family = gaussian(),
      data = dB,
      ...
    )
  )
}

test_that("tibble input with different missing rows is refused", {
  skip_if_not_installed("tibble")
  d <- tibble::as_tibble(row_identity_data())
  dA <- d
  dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[8] <- NA_real_
  m <- row_identity_pair(dA, dB)
  # A tibble is renumbered 1..n, so row names cannot tell these two apart.
  expect_identical(rownames(m$reduced$data), rownames(m$full$data))
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
  expect_error(
    lrt_boundary(m$full, m$reduced),
    class = "drmTMB_lrt_row_mismatch"
  )
})

test_that("the same rows are accepted after filtering and renumbering", {
  d <- row_identity_data()
  d$x1[3] <- NA_real_
  filtered <- d[rev(which(!is.na(d$x1))), ]
  rownames(filtered) <- NULL
  m <- row_identity_pair(filtered, d)
  expect_false(identical(rownames(m$reduced$data), rownames(m$full$data)))
  # Renumbered rows of a shorter data frame cannot be matched to the longer
  # one, so the test is made and the user is told that rows were not confirmed.
  expect_warning(
    tab <- anova(m$reduced, m$full),
    class = "drmTMB_lrt_rows_unconfirmed"
  )
  expect_true(is.finite(tab$Chisq[[2L]]))
  expect_warning(
    boundary <- lrt_boundary(m$full, m$reduced),
    class = "drmTMB_lrt_rows_unconfirmed"
  )
  expect_s3_class(boundary, "drm_lrt_boundary")
  # na.omit() keeps the row names, which settle it.
  kept <- row_identity_pair(stats::na.omit(d), d)
  expect_no_warning(tab <- anova(kept$reduced, kept$full))
  expect_true(is.finite(tab$Chisq[[2L]]))
  expect_no_warning(lrt_boundary(kept$full, kept$reduced))
})

# Rows 3 and 4 have the same response, the two models share no predictor, and
# each fit drops one of the two rows: no compared value differs.
tied_response_pair <- function(dA, dB, ...) {
  list(
    reduced = drmTMB(
      bf(y ~ x1, sigma ~ 1), family = gaussian(), data = dA, ...
    ),
    full = drmTMB(
      bf(y ~ x2 + x, sigma ~ 1), family = gaussian(), data = dB, ...
    )
  )
}

test_that("tied responses with no shared predictor are refused by row number", {
  d <- row_identity_data()
  d$y[4] <- d$y[3]
  dA <- dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[4] <- NA_real_
  m <- tied_response_pair(dA, dB)
  expect_identical(sort(m$reduced$model$y), sort(m$full$model$y))
  expect_error(
    anova(m$reduced, m$full),
    regexp = "row numbers",
    class = "drmTMB_lrt_row_mismatch"
  )
  expect_error(
    lrt_boundary(m$full, m$reduced),
    class = "drmTMB_lrt_row_mismatch"
  )
  # Both models on one data frame that lacks both rows: nothing to report.
  dAB <- dA
  dAB$x2[3] <- NA_real_
  same <- tied_response_pair(dAB, dAB)
  expect_no_warning(tab <- anova(same$reduced, same$full))
  expect_true(is.finite(tab$Chisq[[2L]]))
})

test_that("row numbers are compared when the model frames were dropped", {
  d <- row_identity_data()
  d$y[8] <- d$y[3]
  dA <- dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[8] <- NA_real_
  control <- drm_control(keep_model_frame = FALSE, keep_data = FALSE)
  m <- row_identity_pair(dA, dB, control = control)
  expect_null(m$reduced$model$model_frame)
  expect_null(m$reduced$data)
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
  expect_error(
    lrt_boundary(m$full, m$reduced),
    class = "drmTMB_lrt_row_mismatch"
  )
  same <- row_identity_pair(dA, dA, control = control)
  expect_no_warning(tab <- anova(same$reduced, same$full))
  expect_true(is.finite(tab$Chisq[[2L]]))
})

test_that("unconfirmed row identity is a warning, not a silent test", {
  d <- row_identity_data()
  d$y[4] <- d$y[3]
  # Two data frames of one size: the kept row numbers agree, the row names
  # (1, 2, 4, ... and 1, 2, 3, 5, ...) do not.
  m <- tied_response_pair(d[-3L, ], d[-4L, ])
  expect_warning(
    tab <- anova(m$reduced, m$full),
    regexp = "could not confirm",
    class = "drmTMB_lrt_rows_unconfirmed"
  )
  expect_true(is.finite(tab$Chisq[[2L]]))
  # Different sizes and no row names to go by.
  short <- d[-3L, ]
  rownames(short) <- NULL
  dB <- d
  dB$x2[4] <- NA_real_
  m <- tied_response_pair(short, dB, control = drm_control(keep_data = FALSE))
  expect_warning(
    anova(m$reduced, m$full),
    regexp = "different numbers of rows",
    class = "drmTMB_lrt_rows_unconfirmed"
  )
})

test_that("rows are still checked with keep_data = FALSE", {
  d <- row_identity_data()
  dA <- d
  dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[8] <- NA_real_
  control <- drm_control(keep_data = FALSE)
  m <- row_identity_pair(dA, dB, control = control)
  expect_null(m$reduced$data)
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
  same <- row_identity_pair(dA, dA, control = control)
  expect_true(is.finite(anova(same$reduced, same$full)$Chisq[[2L]]))
})

test_that("a masked missing response does not count as a different row", {
  d <- row_identity_data()
  d$y[3] <- NA_real_
  included <- drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = gaussian(),
    data = d,
    missing = miss_control(response = "include")
  )
  dropped <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = d[-3L, ])
  expect_true(is.finite(anova(included, dropped)$Chisq[[2L]]))
})

test_that("bivariate fits on different rows are refused", {
  d <- row_identity_data()
  d$y2 <- d$y + d$x2
  fit <- function(mu1, data) {
    drmTMB(
      bf(mu1 = mu1, mu2 = y2 ~ 1, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      family = biv_gaussian(),
      data = data
    )
  }
  reduced <- fit(y ~ 1, d[-1L, ])
  expect_error(
    anova(reduced, fit(y ~ x, d[-2L, ])),
    class = "drmTMB_lrt_row_mismatch"
  )
  expect_true(is.finite(anova(reduced, fit(y ~ x, d[-1L, ]))$Chisq[[2L]]))
})

# Fits that drop row 7 and row 8. The two responses are equal, so only the
# predictors tell the row sets apart.
equal_response_data <- function(y) {
  set.seed(1661)
  d <- data.frame(x1 = rnorm(60), x2 = rnorm(60), g = gl(10, 6))
  d$y <- y(d)
  d$y[7:8] <- 0
  dA <- dB <- d
  dA$x1[7] <- NA_real_
  dB$x2[8] <- NA_real_
  list(A = dA, B = dB, common = d[-(7:8), ])
}

test_that("count fits on different rows with equal responses are refused", {
  d <- equal_response_data(function(d) rpois(60, exp(0.3 + 0.4 * d$x1)))
  reduced <- drmTMB(bf(y ~ x1), family = poisson(), data = d$A)
  full <- drmTMB(bf(y ~ x1 + x2), family = poisson(), data = d$B)
  expect_identical(nobs(reduced), nobs(full))
  expect_identical(sort(reduced$model$y), sort(full$model$y))
  expect_error(
    anova(reduced, full),
    regexp = "predictor values",
    class = "drmTMB_lrt_row_mismatch"
  )
  expect_error(lrt_boundary(full, reduced), class = "drmTMB_lrt_row_mismatch")
  same <- drmTMB(bf(y ~ x1), family = poisson(), data = d$common)
  full <- drmTMB(bf(y ~ x1 + x2), family = poisson(), data = d$common)
  expect_true(is.finite(anova(same, full)$Chisq[[2L]]))
})

test_that("binary fits on different rows with equal responses are refused", {
  d <- equal_response_data(function(d) rbinom(60, 1, plogis(0.5 * d$x1)))
  reduced <- drmTMB(bf(y ~ x1), family = binomial(), data = d$A)
  full <- drmTMB(bf(y ~ x1 + x2), family = binomial(), data = d$B)
  expect_identical(nobs(reduced), nobs(full))
  expect_error(anova(reduced, full), class = "drmTMB_lrt_row_mismatch")
  expect_error(lrt_boundary(full, reduced), class = "drmTMB_lrt_row_mismatch")
})

test_that("a predictor shared only by the sigma formula is compared", {
  d <- row_identity_data()
  d$y[7:8] <- 0
  reduced <- drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = d[-7L, ])
  full <- drmTMB(bf(y ~ x1, sigma ~ x), family = gaussian(), data = d[-8L, ])
  expect_error(anova(reduced, full), class = "drmTMB_lrt_row_mismatch")
})

test_that("the same rows are accepted when a shared factor is stored differently", {
  d <- row_identity_data()
  d$f <- factor(rep(c("a", "b"), 20))
  d$k <- rep(1:4, 10)
  other <- d[40:1, ]
  other$f <- factor(other$f, levels = c("unused", "b", "a"))
  reduced <- drmTMB(bf(y ~ f, sigma ~ 1), family = gaussian(), data = d)
  full <- drmTMB(bf(y ~ f + x, sigma ~ 1), family = gaussian(), data = other)
  expect_true(is.finite(anova(reduced, full)$Chisq[[2L]]))
  # A linear trend is nested in a factor; the two codings are not compared.
  other$k <- factor(other$k)
  linear <- drmTMB(bf(y ~ k, sigma ~ 1), family = gaussian(), data = d)
  categorical <- drmTMB(bf(y ~ k, sigma ~ 1), family = gaussian(), data = other)
  expect_true(is.finite(anova(linear, categorical)$Chisq[[2L]]))
})

test_that("keep_model_frame = FALSE falls back to the response check", {
  d <- row_identity_data()
  control <- drm_control(keep_model_frame = FALSE)
  m <- row_identity_pair(d, d, control = control)
  expect_null(m$reduced$model$model_frame)
  expect_true(is.finite(anova(m$reduced, m$full)$Chisq[[2L]]))
  m <- row_identity_pair(d[-1L, ], d[-2L, ], control = control)
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
})

test_that("the same rows in another order are compared", {
  d <- row_identity_data()
  d$y[c(3, 20)] <- NA_real_
  sorted <- d[order(d$x), ]
  m <- row_identity_pair(d, sorted)
  reference <- row_identity_pair(d, d)
  # The kept row names are equal, which settles it.
  expect_no_warning(tab <- anova(m$reduced, m$full))
  expect_equal(
    tab$Chisq[[2L]], anova(reference$reduced, reference$full)$Chisq[[2L]],
    tolerance = 1e-6
  )
  expect_no_warning(lrt_boundary(m$full, m$reduced))
  # Without row names the row numbers belong to two orders: a warning.
  control <- drm_control(keep_data = FALSE, keep_model_frame = FALSE)
  m <- row_identity_pair(d, sorted, control = control)
  expect_warning(
    tab <- anova(m$reduced, m$full),
    regexp = "different order",
    class = "drmTMB_lrt_rows_unconfirmed"
  )
  expect_true(is.finite(tab$Chisq[[2L]]))
})

test_that("na.omit() of data whose last rows are incomplete is recognised", {
  d <- row_identity_data()
  d$y[36:40] <- NA_real_
  # The kept row names are 1..35 in both fits, which alone proves nothing.
  m <- row_identity_pair(stats::na.omit(d), d)
  expect_no_warning(tab <- anova(m$reduced, m$full))
  expect_true(is.finite(tab$Chisq[[2L]]))
  # Rows removed after na.omit() make its record out of date: not used.
  m <- row_identity_pair(stats::na.omit(d)[1:30, ], d[1:30, ])
  expect_no_warning(anova(m$reduced, m$full))
  expect_length(drm_na_omitted_rows(stats::na.omit(d)[1:30, ], 30L), 0L)
  # Two na.omit() copies that lack different rows are still refused.
  d <- row_identity_data()
  d$y[4] <- d$y[3]
  dA <- dB <- d
  dA$x1[3] <- NA_real_
  dB$x2[4] <- NA_real_
  m <- tied_response_pair(stats::na.omit(dA), stats::na.omit(dB))
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
})

test_that("named rows and a tibble of the same data are compared silently", {
  skip_if_not_installed("tibble")
  reduced <- drmTMB(bf(mpg ~ wt), data = mtcars)
  full <- drmTMB(bf(mpg ~ wt + hp), data = tibble::as_tibble(mtcars))
  expect_no_warning(tab <- anova(reduced, full))
  expect_equal(tab$Chisq[[2L]], 11.37709, tolerance = 1e-5)
})
