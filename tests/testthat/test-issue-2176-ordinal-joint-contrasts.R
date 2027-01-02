# Regression tests for ordinal joint prediction contrast reconstruction (Refs #2176).
# Exercises drm_julia_joint_prepare(), drm_julia_joint_result(), and public
# predict() dispatch without requiring JuliaCall.

issue_2176_ordinal_fixture <- function() {
  i <- seq_len(90L)
  z_score <- seq(-1, 1, length.out = length(i))
  state <- rep(1:3, length.out = length(i))
  labels <- c("low", "middle", "high")
  x_var <- ordered(labels[state], levels = labels)
  y <- 0.2 + 0.3 * z_score + state / 5 + 0.21 * sin(0.86 * i)
  dat <- data.frame(y = y, z_score = z_score, x_var = x_var)
  dat$y[c(6L, 29L)] <- NA_real_
  dat$x_var[c(8L, 18L, 29L, 42L)] <- NA

  formula <- bf(y ~ z_score + mi(x_var), sigma ~ 1)
  prepared <- drmTMB:::drm_julia_joint_prepare(
    formula = formula,
    family = gaussian(),
    data = dat,
    env = environment(),
    weights_missing = TRUE,
    control = drm_control(),
    impute = list(
      x_var = impute_model(x_var ~ z_score, family = cumulative_logit())
    ),
    missing = miss_control(response = "include", predictor = "model")
  )
  p <- prepared$payload
  K <- length(p$levels)
  n <- length(p$y)

  blocks <- c(
    rep("mu", length(p$mu_names)),
    rep("sigma", length(p$sigma_names)),
    rep(paste0("rawcut_", p$variable), K - 1L),
    rep(paste0("mi_", p$variable), length(p$predictor_names))
  )
  terms <- c(
    p$mu_names,
    p$sigma_names,
    "cut1",
    paste0("log_spacing", seq.int(2L, K - 1L)),
    p$predictor_names
  )
  raw_names <- paste0(blocks, "_", terms)

  # Distinct non-zero location coefficients for intercept, z_score, .L, .Q.
  beta_mu <- c(0.60, 0.31, 0.28, -0.15)
  beta_sigma <- -1.45
  raw_cuts <- c(-0.7, 0.35)
  beta_mi <- rep(0.2, length(p$predictor_names))
  theta <- c(beta_mu, beta_sigma, raw_cuts, beta_mi)
  cuts <- cumsum(c(raw_cuts[1L], exp(raw_cuts[-1L])))

  probs <- matrix(0, nrow = n, ncol = K)
  obs_ids <- which(p$observed_x)
  probs[cbind(obs_ids, as.integer(p$x[obs_ids]))] <- 1
  miss_ids <- which(!p$observed_x)
  probs[miss_ids, ] <- matrix(
    c(0.25, 0.50, 0.25),
    nrow = length(miss_ids),
    ncol = K,
    byrow = TRUE
  )
  point <- as.numeric(probs %*% seq_len(K))
  score_sd <- sqrt(rowSums(
    probs * (matrix(seq_len(K), nrow = n, ncol = K, byrow = TRUE) - point)^2
  ))
  fitted_mu <- as.numeric(prepared$spec$X$mu %*% beta_mu)
  residuals_mu <- ifelse(p$observed_y, p$y - fitted_mu, NA_real_)

  result <- list(
    schema = "joint_missing_finite_result_v1",
    coef_names = raw_names,
    coefficients = theta,
    vcov = diag(length(theta)) / 100,
    vcov_names = raw_names,
    coefficient_blocks = blocks,
    coefficient_terms = terms,
    loglik = -42.5,
    aic = 101.0,
    bic = 121.0,
    df = length(theta),
    nobs = sum(p$observed_y),
    converged = TRUE,
    iterations = 9L,
    fitted = fitted_mu,
    residuals = residuals_mu,
    sigma = rep(exp(beta_sigma), n),
    corpairs = list(),
    dpars = list(),
    optimizer_status = "converged",
    covariance_status = "observed_information_inverse",
    original_row = p$original_row,
    observed_y = p$observed_y,
    observed_x = p$observed_x,
    predictor_levels = p$levels,
    conditional_probabilities = probs,
    ordinal = list(
      labels = paste0(p$levels[-K], "|", p$levels[-1L]),
      cutpoints = cuts,
      theta_raw = raw_cuts
    ),
    imputation = list(
      variable = rep(p$variable, n),
      original_row = p$original_row,
      model_row = seq_len(n),
      observed = p$observed_x,
      estimate = point,
      std_error = ifelse(p$observed_x, NaN, score_sd),
      source = ifelse(p$observed_x, "observed", "conditional_expected_score"),
      uncertainty_status = rep("ok", n),
      se_available = !p$observed_x
    )
  )

  fit <- drmTMB:::drm_julia_joint_result(
    result, prepared, quote(ordinal_joint_fit), formula, gaussian()
  )
  list(
    data = dat,
    labels = labels,
    z_score = z_score,
    prepared = prepared,
    fit = fit
  )
}

