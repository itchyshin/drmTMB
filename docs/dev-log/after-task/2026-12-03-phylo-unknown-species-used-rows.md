# After Task: Phylogenetic species check on rows the fit uses

Reader: the next person reviewing PR #2017, and an applied user who has a species that is not on the tree.

## Goal

Stop the #1992 species check from aborting Gaussian `phylo()` fits when the unknown or missing label is not on a row the fit uses, without weakening the existing missing-response error.

## Implemented

`drm_build_gaussian_ls_spec()` calls `drm_validate_phylo_observed_species()` after `keep` is known. Rows in `keep` are checked. When missing responses are dropped, a non-missing species label on a response-`NA` row is checked as well, so `sp_extra` with `y = NA` still errors with `Missing tip label`. A missing species label does not. A named species that appears only on a row dropped because a predictor is `NA` does not. `subset()` before `drmTMB()`, including an unused factor level left on `species`, does not.

## Mathematical Contract

No likelihood term changed. The check is a data-alignment rule: observed species are non-missing labels on rows that enter the Gaussian fit, plus non-missing labels on rows removed only because the response is missing. Those labels must be tree tips. `sigma` and `rho12` are unchanged.

## Files Changed

- `R/phylo-utils.R`
- `R/drmTMB.R`
- `tests/testthat/test-fix-1992-phylo-unknown-species.R`
- `inst/extdata/env-skip-census.tsv`
- `NEWS.md`
- `docs/design/16-phylo-spatial-common-math.md`
- `docs/dev-log/known-limitations.md`
- C17 receipt `docs/dev-log/implementation-recovery/2026-12-03-phylo-used-rows-c17c2-c14-final-source-compatibility/` and the manifest `docs/dev-log/dashboard/capability-ledger/2026-08-08-c17c2-c14-final-source-compatibility.tsv`

## Checks Run

R 4.3.3 with `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, and `TMB::openmp(1)`.

- `test-fix-1992-phylo-unknown-species.R`: pass.
- `test-phylo-gaussian.R` test `phylogenetic mu terms participate in missingness and validation`: 7 passed, 0 failed. This is the shard 2 failure (`species` must not contain missing or empty labels).
- `test-env-skip-census.R`: pass. This is the shard 4 failure.
- C17 model-15 compatibility: `|change| 0` on mc-0568, mc-0569, and mc-0576. Fingerprint unchanged. Re-check passed.

## Tests Of The Tests

The new incomplete-row test puts `sp_extra` only on a row with `x = NA` and a finite `y`. Before this change that call aborted in `validate_phylo_species()`. It now fits and `nobs` is one less than `nrow(d)`. The existing test that `sp_extra` with `y = NA` errors was not edited and still passes. The pre-existing missingness test sets `species` to `NA` on one row and `y` to `NA` on another and still expects `nobs == nrow(dat) - 2`.

## Consistency Audit

```sh
rg "before dropping missing|silently removed when their" NEWS.md README.md docs vignettes R tests
rg "observed species must match a tip" docs/dev-log/known-limitations.md
```

NEWS and `docs/dev-log/known-limitations.md` now use the same observed-species rule as `docs/design/16-phylo-spatial-common-math.md`. No formula, likelihood, or pkgdown navigation change.

## GitHub Issue Maintenance

Issue #1992 stays open. This commit references it and does not close it. The PR comment records the local checks. No new issue.

## What Did Not Go Smoothly

The first local `TMB::openmp(1)` call ran before `pkgload::load_all()` and aborted with `There are no TMB models loaded`. Calling it after load succeeded.

`tools/recertify-c17.py` records `source_sha` from `HEAD` at run time. This change and the receipt are one commit, so that SHA is the parent of the commit that contains the new `R/drmTMB.R` blob. The ledger compares `git hash-object` of the file with the receipt blob, and those match.

## Team Learning

A new `skip_if_not_installed()` site needs `Rscript tools/write-env-skip-census.R` in the same change. Shard 4 failed only because that file was missing from the census.

## Known Limitations

The row mask is the Gaussian location-scale builder's `keep` vector. Other families still meet `validate_phylo_species()` on the filtered data inside the structure builder, which is the pre-#1992 path. `claim_boundary` in the C17 manifest was left as the tool wrote it.

## Next Actions

CI on the new commit should rerun R-CMD-check. Shards 2/8 and 4/8 are the ones that failed on `45ad9f15`.
