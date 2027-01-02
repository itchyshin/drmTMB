# Internal response rescaling for the log-sigma clamp (#1751, #936).
#
# The soft clamp on log(sigma) acts on an ABSOLUTE band, so a fit whose response
# is measured in other units (y -> c * y shifts log(sigma) by log(c)) saw a
# different, clamped problem. For Gaussian, Student-t and skew-normal
# location-scale models whose random effects, if any, are ordinary mean terms,
# the optimizer runs on y / s (s = sd(y)), where the
# clamp is inactive at any sane optimum, and the optimum is mapped back to the
# original units. The final TMB object, standard errors, logLik, predictions,
# simulations and residuals are then computed on the ORIGINAL data, so no
# accessor needs a back-transform. The clamp band of the final object is
# shifted by log(s), so its objective is the fitted one (plus the density
# Jacobian) away from the optimum too. See docs/design/03-likelihoods.md.
#
# Back-transform (y = s * y*, offsets o = s * o*):
#   beta_mu      = s * beta_mu*
#   beta_sigma   = beta_sigma* + a log(s)   (X_sigma a = 1: a is 1 on an
#                  intercept and 0 elsewhere, or 1 on every level of `0 + f`)
#   log_sd_mu    = log_sd_mu* + log(s)      (ordinary mean intercepts and slopes)
#   eta_cor_mu   = eta_cor_mu*              (correlations are unit-free)
#   u_mu         = u_mu*                    (unit-normal latent; mu adds sd * u)
#   beta_nu      = beta_nu*                 (Student df or skew-normal slant; unit-free)
#   logLik       = logLik* - sum(w) * log(s) (original-scale density; equals the
#                  value an un-rescaled fit with an inactive clamp reports)

# Rescale only when the response scale could matter for the absolute clamp band
# or optimizer tolerances; other fits stay bit-for-bit unchanged.
drm_rescale_window <- c(1e-2, 1e2)

drm_rescale_plan <- function(spec, control, REML, estimator, priors, penalty) {
  # Refs #2231: skew_normal shares the same location-scale equivariance under
  # y = s * y* with unit-free slant beta_nu.
  if (!spec$model_type %in% c("gaussian", "student", "skew_normal")) return(NULL)
  if (isTRUE(REML) || !identical(toupper(spec$estimator), "ML")) return(NULL)
  if (!is.null(priors) || !is.null(penalty)) return(NULL)
  if (is.null(control$logsigma_clamp)) return(NULL)
  if (length(control$start) > 0L || (if (is.data.frame(spec$start_override)) nrow(spec$start_override) else length(spec$start_override)) > 0L) {
    return(NULL)
  }
  td <- spec$tmb_data
  if (!identical(as.integer(td$use_logsigma_clamp), 1L)) return(NULL)
  if (!is.numeric(spec$y) || length(spec$y) < 3L || !all(is.finite(spec$y))) return(NULL)
  if (length(td$y) != length(spec$y)) return(NULL)  # aggregation etc.
  if (!is.null(spec$aggregation) && isTRUE(spec$aggregation$gaussian$enabled)) return(NULL)
  if (isTRUE(spec$has_known_v) || !identical(spec$V_known_type, "none")) return(NULL)
  md <- spec$missing_data
  if (is.list(md) && isTRUE(md$enabled)) return(NULL)
  if (is.list(spec$missing_predictor) && isTRUE(spec$missing_predictor$enabled)) return(NULL)
  if (isTRUE(spec$sparse_fixed$mu)) return(NULL)
  if (isTRUE(td$has_phylo_mu) || td$has_sd_mu_model > 0L || td$has_sd_phylo_model > 0L) return(NULL)
  if (td$n_sigma_re_terms > 0L || td$n_sigma_re_cors > 0L) return(NULL)
  if (!is.null(spec$structured) &&
      any(vapply(spec$structured, function(z) is.list(z) && isTRUE(z$has), logical(1)))) return(NULL)
  sigma_shift <- drm_rescale_sigma_shift(spec$X$sigma)
  if (is.null(sigma_shift)) return(NULL)
  w <- if (is.null(spec$weights)) rep(1, length(spec$y)) else spec$weights
  keep <- is.finite(w) & w > 0
  if (sum(keep) < 3L) return(NULL)
  s <- stats::sd(spec$y[keep])
  if (!is.finite(s) || s <= 0) return(NULL)
  if (s >= drm_rescale_window[[1L]] && s <= drm_rescale_window[[2L]]) return(NULL)
  list(scale = s, sigma_shift = sigma_shift)
}

