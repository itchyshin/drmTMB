* `engine = "julia"` treats `weights = NULL` as no weights, including when a wrapper forwards the argument. For models without SD priors, the bridge refuses supplied non-NULL weights (#1450).
