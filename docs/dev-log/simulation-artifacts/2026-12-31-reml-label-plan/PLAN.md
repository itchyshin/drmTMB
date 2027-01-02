# Plan: which families can lose the "experimental" label for REML (issue 1742)

31 December 2026. **Done: the results are in `RESULTS.md`.** Decision by the maintainer before the full run: judge the group SD, and report the variance beside it. The rule and details below were fixed before that run started, and clarified once before its results were read.

**Question.** For a model with one random intercept, does `REML = TRUE` estimate the group SD better than ML when groups are few?

**Pass rule (fixed on 14 November, issue 1742).** Against ML, REML must cut the absolute bias of the variance component at 10 and at 25 groups, keep RMSE within 10% of ML, and converge in at least 99% of fits. A family that fails is still offered and stays experimental.

## The choice of scale: SD

The rule says "variance component" and does not name a scale. The scale decides the result. Gaussian REML is exact and standard, yet at 10 groups its RMSE is 5% lower than ML's for the SD and about 20 to 25% higher for the variance, so it would fail the rule on the variance scale.

So the SD is judged, which is what drmTMB reports, and the variance-scale result is printed beside it.

## Details fixed before the run

1. **Averages.** At each number of groups: the mean over 12 settings of the size of the bias, and the pooled RMSE, both as percent of the truth. All parts must pass at 10 and at 25 groups.
2. **Runaway estimates stay in.** Estimates are capped at 3 times the true SD, and again at 10 times; a family must pass under both. The variance figures use the 3-times cap only. An SD above 10 times the truth also counts as a failed fit.
3. **Converged** means optimiser code 0, or an SD at zero where a restart returns to the same likelihood (within 0.001). The 99% is for REML, over the 12 settings at each number of groups, and its Monte Carlo limit must clear 99% too.
4. **Random error.** One-sided 95% Monte Carlo limits from paired data. If a limit crosses the line, the family is "undecided". It then gets 2,000 more data sets once, and is decided on all 3,000 at 97.5%.
5. **Settings where REML is clearly worse.** A setting counts if the lower limit of its SD-scale RMSE ratio is above 1.10. They are always published. A pass with such a setting is reported with that setting named.
6. **What a pass means.** With one random intercept, averaged over these settings, REML had less bias in the group SD and an RMSE within 10% of ML. It says nothing about intervals, random slopes, structured effects or the ordinal penalty.

No correction is made for testing 21 models: each must pass every part at both numbers of groups.

## Design

10 or 25 groups; 5 or 20 rows a group; true SD 0.3, 0.6 or 1.2; one slope, or five slopes of which two are group-level. That is 24 settings, 1,000 data sets each, ML and REML on the same data: 504,000 data sets and 1,008,000 fits. Seeds differ from the pilot's.

**21 models.** Gaussian (control); yes/no data with logit, probit and rare events; binomial of 8; Poisson with a mean near 3 and near 0.6; NB2, and its zero-truncated, hurdle and zero-inflated forms; zero-inflated Poisson; Gamma; beta; beta-binomial; zero-one beta; lognormal; Student t; skew-normal; Tweedie; ordinal with 4 levels.

Also recorded, outside the rule: whether a 95% likelihood-ratio test covers the true SD, the share of zero estimates, warnings and time.

## Pilot (40 data sets a setting, `pilot.txt`)

20,160 data sets took 3.5 minutes on 90 cores, with no errors. **These are warnings, not results.**

- On the SD scale 17 of 21 models would pass. The four that would not are yes/no data (logit, probit, rare events) and ordinal. All four have too large an RMSE at 10 groups.
- On the variance scale 1 would pass, 3 are undecided and 17 would fail, Gaussian among them.
- The likelihood-ratio test covered the true SD in 95% of REML fits and 90% of ML fits at 10 groups.

## Check against published results

Binary scenario 3 of Maestrini, Hui and Welsh, 500 data sets (`published-check.R`), bias (RMSE) on the variance scale:

| | ML, published | ML, here | REML, published | REML, here |
|:--|--:|--:|--:|--:|
| Intercept variance | -0.225 (0.295) | -0.223 (0.295) | 0.109 (0.334) | 0.113 (0.340) |
| Slope variance | -0.069 (0.333) | -0.053 (0.320) | 0.085 (0.430) | 0.108 (0.426) |

The differences are within random error. Two details are inferred for scenario 3: that the ten extra predictors vary between clusters, which the paper states for scenario 2, and that their coefficients are zero.

## Time

About 90 minutes on 90 to 100 Totoro cores, by scaling the pilot. If every model needed the top-up it would take 3 hours more, so more than three top-up models means a new estimate first. The run saves in small pieces and can resume. Stop and report if it passes 2.5 hours.

## Review

Two independent reviewers read the plan and code before the final pilot. They found data sets that could vanish silently, zero estimates counted as failures, a runaway rule that favoured REML, and no code for the rule. All are fixed here. ML recovered the true SD in all 21 models with very large samples. The Gaussian control agrees with a reviewer's near-exact calculation (RMSE ratio 0.95 against 0.943 and 0.952).

Two fresh reviewers then checked the repaired code while the full run was going and before any of its results were read. One wrote the rule again from this plan alone: all 21 pilot labels agreed on both scales. The other killed workers and parents on purpose: no data set was lost or changed. They led to three edits, made before the results were read: the wording of the cap (the plan said errors, the code capped estimates), the definitions in points 3 and 5, and a stricter check of zero estimates in `verdict.R`. None changes a pilot label.

Known limits: `zi_nbinom2()` sometimes has two solutions, and the default fit is used because users get that; beta values are clipped at 1e-6, which touches about 0.1% of them at SD 1.2.
