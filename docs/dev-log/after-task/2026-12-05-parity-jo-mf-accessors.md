# After-task: cross-family bridge accessors pinned to DRModels.jl `mf_*`

## Task goal

Readers: the parity-scorecard owner and drmTMB bridge maintainers. The
DRModels.jl scorecard (#1689) lists `jo_mf_accessors`,
`bx_xfam_gaussian_poisson` and `bx_xfam_gaussian_nbinom2` as MISSING_IN_R
because drmTMB has no native cross-family comparator. Its cross-family route is
the R-to-Julia bridge. This task pins the bridge's R accessors to the Julia
`mf_*` accessors on the scorecard data and writes down the label map.

## Files created

- `tools/drmjl-parity/make-reference-jo-mf-accessors.jl`: Julia generator.
- `tests/testthat/fixtures/drmjl-parity/data-jo-mf-accessors.csv`: 300 rows of `y, x, f, ypo, ynb`, copied as text from scorecard `main.csv`.
- `tests/testthat/fixtures/drmjl-parity/reference-jo-mf-accessors.csv`: Julia values.
- `tests/testthat/fixtures/drmjl-parity/PROVENANCE-jo-mf-accessors`: commit, Julia version, data source.
- `tests/testthat/test-parity-jo-mf-accessors-1205.R`: live test.
- `docs/dev-log/check-log.d/2026-12-05-parity-jo-mf-accessors.md`, `news/parity-jo-mf-accessors-1205.md`.

No file in `R/`, `NAMESPACE`, `man/`, existing tests or existing fixtures changed.

## Label map

| Julia `mf_coef` term | drmTMB accessor |
| --- | --- |
| `b1[1..3]` (`(Intercept)`, `x`, `f: b`) | `coef(fit)$mu1` (`(Intercept)`, `x`, `fb`) |
| `b2[1..3]` | `coef(fit)$mu2` |
| `bsig1[1]` | `coef(fit, dpar = "sigma1")` (log sigma) |
| `bsig2[1]` (NB2 only) | `coef(fit, dpar = "sigma2")` (log sigma; NB2 size = 1/sigma^2) |
| `lambda1`, `lambda2` | `fit$loadings` (no S3 extractor) |
| `rho` | `rho_latent(fit)` |

`mf_aic` matches `AIC(fit)` and `mf_bic(fit; nobs = 300)` matches `BIC(fit)`.
Both use the same parameter count, which equals `attr(logLik(fit), "df")`.
`mf_fitted` matches `fitted(fit)`. Both sides evaluate g^-1(X beta) at latent u = 0.

## Checks

Exact commands and counts are in the check-log shard. Bridge and Julia agree
exactly (difference 0) on every coefficient, loading, rho, logLik, AIC and
BIC. Fitted values differ by at most 1.7e-16 relative.

## Tests of the tests

The test reads the Julia design-column names from the fixture and asserts the
`f: b` to `fb` mapping, so a reordered design fails on the names. It does not
fail only on the values. With no engine path, or on the CRAN lane, both tests
skip.

## What did not go smoothly

- `is_converged()` returns FALSE for every cross-family fit on main (open
  #1688). The test therefore pins the engine flag `fit$opt$convergence == 0`,
  and the PR records the gap as a DECISIONS proposal.
- In this VM, JuliaCall's dependency installer segfaulted under R's default
  `LD_LIBRARY_PATH`. Setting `R_LD_LIBRARY_PATH=/usr/lib/R/lib` worked around it.
- Rerunning `gen_data.R` on Linux R 4.6.2 reproduced the main.csv cells, apart
  from 15th-digit formatting differences (at most 1e-14) against the copy in
  draft PR #2022. Each fixture carries its own data file, so this only matters
  for cross-fixture comparisons.

## Design docs, pkgdown, issues

No design-doc or pkgdown change: grammar, likelihood and public API are
unchanged. No issue opened or commented.

## Known limitations and next actions

The pin covers point estimates only. The bridge returns no vcov, so standard
errors are out of scope. After #1688 merges, a follow-up can add
`expect_true(is_converged(fit))` to this test.
