* `confint(method = "wald")` and Wald columns in `summary()` now return `NA`
  limits with `conf.status = "wald_unavailable"` for separated binomial,
  Poisson and `nbinom2()` mean coefficients that have no finite maximum
  likelihood estimate, while other estimable mean coefficients keep finite
  Wald intervals (#2286).