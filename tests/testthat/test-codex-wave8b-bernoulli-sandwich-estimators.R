# Regression tests for the private Bernoulli sandwich adapters.
# All fixtures are deterministic; no model optimization is required.

wave8b_bernoulli_block_cases <- function() {
  x <- cbind(intercept = rep(1, 4), slope = c(-2, -1, 1, 2))
  z <- matrix(c(1, 2, 1, 2), ncol = 1L)
  y <- c(0, 1, 0, 1)
  p <- c(0.2, 0.6, 0.4, 0.8)
  g <- c(-1, 0.5, 1.5, -0.25)
  m <- c(-0.5, 0.25, 1, 0)
  s <- c(0.75, 1, 1.25, 2)
  a <- c(-0.2, 0.1, 0.2, -0.1)
  list(
    bb_margin = list(
      fn = drmTMB:::drm_pair_bernoulli_bernoulli_sandwich_margin_blocks,
      args = list(y_l = y, y_r = 1 - y, p_l = p, p_r = 1 - p,
                  x_l = x, x_r = z)
    ),
    gb_margin = list(
      fn = drmTMB:::drm_pair_gaussian_bernoulli_sandwich_margin_blocks,
      args = list(gaussian_y = g, binary_y = y, gaussian_mu = m,
                  gaussian_sigma = s, binary_p = p, x_g = x, z_g = z,
                  x_b = x)
    ),
    bb_association = list(
      fn = drmTMB:::drm_pair_bernoulli_bernoulli_sandwich_association_blocks,
      args = list(y_l = y, y_r = 1 - y, lambda_l = stats::qlogis(p),
                  lambda_r = stats::qlogis(1 - p), a = a,
                  x_l = x, x_r = z, x_a = x,
                  control = drmTMB:::drm_pair_sandwich_control())
    ),
    gb_association = list(
      fn = drmTMB:::drm_pair_gaussian_bernoulli_sandwich_association_blocks,
      args = list(gaussian_y = g, binary_y = y, m = m, tau = log(s),
                  lambda = stats::qlogis(p), a = a, x_g = x, z_g = z,
                  x_b = x, x_a = x,
                  control = drmTMB:::drm_pair_sandwich_control())
    )
  )
}

wave8b_bernoulli_subset_rows <- function(x, i) {
  if (is.matrix(x)) x[i, , drop = FALSE] else x[i]
}

test_that("all four block builders reject missing, recycled and surplus rows", {
  cases <- wave8b_bernoulli_block_cases()
  unavailable <- drmTMB:::drm_pair_sandwich_unavailable("design_row_mismatch")
  for (case_name in names(cases)) {
    case <- cases[[case_name]]
    fields <- setdiff(names(case$args), "control")
    for (field in fields) {
      for (idx in list(integer(), 1L, 1:2, c(1:4, 1L))) {
        bad <- case$args
        bad[[field]] <- wave8b_bernoulli_subset_rows(bad[[field]], idx)
        expect_identical(
          do.call(case$fn, bad), unavailable,
          info = paste(case_name, field, "rows", length(idx))
        )
      }
      # Preserve an explicitly supplied NULL argument instead of removing it.
      bad <- case$args
      bad[field] <- list(NULL)
      expect_identical(do.call(case$fn, bad), unavailable,
                       info = paste(case_name, field, "NULL"))
    }
    empty <- case$args
    empty[fields] <- lapply(empty[fields], wave8b_bernoulli_subset_rows,
                            i = integer())
    expect_identical(do.call(case$fn, empty), unavailable, info = case_name)
  }
})

test_that("block builders reject row matrices and dropped design dimensions", {
  cases <- wave8b_bernoulli_block_cases()
  unavailable <- drmTMB:::drm_pair_sandwich_unavailable("design_row_mismatch")
  for (case_name in names(cases)) {
    case <- cases[[case_name]]
    fields <- setdiff(names(case$args), "control")
    for (field in fields) {
      bad <- case$args
      value <- bad[[field]]
      bad[[field]] <- if (is.matrix(value)) {
        value[, 1L]
      } else {
        matrix(value, nrow = 1L)
      }
      expect_identical(do.call(case$fn, bad), unavailable,
                       info = paste(case_name, field))
    }
  }
})

