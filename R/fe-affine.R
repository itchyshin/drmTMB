# Conditioning of the mu fixed-effect design (refs #1737, #1862).
#
# drm_control(condition_mu_fe = TRUE) always requests this path. The default
# FALSE still leaves well-scaled designs unchanged, and drmTMB() also takes
# the path on its own when a non-intercept mu column has scale at least 1e3,
# scale at most 1e-3, or absolute mean at least 1000. Those are the predictor
# units that made Wald standard errors depend on the design (#1737).
#
# The optimiser and the Hessian run on a centred and scaled copy of the mu
# design. The optimum is then mapped back to the user's units, and the final
# TMB object, logLik, fitted values, predictions, residuals and simulations
# are computed on the ORIGINAL design, as for response rescaling
# (R/rescale-response.R). So the stored design and the stored coefficients
# always agree, and no accessor needs a back-transform.
#
# Conditioned design, for every column j other than the intercept:
#   x*_j = (x_j - c_j) / s_j     (c_j = 0 when the design has no intercept)
# Back-transform, beta = J beta*:
#   beta_j = beta*_j / s_j
#   beta_0 = beta*_0 - sum_j c_j beta*_j / s_j
# The other parameters are unchanged, so V = A V* A' with A = J on the
# beta_mu block and the identity elsewhere.

# Centres, scales and J for one design matrix. NULL when there is nothing to
# condition (no column other than the intercept that varies).
drm_condition_mu_meta <- function(X) {
  p <- ncol(X)
  nms <- colnames(X)
  intercept <- if (is.null(nms)) integer() else which(nms == "(Intercept)")
  has_intercept <- length(intercept) == 1L && all(X[, intercept] == 1)
  if (!has_intercept) {
    intercept <- integer()
  }
  center <- rep(0, p)
  scale <- rep(1, p)
  for (j in setdiff(seq_len(p), intercept)) {
    column <- X[, j]
    s <- stats::sd(column)
    if (!is.finite(s) || s <= 1e-12 * max(1, max(abs(column)))) {
      next
    }
    scale[[j]] <- s
    if (has_intercept) {
      center[[j]] <- mean(column)
    }
  }
  if (all(scale == 1) && all(center == 0)) {
    return(NULL)
  }
  J <- diag(1 / scale, nrow = p)
  J_inverse <- diag(scale, nrow = p)
  if (has_intercept) {
    J[intercept, ] <- J[intercept, ] - center / scale
    J_inverse[intercept, ] <- J_inverse[intercept, ] + center
  }
  list(center = center, scale = scale, J = J, J_inverse = J_inverse)
}

# Map location-coefficient SEs onto the centred and scaled design so the
# inflated-SE status rule does not depend on predictor units (#1737).
# `beta = J beta*`, so `V* = J^{-1} V (J^{-1})'`. Other coefficients keep
# their reported SEs. Returns `standard_errors` unchanged when the mu design
# cannot be conditioned or does not match the covariance labels.
drm_unitfree_mu_standard_errors <- function(object, vcov, standard_errors) {
  X <- if (is.list(object$model) && is.list(object$model$X)) {
    object$model$X$mu
  } else {
    NULL
  }
  if (!is.matrix(X) || !is.numeric(X) || is.null(rownames(vcov))) {
    return(standard_errors)
  }
  meta <- drm_condition_mu_meta(X)
  if (is.null(meta)) {
    return(standard_errors)
  }
  mu_labels <- paste0("mu:", colnames(X))
  idx <- match(mu_labels, rownames(vcov))
  if (anyNA(idx) || length(idx) != ncol(X)) {
    return(standard_errors)
  }
  V_mu <- vcov[idx, idx, drop = FALSE]
  V_star <- meta$J_inverse %*% V_mu %*% t(meta$J_inverse)
  se_star <- sqrt(pmax(diag(V_star), 0))
  if (!all(is.finite(se_star))) {
    return(standard_errors)
  }
  standard_errors[idx] <- se_star
  standard_errors
}

drm_condition_mu_matrix <- function(X, meta) {
  out <- sweep(X, 2L, meta$center, "-")
  out <- sweep(out, 2L, meta$scale, "/")
  dimnames(out) <- dimnames(X)
  out
}