# Fits that are not made on y / sd(y): widen the clamp band with the response.
#
# The band is widened (`drm_reml_response_log_scale()`,
# `drm_reml_clamp_band()`) for every Gaussian, Student-t, skew-normal and
# bivariate Gaussian or Student-t fit that `drm_rescale_plan()` leaves out,
# REML or not: random effects on `sigma`, known sampling variances, structured
# terms, `sd()` formulas, two responses, `start` values, priors. The `reml`
# in the names is where this began. What follows explains why widening is the
# whole repair under REML; the inner tolerance is for REML alone.
#
# Under REML the mean coefficients are integrated out with the random effects,
# so every parameter the optimizer and the finite-difference Hessian see is a
# log standard deviation, a correlation or a `sigma` coefficient. Multiplying y
# by k then only adds log(k) to some of them, and the restricted likelihood is
# the same function shifted by -(sum(w) - p) log(k), p being the number of
# integrated mean coefficients. Two absolute quantities are left, and both are
# handled here, so no fit on y / s is needed and start values, known sampling
# variances and priors stay in the units supplied:
#   * the clamp band on log(sigma) (`drm_reml_clamp_band()`);
#   * the gradient tolerance of TMB's inner Newton solve, 1e-8, against a
#     gradient in the mean coefficients that is proportional to 1 / k. For a
#     large k the solve stopped at its start and the mean coefficients kept a
#     small error (`drm_reml_inner_tolerance()`).
# As for ML fits, nothing changes while sd(y) is inside `drm_rescale_window`.
#
# log(sd(y)) per response for a fit with an identity-link location and a
# `sigma` in the units of the response. A response without a usable sd(y)
# (constant, fewer than three values) is NA and is left out, so the other
# response of a bivariate fit is still treated. NULL when the fit is not of
# that kind or no response is outside the window.
drm_reml_response_log_scale <- function(spec) {
  td <- spec$tmb_data
  responses <- switch(
    spec$model_type,
    gaussian = , student = , skew_normal = list(list(td$y, td$observed_y)),
    biv_gaussian = , biv_student = list(
      list(td$y1, td$observed_y1),
      list(td$y2, td$observed_y2)
    ),
    NULL
  )
  if (is.null(responses)) return(NULL)
  log_scale <- rep(NA_real_, length(responses))
  for (j in seq_along(responses)) {
    y <- responses[[j]][[1L]]
    if (!is.numeric(y)) next
    keep <- is.finite(y)
    observed <- responses[[j]][[2L]]
    if (length(observed) == length(y)) keep <- keep & observed == 1L
    if (length(td$weights) == length(y)) {
      keep <- keep & is.finite(td$weights) & td$weights > 0
    }
    s <- if (sum(keep) >= 3L) stats::sd(y[keep]) else NA_real_
    if (is.finite(s) && s > 0) log_scale[[j]] <- log(s)
  }
  window <- log(drm_rescale_window)
  outside <- !is.na(log_scale) &
    (log_scale < window[[1L]] | log_scale > window[[2L]])
  if (!any(outside)) return(NULL)
  log_scale
}

# The new `c(lo, hi)`, or NULL (band unchanged): the smallest band that holds
# both the band as set and that band moved by log(sd(y)) of each response. So
# the band is only ever widened. Moving it instead would follow the units
# exactly, but the residual scale need not be near sd(y): with a strong
# predictor, groups of very different spread or a few huge known sampling
# variances, sd(y) is large while a true sigma is small, and a raised floor
# cut that sigma off.
drm_reml_clamp_band <- function(spec, log_scale = drm_reml_response_log_scale(spec)) {
  td <- spec$tmb_data
  if (is.null(log_scale)) return(NULL)
  if (!identical(as.integer(td$use_logsigma_clamp), 1L)) return(NULL)
  band <- td$logsigma_clamp[1:2]
  log_scale <- log_scale[!is.na(log_scale)]
  c(
    min(band[[1L]], band[[1L]] + min(log_scale)),
    max(band[[2L]], band[[2L]] + max(log_scale))
  )
}

