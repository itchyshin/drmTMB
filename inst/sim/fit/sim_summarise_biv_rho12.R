phase18_biv_rho12_validate_truth <- function(truth) {
  if (!is.list(truth) || !identical(truth[["surface"]], "biv_rho12")) {
    stop("`truth` must be a bivariate rho12 truth object.", call. = FALSE)
  }
  slopes <- c(
    beta_mu1 = "x", beta_mu2 = "x", beta_sigma1 = "z1",
    beta_sigma2 = "z2", beta_rho12 = "w"
  )
  for (name in names(slopes)) {
    x <- truth[[name]]
    expected <- c("(Intercept)", slopes[[name]])
    if (
      !is.numeric(x) || !is.null(dim(x)) || length(x) != 2L ||
        any(!is.finite(x)) || !setequal(names(x), expected)
    ) {
      stop(
        "`truth$", name, "` must be a finite numeric vector named ",
        paste(expected, collapse = " and "), ".",
        call. = FALSE
      )
    }
  }
  invisible(truth)
}

phase18_biv_rho12_columns <- function(data, required, name) {
  if (!is.data.frame(data)) {
    stop("`", name, "` must be a data frame.", call. = FALSE)
  }
  missing <- setdiff(required, names(data))
  if (length(missing)) {
    stop("`", name, "` must contain ", paste(missing, collapse = ", "), ".", call. = FALSE)
  }
  for (column in required) {
    x <- data[[column]]
    if (
      sum(names(data) == column, na.rm = TRUE) != 1L ||
        !is.numeric(x) || !is.null(dim(x)) || length(x) != nrow(data) ||
        any(!is.finite(x))
    ) {
      stop(
        "`", name, "$", column, "` must be a unique finite numeric column.",
        call. = FALSE
      )
    }
  }
  invisible(data)
}

phase18_biv_rho12_estimates <- function(fit, dpar, expected = NULL) {
  x <- stats::coef(fit, dpar = dpar)
  if (is.null(x) || !length(x)) {
    if (is.null(expected)) {
      return(numeric())
    }
    return(stats::setNames(rep(NA_real_, length(expected)), expected))
  }
  if (
    !is.numeric(x) || !is.null(dim(x)) || is.null(names(x)) ||
      anyNA(names(x)) || any(!nzchar(names(x))) || anyDuplicated(names(x))
  ) {
    stop("`fit` coefficients for `", dpar, "` must be a named numeric vector.", call. = FALSE)
  }
  x[!is.finite(x)] <- NA_real_
  if (!is.null(expected)) {
    x <- stats::setNames(x[expected], expected)
  }
  x
}

