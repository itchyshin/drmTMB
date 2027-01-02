make_julia_wald_re_synthetic_fit <- function(
  formula,
  coef_names,
  coefficients,
  vcov_mat,
  data,
  family = stats::gaussian(),
  family_type = "gaussian",
  estim_method = "ML",
  REML = identical(estim_method, "REML"),
  structured_sd_scales = NULL
) {
  dimnames(vcov_mat) <- list(coef_names, coef_names)
  result <- list(
    coef_names = coef_names,
    coefficients = as.numeric(coefficients),
    vcov = vcov_mat,
    loglik = -100,
    aic = 200 + 2 * length(coef_names),
    bic = 200 + log(nrow(data)) * length(coef_names),
    df = length(coef_names),
    nobs = nrow(data),
    converged = TRUE,
    estim_method = estim_method,
    fitted = rep(0, nrow(data)),
    residuals = rep(0, nrow(data)),
    sigma = if (identical(family_type, "gaussian")) rep(0.7, nrow(data)) else numeric(),
    corpairs = list()
  )
  drmTMB:::new_drmTMB_julia(
    result = result,
    call = quote(drmTMB(formula, data = data, REML = REML, engine = "julia")),
    formula = formula,
    family = family,
    data = data,
    family_type = family_type,
    structured_sd_scales = structured_sd_scales,
    requested_REML = REML,
    effective_REML = REML
  )
}

test_that("confint.drmTMB_julia(method = 'wald') emits sd:mu:(1 | g) on ML and REML fits", {
  dat <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    g = factor(rep(paste0("g", 1:4), each = 5))
  )
  form <- drmTMB::bf(y ~ x + (1 | g), sigma ~ 1)
  coef_names <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "resd_g")
  coefs <- c(0.65, 0.76, -0.42, -0.51)
  V <- diag(c(0.027, 0.0033, 0.0037, 0.042))

  for (est in c("ML", "REML")) {
    fit <- make_julia_wald_re_synthetic_fit(
      formula = form,
      coef_names = coef_names,
      coefficients = coefs,
      vcov_mat = V,
      data = dat,
      estim_method = est
    )

    ci <- stats::confint(fit, method = "wald", level = 0.95)
    expect_equal(
      ci$parm,
      c(
        "fixef:mu:(Intercept)",
        "fixef:mu:x",
        "fixef:sigma:(Intercept)",
        "sigma",
        "sd:mu:(1 | g)"
      )
    )
    sd_row <- ci[ci$parm == "sd:mu:(1 | g)", , drop = FALSE]
    z <- stats::qnorm(0.975)
    expect_equal(sd_row$scale, "response")
    expect_equal(sd_row$transformation, "exp")
    expect_equal(sd_row$conf.status, "wald")
    expect_equal(sd_row$lower, exp(-0.51 - z * sqrt(0.042)), tolerance = 1e-12)
    expect_equal(sd_row$upper, exp(-0.51 + z * sqrt(0.042)), tolerance = 1e-12)

    # Target selection aliases mirror native confint.drmTMB().
    expect_equal(
      stats::confint(fit, parm = "sd:mu:(1 | g)", method = "wald")$parm,
      "sd:mu:(1 | g)"
    )
    expect_equal(
      stats::confint(fit, parm = "random_effects", method = "wald")$parm,
      "sd:mu:(1 | g)"
    )
    expect_equal(
      stats::confint(fit, parm = "variance_components", method = "wald")$parm,
      c("sigma", "sd:mu:(1 | g)")
    )
    expect_equal(
      stats::confint(fit, parm = "fixed_effects", method = "wald")$parm,
      c("fixef:mu:(Intercept)", "fixef:mu:x", "fixef:sigma:(Intercept)")
    )

    # Listed in profile_targets() as non-profile-ready, with clear refusal on profile.
    pt <- drmTMB::profile_targets(fit)
    expect_true("sd:mu:(1 | g)" %in% pt$parm)
    expect_false(pt$profile_ready[pt$parm == "sd:mu:(1 | g)"])
    expect_error(
      stats::confint(fit, parm = "sd:mu:(1 | g)", method = "profile"),
      "listed by"
    )
  }
})

