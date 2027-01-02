* With `se = FALSE`, ordinary fixed-effect Gaussian ML fits now warn and
  report `"not_converged"` when the Newton step exceeds 0.001 standard errors
  after optimizer success. The check takes extra time. It leaves estimates
  unchanged and stores only the step size. See `convergence_status()` for
  the supported designs (#1452). Bootstrap refits use
  `se = FALSE`, so a replicate that stops early is now dropped as not converged,
  which can change bootstrap intervals for these models. With many
  coefficients an `se = FALSE` fit, and so each bootstrap refit, can now take
  about as long as an `se = TRUE` fit.
