wave8b_binomial_ll <- function(eta, y, trials) {
  drmTMB:::drm_o3_cluster_ll(
    u = 0, beta = 1, theta = NULL, family = "binomial",
    Xm = matrix(eta, ncol = 1L), zm = rep(0, length(eta)),
    ym = y, trials = trials
  )
}

test_that("AGHQ binomial likelihood preserves the conditional likelihood convention", {
  ll <- wave8b_binomial_ll
  eta <- c(-3, -0.5, 0, 0.75, 4)
  y <- c(0, 2, 1, 4, 3)
  trials <- c(2, 5, 2, 4, 6)
  reference <- sum(
    stats::dbinom(y, trials, stats::plogis(eta), log = TRUE) -
      lchoose(trials, y)
  )
  expect_equal(ll(eta, y, trials), reference, tolerance = 1e-13)
  expect_equal(ll(-eta, trials - y, trials), reference, tolerance = 1e-13)
  expect_equal(ll(0, 3, 7), -7 * log(2), tolerance = 1e-14)

  # Empty clusters occur inside the mode calculation when all loadings are zero.
  expect_identical(ll(numeric(), numeric(), numeric()), 0)
  expect_true(is.na(ll(NA_real_, 0, 1)))
  expect_true(is.na(ll(c(1, -1), c(1, NA_real_), c(1, 1))))
  expect_true(is.na(ll(1, 1, NA_real_)))
  expect_equal(ll(c(-Inf, Inf), c(0, 0), c(0, 0)), 0)
})

test_that("AGHQ binomial likelihood is stable in both predictor tails", {
  ll <- wave8b_binomial_ll
  # At 40 the old subtraction rounded an all-success log likelihood to zero.
  tiny <- -3 * log1p(exp(-40))
  positive <- ll(40, 3, 3)
  negative <- ll(-40, 0, 3)
  expect_lt(positive, 0)
  expect_lt(negative, 0)
  expect_equal(positive / tiny, 1, tolerance = 1e-14)
  expect_equal(negative / tiny, 1, tolerance = 1e-14)

  # exp(1000) overflows, but these likelihood contributions are representable.
  expect_equal(ll(1000, 4, 4), 0)
  expect_equal(ll(-1000, 0, 4), 0)
  expect_equal(ll(1000, 3, 4), -1000)
  expect_equal(ll(-1000, 1, 4), -1000)
  mixed <- ll(
    c(1000, -1000, 800, -800, 0),
    c(3, 2, 2, 0, 1), c(4, 6, 2, 3, 5)
  )
  expect_equal(mixed, -3000 - 5 * log(2), tolerance = 1e-14)

  # Even the individual products y * eta and trials * eta can overflow.
  expect_equal(ll(1e308, 3, 4) / 1e308, -1)
  expect_equal(ll(Inf, 4, 4), 0)
  expect_equal(ll(-Inf, 0, 4), 0)
  expect_identical(ll(Inf, 3, 4), -Inf)
  expect_identical(ll(-Inf, 1, 4), -Inf)
})

test_that("AGHQ preserves representable losses after unweighted tail underflow", {
  ll <- wave8b_binomial_ll
  # The count is an exactly representable integer. The unweighted tail
  # underflows, but the weighted likelihood contribution is a normal double.
  n <- 2^80
  expect_identical(exp(-750), 0)
  reference <- -exp(log(n) - 750)
  expect_gt(abs(reference), .Machine$double.xmin)
  expect_equal(ll(750, n, n) / reference, 1, tolerance = 2e-13)
  expect_equal(ll(-750, 0, n) / reference, 1, tolerance = 2e-13)
  expect_equal(
    ll(c(750, -750), c(n, 0), c(n, 2 * n)) / reference,
    3, tolerance = 2e-13
  )
  # The extreme-row branch must not disturb scalar recycling or missing rows.
  expect_equal(
    ll(c(750, -750), c(n, 0), n) / reference,
    2, tolerance = 2e-13
  )
  expect_true(is.na(ll(c(750, NA_real_), c(n, 0), c(n, 1))))
})

test_that("AGHQ integrates a saturated binomial cluster without corrupting its mode", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  z <- c(1, -1)
  y <- c(3, 2)
  sd <- 0.75
  mode <- drmTMB:::drm_o3_mode(
    beta = 1000, theta = NULL, sd = sd, family = "binomial",
    Xm = X, zm = z, ym = y, trials = y
  )
  expect_true(mode$ok)
  expect_equal(mode$uhat, 0, tolerance = 1e-12)
  expect_equal(mode$tau, sd, tolerance = 1e-12)

  # The conditional likelihood is one to machine precision, leaving only
  # the normalized Gaussian density to integrate at either quadrature order.
  for (nq in c(1L, 5L)) {
    marginal <- drmTMB:::drm_o3_marginal_ll(
      beta = 1000, theta = NULL, sd = sd, family = "binomial",
      X = X, z = z, y = y, group_idx = list(1:2), trials = y,
      nodes = drmTMB:::drm_o3_gh(nq)
    )
    expect_true(is.finite(marginal))
    expect_equal(marginal, 0, tolerance = 1e-12)
  }
})

