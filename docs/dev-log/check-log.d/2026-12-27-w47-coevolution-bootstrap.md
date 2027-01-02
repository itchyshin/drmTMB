# Wave 47 checks for two-trait phylogenetic comparisons

On `01818d55`, `rho12 = ~0` gave a converged fit with nine free parameters.
The bootstrap in `anova()` stopped before its first draw. The new path
redraws both phylogenetic intercepts and both observation errors for each
replicate. Standalone `simulate()` remains conditional for this model.

## Local reproduction

I installed the package from a disposable source tree with `R CMD INSTALL`
and ran the following on R 4.5.3, TMB 1.9.27 and Matrix 1.7-6.

```r
library(drmTMB)
testthat::test_dir(
  "tests/testthat", package = "drmTMB", load_package = "installed",
  filter = paste0(
    "^(anova-lrt|biv-phylo-q2-whitened|bootstrap-response-mask|",
    "empty-scale-formula|fix-1661-lrt-row-identity|model-comparison|",
    "parity-jo-coevo|parity-jo-lrtest-re-corpairs|",
    "simulate-biv-missing-mask|w47-coevolution-bootstrap)$"
  )
)
```

All 53 new assertions passed. The ten files gave 550 passes and no failures.
The older mapped-intercept fixture warned twice about degeneracy. The run
skipped one mesh test without fmesher and two bridge tests without JuliaCall
and a configured engine path.

## Independent checks

I ran `julia -t 2 --project="$DRMODELS" tools/drmjl-parity/make-reference-jo-coevo.jl "$OUT"`
with Julia 1.13.5 and DRModels.jl at `45c69da2da2190913d841ac37da3d7a3a238399e`.
The fresh data differed from the archived observations by at most 8.0e-15.
R's largest absolute difference from the fresh Julia fit was 2.96e-6 over
ten estimates. The ML log-likelihood gap was 6.33e-9.

The largest absolute error over the 256 by 256 response covariance was
3.78e-15 against the dense tree calculation and 1.12e-15 for the six
archived Julia entries. The check applies the actual draw function to unit
vectors, so its precision does not depend on the number of random draws.

`rmarkdown::render("vignettes/phylogenetic-models.Rmd")` and
`pkgdown::check_pkgdown()` passed. Pandoc warned about the deprecated
`--mathjax` option. Running the example's separate 199-draw chunk gave a
likelihood-ratio statistic of 1.889, p = 0.22 and zero failed pairs.
These are checks of one example, with no claim about calibration.

### Paired refit check, 31 December

On Totoro, I supplied three pairs of log likelihoods to the bootstrap
test. The full model lost one log likelihood unit in the first pair.
The original code counted that pair as a zero and gave p = 0.50. The
repair excludes it, keeps a rounding error of about 1e-14 as a zero and
gives p = 2/3. A reversal of one unit in the observed statistic stops
the comparison. All 57 focused checks passed after the four new
expectations failed on the original code. The other bootstrap methods
keep their existing rules. This check does not measure coverage.
