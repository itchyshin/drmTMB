phase18_gaussian_mu_rs_validate_truth <- function(truth) {
  if (
    !is.list(truth) ||
      !identical(truth[["surface"]], "gaussian_mu_random_slope")
  ) {
    stop(
      "`truth` must be a Gaussian mu random-slope truth object.",
      call. = FALSE
    )
  }
  terms <- c("(Intercept)", "x1", "x2")
  expected <- list(
    beta_mu = terms,
    sd = paste0("(1 + x1 + x2 | id):", terms),
    cor = c(
      "cor((Intercept),x1 | id)",
      "cor((Intercept),x2 | id)",
      "cor(x1,x2 | id)"
    )
  )
  for (name in names(expected)) {
    x <- truth[[name]]
    if (
      !is.numeric(x) || !is.null(dim(x)) || length(x) != 3L ||
        any(!is.finite(x)) || !setequal(names(x), expected[[name]])
    ) {
      stop(
        "`truth$", name, "` must be a finite numeric vector named ",
        paste(expected[[name]], collapse = ", "), ".",
        call. = FALSE
      )
    }
  }
  sigma <- truth[["sigma"]]
  if (
    !is.numeric(sigma) || !is.null(dim(sigma)) || length(sigma) != 1L ||
      !is.finite(sigma) || sigma <= 0 || !is.finite(sigma^2) || sigma^2 <= 0
  ) {
    stop("`truth$sigma` must define one positive finite variance.", call. = FALSE)
  }
  if (any(truth$sd <= 0 | !is.finite(truth$sd^2) | truth$sd^2 <= 0)) {
    stop("`truth$sd` must define positive finite variances.", call. = FALSE)
  }
  cor <- truth$cor[expected$cor]
  if (any(abs(cor) >= 1)) {
    stop("`truth$cor` values must have absolute value below 1.", call. = FALSE)
  }
  corr <- diag(3L)
  corr[lower.tri(corr)] <- cor
  corr[upper.tri(corr)] <- t(corr)[upper.tri(corr)]
  smallest <- min(eigen(corr, symmetric = TRUE, only.values = TRUE)$values)
  if (!is.finite(smallest) || smallest <= 1e-8) {
    stop("`truth$cor` must define a positive-definite 3 by 3 matrix.", call. = FALSE)
  }
  invisible(truth)
}

phase18_gaussian_mu_rs_estimates <- function(x, expected, name) {
  out <- stats::setNames(rep(NA_real_, length(expected)), expected)
  if (is.null(x) || !length(x)) {
    return(out)
  }
  if (
    !is.numeric(x) || !is.null(dim(x)) || is.null(names(x)) ||
      anyNA(names(x)) || any(!nzchar(names(x))) || anyDuplicated(names(x))
  ) {
    stop("`", name, "` must be a named numeric vector.", call. = FALSE)
  }
  out[] <- x[expected]
  out[!is.finite(out)] <- NA_real_
  out
}

phase18_summarise_gaussian_mu_rs_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character()
) {
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  phase18_gaussian_mu_rs_validate_truth(truth)

  mu_truth <- truth$beta_mu
  sigma_truth <- c(sigma = unname(truth$sigma))
  sd_truth <- truth$sd
  cor_truth <- truth$cor

  mu_est <- phase18_gaussian_mu_rs_estimates(
    stats::coef(fit, dpar = "mu"), names(mu_truth), "fit mu coefficients"
  )
  log_sigma <- stats::coef(fit, dpar = "sigma")
  if (length(log_sigma) && (!is.numeric(log_sigma) || !is.null(dim(log_sigma)))) {
    stop("`fit` coefficients for `sigma` must be a numeric vector.", call. = FALSE)
  }
  sigma_est <- c(sigma = NA_real_)
  if (length(log_sigma) && is.finite(log_sigma[[1L]])) {
    value <- exp(unname(log_sigma[[1L]]))
    if (is.finite(value) && value > 0) {
      sigma_est[[1L]] <- value
    }
  }
  sd_est <- phase18_gaussian_mu_rs_estimates(
    fit$sdpars$mu, names(sd_truth), "fit$sdpars$mu"
  )
  cor_est <- phase18_gaussian_mu_rs_estimates(
    fit$corpars$re_cov, names(cor_truth), "fit$corpars$re_cov"
  )
  sd_est[!is.na(sd_est) & sd_est < 0] <- NA_real_
  cor_est[!is.na(cor_est) & abs(cor_est) > 1] <- NA_real_

  estimate <- c(mu_est, sigma_est, sd_est, cor_est)
  truth_value <- c(mu_truth, sigma_truth, sd_truth, cor_truth)
  parameter <- c(
    paste0("mu:", names(mu_est)),
    "sigma",
    paste0("sd:mu:", names(sd_est)),
    paste0("cor:re_cov:", names(cor_est))
  )
  names(estimate) <- parameter
  names(truth_value) <- parameter
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_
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

  data.frame(
    surface = "gaussian_mu_random_slope",
    cell_id = cell_id,
    replicate = replicate,
    parameter = parameter,
    parameter_class = c(
      rep("fixed_mu", length(mu_est)),
      "residual_sigma",
      rep("random_sd", length(sd_est)),
      rep("random_correlation", length(cor_est))
    ),
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(phase18_gaussian_mu_rs_std_error(fit, parameter)),
    error = unname(error),
    converged = converged,
    pdHess = isTRUE(fit$sdr$pdHess),
    nobs = nobs,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
}

phase18_gaussian_mu_rs_std_error <- function(fit, parameter) {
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