test_that("AGHQ preserves minus infinity when every quadrature node has zero mass", {
  # All inputs are finite. Zero loadings keep the mode well defined, while
  # the first cluster's two opposing outcomes overflow the linear loss.
  for (nq in c(1L, 5L)) {
    marginal <- drmTMB:::drm_o3_marginal_ll(
      beta = 1e308, theta = NULL, sd = 0.75, family = "binomial",
      X = matrix(c(1, 0), ncol = 1L), z = c(0, 0), y = c(0, 1),
      group_idx = list(1L, 2L), trials = c(2, 1),
      nodes = drmTMB:::drm_o3_gh(nq)
    )
    expect_identical(marginal, -Inf)
  }
})

test_that("AGHQ parameter splitting retains all ordinal cutpoints at p zero", {
  for (theta in list(c(first = -0.3), c(first = -1, gap1 = 0.2, gap2 = -0.4))) {
    split <- drmTMB:::drm_o3_split(theta, "cumulative_logit", 0L)
    expect_length(split$beta, 0L)
    expect_identical(split$theta, theta)
    expect_equal(
      length(split$theta),
      drmTMB:::drm_o3_npar("cumulative_logit", 0L, length(theta) + 1L)
    )

    beta <- c(x = 0.5, z = -0.2)
    ordinary <- drmTMB:::drm_o3_split(c(beta, theta), "cumulative_logit", 2L)
    expect_identical(ordinary$beta, beta)
    expect_identical(ordinary$theta, theta)
  }
  binomial <- drmTMB:::drm_o3_split(numeric(), "binomial", 0L)
  expect_identical(binomial$beta, numeric())
  expect_null(binomial$theta)
})

test_that("AGHQ fits an ordinal threshold-only design with no beta columns", {
  # Zero loadings reduce the marginal to an ordinary ordinal likelihood.
  # Equal category counts give exact cumulative probabilities 1/3 and 2/3.
  y <- rep(1:3, times = 2L)
  X <- matrix(numeric(), nrow = length(y), ncol = 0L)
  fit <- drmTMB:::drm_o3_fit(
    y = y, X = X, z = rep(0, length(y)), group = rep(1:2, each = 3L),
    family = "cumulative_logit", estimator = "aghq", nodes = 1L,
    n_categories = 3L
  )
  expect_length(fit$beta, 0L)
  expect_length(fit$theta, 2L)
  expect_true(all(is.finite(fit$theta)))
  expect_equal(fit$theta, c(-log(2), log(2 * log(2))), tolerance = 1e-3)
  cuts <- c(fit$theta[1L], fit$theta[1L] + exp(fit$theta[2L]))
  expect_equal(stats::plogis(cuts), c(1 / 3, 2 / 3), tolerance = 1e-3)
})

test_that("Cox-Reid profiles a single ordinal cutpoint with no beta columns", {
  # One observation in the first category and three in the second imply
  # theta = logit(1/4) and observed information 4 * (1/4) * (3/4).
  result <- drmTMB:::drm_o3_cr_negll(
    sd = 0.75, family = "cumulative_logit",
    X = matrix(numeric(), nrow = 4L, ncol = 0L), z = rep(0, 4L),
    y = c(1L, 2L, 2L, 2L), group_idx = list(1:4), trials = rep(1, 4L),
    K = 2L, nodes = drmTMB:::drm_o3_gh(1L), psi_start = -log(3)
  )
  expected <- -log(0.25) - 3 * log(0.75) + 0.5 * log(0.75)
  expect_length(result$psi, 1L)
  expect_equal(result$psi, -log(3), tolerance = 1e-5)
  expect_equal(result$value, expected, tolerance = 1e-5)
})

test_that("phylogenetic PC priors reject unrepresentable exponential rates", {
  # Each argument independently satisfies its documented domain.
  tiny_scale <- .Machine$double.xmin
  huge_scale <- .Machine$double.xmax
  near_one <- 1 - .Machine$double.eps
  expect_true(is.infinite(-log(exp(-8)) / tiny_scale))
  expect_identical(-log(near_one) / huge_scale, 0)

  expect_error(
    drmTMB::drm_phylo_penalty(sd_u = tiny_scale, sd_alpha = exp(-8)),
    "finite positive exponential prior rate"
  )
  expect_error(
    drmTMB::drm_phylo_penalty(sd_u = huge_scale, sd_alpha = near_one),
    "finite positive exponential prior rate"
  )
  expect_error(
    drmTMB::drm_phylo_penalty(
      sd_u = tiny_scale, sd_alpha = exp(-8), cor_sd = 0.5
    ),
    "finite positive exponential prior rate"
  )
})

