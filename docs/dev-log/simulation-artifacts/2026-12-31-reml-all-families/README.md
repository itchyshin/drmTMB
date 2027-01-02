# REML = TRUE for every one-response family: scratch check and pilot (issue 1742)

31 December 2026, Totoro, R package build of unchanged `main` with the REML gate opened in memory. No package code changed yet.

1. `fam.R`, `fam2.R`: one data set per model, `drmTMB(REML = TRUE)` against `glmmTMB(REML = TRUE)`.
   The existing switch (move `beta_mu` into TMB's `random` set) gives glmmTMB's group SD to 1.4e-5 or better
   (most to 1e-7) and its restricted log-likelihood to 1.6e-8, for every model both packages fitted.
   Skew-normal has no valid comparator here: glmmTMB did not converge.
   `cumulative_logit()` also needs its thresholds (`theta_ord`) in the random set, because the intercept lives there.
   With them, a two-level ordinal model reproduces binomial logit REML. No comparator was used for `zero_one_beta()`.
2. `pilot.R`, `pilot.csv`, `summary.csv`: 200 data sets per row, 10 or 25 groups of 10 rows, true group SD 0.6,
   five slopes of which two are group-level. `bias_*` is percent of the true SD.

This is a pilot, not the labelling simulation of issue 1742: one SD, one group size, no interval coverage.
