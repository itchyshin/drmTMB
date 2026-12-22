# Prior convergence when standard errors are skipped

The prior-table integration must not call `TMB::sdreport()` after a caller selects `drm_control(se = FALSE)`, or for experimental MSPL fits. Ordinary fits without a prior leave curvature unavailable when uncertainty is skipped. Prior fits still need the marginal fixed-effect Hessian to classify their penalised optimum; they calculate it directly with `stats::optimHess()`, the same calculation used by `TMB::sdreport()`, and retain no reported standard errors.

A regression test traced `TMB::sdreport()` on an ordinary fit and a mixed-effects prior fit with `se = FALSE`, then checked that an otherwise identical prior fit with standard errors calls it and yields the same covariance. Before the change, both skipped-uncertainty fits called `sdreport`. On the corrected isolated source the focused regression and the existing prior-convergence contract passed. The full package suite and current-head GitHub checks remain separate gates.
