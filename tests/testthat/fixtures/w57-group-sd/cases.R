# The same Gaussian noise at all three generating SDs within a group count.
group_sd_cases <- function() {
  design <- function(groups, sd) {
    set.seed(20261228L + groups)
    g <- rep(seq_len(groups), each = 10L)
    x <- rep(seq(-1, 1, length.out = 10L), groups)
    u <- stats::rnorm(groups)
    y <- .5 * x + sd * u[g] + exp(.3 * x) * stats::rnorm(length(x))
    data.frame(case = paste0("g", groups, "s", round(10 * sd)), g = paste0("b", g), x, y)
  }
  do.call(rbind, lapply(c(10, 30), function(groups) {
    do.call(rbind, lapply(c(0, .1, .5), function(sd) design(groups, sd)))
  }))
}

# Rebuild the slots consumed by the profile and status checks, including the
# original covariance. Missing Wald entries at zero must stay missing.
replay_group_sd_bridge <- function(b, native) {
  raw <- list(
    loglik = b$bridge_ll, nobs = nrow(native$data), df = 5L,
    coef_names = c("mu_(Intercept)", "mu_x", "sigma_(Intercept)", "sigma_x", "resd_g"),
    coefficients = c(b$bridge_mu0, b$bridge_mu1, b$bridge_sigma0, b$bridge_sigma1,
                     log(b$bridge_sd)),
    vcov = matrix(as.numeric(strsplit(b$bridge_vcov, ",", fixed = TRUE)[[1]]), 5, 5),
    converged = as.logical(b$bridge_converged),
    convergence_status = b$bridge_status
  )
  new_drmTMB_julia(raw, native$call, native$formula, stats::gaussian(),
                   native$data, "gaussian")
}
