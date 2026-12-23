# Interval coverage gaps: campaign plan (ADEMP)

Date: 2026-12-23. Base: origin/main `508e262b0` (drmTMB 0.9.0). Written before any pilot result.
Framework: ADEMP (Morris, White & Crowther 2019, Stat. Med. 38:2074). Reporting: Williams et al. 2024 (MEE 15:1926).

## Gap ranking (by how often ordinary users hit the route)

| rank | route | best evidence on main | status |
|---|---|---|---|
| 1 | default Wald interval for `sigma` coefficients at small n (gaussian, gamma, lognormal, beta) | gaussian n=50: 90.4% (500 reps, not gated), `sweep-oct16/t2`; other families at small n: no campaign found | partial |
| 2 | ordinary `(1 \| g)` SD, default Wald, few groups | G=20, n=1000: 92.4%; G=20, n=50: 99.0%; profile on complete data unmeasured | partial |
| 3 | parametric bootstrap, `bootstrap_interval = "basic"` | none (roxygen says so); percentile RE SD 0.871 (`design/246`) | unmeasured |
| 4 | predictor-dependent `rho12`, row-wise `confint(newdata=)` for `sigma`/`rho12` | none | unmeasured |
| 5 | `meta_V` heterogeneity profile interval | none for profile; Wald often `[0, Inf]` | partial |

Gaps 4 and 5 are not in this campaign.

## A. Aims
1. (Primary) Measure coverage of nominal 95% Wald and profile intervals for `mu` and `sigma` coefficients at n = 30 to 200.
2. (Primary) Measure coverage of the `(1 | g)` SD interval (Wald, profile; ML and REML) with 5 to 40 groups.
3. (Secondary) Compare percentile and basic bootstrap coverage.

## D. Data-generating mechanisms
x, z ~ N(0,1) independent. eta_i = mu0 + mu1 x_i + u_g[i]; log sigma_i = s0 + s1 z_i.
Gaussian: y ~ N(eta, sigma^2). Lognormal: log y ~ N(eta, sigma^2). Gamma: mean exp(eta), CV sigma.
Beta: mean plogis(eta), precision 1/sigma^2, y clipped to [1e-10, 1 - 1e-10].
(mu0, mu1, s0, s1) = (1, 0.5, -0.5, 0.4); beta (0.2, 0.5, -1, 0.3).

| block | cells | factors | full reps |
|---|---|---|---|
| A | 16 | family x n in {30, 50, 100, 200}; `bf(y ~ x, sigma ~ z)` | 2000 |
| B | 16 | G in {5,10,20,40} x n per group {5,10} x sd(g) {0.25,0.5}; gaussian, `bf(y ~ x + (1 \| g), sigma ~ z)` | 2000 |
| C | 4 | `bf(y ~ x, sigma ~ 1)` n=100; `bf(y ~ x + (1 \| g), sigma ~ 1)` G in {10,25,50}, 5 per group, sd 0.5; log sigma -0.4 | 1000 |

Seeds: 20261223 + cell_id x 100000 + replicate. All arms in a replicate share the data set.

## E. Estimands
The true values above for `fixef:mu:*`, `fixef:sigma:*` and `sd:mu:(1 | g)`.

## M. Methods
Blocks A and B: `confint()` default (Wald) and `method = "profile"`; gaussian also under `REML = TRUE`.
Block C: ML bootstrap, R = 199, percentile and basic built from the same refits.

## P. Performance measures and pass bands (fixed now)
- Coverage = share of **all attempted** replicates whose interval contains truth. A failed fit or a missing bound counts as not covering. Coverage among usable intervals is reported beside it.
- Lower-tail and upper-tail miss rates; share of intervals with an infinite bound; median finite width; non-convergence count.
- MCSE = sqrt(p(1-p)/n): 0.49 points at n = 2000, 0.69 at n = 1000.
- **PASS**: coverage in [93%, 97%]. **FAIL**: below 92.5% or above 97.5%. **BORDERLINE**: between.
- A row with more than 5% infinite bounds is reported as "uninformative" whatever its coverage.
- No capability claim changes from this run without the D-43 gate.

