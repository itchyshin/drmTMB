# Native Binomial labelled intercept-plus-slope structured q2 SD blocks (b32).
#
# `animal(1 + x | p | id, A = A)` (any Binomial link) and
# `phylo(1 + x | p | id, tree = tree)` (logit) with one coefficient-specific SD
# formula per coefficient use the same correlated unit-scale prior as the NB2
# and Gamma routes: the fields are N(0, R (x) K) with
# rho = 0.999999 * tanh(eta_cor_phylo), and the coefficient SDs scale the
# fields multiplicatively. Unlabelled terms keep the independent-field prior.
drm_binomial_labelled_q2_ok <- function(term, sd_entries, link) {
  if (!is.list(term) || !is.list(sd_entries) || length(sd_entries) != 2L ||
      is.null(sd_entries[[1L]]) || is.null(sd_entries[[2L]])) {
    return(FALSE)
  }
  nonblank <- function(x) {
    is.character(x) && length(x) == 1L && !is.na(x) && nzchar(trimws(x))
  }
  if (!nonblank(term[["covariance_label"]]) || !nonblank(link) ||
      !nonblank(term[["variables"]])) {
    return(FALSE)
  }

  # Require an explicit provider here: structured_mu_type defaults to phylo.
  marker <- term[["type"]]
  key <- term[["structure"]]
  provider_ok <- (identical(marker, "animal") &&
    nonblank(key) && key %in% c("A", "Ainv", "pedigree")) ||
    (identical(marker, "phylo") && identical(link, "logit"))
  isTRUE(provider_ok && structured_term_is_intercept_one_slope(term))
}