test_that("single-column observations preserve all marginal block dimensions", {
  cases <- wave8b_bernoulli_block_cases()
  for (case_name in c("bb_margin", "gb_margin")) {
    case <- cases[[case_name]]
    expected <- do.call(case$fn, case$args)
    columns <- lapply(case$args, function(x) {
      if (is.matrix(x)) x else matrix(x, ncol = 1L)
    })
    actual <- do.call(case$fn, columns)
    expect_equal(actual, expected, tolerance = 1e-14, info = case_name)
    one <- lapply(columns, wave8b_bernoulli_subset_rows, i = 1L)
    single <- do.call(case$fn, one)
    expect_true(all(vapply(single, is.matrix, logical(1L))))
    expect_true(all(vapply(single, function(x) all(is.finite(x)), logical(1L))))
    if (case_name == "bb_margin") {
      expect_identical(dim(single$score_l), c(1L, 2L))
      expect_identical(dim(single$score_r), c(1L, 1L))
      expect_identical(dim(single$bread_l), c(2L, 2L))
      expect_identical(dim(single$bread_r), c(1L, 1L))
      expect_equal(single$score_l, one$x_l * -0.2)
      expect_equal(single$score_r, one$x_r * 0.2)
    } else {
      expect_identical(dim(single$score_g_mu), c(1L, 2L))
      expect_identical(dim(single$score_g_sigma), c(1L, 1L))
      expect_identical(dim(single$score_b), c(1L, 2L))
      expect_identical(dim(single$bread_g_mm), c(2L, 2L))
      expect_identical(dim(single$bread_g_ms), c(2L, 1L))
      expect_identical(dim(single$bread_g_ss), c(1L, 1L))
      expect_identical(dim(single$bread_b), c(2L, 2L))
      expect_equal(single$score_g_mu, one$x_g * (-0.5 / 0.75^2))
      expect_equal(single$score_b, one$x_b * -0.2)
    }
  }
})

# Supply distinct derivative coordinates so swapped bread blocks are detectable.
wave8b_bernoulli_derivatives <- function(fn, q, control) {
  k <- length(q)
  h <- diag(k)
  h[1L, ] <- seq_len(k)
  h[, 1L] <- seq_len(k)
  list(status = "ok", gradient = rep(2, k), hessian = h,
       diagnostics = list(q = q))
}

test_that("association blocks preserve successful one-row and column inputs", {
  testthat::local_mocked_bindings(
    drm_pair_sandwich_stable_derivatives = wave8b_bernoulli_derivatives,
    .package = "drmTMB"
  )
  cases <- wave8b_bernoulli_block_cases()
  for (case_name in c("bb_association", "gb_association")) {
    case <- cases[[case_name]]
    fields <- setdiff(names(case$args), "control")
    if (case_name == "bb_association") {
      designs <- c(bread_aa = "x_a", bread_al = "x_l", bread_ar = "x_r")
      coordinates <- c("a", "lambda_l", "lambda_r")
    } else {
      designs <- c(bread_aa = "x_a", bread_ag_m = "x_g",
                   bread_ag_s = "z_g", bread_ab = "x_b")
      coordinates <- c("a", "m", "tau", "lambda")
    }
    for (idx in list(1:4, 1L)) {
      args <- case$args
      args[fields] <- lapply(args[fields], wave8b_bernoulli_subset_rows, i = idx)
      expected <- do.call(case$fn, args)
      expect_identical(expected$status, "ok")
      columns <- args
      columns[fields] <- lapply(columns[fields], function(x) {
        if (is.matrix(x)) x else matrix(x, ncol = 1L)
      })
      actual <- do.call(case$fn, columns)
      expect_equal(actual, expected, info = case_name)
      expect_identical(dim(actual$score_a), c(length(idx), 2L))
      expect_equal(unname(actual$score_a), unname(2 * args$x_a))
      for (j in seq_along(designs)) {
        block <- actual[[names(designs)[[j]]]]
        target <- -j * crossprod(args$x_a, args[[designs[[j]]]]) / length(idx)
        expect_equal(unname(block), unname(target),
                     info = paste(case_name, names(designs)[[j]]))
      }
      expect_length(actual$derivative_diagnostics, length(idx))
      for (i in seq_along(idx)) {
        target_q <- vapply(args[coordinates], function(x) x[[i]], numeric(1L))
        expect_equal(unname(actual$derivative_diagnostics[[i]]$q),
                     unname(target_q))
      }
    }
  }
})

