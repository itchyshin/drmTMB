# Interval coverage gaps: results (2026-12-23)

Plan and pass bands: `2026-12-23-interval-coverage-gaps-campaign-plan.md`. Full tables: `simulation-artifacts/2026-12-23-interval-coverage-gaps/full-tables.txt` and `full-summary.csv`. No capability claim changes until the D-43 gate.

## Run
36 cells, 845,000 rows, 340 files, full replicate counts, no duplicate keys, no non-converged fits. 10 ML profile intervals have no bounds (counted as misses). Monte Carlo error is about 0.6 points in block A and B (2,000 replicates) and about 1 point in block C (1,000).

Pass: 93 to 97%. Fail: below 92.5% or above 97.5%. Borderline between. More than 5% infinite intervals: uninformative.

## 1. `sigma` intercept at small n (block A), coverage %

| family | n | ML Wald | ML profile | REML Wald | REML profile |
|---|---|---|---|---|---|
| gaussian | 30 | 89.2 | 91.7 | 93.3 | 93.7 |
| gaussian | 50 | 91.8 | 93.1 | 94.3 | 94.7 |
| gaussian | 100 | 94.0 | 94.4 | 94.8 | 95.0 |
| gaussian | 200 | 93.8 | 94.3 | 94.5 | 94.5 |
| gamma | 30 | 88.2 | 90.6 | not fitted | not fitted |
| gamma | 50 | 91.1 | 92.0 | not fitted | not fitted |
| gamma | 100 | 93.7 | 94.7 | not fitted | not fitted |
| gamma | 200 | 94.3 | 94.8 | not fitted | not fitted |
| lognormal | 30 | 89.8 | 92.6 | not fitted | not fitted |
| lognormal | 50 | 91.1 | 93.0 | not fitted | not fitted |
| lognormal | 100 | 93.4 | 93.8 | not fitted | not fitted |
| lognormal | 200 | 94.3 | 94.7 | not fitted | not fitted |
| beta | 30 | 89.7 | 91.8 | not fitted | not fitted |
| beta | 50 | 91.5 | 92.2 | not fitted | not fitted |
| beta | 100 | 93.0 | 93.7 | not fitted | not fitted |
| beta | 200 | 95.2 | 95.3 | not fitted | not fitted |

The default Wald interval fails at n = 30 and at n = 50 in all four families (88.2 to 91.8%). It passes from n = 100. Profile intervals are higher by 0.1 to 2.8 points and still fail for some families at n = 30 and 50. REML (gaussian only) passes at every n.

## 2. `(1 | g)` standard deviation (block B), coverage %

| true sd | G | per group | ML Wald | ML profile | REML Wald | REML profile |
|---|---|---|---|---|---|---|
| 0.25 | 5 | 5 | 98.5 (41% infinite) | 94.6 | 98.0 (30% infinite) | 97.6 |
| 0.25 | 5 | 10 | 99.6 (21% infinite) | 89.6 | 99.3 (15% infinite) | 97.0 |
| 0.25 | 10 | 5 | 98.8 (19% infinite) | 93.5 | 98.1 (14% infinite) | 96.2 |
| 0.25 | 10 | 10 | 99.1 | 92.2 | 98.8 | 95.3 |
| 0.25 | 20 | 5 | 98.5 (6% infinite) | 93.8 | 97.8 | 95.2 |
| 0.25 | 20 | 10 | 98.1 | 93.5 | 97.0 | 94.2 |
| 0.25 | 40 | 5 | 98.0 | 94.2 | 97.2 | 94.9 |
| 0.25 | 40 | 10 | 97.2 | 95.2 | 97.0 | 95.5 |
| 0.5 | 5 | 5 | 98.8 (14% infinite) | 87.5 | 99.3 (9% infinite) | 93.8 |
| 0.5 | 5 | 10 | 98.4 | 88.1 | 99.6 | 93.2 |
| 0.5 | 10 | 5 | 98.5 | 91.5 | 98.5 | 94.2 |
| 0.5 | 10 | 10 | 94.0 | 93.1 | 96.5 | 95.0 |
| 0.5 | 20 | 5 | 95.5 | 93.0 | 96.9 | 94.2 |
| 0.5 | 20 | 10 | 93.7 | 94.0 | 95.0 | 95.0 |
| 0.5 | 40 | 5 | 95.0 | 94.3 | 95.9 | 95.0 |
| 0.5 | 40 | 10 | 94.9 | 95.2 | 95.5 | 95.7 |

Default Wald often over-covers (up to 99.6%), in most cells with few groups or a true SD of 0.25, often with an infinite upper bound; those rows are uninformative. Not always: 10 groups of 10 at SD 0.5 gave 94.0%. ML profile under-covers in most cells at G = 5 and 10 (down to 87.5%), mostly because the truth lies above the upper bound. REML profile passed in 15 of 16 cells; one was too high (97.6%, above the 97.5% fail limit) and never gave an infinite bound.

The `mu` intercept is also low with few groups (mean over cells, ML Wald / profile): G = 5 84.6 / 89.1, G = 10 90.6 / 93.0, G = 20 92.7 / 94.0, G = 40 93.8 / 94.4.

## 3. Bootstrap with 199 refits (block C), `sd:mu:(1 | g)`

| n | G | percentile | basic | ML Wald | basic: share with upper > 10 x truth | basic: median width |
|---|---|---|---|---|---|---|
| 50 | 10 | 81.0 | 93.0 | 98.8 | 64% | 7.66e+03 |
| 125 | 25 | 88.7 | 96.0 | 97.7 | 8% | 0.556 |
| 250 | 50 | 92.6 | 95.7 | 95.8 | 0% | 0.317 |

Percentile under-covers the SD (81.0, 88.7, 92.6%). Basic covers 93.0 to 96.0%, but at 10 groups 64% of its upper bounds are more than 10 times the truth (median width in the thousands), so it is not a usable fix there. At 50 groups it is usable.

## Other findings
- A Gaussian fit with `REML = TRUE` gives no Wald or profile interval for `mu` coefficients (status `wald_unavailable`; profile not offered). Seen in the pilot with `sigma ~ z`; checked afterwards with `sigma ~ 1`, `sigma ~ z` and `sigma` omitted, with and without `(1 | g)`. The full run did not request them.
- Small-sample coverage of location-scale scale parameters: we found no published few-group result in a limited search; that is not evidence that none exists.

## Limits
One covariate per parameter, x and z independent standard normal, one true value of each coefficient, balanced groups, gaussian only for blocks B and C. Not covered: slopes, correlations, structured effects, `rho12`, `meta_V`, near-zero SD below 0.25.

## Where
Raw files: `covgap-totoro/all/` on Totoro (340 files; block A also in `covgap-full/raw/` on rorqual). drmTMB `508e262b0`; R 4.5.0 on rorqual (block A), R 4.6.1 on Totoro (B, C); cross-host check agreed to 1.3e-10.
