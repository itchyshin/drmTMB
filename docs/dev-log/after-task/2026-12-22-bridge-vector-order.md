# Bridge vector order for two-response fits (22 December 2026)

Scope: `engine = "julia"`, `biv_gaussian()`, `biv_lognormal()`, `biv_student()`.

Problem: `fitted()` and `residuals()` returned `mu1, mu2` on Julia 1.13.5 but
`mu2, mu1` on 1.10.14. The values come from a Julia Dict, whose key order
depends on the Julia version.

Accessors checked in `R/julia-bridge.R`: the bridge decodes four result fields
through `drm_julia_plain()` (`fitted`, `residuals`, `sigma`, `corpairs`).
Measured on both versions before the fix:

| Field | Julia 1.10.14 | Julia 1.13.5 |
| --- | --- | --- |
| `fitted()`, `residuals()` | `mu2, mu1` | `mu1, mu2` |
| `sigma()`, Gaussian and lognormal | `sigma1, rho12, sigma2` | `sigma1, rho12, sigma2` |
| `sigma()`, Student-t | `sigma1, nu, rho12, sigma2` | `nu, sigma1, rho12, sigma2` |
| `corpairs` slot | numeric vector | numeric vector |

`sigma()` was out of the documented order on both versions, so it is fixed too.
The `corpairs` slot is a plain vector and has no order to fix.

Fix: one helper, `drm_julia_canonical_name_order()`, used inside
`drm_julia_plain()`. In a two-response result (one with `mu1`, `mu2`, `sigma1`
or `sigma2` among its names) the names come out as
`mu1, mu2, sigma1, sigma2, nu, rho12`, and any other names keep their arrival
order after those. A list with none of those names, such as the `sigma`, `nu`
and `zi` of a one-response fit, is left in the order it arrived in (see the
23 December correction below). Values are not changed.

Tests:

* `tests/testthat/test-julia-bridge-vector-order.R` needs no Julia. Before the
  fix 8 expectations failed; after, 0 (33 expectations, both Julia versions
  used only to host R).
* `tests/testthat/test-julia-biv-partial-pairs.R` (live Julia) now checks the
  order of the raw residuals, `fitted()` and `sigma()`. Before the fix: 6
  expectations failed on Julia 1.10.14 and 2 on 1.13.5. After: 0 on both.
* Also run after the fix on both versions, 0 failures: `test-julia-bridge.R`,
  `test-julia-family-biv_lognormal.R`, `test-julia-family-biv_student.R`,
  `test-julia-reml-biv-residual.R`.

Guide: `vignettes/julia-engine.Rmd` no longer says the order differs between
Julia versions. NEWS has one entry.

Not touched: `R/drmTMB.R`, `R/methods.R`, `src/drmTMB.cpp`.
Not run: the full test suite; the pkgdown build.

## Re-check after merging main 508e262b0 (23 December 2026)

`origin/main` (508e262b0) was merged into this branch with no conflicts. Main
had changed `NEWS.md`, `R/julia-bridge.R` and `vignettes/julia-engine.Rmd`. After
the merge I read all three. Main's new bridge code (the `fit_failed` field, the
unlabelled animal slope, `simulate()` on Julia fits) returns no two-response
vector and reads none by position, so nothing needed changing, and the NEWS
entry and vignette sentence still state the facts. A search of `R/` found no
other place that reads `fitted`, `residuals` or `sigma` of a bridge fit by
position.

Setup: the merged package and main were each installed on Totoro and tested
against DRModels.jl main 8472870e5 on Julia 1.10.14 and 1.13.5, each with its
own Julia depot. "Normally" means `NOT_CRAN=true`, `DRMTMB_JULIA_TESTS=true`
and `DRM_JL_PATH`. "Live switches" adds `DRM_PRIOR_V2_LIVE`,
`DRM_FIXED_PRIOR_V2_LIVE`, `DRM_PRIOR_V2_ORACLE_PATH`, `DRM_TABLE_PRIOR_LIVE`,
`DRMTMB_JULIA_BRIDGE_V4` and `_V5` with their source SHAs, and `julia` on `PATH`.
All 218 test files whose names match `julia` or `bridge` were run (217 on main,
which has no vector-order test).

* Order against native drmTMB, by name and by value, for `fitted`, `residuals`,
  `sigma`, `rho12`, `predict` (all five `dpar`) and `simulate`, three families,
  complete data and data with some `y1` or `y2` missing: the merged package
  passes 128 of 128 checks on both Julia versions. Main passes 110 of 128 on
  1.10.14 (`fitted` and `residuals` come out `mu2, mu1`; `sigma` is out of
  order) and 122 of 128 on 1.13.5 (`sigma` only). On main every check by value
  passes, because they go by name.
* Julia test files, merged package against main: the same files fail with the
  same counts on both, on both Julia versions, normally and with the switches
  (55 failed expectations on 1.10.14 and 54 on 1.13.5; 16 errors normally and
  17 with the switches). They are on main too. The messages I read mostly show
  DRModels.jl 8472870e5 refusing, or not converging, where the tests expect
  otherwise; I did not investigate them further. The merged package adds no failure. With the switches, 4
  tests are still skipped by their own code and no switch controls them
  (`test-cov-1125x8-julia-joint-methods.R`, 2 in `test-julia-fe-only-fence.R`,
  `test-julia-registry-vs-comparison.R`).
* This branch's new tests run against main's code: `test-julia-bridge-vector-order.R`
  fails 8 expectations; `test-julia-biv-partial-pairs.R` fails 6 on Julia
  1.10.14 and 2 on 1.13.5. With one deliberately wrong expected value in a copy,
  each fails on the merged package (1 expectation in the first file, 2 in the
  second, on both Julia versions).
* `devtools::document()` with roxygen2 8.0.0 (the version in `DESCRIPTION`)
  rewrites 5 `.Rd` files, the same 5 on main, so they are not from this change
  and are not committed here.
* `tools/ci-receipt-staleness.sh` fails with the same 18 lines on main and on
  this branch (`R/julia-bridge.R` was already stale against the receipt on
  main). Renewing that receipt needs the live runner and is not part of this
  change.

## Correction: one-response fits (23 December 2026)

A reviewer found that the first version of the helper also reordered
one-response fits. It ranked `nu` before any name outside its list, so
`sigma(fit)` on a one-response Student-t Julia fit gave `nu, sigma` where main
gave `sigma, nu` (on Julia 1.10.14; `nu, sigma` on 1.13.5). The comment above
the helper also said unlisted names stay after the listed ones, which was wrong
for that case.

Fix: the fixed order now applies only when a response-numbered name (`mu1`,
`mu2`, `sigma1` or `sigma2`) is present. Everything else keeps its arrival
order, as on main. Callers: `drm_julia_plain()` decodes `fitted`, `residuals`,
`sigma` and `corpairs`; `corpairs` is a plain numeric vector and is untouched.
No other code calls the helper. New test: "one-response vectors keep the order
they arrive in" in `tests/testthat/test-julia-bridge-vector-order.R`; it failed
(3 failures) before the fix and passes after. NEWS and the vignette already
limit the change to two-response fits and needed no edit.