test_that("confint.drmTMB_julia(method = 'wald') emits random-slope SD and correlation rows via delta method", {
  dat <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    g = factor(rep(paste0("g", 1:4), each = 5))
  )
  form <- drmTMB::bf(y ~ x + (1 + x | g), sigma ~ 1)
  coef_names <- c(
    "mu_(Intercept)",
    "mu_x",
    "sigma_(Intercept)",
    "recov_g:L11",
    "recov_g:L22",
    "recov_g:L21"
  )
  L11 <- -0.51829338
  L22 <- -0.94449851
  L21 <- -0.04129746
  coefs <- c(0.64894059, 0.77385155, -0.38678164, L11, L22, L21)
  V <- diag(c(0.02693388, 0.01413925, 0.00417424, 0.04326663, 0.0635818437, 0.0164104041))
  V[5L, 6L] <- -0.0010684697
  V[6L, 5L] <- -0.0010684697

  fit <- make_julia_wald_re_synthetic_fit(
    formula = form,
    coef_names = coef_names,
    coefficients = coefs,
    vcov_mat = V,
    data = dat,
    estim_method = "ML"
  )

  ci <- stats::confint(fit, method = "wald", level = 0.95)
  expect_equal(
    ci$parm,
    c(
      "fixef:mu:(Intercept)",
      "fixef:mu:x",
      "fixef:sigma:(Intercept)",
      "sigma",
      "sd:mu:(1 + x | g):(Intercept)",
      "sd:mu:(1 + x | g):x",
      "cor:mu:cor((Intercept),x | g)"
    )
  )

  z <- stats::qnorm(0.975)
  r_int <- ci[ci$parm == "sd:mu:(1 + x | g):(Intercept)", , drop = FALSE]
  expect_equal(r_int$scale, "response")
  expect_equal(r_int$transformation, "exp")
  expect_equal(r_int$conf.status, "wald")
  expect_equal(r_int$lower, exp(L11 - z * sqrt(V[4L, 4L])), tolerance = 1e-12)
  expect_equal(r_int$upper, exp(L11 + z * sqrt(V[4L, 4L])), tolerance = 1e-12)

  # Delta method on log(sd_slope) = 0.5 * log(L21^2 + exp(2 * L22))
  e2v <- exp(2 * L22)
  s2 <- L21^2 + e2v
  s <- sqrt(s2)
  grad_sd <- c(e2v / s2, L21 / s2)
  V22 <- V[5:6, 5:6]
  var_log_sd <- as.numeric(t(grad_sd) %*% V22 %*% grad_sd)
  r_slp <- ci[ci$parm == "sd:mu:(1 + x | g):x", , drop = FALSE]
  expect_equal(r_slp$scale, "response")
  expect_equal(r_slp$transformation, "exp")
  expect_equal(r_slp$conf.status, "wald")
  expect_equal(r_slp$lower, exp(0.5 * log(s2) - z * sqrt(var_log_sd)), tolerance = 1e-12)
  expect_equal(r_slp$upper, exp(0.5 * log(s2) + z * sqrt(var_log_sd)), tolerance = 1e-12)

  # Delta method on eta = atanh(rho / DRM_RE_CORR_GUARD)
  guard <- drmTMB:::DRM_RE_CORR_GUARD
  rho <- L21 / s
  eta <- atanh(rho / guard)
  deta_drho <- guard / (guard^2 - rho^2)
  grad_eta <- deta_drho * c(-L21 * e2v / s^3, e2v / s^3)
  var_eta <- as.numeric(t(grad_eta) %*% V22 %*% grad_eta)
  r_cor <- ci[ci$parm == "cor:mu:cor((Intercept),x | g)", , drop = FALSE]
  expect_equal(r_cor$scale, "response")
  expect_equal(r_cor$transformation, "tanh")
  expect_equal(r_cor$conf.status, "wald")
  expect_equal(r_cor$lower, guard * tanh(eta - z * sqrt(var_eta)), tolerance = 1e-12)
  expect_equal(r_cor$upper, guard * tanh(eta + z * sqrt(var_eta)), tolerance = 1e-12)

  # Subsetting by single parm and by set alias preserves delta-method variances.
  one_slp <- stats::confint(fit, parm = "sd:mu:(1 + x | g):x", method = "wald")
  expect_equal(one_slp$lower, r_slp$lower, tolerance = 1e-12)
  expect_equal(one_slp$upper, r_slp$upper, tolerance = 1e-12)
  one_cor <- stats::confint(fit, parm = "cor:mu:cor((Intercept),x | g)", method = "wald")
  expect_equal(one_cor$lower, r_cor$lower, tolerance = 1e-12)
  expect_equal(one_cor$upper, r_cor$upper, tolerance = 1e-12)
  re_only <- stats::confint(fit, parm = "random_effects", method = "wald")
  expect_equal(
    re_only$parm,
    c(
      "sd:mu:(1 + x | g):(Intercept)",
      "sd:mu:(1 + x | g):x",
      "cor:mu:cor((Intercept),x | g)"
    )
  )
})