test_that("phylogenetic PC priors retain representable rates near both extremes", {
  for (scale in c(.Machine$double.xmin, 1, .Machine$double.xmax)) {
    pen <- drmTMB::drm_phylo_penalty(
      sd_u = scale, sd_alpha = exp(-2), cor_sd = 0.5
    )
    expect_s3_class(pen, "drm_phylo_penalty")
    expect_true(is.finite(pen$rate))
    expect_gt(pen$rate, 0)
    expect_equal(pen$rate * scale, 2, tolerance = 1e-13)
    expect_equal(exp(-pen$rate * scale), pen$sd_alpha, tolerance = 1e-13)
    expect_identical(pen$cor_sd, 0.5)
    expect_identical(drmTMB:::drm_parse_phylo_penalty(pen), pen)
  }
  default <- drmTMB::drm_phylo_penalty()
  expect_equal(default$rate, -log(0.05))
  expect_null(default$cor_sd)
})

test_that("phylogenetic penalty parsing rejects invalid stored rates", {
  expect_null(drmTMB:::drm_parse_phylo_penalty(NULL))
  pen <- drmTMB::drm_phylo_penalty(cor_sd = 0.5)
  attr(pen, "source") <- "saved"
  expect_identical(drmTMB:::drm_parse_phylo_penalty(pen), pen)
  for (rate in list(Inf, -Inf, 0, -1, NA_real_, NaN, numeric(), c(1, 2), NULL)) {
    bad <- pen
    bad$rate <- rate
    expect_error(
      drmTMB:::drm_parse_phylo_penalty(bad),
      "finite positive exponential prior rate"
    )
  }
})

test_that("MSPL propagates effective sample size overflow with finite row weights", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  counts <- rep(1e308, 2L)
  expect_true(all(is.finite(counts)))
  expect_true(is.infinite(sum(counts)))

  for (link in c("logit", "probit", "cloglog")) {
    weights <- drmTMB:::mspl_log_weight(c(0, 0), counts, link)
    expect_true(all(is.finite(weights)))
    result <- drmTMB:::mspl_jeffreys(
      X = X, beta = 0, trials = counts, link = link
    )
    expect_s3_class(result, "drm_mspl_numerical_failure")
    expect_false(result$ok)
    expect_identical(result$code, "invalid_scaling")
    expect_match(result$message, "n_eff")
  }
})

test_that("MSPL composite never reports success with an empty scaling penalty", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  # Both factors and every row product are finite; only their sum overflows.
  result <- drmTMB:::mspl_penalty_components(
    X = X, beta = 0, variance = 0, q = 1L,
    trials = 1e154, frequency = 1e154
  )
  expect_s3_class(result, "drm_mspl_numerical_failure")
  expect_false(result$ok)
  expect_identical(result$code, "invalid_scaling")

  # Preserve the more specific existing diagnostic if a row product overflows.
  row_overflow <- drmTMB:::mspl_jeffreys(
    X = X, beta = 0, trials = 1e308, frequency = 2L
  )
  expect_s3_class(row_overflow, "drm_mspl_numerical_failure")
  expect_false(row_overflow$ok)
  expect_identical(row_overflow$code, "non_finite_log_weight")
})

test_that("MSPL retains finite large-sample scaling and a scalar composite penalty", {
  X <- matrix(1, nrow = 2L, ncol = 1L)
  result <- drmTMB:::mspl_penalty_components(
    X = X, beta = 0, variance = 0, q = 1L,
    trials = 1e307, frequency = 2L
  )
  expect_true(result$ok)
  expect_s3_class(result, "drm_mspl_penalty")
  expect_true(is.finite(result$n_eff))
  expect_equal(result$n_eff / 1e307, 4, tolerance = 1e-14)
  expect_length(result$c_n, 1L)
  expect_gt(result$c_n, 0)
  expect_equal(result$c_n * sqrt(result$n_eff), 2, tolerance = 1e-13)
  expect_length(result$nll_penalty, 1L)
  expect_true(is.finite(result$nll_penalty))
  expect_lt(result$nll_penalty, 0)
  # At eta = 0 the intercept information is n_eff / 4; log-SD zero
  # contributes no Huber penalty. Compare after undoing the tiny scaling.
  expect_equal(
    -result$nll_penalty / result$c_n,
    0.5 * log(result$n_eff / 4), tolerance = 1e-13
  )
})
