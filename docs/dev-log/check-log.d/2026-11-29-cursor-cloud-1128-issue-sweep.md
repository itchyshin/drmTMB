# Check log — cursor-cloud-1128 issue sweep (#1500–#1999)

- **main tested:** `2c76be0508952bb52323aa660d38cda72bbf02e3`
- **Environment:** Ubuntu 24.04, R 4.3.3, `R CMD INSTALL` + `R_LIBS_USER=~/R/library`
- **Build:** `R CMD INSTALL` drmTMB from main (then branch `cursor/1128v-1717-c8b6` for impute fix)
- **Tests run:** `testthat::test_file("tests/testthat/test-fix-1717-impute-foreign-family.R")` — pass (2 tests)
- **Batch repro:** eligible issues with minimal R repros via one-off script (not committed)
- **CLAIMS.tsv:** not present in repo; treated as no claims