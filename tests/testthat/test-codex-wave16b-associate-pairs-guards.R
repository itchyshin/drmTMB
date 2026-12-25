wave16b_pair <- function(varying = FALSE) {
  dat <- data.frame(x = c(-1, 0, 1))
  design <- drmTMB:::drm_pair_association_design(
    if (varying) ~ x else ~ 1, dat, "bernoulli_nbinom2"
  )
  coefficients <- if (varying) c(`(Intercept)` = 0.1, x = 0.2) else c(`(Intercept)` = 0.1)
  alpha <- as.vector(design$matrix %*% coefficients)
  if (!varying) alpha <- alpha[[1L]]
  eta <- 0.999999 * tanh(alpha)
  structure(list(
    kernel = drmTMB::latent_normal(), status = "interior",
    eta = if (varying) NA_real_ else eta, eta_internal = eta,
    alpha = alpha, association_coefficients = coefficients,
    association_design = design, diagnostics = list(near_boundary = FALSE),
    response_names = c(fit_1 = "binary", fit_2 = "count"),
    margin_order = c(fit_1 = "bernoulli", fit_2 = "nbinom2"),
    components = list(
      pair_class = "bernoulli_nbinom2",
      descriptor = drmTMB:::drm_pair_descriptor("bernoulli_nbinom2"),
      binary_y = c(0, 1, 0), binary_p = c(0.25, 0.5, 0.75),
      nbinom2_y = c(0, 1, 2), nbinom2_mu = c(1, 2, 3),
      nbinom2_sigma = rep(0.5, 3)
    )
  ), class = "drm_pair_association")
}

wave16b_binary_pair <- function() {
  object <- wave16b_pair()
  object$components <- list(
    pair_class = "bernoulli_bernoulli",
    binary_1_y = c(0, 1, 0), binary_2_y = c(1, 0, 1),
    binary_1_p = c(0.2, 0.5, 0.8), binary_2_p = c(0.7, 0.4, 0.3)
  )
  object$response_names <- c(fit_1 = "first", fit_2 = "second")
  object$margin_order <- c(fit_1 = "bernoulli_1", fit_2 = "bernoulli_2")
  object
}

test_that("wave16b kernel validation requires the exact versioned fields", {
  validate <- drmTMB:::drm_pair_validate_kernel
  expect_silent(validate(drmTMB::latent_normal()))
  malformed <- list(
    NULL, list(), "latent_normal", list(name = "latent_normal", version = 1L),
    structure(1L, class = "drm_pair_kernel"),
    structure(list(name = "latent_normal"), class = "drm_pair_kernel"),
    structure(list(version = 1L), class = "drm_pair_kernel"),
    structure(list(names = "latent_normal", version = 1L), class = "drm_pair_kernel"),
    structure(list(name = "latent_normal", version = 2L), class = "drm_pair_kernel")
  )
  for (kernel in malformed) expect_error(validate(kernel), "latent_normal")
})

test_that("wave16b confidence levels reject unsupported types and shapes", {
  object <- wave16b_pair()
  bad <- list(NULL, numeric(), TRUE, FALSE, NA, NA_real_, NaN, Inf, -Inf,
    0, 1, -0.1, 1.1, c(0.8, 0.9), "0.95", list(0.95),
    matrix(0.95), 0.95 + 0i, factor("0.95"))
  for (level in bad) {
    expect_error(stats::predict(object, type = "eta", level = level), "level")
    expect_error(stats::confint(object, level = level), "level")
  }
  expect_silent(drmTMB:::drm_pair_validate_level(0.95))
  expect_silent(drmTMB:::drm_pair_validate_level(1 - .Machine$double.eps / 2))
})

test_that("wave16b alpha covariance rejects malformed and non-PD matrices", {
  validate <- drmTMB:::drm_pair_validate_alpha_covariance
  expect_silent(validate(diag(2), 2L))
  expect_silent(validate(matrix(0.25), 1L))
  for (bad in list(NULL, numeric(), c(1, 2), matrix(1), matrix("1", 2, 2),
      matrix(TRUE, 2, 2), matrix(NA_real_, 2, 2), matrix(NaN, 2, 2),
      matrix(Inf, 2, 2), matrix(-Inf, 2, 2), matrix(1, 2, 2),
      diag(c(1, -1)), diag(c(1, 0)), matrix(c(1, 2, 2, 1), 2),
      matrix(c(1, 0.1, 0.2, 1), 2))) {
    expect_error(validate(bad, 2L), "covariance")
  }
})

