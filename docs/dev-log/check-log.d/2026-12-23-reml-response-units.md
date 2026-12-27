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

## Review round (same day): what the first version got wrong, and the repair

An independent check refused the first version (head `8b485a26b`). The
sections above describe that version; where they differ, this section holds.

1. A moved band narrowed the default band when `sd(y)` was above 100, and
   `sd(y)` is not the residual scale. With a strong predictor, unequal group
   variances or large known sampling variances a real small `sigma` was cut
   off and the fit read "converged" or "degenerate". Repair: the band is the
   union of the set band and the moved one (`drm_reml_clamp_band()`), for
   every model and for a user-set band. It is never narrower than before.
2. ML fits outside the rescaling reported mean-coefficient standard errors
   that were too large in small units and read "converged". Cause, verified
   by replacing the step by hand: the finite-difference Hessian step 0.001 is
   absolute. Repair: `drm_hessian_response_scale()` multiplies the step of
   identity-link location coefficients by `sd(y)` when `sd(y) < 0.1`.
3. Random-intercept SD 3e4 with residual SD 0.5 went from "converged" to
   "not_converged". Cause: the inner tolerance `1e-8 / sd(y)` (3e-13 there)
   could not be met. Repair: the tolerance comes from the curvature of the
   mean coefficients (4.3e-9 there, so the default is kept).
4. A bivariate fit with one constant response got no repair for the other.
   Repair: each response is treated on its own.
5. `se-origin` (`50d0a48b9`) was merged first. The boundary cut-off in
   `R/check.R` is untouched.

Evidence at the code of the repair (Totoro, single thread; `src/` unchanged):

| Check | before any change (`241dcbe11`) | first version (`8b485a26b`) | now |
|---|---|---|---|
| Checker's script, `sigma ~ f`, three groups with residual SDs 1e-3, 1, 1e4: sigma of the first group | converged, 0.000886667 | degenerate, 0.0015 | as before the change |
| same, `sigma ~ x` with `y = 1 + exp(10 x) e`: smallest sigma (log-likelihood) | 4.20e-5 (-165.2947) | 6.16e-4 (-182.73) | 4.20e-5 (-165.2947) |
| same, strong predictor: sigma coefficients (log-likelihood) | -0.654, 0.279 (-98.639) | -1.50, 0.617 (-99.07) | -0.654, 0.279 (-98.639) |
| same, ML `sigma ~ 1 + (1 | g)`: mean SE / k at k = 1, 1e-3, 1e-4 | 0.0434; 0.0738; 0.440 (not_converged) | same as before | 0.04337 at all three, converged |
| 78-fit grid: errors; silent wrong; worst relative error | 10; 11; 3.1e6 | 0; 0; 2.5e-8 | 0; 0; 1.3e-7 (72 converged, 6 boundary) |
| Checker's second script (strong slope to 1e7, small units, RE SD to 1e6, outlier, huge mean, sd(y) near 0.01 and 100; 41 fits) | 34 converged and right, 7 not | 2 worse (slope 1e7 degenerate, RE SD 1e5 not_converged) | none worse than before; 40 converged and right, the one left (RE SD 1e6) reads not_converged as before |

New grid against a dense restricted likelihood: residual SD / `sd(y)` in
1e-8, 1e-6, 1e-4, 1e-2, 1 by `sd(y)` in 1e-9, 1e-6, 1e-3, 1, 1e3, 1e6, 1e9,
for a homoscedastic random-intercept model and a `sigma ~ x` model (70 cells).

| 70 cells | before | first version | now |
|---|---|---|---|
| right | 31 | 48 | 54 |
| wrong and flagged (status or warning) | 30 | 15 | 10 |
| wrong with a `check_drm()` note only | 8 | 7 | 5 |
| wrong and silent | 1 | 0 | 1 |

No cell that was right before is wrong now. Every cell with a ratio of 1e-4
or more is right. What is left: the `sigma ~ x` model with a residual SD
below about `6e-6 * min(1, sd(y))`, where the lower arm of the band is active
and only `check_drm()` says so (the same before the change at `sd(y)` of 1
and 1e3); ratio 1e-8 at `sd(y) <= 1`, which reads "not_converged"; and one
silent cell, `sd(y) = 1e9` with ratio 1e-8 (log-likelihood 2.5e-4 short,
sigma 0.24% off), silent before as well, where eight of sixteen digits are
used up by the ratio.

