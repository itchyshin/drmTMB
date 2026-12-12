# Check log for caller-local refit data (#1887)

DrmTMB baseline `fe5ad9faf11a0078848f871f6e2b0888eb0f8b33` ran on arm64 macOS with R 4.6.0.

Before the fix, the focused file recorded 7 passes, 4 failures and 1 error. The colliding data name selected 32 rows instead of 20. A caller-only name raised an object lookup error.

After the fix, the focused file recorded 15 passes with no failures, errors, warnings or skips. The added parity assertion uses the likelihood from a DRModels.jl native update.

The lane used the following commands from the drmTMB worktree, with `R_LIBS_USER` set to the private lane library and `NOT_CRAN=true`.

```sh
R CMD INSTALL --library="$R_LIBS_USER" .
Rscript --vanilla "$lane/evidence/test-installed.R" "^update-drmTMB-1882$"
R CMD INSTALL --no-test-load --library="$R_LIBS_USER" .
Rscript --vanilla "$lane/evidence/test-installed.R" "^update-drmTMB-1882$"
Rscript --vanilla tools/write-env-skip-census.R --check
```

The runner calls `testthat::test_dir("tests/testthat", ..., package = "drmTMB", load_package = "installed")`. The skip census matched all 2,037 sites. The updated Rd parsed and matched the roxygen description.

DRModels.jl `ffe6b6f33d7076e07797a1c5d5d850d9572fd11d` (Julia 1.12.6) fitted all `mtcars` rows with `mpg ~ 1 + wt2`, using `wt2 = wt^2`. Native `update(fit, formula; data = replacement)` returned 20 observations and log likelihood `-53.54971013443884`. A fresh Julia fit on those rows agreed within `1e-8`, the absolute tolerance used by the R parity assertion.

```sh
julia +1.12 --project="$lane/wt-julia" --check-bounds=yes --startup-file=no \
  "$lane/evidence/refit-parity.jl" "$lane/evidence/refit-parity.tsv"
```

The complete affected-file run used `DRMODELS_JL_PATH="$lane/wt-julia"`, `DRMTMB_JULIA_TESTS=true`, `DRM_PRIOR_V2_LIVE=1` and `DRM_TABLE_PRIOR_LIVE=1`.

```sh
Rscript --vanilla "$lane/evidence/test-installed.R" "^(anova-lrt|lrt-boundary|model-comparison|update-drmTMB-1882|fixed-priors-workflow|prior-table|julia-prior-v2-contract|fixed-priors-gaussian-ranef|phylo-fixed-priors|prior-table-bridge|sd-regression-g4-semantics)$"
```

Across 11 files, testthat recorded 810 passes, 0 failures, 0 errors, 0 warnings and 2 skips. The two existing prior-oracle tests require an external fixture path. Eleven live Julia bridge tests ran.