test_that("confint.drmTMB_julia(method = 'wald') handles unavailable vcov and boundary flags on RE rows", {
  dat <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    g = factor(rep(paste0("g", 1:4), each = 5))
  )
  form_ri <- drmTMB::bf(y ~ x + (1 | g), sigma ~ 1)
  coef_names <- c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "resd_g")

  # Unavailable vcov -> NA bounds and wald_unavailable.
  V_nan <- matrix(NaN, nrow = 4L, ncol = 4L)
  fit_nan <- make_julia_wald_re_synthetic_fit(
    formula = form_ri,
    coef_names = coef_names,
    coefficients = c(0.5, 0.4, -0.3, -0.5),
    vcov_mat = V_nan,
    data = dat
  )
  ci_nan <- stats::confint(fit_nan, method = "wald")
  expect_true("sd:mu:(1 | g)" %in% ci_nan$parm)
  sd_nan <- ci_nan[ci_nan$parm == "sd:mu:(1 | g)", , drop = FALSE]
  expect_true(is.na(sd_nan$lower) && is.na(sd_nan$upper))
  expect_equal(sd_nan$conf.status, "wald_unavailable")

  # Boundary SD (< 1e-4) -> wald_at_boundary + drmTMB_wald_boundary_warning.
  V_ok <- diag(c(0.02, 0.01, 0.01, 0.04))
  fit_bnd <- make_julia_wald_re_synthetic_fit(
    formula = form_ri,
    coef_names = coef_names,
    coefficients = c(0.5, 0.4, -0.3, -12),
    vcov_mat = V_ok,
    data = dat
  )
  ci_bnd <- NULL
  expect_warning(
    ci_bnd <- stats::confint(fit_bnd, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  expect_equal(
    ci_bnd$conf.status[ci_bnd$parm == "sd:mu:(1 | g)"],
    "wald_at_boundary"
  )

  # Boundary correlation (|rho| > 0.98) -> wald_at_boundary + warning.
  form_rs <- drmTMB::bf(y ~ x + (1 + x | g), sigma ~ 1)
  rs_names <- c(
    "mu_(Intercept)", "mu_x", "sigma_(Intercept)",
    "recov_g:L11", "recov_g:L22", "recov_g:L21"
  )
  fit_cor_bnd <- make_julia_wald_re_synthetic_fit(
    formula = form_rs,
    coef_names = rs_names,
    coefficients = c(0.5, 0.4, -0.3, -0.5, -2.5, 1.0),
    vcov_mat = diag(c(0.02, 0.01, 0.01, 0.04, 0.04, 0.04)),
    data = dat
  )
  ci_cor_bnd <- NULL
  expect_warning(
    ci_cor_bnd <- stats::confint(fit_cor_bnd, method = "wald"),
    class = "drmTMB_wald_boundary_warning"
  )
  expect_equal(
    ci_cor_bnd$conf.status[ci_cor_bnd$parm == "cor:mu:cor((Intercept),x | g)"],
    "wald_at_boundary"
  )
})

