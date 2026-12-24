# Forwarded Julia weights on the #1792 branch

The parent was `3f82cf6cafd7df4dd2eda57d33e257f4de79efc6`. The fix is `70d496425e68eedaaa574dfee6bc2c59335ed991`.

The old glue used the forwarding wrapper's frame for the weights expression. A wrapper-local NULL could hide a supplied vector. A wrapper-local vector could also make a caller's NULL trigger the weights refusal.

```sh
R CMD INSTALL --library="$R_LIBS_USER" .
DRMTMB_TEST_FILTER='^julia-weights-null-1450$' Rscript --vanilla ../evidence/test-affected.R
export DRMTMB_TEST_FILTER='^(julia-weights-null-1450|julia-bridge(-.*)?|julia-gate-vs-engine|julia-mi-weights|julia-prior-v2-contract|ranef-sd-priors|mi-weights-1459|fix-modelframe-weight-rows)$'
Rscript --vanilla ../evidence/test-affected.R
python3 -u tools/recertify-c17.py --label 1792-forwarded-weights
python3 tools/capability_ledger.py --check-c14-receipt-equivalence
```

The driver used `testthat::test_local(".", filter = Sys.getenv("DRMTMB_TEST_FILTER"), load_package = "installed", reporter = "summary", stop_on_failure = FALSE)` and checked that the installed package came from the private R library. The live run used R 4.6.0, Julia 1.13.4, and DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d` through `DRM_JL_PATH` with `DRMTMB_JULIA_TESTS=true` and `NOT_CRAN=true`.

| Check | Pass | Failure | Error | Warning | Skip |
| --- | ---: | ---: | ---: | ---: | ---: |
| Parent regression file without Julia | 16 | 2 | 1 | 0 | 1 |
| Patched regression file without Julia | 19 | 0 | 0 | 0 | 1 |
| Patched regression file with live Julia | 23 | 0 | 0 | 0 | 0 |
| Patched affected files with live Julia | 720 | 0 | 0 | 2 | 6 |

The earlier live parent check recorded 17 passes, one failure and one error before the three additional caller-scope assertions were added. It returned a fit for the forwarded vector and refused the forwarded NULL. The two warnings in the affected suite are existing `beta()` deprecation warnings.

| C17 cell | Parent mean relative error | Patched mean relative error |
| --- | ---: | ---: |
| mc-0568 | 0.0990031773680984 | 0.0990031773680984 |
| mc-0569 | 0.166077467305878 | 0.166077467305878 |
| mc-0576 | 0.0613049351741076 | 0.0613049351741076 |

The archived, parent, patched, and fix-commit C17 runs all agree on the reported summaries and the recorded values for all 12 attempts. The ledger test suite passed 92 tests. The existing Julia weights refusal applies when a non-NULL vector is supplied without SD priors. Supporting weighted Julia fits requires a separate capability decision.
