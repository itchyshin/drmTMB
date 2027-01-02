# #1740. Independent objective checks at fitted coordinates. No claim about
# coverage follows from agreement on these deterministic data.
w63_groups <- function() {
  i <- seq_len(96)
  g <- factor(rep(seq_len(12), each = 8))
  x <- sin(.47 * i)
  shift <- cos(1.2 * as.integer(g))
  data.frame(
    g, x, binary = as.integer((37 * i) %% 101 < 50 + 12 * x + 23 * shift),
    y = .2 + .35 * x + .5 * shift + .21 * cos(1.87 * i) + .20 * sin(.72 * i)
  )
}

# Solve each standardized group mode from its score. ML integrates u only.
# Restricted fitting adds beta to the same Laplace expansion, so both the
# Hessian dimension and the Gaussian integration constant change.
w63_binary_laplace <- function(d, beta, sd, restricted) {
  X <- stats::model.matrix(~ x, d)
  Z <- sd * stats::model.matrix(~ 0 + g, d)
  fixed <- as.numeric(X %*% beta)
  u <- vapply(split(seq_len(nrow(d)), d$g), function(rows) {
    score <- function(z) {
      sd * sum(d$binary[rows] - stats::plogis(fixed[rows] + sd * z)) - z
    }
    bound <- sd * length(rows) + 1
    stats::uniroot(score, c(-bound, bound), tol = 1e-12)$root
  }, numeric(1))
  eta <- fixed + as.numeric(Z %*% u)
  w <- stats::plogis(eta) * stats::plogis(-eta)
  A <- if (restricted) cbind(X, Z) else Z
  p <- ncol(A) - ncol(Z)
  H <- crossprod(A, A * w) + diag(c(rep(0, p), rep(1, ncol(Z))))
  log_p <- stats::plogis(ifelse(d$binary == 1, eta, -eta), log.p = TRUE)
  sum(log_p) - sum(u^2) / 2 + p * log(2 * pi) / 2 - sum(log(diag(chol(H))))
}

test_that("Bernoulli ML and REML use the intended integration blocks", {
  d <- w63_groups()
  form <- bf(binary ~ x + (1 | g))
  fit <- drmTMB(form, family = binomial(), data = d, REML = TRUE)
  ml <- update(fit, REML = FALSE)
  expect_identical(fit$estimator_exact, FALSE)
  expect_identical(fit$model$tmb_random_names, c("u_mu", "beta_mu"))
  expect_identical(ml$model$tmb_random_names, "u_mu")
  for (re in c(FALSE, TRUE)) {
    f <- if (re) fit else ml
    expect_true(is_converged(f))
    expect_identical(f$estimator, if (re) "REML" else "ML")
    beta <- coef(f)$mu
    sd <- unname(f$sdpars$mu)
    expected <- w63_binary_laplace(d, beta, sd, re)
    expect_lt(abs(as.numeric(logLik(f)) - expected), 1e-7)
    expect_gt(abs(expected - w63_binary_laplace(d, beta, sd, !re)), 1e-2)
    nd <- d[c(8, 4, 1, 23), "x", drop = FALSE]
    expect_equal(
      suppressMessages(predict(f, newdata = nd)),
      stats::plogis(beta[1] + beta[2] * nd$x), tolerance = 1e-10
    )
  }
  # The bridge can refuse the ordinary group term before the REML gate.
  # A missing Julia installation must not satisfy this check.
  expect_error(
    suppressMessages(drmTMB(form, family = binomial(), data = d, REML = TRUE, engine = "julia")),
    "residual-SD label|cannot fit.*REML|REML.*not (available|supported)"
  )
})

test_that("Gaussian prior penalties retain their scales and cannot enter REML", {
  d <- w63_groups()
  form <- bf(y ~ x + (1 | g), sigma ~ 1)
  fixed <- drm_prior_normal("mu", "x", mean = .4, sd = .3)
  group <- drm_prior_sd_gamma(group = "g", shape = 3, rate = 2)
  Z <- stats::model.matrix(~ 0 + g, d)
  X <- stats::model.matrix(~ x, d)
  for (prior in list(drm_priors(fixed), drm_priors(group), drm_priors(fixed, group))) {
    for (engine in c("tmb", "julia")) {
      expect_error(
        drmTMB(form, data = d, engine = engine, priors = prior, REML = TRUE),
        "require ML mode"
      )
    }
    fit <- drmTMB(form, data = d, priors = prior)
    expect_identical(fit$estimator, "MAP")
    expect_true(is_converged(fit))
    beta <- coef(fit)$mu
    sd <- unname(fit$sdpars$mu)
    sigma <- exp(unname(coef(fit)$sigma))
    # Marginal Gaussian density on the original observations. The Gamma
    # density applies to the SD itself, without a log-SD Jacobian.
    L <- chol(sd^2 * tcrossprod(Z) + diag(sigma^2, nrow(d)))
    z <- forwardsolve(t(L), d$y - X %*% beta)
    nll <- (nrow(d) * log(2 * pi) + sum(z^2)) / 2 + sum(log(diag(L)))
    normal <- if (any(vapply(prior, identical, logical(1), fixed))) {
      -stats::dnorm(unname(beta["x"]), .4, .3, log = TRUE)
    } else 0
    gamma <- if (any(vapply(prior, identical, logical(1), group))) {
      -stats::dgamma(sd, shape = 3, rate = 2, log = TRUE)
    } else 0
    expect_lt(abs(fit$logLik + nll), 1e-7)
    expect_lt(abs(fit$fixed_prior_penalty - normal), 1e-8)
    expect_lt(abs(fit$sd_prior_penalty - gamma), 1e-8)
    expect_lt(abs(fit$penalized_objective - nll - normal - gamma), 1e-7)
    expect_error(confint(fit, method = "bootstrap", R = 2L), "prior")
    expect_error(confint(fit, method = "profile"), "prior")
    refit <- update(fit)
    expect_identical(refit$estimator, "MAP")
    expect_equal(refit$penalized_objective, fit$penalized_objective, tolerance = 1e-8)
  }
})
