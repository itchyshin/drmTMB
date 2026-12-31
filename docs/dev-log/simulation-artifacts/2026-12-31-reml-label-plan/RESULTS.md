# Results: which families can lose the "experimental" label for REML

31 December 2026. The rule and design are in `PLAN.md`. The maintainer then decided to drop "experimental" only for tested model shapes. `drm_reml_shape_simulated()` in `R/methods.R` holds the resulting rule.

## Answer

On the group SD, 17 of the 21 models pass and 4 fail. None is undecided, so no top-up was run.

- **Pass:** Gaussian (control), binomial with 8 trials, Poisson (mean near 3 and near 0.6), zero-inflated Poisson, NB2, zero-truncated, hurdle and zero-inflated NB2, Gamma, beta, beta-binomial with 8 trials, zero-one beta, lognormal, Student t, skew-normal, Tweedie.
- **Fail:** yes/no data with logit, with probit and with rare events; ordinal with 4 levels.

In the 17 passing models REML had less bias than ML in all 408 settings. With 10 groups the average bias fell from 17 to 29% of the true SD under ML to 4 to 10% under REML. The largest pooled RMSE ratio was 1.03 (hurdle NB2, 10 groups).

## Why four models fail

With 10 groups, REML gives very large SDs more often than ML in these models. That raises its RMSE by more than 10%.

| Model, 10 groups | RMSE ratio, estimates capped at 3 times the true SD | Same, at 10 times | REML estimates above 3 times the truth (ML) |
|:--|--:|--:|--:|
| Yes/no, logit | 1.18 | 1.61 | 7.2% (1.5%) |
| Yes/no, rare events | 1.21 | 1.92 | 12.7% (3.1%) |
| Yes/no, probit | 1.22 | 1.51 | 4.9% (0.9%) |
| Ordinal, 4 levels | 1.09 | 1.20 | 3.2% (0.8%) |

- **Ordinal is close.** It passes at the 3-times cap and fails at the 10-times cap. One setting (10 groups, 5 rows, SD 0.3, five slopes) makes the difference.
- **With 25 groups** all but rare events pass, and rare events fail only at the 10-times cap (1.13).
- **Rare events** also miss the 99% convergence rule with 10 groups (97.3%).
- The caps were fixed in advance. With a cap of 2 times, all four would pass on bias and RMSE, so the failures are about the large estimates and nothing else.

## Two extra runs

The label looks at the fitted model, so it needed evidence on shapes the main run left out. Both runs used the same rule, 1,000 data sets per setting and new seeds. They were planned after the main results were known.

- **More trials (`trials.R`, 5 models, 120,000 data sets):** binomial with 20 trials, with 8 to 30, and with 8 trials and rare events; beta-binomial with 20 and with 8 to 30. All five pass. With 10 groups, average bias falls from 17 to 24% (ML) to 3 to 6% (REML).
- **Unequal groups (`unequal.R`, the 17 passing models, 408,000 data sets):** group sizes vary widely around a mean of 5 or 20 rows, with one row at least. Models have no slope or five, and the count, Gamma and Tweedie models have an offset. REML has less bias in all 408 settings, and the largest pooled RMSE ratio is 1.03 with 10 groups.
  - 15 models pass. The two zero-inflated models pass on bias and RMSE but are undecided on convergence, and the planned top-up to 3,000 data sets left them so (99.05% with 10 groups; the rule needs its limit to clear 99%).
  - Their failures are in small groups. With 5 rows on average 98.4% converge with 10 groups, which fails; with 20 rows 99.7%, which passes on every count. The label therefore asks zero-inflated models for 20 rows per group. This split was chosen after seeing the results, and it only makes the label stricter.

## On the variance scale

20 models fail and skew-normal is undecided; none passes at both numbers of groups. Gaussian REML, which is exact, fails too (RMSE ratio 1.23 with 10 groups). Any claim must therefore say "group SD".

## Outside the rule

A 95% likelihood-ratio test covered the true SD in 94.7% of REML fits and 89.2% of ML fits with 10 groups, and in 95.0% and 92.9% with 25. This is evidence about that test, not about the intervals the package prints.

## Limits

The results cover one random intercept in `mu`, 10 or 25 equal groups, 5 or 20 rows a group, a true SD from 0.3 to 1.2, and constant other parameters. The extra runs add unequal groups and up to 30 trials. **Not tested:** cloglog; grouped probit; 1 to 7 trials for beta-binomial, and 2 to 7 for binomial; other numbers of ordinal levels; random slopes; several random terms; predictors in `sigma`, `zi`, `hu` or `nu`; the ordinal penalty.

Four settings of passing models have an RMSE ratio of 1.10 to 1.12 at the 10-times cap: hurdle NB2 (two), zero-inflated NB2 and Poisson with a low mean. All have 10 groups, 5 rows and five slopes.

## Checks

- 1,008,000 fits in 67 minutes on 100 Totoro cores; no fit errors and no lost data sets.
- A second scoring script, written from the plan alone, gives the same 21 labels. It caps the error, not the estimate, so its ratios differ for the failing models.
- A fresh reviewer refitted 420 data sets and matched the saved estimates exactly, recomputed every row, and found that no pass depends on one setting or on the cap.
- For 18 models `glmmTMB` gave the same SDs within 0.2% of the truth on a sample. It could not fit two models. For skew-normal it often differed, with a lower log-likelihood than drmTMB.
- 132 ML skew-normal fits (none under REML) ended at an SD of zero with a warning code. They stay in as zeros; the label is the same without them.

## Files

`verdict.txt` (the rule), `settings.csv` (every setting), `detail.txt`, and the scripts. `trials.txt`, `unequal.txt`, `unequal-topup.txt` and their `-settings.csv` files are the same for the extra runs. The raw results stay on Totoro in `~/hsq_work/keep-reml-labels/`: `main.rds`, md5 `a8d073dd0fcb9472c3bc528ae7c57311`; `trials_main.rds`, md5 `e0c7d08b563a2169be619c659521a7b2`; `uneq_main.rds`, md5 `215e0a6594bfc40f1d8f0ca7115a2fd8`; `uneq_top_pooled.rds`, md5 `cd62a1d9fbc3fce0314d7063311ae5e2`. Package code: commit `c7ad83619` of this branch.
