# Regression tests for mesh input validation, residual randomization and
# imputation guards. No model fitting, external engines or spatial builds.

test_that("mesh coordinates reject logical-to-numeric data-frame coercion", {
  coordinates <- drmTMB:::.drm_mesh_coordinates
  mixed <- data.frame(x = c(0, 1, 0), y = c(FALSE, FALSE, TRUE))
  expect_true(is.numeric(as.matrix(mixed)))
  expect_error(coordinates(mixed), "finite numeric planar coordinates")
  expect_error(coordinates(mixed[2:1]), "finite numeric planar coordinates")

  mixed$y <- factor(c("a", "a", "b"))
  expect_error(coordinates(mixed), "finite numeric planar coordinates")
  mixed$y <- c("0", "0", "1")
  expect_error(coordinates(mixed), "finite numeric planar coordinates")
  mixed$y <- I(list(0, 0, 1))
  expect_error(coordinates(mixed), "finite numeric planar coordinates")
})

test_that("mesh coordinates distinguish scalar matrix columns from expansion", {
  coordinates <- drmTMB:::.drm_mesh_coordinates
  nested <- data.frame(x = c(0, 1, 0))
  nested$y <- I(cbind(y = c(0, 0, 1), extra = c(1, 2, 3)))
  expect_equal(ncol(nested), 2L)
  expect_equal(ncol(as.matrix(nested)), 3L)
  expect_error(coordinates(nested), "finite numeric planar coordinates")

  nested$y <- I(matrix(c(0, 0, 1), ncol = 1L))
  xy <- coordinates(nested)
  expect_identical(dim(xy), c(3L, 2L))
  expect_equal(as.numeric(xy[, 2L]), c(0, 0, 1))

  nested$y <- scale(c(0, 0, 1))
  expect_equal(as.numeric(coordinates(nested)[, 2L]), as.numeric(nested$y))
  nested$y <- array(c(0, 0, 1))
  expect_equal(as.numeric(coordinates(nested)[, 2L]), c(0, 0, 1))
  nested$y <- I(matrix(c(FALSE, FALSE, TRUE), ncol = 1L))
  expect_error(coordinates(nested), "finite numeric planar coordinates")
  nested$y <- I(array(c(0, 0, 1), dim = c(3L, 1L, 1L)))
  expect_error(coordinates(nested), "finite numeric planar coordinates")
})

test_that("ordinary planar coordinates retain numeric values and alignment", {
  coordinates <- drmTMB:::.drm_mesh_coordinates
  d <- data.frame(east = c(0L, 1L, 0L), north = c(0, 0, 1),
                  row.names = c("site-c", "site-a", "site-b"))
  xy <- coordinates(d)
  expect_type(xy, "double")
  expect_identical(dim(xy), c(3L, 2L))
  expect_identical(dimnames(xy), dimnames(as.matrix(d)))
  expect_equal(xy, as.matrix(d))
  expect_identical(drmTMB:::.drm_mesh_alignment_ids(xy), rownames(d))

  bare <- unname(as.matrix(d))
  expect_identical(colnames(coordinates(bare)), c("x", "y"))
  for (bad in c(NA_real_, NaN, Inf, -Inf)) {
    changed <- d
    changed$east[1L] <- bad
    expect_error(coordinates(changed), "finite numeric planar coordinates")
  }
  expect_error(coordinates(data.frame(x = 1:3, y = 2:4)), "collinear")
  for (bad in list(NULL, numeric(), matrix(numeric(), 0L, 2L),
                   matrix(1:4, 2L, 2L), matrix(1:9, 3L, 3L))) {
    expect_error(coordinates(bad), "two-column")
  }
})

test_that("mesh coordinate checks are positional with duplicate and Unicode names", {
  coordinates <- drmTMB:::.drm_mesh_coordinates
  d <- data.frame(x = c(0, 1, 0), y = c(0, 0, 1))
  names(d) <- c("\u00e9", "\u00e9")
  expect_equal(as.numeric(coordinates(d)), c(0, 1, 0, 0, 0, 1))
  d[[2L]] <- c(FALSE, FALSE, TRUE)
  expect_error(coordinates(d), "finite numeric planar coordinates")
})