test_that("wave16b coefficient selection validates before integer coercion", {
  indices <- drmTMB:::drm_pair_alpha_indices
  labels <- c("alpha:(Intercept)", "alpha:x")
  raw <- c("(Intercept)", "x")
  expect_identical(indices(NULL, labels, raw), 1:2)
  expect_identical(indices("alpha", labels, raw), 1:2)
  expect_identical(indices(c(2, 1, 2), labels, raw), c(2L, 1L, 2L))
  expect_identical(indices(c("x", "alpha:(Intercept)"), labels, raw), 2:1)
  for (parm in list(0, -1, 3, 1.1, Inf, -Inf, NaN, NA_real_,
      1e100, numeric(), c(1, NA_real_), matrix(1))) {
    expect_error(indices(parm, labels, raw), "parm")
  }
  for (parm in list(TRUE, FALSE, NA, list(1), 1 + 0i, factor("x"),
      character(), NA_character_, "", "unknown", c("x", NA_character_), matrix("x"))) {
    expect_error(indices(parm, labels, raw), "parm")
  }
  object <- wave16b_pair()
  for (parm in list(TRUE, FALSE, NA_real_, 0, 2, Inf, "alpha", c(1, 1), matrix(1))) {
    expect_error(stats::confint(object, type = "eta", parm = parm), "parm")
  }
  expect_error(stats::confint(wave16b_pair(TRUE), type = "eta"), "no single eta")
})

test_that("wave16b prediction checks logical flags and preserves prediction scales", {
  object <- wave16b_pair(TRUE)
  for (flag in list(NULL, logical(), NA, NA_real_, 0, 1, "TRUE", list(TRUE),
      c(TRUE, FALSE), matrix(TRUE), function() TRUE)) {
    expect_error(stats::predict(object, type = "eta", se.fit = flag), "se.fit")
  }
  expect_error(stats::predict(object, typo = TRUE), "Unused prediction")
  expect_error(stats::predict(object, se.fit = TRUE), "Choose an association scale")
  expect_equal(stats::predict(object), stats::fitted(object))
  expect_equal(stats::predict(object, type = "link"), object$alpha)
  expect_equal(stats::predict(object, type = "eta"), object$eta_internal)
  expect_equal(stats::predict(object, type = "response"), object$eta_internal)
  expect_equal(stats::predict(object, newdata = data.frame(x = c(0, 2))),
    0.999999 * tanh(c(0.1, 0.5)))
  expect_equal(stats::predict(wave16b_pair(), newdata = data.frame(unused = 1:2)),
    rep(0.999999 * tanh(0.1), 2))
})

test_that("wave16b prediction rejects damaged stored designs and coefficients", {
  object <- wave16b_pair(TRUE)
  for (bad in list(NULL, matrix(numeric(), 0, 2), matrix(Inf, 3, 2),
      matrix(NA_real_, 3, 2), matrix("x", 3, 2), matrix(1, 3, 1))) {
    altered <- object
    altered$association_design$matrix <- bad
    expect_error(stats::predict(altered, type = "link"), "design")
  }
  for (bad in list(c(1, Inf), c(NA_real_, 1), c(TRUE, FALSE), c("1", "2"))) {
    altered <- object
    altered$association_coefficients <- bad
    expect_error(stats::predict(altered, type = "eta"), "design")
  }
  altered <- object
  altered$association_design$matrix <- altered$association_design$matrix[, 2:1, drop = FALSE]
  expect_error(stats::predict(altered, type = "link"), "design")
  object$association_coefficients <- c(0, .Machine$double.xmax)
  expect_error(stats::predict(object, newdata = data.frame(x = 2)), "non-finite")
})