phase18_summarise_biv_rho12_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_parameters = character(),
  profile_level = 0.70,
  profile_args = list(ystep = 0.50),
  bootstrap_nsim = 0L,
  bootstrap_level = 0.70,
  bootstrap_seed = NULL,
  bootstrap_cores = 1L,
  bootstrap_backend = "none"
) {
  data <- truth
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  phase18_biv_rho12_validate_truth(truth)
  if (
    !is.numeric(bootstrap_nsim) || !is.null(dim(bootstrap_nsim)) ||
      length(bootstrap_nsim) != 1L || !is.finite(bootstrap_nsim) ||
      bootstrap_nsim < 0 || bootstrap_nsim != floor(bootstrap_nsim) ||
      bootstrap_nsim > .Machine$integer.max
  ) {
    stop("`bootstrap_nsim` must be one non-negative whole number.", call. = FALSE)
  }
  if (bootstrap_nsim > 0L) {
    phase18_biv_rho12_columns(data, c("x", "z1", "z2", "w"), "truth")
    if (!nrow(data)) {
      stop("`truth` must contain observations for bootstrap refits.", call. = FALSE)
    }
  }

  truth_value <- c(
    truth$beta_mu1,
    truth$beta_mu2,
    truth$beta_sigma1,
    truth$beta_sigma2,
    truth$beta_rho12
  )
  names(truth_value) <- c(
    paste0("mu1:", names(truth$beta_mu1)),
    paste0("mu2:", names(truth$beta_mu2)),
    paste0("sigma1:", names(truth$beta_sigma1)),
    paste0("sigma2:", names(truth$beta_sigma2)),
    paste0("rho12:", names(truth$beta_rho12))
  )

  estimate <- c(
    phase18_biv_rho12_estimates(fit, "mu1", names(truth$beta_mu1)),
    phase18_biv_rho12_estimates(fit, "mu2", names(truth$beta_mu2)),
    phase18_biv_rho12_estimates(fit, "sigma1", names(truth$beta_sigma1)),
    phase18_biv_rho12_estimates(fit, "sigma2", names(truth$beta_sigma2)),
    phase18_biv_rho12_estimates(fit, "rho12", names(truth$beta_rho12))
  )
  names(estimate) <- names(truth_value)
  std_error <- phase18_biv_rho12_fixed_effect_se(fit, names(estimate))
  convergence <- fit$opt$convergence
  converged <- is.numeric(convergence) && length(convergence) == 1L &&
    is.finite(convergence) && convergence == 0
  nobs <- tryCatch(stats::nobs(fit), error = function(e) NA_integer_)
  if (!length(nobs)) {
    nobs <- NA_integer_
  } else if (
    !is.numeric(nobs) || length(nobs) != 1L || !is.null(dim(nobs)) ||
      (!is.na(nobs) && (!is.finite(nobs) || nobs < 0 || nobs != floor(nobs)))
  ) {
    stop("`fit` must report a non-negative whole number or NA for `nobs`.", call. = FALSE)
  }
  if (is.na(nobs)) {
    nobs <- NA_integer_
  }
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_

  out <- data.frame(
    surface = "biv_rho12",
    cell_id = cell_id,
    replicate = replicate,
    parameter = names(estimate),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(std_error),
    error = unname(error),
    converged = converged,
    pdHess = isTRUE(fit$sdr$pdHess),
    nobs = nobs,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
  if (length(profile_parameters) > 0L) {
    out <- phase18_profile_interval_columns(
      out,
      fit = fit,
      parameters = profile_parameters,
      conf.level = profile_level,
      interval_scale = "formula_coefficient",
      profile_args = profile_args
    )
  }
  phase18_bootstrap_interval_columns(
    out,
    fit = fit,
    statistic_fun = phase18_biv_rho12_bootstrap_statistic,
    refit_fun = phase18_biv_rho12_bootstrap_refit(data),
    nsim = bootstrap_nsim,
    conf.level = bootstrap_level,
    seed = bootstrap_seed,
    interval_scale = "formula_coefficient",
    cores = bootstrap_cores,
    backend = bootstrap_backend
  )
}

phase18_biv_rho12_bootstrap_statistic <- function(fit) {
  dpars <- c("mu1", "mu2", "sigma1", "sigma2", "rho12")
  pieces <- lapply(dpars, function(dpar) {
    x <- phase18_biv_rho12_estimates(fit, dpar)
    if (length(x)) {
      names(x) <- paste0(dpar, ":", names(x))
    }
    x
  })
  do.call(c, pieces)
}

phase18_biv_rho12_bootstrap_refit <- function(data) {
  force(data)
  function(fit, simulations, index) {
    phase18_biv_rho12_columns(data, c("x", "z1", "z2", "w"), "data")
    if (!nrow(data)) {
      stop("`data` must contain observations for bootstrap refits.", call. = FALSE)
    }
    if (
      !is.numeric(index) || !is.null(dim(index)) || length(index) != 1L ||
        !is.finite(index) || index < 1 || index != floor(index) ||
        index > .Machine$integer.max
    ) {
      stop("`index` must be one positive whole number.", call. = FALSE)
    }
    required <- paste0("sim_", index, c("_y1", "_y2"))
    if (!is.list(simulations) || !all(required %in% names(simulations))) {
      stop(
        "`simulations` must contain ", paste(required, collapse = ", "), ".",
        call. = FALSE
      )
    }
    for (column in required) {
      x <- simulations[[column]]
      if (
        sum(names(simulations) == column, na.rm = TRUE) != 1L ||
          !is.numeric(x) || !is.null(dim(x)) || length(x) != nrow(data) ||
          any(!is.finite(x))
      ) {
        stop(
          "`simulations$", column, "` must be a finite numeric vector with one value per observation.",
          call. = FALSE
        )
      }
    }
    data$y1 <- simulations[[required[[1L]]]]
    data$y2 <- simulations[[required[[2L]]]]
    drmTMB(
      bf(
        mu1 = y1 ~ x,
        mu2 = y2 ~ x,
        sigma1 = ~z1,
        sigma2 = ~z2,
        rho12 = ~w
      ),
      family = biv_gaussian(),
      data = data
    )
  }
}

phase18_biv_rho12_fixed_effect_se <- function(fit, parameter) {
  out <- rep(NA_real_, length(parameter))
  names(out) <- parameter
  coefficients <- tryCatch(
    summary(fit)$coefficients,
    error = function(e) NULL
  )
  if (
    !is.data.frame(coefficients) || !nrow(coefficients) ||
      !"std_error" %in% names(coefficients) ||
      !is.numeric(coefficients[["std_error"]]) ||
      !is.null(dim(coefficients[["std_error"]])) ||
      is.null(row.names(coefficients))
  ) {
    return(out)
  }
  matched <- match(parameter, row.names(coefficients))
  se <- coefficients[["std_error"]][matched]
  ok <- !is.na(matched) & is.finite(se) & se > 0
  out[ok] <- se[ok]
  out
}

phase18_biv_rho12_grid_truth <- function(truth, grid) {
  phase18_biv_rho12_validate_truth(truth)
  phase18_biv_rho12_columns(grid, c("x", "z1", "z2", "w"), "grid")
  mu1 <- unname(
    truth$beta_mu1[["(Intercept)"]] + truth$beta_mu1[["x"]] * grid$x
  )
  mu2 <- unname(
    truth$beta_mu2[["(Intercept)"]] + truth$beta_mu2[["x"]] * grid$x
  )
  sigma1 <- exp(unname(
    truth$beta_sigma1[["(Intercept)"]] +
      truth$beta_sigma1[["z1"]] * grid$z1
  ))
  sigma2 <- exp(unname(
    truth$beta_sigma2[["(Intercept)"]] +
      truth$beta_sigma2[["z2"]] * grid$z2
  ))
  eta_rho12 <- unname(
    truth$beta_rho12[["(Intercept)"]] + truth$beta_rho12[["w"]] * grid$w
  )
  if (any(!is.finite(mu1)) || any(!is.finite(mu2))) {
    stop("`truth` and `grid` must produce finite means.", call. = FALSE)
  }
  if (any(!is.finite(sigma1) | sigma1 <= 0) || any(!is.finite(sigma2) | sigma2 <= 0)) {
    stop("`truth` and `grid` must produce positive finite `sigma1` and `sigma2`.", call. = FALSE)
  }
  if (any(!is.finite(eta_rho12))) {
    stop("`truth` and `grid` must produce finite `rho12` linear predictors.", call. = FALSE)
  }
  rho12 <- 0.999999 * tanh(eta_rho12)
  residual_covariance <- rho12 * sigma1 * sigma2
  if (any(!is.finite(residual_covariance))) {
    stop("The residual covariance must be finite.", call. = FALSE)
  }
  data.frame(
    grid,
    mu1 = mu1,
    mu2 = mu2,
    sigma1 = sigma1,
    sigma2 = sigma2,
    rho12 = rho12,
    residual_covariance = residual_covariance,
    stringsAsFactors = FALSE
  )
}