test_that("tibble coordinate columns receive the same numeric checks", {
  skip_if_not_installed("tibble")
  coordinates <- drmTMB:::.drm_mesh_coordinates
  d <- tibble::tibble(x = c(0, 1, 0), y = c(0, 0, 1))
  expect_equal(as.numeric(coordinates(d)), c(0, 1, 0, 0, 0, 1))
  d$y <- c(FALSE, FALSE, TRUE)
  expect_error(coordinates(d), "finite numeric planar coordinates")
  d$y <- list(0, 0, 1)
  expect_error(coordinates(d), "finite numeric planar coordinates")
})

test_that("pattern sparse matrices produce the mesh diagnostic, not slot errors", {
  skip_if_not_installed("Matrix")
  validate <- drmTMB:::.drm_validate_mesh_components
  i <- seq_len(3L)
  numeric_sparse <- Matrix::sparseMatrix(i = i, j = i, x = rep(1, 3L),
                                         dims = c(3L, 3L))
  pattern <- Matrix::sparseMatrix(i = i, j = i, dims = c(3L, 3L))
  expect_true(inherits(pattern, "sparseMatrix"))
  expect_false("x" %in% methods::slotNames(pattern))
  fem <- list(c0 = numeric_sparse, g1 = numeric_sparse, g2 = numeric_sparse)
  expect_null(validate(fem, numeric_sparse, 3L))

  for (part in names(fem)) {
    malformed <- fem
    malformed[[part]] <- pattern
    expect_error(validate(malformed, numeric_sparse, 3L),
                 "Mesh construction failed")
    malformed[[part]] <- NULL
    expect_error(validate(malformed, numeric_sparse, 3L),
                 "Mesh construction failed")
  }
  expect_error(validate(fem, pattern, 3L), "Mesh construction failed")
  expect_error(validate(NULL, pattern, 3L), "Mesh construction failed")
  expect_error(validate(fem, NULL, 3L), "Mesh construction failed")
  for (bad in list(NULL, list(), 1, matrix(1), numeric_sparse,
                   data.frame(x = 1), new.env(parent = emptyenv()))) {
    expect_error(validate(bad, numeric_sparse, 3L), "Mesh construction failed")
  }
})

test_that("sparse finite, projection and dimensional checks remain enforced", {
  skip_if_not_installed("Matrix")
  validate <- drmTMB:::.drm_validate_mesh_components
  make_sparse <- function(x) {
    i <- seq_along(x)
    Matrix::sparseMatrix(i = i, j = i, x = x, dims = rep(length(x), 2L))
  }
  a <- make_sparse(c(1, 1, 1))
  fem <- list(c0 = a, g1 = a, g2 = a)
  for (bad in c(NA_real_, NaN, Inf, -Inf)) {
    invalid <- make_sparse(c(1, bad, 1))
    expect_error(validate(fem, invalid, 3L), "Mesh construction failed")
    bad_fem <- fem
    bad_fem$g1 <- invalid
    expect_error(validate(bad_fem, a, 3L), "Mesh construction failed")
  }
  expect_error(validate(fem, make_sparse(c(1, 0.5, 1)), 3L),
               "Mesh construction failed")
  for (n in list(NULL, integer(), NA_integer_, NaN, 2L, c(3L, 3L))) {
    expect_error(validate(fem, a, n), "Mesh construction failed")
  }
  huge <- Matrix::sparseMatrix(i = c(1L, 1L, 2L, 3L),
                               j = c(1L, 2L, 2L, 3L),
                               x = c(rep(.Machine$double.xmax, 2L), 1, 1),
                               dims = c(3L, 3L))
  expect_error(validate(fem, huge, 3L), "Mesh construction failed")
  fem$g2 <- make_sparse(c(1, 1))
  expect_error(validate(fem, a, 3L), "not conformable")
})

