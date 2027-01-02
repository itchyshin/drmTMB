# Which group standard deviations are consistent with ten groups?

The [#2095 example](https://github.com/itchyshin/drmTMB/issues/2095)
compares four 95% interval methods on the same Gaussian data. The true group
standard deviation (SD) is 0.1. Each group has ten observations, with
`x` equally spaced from −1 to 1. The mean is `0.5 * x + u[g]` and the
residual SD is `exp(0.3 * x)`, as in [#1562](https://github.com/itchyshin/drmTMB/issues/1562).

## Run the example

Run from this checkout with drmTMB installed, Julia on PATH, JuliaCall
configured and DRMODELS_JL_PATH pointing to an instantiated DRModels.jl
checkout. The direct script uses the internal profile solver at
`05c6645776d318d7c86ab35b9517b23bce32d121`. Use a fresh output directory.

```sh
export OPENBLAS_NUM_THREADS=1 JULIA_NUM_THREADS=1 DRMTMB_JULIA_TESTS=true
out=$(mktemp -d)
Rscript tools/w55-sd-parity/run.R prepare "$out"
julia --project="$DRMODELS_JL_PATH" tools/w55-sd-parity/direct.jl "$out"
Rscript tools/w55-sd-parity/run.R bridge "$out"
Rscript tools/w55-sd-parity/run.R compare "$out"
```

R fits `bf(y ~ x + (1 | g), sigma ~ x)` by maximum likelihood. Julia fits
`bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))` to the same rows.
In `responses.tsv`, the header holds the shared x values. Each row starts
with the candidate SD and draw number. Draw zero is the original response.
Both engines refit the four nuisance coefficients at each positive SD.
At zero they remove the group effect. The R bridge can fit the unrestricted
and zero models. It has no public refit at a fixed positive SD.

## Read the output

- `intervals.tsv` gives the Wald interval on the log SD scale transformed
  back to SD, the ordinary profile using a chi-squared reference with one
  degree of freedom, and the percentile interval from unrestricted draws.
  The refined Wald calculation combines central differences at steps h
  and h/2 as (4 H(h/2) − H(h)) / 3. It leaves the reported interval intact.
- `decisions.tsv` shows which tested SDs each method includes. For each
  candidate, simulate under its constrained fit and refit both models.
  The calibrated test includes a point when (1 + number of simulated
  likelihood ratios at least as large as observed) / 40 exceeds 0.05.
  The bounds assign all unresolved draws to either side of the observation.
  NA means the assignments give different decisions. Read each row separately.
- `audit.tsv` keeps the three statuses, the Julia status before R conversion
  (`wire`), likelihoods and elapsed seconds. The bridge sensitivity columns
  in `decisions.tsv` withhold every status disagreement. The first fit for
  each model can include compilation. The separate engine tables retain the
  raw estimates. `reference.tsv` contains 14 direct Julia rows for the R tests.

For the boundary check, let w be the inverse residual variance and e the
residual under the zero model. The derivative of the log likelihood with
respect to group variance at zero is
`(sum(rowsum(w * e, g)^2) - sum(w)) / 2`. Count a boundary fit as zero
only when the score is nonpositive, the SD is below 0.0001 and the reduced
log likelihood agrees within 5e-8. This rule applies only to this comparison.

The fitted SD was 0.0870. The ordinary profile included zero and ended
at 0.4816. The percentile interval ran from zero to 0.2895. The calibrated
test included 0.5 and excluded 0.6. With 39 draws per point, the smallest
possible change in the tail probability is 0.025. This single example cannot
establish coverage or rank the methods.