test_that("Gaussian blocks remain finite when the squared scale is unrepresentable", {
  fn <- drmTMB:::drm_pair_gaussian_bernoulli_sandwich_margin_blocks
  d <- cbind(first = c(1, -2, 0.5, 1), second = c(-1, 1, 2, -0.5))
  z_design <- cbind(intercept = rep(1, 4), slope = c(0, 1, -1, 2))
  residual_z <- c(-1, 0, 2, 0.5)
  b <- matrix(1, 4L, 1L)
  for (s in list(rep(1e200, 4), rep(1e-200, 4),
                 c(1e200, 1e-200, 1e-200, 1e200))) {
    ans <- fn(
      gaussian_y = s * residual_z, binary_y = c(0, 1, 1, 0),
      gaussian_mu = rep(0, 4), gaussian_sigma = s,
      binary_p = rep(0.5, 4), x_g = d * s, z_g = z_design, x_b = b
    )
    expect_true(all(vapply(ans, function(x) all(is.finite(x)), logical(1L))))
    expect_equal(ans$score_g_mu, d * residual_z, tolerance = 1e-14)
    expect_equal(ans$score_g_sigma, z_design * (residual_z^2 - 1),
                 tolerance = 1e-14)
    expect_equal(ans$bread_g_mm, crossprod(d) / 4, tolerance = 1e-14)
    expect_equal(ans$bread_g_ms,
                 crossprod(d, z_design * (2 * residual_z)) / 4,
                 tolerance = 1e-14)
    expect_equal(ans$bread_g_ss,
                 crossprod(z_design, z_design * (2 * residual_z^2)) / 4,
                 tolerance = 1e-14)
    expect_equal(ans$bread_b, matrix(0.25, 1L, 1L))
  }
})

test_that("Gaussian intermediate overflow does not destroy representable blocks", {
  fn <- drmTMB:::drm_pair_gaussian_bernoulli_sandwich_margin_blocks
  run <- function(y, m, s, x, w) {
    n <- length(y)
    fn(gaussian_y = y, binary_y = rep(0, n), gaussian_mu = m,
       gaussian_sigma = s, binary_p = rep(0.5, n),
       x_g = matrix(x, ncol = 1L), z_g = matrix(w, ncol = 1L),
       x_b = matrix(1, n, 1L))
  }
  # The residual overflows, but the standardized residual is exactly two.
  ans <- run(1e308, -1e308, 1e308, 1e308, 1)
  expect_equal(as.numeric(ans$score_g_mu), 2)
  expect_equal(as.numeric(ans$score_g_sigma), 3)
  expect_equal(as.numeric(ans$bread_g_mm), 1)
  expect_equal(as.numeric(ans$bread_g_ms), 4)
  expect_equal(as.numeric(ans$bread_g_ss), 8)

  # z^2 overflows, but z_g * z is one and all requested blocks are finite.
  ans <- run(1e200, 0, 1, 1, 1e-200)
  expect_true(all(vapply(ans, function(x) all(is.finite(x)), logical(1L))))
  expect_equal(as.numeric(ans$score_g_mu) / 1e200, 1, tolerance = 1e-14)
  expect_equal(as.numeric(ans$score_g_sigma) / 1e200, 1, tolerance = 1e-14)
  expect_equal(as.numeric(ans$bread_g_mm), 1)
  expect_equal(as.numeric(ans$bread_g_ms), 2, tolerance = 1e-14)
  expect_equal(as.numeric(ans$bread_g_ss), 2, tolerance = 1e-14)

  # The unnormalized sum is 2e308, whereas its mean is representable.
  ans <- run(c(1, 1), c(0, 0), c(1, 1), rep(1e154, 2), c(1, 1))
  expect_equal(as.numeric(ans$bread_g_mm) / 1e308, 1, tolerance = 1e-14)
  expect_equal(as.numeric(ans$bread_g_ms) / 1e154, 2, tolerance = 1e-14)
  expect_equal(as.numeric(ans$bread_g_ss), 2, tolerance = 1e-14)
})

