* `check_drm()`'s `fixed_gradient` check gives fewer false warnings when the
  response is measured in very small or very large units, and `skew_normal()`
  now uses automatic response rescaling. Rescaled and `condition_mu_fe` fits are
  judged on the gradient the optimizer worked with. For other Gaussian,
  Student-t and skew-normal fits (univariate or bivariate) with `sd(y)` below
  0.01 or above 100, such as those with a `sigma` random effect or
  `biv_student()`, location gradients are taken per `sd(y)`, and a gradient
  above the tolerance passes when one more Newton step would move no estimate by
  more than 0.001 standard errors. The optimizer is unchanged for these fits, so
  some still do not converge in such units (refs #2231). At large response scales, some fits that are not converged or are on a boundary now also warn in `fixed_gradient`; their overall check result is unchanged.
