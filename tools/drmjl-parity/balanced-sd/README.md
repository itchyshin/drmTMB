# When is a group SD of zero plausible?

A random intercept standard deviation (SD) of zero puts the log SD at
negative infinity. The optimizer can warn about curvature even when the
likelihood is highest at zero. For the interval comparison in
[#2095](https://github.com/itchyshin/drmTMB/issues/2095), check the
likelihood independently before counting a draw with that warning.

The model is `bf(y ~ x + (1 | g), sigma ~ x)`. Every group has the same
grid of distinct x values. The mean is linear in x plus a Gaussian group
intercept. Residuals have SD $s \exp(b x)$, so the log SD slope $b$
controls how the spread changes across the grid. Both engines fit by
maximum likelihood. At group SD zero, omit the group term.

## Check one fit in R

Run from the repository root.

```r
source("R/balanced-sd.R")
x <- rep(-1:1, 4)
g <- rep(1:4, each = 3)
y <- c(1, .5, 1, 1, 3.5, -1, -1, -4.5, 1, -1, .5, -1)
free <- drm_balanced_sd_ml(y, x, g)
null <- drm_balanced_sd_ml(y, x, g, sd = 0)
c(sd = free$sd, LR = 2 * (free$loglik - null$loglik))
```

The derivative of log likelihood with respect to group variance at zero
is exactly zero for these data. Yet all three fits give a group SD of
0.77920 and a likelihood ratio statistic of 0.06342. A derivative at zero
alone cannot tell us where the likelihood peaks.

## How the check works

At each candidate slope, weight the observations by $w_i=\exp(-2 b x_i)$.
The shared intercept means the weighted regression of the across-group
means on x also solves the mean model with a random intercept. Multiply
the residuals by $\sqrt{w_i}$. In each group their variance along the
vector of square roots of the weights is $v+c$, where $v=s^2$ and
$c=\mathrm{SD}(g)^2\sum_i w_i$. The other directions have variance $v$.

With $G$ groups of size $m$, let $A$ and $D$ be the sums of squares along
and perpendicular to that vector and $k=G(m-1)$. At the free optimum the
two variance estimates are $A/G$ and $D/k$. If the first is smaller, pool
the sums of squares and set the group SD to exactly zero. For fixed
positive group SD, solve $v(k+G r)=D+A r^2$ with $r=v/(v+c)$. The cubic
in $r$ can have three real solutions. Compare the likelihood at each
admissible solution.

The R calculation centres x and scales it to a maximum absolute value of
one. It searches log SD slopes from −6 to 6 in steps of 0.25, then refines
each bracketed minimum of the negative log likelihood. It refuses an
optimum at the search edge. A narrow minimum between grid points could
still escape detection. Use this check only for the balanced design.

## Reproduce the paired fits

Install drmTMB and JuliaCall. Set `DRMODELS_JL_PATH` to an instantiated
DRModels.jl checkout.
The first six examples use seeds 202612291 through 202612296 and the
[design in #1562](https://github.com/itchyshin/drmTMB/issues/1562).
The seventh is the four-group example above. R writes the responses for
direct Julia. The R bridge fits the same examples in a separate session.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 JULIA_NUM_THREADS=1
export JULIA_HOME="$(julia -e 'print(Sys.BINDIR)')"
t=tools/drmjl-parity/balanced-sd
out=$(mktemp -d)
Rscript "$t/compare.R" prepare "$out"
Rscript "$t/compare.R" tmb "$out"
julia --project="$DRMODELS_JL_PATH" "$t/reference.jl" "$out/responses.csv" "$out/direct.csv"
Rscript "$t/compare.R" julia "$out"
Rscript "$t/compare.R" reference "$out"
```

The last command checks the likelihoods and writes `reference.csv` under
the temporary directory. The regression test reads the recorded values in
`tests/testthat/fixtures/w67-balanced-sd/` without starting Julia.

For the larger check, set `paired` to the output directory from the
[Wave 65 comparison](https://github.com/itchyshin/drmTMB/pull/2278).
Run `Rscript "$t/compare.R" replay "$out" "$paired"`. This reads the six
CSV tables named `index`, `input`, `tmb`, `direct`, `julia` and `points`.
It matches rows by ID and writes `refits.csv` with the original flags.

The check allows an absolute difference of 0.000001 for log likelihoods
and likelihood ratio statistics. A failed free fit can contribute only
when the independent maximum occurs at zero and the likelihoods agree.
A failed constrained fit, a failed interior fit or a material discrepancy
leaves the draw unresolved. The replay stops before counting tails if
any draw remains unresolved. Keep these results separate from public
convergence labels and from estimates of interval coverage.
