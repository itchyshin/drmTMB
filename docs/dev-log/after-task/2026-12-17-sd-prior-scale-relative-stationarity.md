# After Task: SD-prior scale-relative stationarity (D4)

## Goal

Give an SD-prior fit the same scale-relative stationarity rule in drmTMB
and DRModels.jl. D14 and D21 follow this cut. The reader is the next
reviewer of an SD-prior optimiser code.

## Implemented

`drm_sd_prior_check_score()` rejects an optimiser-successful fit when
`drm_convergence_relative_gradient(gradient, opt$par, opt$objective)` is
above `drm_twin_relative_gradient_tolerance` (`1e-4`):

`max_i(|g_i| * max(1, |theta_i|)) / max(1, |objective|)`.

At `max|g| = 1e-5`, `|theta_i| <= 1` and `|objective| = 100` the relative
gradient is `1e-7` and the convergence code stays 0. The old absolute
cutoff `max|g| > 1e-6` rejected that fit. A non-finite or empty gradient,
a missing objective, and a non-finite or underflowed `exp(2 * eta)` still
set code 1. An optimiser that has already failed is left unchanged.

## Mathematical Contract

The score gate and `convergence_status()` answer different questions. The
score gate uses the scale-relative gradient above, cut at `1e-4`. The
status table still cuts the Newton step in SE units,
`max_i |(H^-1 g)_i| / SE_i`, at `1e-3`.

## Files Changed

- `R/drmTMB.R`: `drm_sd_prior_check_score()`.
- `R/check.R`: `drm_twin_relative_gradient_tolerance`.
- `tests/testthat/test-convergence-status-twin.R`: disagreement test.
- `tests/testthat/test-ranef-sd-priors.R` and
  `tests/testthat/test-two-ri-sd-priors.R`: synthetic optima now carry a
  finite `objective`, which the relative rule reads.
- `NEWS.md`, `docs/design/278-twin-convergence-status.md`, this report, and
  `docs/dev-log/check-log.d/2026-12-17-sd-prior-scale-relative-stationarity.md`.

## Checks Run

R 4.3.3. `pkgload::load_all()` compiled the package, then
`testthat::test_file()`:

- `tests/testthat/test-convergence-status-twin.R`: 13 passed, 0 failed, 0 skipped.
- `tests/testthat/test-ranef-sd-priors.R`: 7 passed, 0 failed, 0 skipped.
- `tests/testthat/test-two-ri-sd-priors.R`: 9 passed, 0 failed, 1 skipped.
  The skip is the pre-existing live Julia bridge test
  (`DRM_TWO_RI_LIVE` unset).

Full `devtools::test()`, `devtools::check()`, and `pkgdown::check_pkgdown()`
were not run.

## Tests Of The Tests

The new test states both disagreements. `max|g| = 1e-5` with
`|objective| = 100` has `max|g| > 1e-6` and relative gradient `1e-7`, and
the test requires convergence code 0. `max|g| = 1e-6` with `|theta| = 200`
and `|objective| = 1` has relative gradient `2e-4`, and the test requires
code 1. The old absolute predicate cannot pass both assertions. The test
also requires code 0 when the relative gradient equals `1e-4`, and code 1
for an empty score, a non-finite score, a missing objective, and
`log_sd_mu = -400`.

## Consistency Audit

```sh
rg "max\\(abs\\(gradient\\)\\) > 1e-6|max\\(abs\\(grad\\)\\) > grad_tol" R
rg "drm_twin_relative_gradient_tolerance|max\\|g\\| > 1e-6" R tests NEWS.md docs/design/278-twin-convergence-status.md
rg "meta_gaussian|tau ~|rho ~" README.md NEWS.md docs/design/01-formula-grammar.md
```

The first search hits `drm_restart_false_convergence()` only
(`grad_tol = 1e-6`). That restart gate is unchanged; its NEWS entry says
the exact gradient must be at most `1e-6`. No formula-grammar term drifted.
`README.md`, `docs/dev-log/internal-roadmap.md`,
`docs/dev-log/known-limitations.md`, `docs/design/01-formula-grammar.md`,
`vignettes/formula-grammar.Rmd`, and `_pkgdown.yml` do not describe the
SD-prior score cutoff, so they were left unchanged.

## GitHub Issue Maintenance

Issue #2067 was read. Its text is the Julia-bridge boundary label
(W14D-04-F2) and the overlapping sigma priors (W14D-01-F4). This change
does not implement those findings. The draft PR references #2067 because
that is the required reference, and it does not close the issue. No issue
comment was posted.

## What Did Not Go Smoothly

`graft` and R were not on the image. R 4.3.3, TMB, and testthat were
installed locally to run the targeted files. `testthat` needed `libuv`.

## Team Learning

The absolute `1e-6` cutoff lived only inside `drm_sd_prior_check_score()`,
with no named constant, so it could drift from
`drm_convergence_relative_gradient()`. The cut is now
`drm_twin_relative_gradient_tolerance`, next to that function, and the twin
test locks the value at `1e-4`.

## Known Limitations

`drm_restart_false_convergence()` still uses absolute `max|gradient| <= 1e-6`.
`drm_qgt2_staged_fit_metrics()` still labels `fixed_gradient_status` from
absolute `max|g| <= 1e-4` (`R/drmTMB.R`, the `gradient_tolerance <- 1e-4`
diagnostic). Neither sets the SD-prior convergence code.
`convergence_status()` still uses the Newton step at `1e-3`.

## Next Actions

Keep this PR draft. D14 and D21 should use this same `1e-4` scale-relative
cut. A decision is still required before the nlminb false-convergence
restart moves off its absolute `1e-6` gate.