# Default-path trigger for #1737. Well-scaled columns stay on the ordinary
# path so existing fits remain bit-for-bit unchanged. A column is treated as
# poorly scaled when its sample SD is at least 1e3 or at most 1e-3, when its
# absolute mean is at least 1000, or when any absolute value is at least 1000.
# The last rule catches a shift such as x + 1000 whose sample mean can sit
# just below 1000.
drm_mu_design_needs_condition <- function(X) {
  if (!is.matrix(X) || !is.numeric(X) || ncol(X) < 1L || nrow(X) < 2L) {
    return(FALSE)
  }
  if (is.null(drm_condition_mu_meta(X))) {
    return(FALSE)
  }
  nms <- colnames(X)
  intercept <- if (is.null(nms)) integer() else which(nms == "(Intercept)")
  has_intercept <- length(intercept) == 1L && all(X[, intercept] == 1)
  if (!has_intercept) {
    intercept <- integer()
  }
  for (j in setdiff(seq_len(ncol(X)), intercept)) {
    column <- X[, j]
    s <- stats::sd(column)
    if (!is.finite(s) || s <= 1e-12 * max(1, max(abs(column)))) {
      next
    }
    if (
      s >= 1e3 || s <= 1e-3 || abs(mean(column)) >= 1000 ||
        max(abs(column)) >= 1000
    ) {
      return(TRUE)
    }
  }
  FALSE
}

# Map `beta_mu` between the conditioned (`to = "internal"`) and the user's
# units, in a named parameter list (start values) or a named vector (the
# optimum, or TMB's full parameter vector).
drm_condition_mu_map_par <- function(par, meta, to = c("original", "internal")) {
  to <- match.arg(to)
  M <- if (identical(to, "original")) meta$J else meta$J_inverse
  if (is.list(par)) {
    par$beta_mu[] <- drop(M %*% par$beta_mu)
    return(par)
  }
  hits <- which(names(par) == "beta_mu")
  par[hits] <- drop(M %*% par[hits])
  par
}

# Why the conditioned fit cannot be used for this model, or NULL.
drm_condition_mu_reason <- function(spec, REML, priors, rescaled) {
  if (isTRUE(REML) || !identical(toupper(spec$estimator), "ML")) {
    return("it is available for maximum likelihood fits only")
  }
  if (!is.null(priors)) {
    return("priors are set")
  }
  if (isTRUE(rescaled)) {
    return("the response is rescaled internally for this fit")
  }
  md <- spec$missing_data
  if (
    (is.list(md) && isTRUE(md$enabled)) ||
      (is.list(spec$missing_predictor) && isTRUE(spec$missing_predictor$enabled))
  ) {
    return("the model has missing-data terms")
  }
  if (
    is.list(spec$structured) &&
      is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has)
  ) {
    return("the model has a temporal term")
  }
  X <- if (is.list(spec$X)) spec$X$mu else NULL
  X_tmb <- spec$tmb_data$X_mu
  if (
    !is.matrix(X) || !is.numeric(X) || isTRUE(spec$sparse_fixed$mu) ||
      !is.matrix(X_tmb) || !identical(dim(X_tmb), dim(X)) ||
      !isTRUE(all(is.finite(X))) || !isTRUE(all(X_tmb == X)) ||
      !is.numeric(spec$start$beta_mu) ||
      length(spec$start$beta_mu) != ncol(X) ||
      !is.null(spec$map$beta_mu) ||
      "beta_mu" %in% spec$tmb_random_names
  ) {
    return("this model does not have one plain dense mu design with free coefficients")
  }
  NULL
}

drm_warn_condition_mu_not_applied <- function(reason) {
  cli::cli_warn(
    c(
      "{.code drm_control(condition_mu_fe = TRUE)} was not applied: {reason}.",
      "i" = "The model was fitted on the design as supplied."
    ),
    class = "drmTMB_condition_mu_fe_not_applied_warning"
  )
}

