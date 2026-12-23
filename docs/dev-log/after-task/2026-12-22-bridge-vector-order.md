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
`drm_julia_plain()`. Names come out as `mu1, mu2, sigma1, sigma2, nu, rho12`;
any other names keep their arrival order after those. Values are not changed.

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
