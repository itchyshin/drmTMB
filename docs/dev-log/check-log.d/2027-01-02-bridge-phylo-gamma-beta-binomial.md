# 2027-01-02 bridge-phylo-gamma-beta-binomial

- Promoted `phylo_gamma_beta_binomial` `r_bridge_status` from `"experimental"` to `"partial"` in `R/julia-bridge.R` (`claim_status` stays `"covered"`; `"NOT interval coverage"` preserved).
- Regenerated `inst/extdata/julia-capabilities.tsv`, `docs/dev-log/dashboard/julia-capabilities.tsv` (byte-identical, 37 rows), and `inst/extdata/env-skip-census.tsv` (2,291 skip sites).
- Added `tests/testthat/test-julia-phylo-gamma-beta-binomial-bridge.R` covering registry lock, unopted non-interactive `Rscript` launch, and live `drmTMB b1fdebcab` vs `DRModels.jl 87cd914ce` (`Julia 1.10.12`) parity for `Gamma(link = "log")`, `beta_family()`, and `stats::binomial(link = "logit")` with `phylo(1 | species, tree = tr)`.
- TDD RED (Totoro offline): 5 pass, 7 fail, 0 error, 1 skip.
- TDD GREEN (Totoro offline 5-file ledger/parity suite): 181 pass, 0 fail, 0 error, 2 skip.
- TDD GREEN (Totoro live Julia 1.10.12, `NOT_CRAN=true DRMTMB_JULIA_TESTS=true`): 47 pass, 0 fail, 0 error, 0 skip in 170 s (1 pre-existing deprecation warning from `R/julia-bridge.R:5520` calling `beta()` instead of `beta_family()`; Binomial `bootstrap R=29` dropped 2/29 refits in the live test and 3/29 in the standalone probe at the variance boundary).
- Recorded the current bridge contract that `fitted()` and `residuals()` return population-level values matching `predict(tmb, newdata = dat, type = "response")` because `ranef()` is not populated on this route.
- Static guards passed on Totoro: `write-env-skip-census.R --check` (2,291 sites), `run-source-tree-tests.R --check` (53 files), `CAP_TSV_IDENTICAL_OK`.
- No runtime behaviour change; evidence, registry, and test update only.
- Refs #544.
