# Non-Gaussian phylo() species check uses the rows the fit uses

## Claim

Issue #2020. PR #2017 checks phylogenetic species labels after the Gaussian row mask. The other builders that already fit `phylo()` still met `validate_phylo_species()` only on rows that had already survived `complete.cases()`, so a named non-tip such as `sp_extra` with a missing response fitted with no `Missing tip label` error.

## Change

`drm_validate_phylo_observed_species()` now accepts one response column or several, including an ordered factor. A row is a hidden response row when any named response column is `NA` and the row is outside `keep`. A single numeric response, which is the Gaussian case, is unchanged.

The helper is called after `keep` is known, and before `data_model` is subset, in the student (`nu`), lognormal, gamma, tweedie, beta, zero-one-beta, binomial, cumulative logit, Poisson, NB2, and bivariate Gaussian builders. Binomial passes `all.vars()` of the response expression so both columns of `cbind()` are eligible. Bivariate Gaussian passes `c(mu1, mu2)`. Zero-one-beta and NB2 loop over the phylo terms those builders already extract. `phylo_interaction` terms are not passed, matching the Gaussian builder.

These builders reject `phylo()` before any row mask, so there is no species check to move: skew-normal, beta-binomial, truncated NB2, `biv_lognormal()`, and `biv_student()`.

No existing expectation, tolerance, default, or the model-15 fingerprint was edited.

## Checks

Parent `65f82871ec8c91d6fe66d616a8625eb64aa759fb`. R 4.3.3, drmTMB 0.9.0, TMB 1.9.27, ape 5.8.1, testthat 3.3.2, Matrix 1.6-5, numDeriv 2016.8-1.1. `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1)` after `pkgload::load_all()`. Julia was not used.

On the parent sources, `tests/testthat/test-parity-1210-phylo-used-rows-nongauss.R` failed all five class tests. `expect_error(..., class = "rlang_error")` did not fire for a response-`NA` `sp_extra` under Poisson, Gamma, beta, binomial, and bivariate Gaussian. Cumulative logit shares the binomial test, so that assertion was not reached on the parent. After the call sites, the same file passed (5 tests, 0 failed), including both the binomial and cumulative logit calls.

```sh
Rscript -e 'pkgload::load_all("."); TMB::openmp(1); testthat::test_dir("tests/testthat", filter = "phylo|nongaussian-structured-boundary", reporter = "summary")'
```

3087 passed, 1 failed, 2 warnings, 23 skipped, 2 errors. The new file and `test-fix-1992-phylo-unknown-species.R` are in the passed set. The two errors were `numDeriv` not installed (`test-phylo-fixed-priors.R`, `test-phylo-temporal-ou-dense-oracle.R`). After installing numDeriv, both files passed. The fixed-prior file still matched its frozen objective values, so the Gaussian likelihood was not moved. The two warnings are the existing `sd_phylo1()` / `sd_phylo2()` deprecation notes in `test-phylo-gaussian.R`.

The one failure is `test-reml-phylo-location.R:172`, `fit$opt$convergence` 1 against 0, in the fragile q2 REML test. The same failure reproduces on the parent sources. It is a convergence code, not a species-check expectation, and it was not edited.

`Rscript tools/write-env-skip-census.R` added one row: `test-parity-1210-phylo-used-rows-nongauss.R`, `suggests-package`, `environment`, `runs`, 5. `test-env-skip-census.R` then passed.

Stale-wording search: `rg 'For a Gaussian .phylo(). term' docs/dev-log/known-limitations.md docs/design/16-phylo-spatial-common-math.md` still hits known-limitations.md line 729 and design 16 line 229. Those files were left unchanged. The Gaussian sentence is still true and is now incomplete for the builders listed above. `rg "before dropping missing|silently removed when their" NEWS.md README.md docs vignettes R tests` hits only the 2026-12-03 check log and after-task, which quote the search.

No scorecard row. This change does not compare coefficients or log-likelihoods with DRModels.jl.
