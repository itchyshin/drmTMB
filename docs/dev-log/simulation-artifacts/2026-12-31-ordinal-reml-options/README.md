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

## Limits

One random intercept, logit link, two starting values per fit. No interval was built; coverage is a test at the true value. Slope standard errors and cutpoints were not studied. The raw file is on Totoro: `~/hsq_work/drm-reml-families/ord/out/full.rds`.
