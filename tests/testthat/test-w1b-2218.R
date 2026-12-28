testthat::test_that(
  "varying group corpair uses group-specific correlations in ranef() and fitted() (#2218)",
  {
    set.seed(17591)
    id <- factor(rep(seq_len(70L), each = 5L))
    ecology <- seq(-1.5, 1.5, length.out = 70L)
    x <- stats::rnorm(length(id))
    rho <- 0.99999999 * tanh(0.30 + ecology)
    u <- stats::rnorm(70L)
    v <- rho * u + sqrt(1 - rho^2) * stats::rnorm(70L)
    e <- stats::rnorm(length(id))
    z <- 0.18 * e + sqrt(1 - 0.18^2) * stats::rnorm(length(id))
    dat <- data.frame(
      id = id,
      x = x,
      ecology = ecology[id],
      y1 = 0.2 + 0.4 * x + 0.7 * u[id] + 0.32 * e,
      y2 = -0.1 - 0.25 * x + 0.8 * v[id] + 0.43 * z
    )
    form <- bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~
        ecology
    )
    fit <- drmTMB(
      form,
      family = biv_gaussian(),
      data = dat,
      control = list(eval.max = 500, iter.max = 500)
    )

    testthat::expect_equal(fit$opt$convergence, 0)
    testthat::expect_true(fit$sdr$pdHess)

    target <- 'corpair(id, level = "group", block = "p", from = "mu1", to = "mu2")'
    rho_group <- unname(stats::predict(fit, dpar = target))
    re <- ranef(fit, "mu")
    par_list <- fit$obj$env$parList(
      fit$opt$par,
      par = fit$tmb_state$last.par.best
    )
    sd_mu <- exp(unname(par_list$log_sd_mu))
    n <- nlevels(dat$id)

    model_mu1 <- sd_mu[1L] * unname(re$latent[seq_len(n)])
    model_mu2 <- sd_mu[2L] * (
      rho_group * unname(re$latent[seq_len(n)]) +
        sqrt(1 - rho_group^2) * unname(re$latent[n + seq_len(n)])
    )

    # Confirm correlations genuinely vary across groups on this fixture.
    testthat::expect_gt(diff(range(rho_group)), 0.5)

    testthat::expect_equal(
      unname(re$values[seq_len(n)]),
      model_mu1,
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(re$values[n + seq_len(n)]),
      model_mu2,
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(re$terms[["mu1:(1 | p | id)"]]),
      model_mu1,
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(re$terms[["mu2:(1 | p | id)"]]),
      model_mu2,
      tolerance = 1e-12
    )

    rep <- fit$obj$report(fit$tmb_state$last.par.best)
    fit_means <- stats::fitted(fit)
    testthat::expect_equal(
      rho_group,
      as.numeric(rep$rho_mu_group),
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(fit_means[, "mu1"]),
      as.numeric(rep$mu1),
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(fit_means[, "mu2"]),
      as.numeric(rep$mu2),
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(stats::predict(fit, dpar = "mu2")),
      as.numeric(rep$mu2),
      tolerance = 1e-12
    )

    fixed_mu1 <- as.numeric(fit$model$X$mu1 %*% stats::coef(fit, "mu1"))
    fixed_mu2 <- as.numeric(fit$model$X$mu2 %*% stats::coef(fit, "mu2"))
    testthat::expect_equal(
      unname(fit_means[, "mu1"]) - fixed_mu1,
      model_mu1[as.integer(dat$id)],
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(fit_means[, "mu2"]) - fixed_mu2,
      model_mu2[as.integer(dat$id)],
      tolerance = 1e-12
    )

    res <- stats::residuals(fit, type = "response")
    testthat::expect_equal(
      unname(res[, "y2"]),
      dat$y2 - as.numeric(rep$mu2),
      tolerance = 1e-12
    )
  }
)

