# A positive definite Hessian at the optimiser's stopping point need not
# imply a finite MLE (#2286). Match DRModels' infinite variance convention
# only in the copy used for Wald inference. The existing standard-error
# check then excludes these rows before any interval arithmetic.
drm_wald_separation <- function(object) {
  if (!drm_has_sdreport_covariance(object)) {
    return(object)
  }
  hit <- drm_glm_ray_screen(object)
  if (!length(hit$flagged)) {
    return(object)
  }

  # The screen names columns of X_mu. Map them to the full covariance
  # before parm selection, keeping the other blocks (including sigma) intact.
  mu <- which(names(object$opt$par) == profile_fixef_internal("mu", object))
  idx <- mu[which(names(object$coefficients$mu) %in% hit$flagged)]
  idx <- idx[!is.na(idx) & idx <= nrow(object$sdr$cov.fixed)]
  object$sdr$cov.fixed[cbind(idx, idx)] <- Inf
  object
}

# Both confint() and summary() call the private Wald builder. Compose the
# check once here, after profile.R in package collation, so both use the
# same selected rows, transformations and existing boundary rules.
drm_wald_confint <- local({
  intervals <- drm_wald_confint
  function(object, parm, level, ...) {
    intervals(drm_wald_separation(object), parm, level, ...)
  }
})