test_that("quantile residual seed validation rejects unsafe coercions", {
  validate <- drmTMB:::drm_validate_quantile_residual_seed
  limit <- .Machine$integer.max
  invalid <- list(numeric(), c(1, 2), NA_integer_, NaN, Inf, -Inf,
                  as.double(limit) + 1, -as.double(limit) - 1,
                  "1", TRUE, list(1), 1 + 1i, factor("1"),
                  matrix(c(1, 2)), data.frame(seed = 1))
  for (seed in invalid) {
    expect_error(validate(seed, 1L), "seed")
  }
  expect_null(validate(NULL, 3L))
  # fractional seeds stay truncated, as set.seed() does
  expect_identical(validate(1.5, 1L), 1L)
  expect_identical(validate(-1.5, 2L), -1L)
  expect_identical(validate(0, 1L), 0L)
  expect_identical(validate(-42, 2L), -42L)
  expect_identical(validate(c(named = 12), 1L), 12L)
  expect_identical(validate(matrix(12), 1L), 12L)
  expect_identical(validate(-as.double(limit), 1L), -limit)
})

test_that("quantile residual seeds use the full representable integer range", {
  validate <- drmTMB:::drm_validate_quantile_residual_seed
  limit <- .Machine$integer.max
  expect_identical(validate(limit, 1L), limit)
  expect_identical(validate(limit - 1L, 2L), limit - 1L)
  expect_identical(validate(limit - 2L, 3L), limit - 2L)
  expect_identical(validate(-limit, limit), -limit)
  expect_error(validate(limit, 2L), "integer range")
  expect_error(validate(limit - 1L, 3L), "integer range")
  expect_error(validate(as.double(limit) - 2, 4L), "integer range")
})

test_that("invalid seeds fail before a fitted distribution is accessed", {
  residuals <- drmTMB:::drm_quantile_residuals
  stub <- structure(list(), class = "drmTMB")
  for (seed in list(Inf, -Inf, NaN, numeric(), 2147483648)) {
    expect_error(residuals(stub, seed = seed), "seed")
  }
  expect_error(residuals(stub, seed = .Machine$integer.max, nsim = 2L),
               "integer range")
})

test_that("multi-realization residuals reach the maximum seed without overflow", {
  skip_if_not(exists("local_mocked_bindings", asNamespace("testthat"),
                     inherits = FALSE))
  seen <- integer()
  testthat::local_mocked_bindings(
    drm_validate_fitted_distribution_response = function(object, response) response,
    fitted_distribution = function(object, response = NULL) list(status = "ok"),
    drm_quantile_residual_u = function(fd, y, seed = NULL) {
      seen <<- c(seen, seed)
      rep(0.5, length(y))
    },
    drm_quantile_residual_mask = function(object, value, response) value,
    .package = "drmTMB"
  )
  stub <- structure(list(model = list(model_type = "stub", y = c(1, 2))),
                    class = "drmTMB")
  limit <- .Machine$integer.max
  expect_warning(
    out <- drmTMB:::drm_quantile_residuals(stub, seed = limit - 2L, nsim = 3L),
    NA
  )
  expect_identical(seen, c(limit - 2L, limit - 1L, limit))
  expect_identical(dim(out), c(2L, 3L))
  expect_identical(colnames(out), c("sim1", "sim2", "sim3"))
  expect_true(all(out == 0))
})

