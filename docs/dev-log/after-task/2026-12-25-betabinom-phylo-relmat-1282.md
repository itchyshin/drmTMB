# After Task: beta-binomial phylo/relmat q1 intercepts (#1282)

## Goal

Admit one unlabelled q1 `phylo()` or `relmat()` intercept on `beta_binomial()` `mu`, matching the DRM.jl BetaBinomial phylo cell and the existing drmTMB structured plumbing already used by beta-binomial `animal()`.

## Implemented

`drm_build_beta_binomial_spec()` now extracts `phylo()` and `relmat()` before the phase-1 structured-marker gate. The family validator admits only an unlabelled intercept-only term, one provider at a time, and refuses combination with ordinary `mu` random effects. The C++ `model_type == 14` field and `make_tmb_data()` phylo block were already wired for animal intercepts, so the R extractor was the missing gate. The TMB report now also emits `sd_phylo`, matching the other structured families.

## Mathematical Contract

The structured contribution is the same q1 Gaussian field already used by beta-binomial `animal()`:

```text
logit(mu_i) = X_mu[i, ] beta_mu + sd_struct * u[g(i)]
u ~ N(0, Q^{-1})
```

`Q` comes from the phylogenetic tree or the supplied relatedness matrix. Public `sigma` remains extra-binomial variation.

## Files Changed

- `R/drmTMB.R`
- `R/family.R`
- `src/drmTMB.cpp`
- `man/beta_binomial.Rd`
- `tests/testthat/test-betabinom-phylo-relmat-1282.R`
- `tests/testthat/test-beta-binomial-structured-refusal.R`
- `docs/design/01-formula-grammar.md`
- `docs/design/02-family-registry.md`
- `docs/design/03-likelihoods.md`
- `docs/dev-log/known-limitations.md`
- `vignettes/formula-grammar.Rmd`
- `vignettes/proportion-beta-binomial.Rmd`
- `docs/dev-log/check-log.d/2026-12-25-betabinom-phylo-relmat-1282.md`
- this report

## Checks Run

Reproduction on `origin/main` (`99bb72f65`): both `phylo(1 | sp, tree = tree)` and `relmat(1 | sp, K = K)` aborted with `Structured-effect syntax is planned, not implemented` and named drmTMB issue 1282.

After the change, the same intercept formulas fit. Targeted tests used `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, and `TMB::openmp(1)`:

- `test-betabinom-phylo-relmat-1282.R`: 33 pass
- `test-beta-binomial-structured-refusal.R`: 7 pass
- remaining `test-beta-binomial*.R` plus missing-predictor beta-binomial files, `test-binomial-phylo.R`, and `test-beta-relmat.R`: all pass
- total: 296 pass, 0 fail, 0 skip, 0 error

## Tests Of The Tests

The new tests failed on `origin/main` because the intercept formulas aborted. Fence tests still refuse slopes, ordinary random effects, and two providers at once. A plain beta-binomial fit keeps `has_phylo_mu = FALSE`.

## Consistency Audit

Status inventory patterns:

```sh
rg -n "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]|meta_known_V\\(V = V\\).*(current|preferred|stable|default)" .
rg -n "beta-binomial phylo|phylo\\(\\) and relmat\\(\\) are deferred|other structured effects remain open" README.md docs/dev-log/internal-roadmap.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md vignettes/formula-grammar.Rmd R/family.R man/beta_binomial.Rd
```

`NEWS.md` was left unchanged by task rule. The generated capability ledger still under-claims several already-fitted structured routes, including binomial phylo; it was not regenerated in this slice.

## GitHub Issue Maintenance

This work refs #1282. The issue stays open until a maintainer decides the draft PR is ready. No issue comment was posted.

## What Did Not Go Smoothly

The original refusal fixture used `ape::rtree()`, which is not ultrametric. That was invisible while the phase-1 gate fired first. After admission, the fixture had to switch to `ape::rcoal()`. The animal C++ block reported `log_sd_phylo` but not `sd_phylo`, so the first new tests had to read `sdpars` until the report was added.

## Team Learning

When a family already has one structured provider, check whether later providers are blocked only by extraction. A refusal pin that never reaches tree validation can hide an ultrametric requirement.

## Known Limitations

This slice is point-fit only. Structured slopes, labels, q2/q4 fields, spatial terms, simultaneous providers, ordinary-plus-structured combinations, phylogenetic or relmat direct-SD formulas, Julia bridge parity, intervals, and coverage remain deferred.

## Next Actions

Keep the draft PR unmerged until review. A later slice can add phylo/relmat direct-SD formulas if recovery evidence is collected.
