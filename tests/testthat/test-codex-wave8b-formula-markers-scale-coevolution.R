test_that("native coevolution preserves large representable variances and covariances", {
  axes <- c("mu1", "mu2", "sigma1", "sigma2")
  index <- utils::combn(4L, 2L)
  pairs <- data.frame(
    from_index = index[1L, ],
    to_index = index[2L, ],
    parameter = paste0("rho", seq_len(6L)),
    stringsAsFactors = FALSE
  )

  # Isolate covariance reconstruction from model construction and fitting.
  testthat::local_mocked_bindings(
    has_structured_mu_effect = function(object) TRUE,
    structured_mu_q = function(phylo_mu) 4L,
    drm_phylo_mu_axis_labels = function(phylo_mu) axes,
    phylo_mu_sd_labels = function(phylo_mu, ...) axes,
    structured_mu_correlation_key = function(phylo_mu) "phylo",
    phylo_mu_pair_table = function(phylo_mu) pairs,
    .package = "drmTMB"
  )

  sds <- stats::setNames(c(1.2e154, 1.2e154, 2, 3), axes)
  rho <- stats::setNames(c(0.75, 0, 0, 0, 0, -0.5), pairs$parameter)
  fit <- structure(
    list(
      model = list(
        model_type = "biv_gaussian",
        structured = list(phylo_mu = list()),
        random_scale = list(phylo = list(n_models = 0L))
      ),
      sdpars = list(mu = sds),
      corpars = list(phylo = rho)
    ),
    class = "drmTMB"
  )

  # Both leading variances and their covariance exceed double.xmax / 2,
  # but all three are finite and representable before symmetrization.
  out <- drmTMB::coevolution_summary(fit)
  expect_identical(out$axes, axes)
  expect_identical(dimnames(out$cov), list(axes, axes))
  expect_identical(dimnames(out$cor), list(axes, axes))
  expect_identical(names(out$variance), axes)
  expect_identical(names(out$sd), axes)
  expect_true(all(is.finite(out$cov)))
  expect_true(all(is.finite(out$cor)))
  expect_identical(out$cov, t(out$cov))
  expect_identical(out$cor, t(out$cor))
  expect_equal(unname(out$variance / sds^2), rep(1, 4), tolerance = 1e-14)
  expect_equal(unname(out$sd / sds), rep(1, 4), tolerance = 1e-14)
  expect_equal(out$cov[1L, 2L] / 1e308, 1.08, tolerance = 1e-14)
  expect_equal(out$cov[3L, 4L], -3)
  expect_equal(unname(out$correlation), unname(rho), tolerance = 1e-14)
  expect_identical(unname(diag(out$cor)), rep(1, 4))

  # Both orientations of a widely separated SD pair must survive. All
  # expected nonzero results are normal doubles, but multiplying the
  # correlation by the smaller SD first would give 2^-1100 (zero).
  mixed <- fit
  mixed$sdpars$mu[] <- c(2^-500, 2^500, 2^500, 2^-500)
  mixed$corpars$phylo[] <- c(2^-600, 0, 0, 0, 0, -2^-600)
  pair_names <- c(
    "mu1:mu2", "mu1:sigma1", "mu1:sigma2",
    "mu2:sigma1", "mu2:sigma2", "sigma1:sigma2"
  )
  expected <- stats::setNames(c(2^-600, 0, 0, 0, 0, -2^-600), pair_names)
  mixed_out <- drmTMB::coevolution_summary(mixed)
  expect_identical(mixed_out$sd, mixed$sdpars$mu)
  expect_identical(mixed_out$variance, mixed$sdpars$mu^2)
  expect_identical(mixed_out$covariance, expected)
  expect_identical(mixed_out$correlation, expected)
  expect_identical(mixed_out$cov, t(mixed_out$cov))
  expect_identical(mixed_out$cor, t(mixed_out$cor))
  expect_identical(mixed_out$cov[1L, 2L], 2^-600)
  expect_identical(mixed_out$cor[3L, 4L], -2^-600)

  # Finite positive SDs can still square outside the representable range.
  for (bad_sd in c(1e-200, 1e200)) {
    broken <- fit
    broken$sdpars$mu[1L] <- bad_sd
    expect_error(drmTMB::coevolution_vc(broken), "structured covariance")
    expect_error(drmTMB::coevolution_cor(broken), "structured covariance")
    expect_error(drmTMB::coevolution_summary(broken), "structured covariance")
  }
})

