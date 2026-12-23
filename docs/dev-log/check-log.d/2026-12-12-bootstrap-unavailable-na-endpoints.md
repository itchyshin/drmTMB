# Bootstrap unavailable endpoints

## Claim

A fixed-effect bootstrap row with fewer retained refits than `max(10, attempted %/% 2)` has `conf.status = "bootstrap_unavailable"` and missing endpoints. The Julia fixed-effect bridge publishes the same missing endpoints as native `confint()`.

## Checks

Environment: R 4.3.3, TMB 1.9.10, testthat 3.2.1, withr 2.5.0. `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`. Julia is not installed, so the live binomial bridge files were not executed.

Before the bridge edit, `testthat::test_file("tests/testthat/test-fix-1458-bootstrap-floor.R")` reported 35 expectations passed and 0 failed. Sourcing that file moved `TMB::openmp()` from 2 to 1 and replaced the random stream. `drm_julia_fixef_inference_confint_row()` with status `bootstrap_unavailable` and bounds 0.11 and 0.59 returned those finite bounds.

The new endpoint assertions were added before the bridge edit. That run reported 41 passed and 6 failed: lower 0.11 and upper 0.59 were not `NA_real_`, the NaN inputs stayed `NaN`, and the source did not yet replace the row before flatten. OpenMP restored from 2 to 2. With the silent reporter, the random stream restored. The summary reporter changes the stream on its own, including on a one-line passing test file, so that reporter is not the state check.

After the bridge edit, the same file reported 50 passed, 0 failed, 0 warnings. OpenMP restored from 2 to 2. The silent reporter left the random stream unchanged.

```sh
python3 tools/capability_ledger.py --check
python3 tools/capability_ledger.py --check-c14-receipt-equivalence
Rscript tools/check-capability-runtime.R
```

Results: `capability-ledger: OK (31 generated outputs)`. `C14 receipt equivalence: OK (3 eligible, 7 source-different retained receipts; C17 current-source compatibility PASS)`. `capability-runtime: OK (18 routes; G0=0 G1=0 G2=0; verified=18)`. `R/julia-bridge.R` is not in the C17 pin set, and the receipt was not stale, so `tools/recertify-c17.py` was not run.

`python3 -m unittest discover -s tools -p 'test_*.py'` collected 0 tests because `tools/` has no `__init__.py`. `python3 -m unittest discover -s tools/tests -p 'test_*.py'` ran 172 tests and reported 5 errors. Each error is `git show 574c1108e16e3b0fe4ba88e254a34673508db901:docs/dev-log/dashboard/capability-ledger/cells.tsv`. That commit object is not in this clone. The diff does not touch those tests or `cells.tsv`.