testthat::test_that(
  "varying group corpair combines with group-varying sd1/sd2 in ranef() and fitted() (#2218)",
  {
    set.seed(221802)
    n_id <- 50L
    id <- factor(rep(seq_len(n_id), each = 6L))
    ecology <- seq(-1.2, 1.2, length.out = n_id)
    x <- stats::rnorm(length(id))
    sd1_true <- exp(-0.4 + 0.25 * ecology)
    sd2_true <- exp(-0.3 - 0.20 * ecology)
    rho_true <- 0.99999999 * tanh(0.20 + 0.70 * ecology)
    u <- stats::rnorm(n_id)
    v <- rho_true * u + sqrt(1 - rho_true^2) * stats::rnorm(n_id)
    e <- stats::rnorm(length(id))
    z <- 0.15 * e + sqrt(1 - 0.15^2) * stats::rnorm(length(id))
    dat <- data.frame(
      id = id,
      x = x,
      ecology = ecology[id],
      y1 = 0.1 + 0.35 * x + (sd1_true * u)[id] + 0.30 * e,
      y2 = -0.2 - 0.20 * x + (sd2_true * v)[id] + 0.35 * z
    )
    form <- bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sd1(id) ~ ecology,
      sd2(id) ~ ecology,
      corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~
        ecology
    )
    fit <- drmTMB(
      form,
      family = biv_gaussian(),
      data = dat,
      control = list(eval.max = 500, iter.max = 500)
    )

    testthat::expect_equal(fit$opt$convergence, 0)

    target <- 'corpair(id, level = "group", block = "p", from = "mu1", to = "mu2")'
    rho_group <- unname(stats::predict(fit, dpar = target))
    sd1_group <- unname(stats::predict(fit, dpar = "sd1(id)"))
    sd2_group <- unname(stats::predict(fit, dpar = "sd2(id)"))
    re <- ranef(fit, "mu")
    rep <- fit$obj$report(fit$tmb_state$last.par.best)
    fit_means <- stats::fitted(fit)

    model_mu1 <- sd1_group * unname(re$latent[seq_len(n_id)])
    model_mu2 <- sd2_group * (
      rho_group * unname(re$latent[seq_len(n_id)]) +
        sqrt(1 - rho_group^2) * unname(re$latent[n_id + seq_len(n_id)])
    )

    testthat::expect_equal(
      unname(re$values[seq_len(n_id)]),
      model_mu1,
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(re$values[n_id + seq_len(n_id)]),
      model_mu2,
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(fit_means[, "mu1"]),
      as.numeric(rep$mu1),
      tolerance = 1e-12
    )
    testthat::expect_equal(
      unname(fit_means[, "mu2"]),
      as.numeric(rep$mu2),
      tolerance = 1e-12
    )
  }
)

testthat::test_that(
  "transform_mu_random_effects uses beta_cor_mu for group corpair and eta_cor_mu otherwise (#2218)",
  {
    n_group <- 4L
    X_vary <- cbind(`(Intercept)` = rep(1, n_group), eco = c(-1.5, -0.5, 0.5, 1.5))
    X_const <- cbind(`(Intercept)` = rep(1, n_group))
    re_base <- list(
      n_terms = 2L,
      n_re = 2L * n_group,
      term_id0 = c(rep(0L, n_group), rep(1L, n_group)),
      re_pos0 = c(rep(0L, n_group), rep(1L, n_group)),
      re_cor_id0 = c(rep(-1L, n_group), rep(0L, n_group)),
      re_pair_index0 = c(rep(-1L, n_group), seq_len(n_group) - 1L),
      n_cors = 1L,
      groups = list(as.character(seq_len(n_group)), as.character(seq_len(n_group)))
    )
    latent <- c(0.4, -0.7, 1.1, -0.2, -0.5, 0.9, -0.3, 0.8)
    sd_true <- c(0.6, 0.85)
    par <- list(
      log_sd_mu = log(sd_true),
      eta_cor_mu = 1.2,
      beta_cor_mu = c(0.25, -0.9)
    )

    re_vary <- re_base
    re_vary$cor_model <- list(
      n_models = 1L,
      level = "group",
      target_cor = 1L,
      X = X_vary
    )
    vals_vary <- drmTMB:::transform_mu_random_effects(latent, par, re_vary)
    rho_vary <- 0.99999999 * tanh(as.vector(X_vary %*% par$beta_cor_mu))
    expected_mu1 <- sd_true[1L] * latent[seq_len(n_group)]
    expected_mu2_vary <- sd_true[2L] * (
      rho_vary * latent[seq_len(n_group)] +
        sqrt(1 - rho_vary^2) * latent[n_group + seq_len(n_group)]
    )
    testthat::expect_equal(vals_vary[seq_len(n_group)], expected_mu1, tolerance = 1e-12)
    testthat::expect_equal(
      vals_vary[n_group + seq_len(n_group)],
      expected_mu2_vary,
      tolerance = 1e-12
    )

    re_intercept <- re_base
    re_intercept$cor_model <- list(
      n_models = 1L,
      level = "group",
      target_cor = 1L,
      X = X_const
    )
    vals_intercept <- drmTMB:::transform_mu_random_effects(latent, par, re_intercept)
    rho_intercept <- 0.99999999 * tanh(as.vector(X_const %*% par$beta_cor_mu[1L]))
    expected_mu2_intercept <- sd_true[2L] * (
      rho_intercept * latent[seq_len(n_group)] +
        sqrt(1 - rho_intercept^2) * latent[n_group + seq_len(n_group)]
    )
    testthat::expect_equal(
      vals_intercept[n_group + seq_len(n_group)],
      expected_mu2_intercept,
      tolerance = 1e-12
    )

    re_unmodelled <- re_base
    re_unmodelled$cor_model <- drmTMB:::empty_corpair_model()
    vals_unmodelled <- drmTMB:::transform_mu_random_effects(latent, par, re_unmodelled)
    rho_const <- 0.99999999 * tanh(par$eta_cor_mu)
    expected_mu2_const <- sd_true[2L] * (
      rho_const * latent[seq_len(n_group)] +
        sqrt(1 - rho_const^2) * latent[n_group + seq_len(n_group)]
    )
    testthat::expect_equal(
      vals_unmodelled[n_group + seq_len(n_group)],
      expected_mu2_const,
      tolerance = 1e-12
    )
  }
)