test_that("ordinary Gaussian observed Hessian and Bernoulli defaults are unchanged", {
  cases <- wave8b_bernoulli_block_cases()
  g <- cases$gb_margin$args
  got <- do.call(cases$gb_margin$fn, g)
  r <- g$gaussian_y - g$gaussian_mu
  v <- g$gaussian_sigma^2
  expect_equal(got$score_g_mu, g$x_g * (r / v), tolerance = 1e-14)
  expect_equal(got$score_g_sigma, g$z_g * (r^2 / v - 1), tolerance = 1e-14)
  expect_equal(got$bread_g_mm, crossprod(g$x_g, g$x_g * (1 / v)) / 4,
               tolerance = 1e-14)
  expect_equal(got$bread_g_ms, crossprod(g$x_g, g$z_g * (2 * r / v)) / 4,
               tolerance = 1e-14)
  expect_equal(got$bread_g_ss, crossprod(g$z_g, g$z_g * (2 * r^2 / v)) / 4,
               tolerance = 1e-14)
  expect_equal(got$score_b, g$x_b * (g$binary_y - g$binary_p))
  expect_equal(got$bread_b,
               crossprod(g$x_b, g$x_b * (g$binary_p * (1 - g$binary_p))) / 4)
  b <- cases$bb_margin$args
  got <- do.call(cases$bb_margin$fn, b)
  expect_equal(got$score_l, b$x_l * (b$y_l - b$p_l))
  expect_equal(got$score_r, b$x_r * (b$y_r - b$p_r))
  expect_equal(got$bread_l, crossprod(b$x_l, b$x_l * (b$p_l * (1 - b$p_l))) / 4)
  expect_equal(got$bread_r, crossprod(b$x_r, b$x_r * (b$p_r * (1 - b$p_r))) / 4)
})

test_that("complementary probabilities must also have one value per observation", {
  cases <- wave8b_bernoulli_block_cases()
  unavailable <- drmTMB:::drm_pair_sandwich_unavailable("design_row_mismatch")
  for (case_name in c("bb_margin", "gb_margin")) {
    case <- cases[[case_name]]
    fields <- if (case_name == "bb_margin") c("p0_l", "p0_r") else "binary_p0"
    for (field in fields) {
      for (value in list(NULL, numeric(), 0.5, c(0.2, 0.8), rep(0.5, 5),
                         matrix(0.5, 1L, 4L))) {
        args <- case$args
        args[field] <- list(value)
        expect_identical(do.call(case$fn, args), unavailable,
                         info = paste(case_name, field, length(value)))
      }
    }
  }
})

# Exercise the estimator adapters and their real block builders. Isolate fit
# validation, numerical differentiation and inversion so extreme logits need
# neither a separated model fit nor an invertible full sandwich.
wave8b_bernoulli_adapter <- function(mixed, alpha, left = 36.5, right = -36.25,
                                      short_response = FALSE) {
  accept <- function(...) TRUE
  collect <- function(margin_scores, margin_bread, ...) {
    list(status = "ok", scores = margin_scores, bread = margin_bread)
  }
  testthat::local_mocked_bindings(
    drm_pair_validate_fit = accept,
    drm_pair_validate_shared_data = accept,
    drm_pair_validate_gaussian = accept,
    drm_pair_validate_bernoulli = accept,
    drm_pair_bernoulli_bernoulli_sandwich_frozen_matches = accept,
    drm_pair_gaussian_bernoulli_sandwich_provenance = accept,
    drm_pair_sandwich_stable_derivatives = wave8b_bernoulli_derivatives,
    drm_pair_sandwich_assemble = collect,
    .package = "drmTMB"
  )
  x <- matrix(c(1, -1), ncol = 1L, dimnames = list(NULL, "slope"))
  intercept <- matrix(1, 2L, 1L, dimnames = list(NULL, "intercept"))
  y <- if (short_response) 1 else c(1, 0)
  binary <- function(beta, response) {
    list(model = list(model_type = "binomial", y = response, X = list(mu = x)),
         coefficients = list(mu = beta))
  }
  b1 <- binary(left, y)
  b2 <- binary(right, c(0, 1))
  gaussian <- list(
    model = list(model_type = "gaussian", y = c(-1, 1),
                 X = list(mu = intercept, sigma = intercept)),
    coefficients = list(mu = 0, sigma = 0)
  )
  components <- if (mixed) {
    list(pair_class = "gaussian_bernoulli", gaussian_y = gaussian$model$y,
         gaussian_mu = c(0, 0), gaussian_sigma = c(1, 1),
         binary_y = b1$model$y, binary_p = stats::plogis(c(left, -left)))
  } else {
    list(pair_class = "bernoulli_bernoulli", binary_1_y = b1$model$y,
         binary_2_y = b2$model$y)
  }
  association <- structure(
    list(status = "interior", components = components,
         association_design = list(matrix = intercept),
         association_coefficients = alpha),
    class = "drm_pair_association"
  )
  if (mixed) {
    drmTMB:::drm_pair_gaussian_bernoulli_eta_sandwich(b1, gaussian, association)
  } else {
    drmTMB:::drm_pair_bernoulli_bernoulli_sandwich(b1, b2, association)
  }
}

