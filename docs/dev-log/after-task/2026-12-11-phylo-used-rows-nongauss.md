# After Task: Non-Gaussian phylo() species check on rows the fit uses

Reader: the next reviewer of the draft stacked on PR #2017, and an applied user fitting `phylo()` for a count, positive continuous, proportion, binomial, ordinal, or bivariate Gaussian response when some rows are incomplete.

## Goal

Give the non-Gaussian builders that already fit `phylo()` the same observed-species rule PR #2017 added for Gaussian models. A named species that is not a tree tip, and that appears only on a row dropped because the response is missing, must still error with `Missing tip label`. A named non-tip that appears only on a row dropped because a predictor is missing must not abort.

## Implemented

`drm_validate_phylo_observed_species()` checks labels on `keep`, plus non-missing labels on rows dropped only because a named response column is `NA`. `response` may name one column or several. An ordered factor, which is the cumulative logit outcome, is checked the same way as a numeric response. A single numeric column behaves as it did for the Gaussian builder.

The call sits after `keep` and before `data_model <- data[keep, , drop = FALSE]` in the student `nu` builder, and in the lognormal, gamma, tweedie, beta, zero-one-beta, binomial, cumulative logit, Poisson, NB2, and bivariate Gaussian builders. Binomial passes every name in the response expression, so `cbind()` columns count. Bivariate Gaussian passes both location responses and `phylo_mu_terms$term`. Zero-one-beta walks `mu`, `sigma`, `zoi`, and `coi`. NB2 walks `mu` and `sigma`. Null terms return immediately. `phylo_interaction` terms are not passed, which is the same choice the Gaussian builder already makes.

No likelihood term changed. Location, scale (`sigma`), shape (`nu`), and residual correlation `rho12` are the same parameters as before. The check is a data-alignment rule: those labels must be `tree$tip.label`.

## Files Changed

- `R/phylo-utils.R`
- `R/drmTMB.R`
- `tests/testthat/test-parity-1210-phylo-used-rows-nongauss.R`
- `inst/extdata/env-skip-census.tsv`
- this note and `docs/dev-log/check-log.d/2026-12-11-phylo-used-rows-nongauss.md`

## Checks Run

R 4.3.3, drmTMB 0.9.0, TMB 1.9.27, ape 5.8.1, testthat 3.3.2, Matrix 1.6-5. Threads: `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1)` after `pkgload::load_all()`. Parent commit `65f82871ec8c91d6fe66d616a8625eb64aa759fb`.

The new file failed on that parent (five class tests, each missing the response-`NA` error) and passed after the call sites. The phylo filter plus `test-nongaussian-structured-boundary.R` reported 3087 passed, 1 failed, 2 warnings, 23 skipped, 2 errors. Details, including the parent reproduction of the REML convergence failure and the numDeriv rerun, are in the check-log fragment. `test-env-skip-census.R` passed after the census row was added.

## Tests Of The Tests

Each new test uses the four-tip Newick tree from `test-fix-1992-phylo-unknown-species.R` and a species `sp_extra` on one extra row. The first call sets that row's response to `NA` and expects `rlang_error` text `Missing tip label` and `sp_extra`. The second call leaves the response finite, sets the predictor `x` to `NA` on that row, and expects a `drmTMB` fit with `nobs` equal to `nrow(d) - 1`. The bivariate missing-response case sets only `y2` to `NA`, so a check that looked at `y1` alone would still fail. Seeds are `202011` through `202015`. The #1992 file was not edited and passed inside the same run. On the parent sources the new error assertions failed, which is the intended test of the tests.

## Consistency Audit

```sh
rg 'For a Gaussian .phylo(). term' docs/dev-log/known-limitations.md docs/design/16-phylo-spatial-common-math.md
rg "before dropping missing|silently removed when their" NEWS.md README.md docs vignettes R tests
```

The first search still hits `docs/dev-log/known-limitations.md` line 729 and `docs/design/16-phylo-spatial-common-math.md` line 229. Both still say the observed-species rule is for a Gaussian `phylo()` term. That sentence remains true for Gaussian models and is now incomplete for the builders listed above. Those two files were not edited in this change. The second search hits only the 2026-12-03 notes, which quote the pattern. `NEWS.md`, `NAMESPACE`, `DESCRIPTION`, and `_pkgdown.yml` were not edited. No formula grammar or likelihood parameterization changed.

## What Did Not Go Smoothly

`TMB::openmp(1)` before `pkgload::load_all()` aborts with `There are no TMB models loaded`. The test file calls it at source time, which is safe once the package DLL is loaded, as `test_dir()` does.

`pkgload` and `testthat` first failed to install because `fs` needs `libuv`. `libuv1-dev` fixed that. `numDeriv` was absent, so two phylo oracle files errored until it was installed; they then passed.

`test-reml-phylo-location.R` line 172 returned `convergence` 1 on this machine. The same call fails on the parent sources. `skip_fragile_recovery()` skips that test when `CI` is set. It is not a species-check pin, so the expectation was left as written.

## Team Learning

The non-Gaussian builders do not share one data-prep function, so the helper call has to sit in each builder that extracts a `phylo()` term. A builder that rejects `phylo()` before `keep` has nothing to move.

## Design-Doc Updates

None. Design 16 still describes the Gaussian rule only. Updating it would have gone past the notes this change was asked to add.

## pkgdown

No user-facing page, vignette, or `_pkgdown.yml` change. The error text is the existing `Missing tip label` message.

## GitHub Issue Maintenance

Issue #2020 stays open. This change references it and does not comment on it, close it, or open another issue.

## Known Limitations

Skew-normal, beta-binomial, truncated NB2, `biv_lognormal()`, and `biv_student()` still have no after-mask species check, because those builders reject `phylo()` before the row mask. `phylo_interaction` terms are still not passed to the helper. `docs/dev-log/known-limitations.md` and `docs/design/16-phylo-spatial-common-math.md` still name only the Gaussian term.

## Next Actions

CI on the stacked branch should rerun the phylo tests. The fragile REML q2 test will skip there when `CI` is set.