Ordinary units (90 fits, 10 shapes, ML and REML, k = 0.02, 0.3, 1, 7, 50)
against `241dcbe11`: 80 bit-identical. The 10 that differ are ML fits at
k = 0.02 (`sd(y)` about 0.044, below 0.1, new Hessian step): coefficients and
log-likelihoods identical, standard errors changed by at most 1e-10 for 8 and
by 2.6e-4 and 1.6e-4 relative for the other two.

Tests: `test-reml-response-units.R` has 209 expectations, 0 failures now; 25
failures and 1 error on the first version (13 of them in "a large sd(y) does
not cut off a small residual sigma"). 137 related test files: 10412 passed,
9 skipped, 1 failed (`test-reml-phylo-location.R:172`, the same before any
change).

Claim boundary now: as above, plus the lower arm of the band for a residual
SD below about `6e-6 * min(1, sd(y))` under REML; ML fits outside the
rescaling at k near 1e-9 still read "not_converged". Not run: the full test
suite, `R CMD check`.

## Second review round: ML fits outside the rescaling, and the Hessian step

The second check (head `f06719522`) asked for a small fix. Where this section
differs from the ones above, this section holds.

1. The Hessian-step repair of the first round let ML fits outside the
   rescaling read "converged" at 1e-6 although the floor of the band distorted
   them (before any change they read "degenerate"). Repair: those fits get
   the same widened band as REML fits (`drm_reml_response_log_scale()` no
   longer asks for integrated mean coefficients; Gaussian, Student-t,
   skew-normal, bivariate Gaussian and Student-t). A fit made on `y / sd(y)`
   takes the band as set, as before.
2. The Hessian step followed `sd(y)` and jumped at 0.1. Repair: it follows
   the median fitted `sigma`, `m`, with the factor `m / 0.1` below 0.1.

Evidence (Totoro, single thread; `src/` unchanged):

| Check | before any change | `f06719522` | now |
|---|---|---|---|
| Checker's third script, part A: `sigma ~ 1 + (1 | g)` with and without `(1 | g)` in the mean, 5 seeds, ML, k = 1e-6 (10 fits) | 10 degenerate | 10 converged and wrong (sigma random-effect SD 0.84 against 0.38 for seed 5) | 9 converged and equal to k = 1; 1 not_converged |
| same, k = 1e-5 | 2 converged, 7 degenerate, 1 not_converged | 10 converged | 10 converged and equal to k = 1 |
| same, k = 1e-7 and 1e-9 (20 fits) | none converged | none converged | 3 converged and equal to k = 1, 17 not_converged |
| part B: `y = b z + q r`, mean SE / q for q = 0.1, 0.01, 0.001; b = 1 | 0.0647, 0.0651, 0.0902 | the same | 0.06471 at all three |
| `y = 0.11 (z + 0.001 r)`: intercept SE in units of the residual | 0.428 | 0.428 | 0.0647 |

ML fits outside the rescaling, `y -> k y`, against the k = 1 fit (10 shapes:
random effect on `sigma` with and without a mean random intercept, `meta_V()`
with a random intercept and with `sigma ~ z`, `sd()` formula, bivariate with a
shared random intercept, bivariate fixed effects, bivariate with mixed units,
`phylo()`, skew-normal; k = 1e-9, 1e-7, 1e-6, 1e-5, 1e-4, 1e-3, 1e3, 1e4,
1e6, 1e9; 100 fits):

| 100 fits | before any change | `f06719522` | now |
|---|---|---|---|
| right (mean and sigma fitted values, log-likelihood, mean SEs) | 41 | 49 | 60 |
| wrong, reads "converged", no warning, no flag | 2 | 0 | 0 |
| wrong, `check_drm()` note only | 1 | 1 | 0 |
| wrong, reads "converged" with a warning | 3 | 4 | 0 |
| wrong, another status | 53 | 46 | 40 |

No fit that was right before any change is not right now. The k = 1 fits are
identical to those before any change. The 40 left are at k of 1e-7 or less
and 1e4 or more (optimizer failure in raw units, all with a status other than
"converged"). Student-t shapes outside the rescaling that the package accepts
were not found (`sigma` random effects, `meta_V()` and `biv_student()` as
tried were refused), so the Student-t side of the widening has unit tests
only.

ML ratio grid against a dense ML likelihood (known sampling variances, so
outside the rescaling; same 70 cells as the REML grid): right 25 before, 25
at `f06719522`, 31 now; wrong with a note only 1, 3, 0; every other wrong
cell has a warning or a status other than "converged". The 25 cells right
before are right now, and their mean SEs changed by at most 1.2e-7 relative.

REML: the 70-cell grid and the 78-fit grid give the same counts as at
`f06719522` (54 right; 0 errors, 72 converged, 6 boundary, worst 1.3e-7).
Of 108 extreme-unit fits (10 shapes, ML and REML, k = 1e-9 to 1e9), the 72
REML fits and ML fits made on `y / sd(y)` are identical to `f06719522`; the
36 that differ are the ML fits outside the rescaling.

Ordinary units (90 fits) against `241dcbe11`: 80 bit-identical. The 10 that
differ are the ML fits at k = 0.02 (fitted sigma below 0.1): coefficients and
log-likelihoods identical; SEs changed by at most 1e-11 for 8, and by 2.6e-4
(random effect on `sigma`) and 1.5e-4 (Student-t) for the other two. Against
the k = 1 fit those two are now off by 7.8e-6 and 4.8e-6; before they were off
by 2.6e-4 and 1.6e-4, so the change is the correction.

Tests: `test-reml-response-units.R` has 242 expectations, 0 failures now; 22
failures at `f06719522` (11 in "ML fits outside the rescaling do not meet the
floor in small units", 6 in "ML standard errors follow the residual scale
under a strong predictor", the rest in the unit tests of the two helpers).
137 related test files: 10445 passed, 9 skipped, 1 failed
(`test-reml-phylo-location.R:172`, the same before any change). Not run: the
full test suite, `R CMD check`.

## Third review round: the scale behind the Hessian step

The third check (head `65dc42ac3`) asked for one change. The step factor is
`m / 0.1` with `m = 1 / sqrt(mean(1 / sigma_i^2))` over the rows, a known
sampling variance added to `sigma_i^2`, and no longer the median fitted
`sigma`. Where the section above says "median", this holds.

| Check | `65dc42ac3` | now |
|---|---|---|
| Checker's fifth script, `sigma ~ z + (1 | g)` with a `sigma` slope of 4, 4 seeds: intercept SE against weighted least squares at the fitted sigma | 1.05e-6 against 1.64e-7 (seed 1); 3 to 6 times too large in all four, "converged" | within 1% in all four (1.646e-7 against 1.636e-7); slopes within 2% |
| same script, all 16 fits: SE against a Hessian with a step five times shorter | not equal | equal to three digits or more |
| Checker's first to third scripts | reference | unchanged, apart from SEs in the fifth digit (0.04337173 to 0.04337308) |

Step length (41 ML fits with known sampling variances, n = 200, 5000 and
40000, log-likelihood up to 5e5, k = 1 to 1e-6, among them a `sigma` near
zero beside ordinary known variances and a tenth of the rows with a known
variance 1e-8 times the rest): a step five times shorter or longer changes a
mean SE by at most 8.5e-7 relative, so rounding does not take over. With a
tiny `sigma` and ordinary known variances the factor follows the known
variances (0.048 at k = 0.01), not `sigma`. For `sigma ~ z + (1 | g)`
(n = 320 and 6400) a step five times shorter changes the SE by at most 5e-4
and one five times longer by at most 1.3%: there the step is as long as it
should be, not shorter than needed.

Grids: REML 70 cells 54 right, 78 fits 0 errors, 72 converged, 6 boundary,
worst 1.3e-7 (as before). ML unit grid, 100 fits: 60 right, none wrong and
"converged"; all 110 fits have the same estimates and status as at
`65dc42ac3`. ML ratio grid: 31 right; the 25 right before any change differ
in SE by at most 1.5e-7. Ordinary units, 90 fits against `241dcbe11`: 80
bit-identical; the 10 at k = 0.02 differ in SE only, by at most 5e-14 for 8
and by 2.6e-4 and 1.5e-4 for the two named above (against `65dc42ac3`: 1.3e-6
and 8e-7).

The phylogenetic fit with a predictor of standard deviation 100 at k = 1e-6
(right and "converged" before any change, "not_converged" and wrong now):
`nlminb` stops with "false convergence (8)" after 11 iterations with both log
standard deviations still at their start values and a gradient of 4e5 in the
slope, whose value is 1e-8. The slope and intercept are outer parameters in
raw units beside log standard deviations of order 10. Before, the start was
far away in the log standard deviations (floor 1e-4) and the optimizer got
through; the start is now close and the first step is lost. This is the
optimizer-scaling limit already listed, not the band. Not changed.

Tests: `test-reml-response-units.R` has 247 expectations, 0 failures now; 4
failures at `65dc42ac3` (1 in "ML standard errors hold when sigma varies over
orders of magnitude", 3 in the unit tests of the helper). 137 related test
files: 10450 passed, 9 skipped, 1 failed (`test-reml-phylo-location.R:172`,
the same before any change). Not run: the full test suite, `R CMD check`.
