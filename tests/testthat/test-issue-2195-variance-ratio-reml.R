# Regression tests for variance-ratio inference on scale-side REML fits
# (Refs #2195).

issue_2195_fixture <- function() {
  i <- seq_len(224)
  g <- rep(seq_len(8), each = 28)
  x <- sin(i * .73)
  u <- c(
    -1.8346643600852663, -0.31398088106335004, -0.84687632140059055,
    -0.94107324955127258, -0.52815383379211189, 0.42371807888044938,
    1.6061616395128244, -0.062689573456985392
  )
  y <- 1.2 + .47 * x + .76 * u[g] +
    exp(.52 * sin(g * 2.3)) * (.32 * cos(i * .31) + .18 * sin(i * 1.13))
  dat <- data.frame(y = y, x = x, g = factor(g))
  tree <- ape::read.tree(text = paste0(
    "(((1:0.4,2:0.4):0.3,(3:0.4,4:0.4):0.3):0.3,",
    "((5:0.4,6:0.4):0.3,(7:0.4,8:0.4):0.3):0.3);"
  ))
  form <- bf(
    y ~ x + phylo(1 | g, tree = tree),
    sigma ~ 1 + phylo(1 | g, tree = tree)
  )
  list(data = dat, tree = tree, formula = form)
}

test_that("heritability(), icc(), and repeatability() support coupled phylogenetic ML and REML fits (Refs #2195)", {
  skip_if_not_installed("ape")

  fx <- issue_2195_fixture()
  ml <- drmTMB(fx$formula, data = fx$data)
  reml <- drmTMB(fx$formula, data = fx$data, REML = TRUE)

  expect_true(is_converged(ml))
  expect_true(is_converged(reml))

  # Scale-side REML marginalizes beta_sigma out of opt$par into tmb_random_names;
  # joint parameter estimates and covariance come from sdr$value / sdr$cov.
  expect_true("beta_sigma" %in% names(ml$opt$par))
  expect_false("beta_sigma" %in% names(reml$opt$par))
  expect_true("beta_sigma" %in% reml$model$tmb_random_names)
  expect_true(is.matrix(reml$sdr$cov))

  check_fit <- function(fit) {
    b0 <- unname(coef(fit)$sigma[["(Intercept)"]])
    v_mu <- unname(fit$sdpars$mu[["mu:phylo(1 | g)"]])^2
    omega <- unname(fit$sdpars$sigma[["sigma:phylo(1 | g)"]])
    expected_share <- v_mu / (v_mu + exp(2 * b0 + 2 * omega^2))

    derived <- summary(fit)$derived
    expect_equal(
      derived["derived:phylo_total_variance_share(g)", "estimate"],
      expected_share,
      tolerance = 1e-8
    )

    res_h2 <- heritability(fit, level = 0.9)
    res_icc <- icc(fit, level = 0.9)
    res_rep <- repeatability(fit, level = 0.9)

    for (res in list(res_h2, res_icc, res_rep)) {
      expect_s3_class(res, "drm_heritability")
      expect_equal(res$component, "mu:phylo(1 | g)")
      expect_equal(res$estimate, expected_share, tolerance = 1e-7)
      expect_true(is.finite(res$se))
      expect_gt(res$se, 0)
      expect_gte(res$lower, 0)
      expect_lte(res$upper, 1)
      expect_lte(res$lower, res$estimate)
      expect_gte(res$upper, res$estimate)
      expect_equal(res$level, 0.9)
      expect_equal(res$method, "delta")
    }

    # Single structured mean component: all three accessors agree.
    expect_equal(res_icc$estimate, res_h2$estimate, tolerance = 1e-12)
    expect_equal(res_rep$estimate, res_h2$estimate, tolerance = 1e-12)
    expect_equal(res_icc$se, res_h2$se, tolerance = 1e-12)
    expect_equal(res_rep$se, res_h2$se, tolerance = 1e-12)
    res_h2
  }

  h2_ml <- check_fit(ml)
  h2_reml <- check_fit(reml)

  # Confirm the REML delta-method SE uses the joint sdr$cov block across
  # log_sd_phylo (outer) and beta_sigma (marginalized).
  sdr_names <- names(reml$sdr$value)
  phylo_pos <- which(sdr_names == "log_sd_phylo")
  beta_sigma_pos <- which(sdr_names == "beta_sigma")
  expect_length(phylo_pos, 2L)
  expect_length(beta_sigma_pos, 1L)

  opt_phylo_pos <- which(names(reml$opt$par) == "log_sd_phylo")
  expect_equal(
    unname(reml$sdr$cov[phylo_pos, phylo_pos]),
    unname(reml$sdr$cov.fixed[opt_phylo_pos, opt_phylo_pos]),
    tolerance = 1e-10
  )
  expect_equal(
    unname(reml$sdr$cov[beta_sigma_pos, beta_sigma_pos]),
    unname(vcov(reml)["sigma:(Intercept)", "sigma:(Intercept)"]),
    tolerance = 1e-10
  )

  manual_reml <- drmTMB:::drm_variance_ratio_delta(
    theta_hat = reml$sdr$value,
    cov_fixed = reml$sdr$cov,
    denom_groups = list(
      list(positions = phylo_pos[[1L]], value = function(t) exp(2 * t[[1L]])),
      list(
        positions = c(beta_sigma_pos, phylo_pos[[2L]]),
        value = function(t) exp(2 * t[[1L]] + 2 * sum(exp(2 * t[-1L])))
      )
    ),
    focal_index = 1L
  )
  expect_equal(h2_reml$estimate, manual_reml$estimate, tolerance = 1e-12)
  expect_equal(h2_reml$se, manual_reml$se, tolerance = 1e-12)
  expect_true(is.finite(h2_ml$se))
})