# Fit on the conditioned design. Returns NULL (the caller keeps the ordinary
# path) when the option does not apply or the conditioned fit errors. The
# result has the slots of drm_rescale_prefit(), which drm_fit_spec() reads.
# `warn = FALSE` is the automatic #1737 path: unsupported models stay on the
# ordinary design without a warning.
drm_condition_mu_prefit <- function(spec, control, REML, priors, rescaled,
                                    warn = TRUE) {
  reason <- drm_condition_mu_reason(spec, REML, priors, rescaled)
  if (!is.null(reason)) {
    if (isTRUE(warn)) {
      drm_warn_condition_mu_not_applied(reason)
    }
    return(NULL)
  }
  meta <- drm_condition_mu_meta(spec$X$mu)
  if (is.null(meta)) {
    return(NULL)
  }
  spec_c <- spec
  spec_c$tmb_data$X_mu <- drm_condition_mu_matrix(spec$tmb_data$X_mu, meta)
  spec_c$start <- drm_condition_mu_map_par(spec$start, meta, to = "internal")
  res <- tryCatch({
    obj <- TMB::MakeADFun(
      data = spec_c$tmb_data, parameters = spec_c$start, map = spec_c$map,
      random = spec_c$tmb_random_names, DLL = "drmTMB", silent = TRUE
    )
    if (sum(names(obj$par) == "beta_mu") != ncol(spec$X$mu)) {
      stop("beta_mu is not a free outer parameter")
    }
    optimizer <- drm_optimize_with_preset_retry(obj, control)
    if (isTRUE(control$multi_start > 1L)) {
      drm_restore_start_state(obj, optimizer$opt)
    }
    attr(optimizer$opt, "drm_start_state") <- NULL
    opt <- optimizer$opt
    if (isTRUE(control$newton_polish)) {
      opt <- drm_newton_polish(opt, obj$fn, obj$gr)
      optimizer$opt <- opt
      optimizer$selected$convergence <- opt$convergence
      optimizer$selected$message <- opt$message
    }
    restarted <- drm_restart_false_convergence(
      opt, obj, control = optimizer$selected$control, method = control$optimizer_method
    )
    if (!identical(restarted, opt)) {
      opt <- restarted
      optimizer$opt <- opt
      optimizer$selected$convergence <- opt$convergence
      optimizer$selected$message <- opt$message
    }
    drm_pin_tmb_object_to_optimum(obj, opt)
    # Inner state at the selected optimum, taken before the gradient and the
    # Hessian stencil move it; it seeds the inner solve on the original design.
    state <- obj$env$last.par.best
    fit_gradient <- drm_fit_gradient(obj, opt)
    # The Hessian is taken on the conditioned design, where its finite
    # differences are well scaled. sdreport() gets the original-unit Hessian
    # for its definiteness check, but inverts it through
    # solve.drm_rescaled_hessian(), in conditioned units: V = A V* A'.
    hessian <- NULL
    covariance <- NULL
    pd_hessian <- NULL
    if (!identical(control$se, FALSE)) {
      h_int <- tryCatch(stats::optimHess(opt$par, obj$fn, obj$gr), error = function(e) NULL)
      if (!is.null(h_int)) {
        hits <- which(names(opt$par) == "beta_mu")
        A <- diag(length(opt$par))
        A_inverse <- A
        A[hits, hits] <- meta$J
        A_inverse[hits, hits] <- meta$J_inverse
        h_original <- t(A_inverse) %*% h_int %*% A_inverse
        hessian <- structure(
          (h_original + t(h_original)) / 2,
          class = c("drm_rescaled_hessian", "matrix", "array"),
          standardized = h_int,
          to_original = A
        )
        covariance <- tryCatch(solve(h_int), error = function(e) NULL)
        pd_hessian <- !inherits(try(chol(h_int), silent = TRUE), "try-error")
      }
    }
    list(optimizer = optimizer, opt = opt, gradient = fit_gradient, meta = meta,
         hessian = hessian, convergence_covariance = covariance,
         pd_hessian = pd_hessian, state = state, par_internal = opt$par,
         objective_internal = opt$objective)
  }, error = function(e) NULL)
  if (is.null(res) && isTRUE(warn)) {
    drm_warn_condition_mu_not_applied("the fit on the conditioned design failed")
  }
  res
}

# Move the optimum to the user's units on the final object, which holds the
# ORIGINAL design. The original design must reproduce the conditioned
# objective at the mapped optimum; if it does not, the model is not invariant
# to the conditioning and NULL sends the caller back to the ordinary path.
drm_condition_mu_finish <- function(pre, obj, warn = TRUE) {
  saved <- list(
    last.par = obj$env$last.par,
    last.par.best = obj$env$last.par.best,
    value.best = obj$env$value.best
  )
  opt <- pre$opt
  optimizer <- pre$optimizer
  par <- drm_condition_mu_map_par(opt$par, pre$meta, to = "original")
  if (
    length(pre$state) == length(obj$env$last.par.best) &&
      identical(names(pre$state), names(obj$env$last.par.best))
  ) {
    state <- drm_condition_mu_map_par(pre$state, pre$meta, to = "original")
    obj$env$last.par <- state
    obj$env$last.par.best <- state
  }
  objective <- tryCatch(as.numeric(obj$fn(par)), error = function(e) NA_real_)
  same <- length(objective) == 1L && is.finite(objective) &&
    abs(objective - pre$objective_internal) <=
      1e-6 * (1 + abs(pre$objective_internal))
  if (!same) {
    obj$env$last.par <- saved$last.par
    obj$env$last.par.best <- saved$last.par.best
    obj$env$value.best <- saved$value.best
    if (isTRUE(warn)) {
      drm_warn_condition_mu_not_applied(
        "the original design does not reproduce the conditioned objective"
      )
    }
    return(NULL)
  }
  opt$par <- par
  opt$objective <- objective
  optimizer$opt <- opt
  optimizer$selected$objective <- objective
  selected_attempt <- which(optimizer$attempts$selected)
  optimizer$attempts$objective[selected_attempt] <- objective
  optimizer$attempts$convergence[selected_attempt] <- opt$convergence
  optimizer$attempts$message[selected_attempt] <- if (is.null(opt$message)) {
    NA_character_
  } else {
    opt$message
  }
  pre$opt <- opt
  pre$optimizer <- optimizer
  pre
}
