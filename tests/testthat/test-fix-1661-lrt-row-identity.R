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
  # The rows of the longer data frame hold the same values of every variable
  # the reduced model reads, so the reduced fit would be the same on them.
  expect_no_warning(tab <- anova(m$reduced, m$full))
  expect_true(is.finite(tab$Chisq[[2L]]))
  expect_no_warning(boundary <- lrt_boundary(m$full, m$reduced))
  expect_s3_class(boundary, "drm_lrt_boundary")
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
  # The data show that neither model would be the same fit on the other rows.
  expect_error(anova(m$reduced, m$full), class = "drmTMB_lrt_row_mismatch")
  # Without the data only the row names speak against the same rows.
  m <- tied_response_pair(
    d[-3L, ], d[-4L, ], control = drm_control(keep_data = FALSE)
  )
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
    regexp = "different row names",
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
  m <- row_identity_pair(stats::na.omit(d)[1:30, ], d[1:30, ])
  expect_no_warning(anova(m$reduced, m$full))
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

# Rows of sites "b" and "c" against rows of sites "a" and "c", renumbered as
# dplyr::filter() does. The responses of "a" and "b" are the same.
site_subsets <- function() {
  set.seed(5)
  d <- data.frame(
    site = rep(c("a", "b", "c"), each = 40), x = rnorm(120), w = rnorm(120)
  )
  d$b <- c(rep(0:1, 40), rbinom(40, 1, 0.5))
  renumbered <- function(rows) {
    out <- d[rows, ]
    rownames(out) <- NULL
    out
  }
  list(
    bc = renumbered(d$site != "a"), ac = renumbered(d$site != "b"), all = d
  )
}

test_that("different subsets of one size are refused in every storage setting", {
  d <- site_subsets()
  fit <- function(formula, data, ...) {
    drmTMB(formula, family = binomial(), data = data, ...)
  }
  # The shared predictor is only in the model as a matrix column.
  expect_error(
    anova(fit(bf(b ~ poly(x, 2)), d$bc), fit(bf(b ~ poly(x, 2) + w), d$ac)),
    regexp = "data given to the two fits",
    class = "drmTMB_lrt_row_mismatch"
  )
  control <- drm_control(keep_model_frame = FALSE)
  expect_error(
    anova(
      fit(bf(b ~ x), d$bc, control = control),
      fit(bf(b ~ x + w), d$ac, control = control)
    ),
    class = "drmTMB_lrt_row_mismatch"
  )
  # Without data and model frames nothing tells the rows apart: a warning.
  control <- drm_control(keep_model_frame = FALSE, keep_data = FALSE)
  expect_warning(
    anova(
      fit(bf(b ~ x), d$bc, control = control),
      fit(bf(b ~ x + w), d$ac, control = control)
    ),
    regexp = "same compared values",
    class = "drmTMB_lrt_rows_unconfirmed"
  )
  # An intercept-only model reads only the response, which is the same, so the
  # statistic equals that on one data frame.
  expect_no_warning(tab <- anova(fit(bf(b ~ 1), d$bc), fit(bf(b ~ x), d$ac)))
  expect_equal(
    tab$Chisq[[2L]],
    anova(fit(bf(b ~ 1), d$ac), fit(bf(b ~ x), d$ac))$Chisq[[2L]],
    tolerance = 1e-6
  )
})

test_that("copies of the same rows are compared without a warning", {
  skip_if_not_installed("tibble")
  d <- row_identity_data()
  d$x[c(3, 20)] <- NA_real_
  complete <- d[stats::complete.cases(d), ]
  renumbered <- complete
  rownames(renumbered) <- NULL
  sorted <- renumbered[order(renumbered$y), ]
  rownames(sorted) <- NULL
  tib <- tibble::as_tibble(d)
  reference <- row_identity_pair(complete, complete)
  chisq <- anova(reference$reduced, reference$full)$Chisq[[2L]]
  pairs <- list(
    filtered = list(renumbered, d),
    filtered_and_subset = list(renumbered, complete),
    sorted = list(complete, sorted),
    merged = list(complete, merge(sorted, data.frame(k = 1), by = NULL)),
    tibble_complete = list(tib[stats::complete.cases(tib), ], tib),
    tibble_and_frame = list(tibble::as_tibble(complete), complete),
    selected = list(complete[c("y", "x1", "x2")], tib)
  )
  for (name in names(pairs)) {
    m <- row_identity_pair(pairs[[name]][[1L]], pairs[[name]][[2L]])
    expect_no_warning(tab <- anova(m$reduced, m$full))
    expect_equal(tab$Chisq[[2L]], chisq, tolerance = 1e-6, info = name)
  }
})

