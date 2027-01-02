# How much can failed refits change a group SD interval?

For [#2095](https://github.com/itchyshin/drmTMB/issues/2095), compare four
95% intervals on one example per design. The six examples use 10 or 30 groups
and a true group standard deviation (SD) of 0, 0.1 or 0.5. Each group has ten
observations with equally spaced x from −1 to 1. In
`bf(y ~ x + (1 | g), sigma ~ x)`, the conditional mean is 0.5 x plus a
Gaussian group intercept. The residual SD is exp(0.3 x).

## Run from the repository root

Install this checkout of drmTMB and JuliaCall. Set `DRMODELS_JL_PATH` to an
instantiated DRModels.jl checkout. The reference uses Julia 1.12.6 and
DRModels.jl commit `d2e9e67158f077c4e1ef0f4232110d7829b749f1`.

```sh
export OPENBLAS_NUM_THREADS=1 JULIA_NUM_THREADS=1 OMP_NUM_THREADS=1
export JULIA_HOME="$(julia -e 'print(Sys.BINDIR)')"
tools=tools/drmjl-parity/sd-intervals
out=$(mktemp -d)
Rscript "$tools/run.R" prepare "$out"
Rscript "$tools/run.R" tmb "$out"
julia --project="$DRMODELS_JL_PATH" "$tools/refit.jl" "$out/input.csv" "$out/direct.csv"
Rscript "$tools/run.R" julia "$out"
Rscript "$tools/run.R" compare "$out"
```

R writes the responses once. Each row of `input.csv` has an ID in
`index.csv`. Draw 0 is the observed response. Each candidate SD has 39
simulations from its constrained fit. The rows marked −1 hold 39 simulations
from the unrestricted fit for the percentile interval. The grid includes
zero, 0.1 and the fitted SD. Seeds 202612291 through 202612296 fix the six
examples. The simulation count gives a minimum corrected tail probability
of 0.025. These examples check computations. Coverage needs independent
datasets and a separate precision budget.

## Read the comparison

TMB and direct Julia fit both models by maximum likelihood. The R bridge
checks the unrestricted fits separately. Both fits use responses divided
by their sample SD, u. The group SD also divides by u. Subtract n log(u)
from each resulting log likelihood to return to the original units.
At zero, remove the group effect. At positive SD, refit the mean and log
residual SD intercepts and slopes with the group SD fixed.

* `status.csv` keeps the three raw convergence flags and both constrained
  fit flags. Allow a zero estimate in the numerical comparison only when the
  TMB fit without the group term agrees within 1e-7 log likelihood units and
  the one-sided variance score is nonpositive. Compare free log likelihoods,
  constrained log likelihoods and likelihood ratios within 1e-6. Treat a
  materially negative likelihood ratio as unresolved.
* `points.csv` records decisions at each SD. The Wald interval uses the log SD
  and requires a finite standard error and representable limits. The ordinary
  profile uses a chi-squared reference with one degree of freedom, including
  at zero. The percentile interval uses empirical order statistics (type 1).
  Replacing failed estimates by zero and infinity bounds each endpoint.
* The calibrated test counts ties in the upper tail within 1e-6. With T
  exceedances, F failures and B planned draws, the probability ranges from
  (1 + T)/(1 + B) to (1 + T + F)/(1 + B). At the optimum every possible
  nonnegative statistic counts. Reject at p ≤ 0.05. A range that straddles
  that cutoff leaves the point unresolved.
* `sets.csv` reports spans of connected runs of tested points. A single
  accepted point has span zero. Unresolved points enter only the possible
  set. A right-edge flag means the grid cannot establish the upper limit.
  These spans describe the grid and do not measure continuous interval length.
  The strict columns withhold draws whenever any engine reports a failed
  unrestricted fit, keeping the observed profile fixed.

Compare `reference.csv` with the fixture under
`tests/testthat/fixtures/w65-sd-intervals/`. The b1 through b39 columns
store the Julia likelihood ratios for tests and group SDs for percentile
draws. The withheld column identifies draws omitted in the strict check.
The tests replay the decisions without loading Julia. No package defaults
change.