test_that("both adapters retain small Bernoulli scores and information in logit tails", {
  magnitudes <- c(36.5, 40, 100)
  # Only exercise subnormal arithmetic on platforms that support it.
  if (exp(-712) > 0) magnitudes <- c(magnitudes, 712)
  for (magnitude in magnitudes) {
    right_magnitude <- magnitude - 0.25
    tail <- function(t) exp(-t) / (1 + exp(-t))
    q_l <- tail(magnitude)
    q_r <- tail(right_magnitude)
    bb <- wave8b_bernoulli_adapter(FALSE, 0, magnitude, -right_magnitude)
    gb <- wave8b_bernoulli_adapter(TRUE, 0, magnitude, -right_magnitude)
    expect_identical(bb$status, "ok")
    expect_identical(gb$status, "ok")
    expect_identical(colnames(bb$scores[[1L]]), "bernoulli_L_mu:slope")
    expect_identical(colnames(bb$scores[[2L]]), "bernoulli_R_mu:slope")
    expect_identical(colnames(gb$scores[[2L]]), "bernoulli_mu:slope")
    expect_length(bb$derivative_diagnostics, 2L)
    expect_length(gb$derivative_diagnostics, 2L)
    # Scale comparisons to order one so spurious zeros cannot pass.
    expect_equal(as.vector(bb$scores[[1L]]) / q_l, c(1, 1), tolerance = 1e-13)
    expect_equal(as.vector(bb$scores[[2L]]) / q_r, c(-1, -1), tolerance = 1e-13)
    expect_equal(as.vector(gb$scores[[2L]]) / q_l, c(1, 1), tolerance = 1e-13)
    expect_equal(as.numeric(bb$bread[[1L]]) / q_l, 1 - q_l, tolerance = 1e-13)
    expect_equal(as.numeric(bb$bread[[2L]]) / q_r, 1 - q_r, tolerance = 1e-13)
    expect_equal(as.numeric(gb$bread[[2L]]) / q_l, 1 - q_l, tolerance = 1e-13)
  }
})

test_that("both adapters return diagnostics for missing association predictors", {
  missing <- drmTMB:::drm_pair_sandwich_unavailable("association_nonfinite")
  boundary <- drmTMB:::drm_pair_sandwich_unavailable("association_boundary")
  for (mixed in c(FALSE, TRUE)) {
    for (alpha in c(NA_real_, NaN)) {
      expect_identical(wave8b_bernoulli_adapter(mixed, alpha), missing)
    }
    for (alpha in c(-Inf, -8, -7.99, 7.99, 8, Inf)) {
      expect_identical(wave8b_bernoulli_adapter(mixed, alpha), boundary)
    }
    for (alpha in c(-7.98, 0, 7.98)) {
      expect_identical(wave8b_bernoulli_adapter(mixed, alpha)$status, "ok")
    }
  }
})

test_that("both estimators propagate marginal row failures before assembly", {
  unavailable <- drmTMB:::drm_pair_sandwich_unavailable("design_row_mismatch")
  for (mixed in c(FALSE, TRUE)) {
    expect_identical(
      wave8b_bernoulli_adapter(mixed, 0, short_response = TRUE),
      unavailable
    )
  }
})
