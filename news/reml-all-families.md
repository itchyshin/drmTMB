* `REML = TRUE` now works for every one-response family that accepts an ordinary
  random effect in `mu`, when the formula has at least one, such as `(1 | g)`, several terms, or a
  correlated `(1 + x | g)` block. Before, only Gaussian and simple binomial models
  were accepted. For non-Gaussian families it is the joint-Laplace restricted
  likelihood, the same estimator as `glmmTMB(REML = TRUE)`, except that
  `cumulative_logit()` also integrates its thresholds. It is approximate.
  In simulations with one random intercept, 16 of 20 non-Gaussian models had less
  bias in the group SD than under maximum likelihood, with an average root mean
  squared error at most 10% larger. Fits like those print as approximate. Yes/no
  data, ordinal data and other model shapes print as approximate and experimental;
  `?drmTMB` lists the conditions. Structured effects, random effects in other parameters, missing-data
  engines and two-response non-Gaussian models still need `REML = FALSE` (#1742).
* `cumulative_logit()` with `REML = TRUE` accepts the existing Gamma penalty on a
  random-intercept SD, for example
  `priors = data.frame(prior = "gamma(2.5, 1.1)", class = "ranef_sd", coef = "g")`.
  It is off by default. In simulations with 6 to 40 groups it lowered the error in
  the group SD; it biases very small SDs upward (#1742).