test_that("confint.drmTMB_julia(method = 'wald') handles sigma (1 | g) and leaves phylo Wald scope unchanged", {
  dat <- data.frame(
    y = rnorm(20),
    x = rnorm(20),
    g = factor(rep(paste0("g", 1:4), each = 5))
  )
  form_sig <- drmTMB::bf(y ~ x, sigma ~ (1 | g))
  fit_sig <- make_julia_wald_re_synthetic_fit(
    formula = form_sig,
    coef_names = c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "resd_g_logsigma"),
    coefficients = c(0.5, 0.4, -0.3, -0.7),
    vcov_mat = diag(c(0.02, 0.01, 0.01, 0.05)),
    data = dat
  )
  ci_sig <- stats::confint(fit_sig, method = "wald")
  expect_true("sd:sigma:(1 | g)" %in% ci_sig$parm)
  z <- stats::qnorm(0.975)
  row_sig <- ci_sig[ci_sig$parm == "sd:sigma:(1 | g)", , drop = FALSE]
  expect_equal(row_sig$scale, "response")
  expect_equal(row_sig$transformation, "exp")
  expect_equal(row_sig$lower, exp(-0.7 - z * sqrt(0.05)), tolerance = 1e-12)
  expect_equal(row_sig$upper, exp(-0.7 + z * sqrt(0.05)), tolerance = 1e-12)

  skip_if_not_installed("ape")
  tree <- ape::rcoal(4)
  tree$tip.label <- paste0("sp", seq_len(4))
  dat_p <- data.frame(
    y = rep(1, 20),
    x = rnorm(20),
    species = factor(rep(tree$tip.label, each = 5))
  )
  form_p <- drmTMB::bf(y ~ x + phylo(1 | species, tree = tree))
  fit_p <- make_julia_wald_re_synthetic_fit(
    formula = form_p,
    coef_names = c("mu_(Intercept)", "mu_x", "resd_species"),
    coefficients = c(0.5, 0.4, -0.2),
    vcov_mat = diag(c(0.02, 0.01, 0.04)),
    data = dat_p,
    family = stats::poisson(),
    family_type = "poisson",
    structured_sd_scales = c("phylo(1 | species)" = sqrt(2))
  )
  ci_p <- stats::confint(fit_p, method = "wald")
  expect_equal(ci_p$parm, c("fixef:mu:(Intercept)", "fixef:mu:x"))
})

