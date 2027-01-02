# How much group variation is consistent with the data?

The experiment for [#2095](https://github.com/itchyshin/drmTMB/issues/2095)
asks whether a Gaussian random intercept could have a specified standard
deviation (SD), including zero. An R fit from either TMB or the Julia bridge
can supply the data and estimates. The internal function refits the marginal
model in R. It leaves `confint()` and the original convergence flags alone.

For example, fit the ten-group dataset generated with group SD 0.1.

```r
library(drmTMB)
source("tests/testthat/fixtures/w57-group-sd/cases.R")
d <- subset(group_sd_cases(), case == "g10s1")
fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
set.seed(5800)
z <- matrix(rnorm(110 * 19), nrow = 110)
p <- drmTMB:::drm_group_sd_profile(fit, c(0, .1, .5), innovations = z)
p$profile
```

Each column of `z` contains independent standard normals for 100 observations
then ten groups in order of first appearance. The same column supplies noise
for all three candidate SDs. Omit `innovations` for the likelihood profile alone.

For group SD `s`, the covariance within each group is
`diag(exp(2 * Z %*% gamma)) + s^2 * 11'`, where `1` denotes a vector of ones.
At zero the observations are independent. For each candidate, the code refits
the mean by weighted least squares after whitening and optimises the residual
log SD coefficients. The free fit also estimates group variance with a lower
bound of zero. A constrained log likelihood more than 1e-7 above the free fit
signals a failed comparison. Differences within 1e-9 count as numerical ties.

Each bootstrap response comes from the candidate fit. Each test refits both
models. The upper-tail probability is one plus the number of simulated
likelihood ratios at least as large as the observed statistic, divided by
one plus the number of draws. The columns `lower` and `upper` bound this
probability if refits fail. Inspect `p$draws[[i]]$error` for candidate `i`.
A row marked `include` belongs to the confidence set on this grid. Keep
excluded points and unresolved gaps visible. With only 19 draws the
probability changes in steps of 0.05. These examples check arithmetic and
cannot establish coverage.

## Reproduce the comparison

Run in the repository root with this package installed and an instantiated
DRModels.jl checkout at `05c66457`. The generator uses Julia's internal
profile solver, so set `DRMODELS_JL_PATH` to that checkout.

```sh
export OPENBLAS_NUM_THREADS=1 JULIA_NUM_THREADS=1
out=$(mktemp -d)
p=tools/drmjl-parity/group-sd-profile
Rscript "$p/verify.R" prepare "$out"
julia --startup-file=no --project="$DRMODELS_JL_PATH" "$p/reference.jl" "$out/cases.tsv" "$out/direct.tsv"
Rscript "$p/verify.R" compare "$out"
```

The first 24 data rows of `direct.tsv` provide the six original profiles in
`tests/testthat/fixtures/w57-group-sd/reference.tsv`. The other rows cover
342 bootstrap responses. Julia fits the free model directly and through
`drm_bridge`, then refits the reduced model at zero and profiles positive
SDs directly. The R check replays the returned coefficients, covariance,
likelihood and status through the bridge constructor. JuliaCall is optional.

A boundary fit can have a singular Hessian. The comparison keeps Julia's
status in `engine_status` and the R classification in `source_status`.
When R rejects a Julia boundary fit, the profile requires an independent
optimum at zero and agreement with the original log likelihood within 1e-6.
This check supplies no Wald standard errors.