test_that("known sampling variances outside the data are compared", {
  skip_on_cran()
  set.seed(3)
  s <- data.frame(s = rep(1:3, each = 40), w = rnorm(120), vv = runif(120, 0.5, 3))
  s$y <- rep(1:4, 30) + 0
  one <- s[s$s != 1, ]
  two <- s[s$s != 2, ]
  known <- "drmTMB_lrt_known_input_mismatch"
  fit <- function(form, data, as_matrix = FALSE) {
    V_here <- if (as_matrix) diag(data$vv) + 0.05 else data$vv
    form$env <- environment()
    suppressWarnings(drmTMB(form, data = data))
  }
  small <- bf(y ~ 1 + meta_V(V = V_here))
  large <- bf(y ~ w + meta_V(V = V_here))
  for (as_matrix in c(FALSE, TRUE)) {
    m2 <- fit(large, two, as_matrix)
    expect_error(
      suppressWarnings(anova(fit(small, one, as_matrix), m2)), class = known
    )
    right <- suppressWarnings(anova(fit(small, two, as_matrix), m2))$Chisq[[2L]]
    # A sorted copy of the same rows is the same data.
    sorted <- two[order(two$vv), ]
    expect_equal(
      suppressWarnings(anova(fit(small, sorted, as_matrix), m2))$Chisq[[2L]],
      right,
      tolerance = 1e-6
    )
  }
  # A fit without V is not the same likelihood.
  expect_error(
    suppressWarnings(anova(drmTMB(bf(y ~ 1), data = two), fit(large, two))),
    class = known
  )
  # Equal variances, another covariance.
  V_plain <- diag(two$vv)
  V_paired <- V_plain
  V_paired[1, 2] <- V_paired[2, 1] <- 0.3
  expect_error(
    suppressWarnings(anova(
      drmTMB(bf(y ~ 1 + meta_V(V = V_plain)), data = two),
      drmTMB(bf(y ~ w + meta_V(V = V_paired)), data = two)
    )),
    class = known
  )
})

test_that("a shared structured term must use the same known matrix", {
  skip_on_cran()
  set.seed(4)
  ids <- letters[1:8]
  d <- data.frame(id = rep(ids, 8), x = rnorm(64))
  d$y <- rnorm(8)[match(d$id, ids)] + rnorm(64)
  K <- diag(8) + 0.3
  dimnames(K) <- list(ids, ids)
  K_other <- 0.5^abs(outer(1:8, 1:8, `-`))
  dimnames(K_other) <- list(ids, ids)
  # The same matrix, in another order and with a level that is not in the data.
  K_more <- diag(9) + 0.3
  dimnames(K_more) <- list(c("z", rev(ids)), c("z", rev(ids)))
  Q_same <- solve(K)
  fit <- function(form) suppressWarnings(drmTMB(form, data = d))
  small <- fit(bf(y ~ 1 + relmat(1 | id, K = K)))
  test <- function(large) suppressWarnings(anova(small, large))$Chisq[[2L]]
  right <- test(fit(bf(y ~ x + relmat(1 | id, K = K))))
  expect_equal(
    test(fit(bf(y ~ x + relmat(1 | id, K = K_more)))), right, tolerance = 1e-5
  )
  expect_equal(
    test(fit(bf(y ~ x + relmat(1 | id, Q = Q_same)))), right, tolerance = 1e-5
  )
  expect_error(
    test(fit(bf(y ~ x + relmat(1 | id, K = K_other)))),
    "relmat",
    class = "drmTMB_lrt_known_input_mismatch"
  )
})

test_that("mesh locations are compared and never paired with other data", {
  skip_on_cran()
  skip_if_not_installed("sf")
  skip_if_not_installed("fmesher")
  set.seed(5)
  d <- data.frame(
    y = rep(1:4, 10) + 0, w = rnorm(40), site = as.character(1:40),
    lon = runif(40, -123.1, -123), lat = runif(40, 49.2, 49.3)
  )
  mesh_of <- function(data) {
    make_mesh(spatial_coords(data, lon, lat, crs_out = 32610), kappa = 1 / 5000)
  }
  mesh_d <- mesh_of(d)
  moved <- d
  moved[c("lon", "lat")] <- d[c(2:40, 1), c("lon", "lat")]
  mesh_moved <- mesh_of(moved)
  fit <- function(form) {
    suppressWarnings(
      drmTMB(form, data = d[c("y", "w", "site")], control = drm_control(se = FALSE))
    )
  }
  small <- fit(bf(y ~ 1 + spatial(1 | site, mesh = mesh_d)))
  test <- function(large) suppressWarnings(anova(small, large))$Chisq[[2L]]
  expect_true(is.finite(test(fit(bf(y ~ w + spatial(1 | site, mesh = mesh_d))))))
  expect_error(
    test(fit(bf(y ~ w + spatial(1 | site, mesh = mesh_moved)))),
    class = "drmTMB_lrt_known_input_mismatch"
  )
  inside <- (function(data) {
    mesh_here <- mesh_of(data)
    suppressWarnings(drmTMB(
      bf(y ~ 1 + spatial(1 | site, mesh = mesh_here)),
      data = data, control = drm_control(se = FALSE)
    ))
  })(d)
  other <- moved
  other$y <- rev(other$y)
  expect_error(
    update(inside, data = other), "mesh_here", class = "drmTMB_update_rows_unmatched"
  )
})
