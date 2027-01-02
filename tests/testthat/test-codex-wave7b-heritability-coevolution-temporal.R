# Regression tests for sampling covariance arithmetic, temporal gap storage,
# and positional alignment of the variance-ratio delta covariance.
# All fixtures are deterministic; no optimizer or external engine is needed.

wave7b_temporal_term <- function(structure) {
  list(group = "id", time = "occasion", structure = structure)
}

wave7b_temporal_data <- function(occasion) {
  data.frame(
    id = rep("series-a", length(occasion)),
    occasion = occasion,
    stringsAsFactors = FALSE
  )
}

wave7b_cov_fixture <- function() {
  par <- c(beta_mu = 0, log_sd_mu = log(2), log_sd_mu = log(3),
           beta_sigma = log(4))
  cov <- diag(c(0.01, 0.04, 0.09, 0.16))
  cov[2L, 4L] <- cov[4L, 2L] <- 0.01
  dimnames(cov) <- list(names(par), names(par))
  list(object = list(opt = list(par = par)), cov = cov)
}

test_that("sampling correlations survive overflow and underflow of variance products", {
  v1 <- c(large = 1e200, small = 1e-200, ordinary = 4)
  v2 <- c(4e200, 9e-200, 9)
  rho <- c(0.25, -0.5, 0.25)
  V <- meta_vcov_bivariate(v1, v2, cor12 = rho)

  expect_s3_class(V, "drm_meta_vcov_bivariate")
  expect_identical(dim(V), c(6L, 6L))
  expect_true(all(is.finite(V)))
  expect_identical(rownames(V), c(
    "large:y1", "large:y2", "small:y1", "small:y2",
    "ordinary:y1", "ordinary:y2"
  ))
  expect_identical(colnames(V), rownames(V))

  i <- c(1L, 3L, 5L)
  j <- i + 1L
  # Normalize before comparing: absolute tolerances must not hide a lost
  # covariance at a tiny scale.
  expected <- c(0.5e200, -1.5e-200, 1.5)
  expect_equal(unname(V[cbind(i, j)]) / expected, rep(1, 3),
               tolerance = 1e-14)
  expect_equal(unname(V[cbind(j, i)]) / expected, rep(1, 3),
               tolerance = 1e-14)
  expect_equal(unname(diag(V)[i]) / unname(v1), rep(1, 3))
  expect_equal(unname(diag(V)[j]) / v2, rep(1, 3))
  expect_true(all(V[1:2, 3:6, drop = FALSE] == 0))
  expect_true(all(V[3:4, 5:6, drop = FALSE] == 0))
})

test_that("zero correlation at a large scale does not create NaN covariance", {
  V <- meta_vcov_bivariate(1e200, 1e200, cor12 = 0)
  expect_identical(dim(V), c(2L, 2L))
  expect_true(all(is.finite(V)))
  expect_equal(V[1L, 2L], 0)
  expect_equal(V[2L, 1L], 0)
})

test_that("explicit covariance validation remains relative at extreme scales", {
  for (scale in c(1e200, 1e-200)) {
    V <- meta_vcov_bivariate(scale, scale, cov12 = -0.75 * scale)
    expect_equal(V[1L, 2L] / scale, -0.75, tolerance = 1e-14)
    expect_equal(V[2L, 1L] / scale, -0.75, tolerance = 1e-14)

    for (sign in c(-1, 1)) {
      expect_error(
        meta_vcov_bivariate(scale, scale, cov12 = sign * 1.1 * scale),
        "positive definite"
      )
      expect_error(
        meta_vcov_bivariate(scale, scale, cov12 = sign * scale),
        "positive definite"
      )
      expect_error(
        meta_vcov_bivariate(scale, scale, cor12 = sign),
        "positive definite"
      )
      expect_error(
        meta_vcov_bivariate(scale, scale, cor12 = sign * (1 - 1e-10)),
        "positive definite"
      )
    }
  }
})

test_that("subnormal intermediate products do not distort sampling correlations", {
  # 1e-161 squared is subnormal and has substantial relative rounding error.
  scale <- 1e-161
  V <- meta_vcov_bivariate(scale, scale, cor12 = 0.4)
  expect_equal(V[1L, 2L] / scale, 0.4, tolerance = 1e-14)
  expect_equal(V[2L, 1L] / scale, 0.4, tolerance = 1e-14)
})

