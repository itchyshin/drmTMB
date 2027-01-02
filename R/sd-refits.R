# Internal comparison for #2095. Both engines fit exactly
# bf(y ~ x + (1 | g), sigma ~ x) by ML. Keep the input deliberately narrow:
# accepting arbitrary fits here could silently omit weights, offsets or priors.
drm_sd_refits <- function(y, x, g, sd, engine = c("tmb", "julia"),
                          include_mle = FALSE) {
  engine <- match.arg(engine)
  finite_vector <- function(z) {
    is.numeric(z) && is.null(dim(z)) && length(z) > 0L && all(is.finite(z))
  }
  if (!finite_vector(y) || !finite_vector(x) || length(y) != length(x) ||
      length(g) != length(y) || !is.null(dim(g)) || anyNA(g) ||
      !(is.factor(g) || is.character(g) || finite_vector(g))) {
    stop("Supply complete, equally long vectors y, x and g with finite numeric y and x.")
  }
  if (!finite_vector(sd) || any(sd < 0) ||
      !(identical(include_mle, TRUE) || identical(include_mle, FALSE))) {
    stop("Supply finite nonnegative SDs and a single TRUE or FALSE for include_mle.")
  }
  group <- match(g, unique(g))
  if (max(group) < 2L || !anyDuplicated(group) || length(unique(x)) < 2L) {
    stop("Use at least two groups, repeated observations and a varying x.")
  }
  unit <- stats::sd(y)
  if (!is.finite(unit) || unit <= 0 || any(!is.finite(y / unit))) {
    stop("The response must have a positive finite sample SD.")
  }
  targets <- sd / unit
  if (any(!is.finite(targets) | (sd > 0 & targets == 0))) {
    stop("A candidate SD cannot be represented in the scaled response units.")
  }
  d <- data.frame(y = y / unit, x = x, g = factor(group))
  fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, engine = engine)
  estimate <- unname(fit$sdpars$mu)
  if (length(estimate) != 1L || !is.finite(estimate * unit) || estimate < 0 ||
      !isTRUE(is.finite(fit$logLik))) {
    stop("The unrestricted fit did not return a finite SD and ML log likelihood.")
  }
  if (include_mle) {
    targets <- c(targets, estimate)
    sd <- c(sd, estimate * unit)
  }

  # Repeated targets (including a repeated MLE) share one solve. Retain the
  # caller's order. A failed constrained point cannot erase its neighbours.
  grid <- unique(targets)
  rows <- data.frame(sd = grid, fixed_ll = NA_real_, mu0 = NA_real_,
                     mu1 = NA_real_, sigma0 = NA_real_, sigma1 = NA_real_,
                     detail = "")
  if (any(grid == 0)) {
    rows[grid == 0, ] <- tryCatch({
      reduced <- drmTMB(bf(y ~ x, sigma ~ x), data = d, engine = engine)
      b <- stats::coef(reduced)
      list(0, reduced$logLik, b$mu[[1L]], b$mu[[2L]], b$sigma[[1L]],
           b$sigma[[2L]], if (is_converged(reduced)) "" else "Reduced fit failed")
    }, error = function(e) list(0, NA_real_, NA_real_, NA_real_, NA_real_,
                                 NA_real_, conditionMessage(e)))
  }
  pos <- grid > 0
  if (any(pos)) {
    refit <- if (engine == "julia") drm_sd_julia_refits else drm_sd_tmb_refits
    rows[pos, ] <- refit(fit, rows[pos, , drop = FALSE])
  }
  rows <- rows[match(targets, grid), , drop = FALSE]
  rownames(rows) <- NULL
  rows$sd <- as.numeric(sd)
  rows$free_sd <- estimate * unit
  rows$free_ok <- isTRUE(is_converged(fit))
  # Difference before restoring the density Jacobian avoids cancellation.
  rows$raw_lr <- 2 * (fit$logLik - rows$fixed_ll)
  rows$free_ll <- fit$logLik - length(y) * log(unit)
  rows$fixed_ll <- rows$fixed_ll - length(y) * log(unit)
  rows$mu0 <- rows$mu0 * unit
  rows$mu1 <- rows$mu1 * unit
  rows$sigma0 <- rows$sigma0 + log(unit)
  drm_sd_refit_status(rows)
}

drm_sd_refit_status <- function(rows) {
  cols <- c("fixed_ll", "mu0", "mu1", "sigma0", "sigma1", "raw_lr")
  rows$fixed_ok <- !nzchar(rows$detail) & rowSums(!is.finite(as.matrix(rows[cols]))) == 0
  # The same free fit anchors every point. If any accepted constrained fit
  # beats it materially, none of the ratios has a reliable denominator.
  better <- any(rows$fixed_ok & rows$raw_lr < -1e-7)
  rows$status <- if (better) "better_fixed" else if (all(rows$free_ok)) "ok" else "free_failed"
  rows$status[!rows$fixed_ok] <- "fixed_failed"
  rows$lr <- ifelse(rows$status == "ok", pmax(0, rows$raw_lr), NA_real_)
  rows
}

drm_sd_tmb_refits <- function(fit, rows) {
  par <- fit$opt$par
  k <- which(names(par) == "log_sd_mu")
  if (length(k) != 1L ||
      !identical(names(par)[-k], rep(c("beta_mu", "beta_sigma"), each = 2L))) {
    stop("Unexpected parameter order in the Gaussian random-intercept fit.")
  }
  inner <- profile_endpoint_evaluator(
    fit, k, profile_endpoint_inner_control(profile_fit_nlminb_control(fit))
  )
  for (i in seq_len(nrow(rows))) {
    ans <- tryCatch(inner$evaluate(log(rows$sd[i]), inner$start_free),
                    error = identity)
    if (inherits(ans, "error")) {
      rows$detail[i] <- conditionMessage(ans)
    } else {
      rows[i, 2:6] <- as.list(c(-ans$nll, unname(ans$par)))
    }
  }
  rows
}

drm_sd_julia_refits <- function(fit, rows) {
  payload <- fit$bridge_payload
  if (!isTRUE(JuliaCall::julia_eval("isdefined(Main, :drmTMB_sd_refits)"))) {
    path <- system.file("julia", "sd-refits.jl", package = "drmTMB", mustWork = TRUE)
    JuliaCall::julia_call("include", path)
  }
  options <- if (length(payload$options)) payload$options else NULL
  ans <- JuliaCall::julia_call("drmTMB_sd_refits", payload$formula,
                               as.list(payload$data), options, rows$sd)
  drm_sd_unpack_julia(fit, rows, ans)
}

drm_sd_unpack_julia <- function(fit, rows, ans) {
  if (!is.numeric(ans$ll) || !is.numeric(ans$sd) ||
      !isTRUE(abs(ans$ll - fit$logLik) <= 1e-7) ||
      !isTRUE(abs(ans$sd - unname(fit$sdpars$mu)) <= 1e-7)) {
    stop("Replaying the Julia bridge payload changed the unrestricted fit.")
  }
  if (!is.numeric(ans$rows) || !identical(dim(ans$rows), c(nrow(rows), 6L)) ||
      !identical(as.numeric(ans$rows[, 1L]), rows$sd) ||
      !is.character(ans$reasons) || length(ans$reasons) != nrow(rows)) {
    stop("The Julia SD refits do not match the requested candidates.")
  }
  rows[, 2:6] <- ans$rows[, 2:6, drop = FALSE]
  rows$detail <- as.character(ans$reasons)
  rows
}
