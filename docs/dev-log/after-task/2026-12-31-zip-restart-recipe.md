# After task: zero-inflated Poisson restart recipe (#2153)

- **Scope:** documentation only. A section in `?drm_control` names `fallback_optimizer = "BFGS"` for a zero-inflated Poisson fit with a random intercept that does not converge.
- **Outcome:** the recipe solves the issue's data set and states that it often does not solve others.
- **Checks:** see `docs/dev-log/check-log.d/2026-12-31-zip-restart-and-rho12-zero.md`. `man/drm_control.Rd` was regenerated with roxygen2 8.1.2 (DESCRIPTION records 8.0.0); the only difference in that file is the new section.
- **Follow-up:** the issue also asks for a test, which this documentation-only change does not add. No independent review was run.
