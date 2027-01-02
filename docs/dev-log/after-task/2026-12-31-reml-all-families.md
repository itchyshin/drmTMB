# After-task: `REML = TRUE` for every one-response family (issue 1742)

## 1. Goal

One REML switch for every one-response family, as glmmTMB has, with each label set by a simulation.

## 2. Implemented

- The family gate in `drmTMB()` now stops only two-response non-Gaussian models.
- `drm_validate_reml_spec_nongaussian()` accepts any model with an ordinary `mu` random effect. It refuses structured effects, random effects in other parameters, and models with no `mu` random effect.
- `cumulative_logit()` integrates its thresholds as well as the slopes, because the thresholds carry the intercept. `drm_fit_df()` still counts them.
- `print()` and `summary()` say that a non-Gaussian REML fit is approximate. They add "experimental" unless the model has a shape that passed the labelling simulation (`drm_reml_shape_simulated()`).
- `cumulative_logit()` with `REML = TRUE` accepts the existing Gamma penalty on one or two random-intercept SDs, off by default. The fit has `estimator = "MAP"` and `REML = TRUE`.
- No C++ changed.

## 3a. Decisions and Rejected Alternatives

- Only mean coefficients are integrated, as in glmmTMB. Integrating scale, shape or zero-inflation coefficients would be a different estimator with no comparator.
- For ordinal models the thresholds are integrated, unlike in glmmTMB, because otherwise a two-level model would not equal binomial REML.
- The ordinal penalty reuses the Gamma row of the prior table. A half-normal did about equally well in simulation but would have needed a new density. Ordinal ML with a penalty stays closed because it was not simulated.
- The label follows the fitted model, not the family name (maintainer, 31 December 2026: "only what we tested"), because binomial data pass with 8 or more trials and fail for yes/no data. The simulation judged the group SD, also the maintainer's choice; on the variance scale no model passed.
- Structured effects stay closed. They need their own comparison and their own simulation.
- Fixed-only models stay closed for non-Gaussian families. For Poisson and binomial nothing would be left to estimate.

## 4. Files Touched

`R/drmTMB.R`, `R/methods.R`, `R/mspl-estimator.R`, `R/profile.R` (help text), two help pages, three articles, `news/`, designs 01, 224, 257 and 261 (by its generator), `known-limitations.md`, the skip census (by its generator), the new `test-reml-all-families.R`, and the older tests that asserted the former refusals.

## 5. Checks Run

See `docs/dev-log/check-log.d/2026-12-31-reml-all-families.md`.

## 6. Tests of the Tests

The new file was first run by accident against a build of unchanged main: every block that fits a non-Gaussian model failed there. glmmTMB is the outside judge for 19 models. The ordinal threshold rule has its own check: a two-level ordinal model must equal binomial REML in likelihood, SD and intercept.

## 7a. Issue Ledger

Issue 1742: the labelling simulation has run (`docs/dev-log/simulation-artifacts/2026-12-31-reml-label-plan/RESULTS.md`). The issue stays open until the pull request is merged. No issue was opened, closed or commented on.

## 8. Consistency Audit

`R/`, `tests/`, `vignettes/`, `news/` and `docs/design/` were searched for statements that REML is Gaussian-and-binomial only. Current-state statements were updated. Dated measurements were left as measured, with a note where a reader could be misled.

## 9. What Did Not Go Smoothly

The first build on Totoro failed because the Mac's archive tool added hidden `._` files to `src/`. Two old bivariate Student-t tests now stop at the unsupported `mu1` name, before the REML check, so their expected message changed.

## 10. Known Residuals

- Interval coverage is unknown for every non-Gaussian family.
- With 10 groups, yes/no data gave a larger RMSE under REML than under ML (ratio 1.18 to 1.22 with estimates capped at 3 times the true SD).
- Under REML the mean coefficients have standard errors but no Wald or profile interval. This was already so for Gaussian and binomial REML.
- `skew_normal()` and `zero_one_beta()` have no outside comparator here.
- Ordinal REML is not glmmTMB's: glmmTMB leaves the thresholds out. On one data set the group SD was 0.257 (ML), 0.260 (glmmTMB REML) and 0.310 (drmTMB REML). Integrating the cutpoints themselves, without the log-gap coordinates, gave 0.328. A simulation of these choices is in `docs/dev-log/simulation-artifacts/2026-12-31-ordinal-reml-options/`; the maintainer kept the present choice on 31 December 2026. With 10 groups and five slopes it overshoots by 15%, and in a later, tougher simulation it had more bias and a higher RMSE than leaving the thresholds out. A half-normal penalty on the group SD improved both; it is not in the package.
- The default percentile bootstrap of a REML fit refits by ML (documented in `?confint.drmTMB`).
- A `mu` column that is non-zero only in zero-weight rows stops with an unclear gradient error under REML.

## 11. Team Learning

Copy source trees from a Mac with `COPYFILE_DISABLE=1`.

## 12. Cross-Product Coverage

- REML covers: 19 family and model combinations in the native engine, complete responses, ordinary `mu` random effects.
- REML does NOT cover: structured effects, random effects in `sigma`, `zi`, `hu` or `nu`, `sd()` formulas, priors other than the ordinal Gamma SD penalty, `penalty`, MSPL, explicit missing-data engines, two-response non-Gaussian models, or new `engine = "julia"` routes.
