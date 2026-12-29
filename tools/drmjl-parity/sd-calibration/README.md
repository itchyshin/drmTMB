# How many refits decide whether a group SD belongs in an interval?

A researcher testing a group standard deviation (SD) of zero can sometimes
stop the bootstrap early. For example, with 39 draws, two simulated
likelihood ratios at least as large as the observed one already give
a corrected tail probability of at least 3/40. At the 5% cutoff no later
draw can change the decision to include zero.

This pilot for [#2095](https://github.com/itchyshin/drmTMB/issues/2095)
tests that shortcut against all 39 draws. It uses two datasets per
[design cell](https://github.com/itchyshin/drmTMB/issues/1562), with 10 or
30 groups and true SD 0, 0.1 or 0.5. That is too few to estimate coverage
reliably or recommend an interval method.

## Reproduce the comparison

Install this checkout of drmTMB and JuliaCall. Set `DRMODELS_JL_PATH` to
an instantiated DRModels.jl checkout. Run these commands from the drmTMB
root. The example uses Julia 1.12.6 and DRModels.jl commit
`0c31f2a257b9295fa59c00efeaa5076c36963d4d`.

```sh
export OPENBLAS_NUM_THREADS=1 JULIA_NUM_THREADS=1 OMP_NUM_THREADS=1
export JULIA_HOME="$(julia -e 'print(Sys.BINDIR)')"
p=tools/drmjl-parity/sd-calibration
out=$(mktemp -d)
Rscript "$p/pilot.R" prepare "$out"
Rscript "$p/pilot.R" early "$out"
Rscript "$p/pilot.R" tmb "$out"
julia --project="$DRMODELS_JL_PATH" "$p/direct.jl" "$out/input.csv" "$out/direct.csv"
Rscript "$p/pilot.R" julia "$out"
Rscript "$p/compare.R" "$out"
```

R draws the responses once using seeds 692901 through 692912. Within
each group, x takes ten equally spaced values from -1 to 1. The conditional
mean is 0.5 x plus a Gaussian group intercept. The residual SD is
exp(0.3 x). The two maximum likelihood fits use the following formulas.

```r
bf(y ~ x + (1 | g), sigma ~ x)
```

```julia
bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))
```

Both engines divide responses and candidate SDs by the sample SD u.
Subtracting n log(u) restores the original log likelihood. At each positive
candidate, both engines refit the mean and log residual SD coefficients.
At zero they remove the random intercept. The R bridge checks unrestricted
fits separately. The last command checks log likelihoods, likelihood ratios
and interior SDs within 1e-6 and compares stopping counts exactly.

## Read the outputs

* `status.csv` preserves each public convergence verdict and Julia's raw
  optimizer flag. Strict results withhold a rejected fit. A separate
  sensitivity analysis uses zero when all three SDs are at most 1e-4 u,
  the log likelihoods agree with the independent zero fit within 1e-7 and
  the one-sided variance score is nonpositive. This check depends on the
  repeated ten-point design. It does not change the public verdict.
* `points.csv` asks whether each method includes zero and the true SD.
  The log-SD Wald interval uses the TMB standard error when estimable.
  Ordinary profiles use a chi-squared reference with one degree of freedom,
  including at zero. The percentile method uses the unrestricted bootstrap
  and closed type-1 empirical limits. The calibrated method simulates under
  each constrained fit and refits both models. A constrained improvement
  giving a likelihood ratio below -1e-6 leaves that comparison unresolved.
* `early.csv` comes from on-demand TMB fits. For H upper-tail hits (ties
  within 1e-6 count), F unresolved fits and U untried draws, the final
  probability lies between (1+H)/40 and (1+H+F+U)/40. Stop when the lower
  bound exceeds 0.05 or the upper bound is at most 0.05. The percentile
  calculation bounds the ranks on each side of the target. It shares
  draws across both questions, so count its draws once per dataset.
* `paired.csv` compares each method with the ordinary profile on the same
  datasets in the sensitivity analysis. The difference and Monte Carlo
  standard error use complete pairs. The lower and upper bounds retain
  every attempt and allow either decision for unresolved points.
  These are pointwise comparisons. They give no interval lengths or
  evidence about gaps between tested points.
* `reference.csv` contains the direct Julia ratios and decisions for the
  regression test. Compare it with the fixture under
  `tests/testthat/fixtures/w69-sd-calibration/` before updating that file.