test_that("wave16b new-data design never falls back to formula-environment predictors", {
  x <- c(0, 1, 2)
  object <- wave16b_pair(TRUE)
  object$association_design <- drmTMB:::drm_pair_association_design(
    ~ x, data.frame(x = x), "bernoulli_nbinom2"
  )
  for (bad in list(data.frame(x = numeric()), list(x = 1), matrix(1), 1)) {
    expect_error(stats::predict(object, newdata = bad), "newdata")
  }
  expect_error(stats::predict(object, newdata = data.frame(other = 1:3)), "Missing column")
  expect_error(stats::predict(object, newdata = data.frame(x = NA_real_)), "model frame")
  expect_error(stats::predict(object, newdata = data.frame(x = Inf)), "design")
  expect_error(stats::predict(object, newdata = data.frame(x = -Inf)), "design")
  expect_error(stats::predict(object, newdata = data.frame(x = NaN)), "model frame")
  expect_equal(stats::predict(object, newdata = data.frame(x = 2, unused = NA)),
    0.999999 * tanh(0.5))
  object$association_design <- drmTMB:::drm_pair_association_design(
    ~ atan(x), data.frame(x = x), "bernoulli_nbinom2"
  )
  expect_error(stats::predict(object, newdata = data.frame(x = Inf)), "finite")
  object$association_design$terms <- NULL
  expect_error(stats::predict(object, newdata = data.frame(x = 1)), "stored design")
})

test_that("wave16b association design guards formulas, rows and matrix entries", {
  design <- drmTMB:::drm_pair_association_design
  route <- "bernoulli_nbinom2"
  dat <- data.frame(x = c(1, 2, 3), z = c(1, 2, 3))
  for (bad in list(NULL, "~ x", list(), 1, structure(list(1, 2), class = "formula"))) {
    expect_error(design(bad, dat, route), "formula")
  }
  expect_error(design(z ~ x, dat, route), "one-sided")
  expect_error(design(~ 0 + x, dat, route), "intercept")
  expect_error(design(~ ., dat, route), "fixed-effect")
  expect_error(design(~ offset(x), dat, route), "fixed-effect")
  expect_error(design(~ x + offset(z), dat, route), "fixed-effect")
  expect_error(design(~ missing_x, dat, route), "Missing column")
  expect_error(design(~ x + z, dat, route), "rank deficient")
  expect_error(design(~ x, dat, "gaussian_bernoulli"), "available only")
  for (bad in list(data.frame(x = numeric()), list(x = 1), matrix(1), NULL)) {
    expect_error(design(~ 1, bad, route), "non-empty data frame")
  }
  expect_error(design(~ x, data.frame(x = c(1, Inf)), route), "finite")
  expect_error(design(~ atan(x), data.frame(x = c(1, Inf)), route), "finite")
  expect_error(design(~ I(1 / x), data.frame(x = c(0, 1)), route), "finite")
  expect_error(design(~ x, data.frame(x = c(1, NA)), route), "model frame")
  constant <- design(~ 1, dat, route)
  expect_false(constant$varying)
  expect_identical(dim(constant$matrix), c(3L, 1L))
  varying <- design(~ x, dat, route)
  expect_true(varying$varying)
  expect_equal(unname(varying$matrix[, 2]), dat$x)
})

test_that("wave16b new-data factor levels and transformed columns retain their contract", {
  object <- wave16b_pair(TRUE)
  dat <- data.frame(group = factor(c("a", "b", "a")))
  object$association_design <- drmTMB:::drm_pair_association_design(
    ~ group, dat, "bernoulli_nbinom2"
  )
  expect_equal(stats::predict(object, newdata = data.frame(group = "b"), type = "link"), 0.3)
  expect_error(stats::predict(object, newdata = data.frame(group = "c")), "model frame")
  object$association_design$column_names <- c("(Intercept)", "wrong")
  expect_error(stats::predict(object, newdata = data.frame(group = "a")), "design")
})