test_that("ordinary arithmetic and zero-variance sampling blocks are preserved", {
  V <- meta_vcov_bivariate(c(4, 0, 9), c(9, 4, 0), cor12 = 0.5)
  expect_equal(V[1L, 2L], 3)
  expect_equal(V[3L, 4L], 0)
  expect_equal(V[5L, 6L], 0)
  expect_equal(unname(diag(V)), c(4, 9, 0, 4, 9, 0))
  expect_error(
    meta_vcov_bivariate(0, 1e200, cov12 = 1e-200),
    "positive semidefinite"
  )
  expect_error(meta_vcov_bivariate(1, 1, cor12 = 1.01), "between")
})

test_that("AR1 rejects consecutive gaps outside the native integer range", {
  term <- wave7b_temporal_term("ar1")
  limit <- as.numeric(.Machine$integer.max)
  dat <- wave7b_temporal_data(c(0, 1, limit + 2))

  # The smaller gap is odd, so the lag-identifiability rule alone would
  # accept this design and formerly allow NA through integer coercion.
  expect_error(
    build_temporal_mu_structure(term, dat),
    "native integer range"
  )
  expect_error(
    build_temporal_mu_structure(term, dat[c(3L, 1L, 2L), , drop = FALSE]),
    "native integer range"
  )
})

test_that("AR1 accepts the largest representable transition and preserves ordering", {
  term <- wave7b_temporal_term("ar1")
  limit <- as.numeric(.Machine$integer.max)
  dat <- wave7b_temporal_data(c(limit + 1, 0, 1))
  temporal <- build_temporal_mu_structure(term, dat)

  expect_identical(temporal$gap, c(0L, 1L, .Machine$integer.max))
  expect_identical(temporal$observation_node_index, c(3L, 1L, 2L))
  expect_identical(temporal$observation_node_index0, c(2L, 0L, 1L))
  expect_identical(temporal$series_start0, c(0L, 3L))
  native <- temporal_mu_tmb_data(list(structured = list(temporal_mu = temporal)))
  expect_identical(native$temporal_mu_gap, temporal$gap)
  expect_false(anyNA(native$temporal_mu_gap))
})

test_that("AR1 constrains gaps rather than absolute sampling occasions", {
  term <- wave7b_temporal_term("ar1")
  dat <- wave7b_temporal_data(1e12 + c(5, 0, 2))
  temporal <- build_temporal_mu_structure(term, dat)
  expect_identical(temporal$gap, c(0L, 2L, 3L))
  expect_identical(temporal$observation_node_index, c(3L, 1L, 2L))
})

test_that("AR1 common gaps remain integers when representable", {
  expect_identical(temporal_integer_gcd(12L, 18L), 6L)
  expect_identical(Reduce(temporal_integer_gcd, c(2L, 4L, 6L), 0L), 2L)
  expect_identical(temporal_integer_gcd(0, 0), 0L)
  expect_identical(
    temporal_integer_gcd(0, .Machine$integer.max), .Machine$integer.max
  )
  expect_identical(temporal_integer_gcd(1.5e9, 3e9), 1500000000L)
  expect_identical(temporal_integer_gcd(3e9, 6e9), 3e9)
})

test_that("large cumulative even AR1 lags retain the intended validation diagnostic", {
  term <- wave7b_temporal_term("ar1")
  # Every native transition fits, but the endpoint lag 3e9 does not fit
  # in a signed 32-bit integer. The all-even design must be refused for
  # the scientific reason, not by an NA in the Euclidean algorithm.
  dat <- wave7b_temporal_data(c(0, 1.5e9, 3e9))
  expect_equal(temporal_integer_gcd(1.5e9, 3e9), 1.5e9)
  expect_equal(temporal_integer_gcd(0, 3e9), 3e9)
  expect_error(
    build_temporal_mu_structure(term, dat),
    "required lag variation"
  )
  expect_error(
    build_temporal_mu_structure(term, dat),
    "odd lag"
  )
})

test_that("OU rejects overflowing elapsed differences but accepts large finite gaps", {
  term <- wave7b_temporal_term("ou")
  bad <- wave7b_temporal_data(c(-1e308, 9e307, 1e308))
  expect_true(all(is.finite(bad$occasion)))
  expect_error(
    build_temporal_mu_structure(term, bad),
    "finite within-series time gaps"
  )

  good <- wave7b_temporal_data(c(7e9, 0, 3e9))
  temporal <- build_temporal_mu_structure(term, good)
  expect_equal(temporal$gap, c(0, 3e9, 4e9))
  native <- temporal_mu_tmb_data(list(structured = list(temporal_mu = temporal)))
  expect_identical(native$temporal_mu_gap, integer(3L))
  expect_equal(native$temporal_mu_elapsed_gap, c(0, 3e9, 4e9))
  expect_true(all(is.finite(native$temporal_mu_elapsed_gap)))
})

