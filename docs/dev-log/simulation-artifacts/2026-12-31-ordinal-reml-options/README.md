# Which thresholds should ordinal REML integrate? (issue 1742)

31 December 2026, Totoro. 96 settings, 600 data sets each: 2, 3 or 5 levels; 10 or 25 groups of 5 or 10 rows; group SD 0.5 or 1; one slope, or five of which two are group-level; even or uneven categories. All options were fitted to the same data sets. No fit was lost; 77 of 288,000 did not converge, all with 2 levels.

| Option in the code | Integrated with the random effects |
|:--|:--|
| `ml` | nothing |
| `slopes` | slopes. This is `glmmTMB::ordinal()` for 3 or more levels |
| `intercept` | slopes and the first cutpoint |
| `all` | slopes, first cutpoint and log gaps. This is drmTMB in PR 2324 |
| `cuts` | as `all`, with a flat measure on the cutpoints (Jacobian added in log-gap coordinates) |

`match.R`: the code gives the same SD and objective as drmTMB (ML and REML) and glmmTMB (ML and REML) for 2, 3 and 5 levels. An independent plain-R version of all five options agreed to 4e-10.

## Results for 3 and 5 levels (`paired.csv`)

Error in the group SD as percent of the true SD, capped at +200%. Monte Carlo standard error of the bias is 0.3 over all settings. Coverage is a likelihood-ratio test at the true SD, nominal 95%.

| Option | Bias | RMSE | Covered | Bias, 10 groups and 5 slopes |
|:--|--:|--:|--:|--:|
| `ml` | -24.3 | 60.1 | 94.0 | -43.3 |
| `slopes` | -9.2 | 60.9 | 95.1 | -3.9 |
| `intercept` | 2.8 | 64.2 | 94.8 | 16.1 |
| `all` | 2.2 | 64.3 | 94.8 | 15.3 |
| `cuts` | 7.4 | 66.3 | 94.0 | 22.9 |

- `all` and `intercept` cannot be told apart in practice: their mean errors differ by less than one point.
- `slopes` has a smaller RMSE with 10 groups and is less biased with 10 groups and 5 slopes. `all` is less biased in the other three group-and-slope combinations. With 25 groups the RMSEs are within about one point.
- `slopes` depends on arbitrary coding. Shifting a predictor or changing the reference level changes the group SD, in glmmTMB too (`centre.R`: 1.034 to 1.040; other data sets moved by up to about 6%). `ml`, `intercept`, `all` and `cuts` do not change.
- With 2 levels, `intercept`, `all` and `cuts` are the same and equal binomial REML in both packages. `slopes` then matches neither package. Some data sets with 2 levels, 10 groups and 5 slopes have no finite REML maximum, so use medians or the capped columns of `summary.csv` there, never its `bias` column.

**Decision (maintainer, 31 December 2026):** keep `all`.

## Can it be improved? A weak penalty on the group SD

Two later runs, 300 data sets per setting. The penalties act on the SD on the logit scale with no Jacobian: `p_hn` is half-normal with scale 2.5, `p_t3` is half-t with 3 df and scale 2.5, both added to `all`. `s_hn` and `s_t3` add them to `slopes`. The penalties were written after the first run above and before their own results.

First test (`runq.R`): 10 or 25 groups, SD 0.5, 1 or 2. Tougher test (`runc.R`): 6, 15 or 40 groups of 3 or 8 rows, SD 0.25, 1.5 or 4, 3, 4 or 6 levels, one or four slopes. Figures are for 3 or more levels, errors capped at +200%; "size of bias" is the mean absolute bias per setting (`final.txt`).

| Option | First test: size of bias | RMSE | Tougher test: size of bias | RMSE |
|:--|--:|--:|--:|--:|
| `ml` | 18.2 | 52.6 | 18.1 | 77.4 |
| `slopes` | 8.7 | 54.9 | 18.1 | 88.6 |
| `all` | 9.2 | 58.8 | 25.7 | 94.2 |
| `p_hn` | 5.7 | 53.3 | 13.8 | 77.4 |
| `p_t3` | 5.8 | 53.5 | 12.9 | 79.9 |
| `s_hn` | not run | not run | 15.3 | 73.7 |
| `s_t3` | not run | not run | 14.0 | 75.8 |

- **Plain `all` lost to plain `slopes` in the tougher test**, on both measures. It was closer in 85 of 216 settings and had the lower RMSE in 38. The advantage in the first table above does not extend to very few groups with several slopes.
- `p_hn` beat `slopes` on both measures in both tests. In the tougher test it was closer in 117 of 216 settings and had the lower RMSE in 153.
- Most of that gain comes from the penalty. With the same penalty on both, `p_hn` has less bias than `s_hn` (152 of 216) but a higher RMSE (lower in 91 of 216).
- `p_hn` never gave an SD above 20. `p_t3` did in 30 fits of the first test and 1,183 of the tougher one, so the half-normal is the safer choice.
- The penalty shrinks very large SDs: at a true SD of 4, `p_hn` is biased by -14%, although its RMSE is 29% against 79% for `slopes`. A reviewer's small run at SD 8 gave -35% to -44%.
- On the variance scale `p_hn` was more biased than `slopes` in the first test, and at SD 0.5 its RMSE was slightly higher.
- More accurate integration over the groups (35-node quadrature, `ordq.cpp`) raised the SD further and did not help. Some of those fits did not converge.
- The two later runs share some random-number seeds, but no data set, because their designs differ.

None of this is in the package. Raw files on Totoro: `~/hsq_work/drm-reml-families/ord/outq/new.rds` and `outc/confirm.rds`.

## Limits

One random intercept, logit link, two starting values per fit. No interval was built; coverage is a test at the true value. Slope standard errors and cutpoints were not studied. The raw file is on Totoro: `~/hsq_work/drm-reml-families/ord/out/full.rds`.