test_that("wave16b simulation validates counts and seeds without advancing RNG", {
  object <- wave16b_binary_pair()
  set.seed(1602)
  before <- .Random.seed
  bad_counts <- list(NULL, numeric(), TRUE, FALSE, NA, NA_real_, NaN, Inf, -Inf,
    0, -1, 1.2, 1e100, .Machine$integer.max + 1, c(1, 2), "1", list(1), matrix(1))
  for (nsim in bad_counts) {
    expect_error(stats::simulate(object, nsim = nsim, seed = 10), "nsim.*positive whole number")
  }
  for (seed in list(TRUE, FALSE, NA, NA_real_, NaN, Inf, -Inf, 1.5,
      numeric(), c(1, 2), "1", list(1), matrix(1), 1e100, -.Machine$integer.max - 1)) {
    expect_error(stats::simulate(object, seed = seed), "seed")
  }
  expect_error(stats::simulate(object, typo = TRUE), "Unused simulation")
  expect_identical(.Random.seed, before)
  draw <- stats::simulate(object, seed = 0)
  expect_identical(draw, stats::simulate(object, seed = 0L))
  expect_identical(names(draw), c("first", "second"))
  expect_identical(dim(draw), c(3L, 2L))
  expect_true(all(unlist(draw) %in% 0:1))
  draws <- stats::simulate(object, nsim = 2, seed = -12L)
  expect_length(draws, 2L)
  expect_identical(draws, stats::simulate(object, nsim = 2L, seed = -12L))
  expect_identical(.Random.seed, before)
})

test_that("wave16b simulation rejects invalid eta and frozen scales before drawing", {
  object <- wave16b_pair(TRUE)
  set.seed(1603)
  before <- .Random.seed
  for (eta in list(NULL, numeric(), TRUE, NA_real_, NaN, Inf, -Inf, 1, -1,
      0.1, c(0.1, 0.2), matrix(c(0.1, 0.2, 0.3)))) {
    altered <- object
    altered$eta_internal <- eta
    expect_error(stats::simulate(altered), "eta")
  }
  for (sigma in list(NULL, 0.5, c(1, 0, 1), c(1, Inf, 1))) {
    altered <- object
    altered$components$nbinom2_sigma <- sigma
    expect_error(stats::simulate(altered), "scales")
  }
  altered <- object
  altered$components$binary_y <- 0
  expect_error(stats::simulate(altered), "lengths")
  altered <- object
  altered$components$nbinom2_y <- 0
  expect_error(stats::simulate(altered), "lengths")
  altered <- wave16b_binary_pair()
  altered$components$binary_2_y <- 1
  expect_error(stats::simulate(altered), "lengths")
  expect_identical(.Random.seed, before)
  expect_identical(dim(stats::simulate(object, seed = 1)), c(3L, 2L))
  object$status <- "near_boundary"
  expect_identical(dim(stats::simulate(object, seed = 2)), c(3L, 2L))
})

test_that("wave16b extractors preserve valid snapshots and reject silent recycling", {
  object <- wave16b_pair()
  expect_equal(drmTMB::association(object)$eta, object$eta)
  expect_equal(drmTMB::association(object, type = "fitted")$eta, object$eta_internal)
  varying <- wave16b_pair(TRUE)
  expect_equal(drmTMB::association(varying)$term, c("(Intercept)", "x"))
  expect_equal(drmTMB::association(varying, type = "fitted")$eta, varying$eta_internal)
  expected <- data.frame(binary = c(0.25, 0.5, 0.75), count = c(1, 2, 3))
  expect_equal(stats::fitted(object), expected)
  object$margin_order <- c(fit_1 = "nbinom2", fit_2 = "bernoulli")
  object$response_names <- c(fit_1 = "count", fit_2 = "binary")
  expect_equal(stats::fitted(object), expected[c("count", "binary")])
  expect_error(drmTMB::association(object, typo = 1), "Unused association")
  expect_error(stats::fitted(object, typo = 1), "Unused fitted")
  expect_error(stats::residuals(object), "not implemented")
  expect_error(stats::residuals(object, type = "pearson"), "not implemented")
  altered <- varying
  altered$alpha <- 1
  expect_error(drmTMB::association(altered, type = "fitted"), "misaligned")
  altered$eta_internal <- 0.1
  expect_error(drmTMB::association(altered, type = "fitted"), "misaligned")
  altered <- varying
  altered$association_coefficients[1] <- Inf
  expect_error(drmTMB::association(altered), "coefficients")
  altered <- object
  altered$eta <- NA_real_
  expect_error(drmTMB::association(altered), "eta")
  altered$eta <- NULL
  expect_error(drmTMB::association(altered), "eta")
  for (bad in list(NULL, 0.5, c(0, 0.5, 1), c(0.5, NA, 0.5), rep(TRUE, 3))) {
    altered <- object
    altered$components$binary_p <- bad
    expect_error(stats::fitted(altered), "predictions")
  }
  altered <- object
  altered$response_names <- c("same", "same")
  expect_error(stats::fitted(altered), "response names")
  altered <- object
  altered$margin_order <- c(fit_1 = "bernoulli", fit_2 = "bernoulli")
  expect_error(stats::fitted(altered), "margin order")
  binary <- wave16b_binary_pair()
  expect_identical(names(stats::fitted(binary)), c("first", "second"))
  binary$components$binary_2_p <- 0.5
  expect_error(stats::fitted(binary), "predictions")
})

