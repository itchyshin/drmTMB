# Can the R bridge refit a Gaussian model at a fixed group SD?

[Issue #2095](https://github.com/itchyshin/drmTMB/issues/2095) asks how much
the groups can differ when their estimated standard deviation (SD) is close
to zero. [The earlier comparison](https://github.com/itchyshin/drmTMB/pull/2285)
used the R bridge for unrestricted fits. Here we also fix the group SD and
refit the mean and residual SD through JuliaCall.

For observation $i$ in group $g$, the conditional mean is
$\beta_0 + \beta_1 x_i + b_g$ and the residual SD is
$\exp(\gamma_0 + \gamma_1 x_i)$. The independent Gaussian intercepts $b_g$
have mean zero and SD $s$. The R formula is
`bf(y ~ x + (1 | g), sigma ~ x)`. Direct Julia uses
`bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))`. All fits use maximum
likelihood. At $s=0$ both engines remove the random intercept. At positive
$s$ they hold $\log(s)$ fixed and re-estimate all four coefficients.

## Check one dataset

Run this from the package root with this version of drmTMB installed.
For the Julia engine, set `DRMODELS_JL_PATH` as shown below before starting R.

```r
library(drmTMB)
set.seed(7305)
g <- rep(1:10, each = 10)
x <- rep(seq(-1, 1, length.out = 10), 10)
y <- .5 * x + .1 * rnorm(10)[g] + exp(.3 * x) * rnorm(100)
p <- drmTMB:::drm_sd_refits(y, x, g, c(0, .1, .5), engine = "julia",
                           include_mle = TRUE)
p[c("sd", "free_sd", "fixed_ll", "raw_lr", "status", "lr")]
```

Use `engine = "tmb"` for the native calculation. The fitted group SD is
about 0.169. Fixing it at 0.1 costs 0.148 log likelihood units. Twice
that loss gives a likelihood ratio statistic of about 0.297. At the
estimated SD this statistic should be zero within numerical error.

Both engines divide the response and candidate SD by the sample SD $u$.
Subtracting $n\log(u)$ restores the original log likelihood. The reported
mean coefficients multiply by $u$ and the log residual SD intercept gains
$\log(u)$. The residual SD slope stays unchanged.

Use `lr` for decisions. The signed `raw_lr` lets you check numerical
agreement even when the unrestricted fit fails its convergence check.
Inspect `free_ok`, `fixed_ok` and `detail` on such rows. A failed constrained
fit leaves that point unknown. If an accepted constrained fit improves
the unrestricted log likelihood by more than $5\times10^{-8}$, all ratios
that share that reference become unavailable (`better_fixed`).

## Reproduce all three fits

Use an instantiated DRModels.jl checkout. The reference used commit
`8928f7ed5fec8f62626c3aaecb8a1529540b8292`, Julia 1.13.5 and R 4.6.2.
The bridge needs JuliaCall and the internal DRModels.jl profile solver.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 JULIA_NUM_THREADS=1
export DRMODELS_JL_PATH=/path/to/DRModels.jl
export JULIA_HOME="$(julia --startup-file=no -e 'print(Sys.BINDIR)')"
dir=tools/drmjl-parity/sd-refits
out=$(mktemp -d)
Rscript --vanilla "$dir/compare.R" prepare "$out"
Rscript --vanilla "$dir/compare.R" tmb "$out"
julia --startup-file=no --project="$DRMODELS_JL_PATH" "$dir/direct.jl" "$out/input.csv" "$out/direct.csv"
Rscript --vanilla "$dir/compare.R" julia "$out"
Rscript --vanilla "$dir/compare.R" compare "$out"
```

The generator writes one input for all three fits. It uses 10 or 30
groups with true SD 0, 0.1 or 0.5. Each of the six datasets contributes
four candidates, including the unrestricted TMB estimate. The comparison
checks the same row IDs, log likelihoods, coefficients, likelihood ratios
and interior group SDs within $10^{-6}$. It writes convergence flags to
`flags.csv` and the 24 observed direct Julia results to `reference.csv`.
The first zero and positive refits include compilation time. The warm
median excludes the first four rows.

For the ten-group example above, each candidate also supplies 39 simulated
responses from its constrained fit. All four candidates share the same
standard normal draws. Each engine refits both models to each response.
Count simulated statistics at least as large as the observed one, allowing
$10^{-8}$ for ties. The lower bound on the corrected tail probability is
$(1 + \text{count}) / 40$. For the upper bound, add all unresolved draws
to the count. Include the candidate if both bounds exceed 0.05 and exclude
it if neither does. Otherwise the decision remains unknown.

| Group SD | Upper-tail count | Unresolved draws | Tail probability bounds | Decision |
| ---: | ---: | ---: | ---: | --- |
| 0 | 4 | 29 | 0.125 to 0.850 | Include |
| 0.1 | 5 | 21 | 0.150 to 0.675 | Include |
| 0.5 | 0 | 0 | 0.025 to 0.025 | Exclude |
| 0.168825 | 27 | 12 | 0.700 to 1.000 | Include |

These bounds measure the possible effect of failed fits. The four
decisions describe one dataset. They leave coverage and the locations of
continuous interval endpoints open.
