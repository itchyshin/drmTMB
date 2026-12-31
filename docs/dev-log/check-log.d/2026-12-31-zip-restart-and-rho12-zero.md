# 2026-12-31: restart recipe for zero-inflated Poisson (#2153) and `rho12 = ~ 0` with `phylo()` (#2027)

- **Goal:** document a restart that works for #2153, and confirm that #2027's model can be fitted through the public formula. Documentation only; no code or test changed.
- **Where:** Linux, R from conda-forge, package built from main 3b6cc1bd.
- **#2153, issue data:** the default fit does not converge (logLik -81.46). `multi_start = 10` does not either. `drm_control(fallback_optimizer = "BFGS")` converges at -90.4224, positive definite Hessian, max gradient 8e-10. `optimizer_method = "BFGS"` alone gave the same value in 10 row orders and 10 perturbations of `x` of size 1e-8. `multi_start = 10` with BFGS returned a `"degenerate"` fit, so the recipe does not combine them.
- **#2153, other data:** 100 simulated sets (80 rows, 20 groups, random-intercept SD 1.2). The default did not converge in 18; the BFGS fallback converged in 4 of those and reported `"degenerate"` in 14. The help says the recipe does not always work.
- **#2027:** DRModels.jl data from the issue (seed 20261203), `rho12 = ~0` with labelled `phylo()` in `mu1` and `mu2`: converged, positive definite Hessian, `rho12(fit)` 0, no `rho12` row in `vcov()`, `df` 9, logLik -298.581254671 (DRModels.jl `fit_coevolution()`: -298.581254672). Coefficients, residual SDs and the phylogenetic covariance (Julia's times tree height 2.5) agree to the printed digits or within a few units of the sixth.
- **Not covered:** `simulate()` still refuses the marginal redraw of correlated phylogenetic effects (`re.form = NA`); `re.form = NULL` works.
- **Not run:** package tests, `R CMD check`, pkgdown, Windows, macOS. No test was added for #2153.