test_that("wave16b unresolved fits retain frozen marginal access only", {
  object <- wave16b_pair()
  object$status <- "boundary_unresolved"
  object$eta <- NA_real_
  expect_error(drmTMB::association(object), "boundary-unresolved")
  expect_error(stats::predict(object, type = "eta"), "boundary-unresolved")
  expect_error(stats::simulate(object), "boundary-unresolved")
  expect_equal(stats::predict(object), stats::fitted(object))
  expect_null(summary(object)$association)
})

test_that("wave16b NB2 components require aligned finite supported vectors", {
  validate <- drmTMB:::drm_pair_validate_nbinom2_components
  expect_silent(validate(c(0L, 2L), c(1, 2), c(0.5, 0.8)))
  expect_silent(validate(0, 1, 0.5))
  for (value in list(NULL, numeric(), TRUE, NA_real_, NaN, Inf, -Inf,
      "1", list(1), matrix(1), 1 + 0i)) {
    expect_error(validate(value, 1, 1), "NB2")
    expect_error(validate(0, value, 1), "NB2")
    expect_error(validate(0, 1, value), "NB2")
  }
  for (value in c(-1, 0.5)) expect_error(validate(value, 1, 1), "integer counts")
  for (value in c(-1, 0)) {
    expect_error(validate(0, value, 1), "positive")
    expect_error(validate(0, 1, value), "positive")
  }
  expect_error(validate(0:1, 1, c(1, 1)), "NB2")
  expect_error(validate(0:1, c(1, 1), 1), "NB2")
  expect_error(validate(numeric(), numeric(), numeric()), "NB2")
})

test_that("wave16b Newton polishing validates parameters and controls", {
  polish <- drmTMB:::drm_pair_polish_optimum
  objective <- function(x) sum(x^2)
  expect_error(polish(NULL, 0), "objective")
  for (par in list(NULL, numeric(), TRUE, NA_real_, NaN, Inf, c(0, -Inf),
      "0", list(0), matrix(0))) {
    expect_error(polish(objective, par), "par")
  }
  for (bad in list(NULL, 0, -1, TRUE, Inf, NaN, NA_real_, c(1, 2), "1")) {
    expect_error(polish(objective, 0, h = bad), "h")
    expect_error(polish(objective, 0, bound = bad), "bound")
  }
  for (bad in list(-1, Inf, -Inf, NaN, TRUE, NA_real_, c(1, 2))) {
    expect_error(polish(objective, 0, max_step = bad), "max_step")
    expect_error(polish(objective, 0, step_tol = bad), "step_tol")
  }
  for (bad in list(NULL, numeric(), -1, -Inf, NaN, TRUE, NA_real_,
      c(1, 2), "1", list(1), matrix(1), 1 + 0i)) {
    expect_error(polish(objective, 0, rise_tol = bad), "rise_tol")
  }
  expect_identical(polish(objective, 0, rise_tol = Inf), 0)
  expect_identical(polish(objective, 0, rise_tol = 0), 0)
  steep <- function(x) exp(1e4 * x) - 1e4 * x
  expect_lt(polish(steep, 0, rise_tol = Inf), 0)
  for (bad in list(-1, 0.5, Inf, TRUE, NA_real_, 1e100, "1")) {
    expect_error(polish(objective, 0, max_iter = bad), "max_iter")
  }
  expect_identical(polish(objective, 1e-5, max_iter = 0), 1e-5)
  expect_identical(polish(objective, 1e-5, max_step = 0), 1e-5)
  expect_identical(polish(objective, 8), 8)
  expect_identical(polish(objective, 1, h = 1e-200), 1)
  expect_identical(polish(objective, 1, h = 1e200), 1)
})

