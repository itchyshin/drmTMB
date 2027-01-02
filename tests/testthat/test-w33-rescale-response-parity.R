test_that("zero-weight rows cannot supply the third response for rescaling", {
  plan <- function(y, w, family) {
    spec <- list(
      model_type = family, estimator = "ML", V_known_type = "none",
      y = y, weights = w,
      X = list(sigma = matrix(1, length(y), 1L, dimnames = list(NULL, "(Intercept)"))),
      tmb_data = list(
        y = y, weights = w, use_logsigma_clamp = 1L,
        has_sd_mu_model = 0L, has_sd_phylo_model = 0L,
        n_sigma_re_terms = 0L, n_sigma_re_cors = 0L
      )
    )
    drmTMB:::drm_rescale_plan(
      spec, list(logsigma_clamp = c(-10, 10)), REML = FALSE,
      estimator = "ML", priors = NULL, penalty = NULL
    )
  }

  for (family in c("gaussian", "student")) {
    y <- c(-1000, 1000)
    expect_null(plan(y, c(1, 1), family))
    expect_null(plan(c(y, 1e9), c(1, 1, 0), family))
    eligible <- plan(c(y, 0, 1e9), c(1, 1, 1, 0), family)
    expect_equal(eligible$scale, 1000)
  }
})
