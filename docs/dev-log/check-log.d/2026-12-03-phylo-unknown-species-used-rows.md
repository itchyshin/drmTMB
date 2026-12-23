# Phylogenetic species check uses fitted rows

## Claim

PR #2017's early `phylo()` species check walked every row. After `tree$tip.label` replaced the dead `tree$tip_label` slot, that check aborted `test-phylo-gaussian.R` when one species label was `NA`, and the new test file was missing from the env-skip census. Shard 2/8 of run 47024305673 failed at `test-phylo-gaussian.R:1912` (`species` must not contain missing or empty labels). Shard 4/8 failed `test-env-skip-census.R` because `test-fix-1992-phylo-unknown-species.R` was not in `inst/extdata/env-skip-census.tsv`.

## Change

`drm_validate_phylo_observed_species()` now runs after the Gaussian complete-case and known-`V` row mask. It checks labels on rows that enter the fit. A non-missing label on a row dropped only because the response is missing is still checked, which keeps the #1992 error for a named species such as `sp_extra` with `y = NA`. Missing species labels are not checked. A named species that appears only on a row dropped for another incomplete input is not checked. `drmTMB()` has no `subset` argument; rows removed with `subset()` before the call, including an unused factor level on the grouping variable, are not observed species.

The #1992 test that expects `Missing tip label` / `sp_extra` when the response is `NA` was not edited.

## Checks

- R 4.3.3. `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1)`.
- `tests/testthat/test-fix-1992-phylo-unknown-species.R`: pass (4 tests, including the original missing-response error and the new incomplete-row and `subset()` cases).
- `tests/testthat/test-phylo-gaussian.R`, description `phylogenetic mu terms participate in missingness and validation`: 7 expectations passed, 0 failed.
- `tests/testthat/test-env-skip-census.R`: pass after `Rscript tools/write-env-skip-census.R` (the new file is one `suggests-package` row with 4 `ape` skip sites).
- `python3 tools/capability_ledger.py --check`: OK (31 generated outputs).
- `python3 tools/capability_ledger.py --check-c14-receipt-equivalence` failed on the `R/drmTMB.R` blob, then `python3 tools/recertify-c17.py --label phylo-used-rows --tolerance 1e-10` reproduced mc-0568, mc-0569, and mc-0576 with `|change| 0`. `source_fingerprint` stayed `0f5a1a3fcf6ea3ddde810f6c48c444d58975ecbb122cf6dc1c7f860474b1c064`. The re-check passed. Tolerance was the approved 1e-10 value; the measured change did not use any of that slack.
- Stale-wording search: `rg "before dropping missing|silently removed when their" NEWS.md README.md docs vignettes R tests` found only the NEWS sentence, which was rewritten. `rg "observed species must match a tip" docs/dev-log/known-limitations.md` found the inventory line, which now states which rows count as observed.

The full testthat suite was not rerun. The two failing shards were identified from the GitHub logs, and the tests named there were rerun locally.