test_that("wave16b Newton polishing fails closed on unreliable numerical evaluations", {
  polish <- drmTMB:::drm_pair_polish_optimum
  start <- c(1e-5, -2e-5)
  expect_equal(polish(function(x) sum(x^2), start), c(0, 0), tolerance = 1e-12)
  expect_equal(polish(function(x) x[1]^2 + x[1] * x[2] + 2 * x[2]^2, start),
    c(0, 0), tolerance = 1e-12)
  for (bad in list(NULL, numeric(), NA_real_, Inf, -Inf, NaN, TRUE, "0", c(1, 2),
      .Machine$double.xmax)) {
    expect_identical(polish(function(x) bad, start), start)
  }
  expect_identical(polish(function(x) if (x == 0) 0 else Inf, 0), 0)
  expect_identical(polish(function(x) if (sum(x != 0) == 2) NaN else sum(x^2),
    c(0, 0)), c(0, 0))
  expect_identical(polish(function(x) -sum(x^2), start), start)
  expect_identical(polish(function(x) 1, start), start)
  expect_identical(polish(function(x) sum(x^2), c(1, 2)), c(1, 2))
  expect_identical(polish(function(x) exp(1e4 * x) - 1e4 * x, 0), 0)
  expect_identical(polish(function(x) if (abs(x) < 1e-8) Inf else x^2, 1e-5), 1e-5)
  expect_identical(polish(function(x) if (x == 0) 0 else 1e300, 0, h = 1e-10), 0)
  expect_identical(polish(function(x) if (x == 0) 0 else sign(x) * 1e300,
    0, h = 1e-10), 0)
})

test_that("wave16b rectangle helpers return structured invalid-input failures", {
  binary <- drmTMB:::drm_pair_bernoulli_nbinom2_rectangle_probability
  counts <- drmTMB:::drm_pair_nbinom2_nbinom2_rectangle_probability
  bargs <- list(binary_y = 1, binary_p = 0.4, nbinom2_y = 0,
    nbinom2_mu = 2, nbinom2_sigma = 0.5, eta = 0)
  nargs <- list(y_1 = 0, mu_1 = 2, sigma_1 = 0.5,
    y_2 = 1, mu_2 = 3, sigma_2 = 0.6, eta = 0)
  expect_identical(do.call(binary, bargs)$status, "ok")
  expect_identical(do.call(counts, nargs)$status, "ok")
  for (field in c(names(bargs), "integration_rel_tol", "integration_abs_tol")) {
    bad <- bargs
    bad[[field]] <- c(1, 2)
    expect_identical(do.call(binary, bad)$status, "invalid_input")
  }
  for (field in c(names(nargs), "integration_rel_tol", "integration_abs_tol")) {
    bad <- nargs
    bad[[field]] <- NA_real_
    expect_identical(do.call(counts, bad)$status, "invalid_input")
  }
  expect_identical(binary(1, 0.5, -1, 2, 1, 0)$status, "invalid_input")
  expect_identical(binary(1, 0.5, 0.5, 2, 1, 0)$status, "invalid_input")
  expect_identical(counts(0, 0, 1, 1, 2, 1, 0)$status, "invalid_input")
  expect_identical(counts(0, 1, 1, 1, 2, 1, 1)$status, "invalid_input")
})
