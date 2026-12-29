# Gaussian group SD decisions with a fixed bootstrap budget

[Issue 2095](https://github.com/itchyshin/drmTMB/issues/2095) asks whether
calibration improves interval coverage near zero. This pilot tests a way
to reduce the number of refits needed for each inclusion decision. It
leaves the package defaults and public convergence checks unchanged.

## Reproduction

Follow [the pilot instructions](../../../tools/drmjl-parity/sd-calibration/README.md)
from the repository root. The R base was a16ca173 and the Julia base was
0c31f2a2. The three fit processes ran on Totoro with one thread each.
R prepared the data locally. Repeating preparation produced the same
response file byte for byte.

## Measurements

The six cells each had two independent datasets. Every dataset used 39
unrestricted draws for the percentile interval and 39 constrained draws
per target for calibration. Zero and truth coincided in four datasets.
The 1,284 rows comprise 36 observed comparisons, 780 constrained draws
and 468 unrestricted draws.

| Quantity | Pairs | Maximum absolute difference |
| --- | ---: | ---: |
| Free log likelihood, TMB vs direct Julia | 1,284 | 4.994e-9 |
| Free log likelihood, TMB vs JuliaCall | 1,284 | 4.994e-9 |
| Constrained log likelihood, TMB vs direct Julia | 816 | 2.666e-11 |
| Likelihood ratio, TMB vs direct Julia | 816 | 9.883e-9 |
| Interior group SD, TMB vs either Julia route | 791 | 1.941e-9 |

Each fitted optimum had a likelihood ratio within 1e-6 of zero. Each public
route flagged the same 493 unrestricted fits. All 493 had a negative
one-sided variance score at zero and agreed with the exact zero model
within 1e-7 log likelihood units. Excluding flagged fits left 13 of 20
calibrated decisions unresolved. The separate zero-boundary calculation
resolved all 20, with seven exclusions and 13 inclusions.

| Route | First row in seconds | Median later row in seconds |
| --- | ---: | ---: |
| TMB | 0.209 | 0.171 |
| Direct Julia | 29.056 | 0.00145 |
| JuliaCall | 63.463 | 0.007 |

The first row includes any compilation during fitting. Direct Julia loads
its packages before the timer. JuliaCall starts Julia inside the first
fit and checks only the unrestricted model. These timings describe the
pilot workload and cannot rank engine speed.

## Decision checks

R and Julia matched all 40 decisions and stopping counts across the two
rules for flagged fits. An independent TMB run fitted only the needed
prefixes. It reproduced every calibrated and percentile decision using
333 of 780 and 174 of 468 draws respectively. The full TMB process took
234.9 seconds and the shorter run took 126.5 seconds. The full process
also checked 16 extra observed candidates.

The regression suite checks every ordering of five hits, misses or
failures at five cutoffs. Adding 2e-6 to one direct Julia log likelihood
in a scratch copy made the comparison stop at the altered row. The pilot
reports pointwise inclusion. It cannot estimate interval lengths or
settle the coverage question.