## Compute
DRAC rorqual, `def-snakagaw_cpu`, one core per array task, `OPENBLAS_NUM_THREADS=1`.
Raw per-task `.rds`: `rorqual:/scratch/snakagaw/covgap/` (purged after about 60 days; summaries are copied out).
`/project` is at its file-count limit and is not written to.

## Pilot
Same code and cells: 50 replicates per cell in A and B, 10 in C (seeds are the first replicates of the full run).
It measures time per replicate, failure rates and whether every arm returns bounds. It is too small to judge coverage.

## Williams self-audit
Aims, DGP, estimands, methods, measures: above. Software: drmTMB `508e262b0`, R 4.5.0, `sessionInfo()` saved with results.
Code: `simulation-artifacts/2026-12-23-interval-coverage-gaps/`. Seeds: above. Failures: counted, not dropped.
MCSE: reported for every coverage. Worked example on real data: not part of this run.

## Pilot (2026-12-23, rorqual job 30089482; after the bands above were committed)

36/36 array tasks completed; slowest 25 min 44 s; about 3.7 core-hours. 24,450 rows, 0 non-converged fits.
Summary: `pilot-summary.csv`. 50 replicates per cell (10 in C), so per-cell MCSE is about 3 points: **no coverage verdicts**.

- Under `REML = TRUE` with `sigma ~ z`, `mu` coefficients get no interval (Wald `wald_unavailable`; profile
  "not ready for direct profiling"). 4,000 of 4,000 such rows, blocks A and B. Flagged to the user, not silent.
- The `(1 | g)` SD Wald interval is often infinite with few groups (54% of rows at G = 5, sd 0.25, ML).
- No ML arm lost a bound in block A (no errors, no infinite intervals).
- Bootstrap: some rows used 198 or 199 of 199 refits.

## Amendment before the full run (bands unchanged)
1. REML arms target only `sigma` coefficients and `sd:mu`; `mu` rows are recorded as not offered, not as misses.
2. Each cell is split into chunks of 200 replicates (slowest cell is about 17 core-hours; slowest chunk about 1.7 h).
3. Full run: 340 one-core tasks, `--time=03:00:00`, about 160 core-hours.

## Amendment 2 (2026-12-23, made after seeing the pilot; pass bands unchanged)
1. Bootstrap seed is now replicate seed + 1e9. It reused the data-generating seed, so early bootstrap draws reused the data's random numbers. Data seeds are unchanged.
2. A failed fit in block C is now recorded under `ML_wald`, `ML_boot_percentile` and `ML_boot_basic`, so it counts in the bootstrap denominators.
3. The summariser also reports, for SD targets, the share of intervals with upper bound above 10 x truth (descriptive only).
Pilot block C bootstrap rows are not reused. Full run approved by the coordinating session under Shinichi's delegation ("Yes, if sound"), for this run only.
Full-run results and logs go to `rorqual:/home/snakagaw/covgap-full/` (scratch and project are at their file limits). Results are written to a temporary name, read back, then renamed.

## Amendment 3 (2026-12-23 about 08:30): where cells ran
| cells | tasks | host | R | TMB | raw |
|---|---|---|---|---|---|
| block A (1-16) | 0-159, job 30090893 | rorqual | 4.5.0 | 1.9.27 | `~/covgap-full/raw` |
| blocks B, C (17-36) | 160-339 | totoro, GNU parallel, 80 jobs | 4.6.1 | 1.9.27 (private library) | `~/covgap-totoro/raw` |

drmTMB `508e262b0` on both. Moved because rorqual ran only about 9 tasks at once. Before the move, cells 17 and 34, replicates 1-2, gave the same bounds, statuses and convergence on both hosts (largest relative difference 1.3e-10, bootstrap included). Tasks 160-339 were cancelled on rorqual and none had produced a file there.

A first cross-host run on Totoro used drmTMB 0.7.0 because `~/.Renviron` overrides `R_LIBS_USER`; it was caught by the comparison and discarded. The runner script now pins the library and checks the version. The same override sent a TMB 1.9.27 install into the shared `~/R/lib`; it was restored to 1.9.25.