# Tolerance for TMB's inner Newton solve, or NULL to keep its 1e-8.
#
# The solve stops when the largest gradient entry is below the tolerance. For
# a mean coefficient with inner curvature h (its information, 1 / SE^2 given
# the variance parameters), a gradient g leaves an error of g / h, that is
# g / sqrt(h) standard errors. Asking for 1e-5 standard errors gives the
# tolerance 1e-5 * sqrt(h); it replaces 1e-8 only when it is smaller, which
# takes a residual scale above about 1e4. The curvature is read from the
# inner Hessian at the start values, not from sd(y): a response with a huge
# random-intercept SD and a small residual has a large sd(y) and an ordinary
# gradient, and a tolerance cut by sd(y) could not be met there.
drm_reml_inner_tolerance <- function(obj, log_scale) {
  if (is.null(log_scale)) return(NULL)
  if (!any(log_scale > log(drm_rescale_window[[2L]]), na.rm = TRUE)) return(NULL)
  curvature <- tryCatch({
    random <- obj$env$random
    is_mean <- names(obj$env$par)[random] %in% c("beta_mu", "beta_mu1", "beta_mu2")
    h <- diag(as.matrix(obj$env$spHess(obj$env$par, random = TRUE)))[is_mean]
    h[is.finite(h) & h > 0]
  }, error = function(e) numeric())
  if (length(curvature) == 0L) return(NULL)
  tolerance <- 1e-5 * sqrt(min(curvature))
  if (tolerance < 1e-8) tolerance else NULL
}

# Coefficients `a` with X_sigma %*% a = 1, so that adding a * log(s) adds log(s)
# to log(sigma) in every row. An intercept column gives a unit vector; without
# one, the columns can still span the constant, as in `sigma ~ 0 + f`. NULL when
# they do not (`sigma ~ 0 + x`): that model itself depends on the units of y.
drm_rescale_sigma_shift <- function(X) {
  intercept <- match("(Intercept)", colnames(X))
  if (!is.na(intercept)) {
    return(replace(numeric(ncol(X)), intercept, 1))
  }
  X <- as.matrix(X)
  shift <- unname(qr.coef(qr(X), rep(1, nrow(X))))
  shift[is.na(shift)] <- 0  # aliased columns
  if (any(abs(X %*% shift - 1) > 1e-10)) return(NULL)
  shift
}

# Map a named parameter list (start values or the optimum) between the
# standardised (`to = "internal"`) and original units.
drm_rescale_map_par <- function(par, plan, to = c("original", "internal")) {
  to <- match.arg(to)
  s <- plan$scale
  f <- if (identical(to, "original")) 1 else -1
  out <- par
  nm <- if (is.list(par)) names(par) else names(par)
  pick <- function(name) which(nm == name)
  if (is.list(par)) {
    if (!is.null(out$beta_mu)) out$beta_mu <- if (f > 0) out$beta_mu * s else out$beta_mu / s
    if (!is.null(out$beta_sigma)) out$beta_sigma <-
      out$beta_sigma + f * plan$sigma_shift * log(s)
    if (!is.null(out$log_sd_mu)) out$log_sd_mu <- out$log_sd_mu + f * log(s)
  } else {
    i <- pick("beta_mu"); out[i] <- if (f > 0) out[i] * s else out[i] / s
    i <- pick("beta_sigma"); out[i] <- out[i] + f * plan$sigma_shift * log(s)
    i <- pick("log_sd_mu"); out[i] <- out[i] + f * log(s)
  }
  out
}

