#' @name drm_control
#' @section Restarting a zero-inflated Poisson fit:
#' With many zeros and few observations per group, several starts can fail
#' even when a stable fit exists. A failed inner solve for the random effects
#' can make the reported log-likelihood look too high. Check
#' [convergence_info()] before comparing fits.
#'
#' For a count `y`, a numeric predictor `x` and a grouping factor `g`, try
#' starting the count coefficients from a regression of `log(y + 0.5)` on
#' `x`. Use the same complete rows in both calls. The half-count keeps
#' zeros in the starting regression. The Poisson model uses the original
#' counts. Here `0.3` is the starting SD of the random intercept on the
#' log-mean scale. Supply the SD directly, without taking its logarithm.
#'
#' ```r
#' b <- coef(lm(log(y + 0.5) ~ x, data = d))
#' start <- list(
#'   "fixef:mu:(Intercept)" = b[[1L]],
#'   "fixef:mu:x" = b[[2L]],
#'   "sd:mu:(1 | g)" = 0.3
#' )
#' fit <- drmTMB(
#'   bf(mu = y ~ x + (1 | g), zi = ~ x),
#'   family = poisson(), data = d, engine = "tmb",
#'   control = drm_control(start = start)
#' )
#' convergence_info(fit)
#' ```
#'
#' Run `demo("zip-restart", package = "drmTMB")` to try several group SDs
#' on 80 counts from 20 groups. Each call starts a fresh fit. The example
#' compares log-likelihoods only for converged interior fits with a
#' positive-definite Hessian and a small gradient. It also repeats the
#' inner solve from zero random effects to check the log-likelihood.
#' Different starts can reach different local maxima.
#'
#' After running the demo, use `zip_restart(d)` for the same model with
#' your own `y`, `x` and `g` columns. Inspect `$attempts` before using
#' `$fit`. The example's gradient threshold assumes a predictor on a
#' similar scale to `zip_data$x`.
NULL