test_that("unknown bivariate observation flags never expose residuals", {
  mask <- drmTMB:::drm_quantile_residual_mask
  object <- list(
    model = list(model_type = "biv_gaussian"),
    missing_data = list(response_policy = "include",
                        observed_y1 = c(TRUE, NA, FALSE, TRUE),
                        observed_y2 = c(NA, TRUE, TRUE, FALSE))
  )
  value <- c(a = 10, b = 20, c = 30, d = 40)
  expect_identical(mask(object, value, 1L),
                   c(a = 10, b = NA_real_, c = NA_real_, d = 40))
  expect_identical(mask(object, value, 2L),
                   c(a = NA_real_, b = 20, c = 30, d = NA_real_))

  object$missing_data$observed_y1 <- c(1L, NA_integer_, 0L, 1L)
  expect_identical(unname(mask(object, value, 1L)), c(10, NA, NA, 40))
  object$missing_data$observed_y1 <- c(1, NaN, 0, 1)
  expect_identical(unname(mask(object, value, 1L)), c(10, NA, NA, 40))
  object$missing_data$observed_y1 <- rep(NA, 4L)
  expect_true(all(is.na(mask(object, value, 1L))))
  object$missing_data$observed_y1 <- c(TRUE, FALSE)
  expect_error(mask(object, value, 1L), "length mismatch")
  object$missing_data$observed_y1 <- NULL
  expect_identical(mask(object, value, 1L), value)
  object$missing_data$response_policy <- "omit"
  expect_identical(mask(object, value, 2L), value)
})

test_that("named Gaussian family strings cannot bypass missing-row weights", {
  gaussian <- drmTMB:::drm_mi_term_is_gaussian
  guard <- drmTMB:::drm_abort_mi_gaussian_weight_missing
  mp <- list(enabled = TRUE, family = c(family = "gaussian"),
             observed = c(TRUE, FALSE), variable = "x")
  expect_true(gaussian(mp))
  expect_error(guard(c(1, 2), mp),
               class = "drmTMB_mi_gaussian_weight_missing")
  expect_error(guard(c(1, 0), mp),
               class = "drmTMB_mi_gaussian_weight_missing")
  expect_false(guard(c(2, 1), mp))
  expect_false(guard(c(1, 1), mp))

  mp$family <- NULL
  expect_true(gaussian(mp))
  mp$family <- c(family = "gamma")
  expect_false(gaussian(mp))
  expect_false(guard(c(1, 2), mp))
  for (bad in list(character(), c("gaussian", "gaussian"), NA_character_,
                   factor("gaussian"), list("gaussian"), matrix("gaussian"))) {
    mp$family <- bad
    expect_false(gaussian(mp))
  }
  mp$family <- c(name = "gaussian")
  mp$enabled <- FALSE
  expect_false(gaussian(mp))
  expect_false(gaussian(NULL))
})

test_that("named Gamma families retain both quadrature slot guards", {
  hits <- drmTMB:::drm_mi_quadrature_inaccurate_hits
  mp <- list(enabled = TRUE, family = c(imputation = "gamma"), variable = "x")
  pars <- list(log_sigma_mi = log(4), log_sigma_mi2 = log(5))
  expect_match(hits(mp, pars, 1L), "Gamma prior for x has CV 4")
  expect_match(hits(mp, pars, 2L), "Gamma prior for x has CV 5")
  plain <- mp
  plain$family <- "gamma"
  expect_identical(hits(mp, pars, 1L), hits(plain, pars, 1L))
  expect_identical(hits(mp, pars, 2L), hits(plain, pars, 2L))
  expect_identical(hits(mp, list(log_sigma_mi = log(2)), 1L), character())
  expect_identical(hits(mp, list(), 1L), character())
  for (bad in c(NA_real_, NaN, Inf, -Inf, 1000)) {
    expect_error(hits(mp, list(log_sigma_mi = bad), 1L),
                 class = "drmTMB_mi_quadrature_guard_nonfinite")
    expect_error(hits(mp, list(log_sigma_mi2 = bad), 2L),
                 class = "drmTMB_mi_quadrature_guard_nonfinite")
  }
  expect_warning(
    drmTMB:::drm_warn_mi_quadrature_inaccurate(
      list(missing_predictor2 = mp), pars
    ),
    class = "drmTMB_mi_quadrature_inaccurate"
  )
})

