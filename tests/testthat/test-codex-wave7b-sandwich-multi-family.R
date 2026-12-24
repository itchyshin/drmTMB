# Regression tests for the shared staged sandwich and its NB2 adapters.
# These tests exercise analytic blocks and stored inference directly; no
# fitted TMB object, numerical optimizer, or rectangle integration is needed.

wave7b_nb_blocks <- function(y, mu, sigma, x, z) {
  n <- length(y)
  intercept <- matrix(1, nrow = n, ncol = 1L)
  binary <- drmTMB:::drm_pair_sandwich_margin_blocks(
    binary_y = rep(c(0, 1), length.out = n),
    nbinom2_y = y,
    p = rep(0.4, n),
    mu = mu,
    sigma = sigma,
    x_b = intercept,
    x_n = x,
    z_n = z
  )
  gaussian <- drmTMB:::drm_pair_gaussian_nbinom2_sandwich_margin_blocks(
    gaussian_y = seq_len(n) / 3,
    nbinom2_y = y,
    gaussian_mu = rep(0, n),
    gaussian_sigma = rep(1.2, n),
    nbinom2_mu = mu,
    nbinom2_sigma = sigma,
    x_g = intercept,
    z_g = intercept,
    x_n = x,
    z_n = z
  )
  repeated <- drmTMB:::drm_pair_nbinom2_nbinom2_sandwich_margin_block(
    y = y, mu = mu, sigma = sigma, x = x, z = z
  )
  list(
    bernoulli_nbinom2 = list(
      score = binary$score_s,
      bread = binary$bread_ss,
      mean_score = binary$score_n,
      cross_bread = binary$bread_ns
    ),
    gaussian_nbinom2 = list(
      score = gaussian$score_n_sigma,
      bread = gaussian$bread_n_ss,
      mean_score = gaussian$score_n_mu,
      cross_bread = gaussian$bread_n_ms
    ),
    nbinom2_nbinom2 = list(
      score = repeated$score_sigma,
      bread = repeated$bread_sigma_sigma,
      mean_score = repeated$score_mu,
      cross_bread = repeated$bread_mu_sigma
    )
  )
}

# Independent zero-count reference: expand the log probability in t = mu/r,
# not the w = t/(1+t) expansion used in the implementation.
# log P(Y=0) = -mu + sum_{k>=2} (-1)^k mu t^(k-1)/k.
# Since d t / d log(sigma) = 2 t, termwise differentiation gives both
# derivatives without subtracting nearly equal floating-point quantities.
wave7b_zero_reference <- function(mu, sigma) {
  t <- mu * sigma^2
  k <- 2:30
  terms <- (-1)^k * mu * t^(k - 1) / k
  c(
    score = sum(2 * (k - 1) * terms),
    bread = -sum(4 * (k - 1)^2 * terms)
  )
}

test_that("NB2 zero-count dispersion derivatives survive the Poisson limit", {
  cases <- list(
    c(mu = 1, sigma = 2^(-20)),
    c(mu = 3, sigma = 2^(-18)),
    c(mu = 0.125, sigma = 2^(-16)),
    c(mu = 2, sigma = 0.05),
    c(mu = 1, sigma = 0.1)
  )
  one <- matrix(1, 1L, 1L)
  for (case in cases) {
    mu <- unname(case[['mu']])
    sigma <- unname(case[['sigma']])
    reference <- wave7b_zero_reference(mu, sigma)
    blocks <- wave7b_nb_blocks(0, mu, sigma, one, one)
    for (route in names(blocks)) {
      block <- blocks[[route]]
      expect_identical(dim(block$score), c(1L, 1L), info = route)
      expect_identical(dim(block$bread), c(1L, 1L), info = route)
      expect_true(is.finite(block$score[1, 1]), info = route)
      expect_true(is.finite(block$bread[1, 1]), info = route)
      expect_gt(block$score[1, 1], 0)
      expect_lt(block$bread[1, 1], 0)
      # Ratios are essential: an absolute tolerance alone would accept zero
      # for the smallest correct derivatives in these fixtures.
      expect_equal(
        block$score[1, 1] / reference[['score']], 1,
        tolerance = 1e-11, info = route
      )
      expect_equal(
        block$bread[1, 1] / reference[['bread']], 1,
        tolerance = 1e-11, info = route
      )
    }
  }
})

