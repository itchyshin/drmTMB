# 2026-12-23: REML fits and the units of the response (refs #1751)

## Goal

For `y -> k y`, a Gaussian REML fit must transform exactly for `k` from 1e-9
to 1e9, or say that it is not to be trusted.

## Cause

1. `logsigma_clamp` (`R/control.R`, default `c(-12, 12)`; applied in
   `src/drmTMB.cpp`, Gaussian branch) is an absolute band on `log(sigma)`. The
   response rescaling that guards ML fits returned early for REML
   (`drm_rescale_plan()`, `R/rescale-response.R`). No reason was recorded: the
   commit, the design note and the test call REML one of the shapes left for
   later ("first slice").
2. TMB's inner Newton solve stops at an absolute gradient of 1e-8. Under REML
   the mean coefficients are in that solve, with a gradient proportional to
   `1 / k`.
3. Gaussian start builders floored every SD at 1e-4.

## Change

`drm_reml_response_log_scale()`, `drm_reml_clamp_band()`,
`drm_reml_inner_tolerance()` in `R/rescale-response.R`, called from
`drm_fit_spec()` in `R/drmTMB.R`; `drm_start_sd_floor()` in `R/drmTMB.R`.
`src/` is unchanged. See `docs/design/03-likelihoods.md`.

## Evidence (Totoro, R 4.x, single thread, compiled objects reused)

Thirteen REML shapes, each at k = 1e-9, 1e-6, 1e-3, 1e3, 1e6, 1e9 against
k = 1 (random intercept; random slope with `sigma ~ z`; weights; offset;
`meta_V()` with and without a random intercept; random effect on `sigma`;
user band `c(-8, 9)`; bivariate with equal units, mixed units and fixed
effects only; `phylo()`; `sd_phylo() ~ x`).

| 78 fits | before | after |
|---|---|---|
| stopped with an error | 10 | 0 |
| `convergence_status()` | 49 converged, 9 not_converged, 7 boundary, 3 degenerate | 72 converged, 6 boundary |
| read "converged", no warning, no `check_drm()` flag, yet more than 0.1% off in a mean coefficient, `sigma()` or a standard error | 11 | 0 |
| largest relative error among all fits that returned | 3.1e6 | 2.5e-8 |
| log-likelihood multiplier `(ll_1 - ll_k) / log(k)` | 127 to 1.7e6 | `sum(w) - p` exactly: 198, 269.563 with weights, 396 bivariate, 178 phylogenetic (n = 180) |

The 6 "boundary" fits after the change are the bivariate and `sd_phylo()`
fits at k = 1e-9 and 1e-6; their estimates are right (see claim boundary).

The example of the report (k = 1e-9): slope SE 370 times too large and
`sigma()` 382 times too large before; both equal to the k = 1 fit times k to
1e-11 after.

Ordinary units: 10 shapes, ML and REML, k = 0.02, 0.3, 1, 7, 50 (90 fits);
89 are bit-identical to the build before the change. The one that differs has
`sd(y)` above 100 (`sigma` random effect, k = 50): coefficients 5.6e-9
relative, log-likelihood 1.6e-12.

Tests: `tests/testthat/test-reml-response-units.R`, 169 expectations, 0
failures after; 100 failures and 3 errors on the build before. 137 related
test files: 10369 passed, 9 skipped, 1 failed
(`test-reml-phylo-location.R:172`, which fails the same way before the
change).

## Claim boundary

Covered: Gaussian and bivariate Gaussian REML. Not covered: ML fits outside
the first rescaling slice (known V, structured terms, `sd()` formulas, random
effects on `sigma`, bivariate) still fail at k = 1e-9 and read
"not_converged"; `convergence_status()` can read "boundary" for bivariate and
`sd_phylo()` REML fits in small units with correct estimates (absolute
random-effect SD cut-off in `R/check.R`); `confint()` can label a
random-effect SD row `wald_at_boundary` in small units (absolute cut-off in
`R/profile.R`), with correct limits; binomial REML; the Julia engine.
`R/drmTMB.R` and `R/control.R` changed, so the certificate must be renewed.