test_that("scale-side REML variance-ratio accessors refuse cleanly when sdr$cov or se is absent (Refs #2195)", {
  skip_if_not_installed("ape")

  fx <- issue_2195_fixture()
  reml_nocov <- drmTMB(
    fx$formula,
    data = fx$data,
    REML = TRUE,
    control = drm_control(se_report_covariance = FALSE)
  )
  expect_false(is.matrix(reml_nocov$sdr$cov))
  for (fn in list(heritability, icc, repeatability)) {
    expect_error(
      fn(reml_nocov, level = 0.9),
      class = "drmTMB_variance_ratio_reml_cov_unavailable"
    )
    expect_error(fn(reml_nocov, level = 0.9), "se_report_covariance = TRUE")
  }

  reml_nose <- drmTMB(
    fx$formula,
    data = fx$data,
    REML = TRUE,
    control = drm_control(se = FALSE)
  )
  expect_error(heritability(reml_nose, level = 0.9), "se = TRUE")

  # Alignment / multiplicity guard when sdr$value disagrees with opt$par.
  reml <- drmTMB(fx$formula, data = fx$data, REML = TRUE)
  bad_names <- reml
  bad_names$sdr$cov <- structure(
    reml$sdr$cov,
    dimnames = list(
      paste0("wrong_", seq_len(nrow(reml$sdr$cov))),
      paste0("wrong_", seq_len(ncol(reml$sdr$cov)))
    )
  )
  expect_error(heritability(bad_names), "do not match")

  bad_count <- reml
  bad_count$opt$par <- c(reml$opt$par, log_sd_phylo = 0)
  expect_error(heritability(bad_count), "do not match")
})

test_that("ordinary mean and residual-scale random intercepts work under REML too (Refs #2195)", {
  set.seed(20260914)
  n_g <- 40L
  n_each <- 10L
  g <- factor(rep(seq_len(n_g), each = n_each))
  n <- length(g)
  u_mu <- stats::rnorm(n_g, sd = 0.7)
  u_sigma <- stats::rnorm(n_g, sd = 0.6)
  y <- 1 + u_mu[g] + stats::rnorm(n, sd = exp(-0.3 + u_sigma[g]))
  dat <- data.frame(y = y, g = g)

  reml_ord <- drmTMB(
    bf(y ~ 1 + (1 | g), sigma ~ 1 + (1 | g)),
    data = dat,
    REML = TRUE
  )
  expect_true(is_converged(reml_ord))
  expect_false("beta_sigma" %in% names(reml_ord$opt$par))
  expect_true("beta_sigma" %in% reml_ord$model$tmb_random_names)

  b0 <- unname(coef(reml_ord)$sigma[["(Intercept)"]])
  v_mu <- unname(reml_ord$sdpars$mu[["(1 | g)"]])^2
  omega <- unname(reml_ord$sdpars$sigma[["(1 | g)"]])
  expected_share <- v_mu / (v_mu + exp(2 * b0 + 2 * omega^2))

  for (fn in list(heritability, icc, repeatability)) {
    res <- fn(reml_ord)
    expect_equal(res$estimate, expected_share, tolerance = 1e-7)
    expect_true(is.finite(res$se))
    expect_gt(res$se, 0)
  }
})