test_that("NB2 zero-count stabilization preserves row weights and design shapes", {
  y <- rep(0, 4L)
  mu <- c(0.5, 1, 3, 2)
  sigma <- c(2^(-19), 2^(-20), 2^(-18), 2^(-17))
  x <- cbind(intercept = 1, slope = c(-2, 0, 1, 3))
  z <- cbind(intercept = 1, contrast = c(1, -1, 2, -2))
  reference <- vapply(seq_along(y), function(i) {
    wave7b_zero_reference(mu[i], sigma[i])
  }, numeric(2L))
  expected_score <- z * reference['score', ]
  expected_bread <- crossprod(z, z * reference['bread', ]) / length(y)
  r <- sigma^(-2)
  expected_mean <- x * (r * (y - mu) / (r + mu))
  expected_cross <- crossprod(
    x, z * (2 * r * mu * (y - mu) / (r + mu)^2)
  ) / length(y)
  blocks <- wave7b_nb_blocks(y, mu, sigma, x, z)
  for (route in names(blocks)) {
    block <- blocks[[route]]
    expect_identical(dim(block$score), c(4L, 2L), info = route)
    expect_identical(dim(block$bread), c(2L, 2L), info = route)
    expect_equal(
      block$score / max(abs(expected_score)),
      expected_score / max(abs(expected_score)),
      tolerance = 1e-12, info = route
    )
    expect_equal(
      block$bread / max(abs(expected_bread)),
      expected_bread / max(abs(expected_bread)),
      tolerance = 1e-12, info = route
    )
    expect_equal(block$mean_score, expected_mean, tolerance = 1e-13,
                 info = route)
    expect_equal(
      block$cross_bread / max(abs(expected_cross)),
      expected_cross / max(abs(expected_cross)),
      tolerance = 1e-13, info = route
    )
    expect_equal(block$bread, t(block$bread), tolerance = 1e-13,
                 info = route)
  }
})

test_that("mixed NB2 rows stabilize only the cancellation-prone zero counts", {
  y <- c(0, 3, 0, 1, 0)
  mu <- c(1, 2.2, 0.75, 1.3, 2.5)
  sigma <- c(2^(-20), 0.7, 0.8, 1.1, 2^(-18))
  n <- length(y)
  x <- matrix(1, n, 1L)
  # Identity design isolates each row's curvature on its own diagonal.
  z <- diag(n)
  blocks <- wave7b_nb_blocks(y, mu, sigma, x, z)
  for (route in names(blocks)) {
    block <- blocks[[route]]
    expect_identical(dim(block$score), c(n, n), info = route)
    expect_identical(dim(block$bread), c(n, n), info = route)
    expect_equal(block$score[row(block$score) != col(block$score)],
                 rep(0, n * (n - 1L)), info = route)
    expect_equal(block$bread[row(block$bread) != col(block$bread)],
                 rep(0, n * (n - 1L)), info = route)
    for (i in c(1L, 5L)) {
      reference <- wave7b_zero_reference(mu[i], sigma[i])
      expect_equal(
        block$score[i, i] / reference[['score']], 1,
        tolerance = 1e-11, info = route
      )
      expect_equal(
        n * block$bread[i, i] / reference[['bread']], 1,
        tolerance = 1e-11, info = route
      )
    }
    for (i in 2:4) {
      # Independent five-point differentiation of the ordinary NB2 log pmf.
      logp <- function(tau) {
        stats::dnbinom(y[i], size = exp(-2 * tau), mu = mu[i], log = TRUE)
      }
      tau <- log(sigma[i])
      h <- 0.002
      values <- vapply(-2:2, function(j) logp(tau + j * h), numeric(1L))
      score <- sum(c(1, -8, 0, 8, -1) * values) / (12 * h)
      bread <- -sum(c(-1, 16, -30, 16, -1) * values) / (12 * h^2)
      expect_equal(block$score[i, i], score, tolerance = 1e-7,
                   info = route)
      expect_equal(n * block$bread[i, i], bread, tolerance = 1e-6,
                   info = route)
    }
  }
})

test_that("NB2 dispersion stabilization handles shared scalar parameters", {
  y <- c(0, 0, 0)
  mu <- 1
  sigma <- 2^(-20)
  z <- matrix(1, 3L, 1L)
  reference <- wave7b_zero_reference(mu, sigma)
  blocks <- wave7b_nb_blocks(y, mu, sigma, z, z)
  for (route in names(blocks)) {
    block <- blocks[[route]]
    expect_equal(
      as.vector(block$score) / reference[['score']], rep(1, 3L),
      tolerance = 1e-11, info = route
    )
    expect_equal(
      block$bread[1, 1] / reference[['bread']], 1,
      tolerance = 1e-11, info = route
    )
  }
})

wave7b_inference_object <- function() {
  labels <- c('alpha:(Intercept)', 'alpha:x[1]+z')
  covariance <- matrix(
    c(0.04, 0.01, 0.01, 0.09), 2L, 2L,
    dimnames = list(labels, labels)
  )
  structure(
    list(
      status = 'interior',
      association_coefficients = stats::setNames(
        c(0.2, -0.1), c('(Intercept)', 'x[1]+z')
      ),
      alpha_inference = list(
        status = 'available',
        covariance = covariance,
        se = stats::setNames(c(0.2, 0.3), labels),
        scale = 'alpha',
        method = 'two-stage Godambe-Wald'
      )
    ),
    class = 'drm_pair_association'
  )
}

test_that("valid stored alpha uncertainty retains named and unnamed vectors", {
  object <- wave7b_inference_object()
  validate <- drmTMB:::drm_pair_public_alpha_inference
  expect_identical(validate(object), object$alpha_inference)
  object$status <- 'near_boundary'
  expect_identical(validate(object), object$alpha_inference)
  object$alpha_inference$se <- unname(object$alpha_inference$se)
  expect_identical(validate(object), object$alpha_inference)
  dimnames(object$alpha_inference$covariance) <- NULL
  expect_identical(validate(object), object$alpha_inference)
})

