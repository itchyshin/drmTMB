# Wald intervals under separation (#2286)

At `a16ca173`, the 72-row Bernoulli example in [#2286](https://github.com/itchyshin/drmTMB/issues/2286)
gave a slope interval of −437,705 to 439,478. The fit already reported
separation. The same call now returns two `NA` limits and `wald_unavailable`.

The new file `tests/testthat/test-w77-wald-separation.R` had 30 failing
expectations against that base. All 63 native expectations passed after the
change. With JuliaCall 0.17.6 and DRModels.jl `8928f7ed`, all 98 passed,
including 35 comparisons of the two engines. The five designs cover complete
and partial separation, overlap, and a zero-count group in Poisson and NB2.
The tests compare finite bounds with `tolerance = 1e-5` and require identical
availability labels.

To repeat the live check with the package installed, set `DRMODELS_JL_PATH`
to the Julia checkout and run from the package root.

```r
Sys.setenv(DRMTMB_JULIA_TESTS = "true")
testthat::test_file("tests/testthat/test-w77-wald-separation.R",
                    package = "drmTMB")
```

On macOS with R 4.6.2, TMB 1.9.27 and Julia 1.13.5, ten related test
files gave identical results on the base and the patched package. Both
runs had 1,344 passes, 10 warnings and 7 skips. Six skips required a live
Julia session and one required a non-CRAN run. The live check above ran
separately. The [audit](../after-task/2026-12-29-w77-wald-separation.md)
records the package check and its limits.
