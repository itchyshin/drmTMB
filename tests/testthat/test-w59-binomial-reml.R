# Exercise the compiled objective at prescribed predictors. A constant response
# isolates one log probability without subtracting an O(1) contribution.
w59_binary_objective <- function(link, y) {
  fit <- drmTMB(
    bf(y ~ 1), family = stats::binomial(link), data = data.frame(y = rep(y, 4)),
    control = drm_control(se = FALSE)
  )
  fit$obj
}

test_that("cloglog keeps the loss, score and curvature in both tails", {
  expect_warning(obj <- w59_binary_objective("cloglog", 1), "separation")
  for (eta in c(-800, -710, -500, -40, -15, -5.0001, -5, -4.9999, 0, 4, 5, 6.6)) {
    t <- exp(eta)
    # log(1-exp(-t)) = eta - t/2 + t^2/24 + O(t^4).
    logp <- if (eta < -20) eta else if (t < 1) log(-expm1(-t)) else log1p(-exp(-t))
    score <- if (t == 0) 1 else if (t < 1) t / expm1(t) else t * exp(-t) / -expm1(-t)
    info <- if (t < 1e-5) t / 2 - t^2 / 6 else score * (t + score - 1)
    expect_equal(obj$fn(eta) / (-4 * logp), 1, tolerance = 1e-12)
    expect_equal(as.numeric(obj$gr(eta)) / (-4 * score), 1, tolerance = 1e-12)
    h <- as.numeric(obj$he(eta)) / 4
    if (info == 0) {
      expect_equal(h, 0)
    } else {
      expect_equal(h / info, 1, tolerance = 1e-9)
    }
  }
  for (eta in c(7, 40, 800)) {
    expect_equal(c(obj$fn(eta), obj$gr(eta), obj$he(eta)), numeric(3))
  }
  expect_warning(fail <- w59_binary_objective("cloglog", 0), "separation")
  for (eta in c(-800, -500, -5, 0, 4, 40, 500)) {
    loss <- c(fail$fn(eta), fail$gr(eta), fail$he(eta))
    if (eta == -800) {
      expect_equal(loss, numeric(3))
    } else {
      expect_equal(loss / (4 * exp(eta)), rep(1, 3), tolerance = 1e-12)
    }
  }
})

test_that("probit preserves small log probabilities and success/failure symmetry", {
  expect_warning(yes <- w59_binary_objective("probit", 1), "separation")
  expect_warning(no <- w59_binary_objective("probit", 0), "separation")
  for (eta in c(-40, -20.01, -15.001, -15, -14.999, -10, -4, 0,
                3.999, 4, 4.001, 8, 9, 20, 30)) {
    logp <- pnorm(eta, log.p = TRUE)
    score <- exp(dnorm(eta, log = TRUE) - logp)
    nll <- c(yes$fn(eta), yes$gr(eta), yes$he(eta)) / 4
    expect_equal(nll[1] / -logp, 1, tolerance = 1e-13)
    expect_equal(nll[2] / -score, 1, tolerance = 1e-11)
    expect_equal(nll[3] / (score * (eta + score)), 1, tolerance = 1e-8)
    mirrored <- c(no$fn(-eta), -no$gr(-eta), no$he(-eta)) / 4
    expect_equal(mirrored, nll, tolerance = 1e-12)
  }
})

w59_binomial_data <- function() {
  d <- read.csv(test_path("fixtures", "w59-binomial-reml", "data.csv"))
  d$g <- factor(d$g)
  d
}