test_that("quadrature objective rejects malformed scalar results by class", {
  probe <- drmTMB:::drm_probe_mi_quadrature_objective
  invalid <- list(NULL, numeric(), c(1, 2), NA_real_, NaN, Inf, -Inf,
                  "1", TRUE, list(1), 1 + 2i, factor("1"),
                  matrix(c(1, 2)), data.frame(x = 1))
  for (bad in invalid) {
    obj <- list(fn = function(par) bad,
                gr = function(par) stop("gradient must not run"))
    expect_error(probe(obj, c(1, 2), "initial"),
                 class = "drmTMB_mi_quadrature_nonfinite")
  }
  obj <- list(fn = function(par) numeric(), gr = function(par) 1)
  expect_error(probe(obj, 1, "initial"), "initial objective is not finite")
})

test_that("quadrature gradients require exactly one derivative per parameter", {
  probe <- drmTMB:::drm_probe_mi_quadrature_objective
  invalid <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, c(1, NA_real_),
                  c(NaN, 1), c(1, Inf), "1", TRUE, list(1), 1 + 2i,
                  1, c(1, 2, 3), matrix(1), matrix(1:4, 2L, 2L),
                  c("1", "2"), c(TRUE, FALSE), list(1, 2))
  for (bad in invalid) {
    obj <- list(fn = function(par) 2, gr = function(par) bad)
    expect_error(probe(obj, c(1, 2), "final"),
                 class = "drmTMB_mi_quadrature_nonfinite")
  }
  empty <- list(fn = function(par) 2, gr = function(par) numeric())
  expect_error(probe(empty, 1, "final"), "final gradient is not finite")
  expect_identical(probe(empty, numeric(), "fixed"), 2)
  empty$gr <- function(par) matrix(numeric(), nrow = 1L, ncol = 0L)
  expect_identical(probe(empty, numeric(), "fixed"), 2)
  empty$gr <- function(par) 0
  expect_error(probe(empty, numeric(), "fixed"),
               class = "drmTMB_mi_quadrature_nonfinite")
})

test_that("valid quadrature callback values and unrelated errors are preserved", {
  probe <- drmTMB:::drm_probe_mi_quadrature_objective
  obj <- list(fn = function(par) c(objective = 2.5),
              gr = function(par) matrix(c(1, 2), nrow = 1L))
  result <- withVisible(probe(obj, c(0, 0), "final"))
  expect_false(result$visible)
  expect_identical(result$value, c(objective = 2.5))
  obj$fn <- function(par) matrix(2.5)
  obj$gr <- function(par) matrix(c(1, 2), ncol = 1L)
  expect_identical(probe(obj, c(0, 0), "fitted"), matrix(2.5))
  obj$fn <- function(par) 2L
  obj$gr <- function(par) c(0L, 1L)
  expect_identical(probe(obj, c(1, 2), "initial"), 2L)
  obj$gr <- function(par) stop("unrelated gradient failure")
  expect_error(probe(obj, c(1, 2), "final"), "unrelated gradient failure")
  obj$fn <- function(par) stop("unrelated objective failure")
  expect_error(probe(obj, c(1, 2), "initial"), "unrelated objective failure")
})

test_that("quadrature diagnostic details are optional and treated as literal text", {
  abort <- drmTMB:::drm_abort_mi_quadrature_nonfinite
  capture <- function(detail) {
    tryCatch(abort(detail), error = identity)
  }
  baseline <- tryCatch(abort(), error = identity)
  expect_s3_class(baseline, "drmTMB_mi_quadrature_nonfinite")
  for (detail in list(NULL, character(), NA_character_, "", c("a", "b"),
                      NA_real_, NaN, Inf, 1, TRUE, list("detail"))) {
    err <- capture(detail)
    expect_s3_class(err, "drmTMB_mi_quadrature_nonfinite")
    expect_identical(conditionMessage(err), conditionMessage(baseline))
  }
  detail <- "\u00e9chec {not_a_bound_variable}"
  err <- capture(detail)
  expect_s3_class(err, "drmTMB_mi_quadrature_nonfinite")
  expect_true(grepl(detail, conditionMessage(err), fixed = TRUE))
  named <- capture(c(context = detail))
  expect_s3_class(named, "drmTMB_mi_quadrature_nonfinite")
  expect_true(grepl(detail, conditionMessage(named), fixed = TRUE))
})