# Fit on y / s. Returns NULL (caller keeps the ordinary path) when the plan does
# not apply, anything errors, or the clamp is active even on the standardised
# scale (then the original path reproduces today's behaviour exactly).
drm_rescale_prefit <- function(spec, control, plan) {
  allowed <- c("beta_mu", "beta_sigma", "log_sd_mu", "eta_cor_mu", "beta_nu")
  s <- plan$scale
  spec_s <- spec
  spec_s$tmb_data$y <- spec_s$tmb_data$y / s
  spec_s$tmb_data$offset_mu <- spec_s$tmb_data$offset_mu / s
  spec_s$start <- drm_rescale_map_par(spec_s$start, plan, to = "internal")
  if (!"(Intercept)" %in% colnames(spec$X$sigma)) {
    # The `sigma` start limits every coefficient after the first, taking it for
    # a slope. Under `0 + f` those are levels that carry the units, so mapping
    # the original start back would not give the start of a fit to y / s.
    spec_s$start$beta_sigma <- gaussian_ls_start(
      spec_s$tmb_data$y - spec_s$tmb_data$offset_mu, spec$X$mu, spec$X$sigma
    )$beta_sigma
  }
  res <- tryCatch({
    obj <- TMB::MakeADFun(
      data = spec_s$tmb_data, parameters = spec_s$start, map = spec_s$map,
      random = spec_s$tmb_random_names, DLL = "drmTMB", silent = TRUE
    )
    if (!all(names(obj$par) %in% allowed)) return(NULL)
    optimizer <- drm_optimize_with_preset_retry(obj, control, warn = FALSE)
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
    # Hessian stencil move it; it seeds the original-unit inner solve.
    state <- obj$env$last.par.best
    fields <- drm_active_logsigma_clamp_fields(spec_s)
    if (length(fields) > 0L) {
      info <- drm_logsigma_clamp_active(obj$report(), spec_s$tmb_data, fields = fields)
      if (!is.null(info)) return(NULL)
    }
    fit_gradient <- drm_fit_gradient(obj, opt)
    # The finite-difference Hessian is not unit-free (absolute step sizes), so
    # take it on the standardised scale. sdreport() gets the original-unit
    # Hessian D H* D for its delta method, but inverts it through
    # solve.drm_rescaled_hessian(), in standardised units: the mapped matrix
    # has curvatures that differ by s^2 and is numerically singular for large s.
    hessian <- NULL
    covariance <- NULL
    pd_hessian <- NULL
    if (!identical(control$se, FALSE)) {
      h_int <- tryCatch(drm_outer_hessian(obj, opt$par), error = function(e) NULL)
      if (!is.null(h_int)) {
        d <- ifelse(names(opt$par) == "beta_mu", 1 / s, 1)
        hessian <- structure(
          h_int * outer(d, d),
          class = c("drm_rescaled_hessian", "matrix", "array"),
          standardized = h_int,
          to_original = 1 / d
        )
        # Standardised covariance and definiteness, paired with the
        # standardised gradient in the convergence rule so that the Newton
        # step in SE units does not depend on the units of y.
        covariance <- tryCatch(solve(h_int), error = function(e) NULL)
        pd_hessian <- !inherits(try(chol(h_int), silent = TRUE), "try-error")
      }
    }
    list(optimizer = optimizer, opt = opt, gradient = fit_gradient, plan = plan,
         hessian = hessian, convergence_covariance = covariance,
         pd_hessian = pd_hessian, state = state, par_internal = opt$par,
         objective_internal = opt$objective)
  }, error = function(e) NULL)
  res
}

# sdreport() calls solve() on the Hessian it is given. Solve in standardised
# units and map the answer, V = J V* J with J = diag(s on beta_mu, 1 elsewhere).
# A conditioned mu design (R/fe-affine.R) stores a full matrix A as
# `to_original`: V = A V* A'.
#' @export
solve.drm_rescaled_hessian <- function(a, b, ...) {
  d <- attr(a, "to_original")
  h <- attr(a, "standardized")
  if (is.matrix(d)) {
    if (missing(b)) {
      return(d %*% solve(h, ...) %*% t(d))
    }
    return(d %*% solve(h, t(d) %*% b, ...))
  }
  if (missing(b)) {
    return(solve(h, ...) * outer(d, d))
  }
  d * solve(h, d * b, ...)
}

# Rebuild the optimum on the original units, with the objective evaluated on the
# ORIGINAL data by the final object so logLik is the original-scale value. The
# final object's clamp band is shifted by log(s), so it is the same objective as
# the standardised one up to the density Jacobian.
drm_rescale_finish <- function(pre, obj) {
  opt <- pre$opt
  optimizer <- pre$optimizer
  par <- drm_rescale_map_par(opt$par, pre$plan, to = "original")
  opt$par <- par
  # Start the inner random-effect solve from the standardised fit's mode, so a
  # model with more than one conditional mode stays on the fitted branch.
  if (
    length(pre$state) == length(obj$env$last.par.best) &&
      identical(names(pre$state), names(obj$env$last.par.best))
  ) {
    state <- drm_rescale_map_par(pre$state, pre$plan, to = "original")
    obj$env$last.par <- state
    obj$env$last.par.best <- state
  }
  opt$objective <- as.numeric(obj$fn(par))
  optimizer$opt <- opt
  optimizer$selected$objective <- opt$objective
  # Every attempt's objective goes to the original scale (the shift is the
  # density Jacobian, sum(w) * log(s)); the selected row then takes the final
  # objective, code and message.
  shift <- opt$objective - pre$objective_internal
  if (is.data.frame(optimizer$attempts) && length(shift) == 1L && is.finite(shift)) {
    finite <- is.finite(optimizer$attempts$objective)
    optimizer$attempts$objective[finite] <-
      optimizer$attempts$objective[finite] + shift
  }
  selected_attempt <- which(optimizer$attempts$selected)
  optimizer$attempts$objective[selected_attempt] <- opt$objective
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
