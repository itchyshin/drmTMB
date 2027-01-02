* `Gamma(link = "log")`, `student()`, `beta_family()`, `beta_binomial()` and
  `zero_one_beta()` now fit one correlated random intercept and slope in `mu`,
  as in `y ~ x + (1 + x | id)`. Each of the two standard deviations can have its
  own formula, for example `sd(id, dpar = "mu", coef = "x") ~ w`. The responses
  must be complete, and the block must be the only random or structured effect
  in the model. Labels, more than one slope, `REML = TRUE` and
  `engine = "julia"` are refused. These are point fits; interval coverage has
  not been studied.
* `lognormal()` and `truncated_nbinom2()` now accept a formula for the slope SD,
  the intercept SD, or both when an independent intercept and slope share a
  group, as in `y ~ x + (1 | id) + (0 + x | id)` with
  `sd(id, dpar = "mu", coef = "x") ~ w`. `truncated_nbinom2()` with a hurdle
  formula still allows only one random term beside an SD formula.