test_that("live Julia Wald confint matches native TMB on gaussian (1 | g) ML, REML and random-slope ML", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  jl_path <- drmTMB:::drm_julia_path()
  skip_if(!nzchar(jl_path) || !dir.exists(jl_path), "DRModels.jl path not available")

  # 1. Gaussian (1 | g) ML (verbatim parity_ranef / parity_intervals draw)
  set.seed(20260904)
  ng <- 15L; per <- 10L; n <- ng * per
  g <- factor(rep(paste0("g", seq_len(ng)), each = per))
  x <- stats::rnorm(n)
  u <- stats::rnorm(ng, 0, 0.6); ux <- stats::rnorm(ng, 0, 0.4)
  dat_ri <- data.frame(
    y = 0.5 + 0.8 * x + u[g] + stats::rnorm(n, 0, 0.7),
    x = x,
    g = g
  )

  ft_ml <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_ri,
    REML = FALSE,
    engine = "tmb"
  )
  fj_ml <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_ri,
    REML = FALSE,
    engine = "julia"
  )
  ci_t_ml <- as.data.frame(stats::confint(ft_ml, method = "wald"))
  ci_j_ml <- as.data.frame(stats::confint(fj_ml, method = "wald"))
  expect_identical(ci_j_ml$parm, ci_t_ml$parm)
  expect_identical(ci_j_ml$scale, ci_t_ml$scale)
  expect_identical(ci_j_ml$transformation, ci_t_ml$transformation)
  expect_identical(ci_j_ml$conf.status, ci_t_ml$conf.status)
  expect_equal(ci_j_ml$lower, ci_t_ml$lower, tolerance = 1e-5)
  expect_equal(ci_j_ml$upper, ci_t_ml$upper, tolerance = 1e-5)

  # 2. Gaussian (1 | g) REML (verbatim reml-uncited receipt-run draw)
  set.seed(11)
  n2 <- 150L
  gg <- factor(rep(seq_len(15L), each = 10L))
  u2 <- stats::rnorm(15L, sd = 0.7)
  x2 <- stats::rnorm(n2)
  y2 <- 0.4 + 0.9 * x2 + u2[as.integer(gg)] + stats::rnorm(n2, sd = 0.5)
  dat_reml <- data.frame(y = y2, x = x2, g = gg)

  ft_reml <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_reml,
    REML = TRUE,
    engine = "tmb"
  )
  fj_reml <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_reml,
    REML = TRUE,
    engine = "julia"
  )
  ci_t_reml <- as.data.frame(stats::confint(ft_reml, method = "wald"))
  ci_j_reml <- as.data.frame(stats::confint(fj_reml, method = "wald"))
  expect_identical(ci_j_reml$parm, ci_t_reml$parm)
  expect_identical(ci_j_reml$scale, ci_t_reml$scale)
  expect_identical(ci_j_reml$transformation, ci_t_reml$transformation)
  expect_true(all(is.finite(ci_j_reml$lower) & is.finite(ci_j_reml$upper)))
  # Compare all rows where native TMB REML provides finite Wald bounds
  # (sigma intercept, sigma, and sd:mu:(1 | g); native marks fixef:mu:* NA).
  finite_t <- is.finite(ci_t_reml$lower) & is.finite(ci_t_reml$upper)
  expect_true(ci_t_reml$parm[finite_t][sum(finite_t)] == "sd:mu:(1 | g)")
  expect_equal(ci_j_reml$lower[finite_t], ci_t_reml$lower[finite_t], tolerance = 1e-5)
  expect_equal(ci_j_reml$upper[finite_t], ci_t_reml$upper[finite_t], tolerance = 1e-5)

  # 3. Gaussian (1 + x | g) ML (verbatim parity_ranef / parity_intervals draw)
  set.seed(20260904)
  g3 <- factor(rep(paste0("g", seq_len(ng)), each = per))
  x3 <- stats::rnorm(n)
  u3 <- stats::rnorm(ng, 0, 0.6); ux3 <- stats::rnorm(ng, 0, 0.4)
  dat_rs <- data.frame(
    y = 0.5 + 0.8 * x3 + u3[g3] + ux3[g3] * x3 + stats::rnorm(n, 0, 0.7),
    x = x3,
    g = g3
  )

  ft_rs <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 + x | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_rs,
    REML = FALSE,
    engine = "tmb"
  )
  fj_rs <- drmTMB::drmTMB(
    drmTMB::bf(y ~ x + (1 + x | g), sigma ~ 1),
    family = stats::gaussian(),
    data = dat_rs,
    REML = FALSE,
    engine = "julia"
  )
  ci_t_rs <- as.data.frame(stats::confint(ft_rs, method = "wald"))
  ci_j_rs <- as.data.frame(stats::confint(fj_rs, method = "wald"))
  expect_identical(ci_j_rs$parm, ci_t_rs$parm)
  expect_identical(ci_j_rs$scale, ci_t_rs$scale)
  expect_identical(ci_j_rs$transformation, ci_t_rs$transformation)
  expect_identical(ci_j_rs$conf.status, ci_t_rs$conf.status)
  expect_equal(ci_j_rs$lower, ci_t_rs$lower, tolerance = 1e-5)
  expect_equal(ci_j_rs$upper, ci_t_rs$upper, tolerance = 1e-5)
})