# Two copies of the same 16 group patterns under distinct IDs. Eight groups
# have just two ordinary rows. Three offsets in existing groups give outcomes
# with effectively unit probability. Their likelihood contributions vanish.
w59_check_laplace <- function(link, reml) {
  d <- w59_binomial_data()
  fit_one <- function(dat) {
    drmTMB(
      bf(y ~ x + offset(o) + (1 | g)), family = stats::binomial(link),
      data = dat, REML = reml
    )
  }
  fit <- fit_one(d)
  core <- fit_one(d[d$o == 0, ])
  estimator <- if (reml) "REML" else "ML"
  expect_identical(fit$estimator, estimator)
  if (reml) {
    expect_false(fit$estimator_exact)
    refit <- update(fit, data = d)
    expect_identical(refit$estimator, "REML")
    expect_equal(refit$opt$objective, fit$opt$objective, tolerance = 1e-9)
    expect_equal(coef(refit)$mu, coef(fit)$mu, tolerance = 1e-7)
  } else {
    # DRModels.drm(..., marginal = :Laplace), same rows and offsets.
    ml <- read.csv(test_path("fixtures", "w59-binomial-reml", "ml.csv"))
    ml <- ml[ml$link == link, ]
    expect_equal(nrow(ml), 1L)
    expect_lt(abs(-as.numeric(logLik(fit)) - ml$nll), 1e-7)
    expect_equal(
      unname(fit$opt$par), c(ml$intercept, ml$slope, ml$logsd), tolerance = 1e-6
    )
    expect_equal(
      unname(sqrt(diag(fit$sdr$cov.fixed))),
      c(ml$se_intercept, ml$se_slope, ml$se_logsd), tolerance = 1e-5
    )
  }
  expect_true(is_converged(fit))
  expect_true(is_converged(core))
  expect_true(isTRUE(fit$sdr$pdHess))
  expect_equal(as.numeric(logLik(fit)), as.numeric(logLik(core)), tolerance = 1e-9)
  expect_equal(coef(fit)$mu, coef(core)$mu, tolerance = 1e-6)
  expect_equal(fit$sdpars$mu, core$sdpars$mu, tolerance = 1e-6)
  expect_equal(vcov(fit), vcov(core), tolerance = 1e-5)
  beta <- coef(fit)$mu
  eta <- beta[[1]] + beta[[2]] * d$x + d$o
  p <- switch(link, logit = plogis(eta), probit = pnorm(eta),
              cloglog = -expm1(-exp(eta)))
  expect_equal(as.numeric(predict(fit, newdata = d)), p, tolerance = 1e-10)

  # Independently integrated in tools/drmjl-parity/binomial-reml/reference.jl.
  # ML leaves both betas outside the integral. REML integrates them with u.
  ref <- read.csv(test_path("fixtures", "w59-binomial-reml", "reference.csv"))
  ref <- ref[ref$link == link & ref$estimator == estimator, ]
  expect_identical(ref$logsd, c(-0.6, 0.2))
  expect_identical(names(fit$obj$par), c(if (!reml) rep("beta_mu", 2), "log_sd_mu"))
  for (i in seq_len(nrow(ref))) {
    par <- c(if (!reml) c(-0.4, 0.3), ref$logsd[i])
    nll <- fit$obj$fn(par)
    gradient <- as.numeric(fit$obj$gr(par))
    expect_lt(abs(nll - ref$nll[i]), 1e-7)
    expect_lt(abs(tail(gradient, 1) - ref$gradient[i]), 1e-6)
  }
}

test_that("binary ML matches Julia row likelihoods integrated over group effects", {
  for (link in c("logit", "probit", "cloglog")) w59_check_laplace(link, FALSE)
})

test_that("binary REML matches joint Laplace integration of beta and group effects", {
  for (link in c("logit", "probit", "cloglog")) w59_check_laplace(link, TRUE)
})

test_that("binomial REML still refuses fixed, SD and combined priors", {
  d <- w59_binomial_data()
  priors <- data.frame(
    prior = c("normal(0,1)", "gamma(1,2)"), class = c("fixef", "ranef_sd"),
    coef = c("x", "g")
  )
  for (rows in list(1L, 2L, 1:2)) {
    expect_error(
      drmTMB(bf(y ~ x + (1 | g)), data = d, family = stats::binomial(),
             REML = TRUE, priors = priors[rows, ]),
      "require ML mode"
    )
  }
})
