# SD-prior scale-relative stationarity (D4)

Reader: the next reviewer of an SD-prior fit's optimiser code.

`drm_sd_prior_check_score()` now uses
`drm_convergence_relative_gradient(gradient, opt$par, opt$objective) > 1e-4`
(`drm_twin_relative_gradient_tolerance`). The quantity is
`max_i(|g_i| * max(1, |theta_i|)) / max(1, |objective|)`, the same cut as
DRModels.jl `_TWIN_RELATIVE_GRADIENT_TOLERANCE` (D4, 17 Dec 2026). At
`max|g| = 1e-5`, `|theta_i| <= 1` and `|objective| = 100` the relative
gradient is `1e-7` and the convergence code stays 0. A score with relative
gradient `2e-4` sets code 1, including the case `max|g| = 1e-6` and
`|theta| = 200`, which the old absolute `max|g| > 1e-6` cutoff accepted.
Empty and non-finite scores, a missing objective, and a non-finite or
underflowed `exp(2 * eta)` still set code 1.

Base: `8d950ba76517d6edf189fdf96404626fcf546e21` (`origin/main`).

Targeted tests, R 4.3.3, `pkgload::load_all()` then
`testthat::test_file()`:

- `tests/testthat/test-convergence-status-twin.R`: 13 passed, 0 failed, 0 skipped.
- `tests/testthat/test-ranef-sd-priors.R`: 7 passed, 0 failed, 0 skipped.
- `tests/testthat/test-two-ri-sd-priors.R`: 9 passed, 0 failed, 1 skipped
  (live Julia bridge, `DRM_TWO_RI_LIVE` unset).

`drm_restart_false_convergence()` still accepts a restart only when the
exact gradient is at most `1e-6`. `drm_qgt2_staged_fit_metrics()` still
labels `fixed_gradient_status` from absolute `max|g| <= 1e-4`.
`convergence_status()` still cuts the Newton step in SE units at `1e-3`.
Those three checks were left as they are.