test_that("temporal gap validation does not subtract times across series", {
  term <- wave7b_temporal_term("ar1")
  dat <- data.frame(
    id = factor(c("b", "a", "b", "a", "b", "a"),
                levels = c("unused", "a", "b")),
    occasion = c(1e12, 0, 1e12 + 1, 1, 1e12 + 3, 3)
  )
  temporal <- build_temporal_mu_structure(term, dat)
  expect_identical(temporal$series_levels, c("b", "a"))
  expect_identical(temporal$gap, c(0L, 1L, 2L, 0L, 1L, 2L))
  expect_identical(temporal$series_start0, c(0L, 3L, 6L))
})

test_that("variance-ratio alignment rejects permuted covariance columns", {
  fixture <- wave7b_cov_fixture()
  bad <- fixture$cov[, c(1L, 4L, 3L, 2L), drop = FALSE]
  expect_identical(rownames(bad), names(fixture$object$opt$par))
  expect_false(identical(colnames(bad), names(fixture$object$opt$par)))

  for (quantity in c("heritability", "icc", "repeatability")) {
    expect_error(
      drm_variance_ratio_check_cov_alignment(fixture$object, bad, quantity),
      "column names"
    )
  }
})

test_that("variance-ratio alignment rejects incompatible covariance dimensions", {
  fixture <- wave7b_cov_fixture()
  short <- fixture$cov[, 1:3, drop = FALSE]
  wide <- cbind(fixture$cov, extra = rep(0, 4L))
  for (bad in list(short, wide)) {
    expect_identical(rownames(bad), names(fixture$object$opt$par))
    expect_error(
      drm_variance_ratio_check_cov_alignment(fixture$object, bad, "icc"),
      "must be square"
    )
  }
})

test_that("variance-ratio alignment preserves repeated optimizer names and row-only matrices", {
  fixture <- wave7b_cov_fixture()
  expect_true(anyDuplicated(names(fixture$object$opt$par)) > 0L)
  expect_null(drm_variance_ratio_check_cov_alignment(
    fixture$object, fixture$cov, "heritability"
  ))

  row_only <- fixture$cov
  colnames(row_only) <- NULL
  expect_null(drm_variance_ratio_check_cov_alignment(
    fixture$object, row_only, "icc"
  ))

  bad_rows <- fixture$cov[c(4L, 2L, 3L, 1L), , drop = FALSE]
  expect_error(
    drm_variance_ratio_check_cov_alignment(fixture$object, bad_rows, "icc"),
    "row names"
  )
  expect_error(
    drm_variance_ratio_check_cov_alignment(
      fixture$object, unname(fixture$cov), "icc"
    ),
    "row names"
  )
})

test_that("aligned delta covariance gives the analytical focal-versus-residual SE", {
  fixture <- wave7b_cov_fixture()
  drm_variance_ratio_check_cov_alignment(fixture$object, fixture$cov, "icc")
  groups <- lapply(c(2L, 4L), function(position) {
    list(positions = position, value = function(x) exp(2 * x[[1L]]))
  })
  result <- drm_variance_ratio_delta(
    theta_hat = fixture$object$opt$par,
    cov_fixed = fixture$cov,
    denom_groups = groups,
    focal_index = 1L
  )

  # F = 2^2, E = 4^2. On the log-SD scale the nonzero gradient is
  # (2p(1-p), -2p(1-p)); the covariance cross-term must be subtracted.
  p <- 4 / (4 + 16)
  expected_se <- 2 * p * (1 - p) * sqrt(0.04 + 0.16 - 2 * 0.01)
  expect_equal(result$estimate, p, tolerance = 1e-14)
  expect_equal(result$se, expected_se, tolerance = 1e-8)
})

test_that("variance-ratio alignment accepts a rounding-asymmetric covariance", {
  fixture <- wave7b_cov_fixture()
  rounded <- fixture$cov
  rounded[1L, 2L] <- rounded[1L, 2L] + 1e-4
  expect_false(isSymmetric(unname(rounded)))
  expect_null(drm_variance_ratio_check_cov_alignment(fixture$object, rounded, "icc"))
})
