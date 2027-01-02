# The two-trait null from DRModels.jl fit_coevolution(): one pair of
# correlated species intercepts and independent Gaussian observation errors.
# A zero-column rho12 formula survives refitting. A mapped-out intercept or
# an estimated correlation that happens to equal zero does not.
drm_is_coevolution_null <- function(object) {
  drm_is_coevolution_pair(object) && identical(ncol(object$model$X$rho12), 0L)
}

drm_is_coevolution_pair <- function(object) {
  if (!inherits(object, "drmTMB") ||
      !identical(object$model$model_type, "biv_gaussian")) {
    return(FALSE)
  }
  model <- object$model
  block <- model$structured$phylo_mu
  has_phylo_mu_effect(object) &&
    identical(phylo_mu_endpoint_dpars(block), c("mu1", "mu2")) &&
    identical(structured_mu_endpoint_coef_names(block), rep("(Intercept)", 2L)) &&
    identical(block$covariance_mode, "scalar") &&
    !has_modelled_phylo_correlation(model) &&
    isTRUE(model$random_scale$phylo$n_models == 0L) &&
    !has_ordinary_mu_random_effects(object) &&
    !has_sigma_random_effects(object) &&
    !has_covariance_block_random_effects(object) &&
    !drm_has_temporal_mu(object) &&
    !isTRUE(model$has_known_v) &&
    drm_weights_are_unit(model$weights)
}

drm_coevolution_design <- function(object) {
  if (!drm_is_coevolution_null(object)) {
    cli::cli_abort(c(
      "Paired phylogenetic draws require independent Gaussian residuals and one shared pair of species intercepts.",
      i = "Use matching {.fn phylo} terms on {.code mu1} and {.code mu2} with {.code rho12 = ~0}."
    ))
  }
  block <- object$model$structured$phylo_mu
  labels <- phylo_mu_sd_labels(block, object$model$model_type)
  sd <- unname(object$sdpars$mu[labels])
  rho <- unname(object$corpars$phylo)
  if (!is.numeric(sd) || length(sd) != 2L || any(!is.finite(sd)) || any(sd <= 0) ||
      !is.numeric(rho) || length(rho) != 1L || !is.finite(rho) || abs(rho) > 1) {
    cli::cli_abort(c(
      "Cannot redraw species effects without two positive finite SDs and a valid phylogenetic correlation.",
      i = "Inspect the phylogenetic covariance in {.code summary(fit)}."
    ))
  }

  # The stored precision Q is already on the scale of the fitted SDs.
  # With U'U = Q, solving U F = Z gives independent columns with covariance
  # Q^-1. Keep the node order and factor the sparse precision only once.
  marginal <- function(dpar) drm_marginal_predict(object, dpar, list())
  list(
    root = Matrix::chol(block$precision$precision, pivot = FALSE),
    node = block$observation_node_index,
    mix = rbind(c(sd[1L], sd[2L] * rho),
                c(0, sd[2L] * sqrt((1 - rho) * (1 + rho)))),
    mu = cbind(marginal("mu1"), marginal("mu2")),
    sigma = cbind(marginal("sigma1"), marginal("sigma2"))
  )
}

# Each column of z contains one innovation per tree node followed by one
# per observation. Repeated tips share a pair of effects but no residuals.
drm_coevolution_response <- function(design, z) {
  m <- nrow(design$root)
  fields <- Matrix::solve(design$root, z[seq_len(m), , drop = FALSE])
  effects <- as.matrix(fields) %*% design$mix
  residuals <- z[m + seq_len(nrow(design$mu)), , drop = FALSE]
  design$mu + effects[design$node, , drop = FALSE] + design$sigma * residuals
}

drm_simulate_coevolution <- function(object, nsim = 1L, seed = NULL) {
  nsim <- drm_validate_lrt_nsim(nsim)
  design <- drm_coevolution_design(object)
  if (!is.null(seed)) {
    saved <- get0(".Random.seed", envir = globalenv(), inherits = FALSE)
    on.exit({
      if (!is.null(saved)) {
        assign(".Random.seed", saved, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    }, add = TRUE)
    set.seed(seed)
  }

  size <- nrow(design$root) + nrow(design$mu)
  out <- vector("list", 2L * nsim)
  for (i in seq_len(nsim)) {
    z <- matrix(stats::rnorm(2L * size), ncol = 2L)
    y <- drm_coevolution_response(design, z)
    out[[2L * i - 1L]] <- y[, 1L]
    out[[2L * i]] <- y[, 2L]
  }
  names(out) <- as.vector(rbind(
    paste0("sim_", seq_len(nsim), "_y1"),
    paste0("sim_", seq_len(nsim), "_y2")
  ))
  drm_mask_biv_simulate_data_frame(object, as.data.frame(out))
}