issue_2176_poly_oracle <- function(fit, newdata, labels) {
  nd <- newdata
  nd$x_var <- factor(as.character(nd$x_var), levels = labels, ordered = TRUE)
  X <- stats::model.matrix(
    ~ z_score + mi(x_var),
    data = nd,
    contrasts.arg = list("mi(x_var)" = "contr.poly")
  )
  beta <- coef(fit, dpar = "mu")
  expect_identical(colnames(X), names(beta))
  as.numeric(X %*% beta)
}

test_that("ordinal joint Julia prediction preserves polynomial contrasts for any level subset (Refs #2176)", {
  fx <- issue_2176_ordinal_fixture()
  fit <- fx$fit
  labels <- fx$labels

  expect_identical(
    names(coef(fit, dpar = "mu")),
    c("(Intercept)", "z_score", "mi(x_var).L", "mi(x_var).Q")
  )
  expect_identical(fit$joint$design_contrasts$mu[["mi(x_var)"]], "contr.poly")

  subsets <- list(
    two_levels = data.frame(
      z_score = fx$z_score[c(1L, 4L)],
      x_var = ordered(c("low", "high"), levels = labels)
    ),
    single_low = data.frame(
      z_score = -0.25,
      x_var = ordered("low", levels = labels)
    ),
    single_middle = data.frame(
      z_score = 0.0,
      x_var = ordered("middle", levels = labels)
    ),
    single_high = data.frame(
      z_score = 0.75,
      x_var = ordered("high", levels = labels)
    ),
    all_reordered = data.frame(
      z_score = c(0.4, -0.6, 0.1),
      x_var = ordered(c("high", "low", "middle"), levels = labels)
    ),
    restricted_factor_levels = data.frame(
      z_score = fx$z_score[c(1L, 4L)],
      x_var = ordered(c("low", "high"), levels = c("low", "high"))
    ),
    character_labels = data.frame(
      z_score = c(-0.5, 0.5),
      x_var = c("high", "middle")
    )
  )

  for (nm in names(subsets)) {
    fresh <- subsets[[nm]]
    expected <- issue_2176_poly_oracle(fit, fresh, labels)
    expect_equal(
      predict(fit, newdata = fresh),
      expected,
      tolerance = 1e-12,
      info = nm
    )
    expect_equal(
      predict(fit, newdata = fresh, dpar = "mu", type = "link"),
      expected,
      tolerance = 1e-12,
      info = nm
    )
  }

  # Sigma prediction continues to work without requiring the ordinal mi() column.
  sigma_only <- data.frame(z_score = c(-0.5, 0.5))
  expect_equal(
    predict(fit, newdata = sigma_only, dpar = "sigma", type = "link"),
    rep(unname(coef(fit, dpar = "sigma")[["(Intercept)"]]), 2L),
    tolerance = 1e-12
  )
  expect_equal(
    predict(fit, newdata = sigma_only, dpar = "sigma", type = "response"),
    rep(exp(unname(coef(fit, dpar = "sigma")[["(Intercept)"]])), 2L),
    tolerance = 1e-12
  )

  # Invalid and missing predictor levels remain rejected.
  bad_level <- data.frame(
    z_score = 0,
    x_var = ordered("unknown", levels = c(labels, "unknown"))
  )
  expect_error(predict(fit, newdata = bad_level), "fitted levels")
  na_level <- data.frame(
    z_score = 0,
    x_var = ordered(NA_character_, levels = labels)
  )
  expect_error(predict(fit, newdata = na_level), "fitted levels")
})

test_that("ordinal joint Julia prediction ignores post-fit options(contrasts) changes (Refs #2176)", {
  fx <- issue_2176_ordinal_fixture()
  fit <- fx$fit
  fresh <- data.frame(
    z_score = fx$z_score[c(1L, 4L)],
    x_var = ordered(c("low", "high"), levels = fx$labels)
  )
  expected <- issue_2176_poly_oracle(fit, fresh, fx$labels)

  old <- options(contrasts = c("contr.sum", "contr.treatment"))
  on.exit(options(old), add = TRUE)

  expect_equal(predict(fit, newdata = fresh), expected, tolerance = 1e-12)

  # Legacy joint objects without stored design_contrasts also keep contr.poly
  # for ordered predictors.
  legacy <- fit
  legacy$joint$design_contrasts <- NULL
  expect_equal(predict(legacy, newdata = fresh), expected, tolerance = 1e-12)
})
