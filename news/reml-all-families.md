* `REML = TRUE` now works for every one-response family that accepts an ordinary
  random effect in `mu`, when the formula has at least one, such as `(1 | g)`, several terms, or a
  correlated `(1 + x | g)` block. Before, only Gaussian and simple binomial models
  were accepted. For non-Gaussian families it is the joint-Laplace restricted
  likelihood, the same estimator as `glmmTMB(REML = TRUE)`, except that
  `cumulative_logit()` also integrates its thresholds. It is approximate, and
  the printed fit says that it is experimental until a simulation of each family
  is done. Structured effects, random effects in other parameters, missing-data
  engines and two-response non-Gaussian models still need `REML = FALSE` (#1742).