test_that("covariance averaging preserves large, ordinary and subnormal entries", {
  tiny <- .Machine$double.xmin * .Machine$double.eps
  raw <- diag(c(1.4e308, 1.4e308, 2, tiny))
  raw[1L, 2L] <- -1e308
  raw[2L, 1L] <- -1.2e308
  raw[1L, 3L] <- 1
  raw[3L, 1L] <- 1 + 2 * .Machine$double.eps

  state <- drmTMB:::drm_coevolution_cov_state(raw)
  expect_true(all(is.finite(state$cov)))
  expect_identical(state$cov, t(state$cov))
  expect_identical(unname(diag(state$cov)), diag(raw))
  expect_identical(state$cov[4L, 4L], tiny)
  expect_equal(state$cov[1L, 2L] / 1e308, -1.1, tolerance = 1e-14)
  expect_identical(state$cov[1L, 3L], 1 + .Machine$double.eps)
  expect_identical(state$cov[2L, 4L], 0)

  # Only one triangle exceeds double.xmax / 2, but the sum overflows.
  raw[1L, 2L] <- 1.25e308
  raw[2L, 1L] <- 0.75e308
  state <- drmTMB:::drm_coevolution_cov_state(raw)
  expect_true(all(is.finite(state$cov)))
  expect_identical(state$cov, t(state$cov))
  expect_equal(state$cov[1L, 2L] / 1e308, 1, tolerance = 1e-14)
})

test_that("Julia coevolution rescales without prematurely squaring extreme SD scales", {
  testthat::local_mocked_bindings(
    drm_julia_phylocov_matrix = function(object) object$raw_cov,
    .package = "drmTMB"
  )
  axes <- c("mu1", "mu2", "sigma1", "sigma2")
  R <- diag(4L)
  R[1L, 2L] <- R[2L, 1L] <- 0.5
  R[3L, 4L] <- R[4L, 3L] <- -0.25

  for (power in c(600, -600)) {
    scale <- 2^power
    fit <- structure(
      list(
        model = list(model_type = "biv_gaussian"),
        bridge = list(q4_point_export = list(axes = axes)),
        raw_cov = R * 2^(-power),
        structured_sd_scales = scale
      ),
      class = "drmTMB_julia"
    )
    # The square alone is either infinite or zero, but the final matrix
    # is R * scale. Powers of two make the expected result exact.
    expect_true(!is.finite(scale^2) || scale^2 == 0)
    out <- drmTMB::coevolution_summary(fit)
    expect_true(all(is.finite(out$cov)))
    expect_true(all(is.finite(out$cor)))
    expect_identical(unname(out$cov) / scale, R)
    expect_equal(unname(out$cor), R, tolerance = 1e-14)
    expect_identical(unname(out$variance) / scale, rep(1, 4))
    expect_equal(unname(out$sd) / sqrt(scale), rep(1, 4))
    expect_equal(unname(out$correlation), c(0.5, 0, 0, 0, 0, -0.25))
    expect_identical(out$cov[1L, 3L], 0)

    # The bridge-payload fallback must perform the same conversion.
    fit$structured_sd_scales <- NULL
    fit$bridge_payload <- list(structured_sd_scales = scale)
    expect_identical(drmTMB::coevolution_vc(fit)$cov, out$cov)
  }
})

