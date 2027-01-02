# How much can missing refits change the comparison?

For [#2095](https://github.com/itchyshin/drmTMB/issues/2095) we compare
four 95% intervals for the standard deviation (SD) of a Gaussian random
intercept. The 18 saved datasets exercise the calculation. Three per setting
are too few to judge which interval to use.

Run this example from the package root. It needs only R and the saved
decisions in this branch.

```r
source("R/sd-coverage.R")
p <- read.csv("tests/testthat/fixtures/w71-sd-coverage/points.csv")
a <- unique(p[c("groups", "truth", "replicate", "elapsed")])
s <- sd_coverage_summary(a, p, c(0, .1, .2, .35, .5, .75, 1.1))
subset(s$paired, groups == 30 & truth == .1 & metric == "coverage" &
         method == "calibrated" & reference == "profile")
```

Both procedures included 0.1 in the one dataset where both decisions were
known. The ordinary profile included 0.1 in the other two datasets as well.
The calibrated decisions were unresolved. Across all three, the difference
in the fraction covered could be anywhere from −2/3 to 0.

## Reading the tables

For new work, register one row per planned dataset in `a` before fitting.
Use the same `groups`, true SD (`truth`) and integer `replicate` for each of its
candidate SDs in `p`. Include zero and every true SD on one increasing grid.
Each method column records `TRUE` for accepted, `FALSE` for rejected or `NA`
for unknown. A missing row leaves all four decisions unknown. The example
can reconstruct `a` because the fixture contains every planned row.

* `by_attempt` records membership at the true SD and zero separately.
  `available` requires a decision at every grid point. `right_edge` tells
  whether the last point was accepted. The set could continue beyond it.
* `length` sums the distances between adjacent accepted points. A singleton
  contributes zero. This measures the span of runs on the grid. It cannot
  locate continuous endpoints. Rejecting or accepting every unknown gives
  the smallest or largest possible grid length. A missing point between
  two rejections can change the component count without changing length.
* `methods` and `paired` report the number resolved for each measure.
  `estimate` averages resolved values. For pairs, first subtract the reference
  value on the same dataset. `mcse` is the sample SD of those values divided
  by the square root of their count, undefined below two. Interpreting it
  as a Monte Carlo standard error requires independent replicates.
  `lower` and `upper` average the worst and best cases across all attempts.
  These bounds measure the effect of missing decisions. They say nothing
  about sampling uncertainty.
* `timing` counts optional `elapsed` seconds once per timed dataset. The
  fixture has TMB times for 12 datasets. The other six lack recorded times.

## Reproduce the comparison

Julia enumerates all completions of the seven-point decision grid, measures
each run from its endpoints and considers every pair of completions. The R
test compares all 300 summary rows at tolerance `1e-12`.

```sh
dir=tests/testthat/fixtures/w71-sd-coverage
julia --startup-file=no tools/drmjl-parity/sd-coverage/reference.jl "$dir/points.csv" > /tmp/w71-reference.csv
cmp "$dir/reference.csv" /tmp/w71-reference.csv
```

To rebuild `points.csv` from saved refits, supply the Wave 65 and Wave 69
output directories in that order and an existing output directory.

```sh
Rscript --vanilla tools/drmjl-parity/sd-coverage/prepare.R "$w65" "$w69" "$out"
cmp "$dir/points.csv" "$out/points.csv"
```

Both archives contain `index.csv`, `input.csv`, `tmb.csv`, `direct.csv` and
`julia.csv`. Wave 65 also supplies its original `points.csv`. Replicates 1
and 2 come from [Wave 69](https://github.com/itchyshin/drmTMB/pull/2284).
Replicate 3 comes from [Wave 65](https://github.com/itchyshin/drmTMB/pull/2278).
The script checks the row IDs and verifies 18 distinct response vectors.

The ordinary profile uses a chi-squared reference with one degree of
freedom. Wald uses the log SD where estimable. With 39 unrestricted
bootstrap draws, the empirical percentile limits are ranks 1 and 39.
A failed draw can extend either limit. The calibrated test counts ties
within `1e-8` in the upper tail. It accepts when `(1 + tail) / 40 > .05`.
If counting failed draws as tail events changes that decision, it records
`NA`. Missing constrained tests also stay unknown. The bridge supplied only
unrestricted fits. Direct Julia supplied the constrained likelihoods and
the six earlier Wald comparisons. The 12 later datasets use TMB alone for Wald intervals.