test_that("scalar alpha uncertainty remains valid for an intercept-only fit", {
  object <- wave7b_inference_object()
  object$association_coefficients <- c('(Intercept)' = 0.2)
  object$alpha_inference$covariance <- matrix(
    0.04, 1L, 1L, dimnames = list('alpha', 'alpha')
  )
  object$alpha_inference$se <- c(alpha = 0.2)
  expect_identical(
    drmTMB:::drm_pair_public_alpha_inference(object),
    object$alpha_inference
  )
  object$alpha_inference$se <- 0.2
  expect_identical(
    drmTMB:::drm_pair_public_alpha_inference(object),
    object$alpha_inference
  )
})

test_that("missing and incorrectly shaped alpha standard errors are rejected", {
  invalid <- list(
    missing = NULL,
    empty = numeric(),
    recycled_scalar = 0.2,
    extra_entry = c(0.2, 0.3, 0.4),
    column_matrix = matrix(c(0.2, 0.3), 2L, 1L),
    row_matrix = matrix(c(0.2, 0.3), 1L, 2L),
    character_values = c('0.2', '0.3'),
    list_values = list(0.2, 0.3),
    missing_value = c(0.2, NA_real_),
    not_a_number = c(NaN, 0.3),
    infinite = c(Inf, 0.3),
    zero = c(0, 0.3),
    negative = c(-0.2, 0.3)
  )
  for (case in names(invalid)) {
    object <- wave7b_inference_object()
    object$alpha_inference[['se']] <- invalid[[case]]
    expect_error(
      drmTMB:::drm_pair_public_alpha_inference(object),
      'stored two-stage alpha covariance is invalid',
      info = case
    )
  }
  # A similarly prefixed field must not be accepted by partial $ matching.
  object <- wave7b_inference_object()
  object$alpha_inference$se_backup <- object$alpha_inference$se
  object$alpha_inference[['se']] <- NULL
  expect_error(
    drmTMB:::drm_pair_public_alpha_inference(object),
    'stored two-stage alpha covariance is invalid'
  )
})

test_that("alpha SE values and named ordering must agree with covariance", {
  validate <- drmTMB:::drm_pair_public_alpha_inference
  object <- wave7b_inference_object()
  object$alpha_inference$se <- c(0.3, 0.2)
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  object <- wave7b_inference_object()
  object$alpha_inference$se[2] <- 0.31
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  object <- wave7b_inference_object()
  object$alpha_inference$covariance[2, 2] <- 0.16
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')

  # Equal variances make a label permutation invisible to numeric checks.
  object <- wave7b_inference_object()
  object$alpha_inference$covariance[2, 2] <- 0.04
  object$alpha_inference$se[] <- 0.2
  expect_identical(validate(object), object$alpha_inference)
  names(object$alpha_inference$se) <- rev(names(object$alpha_inference$se))
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  names(object$alpha_inference$se) <- rep('alpha:(Intercept)', 2L)
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  names(object$alpha_inference$se) <- c('alpha:(Intercept)', NA_character_)
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
})

test_that("alpha SE consistency uses relative rather than absolute precision", {
  validate <- drmTMB:::drm_pair_public_alpha_inference
  object <- wave7b_inference_object()
  object$alpha_inference$covariance[,] <- diag(c(1e-24, 1e12))
  object$alpha_inference$se[] <- c(1e-12, 1e6)
  expect_identical(validate(object), object$alpha_inference)
  object$alpha_inference$se[1] <- 2e-12
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  object$alpha_inference$se[] <- c(1e-12, 1e6) * (1 + 1e-12)
  expect_identical(validate(object), object$alpha_inference)
})

test_that("invalid covariance and zero-coefficient inference fail cleanly", {
  validate <- drmTMB:::drm_pair_public_alpha_inference
  object <- wave7b_inference_object()
  object$alpha_inference$covariance <- matrix('invalid', 2L, 2L)
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  object <- wave7b_inference_object()
  object$alpha_inference$covariance[1, 2] <- Inf
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
  object <- wave7b_inference_object()
  object$association_coefficients <- numeric()
  object$alpha_inference$covariance <- matrix(numeric(), 0L, 0L)
  object$alpha_inference$se <- numeric()
  expect_error(validate(object), 'stored two-stage alpha covariance is invalid')
})

test_that("existing unavailable and boundary diagnostics retain precedence", {
  object <- wave7b_inference_object()
  object$alpha_inference <- list(
    status = 'unavailable', reason = 'bread_or_meat_unstable'
  )
  expect_error(
    drmTMB:::drm_pair_public_alpha_inference(object),
    'two-stage alpha covariance is unavailable'
  )
  object$status <- 'boundary'
  expect_error(
    drmTMB:::drm_pair_public_alpha_inference(object),
    'alpha estimate is not interior'
  )
})