test_that("Julia normalization preserves tiny correlations across unequal axis scales", {
  testthat::local_mocked_bindings(
    drm_julia_phylocov_matrix = function(object) object$raw_cov,
    .package = "drmTMB"
  )
  raw <- diag(c(2^-1000, 2^1000, 2^1000, 2^-1000))
  raw[1L, 2L] <- raw[2L, 1L] <- 2^-600
  raw[3L, 4L] <- raw[4L, 3L] <- -2^-600
  fit <- structure(
    list(
      model = list(model_type = "biv_gaussian"),
      bridge = list(),
      raw_cov = raw
    ),
    class = "drmTMB_julia"
  )

  # Supply the covariance directly to isolate normalization from native
  # reconstruction. The two SD products are both exactly one.
  out <- drmTMB::coevolution_cor(fit)
  expected <- diag(4L)
  expected[1L, 2L] <- expected[2L, 1L] <- 2^-600
  expected[3L, 4L] <- expected[4L, 3L] <- -2^-600
  expect_identical(unname(out$cor), expected)
  expect_identical(out$cor, t(out$cor))
})

test_that("Julia covariance finishing preserves ordinary scaling and rejects invalid results", {
  testthat::local_mocked_bindings(
    drm_julia_phylocov_matrix = function(object) object$raw_cov,
    .package = "drmTMB"
  )
  raw <- diag(c(1, 4, 9, 16))
  raw[1L, 2L] <- raw[2L, 1L] <- -1
  fit <- structure(
    list(
      model = list(model_type = "biv_gaussian"),
      bridge = list(),
      raw_cov = raw
    ),
    class = "drmTMB_julia"
  )

  unit <- drmTMB::coevolution_summary(fit)
  expect_identical(unname(unit$cov), raw)
  expect_identical(unname(unit$sd), c(1, 2, 3, 4))
  fit$structured_sd_scales <- c(NA_real_, -1, 3)
  scaled <- drmTMB::coevolution_summary(fit)
  expect_identical(unname(scaled$cov), 9 * raw)
  expect_identical(unname(scaled$sd), c(3, 6, 9, 12))
  expect_equal(scaled$cor, unit$cor, tolerance = 1e-14)

  for (value in c(0, -1, NA_real_, NaN, Inf, -Inf)) {
    broken <- fit
    broken$raw_cov[3L, 3L] <- value
    expect_error(drmTMB::coevolution_vc(broken), "structured covariance")
    expect_error(drmTMB::coevolution_cor(broken), "structured covariance")
  }
  for (value in c(NA_real_, NaN, Inf, -Inf)) {
    broken <- fit
    broken$raw_cov[1L, 2L] <- value
    expect_error(drmTMB::coevolution_summary(broken), "structured covariance")
  }

  # These final variances genuinely cannot be represented; unlike the
  # compensated examples above, neither should be returned as a valid fit.
  for (scale in c(2^600, 2^(-600))) {
    broken <- fit
    broken$structured_sd_scales <- scale
    expect_error(drmTMB::coevolution_vc(broken), "structured covariance")
    expect_error(drmTMB::coevolution_cor(broken), "structured covariance")
    expect_error(drmTMB::coevolution_summary(broken), "structured covariance")
  }
})

test_that("legacy phylogenetic SD warnings give usable axis-specific formula replacements", {
  withr::local_options(list(
    lifecycle_verbosity = "warning",
    cli.num_colors = 1L,
    cli.width = 200L,
    crayon.enabled = FALSE
  ))
  replacements <- c(sd_phylo = "sd", sd_phylo1 = "sd1", sd_phylo2 = "sd2")
  for (legacy in names(replacements)) {
    notice <- tryCatch(
      drmTMB:::warn_sd_phylo_legacy_deprecated(legacy),
      lifecycle_warning_deprecated = identity
    )
    expect_s3_class(notice, "lifecycle_warning_deprecated")
    message <- gsub("[[:space:]`]", "", conditionMessage(notice))
    expect_match(message, paste0(legacy, "()"), fixed = TRUE)
    expected <- paste0(replacements[[legacy]], '(group,level="phylogenetic")')
    expect_match(message, expected, fixed = TRUE)
  }
})

test_that("legacy SD migration still respects lifecycle suppression and invisibility", {
  withr::local_options(list(lifecycle_verbosity = "quiet"))
  for (legacy in c("sd_phylo", "sd_phylo1", "sd_phylo2")) {
    expect_silent(
      result <- withVisible(drmTMB:::warn_sd_phylo_legacy_deprecated(legacy))
    )
    expect_null(result$value)
    expect_false(result$visible)
  }
})
