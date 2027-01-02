# Wave 71. Comparing four Gaussian group SD intervals

[Issue 2095](https://github.com/itchyshin/drmTMB/issues/2095) asks whether a
calibrated profile improves coverage near zero and what it costs in interval
length. The [worked example](../../../tools/drmjl-parity/sd-coverage/README.md)
shows why the denominator matters. For 30 groups at SD 0.1, only one of three
calibrated decisions resolved. The two missing decisions allow a difference
from the ordinary profile of −2/3 to 0 in the fraction covered.

## Replay on 29 December 2026

I used the saved Wave 65 and 69 refits on 18 distinct response vectors.
The two pilots tested different candidate grids. I kept the same seven SDs
for every method, marked missing decisions unknown and omitted extra points
at fitted optima. I used the original failure flags for bootstrap draws.

| Pilot | Rows per engine | Likelihood ratios | Largest absolute TMB vs Julia difference |
| --- | ---: | ---: | ---: |
| 65 | 1,994 | 1,760 | 9.962e-9 |
| 69 | 1,284 | 816 | 9.988e-9 |

Wave 65 refit 1273 was an unrestricted bootstrap draw. TMB reported
convergence at SD 0.00010693. Direct Julia and JuliaCall reported failure
at SDs below 0.00000005. Keeping the original flags gave the same seven
percentile decisions. The two Julia routes agreed on all 3,278 flags.
The bridge supplied unrestricted fits only.

Wave 69 recorded the following elapsed seconds. The first call includes
any setup inside that call. The bridge did less work per row, so these times
cannot rank the three routes.

| Route | First recorded row | Median of the next 1,283 |
| --- | ---: | ---: |
| TMB | 0.209 | 0.171 |
| Direct Julia | 29.056 | 0.00145 |
| JuliaCall | 63.463 | 0.007 |

## Verification

On base `a16ca173`, `prepare.R` rebuilt the decisions from the saved pilot
outputs. Julia 1.13.5 regenerated the 300 comparison rows with `reference.jl`.
The focused test passed 108 checks locally and on Totoro with R and testthat.
The test includes 243 partial grids and compares R with the Julia table at
tolerance `1e-12`. The [after-task report](../after-task/2026-12-29-w71-sd-coverage.md)
records adjacent tests and limits. These data check the calculations.
Independent validation still needs a precision target and a compute budget.
