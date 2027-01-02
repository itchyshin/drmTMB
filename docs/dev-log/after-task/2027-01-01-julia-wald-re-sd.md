# After-task: Wald random-effect SD and correlation rows in `confint.drmTMB_julia()`

## 1. Task goal

Make `confint.drmTMB_julia(method = "wald")` emit the same ordinary random-effect SD rows (`sd:mu:(1 | g)`, `sd:sigma:(1 | g)`) and correlated Gaussian random-slope SD and correlation rows (`sd:mu:(1 + x | g):(Intercept)`, `sd:mu:(1 + x | g):x`, `cor:mu:cor((Intercept),x | g)`) as native `confint.drmTMB()`, using the bridge working-scale covariance and delta method so Wald intervals clear `PARAM_COVERAGE_DIFF` on actions 7 and 8 (Refs #544, Refs #1142).

## 2. Files changed

- `R/julia-bridge.R`: added `drm_julia_full_bridge_params()`, `drm_julia_wald_re_targets_with_var()`, and `drm_julia_wald_re_targets()`, wired them into `drm_julia_wald_confint()` with matching boundary (`wald_at_boundary`) and non-finite (`wald_nonfinite`) checks, and updated the roxygen description for `confint.drmTMB_julia`.
- `R/profile.R`: included `drm_julia_wald_re_targets(object)` in `drm_julia_profile_target_union()` so `profile_targets()` lists these Wald-only targets as `profile_ready = FALSE` (`missing_tmb_parameter`), giving an informative refusal if passed to `method = "profile"`.
- `man/confint.drmTMB_julia.Rd`: synchronized the `method = "wald"` description with `R/julia-bridge.R`.
- `tests/testthat/test-julia-wald-re-sd.R`: new TDD test suite covering offline synthetic ML, REML, correlated random-slope delta method, unavailable `vcov`, boundary flags, `sigma ~ (1 | g)`, structured `phylo()` non-regression, and live Julia vs native TMB parity on Gaussian `(1 | g)` ML, `(1 | g)` REML, and `(1 + x | g)` ML.
- `inst/extdata/env-skip-census.tsv`: regenerated via `tools/write-env-skip-census.R` (2272 skip call sites).
- `news/julia-wald-re-sd.md`: single-bullet news fragment (`NEWS.md` untouched).
- `docs/dev-log/check-log.d/2027-01-01-julia-wald-re-sd.md`: per-slice check-log shard.

## 3. Mathematical and implementation contract

- Ordinary `(1 | g)` and `(0 + x | g)` terms on `mu` (and `(1 | g)` on `sigma`): DRModels.jl returns working log-SD parameters `resd_<g>` (or `resd_<g>:<var>`, `resd_<g>_logsigma`) and their variance in `object$bridge$vcov`. Intervals are formed on the log-SD scale and back-transformed with `exp()`, matching native `log_sd_mu` / `log_sd_sigma`.
- Ordinary Gaussian correlated `(1 + x | g)` on `mu`: DRModels.jl parameterizes the 2x2 covariance block via log-Cholesky coordinates `recov_<g>:L11`, `recov_<g>:L22`, `recov_<g>:L21` with `L = [[exp(L11), 0], [L21, exp(L22)]]`.
  - Intercept SD: `log(sd_intercept) = L11`, variance `V[L11, L11]`, back-transform `exp()`.
  - Slope SD: `log(sd_slope) = 0.5 * log(L21^2 + exp(2 * L22))`, delta-method gradient `(exp(2 * L22) / s^2, L21 / s^2)` against the 2x2 `(L22, L21)` block of `object$bridge$vcov`, back-transform `exp()`.
  - Correlation: `rho = L21 / sqrt(L21^2 + exp(2 * L22))` on native working scale `eta = atanh(rho / DRM_RE_CORR_GUARD)`, cancellation-free delta-method gradient against `(L22, L21)`, back-transform `DRM_RE_CORR_GUARD * tanh()`.
- At the optimum the gradient vanishes, so the log-Cholesky delta-method covariance matches native TMB's direct `(log_sd_mu[1], log_sd_mu[2], eta_cor_mu)` `sdreport` covariance to about `1e-7` relative.

## 4. Verification summary

- TDD red phase on Totoro before editing `R/`: 0 pass, 29 fail, 2 error, 1 live skip.
- TDD green and regression suites on Totoro (Julia 1.10.12, `OPENBLAS_NUM_THREADS=1`, 1 core): 876 pass, 0 fail, 0 error across 9 test files (`test-julia-wald-re-sd.R` 79/79, `test-julia-bridge.R` 158/158, `test-julia-biv-inference.R` 57/57, `test-julia-conditional-components.R` 49/49, `test-julia-family-cumulative_logit.R` 145/145, `test-julia-inference.R` 175/175, `test-julia-binomial-sd.R` 44/44 + 5 live skips, `test-julia-gate-vs-engine.R` 166/166, `test-julia-registry-vs-comparison.R` 3/3 + 1 empty skip).
- Companion `DRModels.jl` `tools/parity_intervals.R` 3-cell run on Totoro against this build (`drmtmb_code_hash = dcd889aab9cd8c433d67c87c56767c7d872f2e343f17bc9aef999d4ed23b980c`): all three cells moved from Wald `PARAM_COVERAGE_DIFF` (`only_tmb = 1` or `3`) to Wald `INTERVAL_PASS` (`only_tmb = 0`, `only_julia = 0`, max relative diff `2.35e-07`).

## 5. Scope, boundaries, and neighbourhood checks

- Structured terms (`phylo`, `relmat`, `animal`, `spatial`) and Bernoulli `recov_<g>:atanh_rho` blocks are intentionally left unchanged: structured `mu` Wald rows in native `confint.drmTMB()` apply `small_sample_df = "location"` and `bias_correct = "location"` (which `confint.drmTMB_julia()` does not expose), and `test-julia-inference.R` and `test-julia-binomial-sd.R` lock their existing Wald surfaces.
- `summary.drmTMB_julia()` joins `drm_julia_wald_confint()` by `fixef:<dpar>:<term>` and is unaffected by the added random-effect rows.
- Verified that open PRs `#2318` (`claude/julia-reml-structured`) and `#2324` (`claude/reml-all-families-1742`) do not touch `confint.drmTMB_julia()` or `drm_julia_wald_confint()`.
- Local commit only on `antigravity/julia-wald-re-sd-0101`; not pushed until push go.
