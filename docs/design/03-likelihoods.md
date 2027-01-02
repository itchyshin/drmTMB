# Likelihoods

Likelihoods are implemented in TMB templates and called from R wrappers.

## Parameter Scales

- Positive parameters use log links.
- Unit-interval parameters use logit links.
- Residual correlations use a Fisher-z-like linear predictor and a guarded
  `0.999999 * tanh()` response transform. Random-effect correlations
  (`rho_mu_re`, `rho_sigma_re`, `rho_mu_sigma_re`, `rho_mu_group`) use the
  tighter guard `0.99999999 * tanh()`; phylogenetic and pair-association
  correlations keep `0.999999 * tanh()`.
- Shape parameters use family-specific stable links.

## Variability Orientation

The public scale slot is `sigma` when the parameter controls modelled
variability. The user-facing orientation is:

```text
larger sigma -> larger variability, dispersion, or heterogeneity
```

This is a user-interface contract, not a claim that every likelihood is written
with a standard deviation parameter internally. Some likelihoods are naturally
expressed with precision or size parameters. In those cases, the TMB objective
may use a transformed internal quantity, but extractors and tutorials should
report the public `sigma` direction unless a comparator check explicitly needs
the original parameterization.

Current examples:

| Family | Public scale | Internal or comparator scale | Direction |
| --- | --- | --- | --- |
| `gaussian()` | `sigma` | residual SD | larger `sigma` means larger residual variance |
| `Gamma(link = "log")` | `sigma` | shape `1 / sigma^2` | larger `sigma` means larger coefficient of variation |
| `beta_family()` | `sigma` | beta precision `phi = 1 / sigma^2` | larger `sigma` means lower precision and larger variance |
| `beta_binomial()` | `sigma` | beta precision `phi = 1 / sigma^2` | larger `sigma` means more extra-binomial variation |
| `nbinom2()` | `sigma` | NB2 size `theta = 1 / sigma^2` | larger `sigma` means more extra-Poisson variation |
| `student()` | `sigma`, `nu` | scale plus degrees of freedom | larger `sigma` means wider core scale; larger `nu` means lighter tails |
| `skew_normal()` | `sigma`, `nu` | public response SD plus residual slant | larger `sigma` means larger residual SD; positive `nu` means right-skewed residuals |

Names that are not scale slots should stay specific. For example, ordinal
`theta` values are cutpoints, not a precision or variability parameter, and
Student-t `nu` is a shape parameter rather than an alias for `sigma`.
In bivariate Gaussian models, `rho12` is the residual coscale parameter:
coscale means modelling residual correlation after the location and scale
predictors have been accounted for. This term should not be collapsed with
ordinary group-level, phylogenetic, or spatial correlations.

The guard on residual correlations is purely numerical. In teaching material,
describe the model as the standard transform `rho = tanh(eta)`, then note that
the implementation multiplies by `0.999999` so covariance matrices stay
strictly positive definite in floating-point arithmetic near `rho = -1` or
`rho = 1`.

**Random-effect correlation guard (#1190).** Random-effect correlations were
bounded at `0.999999`. When the maximum-likelihood estimate sits on the
boundary (`corr = +1`, which `lme4` reports as a singular fit), that cap held
the reported log-likelihood below the exact marginal ML by an amount
proportional to `1 - guard`: `6.75e-5` on `nlme::Soybean` and `2.3e-6` on
`nlme::Loblolly`. The guard is now `0.99999999` (`DRM_RE_CORR_GUARD` in R,
`Type(0.99999999)` in `src/drmTMB.cpp`), which leaves `6.8e-7` and `2.6e-8`
against the exact values `-949.534104140` and `-207.487513730`. The residual
`rho12` guard stays `0.999999` by owner decision; the Julia bridge back-transform
now uses that same guard.

## Notation

In mathematical prose, `Normal(a, b)` uses variance as the second argument.
The corresponding R density call uses standard deviation, as in
`dnorm(y, mean = a, sd = sqrt(b), log = TRUE)`.

## Gaussian temporal AR1 and OU effects

The first temporal route is a univariate Gaussian location model with optional
ordinary, stable series differences:

\[
y_{it} = x_{it}^{T}\beta + b_i + a_{it} + \epsilon_{it},
\qquad
b_i \sim N(0, s_b^2),\quad
\epsilon_{it} \sim N(0, \sigma^2).
\]

For the temporal field, `temporal(1 | id, time = occasion, structure =
"ar1")` estimates a stationary process SD `s_a` and one-occasion persistence
`phi`:

\[
\operatorname{Cov}(a_{it}, a_{is}) = s_a^2\phi^{|t-s|}.
\]

Thus, within one series, the marginal covariance is
\(s_b^2\mathbf{1}\mathbf{1}^{T} + s_a^2R(\phi) + \sigma^2I\). The native
likelihood uses the stationary first-state density and, for an observed integer
gap \(d\), the standardized transition \(u_t \mid u_{t-d}\sim
N(\phi^d u_{t-d}, 1-\phi^{2d})\). It preserves the supplied integer times:
it never converts them to ranks. The unconstrained persistence coordinate is
transformed by `tanh()`, so both negative and positive persistence are
possible.

`s_a` is the stationary temporal-process SD, not an innovation SD. When an
ordinary intercept is included, `s_b` describes stable differences between
series; `sigma` remains independent observation-level residual SD. These three
sources of variability are mutually independent.

### Ornstein--Uhlenbeck elapsed-time effects

`temporal(1 | id, time = elapsed, structure = "ou")` uses the same Gaussian
location model and variance components, but treats `elapsed` as finite numeric
time. It estimates a positive decay rate `lambda` and has covariance

\[
\operatorname{Cov}(a_{it}, a_{is}) = s_a^2\exp(-\lambda |t-s|).
\]

For an observed positive gap \(d\), its standardized stationary transition is
\(u_t \mid u_{t-d}\sim N(\exp(-\lambda d)u_{t-d},
1-\exp(-2\lambda d))\). The first-state density and all transition
normalizers remain in the native likelihood. Rows may be supplied in any order;
the fit sorts states within series and returns fitted values in the supplied row
order. Duplicate series--time keys are rejected before response omission.

OU cannot express negative correlation. Its reported temporal decay
parameter is the positive decay rate, not a one-unit correlation or an
innovation SD. OU Wald inference through `vcov()`, `confint(method = "wald")`,
and `summary(..., method = "wald")` remains deferred because the inherited AR1
interval calibration prerequisite is unresolved. Fixed `mu` coefficients can
instead use likelihood profiles through
`confint(..., parm = "mu:<coefficient>", method = "profile")`. The profile
route excludes decay and variance parameters, warns if the fitted Hessian is
irregular, and has deterministic dense-oracle checks but no general coverage
claim.

### Homogeneous Toeplitz discrete-occasion effects

`temporal(1 | id, time = occasion, structure = "homtoep")` is a direct
Gaussian ML **marginal covariance** provider for a common, complete, equally
spaced integer schedule with 3--12 occasions. It has no ordinary random
intercept in this first slice, and it needs at least as many series as
occasions (a floor for estimability, not a design recommendation). For every series,

\[
y_i \sim N(X_i\beta, \sigma^2 R),\qquad
R = \operatorname{Toeplitz}(1, r_1, \ldots, r_{K-1}).
\]

The fitted `cor_lag1`, ..., `cor_lag(K-1)` values are correlations, not free
unconstrained parameters. The native provider maps unconstrained partial
autocorrelations through `tanh()` and the inverse-Levinson recursion. In exact
arithmetic every finite partial autocorrelation vector gives a positive-definite
`R`; in floating point `R` can be numerically singular once several `|r_m|` are
close to 1 (its determinant is the product of the innovation variances
`1 - r_m^2`). The native likelihood therefore never factorises `R`: it uses the
Levinson--Durbin prediction-error decomposition, with each innovation variance
accumulated as `log(sech(theta)^2)` in a form that stays exact when `tanh`
rounds to +/-1. This equals the full multivariate-normal density, including its
normalizer, and stays finite where a Cholesky factor of `sigma^2 R` fails. This is a discrete-lag
model: irregular time and unequal retained schedules are rejected and directed
to OU.

`sigma` is the total within-series SD. A latent process SD plus an independently
estimated iid residual SD is intentionally absent: with one response per
series--occasion and a free lag correlation at every distance, those components
have an exact covariance-preserving ridge. AR1 and OU retain that separate
process/residual interpretation because their restricted correlation functions
identify it.

The current provider has deterministic dense-covariance, score, two-step
Hessian, residual-whitening, and correlated-residual simulation agreement. A
retained 4,000-fit campaign qualified likelihood-profile intervals for mean
regression coefficients in its three predeclared primary cells: 80 series on
six common occasions with AR1-shaped, non-exponential, and negative first-lag
correlations. Use
`confint(fit, parm = "mu:<coefficient>", method = "profile")` for that
profile-only route. The retained 20-series stress cell had lower intercept
coverage (0.916), and the campaign does not establish coverage for arbitrary
panel sizes or correlation patterns.

Wald, total-scale, and lag-correlation intervals remain unavailable. So do
prediction on `newdata`, forecasting, and ordinary-intercept composition.

For fitted observations, `fitted()` returns the marginal mean and `residuals()`
returns `y - fitted`. Pearson residuals are the standardized one-step
prediction errors, which equal the Cholesky whitening of the block Toeplitz
covariance. Both simulation modes draw one correlated residual
vector per series because this model has no conditional temporal random effect.

### Phylogenetic stable intercept plus independent OU deviations

The development-only paired route combines `phylo(1 | species, tree = tree)`
with `temporal(1 | species, time = elapsed, structure = "ou")` in the same
univariate Gaussian ML location formula. Its marginal covariance for rows
\(r,q\) is

\[
V_{rq}=s_b^2A_{i_ri_q}+\mathbb{1}_{i_r=i_q}s_a^2
\exp\{-\lambda|t_r-t_q|\}+\mathbb{1}_{r=q}\sigma^2.
\]

The phylogenetic term therefore represents stable, tree-correlated differences
among species; the OU term represents independent temporal paths within each
species. This is additive, not the later separable field
\(s_a^2A_{ij}\exp\{-\lambda|t-s|\}\). The parser enforces a shared species ID,
matching tree tips, finite numeric time, unique raw species--time keys, at
least three species, at least two times per species, and three positive distinct
lags. It rejects ordinary intercepts, slopes, other structured terms, REML,
non-Gaussian families, non-unit weights, forecasting, and `newdata`.

Independent dense likelihood, score, Hessian, conditional-mode, simulation,
and fixed-mean profile tests pass. The retained 24-fixture point-recovery
study did not meet its predeclared mean fixed-effect error threshold; the
replacement G9b study (24 contrast fixtures plus 300 independently generated
trees) met its predeclared point-recovery criteria. Until an
interval-calibration campaign is retained, this is a
point-fit development route: all interval methods,
variance/decay inference, forecast, and `newdata` prediction are unavailable.

## Internal Response Rescaling (first slice, #1751)

For `gaussian()` and `student()` location-scale fits with fixed effects and
ordinary mean random intercepts and slopes (independent or correlated),
`drmTMB()` fits `y* = y / s` (`s = sd(y)`)
when `s` is outside [0.01, 100] and the default `logsigma_clamp` is on, then
rebuilds the TMB object on the original data at the mapped optimum. With
`y = s y*` and offsets `o = s o*`:

| Quantity | Original from standardised |
|---|---|
| `beta_mu` | `s * beta_mu*` |
| `beta_sigma` | `beta_sigma* + a log(s)` with `X_sigma a = 1`: `log(s)` on the intercept, or on every level of `sigma ~ 0 + f`; slopes unchanged |
| `log_sd_mu` (mean intercepts and slopes) | `log_sd_mu* + log(s)` |
| `eta_cor_mu` (intercept-slope correlation) | unchanged |
| `beta_nu` (Student df) | unchanged |
| `logLik` | `logLik* - sum(w) log(s)` (original-scale density) |
| Hessian | `D H* D`, `D = diag(1/s` on `beta_mu`, 1 elsewhere`)` |
| Covariance | `J V* J`, `J = diag(s` on `beta_mu`, 1 elsewhere`)` |
| `logsigma_clamp` band | lower and upper limits `+ log(s)`; margin unchanged |
| `u_mu` (unit-normal latent) | unchanged; seeds the original-unit inner solve |

The final object, `vcov()`, `predict()`, `fitted()`, `simulate()` and residuals
therefore need no back-transform. The Hessian is inverted in standardised units
(`solve.drm_rescaled_hessian()`), because `D H* D` is numerically singular for
large `s`. The stored gradient is the standardised one, and the convergence
rule pairs it with the standardised covariance (`fit$convergence_covariance`)
and reads positive-definiteness from `H*`, so `convergence_status()` does not
depend on `s`. `fit$optimizer_attempts` objectives are shifted to the original
scale. The window uses the marginal `sd(y)`, not the residual scale, so a
near-perfect fit inside the window can still meet the clamp.
A `sigma` design that does not span the constant (`sigma ~ 0 + x`) is untouched,
because that model itself depends on the units.
Other shapes (structured, random effects on `sigma`, known V, priors, REML, aggregation,
`drm_control(start = )`, bivariate, lognormal) are untouched. Lognormal is not
included: scaling `y` only shifts `log y`, leaving `sigma` and the clamp
unchanged.

### Fits not made on `y / sd(y)`: the band, the inner solve and the Hessian step

A Gaussian REML fit integrates the mean coefficients out together with the
random effects, so the optimizer and the finite-difference Hessian only see
log standard deviations, correlations and `sigma` coefficients. For `y -> k y`
(offsets and known sampling standard deviations times `k`):

| Quantity | After `y -> k y` |
|---|---|
| mean coefficients, random-effect SDs, `sigma()` and their standard errors | times `k` |
| `sigma` intercept and log SDs | `+ log(k)`; standard errors unchanged |
| `sigma` slopes, correlations, `rho12` | unchanged |
| restricted log-likelihood | `- (sum(w) - p) log(k)`, `p` = number of integrated mean coefficients |

The last row differs from the ML shift `- sum(w) log(k)`: the restricted
likelihood is the integral of the likelihood over the `p` mean coefficients,
and each of them scales with `k`. A bivariate fit with factors `k1` and `k2`
shifts by `- (sum(w) - p1) log(k1) - (sum(w) - p2) log(k2)`.

Two quantities in the fit were absolute and broke this. Both are now set per
response from `s = sd(y)` when `s` is outside [0.01, 100]; the first is set
in the same way for every maximum-likelihood Gaussian, Student-t, skew-normal
or bivariate fit that `drm_rescale_plan()` leaves out (a plan that applies
takes the band as set and shifts it, as before)
(`R/rescale-response.R`, `drm_reml_response_log_scale()`); no fit on `y / s`
is made. A response of a bivariate fit that is constant or has fewer than
three usable values is left out, and the other one is still treated.

1. The `logsigma_clamp` band `c(lo, hi)`. It becomes
   `c(min(lo, lo + log s), max(hi, hi + log s))`, taken over the responses
   (`drm_reml_clamp_band()`, stored as `fit$model$reml_clamp_band`). The band
   is only widened, for the default and for a user-set band alike. A moved
   band would be wrong: `sd(y)` is not the residual scale. With a strong
   predictor, a large random-effect SD, unequal group variances or large
   known sampling variances, `sd(y)` is large while a true `sigma` is of
   order one or smaller, and a raised floor cut such a `sigma` off with the
   fit still reading "converged". The widened side is the side the response
   can need; the other side stays where it was.
2. The gradient tolerance of TMB's inner Newton solve (1e-8). The gradient in
   a mean coefficient is proportional to `1 / k`, so for a large `k` the solve
   stopped at the least-squares start. For a coefficient with inner curvature
   `h`, a gradient `g` leaves an error of `g / sqrt(h)` standard errors, so
   when some `s > 100` the tolerance is `1e-5 * sqrt(min h)`, read from the
   inner Hessian at the start values, and it replaces 1e-8 only when it is
   smaller (`drm_reml_inner_tolerance()`, kept in
   `fit$obj$env$inner.control`). The rule uses the curvature and not `s`: a
   response with a random-intercept SD of 3e4 and a residual SD of 0.5 has a
   large `sd(y)` and an ordinary gradient, and a tolerance of `1e-8 / s`
   could not be met there, so that fit read "not_converged".

Start values: the Gaussian start builders floored every SD at 1e-4. Below
`sd(y) = 0.01` the floor is `0.01 sd(y)` (`drm_start_sd_floor()`); at
`sd(y) >= 0.01` it is 1e-4 as before. This also changes the start, not the
optimum, of an ML fit of a response in small units.

Hessian step (ML): `drm_hessian_step_scale()` multiplies the
finite-difference step 0.001 of identity-link location coefficients
(`beta_mu`; `beta_mu1` and `beta_mu2` each by their own response) by
`m / 0.1` when `m < 0.1`, where `m = 1 / sqrt(mean(1 / sigma_i^2))` over the
rows at the optimum (`sigma1`, `sigma2` for two responses; a known sampling
variance is added to `sigma_i^2`), for Gaussian, Student-t,
skew-normal and bivariate Gaussian and Student-t fits
(`drm_hessian_response_scale()`). So the step is 1% of the residual scale
below 0.1 and 0.001 from there on; the factor is continuous at 0.1. `m` is
the scale of the most precise rows: an intercept has a standard error of
`m / sqrt(n)`, so the step is `0.01 sqrt(n)` standard errors or less. A
median `sigma` was not enough when `sigma` varies over orders of magnitude
(`sigma ~ z` with a slope of 4: intercept SE 1.05e-6 against 1.65e-7). The
scale is the fitted `sigma` and not `sd(y)`: `y = 0.11 (z + 0.001 r)` has
`sd(y) = 0.11` and a residual SD of 1e-4, and a rule on `sd(y)` left its
intercept standard error at 0.428 against 0.0647 (in units of the residual
SD). With the absolute step the relative error of a mean-coefficient
standard error grows as `1 / sigma^2`: 1.6e-4 at 0.1, 1.6% at 0.01, 1.7 times
at 1e-3 and 10 times at 1e-4 for a random effect on `sigma`. A step that is
too short did no measurable harm (2e-6 at 1e9), so a large residual scale
keeps the step. REML fits have no mean coefficient among the outer
parameters and are not affected.

Not unit-free yet: maximum-likelihood fits outside the first slice above
(known V, structured terms, `sd()` formulas, random effects on `sigma`,
bivariate) keep the mean coefficients among the outer parameters in the
units of the response, and the optimizer fails for `sd(y)` of about 1e-7 or
less and about 1e4 or more; those fits read "not_converged" or "degenerate".
Under REML a residual SD below about 6e-6, or below `6e-6 * sd(y)` when
`sd(y) < 0.01`, meets the lower arm of the band with a `check_drm()` note
only. The absolute random-effect SD cut-offs behind `convergence_status()`
for bivariate and `sd()`-on-phylogeny fits and behind the `wald_at_boundary`
label of `confint()`, and the absolute gradient check of `check_drm()`, are
unchanged.

## Implemented TMB Routing

The R builders use descriptive model labels, such as `"gaussian"`,
`"student"`, `"skew_normal"`, `"lognormal"`, `"gamma"`, `"tweedie"`, `"beta"`, `"zero_one_beta"`, `"beta_binomial"`,
`"poisson"`, `"zi_poisson"`, `"cumulative_logit"`, `"nbinom2"`, `"truncated_nbinom2"`,
`"hurdle_nbinom2"`, `"truncated_poisson"`, `"hurdle_poisson"`, `"zi_nbinom2"`, `"biv_gaussian"`,
`"biv_lognormal"`, and `"biv_student"`. Before calling
the TMB template, `make_tmb_data()` turns
those labels into integer branches in `src/drmTMB.cpp`. Unknown labels are
rejected before they can fall through to a wrong likelihood branch. This table
is the current routing contract:

| TMB `model_type` | User-facing route | R builder | TMB branch purpose |
|---:|---|---|---|
| `1` | `family = gaussian()` | `drm_build_gaussian_ls_spec()` | Univariate Gaussian location-scale models, including ordinary `mu` random effects, residual-scale `sigma` random effects, `sd(group) ~ ...` random-effect scale models, `meta_V(V = V)` with deprecated `meta_known_V(V = V)` as a compatibility alias, fitted intercept-only `phylo()`, `spatial()`, `animal()`, and `relmat()` effects in `mu` and/or `sigma`, one-slope structured `mu` effects, one q=1 `phylo_interaction()` pair field in `mu`, the first opt-in fixed-effect Gaussian aggregation path, the MD1 observed-response mask for missing Gaussian responses with complete predictors, MD3a/MD3b/MD4 `mi()` missing-predictor routes with fixed-effect, grouped, or explicit intercept-only structured Gaussian covariate models, the MD6a fixed-effect Bernoulli/logit route for one binary missing predictor, the MD6b fixed-effect cumulative-logit route for one ordered categorical missing predictor, the MD6c fixed-effect baseline-category softmax route for one unordered categorical missing predictor, the MD7a fixed-effect beta/quadrature route for one strict proportion missing predictor, the MD7b fixed-effect Poisson finite-sum route for one count missing predictor, the MD7c fixed-effect NB2 finite-sum route for one overdispersed count missing predictor, the MD7d fixed-effect zero-one beta route for one boundary-proportion missing predictor, the MD7e fixed-effect zero-truncated NB2 route for one positive-count missing predictor, the MD7f fixed-effect beta-binomial finite-sum route for one denominator-aware proportion missing predictor, the MD8a fixed-effect lognormal quadrature route for one positive continuous missing predictor, the MD8b fixed-effect Gamma quadrature route for one positive continuous missing predictor, and the MD8c fixed-effect Tweedie route for one non-negative semi-continuous missing predictor with exact zeros in a Gaussian location model. |
| `2` | `family = biv_gaussian()`, `family = c(gaussian(), gaussian())`, or `family = list(gaussian(), gaussian())` | `drm_build_biv_gaussian_spec()` | Bivariate Gaussian location-scale-coscale models with `mu1`, `mu2`, `sigma1`, `sigma2`, and residual `rho12`, including complete-row dense known sampling covariance, independent-observation partial-response masks without dense known `V`, matching labelled `mu1`/`mu2` and `sigma1`/`sigma2` random-intercept covariance blocks, matching slope-only ordinary `mu1`/`mu2` covariance blocks, matching slope-only `sigma1`/`sigma2` scale covariance blocks, matching q=4 and q=6 `mu1`/`mu2` location covariance blocks with smoke artifact routing, one same-response `mu`/`sigma` random-intercept or matching slope-only covariance pair, intercept-only ordinary q=4 covariance blocks across all four bivariate distributional parameters, ordinary q=8 location-scale endpoint covariance blocks with diagnostic smoke, recovery, and staged-start artifact routing, bivariate location random-effect SD formulas `sd1(group)` / `sd2(group)`, matching intercept-only phylogenetic random intercepts in `mu1` and `mu2`, and constant all-four phylogenetic location-scale blocks in either full q=4 or block-diagonal two-q2 form. The q=8 route is fitted and diagnostic-artifact-ready only; q8 recovery accuracy, intervals, coverage, power, speed, bridge parity, and release claims remain separate evidence gates. |
| `3` | `family = student()` | `drm_build_student_ls_spec()` | Univariate Student-t location-scale-shape models with `mu`, `sigma`, `nu = 2 + exp(eta_nu)`, ordinary `mu` random intercepts or independent numeric slopes, one complete-data unlabelled correlated `(1 + x | id)` block, complete-data ordinary-intercept `sd(group) ~ ...`, one recovery-grade `mu ~ spatial(1 + x | ...)` route, and exact diagnostic-grade intercept-only `mu ~ spatial(1 | ...)` and `nu ~ phylo(1 | id, tree = tree)` gates. |
| `19` | `family = biv_lognormal()` | `drm_build_biv_lognormal_spec()` | Exact complete-pair bivariate lognormal models with intercept-only log-scale residual SDs and `rho12`, and optionally one matched labelled location random-intercept block in native ML fits. Direct interval coverage was measured on the 2026-07-24 fixed-effect n/rho ladder, where profile is primary. |
| `20` | `family = biv_student()` | `drm_build_biv_student_spec()` | Exact complete-pair bivariate Student-t models with fixed-effect locations, intercept-only Student-t scales, one intercept-only shared `nu = 2 + exp(eta_nu)`, and intercept-only scatter/residual `rho12`; source-tested only. |
| `17` | `family = skew_normal()` | `drm_build_skew_normal_ls_spec()` | Univariate skew-normal location-scale-shape models with public `mu = E[y]`, public `sigma = SD[y]`, fixed-effect residual slant `nu`, ordinary `mu` random intercepts or independent numeric slopes, and a complete-data ordinary-intercept `sd(group) ~ ...` route; the exact Arc 4c slope cell remains inference-ready with caveats for true SD 0.50 and M>=16. Predictor-dependent SDs for random slopes, `sigma`/`nu` random effects, correlated/labelled `mu` slopes, known covariance, structured terms, bivariate responses, `rho12`, and latent `skew(id)` syntax are not included. |
| `4` | `family = lognormal()` | `drm_build_lognormal_ls_spec()` | Univariate lognormal location-scale models for positive responses, with `mu` and `sigma` defined on the log-response scale, ordinary `mu` random intercepts or independent numeric slopes, and one Arc 3a q1 `phylo()` or `relmat()` intercept using `K` or `Q` in `mu`; complete-data models also admit coefficient-specific predictor-dependent SDs for the intercept and slope in one unlabelled ordinary `(1 + x | id)` block. The complete-data direct-SD extension also admits one independent `sigma` random intercept with `sd(group, dpar = "sigma") ~ predictors` and fixed-effect `mu`; this models heterogeneity in latent `log(sigma)`. Seeded recovery, finite coefficient covariance, group prediction, and constant-SD equivalence pass. Interval calibration and Julia parity remain open. |
| `5` | `family = Gamma(link = "log")` | `drm_build_gamma_ls_spec()` | Univariate Gamma mean-CV models for positive responses, with `mu` as the response mean, `sigma` as the coefficient of variation, ordinary `mu` random intercepts or independent numeric slopes, one complete-data unlabelled correlated `(1 + x | id)` block, a complete-data ordinary-intercept `sd(group) ~ ...` route, the existing `relmat()` intercept/one-slope route, one Arc 3a q1 `phylo()` intercept in `mu`, and a q1 `animal()` intercept with predictor-dependent `sd(group, level = "animal") ~ ...`. The animal-scale route has one synthetic recovery fit with pedigree input and matching likelihood checks for covariance and precision input; interval calibration and Julia parity remain open. The complete-data direct-SD extension also admits one ordinary `sigma` random intercept with `sd(group, dpar = "sigma") ~ predictors` and fixed-effect `mu`, targeting the latent log-CV effect. Native seeded recovery, group-SD prediction, conditional sigma output, save/reload, within-group validation, and constant-SD equivalence checks pass; interval coverage and Julia parity remain unverified. |
| `16` | `family = tweedie()` | `drm_build_tweedie_ls_spec()` | Univariate Tweedie mean-scale-power models for non-negative semicontinuous responses, with exact zeros allowed, `mu` as the response mean, public `sigma = sqrt(phi)`, intercept-only `nu = 1 + plogis(eta_nu)`, ordinary `mu` random intercepts or independent numeric slopes, and a complete-data direct-SD route for one ordinary `mu` intercept or one independent numeric slope (selected with `sd(group, coef = "x") ~ ...`) with fixed-effect `sigma` and `nu`. One synthetic recovery fit and constant-SD equivalence checks pass for each target type; interval calibration remains open. The exact Arc 4c slope cell is inference-ready with caveats for true SD 0.50 and M>=16. |
| `6` | `family = poisson(link = "log")` | `drm_build_poisson_spec()` | Univariate Poisson mean models for non-negative integer counts, with `mu` as the count mean, including ordinary `mu` random intercepts, independent numeric slopes, one q=1 structured `mu` intercept from `phylo()`, `phylo_interaction()`, `spatial()`, `animal()`, or `relmat()`, one unlabelled intercept-plus-one-slope term from `phylo()`, `spatial()`, `animal()`, or `relmat()`, and the MD9a first non-Gaussian response missing-predictor route for one fixed-effect binary `mi()` predictor. |
| `7` | `family = nbinom2()` | `drm_build_nbinom2_spec()` | Univariate negative-binomial 2 models for overdispersed counts, with `mu` as the count mean, `sigma` as an overdispersion scale, optional ordinary `mu` random intercepts or independent numeric slopes, the first ordinary `sigma` random intercept, one q=1 structured `mu` intercept from `phylo()`, `phylo_interaction()`, `spatial()`, `animal()`, or `relmat()`, and one unlabelled intercept-plus-one-slope term from `phylo()`, `spatial()`, `animal()`, or `relmat()` on the log-mean predictor. A separate complete-data direct-SD route admits one q1 phylogenetic `mu` intercept with fixed `sigma` and no other random or zero-inflation terms. |
| `8` | `family = poisson(link = "log")` plus `zi ~ ...` | `drm_build_poisson_spec()` | Univariate fixed-effect zero-inflated Poisson models, with `mu` as the conditional count mean and `zi` as the structural-zero probability. |
| `9` | `family = nbinom2()` plus `zi ~ ...` | `drm_build_nbinom2_spec()` | Univariate fixed-effect zero-inflated negative-binomial 2 models, with `mu` as the conditional count mean, `sigma` as the NB2 overdispersion scale, and `zi` as the structural-zero probability. |
| `10` | `family = beta_family()` | `drm_build_beta_ls_spec()` | Univariate beta mean-scale models for strict continuous proportions, with `mu` as the mean proportion, public `sigma` mapped internally to `phi = 1 / sigma^2`, and ordinary `mu` random intercepts or independent numeric slopes on the logit-mean predictor. The exact q1 phylogenetic direct-SD route additionally fits `a ~ Normal(0, D_tau A D_tau)` in `mu`, with `log(tau_s) = W_s alpha`; `tau` is the latent location-field SD and is not family `sigma`, precision `phi`, or a conditional response SD. Ratified cell `mc-0017` supports inference-ready-with-caveats claims only for its tested `g = 1024, m = 4` profile-coverage arms, with mild anti-conservatism in the worst arm; other species counts and nominal-coverage claims are not established. |
| `15` | `family = zero_one_beta()` | `drm_build_zero_one_beta_spec()` | Univariate zero-one beta models for continuous proportions on `[0, 1]`, with `mu` and `sigma` describing the interior beta component and `zoi`/`coi` describing exact-boundary probabilities. Ordinary `mu` random intercepts and independent numeric slopes have separate admitted routes; the exact Arc 4c slope cell is inference-ready with caveats for true SD 0.50 and M>=16 and a strictly-interior-generator caveat. One additional complete-response direct-SD route admits `sd(group) ~ predictors` for a single ordinary `mu` intercept while `sigma`, `zoi`, and `coi` have fixed effects only; its recovery and independent marginal quadrature checks are not interval calibration. The point-fit-only `zoi` q1 routes admit either one unlabelled intercept `(1 | id)` or one slope-only effect when the fixed and random terms use the same raw symbol, such as `zoi ~ x + (0 + x | id)`; `coi` random effects remain unsupported. |
| `11` | `family = truncated_nbinom2()` | `drm_build_truncated_nbinom2_spec()` | Univariate zero-truncated negative-binomial 2 models for positive counts, with `mu` and `sigma` describing the untruncated NB2 component and ordinary `mu` random intercepts or independent numeric slopes. A separate complete-response direct-SD slice admits one ordinary `mu` intercept with `sd(group) ~ predictors`; hurdle models, other random effects, and interval-calibration claims are excluded. The group-specific effect enters both the NB2 count likelihood and its zero-truncation normalizer. |
| `12` | `family = truncated_nbinom2()` plus `hu ~ ...` | `drm_build_truncated_nbinom2_spec()` | Univariate hurdle negative-binomial 2 models, with fixed-effect `sigma` and `hu`, plus the exact diagnostic-only q1 `hu ~ relmat(1 | id, K/Q = ...)` intercept; nonzero counts follow the zero-truncated NB2 component. Complete-response count-side `mu` direct-SD routes admit one ordinary intercept or one independent numeric slope with a matching `sd()` formula in native TMB and the development Julia bridge. Correlated or structured count-side blocks, random `sigma` or `hu`, and interval-calibration claims remain unsupported or unverified. |
| `21` | `family = truncated_poisson()` | `drm_build_truncated_poisson_spec()` | Univariate zero-truncated Poisson models with a fixed-effect log-mean `mu`; the response must be strictly positive. Fixed-effect only. |
| `22` | `family = truncated_poisson()` plus `hu ~ ...` | `drm_build_truncated_poisson_spec()` | Univariate hurdle Poisson models with fixed-effect `mu` and `hu`; nonzero counts follow the zero-truncated Poisson component. Fixed-effect only. |
| `13` | `family = cumulative_logit()` | `drm_build_cumulative_logit_spec()` | Univariate cumulative-logit ordinal location models, with ordered cutpoints, a latent logistic scale fixed at 1 or modelled by an intercept-free fixed-effect `disc ~ z` discrimination formula (#966; rides `X_sigma`/`beta_sigma`), ordinary recovery-grade `mu` random intercepts and independent numeric slopes, plus the exact local-fit q1 `mu ~ phylo(1 | id, tree = tree)` intercept. A separate complete-response direct-SD slice admits one ordinary `mu` intercept or one independent numeric slope selected by `sd(group, coef = "x") ~ predictors`; it does not combine with other random or structured effects. A seeded high-information fit recovers the SD slope and predicts increasing group SDs, but public interval calibration remains open. |
| `14` | `family = beta_binomial()` | `drm_build_beta_binomial_spec()` | Univariate beta-binomial models for counted successes out of known trials, with `mu` as success probability, `sigma` as extra-binomial variation, and ordinary `mu` random intercepts or independent numeric slopes on the logit success-probability predictor. Its complete-response direct-SD routes include one ordinary `mu` intercept or one selected independent numeric slope, plus one q1 animal-pedigree intercept with `sd(id, level = "animal") ~ z` and fixed `sigma`. The animal route has synthetic recovery, prediction-name and founder checks, constant-SD equivalence, and marginal-simulation checks for pedigree input. Covariance `A` and precision `Ainv` inputs also pass recovery and group-prediction checks and match the pedigree likelihood under a joint matrix-label permutation. One unlabelled q1 `phylo()` or `relmat()` `mu` intercept is also fitted through the same structured field (#1282). Julia parity and interval calibration remain open. |
| `18` | `family = stats::binomial(link = "logit")` | `drm_build_binomial_spec()` | Univariate Bernoulli/binomial logit models for 0/1 responses or two-column `cbind(successes, failures)` responses, with `mu` as event probability and no public `sigma`, including ordinary random effects and supported q1 structured effects. Native TMB also admits a complete-response q1 `phylo_interaction()` location field with `sd(pair_id, level = "phylogenetic_interaction") ~ predictors`; pair IDs must map one-to-one to observed partner pairs and predictors must be pair-constant. Julia and R-to-Julia parity for this route remain open. Missing-predictor `mi()` cannot yet be combined with random effects. |
| `93` | no public route | direct test construction only | Hidden q=4 phylogenetic precision-prior parity branch using `theta_phylo` and `log_sd_phylo`. |
| `94` | no public route | direct test construction only | Hidden q=4 correlated phylogenetic precision-prior parity branch used to test the matrix-normal sparse augmented A-inverse objective in isolation. |
| `95` | no public route | direct test construction only | Hidden q=4 bivariate Gaussian likelihood probe for labelled covariance-block contributions. |
| `96` | no public route | direct test construction only | Hidden univariate Gaussian likelihood probe for labelled covariance-block contributions. |
| `97` | no public route | direct test construction only | Hidden contribution-map probe for labelled covariance-block blocks and members. |
| `98` | no public route | direct test construction only | Hidden non-centred unstructured-correlation transform probe. |
| `99` | no public route | direct test construction only | Hidden phylogenetic precision-prior parity branch used to test the sparse augmented A-inverse objective in isolation. |

The hidden `model_type = 93` through `model_type = 99` branches are not families
and should not appear in user examples. Public phylogenetic Gaussian fits stay
on `model_type = 1` or `model_type = 2`; the hidden branches exist only so
tests can compare isolated sparse phylogenetic prior objectives, labelled
covariance-block contribution maps, and non-centred covariance transforms
against the R algebra helpers. The C++ modularization source map in
`docs/design/36-cpp-modularization-source-map.md` records how to keep those
hidden probes separate during future file-splitting work.

For the Q-Series animal all-four one-slope row, the public bivariate Gaussian
route is q8-shaped: `mu1`, `mu2`, `sigma1`, and `sigma2` each contribute an
intercept and slope, so the full q>2 correlation block has 28 `theta_phylo`
coordinates. The current production likelihood uses
`density::UNSTRUCTURED_CORR_t(theta_phylo)`. A bounded, ridge-penalized, or
pairwise `tanh()` diagnostic is not a production transform unless it is shown
to be an equivalent reparameterization of the same positive-definite
correlation manifold. Design note
`docs/design/220-structured-q4-animal-production-transform-gate.md` is the
gate before any new q4 animal admission runner, Nibi/Rorqual admission job, or
DRAC coverage grid.

The non-public data flag `qgt2_corr_parameterization` is currently fixed to
`0` by the R-side production data builder. Hidden `model_type = 93` tests may
set it to `1` to exercise a lower-level partial-correlation Cholesky
parameterization. That switch is an internal equivalence harness only: it is
not reachable from user syntax, not a default change, and not a q4/q8
inference, coverage, or support claim.

## Implemented Bernoulli/Binomial Response Branch

`drmTMB#569` adds the first primary Bernoulli/binomial response route. The
public syntax is:

```r
drmTMB(bf(y01 ~ x), family = stats::binomial(), data = dat)
drmTMB(bf(cbind(successes, failures) ~ x), family = stats::binomial(), data = dat)
```

The initial fixed-effect TMB branch uses:

```text
Y_i ~ Binomial(n_i, mu_i)
eta_i = X_mu[i, ] beta_mu
mu_i = logistic(eta_i)
```

For 0/1 responses, `n_i = 1`. For two-column responses, `n_i` is
`successes_i + failures_i`. The negative log likelihood includes the
binomial normalizing constant:

```text
nll_i = -log choose(n_i, Y_i)
        - Y_i log(mu_i)
        - (n_i - Y_i) log(1 - mu_i)
```

using stable log-probability calculations near 0 and 1. Including the constant
keeps `logLik()`, AIC, and BIC aligned with `stats::glm()` for overlapping
fixed-effect logit fits.

The first fixed-effect slice deliberately has no public `sigma`, no `rho12`,
no random effects, no structured effects, no bivariate route, no mixed-response
route, and no non-logit link. The current shared/released Julia companion does
not provide this binomial route. A separate development-only Bernoulli SD
candidate is described below; its Julia bridge tests require a matching local
candidate DRM.jl checkout and do not establish release support or cross-engine
parity. Proportions plus
`weights`, `weights = trials`, and `successes / trials` are rejected because
top-level `weights` remain likelihood weights, not denominators. Extra-binomial
variation remains the job of `beta_binomial()`, while continuous proportions
belong to `beta_family()` or `zero_one_beta()`.

### Predictor-dependent Poisson random-effect SD

The native non-zero-inflated Poisson route accepts ordinary scalar location
intercepts, including one labelled `(1 | p | id)` term per group and explicit
`dpar`, `coef` and `block` selectors. A scalar label adds no correlation
parameter. It uses
`log(s_g) = W_g alpha`, `u_g ~ Normal(0, 1)`,
`eta_i = X_mu[i, ] beta_mu + s_g u_g`, and
`Y_i | u_g ~ Poisson(exp(eta_i))`. This SD is on the log-mean scale and is
separate from response dispersion. TMB integrates the latent effects by
Laplace approximation. Focused checks cover an independent scalar Laplace
calculation, a reversed-group-predictor negative control, constant-SD
equivalence, target extraction, prediction, storage, marginal simulation and
two bootstrap refits. These checks do not establish calibrated intervals.
A separate checked slope-only route uses
`bf(y ~ x + (0 + x | id), sd(id, coef = "x") ~ w)`. Here the random contribution
is `x_i s_g u_g`, so its latent-predictor variance is `x_i^2 s_g^2`.
The SD output describes the slope coefficient per unit of `x`; it does not
include the random-regression value `x_i`. The independent numerical reference
uses this coefficient-weighted likelihood and checks its reduction to the
intercept reference when `x_i = 1`. One synthetic fitted check, profile and
bootstrap refits establish implementation and workflow behavior only.
Mixed or crossed slope layouts, labelled slopes, correlated-block SD targets,
structured effects, zero inflation and missing-data combinations remain
outside these checked Poisson slices, except for the native 2026-11-01 additions
below. Each is native TMB only, with no Julia parity and no interval
calibration. Same-group `(1 | g) + (0 + x | g)` pairs and crossed
`(1 | g) + (1 | h)` intercepts take one selected SD formula per term and match
an exact Laplace oracle at the fitted values. Slope-only `phylo()` and `relmat()`
coefficients, and one ordinary intercept plus one q1 `relmat()`, `animal()` or
`phylo()` intercept (complete response, no `zi`), each take a separate SD
design and match a dense Laplace oracle; the slope-only phylo/relmat shapes and
the ordinary-plus-structured shape also fit without `sd()`. Coordinate
`spatial()` intercept and slope-only SDs have no dense reference likelihood; the
evidence is constant-SD equivalence, nesting, and prediction identity.
`animal(0 + x | id)` with `Ainv` or `pedigree` input reproduces the `A =` fit
and the constant-SD fit; it has no independent likelihood oracle yet, so a
positional error that preserves those identities would not be caught.
Slope-only `phylo_interaction(0 + x | ...)` and the `phylo_interaction()`
intercept take a pair-level SD formula
(`sd(pair, level = "phylogenetic_interaction") ~ z`) and match a dense Laplace
oracle over the Kronecker pair field `K = A2 (x) A1`, with
`eta = X beta + J f`, `J = diag(sd_pair * value)[pair, ]` and `value = 1`
(intercept) or `x` (slope-only); the test
(`test-poisson-batch5-sd-regression.R`) also checks constant-SD equivalence and
row-order invariance.

### Predictor-dependent SD routes added late on 2026-11-01

Native TMB only. Each form below was checked against a likelihood written
independently of drmTMB, evaluated at the fitted parameters; the files and
tolerances are in `docs/design/18-random-effect-scale-models.md`. In all of them
the SD predictor is constant within its group, `s_g = exp(W_g alpha)`, and each
latent field is a unit-scale draw multiplied by its SD. No calibration or Julia
parity claim is made.

- Structured q2 (Poisson, NB2, Gaussian, Binomial). With an intercept field `u0`
  and a slope field `u1`, the linear predictor adds `s0_g u0_g + x_i s1_g u1_g`.
  Unlabelled terms draw `u0` and `u1` independently from `N(0, K)`. Labelled
  terms (NB2 animal, Gaussian) draw `(u0, u1)` from `N(0, R kron K)` with one
  estimated correlation. The Gaussian likelihood is exact:
  `y ~ N(X beta, sigma^2 I + sum_{a,b} R_ab l_a l_b' (elementwise) K_obs)`, with
  loadings `l_0 = s0` and `l_1 = x s1`. The count and Binomial likelihoods use a
  Laplace approximation, with the exact count information
  (`size mu (size + y) / (size + mu)^2` for NB2). `K` is the supplied
  covariance, or the inverse of the supplied precision, kept raw and aligned by
  level name; trees enter as correlation matrices.
- Gamma slope-only structured: `eta_i = X beta + x_i s_g u_g`, `u ~ N(0, K)`,
  with the exact Gamma log-link score and curvature in the Laplace check.
- `phylo_interaction()` for Gaussian (slope-only) and NB2: `eta = X beta + J f`,
  `f ~ N(0, A2 kron A1)`, `J = diag(s_pair * value)[pair, ]`, `value = 1` for the
  intercept and `x` for the slope-only field. Both trees are standardised to
  correlation matrices, so the effective kernel has unit diagonal. Gaussian is
  exact; NB2 uses the Laplace check.
- Gaussian structured `sigma` intercept: `log sigma_i = Z_i gamma + s_g u_g`,
  `u ~ N(0, K)`. The residual SD depends on `u`, so the marginal is not Gaussian
  and the check is a Laplace oracle over the structured `sigma` effects.
- Joint ordinary `mu` and `sigma` intercepts (NB2, Gamma):
  `eta_mu = X beta + s_id u_id`, `log sigma = Z gamma + t_g v_g`, with all `u` and
  `v` independent unit-scale effects, including the same-factor case. The check is
  a Laplace oracle over the joint vector of all `id` and `g` effects. For NB2,
  `size = 1 / sigma^2`.

Gaussian coordinate `spatial(1 + x | id)` and labelled `spatial(1 + x | p | id)`
use the same Gaussian marginal as the other structured q2 routes, with the
spatial precision (exponential kernel, diagonal `1 + 1e-6`) in place of the
animal, relmat or phylo kernel; the check is the exact marginal on irregular
coordinates. Poisson and NB2 labelled `relmat(1 + x | p | id)` use the prior
`R kron K` with `R = [1 rho; rho 1]` and a dense Laplace oracle that includes the
fitted `rho`; the unlabelled block keeps two independent fields.
For Poisson, NB2 and Gamma ordinary `mu` SD regression,
`miss_control(response = "include")` is admitted: a row with a missing response
contributes no response density (the observed-response mask already in the C++
branches), keeps its model-matrix row, and the log-likelihood equals the
complete-case fit. Marginal `simulate(re.form = NA)` of labelled q2 structured
fields draws `rho f0 + sqrt(1 - rho^2) f1` with the fitted `rho` before the
per-coefficient SD scaling. All of this is native TMB only, on fixed fixtures.

Refused neighbours include labelled q2 for Poisson animal and for the labelled
phylo and spatial providers of Poisson and NB2, ordinary q3 with `sd()`, a sigma
structured slope, `include` with structured, sigma-target, correlated-block or
zero-inflated SD shapes, and the formula-free joint `mu`/`sigma` model.

### Predictor-dependent Bernoulli/binomial random-intercept SD

The native ordinary-intercept slice additionally accepts
`bf(y ~ x + (1 | id), sd(id) ~ w)` with `binomial()` and the corresponding
count response. For latent group SD `s_g`, its non-centred construction is

```text
log(s_g) = W_g alpha
u_g ~ Normal(0, 1)
eta_i = X_mu[i, ] beta_mu + s_g u_g
Y_i | u_g ~ Binomial(n_i, inverse_link(eta_i))
```

The SD design uses ordinary fixed-effect model-matrix coding and must be
constant within each retained group. Group-specific scales replace the
matching constant-SD parameter; unrelated random effects retain their own
scales. The scalar latent effects are integrated by TMB's Laplace
approximation. Logit, probit and complementary log-log response links pass
constant-SD equivalence and prediction checks; the SD link is always log.
No free Bernoulli residual `sigma` is introduced.

An independent scalar Laplace calculation checks the native objective.
This verifies its implementation, not the accuracy of Laplace integration
against the exact marginal likelihood. Development-only Julia candidate tests
cover ordinary intercepts, independent slopes, and one correlated
intercept-slope block. The live R-to-Julia bridge tests explicitly use matching
local candidate source checkouts; they are candidate-to-candidate workflow
checks, not evidence that the current shared/released DRM.jl companion supports
the route. The slope test compares one seeded fit with synthetic truth and
native TMB, but this does not establish general cross-engine parity. The
correlated-block tests exercise target extraction, prediction, save/reload,
profile routing, and three bootstrap refits. A correlated-block fit emitted a
near-singular-Hessian warning, and these small workflow checks do not establish
calibrated intervals or reliable Wald uncertainty. Structured SD targets and
repeated-sampling interval coverage remain programme work.
Native scalar-intercept targets accept `dpar = "mu"`, `coef = "(Intercept)"`
and a matching `block` label; their full canonical identity is retained in
coefficients, prediction, save/reload, profiles and bootstrap refits. A unique
labelled `(1 | p | id)` intercept has the same likelihood as its unlabelled
counterpart. Labels do not admit duplicate intercepts with the same group. See `docs/dev-log/general-sd-regression/native-bernoulli-status.md`
for the current evidence boundary.

#### Correlated Bernoulli intercept-slope SDs

The logit Bernoulli route also admits one ordinary correlated block
`(1 + x | id)` with coefficient-specific marginal SD regressions. Its contract
is

```text
log(tau[g, 0]) = W[g, 0] alpha[0]
log(tau[g, 1]) = W[g, 1] alpha[1]
rho = tanh(eta_rho)
b[g] ~ Normal(0, D[g] R D[g])
D[g] = diag(tau[g, 0], tau[g, 1])
R = [[1, rho], [rho, 1]]
logit(P(y[i] = 1)) = X_mu[i, ] beta_mu + b[g, 0] + x[i] b[g, 1]
```

The R formula selects the two members explicitly:

```r
bf(
  y ~ x + (1 + x | id),
  sd(id, dpar = "mu", coef = "(Intercept)") ~ habitat,
  sd(id, dpar = "mu", coef = "x") ~ climate
)
```

Either member may have an SD formula alone; the other then retains a constant
SD parameter. The corresponding lower factor uses `tau[g, 1] * rho` and
`tau[g, 1] * sech(eta_rho)` for the slope row, so `tau[g, 1]` remains the
marginal slope-coefficient SD. The correlation is shared across groups and is
not itself a regression target. Both SD predictors must be constant within
their retained group. Native TMB tests and development-only Julia candidate
tests include independent likelihood or covariance checks, partial-target
fitting, simulation, and bootstrap-refit checks. The live R-to-Julia test
explicitly uses matching local candidate source checkouts; it fits two SD
regressions on one synthetic dataset, checks their recovery, and exercises
profile and three bootstrap refits. These candidate-to-candidate checks are
not release support or same-data engine parity. Separate checks cover target
extraction, group-SD prediction, and coefficient/prediction preservation after
RDS reload. The correlated fit emitted a near-singular-Hessian warning, so its
Wald uncertainty is not reliable; the profile and bootstrap checks verify
workflow only, not coverage. Same-data numerical parity with TMB has not been
established for this correlated block. The Julia likelihood at `eta_rho = 20` remains
numerically unresolved. Labels,
multiple or higher-dimensional correlated blocks, structured providers, other
response families, and correlation regression remain outside this route.

## Gaussian Aggregation Branch

When `drm_control(aggregate_gaussian = TRUE)` is used for the first supported
univariate Gaussian fixed-effect path, `model_type = 1` follows a
sufficient-statistic sub-branch. The R builder groups rows after model-row
filtering by the processed `mu` design row, processed `sigma` design row, and
offset state. TMB receives one row per aggregation cell:

```text
n_g, mean_y_g, css_g, X_mu_g, X_sigma_g
```

where `mean_y_g` is the cell mean of `y` and `css_g` is the corrected
(centered) sum of squares `sum_i (y_i - mean_y_g)^2`, accumulated directly
from the raw residuals at aggregation time. For cell `g`,

```text
mu_g = X_mu_g beta_mu
log(sigma_g) = X_sigma_g beta_sigma
```

and the negative log-likelihood contribution is:

```text
0.5 n_g log(2 pi)
  + n_g log(sigma_g)
  + 0.5 (css_g + n_g (mean_y_g - mu_g)^2) / sigma_g^2
```

This is algebraically identical to summing independent Gaussian row
log-likelihoods within the cell. The centered quadratic replaces the expanded
second-moment form `sum_y2_g - 2 mu_g sum_y_g + n_g mu_g^2`, which suffered
catastrophic cancellation when the response mean was far from zero (issue
#701). See `31-gaussian-aggregation-sufficient-statistics.md` for the numerical
argument. The first implementation rejects non-unit
likelihood weights, random effects, direct-SD formulas, structured effects,
known sampling covariance, bivariate models, non-Gaussian families, and
combined sparse fixed-effect matrices before TMB is called.

## Observed-Response Masks

`missing = miss_control(response = "include")` uses an observed-response mask
for every current univariate fitted response route. The R builder keeps a row
with a missing response only after it has verified that all predictors,
grouping variables, structured-effect inputs, likelihood weights, and known
sampling variances needed for retained rows are complete. It then stores:

```text
observed_y_i = 1 if y_i is observed
observed_y_i = 0 if y_i is missing
```

Missing responses are replaced by a route-specific internal finite sentinel
after `observed_y` has been recorded. The sentinel is an implementation detail
and is not part of the statistical model. Bivariate Gaussian partial-response
rows are a separate route: one observed response uses its marginal Gaussian
density, while a row with both responses missing contributes zero response
likelihood.

For independent-row Gaussian likelihoods, the MD1 TMB branch evaluates:

```text
nll = sum_i observed_y_i w_i {-log Normal(y_i | mu_i, V_i + sigma_i^2)}
```

Rows with `observed_y_i = 0` contribute zero response likelihood. The fitted
coefficients and observed-row log likelihood therefore match an explicit
complete-case Gaussian fit when there are no row-level latent effects informed
only through the missing-response rows. The retained rows still have model
matrices and fitted values, so `fit$missing_data` can map predictions and
residuals back to the source data. `nobs()` remains the likelihood-contributing
count, `sum(observed_y)`.

Dense known sampling-covariance matrices are not supported by MD1 response
masks. A dense `meta_V(V = V)` likelihood is one joint multivariate block, so
partial response rows need component-level covariance slicing rather than the
independent-row mask above.

## Univariate Gaussian Missing Predictors

When `missing = miss_control(predictor = "model")` is used with one additive
`mi(x)` term in a univariate Gaussian location formula, the R builder keeps rows
where `x` is missing and requires all ordinary response predictors, grouping
variables, structured-effect inputs, likelihood weights, and `impute`-model
predictors to be complete. The MD3a route is fixed-effect and Gaussian:

```r
drmTMB(
  bf(y ~ z + mi(x), sigma ~ 1),
  data = dat,
  impute = list(x = x ~ z),
  missing = miss_control(predictor = "model")
)
```

The MD3b route adds one independent random-intercept block to the same
covariate model:

```r
drmTMB(
  bf(y ~ z + mi(x), sigma ~ 1),
  data = dat,
  impute = list(x = x ~ z + (1 | group)),
  missing = miss_control(predictor = "model")
)
```

The MD4 route instead adds one explicit intercept-only structured covariate
field. The structured term is supplied in the `impute` formula, not inherited
from the response model:

```r
drmTMB(
  bf(y ~ z + mi(x), sigma ~ 1),
  data = dat,
  impute = list(x = x ~ z + relmat(1 | line, Q = Q)),
  missing = miss_control(predictor = "model")
)
```

The response model uses the usual Gaussian conditional density:

```text
y_i | x_i, z_i ~ Normal(mu_i, V_i + sigma_i^2)
mu_i = eta_without_x_i + beta_x x_i
```

The fixed-effect predictor model is a second Gaussian likelihood:

```text
x_i ~ Normal(W_i alpha, sigma_x^2)
```

With the MD3b grouped route, this becomes:

```text
u_g ~ Normal(0, 1)
x_i ~ Normal(W_i alpha + sd_x_group u_group[i], sigma_x^2)
```

With the MD4 structured route, this becomes:

```text
u_x ~ Normal(0, sd_x_struct^2 Q_x^-1)
x_i ~ Normal(W_i alpha + a_i u_x[node_i], sigma_x^2)
```

Here `Q_x` is the precision matrix built by the explicit `phylo()`,
`spatial()`, `animal()`, or `relmat()` covariate term, and `a_i` is the
structured design value. The first fitted MD4 slice is intercept-only, so
`a_i = 1` in the supported public syntax.

For observed `x_i`, TMB uses the observed value in both the predictor likelihood
and the response mean. For missing `x_i`, TMB treats `x_i` as a random effect
and integrates it by the Laplace approximation. With MD3b, the group-level
covariate intercepts are also TMB random effects; with MD4, the structured
covariate field is also a TMB random effect. With absent random-effect factors
omitted, the fitted objective is the joint observed-data likelihood:

```text
L(theta) = integral p(y_obs | x_obs, x_mis, theta_y)
                    p(x_obs, x_mis | theta_x)
                    p(u_group)
                    p(u_x)
                    d x_mis d u_group d u_x
```

The implementation stores `has_mi`, the `mi(x)` column index in the response
design, the reconstructed `x` vector, the observed/missing predictor mask, and
the fixed-effect `X_mi` matrix for the predictor model. The model matrix for
`mi(x)` contains a finite placeholder only so base R can build `X_mu`; the TMB
objective replaces that column by the observed or latent `x_i` before evaluating
the likelihood. `fit$missing_data$predictors` records original-row and model-row
indices for missing `x`; for MD3b it also records the grouping variable and
number of group levels, and for MD4 it records the structured marker, grouping
variable, levels, and latent-field size. `imputed()` extracts these fitted
missing-predictor conditional modes from the
optimized TMB random effects. When `sdreport()` is available, it also reports
the corresponding likelihood-based conditional standard errors from the random
effect covariance approximation. These are not posterior means, credible
intervals, simulated imputations, or multiple-imputation pooling summaries.

## Binary Missing Predictors In Gaussian Location Models

MD6a adds the first non-Gaussian missing-predictor route. The response model is
still a univariate Gaussian location model with one additive `mi(x)` term, but
the missing predictor is binary. The predictor model is fixed-effect
Bernoulli/logit:

```r
drmTMB(
  bf(y ~ z + mi(treatment), sigma ~ 1),
  data = dat,
  impute = list(
    treatment = impute_model(treatment ~ z, family = binomial())
  ),
  missing = miss_control(predictor = "model")
)
```

Let

```text
pi_i = logit^-1(W_i alpha)
mu_i(x) = eta_without_x_i + beta_x x
```

For observed binary predictors, the row contributes the Bernoulli predictor
likelihood and, when the response is observed, the Gaussian response density:

```text
log L_i = log p(x_i | pi_i) + observed_y_i log p(y_i | mu_i(x_i), sigma_i)
```

For missing binary predictors, TMB does not create a continuous latent random
effect. It sums exactly over the two possible states:

```text
log L_i =
  logspace_add(
    log(1 - pi_i) + observed_y_i log p(y_i | mu_i(0), sigma_i),
    log(pi_i)     + observed_y_i log p(y_i | mu_i(1), sigma_i)
  )
```

When both the response and the binary predictor are missing, the response term
is zero and the Bernoulli states sum to one. The row is retained for accounting
but contributes no direct likelihood. `imputed()` reports the fitted
conditional probability `Pr(x_i = 1 | observed data)` for missing binary
predictors. For rows with an observed response, that probability combines the
Bernoulli predictor model and the Gaussian response likelihood; for rows with a
missing response, it is the prior probability from the predictor model. The
first binary route does not report conditional standard errors.

MD6a accepts observed binary predictors represented as logical values, two-level
factors, two-level character values, or numeric/integer 0/1 values. It rejects
grouped or structured binary predictor models, count predictors, multiple
missing predictors, and dense known sampling covariance. Count predictors use
the separate MD7b, MD7c, and MD7e routes.

## Binary Missing Predictors In Poisson Mean Models

MD9a opens the first non-Gaussian response missing-predictor route. The response
model is an ordinary fixed-effect Poisson mean model with one additive binary
`mi(x)` term:

```r
drmTMB(
  bf(count ~ z + mi(treatment)),
  family = poisson(),
  data = dat,
  impute = list(
    treatment = impute_model(treatment ~ z, family = binomial())
  ),
  missing = miss_control(predictor = "model")
)
```

Let

```text
pi_i = logit^-1(W_i alpha)
eta_yi(x) = o_i + eta_without_x_i + beta_x x
mu_yi(x) = exp(eta_yi(x))
```

For observed binary predictors, the row contributes the Bernoulli
predictor-model likelihood and the Poisson response likelihood:

```text
log L_i = log p(x_i | pi_i) + log Poisson(y_i | mu_yi(x_i))
```

For missing binary predictors, TMB sums exactly over the two possible states:

```text
log L_i =
  logspace_add(
    log(1 - pi_i) + log Poisson(y_i | mu_yi(0)),
    log(pi_i)     + log Poisson(y_i | mu_yi(1))
  )
```

This is the same finite-state observed-data idea as MD6a, but the response term
is the Poisson count density. The Poisson response must be observed in MD9a:
At the MD9a historical checkpoint, `miss_control(response = "include")` was
limited to Gaussian response models. The route then rejected zero-inflated Poisson formulas, Poisson response
random effects, structured Poisson response terms, non-binary missing predictor
families, and ordinary missing predictors outside the explicit `mi()` term.

## Ordered Missing Predictors In Gaussian Location Models

MD6b extends the finite-state missing-predictor route to one ordered
categorical predictor in a univariate Gaussian location model. The predictor
model is fixed-effect cumulative logit:

```r
drmTMB(
  bf(y ~ z + mi(score), sigma ~ 1),
  data = dat,
  impute = list(
    score = impute_model(score ~ z, family = cumulative_logit())
  ),
  missing = miss_control(predictor = "model")
)
```

Let

```text
Pr(x_i <= k) = logit^-1(c_k - W_i alpha)
mu_i(k) = eta_without_x_i + X_mu_state[i, k, ] beta_mu
```

where `c_1 < ... < c_{K-1}` are ordered predictor-model cutpoints. The
state-specific response design `X_mu_state` is needed because an ordered factor
can change several response-model contrast columns, not just one numeric
slope.

For observed ordered predictors, the row contributes the ordinal
predictor-model likelihood and, when the response is observed, the Gaussian
response density:

```text
log L_i = log p_ord(x_i | W_i alpha, c)
          + observed_y_i log p(y_i | mu_i(x_i), sigma_i)
```

For missing ordered predictors, TMB sums exactly over the ordered categories:

```text
log L_i =
  logsumexp_k(
    log p_ord(k | W_i alpha, c)
    + observed_y_i log p(y_i | mu_i(k), sigma_i)
  )
```

When both the response and the ordered predictor are missing, the response term
is zero and the ordinal probabilities sum to one. The row is retained for
accounting but contributes no direct likelihood. `imputed()` reports the
conditional expected ordered-category score, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
conditional level probabilities for missing rows.

MD6b accepts ordered factors and numeric/integer category scores with at least
three categories represented in the observed predictor values. The ordered
slice itself rejects unordered factors, grouped or structured ordered
predictor models, multiple missing predictors, and dense known sampling
covariance. Count predictors use the separate MD7b, MD7c, and MD7e count
routes rather than the ordered finite-state route.

## Unordered Missing Predictors In Gaussian Location Models

MD6c adds one unordered categorical predictor in a univariate Gaussian location
model. The predictor model is fixed-effect baseline-category softmax:

```r
drmTMB(
  bf(y ~ z + mi(habitat), sigma ~ 1),
  data = dat,
  impute = list(
    habitat = impute_model(habitat ~ z, family = categorical())
  ),
  missing = miss_control(predictor = "model")
)
```

Let the first level be the baseline category. For `k > 1`:

```text
eta_ik = W_i alpha_k
Pr(x_i = 1) = 1 / (1 + sum_{k=2}^K exp(eta_ik))
Pr(x_i = k) = exp(eta_ik) / (1 + sum_{h=2}^K exp(eta_ih))
```

The row likelihood has the same finite-state shape as MD6b, but with unordered
softmax probabilities instead of cumulative-logit probabilities:

```text
observed x_i:
  log L_i = log p_cat(x_i | W_i alpha)
            + observed_y_i log p(y_i | mu_i(x_i), sigma_i)

missing x_i:
  log L_i = logsumexp_k(
    log p_cat(k | W_i alpha)
    + observed_y_i log p(y_i | mu_i(k), sigma_i)
  )
```

The state-specific response design `X_mi_state_mu` is required because changing
an unordered factor level can change several response-model contrast columns.
`imputed()` reports the conditional modal category score for missing rows, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
conditional level probabilities.

MD6c accepts unordered factors, character predictors, and numeric/integer
category scores when at least three categories are represented among observed
predictor values. The unordered slice itself rejects ordered factors, grouped
or structured categorical predictor models, multiple missing predictors, and
dense known sampling covariance. Count predictors use the separate MD7b, MD7c,
and MD7e count routes rather than the unordered finite-state route.

## Strict Proportion Missing Predictors In Gaussian Location Models

MD7a adds one strict proportion predictor in a univariate Gaussian location
model. The predictor model is fixed-effect beta:

```r
drmTMB(
  bf(y ~ z + mi(cover), sigma ~ 1),
  data = dat,
  impute = list(
    cover = impute_model(cover ~ z, family = beta_family())
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the same mean-scale parameterization as beta response
models:

```text
logit(m_i) = W_i alpha
phi = 1 / sigma_mi^2
x_i ~ Beta(m_i phi, (1 - m_i) phi)
```

For observed `cover_i`, the row contributes the beta predictor-model
likelihood and, when the response is observed, the Gaussian response density.
For missing `cover_i`, TMB integrates over the possible proportion values with
the frozen 15-node Gauss-Legendre rule on `(0, 1)`. The log-sum is the
unnormalised marginal (no `log_mass`). Mid-range Beta logLik error versus
`integrate()` is about `2.6e-5`. U-shaped Beta (`mu` 0.02 or 0.10 with
`sigma = 1`) is a known leftover that refs #1476. After the TMB fit,
class `drmTMB_mi_quadrature_inaccurate` warns when any enabled `mi()`
term has an estimated missing-row Beta or zero-one-Beta prior mean at
or inside `0.10` of 0 or 1. That boundary is the measured 15-node
failure: `|logLik - log integrate()|` is `4.65e-3` at `mu = 0.10`,
`sigma = 1` and `4.81e-3` at `mu = 0.02`, `sigma = 1`. The pinched
`mu = 0.10`, `sigma = 0.2` case stays inside `2.6e-5`, so a mu-only
threshold is conservative there. The check is R-only on the fitted
`mu`, loops both `mi()` slots, and is not applied before the Julia
branch (Julia already refuses Beta/Gamma `mi()`). A NA or NaN fitted
missing-row mean stops with class `drmTMB_mi_quadrature_guard_nonfinite`
instead of being dropped from the check (refs #1532). The missing-row
marginal is still

```text
x_q = (z_q + 1) / 2
log L_i = log sum_q
  w_q p_beta(x_q | m_i, sigma_mi)
  p(y_i | mu_i(x_q), sigma_i) ^ observed_y_i
```

When both the response and the strict proportion predictor are missing, the
row is retained for accounting but contributes no direct likelihood.
`imputed()` reports the conditional quadrature mean for missing rows, and
`fit$missing_data$predictors[[name]]$quadrature_probabilities` stores the
normalized quadrature weights.

MD7a accepts numeric predictors strictly inside `(0, 1)`. It rejects exact 0
or 1 values, grouped or structured beta predictor models, multiple missing
predictors, and dense known sampling covariance.

## Boundary Proportion Missing Predictors In Gaussian Location Models

MD7d adds one boundary-proportion predictor in a univariate Gaussian location
model. The predictor model is fixed-effect zero-one beta:

```r
drmTMB(
  bf(y ~ z + mi(cover), sigma ~ 1),
  data = dat,
  impute = list(
    cover = impute_model(cover ~ z, family = zero_one_beta())
  ),
  missing = miss_control(predictor = "model")
)
```

The first fitted zero-one beta predictor slice uses the `impute` formula for
the interior mean and estimates constant predictor-model `sigma`, `zoi`, and
`coi`:

```text
logit(m_i) = W_i alpha
phi = 1 / sigma_mi^2
zoi = Pr(x_i is exactly 0 or 1)
coi = Pr(x_i is exactly 1 | x_i is exactly 0 or 1)
```

For an observed predictor value, the row contribution is:

```text
x_i = 0:
  log zoi + log(1 - coi)

x_i = 1:
  log zoi + log coi

0 < x_i < 1:
  log(1 - zoi) + log BetaDensity(x_i | m_i phi, (1 - m_i) phi)
```

When the predictor is missing and the response is observed, TMB sums exact
zero and exact one mass together with deterministic interior beta quadrature:

```text
log L_i = log sum_q w_q
  p_zero_one_beta(x_q | m_i, sigma_mi, zoi, coi)
  p(y_i | mu_i(x_q), sigma_i)
```

The zero and one nodes are exact point masses with weights 1. Interior nodes
are the same frozen 15-node Gauss-Legendre rule as the strict beta route.
When both the response and the boundary-proportion
predictor are missing, the row is retained for accounting but contributes no
direct
likelihood. `imputed()` reports the fitted conditional quadrature mean for
missing rows, and `fit$missing_data$predictors[[name]]$quadrature_probabilities`
stores the normalized zero, interior, and one weights.

MD7d accepts numeric predictors whose observed values are finite and in
`[0, 1]`, with at least one observed interior value to identify the beta
component. It rejects out-of-range values, non-numeric predictors, grouped or
structured zero-one beta predictor models, multiple missing predictors, and
dense known sampling covariance.

## Denominator-Aware Proportion Missing Predictors In Gaussian Location Models

MD7f adds one denominator-aware proportion predictor in a univariate Gaussian
location model. The response model uses the proportion variable through
`mi(cover)`, while the predictor model uses success counts and known trial
denominators:

```r
drmTMB(
  bf(y ~ z + mi(cover), sigma ~ 1),
  data = dat,
  impute = list(
    cover = impute_model(
      success ~ z,
      family = beta_binomial(),
      trials = trials
    )
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the same beta-binomial parameterization as a
beta-binomial response model:

```text
logit(m_i) = W_i alpha
phi = 1 / sigma_mi^2
k_i | n_i, m_i, phi ~ BetaBinomial(n_i, m_i phi, (1 - m_i) phi)
x_i = k_i / n_i
```

For an observed success count, the row contributes the beta-binomial
predictor-model likelihood and, when the response is observed, the Gaussian
response density using `x_i = k_i / n_i`. For a missing success count, TMB sums
over all possible success counts for that row:

```text
log L_i = log sum_{k = 0}^{n_i}
  p_betabinom(k | n_i, m_i, sigma_mi)
  p(y_i | mu_i(k / n_i), sigma_i) ^ observed_y_i
```

When both the response and the success count are missing, the row is retained
for accounting but contributes no direct likelihood. `imputed()` reports the
conditional proportion mean for missing rows, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
normalized success-count probabilities over `0, ..., n_i`.

MD7f requires complete positive integer trial counts. Observed success counts
must be integers between zero and the trial count, and observed `mi()`
proportions must equal success divided by trials. It rejects grouped or
structured beta-binomial predictor models, multiple missing predictors, and
dense known sampling covariance.

## Poisson Count Missing Predictors In Gaussian Location Models

MD7b adds one non-negative integer count predictor in a univariate Gaussian
location model. The predictor model is fixed-effect Poisson:

```r
drmTMB(
  bf(y ~ z + mi(abundance), sigma ~ 1),
  data = dat,
  impute = list(
    abundance = impute_model(abundance ~ z, family = poisson())
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the log-mean parameterization:

```text
log(lambda_i) = W_i alpha
x_i ~ Poisson(lambda_i)
```

For observed `abundance_i`, the row contributes the Poisson predictor-model
likelihood and, when the response is observed, the Gaussian response density.
For missing `abundance_i`, TMB sums over a deterministic count support
`k = 0, ..., K`:

```text
log L_i = log sum_k
  p_pois(k | lambda_i)
  p(y_i | mu_i(k), sigma_i) ^ observed_y_i
```

When both the response and the count predictor are missing, the row is retained
for accounting but contributes no direct likelihood. `imputed()` reports the
conditional expected count for missing rows, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
normalized count-state probabilities over the finite support.

MD7b accepts numeric or integer predictors whose observed values are finite
non-negative integers. It rejects negative, fractional, and non-finite count
values, grouped or structured Poisson predictor models, multiple missing
predictors, and dense known sampling covariance. The count support is
deliberately bounded in this first slice; very wide count supports error rather
than silently fitting a fragile approximation.

## Negative-Binomial Count Missing Predictors In Gaussian Location Models

MD7c adds one overdispersed non-negative integer count predictor in a univariate
Gaussian location model. The predictor model is fixed-effect NB2:

```r
drmTMB(
  bf(y ~ z + mi(abundance), sigma ~ 1),
  data = dat,
  impute = list(
    abundance = impute_model(abundance ~ z, family = nbinom2())
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the same NB2 mean-overdispersion parameterization as a
count response model:

```text
log(mu_xi) = W_i alpha
sigma_x > 0
Var(x_i | mu_xi, sigma_x) = mu_xi + sigma_x^2 mu_xi^2
```

For observed `abundance_i`, the row contributes the NB2 predictor-model
likelihood and, when the response is observed, the Gaussian response density.
For missing `abundance_i`, TMB sums over a deterministic count support
`k = 0, ..., K`:

```text
log L_i = log sum_k
  p_nb2(k | mu_xi, sigma_x)
  p(y_i | mu_i(k), sigma_i) ^ observed_y_i
```

When both the response and the count predictor are missing, the row is retained
for accounting but contributes no direct likelihood. `imputed()` reports the
conditional expected count for missing rows, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
normalized count-state probabilities over the finite support.

MD7c accepts numeric or integer predictors whose observed values are finite
non-negative integers. It rejects negative, fractional, and non-finite count
values, grouped or structured NB2 predictor models, hurdle count predictor
models, multiple missing predictors, and dense known sampling covariance. The
count support is deliberately bounded; very wide NB2 supports error rather than
silently fitting a fragile finite-sum approximation.

## Zero-Truncated Count Missing Predictors In Gaussian Location Models

MD7e adds one positive count predictor in a univariate Gaussian location model.
The predictor model is fixed-effect zero-truncated NB2:

```r
drmTMB(
  bf(y ~ z + mi(abundance), sigma ~ 1),
  data = dat,
  impute = list(
    abundance = impute_model(abundance ~ z, family = truncated_nbinom2())
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the same untruncated NB2 mean and overdispersion
parameters as the response-family route, then conditions on a positive count:

```text
log(mu_xi) = W_i alpha
sigma_x > 0
p_+(mu_xi, sigma_x) = 1 - p_nb2(0 | mu_xi, sigma_x)
p_zt(k | mu_xi, sigma_x) = p_nb2(k | mu_xi, sigma_x) / p_+
  for k = 1, 2, ...
```

For observed `abundance_i`, the row contributes the zero-truncated NB2
predictor-model likelihood and, when the response is observed, the Gaussian
response density. For missing `abundance_i`, TMB sums over a deterministic
positive count support `k = 1, ..., K`:

```text
log L_i = log sum_k
  p_zt(k | mu_xi, sigma_x)
  p(y_i | mu_i(k), sigma_i) ^ observed_y_i
```

When both the response and the positive-count predictor are missing, the row is
retained for accounting but contributes no direct likelihood. `imputed()`
reports the conditional expected positive count for missing rows, and
`fit$missing_data$predictors[[name]]$conditional_probabilities` stores the
normalized positive-count probabilities over the finite support.

MD7e accepts numeric or integer predictors whose observed values are finite
positive integers. It rejects zero, negative, fractional, and non-finite count
values, grouped or structured zero-truncated NB2 predictor models, hurdle count
predictor models, multiple missing predictors, and dense known sampling
covariance. Use `nbinom2()` instead when zero is a possible predictor value.

## Lognormal Positive Continuous Missing Predictors In Gaussian Location Models

MD8a adds one positive continuous predictor in a univariate Gaussian location
model. The predictor model is fixed-effect lognormal:

```r
drmTMB(
  bf(y ~ z + mi(biomass), sigma ~ 1),
  data = dat,
  impute = list(
    biomass = impute_model(biomass ~ z, family = lognormal())
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model is Gaussian on the log scale:

```text
log(x_i) ~ Normal(W_i alpha, sigma_x^2)
mu_i(x) = eta_without_x_i + beta_x x
```

For observed `biomass_i`, the row contributes the lognormal predictor-model
likelihood and, when the response is observed, the Gaussian response density:

```text
log L_i =
  log Normal(log x_i | W_i alpha, sigma_x)
  - log x_i
  + observed_y_i log Normal(y_i | mu_i(x_i), sigma_i)
```

For missing `biomass_i`, TMB integrates over standardized log-scale predictor
states by deterministic Gauss-Hermite quadrature. With standard-normal
quadrature nodes `q_k` and weights `w_k`,

```text
x_ik = exp(W_i alpha + sigma_x q_k)

log L_i =
  log sum_k
    w_k p(y_i | mu_i(x_ik), sigma_i) ^ observed_y_i
```

When both the response and the positive predictor are missing, the row is
retained for accounting but contributes no direct likelihood. `imputed()`
reports the fitted conditional quadrature mean for missing rows, and
`fit$missing_data$predictors[[name]]$quadrature_probabilities` stores the
normalized quadrature weights after conditioning on the observed response.

MD8a accepts numeric predictors whose observed values are finite and greater
than zero. It rejects zero, negative, and non-finite values, grouped or
structured lognormal predictor models, semi-continuous predictors with exact
zeros, multiple missing predictors, and dense known sampling covariance.

## Gamma Positive Continuous Missing Predictors In Gaussian Location Models

MD8b adds a second positive continuous predictor route in a univariate Gaussian
location model. The predictor model is fixed-effect Gamma mean-CV:

```r
drmTMB(
  bf(y ~ z + mi(biomass), sigma ~ 1),
  data = dat,
  impute = list(
    biomass = impute_model(biomass ~ z, family = Gamma(link = "log"))
  ),
  missing = miss_control(predictor = "model")
)
```

The predictor model uses the same Gamma mean-CV parameterization as a Gamma
response model:

```text
mu_xi = exp(W_i alpha)
sigma_x > 0
shape_x = 1 / sigma_x^2
scale_xi = mu_xi sigma_x^2
x_i ~ Gamma(shape_x, scale_xi)
```

For observed `biomass_i`, the row contributes the Gamma predictor-model
likelihood and, when the response is observed, the Gaussian response density:

```text
log L_i =
  log GammaDensity(x_i | shape_x, scale_xi)
  + observed_y_i log Normal(y_i | mu_i(x_i), sigma_i)
```

For missing `biomass_i`, TMB integrates over positive predictor states by a
81-node posterior-mode sinh-mapped trapezoid rule on `u = log(x)`. The
integrand, its gradient and its Hessian are all on `u = log(x)` and carry the
`dx/du` Jacobian. Exactly twelve safeguarded Newton steps start at
`log(mu_xi)`. Each step proposes (A) the clamped log-`x` Newton step and (B) a
Newton step on `G(x) = g / x`, written with the log-`x` derivatives as
`x_new / x = (H - 2g) / (H - g)`, and keeps the proposal with the larger log
integrand. B crosses decades of `x` in one step where A moves a fixed 0.5 in
`u`; five A-only steps stop about 15 score units short of the mode at the
pole rows, and five steps of either kind stop short when `exp(eta)` at the
prior mean is about `8e3` or more (#1532 raised the lock to twelve). The
derivatives use the log Gamma prior plus each response family's own
log-density gradient and Hessian (analytic Gaussian and Poisson;
Poisson adds `(y - mu) eta'(x)` and the matching curvature). There is no
data-dependent stop, and nodes are placed only after step 12. A node with
`u_q > 500` keeps a finite `x` for reporting and drops its `w cosh(t)` weight
so the cap is not a quadrature mass. A NaN or `-Inf` row is
`drmTMB_mi_quadrature_nonfinite`, raised from the C++ tape token through
`drm_rethrow_mi_quadrature_error` and from non-finite `fn`/`gr` at the start
and the fitted parameter. The abort watches every `mi()` term (both
`missing_predictor` slots), not only the first. There is no CV branch (#1477).
After a successful fit, class `drmTMB_mi_quadrature_inaccurate` warns
when the estimated Gamma `mi()` CV is at least 3. That threshold was set
from the earlier five-step, 51-node measurements (12% of an 80-row `(mu, y)`
scan exceeded `1e-4`, worst `1.47`) and has not been re-derived for the
81-node rule, which meets `1e-4` per row at CV 3 and 5 on the tested grid
(#1532). The same helper also
warns for Beta / zero-one-Beta missing-row means near 0 or 1. A NA, NaN,
or infinite fitted log CV, or a CV that overflows `exp()`, stops with class
`drmTMB_mi_quadrature_guard_nonfinite` rather than skipping the check
(refs #1532).

The rule is a sinh map rather than Gauss-Hermite because the log-`x` integrand
has the exponential left tail `exp(shape * u)`, `shape = 1 / CV^2`. A Gaussian
node rule cannot reach it: at CV 1 the 51-node Gauss-Hermite rule missed the
tail mass and was `0.28` log units off at the pole. At CV 3 and above the
shape is `1/9` or smaller, so the left tail `exp(u / 9)` needs a wider span
than `t` in `[-5, 4]`; the rule now uses 81 nodes on `t` in `[-7, 4]`
(#1532).

```text
u = log(x)
t_q equally spaced on [-7, 4], 81 nodes, step h
u_q = mode + sigma_u sinh(t_q),   sigma_u = 1 / sqrt(-H)
x_q = exp(min(u_q, 500))
# if u_q > 500 the term is dropped (log weight -> -1e300)

log L_i =
  log sum_q
    h p_gamma(x_q | shape_x, scale_xi)
    p(y_i | mu_i(x_q), sigma_i) ^ observed_y_i
    x_q
    sigma_u cosh(t_q)
```

When both the response and the positive predictor are missing, the row is
retained for accounting but contributes no direct likelihood. `imputed()`
reports the fitted conditional quadrature mean for missing rows, and
`fit$missing_data$predictors[[name]]$quadrature_probabilities` stores the
normalized quadrature weights after conditioning on the observed response.

MD8b accepts numeric predictors whose observed values are finite and greater
than zero. It rejects zero, negative, and non-finite values, non-log Gamma
links, grouped or structured Gamma predictor models, semi-continuous predictors
with exact zeros, multiple missing predictors, and dense known sampling
covariance.

## Tweedie Semi-Continuous Missing Predictors In Gaussian Location Models

MD8c adds one non-negative semi-continuous predictor in a univariate Gaussian
location model. The predictor model is fixed-effect Tweedie:

```r
drmTMB(
  bf(y ~ z + mi(biomass), sigma ~ 1),
  data = dat,
  impute = list(
    biomass = impute_model(biomass ~ z, family = tweedie())
  ),
  missing = miss_control(predictor = "model")
)
```

The first fitted Tweedie predictor slice estimates the mean and scale but fixes
the predictor-model Tweedie power at 1.5:

```text
mu_xi = exp(W_i alpha)
phi_x = sigma_x^2
power_x = 1.5
x_i ~ Tweedie(mu_xi, phi_x, power_x)
```

The fixed power keeps the first semi-continuous route on the existing
`beta_mi` and `log_sigma_mi` parameter path. Estimating `power_x`, or allowing a
predictor-dependent power formula, needs a later parameter and identifiability
slice.

For observed `biomass_i`, the row contributes the Tweedie predictor-model
likelihood and, when the response is observed, the Gaussian response density:

```text
log L_i =
  log TweedieDensity(x_i | mu_xi, phi_x, power_x)
  + observed_y_i log Normal(y_i | mu_i(x_i), sigma_i)
```

For missing `biomass_i`, TMB integrates over the exact zero mass plus a
deterministic positive-support quadrature grid:

```text
log L_i =
  log sum_q
    w_q p_tweedie(x_q | mu_xi, phi_x, power_x)
    p(y_i | mu_i(x_q), sigma_i) ^ observed_y_i
```

The zero node has weight one and represents the exact Tweedie point mass at
zero. The positive nodes approximate the continuous density over a bounded
support chosen from the observed values and initial predictor-model moments.
When both the response and the Tweedie predictor are missing, the row is
retained for accounting but contributes no direct likelihood. `imputed()`
reports the fitted conditional quadrature mean for missing rows, and
`fit$missing_data$predictors[[name]]$quadrature_probabilities` stores the
normalized zero-plus-positive quadrature weights.

MD8c accepts numeric predictors whose observed values are finite and greater
than or equal to zero, with at least one observed positive value to identify the
continuous component. It rejects negative and non-finite values, grouped or
structured Tweedie predictor models, estimated or predictor-dependent Tweedie
power, multiple missing predictors, and dense known sampling covariance.

## Bivariate Gaussian Response Masks

For independent-observation bivariate Gaussian fits, MD2 uses separate response
masks:

```text
observed_y1_i = 1 if y1_i is observed
observed_y2_i = 1 if y2_i is observed
```

Missing response cells are replaced by an internal finite sentinel after the
masks have been recorded. The sentinel is not part of the likelihood. For each
row, the TMB branch evaluates:

```text
if observed_y1_i = 1 and observed_y2_i = 1:
  -log MVN([y1_i, y2_i]' | [mu1_i, mu2_i]', Omega_i)

if observed_y1_i = 1 and observed_y2_i = 0:
  -log Normal(y1_i | mu1_i, sigma1_i)

if observed_y1_i = 0 and observed_y2_i = 1:
  -log Normal(y2_i | mu2_i, sigma2_i)

if observed_y1_i = 0 and observed_y2_i = 0:
  0
```

The marginal one-response contributions do not contain residual `rho12`.
Complete response pairs are therefore the direct residual-correlation evidence.
The R builder stores complete-pair, `y1`-only, `y2`-only, and both-missing counts
in `fit$missing_data`, and warns when complete pairs are too sparse for the
fitted `rho12` formula. `nobs()` counts rows with at least one observed response.
Response residual matrices set missing response cells to `NA`; Pearson residuals
use the bivariate whitening only for complete pairs and use the marginal
standardization for a `y2`-only row.

Dense bivariate known sampling covariance is deferred for partial-response rows.
The current dense `meta_V(V = V)` route keeps the row-paired `2n` by `2n`
covariance matrix and requires complete response pairs. Component-level slicing
is needed before rows with only one observed response can be combined with dense
known `V`.

## Likelihood Weights

The top-level `weights =` argument supplies row log-likelihood multipliers,
not sampling variances. For independent-row likelihood branches, the TMB
template evaluates:

```text
nll = sum_i w_i {-log f(y_i | theta_i)}
```

where `w_i` is the processed weight after model-row filtering. For the
implemented bivariate Gaussian independent-row path, `w_i` belongs to the
complete response pair:

```text
nll = sum_i w_i {-log f([y1_i, y2_i]' | theta_i)}
```

Known sampling variances or sampling covariance still belong in
`meta_V(V = V)`. When `meta_V(V = V)` supplies a full dense
covariance matrix, `weights =` is rejected for now because the likelihood is a
joint multivariate block rather than a sum of independent row contributions.

Until #1459 is decided, the Gaussian `mi()` prior stays unweighted. That
is the three C++ paths that do `nll -= dnorm(...)` with no `weights(i)`:
location-scale Gaussian at `src/drmTMB.cpp:1434`, the second Gaussian
predictor at `:1475`, and the nbinom2-response copy of the same Gaussian
prior at `:4678`. Every other `mi()` family block multiplies
the prior by `weights(i)` (Dinnage M1). Native TMB emits the classed
warning `drmTMB_mi_weights_prior_unweighted` only on those unweighted
Gaussian paths. `weights = 1` matches the omitted-weights fit. A Gaussian
weight-2 row matches a duplicated row in the response term only; the prior
differs by exactly one unweighted copy of that row. `engine = "julia"`
refuses `mi()` plus non-unit weights for every family, with
`drmTMB_julia_mi_weights_unsupported`, because DRModels.jl ignores
weights on both terms. The weights check runs before the Julia family
check. Weight 0 or `NA` on a row whose `mi()` covariate is missing is the
named error `drmTMB_mi_zero_weight_missing`, not a silent drop. A weight-0
observed-x Gaussian row is skipped with a data-level
`if (asDouble(weights(i)) > 0)` so `y = 1e200` keeps `fn` and `gr`
finite. `predict()` and `simulate()` use the fitted coefficients, allow
`weights = 1`, and refuse non-unit `weights` on an `mi()` fit with
`drmTMB_mi_weights_predict_unsupported`.

## Implemented Gaussian Location-Scale

Gaussian location-scale is implemented for fixed-effect models and for
univariate Gaussian location random intercepts, labelled random intercepts,
independent numeric random slopes, and labelled or unlabelled ordinary
correlated random intercept-slope blocks, residual-scale random intercepts and
independent numeric random slopes in the univariate Gaussian `sigma` formula,
and random-effect scale models for one or more distinct unlabelled `mu` random
intercepts:

```text
y_i | mu_i, sigma_i ~ Normal(mu_i, sigma_i^2)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = eta_mu_i
sigma_i = exp(eta_sigma_i)
```

### Predictor-dependent SD for a Gaussian `sigma` random intercept

In the current native TMB slice, one ordinary random intercept may enter
`eta_sigma`. Its SD can depend on fixed predictors that are constant within
each group:

```text
eta_sigma_i = X_sigma[i, ] beta_sigma + b_sigma,g(i)
b_sigma,g ~ Normal(0, s_g^2)
log(s_g) = W_g' alpha_sigma
```

The corresponding formula is
`sigma ~ 1 + (1 | id), sd(id, dpar = "sigma") ~ habitat`. This models
group-level variation in the latent `log(sigma)` intercept, not residual
`sigma` as a direct response. The route currently requires complete,
unaggregated data and no structured term. It was first checked with a
fixed-effect `mu` formula; one ordinary `mu` random intercept with its own
`sd(id) ~ ...` formula may now accompany it, so the latent `mu` and `log(sigma)`
effects each carry a predictor-dependent SD. A dense Laplace oracle at the fitted
values checks this joint route for a `mu` intercept with a `sigma` slope and with
a `sigma` intercept. Julia parity and interval calibration remain open.

Native Gaussian `mu` SD regression also admits, on complete data, (i) an
unlabelled correlated `(1 + x | id)` block with a separate selected SD formula
per coefficient (or one on the slope alone with a constant intercept SD), checked
against a per-group multivariate-normal likelihood; (ii) an independent
same-group pair `(1 | id) + (0 + x | id)` with one selected SD formula each,
checked against an exact marginal likelihood; and (iii) `relmat()` and
coordinate `spatial()` intercepts with `sd(..., level = "relmat" or "spatial")`,
checked against a dense oracle. A q3 correlated block stays refused. These are
native TMB point-fit checks; Julia parity and interval calibration remain open.

### Numerical guard on the scale linear predictor

The Gaussian density applies a smooth soft-clamp to the per-observation
log-scale `eta_sigma` before exponentiation. The clamp is **exactly the
identity** inside the band `[-12, 12]` and saturates C1-smoothly (via a `tanh`
margin) only beyond each bound, with overall range `[-15, 15]` (so `sigma` is
bounded to roughly `[3e-7, 3.3e6]`):

```text
eta_sigma_guarded_i = softclamp(eta_sigma_i, lo = -12, hi = 12, margin = 3)
sigma_i = exp(eta_sigma_guarded_i)
```

Because it is exactly the identity inside the band, any fit whose fitted
`log(sigma)` stays within `[-12, 12]` -- that is, every well-posed Gaussian fit
-- is unchanged to the bit; the clamp acts only on a runaway scale. (An earlier
pure-softplus form was rejected because it leaked a small bias into the central
band and broke exact-equality and cross-path tests.) Its purpose is purely
numerical: a per-observation
scale random effect -- for example a phylogenetic field on `sigma` with one
observation per group -- can otherwise drive `eta_sigma` to extreme values,
overflow the Gaussian density, and break the inner Laplace solve. For any
well-posed fit the clamp is inactive and does not change the result. It is a
guard, not a model feature: it does not make a per-group scale field
identifiable from a single observation per group, so a fit that relies on the
clamp will still report non-convergence or a non-positive-definite Hessian (see
`docs/design/170-sigma-phylo-conditioning-and-logsigma-clamp.md`). The same
guard applies to `sigma1` and `sigma2` in the bivariate Gaussian density.

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1, sigma ~ x2),
  family = gaussian(),
  data = dat
)
```

With one or more simple random-effect terms in the location model:

```text
y_i | mu_i, sigma_i ~ Normal(mu_i, sigma_i^2)
mu_i = X_mu[i, ] beta_mu + sum_j z_j[i] b_{j, g_j[i]}
sigma_i = exp(X_sigma[i, ] beta_sigma)
b_{j, g} = sd_j * u_{j, g}
u_{j, g} ~ Normal(0, 1)
sd_j = exp(theta_j)
```

For a random intercept, `z_j[i] = 1`. For a simple random slope written as
`(0 + x | id)`, `z_j[i] = x_i`.

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1 + (1 | site) + (0 + x1 | observer), sigma ~ x2),
  family = gaussian(),
  data = dat
)
```

For an ordinary correlated random intercept-slope block:

```text
mu_i = X_mu[i, ] beta_mu + b_0,g[i] + x_i b_1,g[i]

[b_0,g, b_1,g]' ~ MVN(0, Sigma_g)
Sigma_g =
  [sd0^2,          rho_re sd0 sd1;
   rho_re sd0 sd1, sd1^2]

u_g ~ Normal([0, 0]', I)
b_0,g = sd0 * u_0,g
b_1,g = sd1 * (rho_re * u_0,g + sqrt(1 - rho_re^2) * u_1,g)
rho_re = 0.99999999 * tanh(eta_cor)
```

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1 + (1 + x1 | id), sigma ~ x2),
  family = gaussian(),
  data = dat
)
```

or, with an explicit covariance-block label:

```r
drmTMB(
  bf(y ~ x1 + (1 + x1 | p | id), sigma ~ x2),
  family = gaussian(),
  data = dat
)
```

Here `rho_re` is a group-level random-effect correlation. It is extracted via
`corpars$mu` and is not residual `rho12`. In the current univariate Gaussian
implementation, the middle label `p` is retained for naming and future
cross-formula covariance matching; the likelihood is otherwise the same as the
unlabelled `(1 + x1 | id)` block.

For univariate Gaussian structured location and residual-scale intercept models,
the structured field may enter `mu`, `sigma`, or both. For a matching `mu` and
`sigma` pair:

```text
mu_i = X_mu[i, ] beta_mu + s_mu, group[i]
log(sigma_i) = X_sigma[i, ] beta_sigma + s_sigma, group[i]

[s_mu, s_sigma]_g ~ Normal(0, Sigma_structured x K)
Sigma_structured =
  [sd_mu^2, rho_mu_sigma sd_mu sd_sigma;
   rho_mu_sigma sd_mu sd_sigma, sd_sigma^2]
```

For a sigma-only structured intercept, the first equation omits `s_mu`, the
second keeps `s_sigma`, and no correlation parameter is estimated. For
coordinate spatial models, `K` is built from observed coordinates:

```text
K_coords[l, m] = exp(-d_lm / r)
r = median positive pairwise site distance
Q_coords = K_coords^{-1}
```

The separately routed fixed-kappa mesh/SPDE Gaussian location field does not
use this dense coordinate covariance or a site-to-node lookup. Its metric
coordinates are first created with `spatial_coords()` using an explicit
projected CRS, and `make_mesh()` supplies a finite-element mesh, projection
matrix, and matrices `C0`, `C1`, and `C2`:

```text
y = X beta + A_st omega + epsilon
omega ~ Normal(0, s^2 Q(kappa)^(-1))
Q(kappa) = kappa^4 C0 + 2 kappa^2 C1 + C2
```

The normalized TMB prior is evaluated with
`density::SCALE(density::GMRF(Q(kappa), true), s)(omega)`, which expands to

```text
0.5 * {m log(2 pi) + 2m log(s) - log|Q(kappa)|
       + s^(-2) omega' Q(kappa) omega}.
```

Thus `s` is the direct covariance-scale multiplier, not a precision parameter
and not the reciprocal of the value reported by drmTMB.

Here `kappa > 0` is fixed configuration in inverse coordinate units, not an
estimated or profiled range. The fitted `s` is the GMRF field scale. Since the
projected marginal SD is `s sqrt(a_i' Q(kappa)^(-1) a_i)`, it is generally
location-dependent and must not be described as one uniform field SD. The
first mesh route is exactly univariate Gaussian `mu`, intercept-only, with
`sigma ~ 1`; all mesh slopes, non-Gaussian and bivariate routes, range
estimation, anisotropy, barriers, replicated and spatiotemporal fields remain
outside this likelihood slice.

Phylogenetic models use the tree-derived covariance, `animal()` uses a
pedigree-derived or supplied additive relatedness matrix, and `relmat()` uses a
supplied known covariance or precision. These routes reuse the same
sparse-precision TMB prior shape. The internal TMB names remain generic
(`log_sd_phylo` and `eta_cor_phylo`) for this shared structured-effect layer,
but public output labels the terms as `phylo`, `spatial`, `animal`, or
`relmat`. Conditional effects appear in marker-specific `ranef()` blocks such
as `phylo_mu`, `phylo_sigma`, `spatial_mu`, and `spatial_sigma`.

Matching R syntax:

```r
drmTMB(
  bf(
    y ~ x1 + phylo(1 | species, tree = tree),
    sigma ~ x2 + phylo(1 | species, tree = tree)
  ),
  family = gaussian(),
  data = dat
)

drmTMB(
  bf(
    y ~ x1 + spatial(1 | site, coords = coords),
    sigma ~ x2 + spatial(1 | site, coords = coords)
  ),
  family = gaussian(),
  data = dat
)
```

For animal and lower-level relatedness models, the matching syntax is:

```r
drmTMB(
  bf(
    y ~ x1 + animal(1 | id, Ainv = Ainv),
    sigma ~ x2 + animal(1 | id, Ainv = Ainv)
  ),
  family = gaussian(),
  data = dat
)

drmTMB(
  bf(
    y ~ x1 + relmat(1 | line, Q = Q),
    sigma ~ x2 + relmat(1 | line, Q = Q)
  ),
  family = gaussian(),
  data = dat
)
```

`animal(1 | id, A = A)` and `relmat(1 | id, K = K)` accept covariance or
relatedness matrices. `animal(1 | id, Ainv = Ainv)` and
`relmat(1 | id, Q = Q)` accept inverse relatedness or precision matrices. The
matrix row and column names define the latent structured-effect levels, and
the observed grouping column must match those names.

Matching labelled bivariate `mu1`/`mu2` terms now use the same known precision
route to fit the first q=2 location covariance. Matching all-four labelled
`mu1`/`mu2`/`sigma1`/`sigma2` terms fit the first constant q=4
location-scale covariance block. Pedigree-to-Ainv construction is fitted for
the dense first animal route; large-pedigree sparse precision construction,
labelled structured slope covariance, bridge/inference for matched slope
cells, predictor-dependent relatedness `corpair()` regression, and generic
direct-SD grammar remain planned until their
likelihood, diagnostics, profile or bootstrap interval story, simulation
recovery tests, and examples exist.

The first spatial slope path keeps that covariance but uses two independent
fields:

```text
mu_i = X_mu[i, ] beta_mu + s0_site[i] + x_i s1_site[i]
s0 ~ Normal(0, sd_spatial_intercept^2 K_coords)
s1 ~ Normal(0, sd_spatial_slope^2 K_coords)
Cov(s0, s1) = 0 in this phase
```

The matching syntax is:

```r
drmTMB(
  bf(y ~ x1 + spatial(1 + depth | site, coords = coords), sigma ~ x2),
  family = gaussian(),
  data = dat
)
```

The public SD labels are `spatial(1 | site)` for the spatial intercept field and
`spatial(0 + depth | site)` for the spatial slope field. There is no
intercept-slope `corpair()` row for this slice.

Residual-scale random intercepts and independent numeric random slopes are
implemented on the log-`sigma` scale:

```text
log(sigma_i) = X_sigma[i, ] beta_sigma + sum_j z_j[i] a_{j, g_j[i]}
a_jg = sd_sigma_j * v_jg
v_jg ~ Normal(0, 1)
sd_sigma_j = exp(theta_sigma_j)
```

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1 + (1 | id), sigma ~ x2 + (1 | id) + (0 + w | id)),
  family = gaussian(),
  data = dat
)
```

This is residual-scale heterogeneity. It is distinct from random-effect scale
models such as `sd(id) ~ x_group`.

The implemented random-effect scale grammar can target one or more distinct
unlabelled univariate Gaussian `mu` random intercepts. For one target:

```text
y_ij | mu_ij, sigma_ij, b_j ~ Normal(mu_ij, sigma_ij^2)
mu_ij = X_mu[ij, ] beta_mu + b_j
log(sigma_ij) = X_sigma[ij, ] beta_sigma

b_j = sd_mu_id,j u_j
u_j ~ Normal(0, 1)
log(sd_mu_id,j) = W_id[j, ] alpha_id
sd_mu_id,j = exp(W_id[j, ] alpha_id)
```

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1 + (1 | id), sigma ~ x2, sd(id) ~ x_group),
  family = gaussian(),
  data = dat
)
```

The right-hand side of `sd(id) ~ x_group` is evaluated once per `id` level.
Predictors must be constant within `id` after missing-row filtering. This
models among-group variation in the location random intercept; it is not a
residual-scale model and it is not a second `sigma` formula.

The implemented bivariate Gaussian direct-SD model uses response-specific
location random-effect SD formulas:

```text
[y1_i, y2_i]' ~ MVN([mu1_i, mu2_i]', Omega_i)
mu1_i = X_mu1[i, ] beta_mu1 + b1[id_i]
mu2_i = X_mu2[i, ] beta_mu2 + b2[id_i]
[u1_j, u2_j]' ~ Normal([0, 0]', R_group)
b1_j = sd_mu1_id,j u1_j
b2_j = sd_mu2_id,j u2_j
log(sd_mu1_id,j) = W1_id[j, ] alpha1
log(sd_mu2_id,j) = W2_id[j, ] alpha2
```

Matching R syntax:

```r
drmTMB(
  bf(
    mu1 = y1 ~ x + (1 | p | id),
    mu2 = y2 ~ x + (1 | p | id),
    sigma1 = ~ z1,
    sigma2 = ~ z2,
    rho12 = ~ w,
    sd1(id) ~ x_group1,
    sd2(id) ~ x_group2
  ),
  family = biv_gaussian(),
  data = dat
)
```

`sd1(id)` targets the `mu1` location random-effect SD and `sd2(id)` targets
the `mu2` location random-effect SD. These are Family B direct
variance-component scale models, not residual `sigma1` / `sigma2` models and
not SD regressions for random effects inside the scale formulas.

For several distinct random-intercept targets, the likelihood uses the same
non-centered construction for each component:

```text
mu_i = X_mu[i, ] beta_mu + b_id[id_i] + b_site[site_i]
b_id[j] = sd_mu_id,j u_id,j
b_site[k] = sd_mu_site,k u_site,k
u_id,j, u_site,k ~ Normal(0, 1)
log(sd_mu_id,j) = W_id[j, ] alpha_id
log(sd_mu_site,k) = W_site[k, ] alpha_site
```

Matching R syntax:

```r
drmTMB(
  bf(
    y ~ x1 + (1 | id) + (1 | site),
    sigma ~ x2,
    sd(id) ~ x_group,
    sd(site) ~ site_type
  ),
  family = gaussian(),
  data = dat
)
```

Residuals are not part of the formula grammar. They are computed downstream
from the fitted likelihood.

Implementation notes:

- TMB template: `src/drmTMB.cpp`.
- R builder: `R/drmTMB.R`.
- Positive `sigma` uses `log(sigma_i) = X_sigma beta_sigma`.
- Simulation recovery tests live in
  `tests/testthat/test-gaussian-location-scale.R`.
- Random-effect recovery tests live in
  `tests/testthat/test-gaussian-random-intercepts.R`.
- Random-effect scale recovery tests live in
  `tests/testthat/test-gaussian-random-effect-scale.R`.
- Comparator tests against `lme4` for overlapping Gaussian ML and first-slice
  REML random-effect models live in `tests/testthat/test-comparators.R`.
  Known-`V` REML tests in the same file compare estimates against `metafor`
  and the restricted log likelihood against an independent full Gaussian REML
  calculation.
- The univariate likelihood supports optional known sampling covariance via
  `meta_V(V = V)`, with deprecated `meta_known_V(V = V)` as a compatibility
  alias. It has no residual correlation parameter.

### First-Slice Gaussian REML

`drmTMB(..., REML = TRUE)` uses restricted maximum likelihood for the first
ordinary univariate Gaussian mixed-model and known-`V` meta-analysis slices.
The implemented route keeps the same Gaussian joint likelihood in
`src/drmTMB.cpp`, but asks `TMB::MakeADFun()` to integrate the `beta_mu`
fixed-effect vector together with the ordinary latent `mu` random effects. This
gives the restricted likelihood for the Gaussian mean structure while retaining
conditional modes for `beta_mu`, the ordinary random effects, and the variance
parameters.

The current REML surface is row-specific rather than blanket-narrow. Baseline
univariate Gaussian routes admit dense full-rank `mu` fixed-effect designs,
ordinary `mu` random intercepts or slopes, diagonal or dense known sampling
covariance through `meta_V(V = V)`, predictor-dependent `sigma`, ordinary
`sigma` random effects, matched ordinary `mu`-`sigma` blocks, complete
responses, and unit likelihood weights. Independently validated phylogenetic
routes include univariate mean-side, scale-side, matched q2, direct
`sd_phylo()` scale, and the fitted bivariate covariance layouts through dense
q4. Arc 1a adds pure-`mu`, unlabelled intercept or independent-one-slope
`sigma ~ 1` routes for `spatial()`, `animal()`, and `relmat()` over the exact
discrete domains recorded in the live ledger; univariate scale-side
spatial/animal/relmat REML and selected ordinary q > 2 location blocks are
separate pre-existing admissions. These admissions do not transfer interval,
coverage, `supported`, or AI-REML status to neighbouring rows.

Outside Gaussian models, REML is the approximate joint-Laplace restricted
likelihood (#1742), labelled experimental outside the shapes that passed the
labelling simulation (`drm_reml_shape_simulated()`). It admits every one-response family with at least
one ordinary `mu` random effect: `beta_mu` is integrated together with the random
effects, and so is `theta_ord` for `cumulative_logit()`. Fixed-only, structured,
explicit missing-data and two-response non-Gaussian REML models remain rejected,
as do random effects outside `mu`.
The internal cumulative-logit AGHQ plus Cox-Reid estimator is not exposed by
`drmTMB()` and grants no public fit or reporting permission. REML also rejects
Gaussian row aggregation, sparse fixed-effect matrices, ordinary direct-`sd()`
scale formulas, and any structured layout outside its exact row gate. Arc 1b-S1's one
non-phylogenetic bivariate exception is a matching labelled fixed-covariance
spatial q2 location-intercept block in `mu1` and `mu2`, with intercept-only
`sigma1`, `sigma2`, and `rho12`, complete response pairs, unit weights, no
known `meta_V()` covariance, and no additional ordinary random effect,
direct-SD formula, or `corpair()` regression; it stops at
`point_fit_recovery`.

Arc 1b-S2R adds one parallel supplied-relatedness exception:

```r
drmTMB(
  bf(
    mu1 = y1 ~ x1 + relmat(1 | p | id, K = K),
    mu2 = y2 ~ x2 + relmat(1 | p | id, K = K),
    sigma1 = ~ 1,
    sigma2 = ~ 1,
    rho12 = ~ 1
  ),
  family = biv_gaussian(),
  data = data,
  REML = TRUE
)
```

If \(B=[b_1,b_2]\) stores the two group-level location fields, this cell uses

```text
vec(B) ~ Normal(0, Sigma_K ⊗ K)
Sigma_K =
  [s1^2,              rho_K s1 s2;
   rho_K s1 s2,       s2^2]
```

where `K` is the same named covariance matrix, in the same group-level order,
for both endpoints. Here `rho_K` is the structured location correlation, not
the residual response correlation `rho12`. The implementation reuses the
existing exact-Gaussian TMB structured prior and REML integration of the
location fixed effects; it does not add another likelihood engine. An
independent dense restricted-likelihood
oracle and the retained 2,400-attempt recovery campaign support only
`point_fit_recovery`. Precision input `Q = Q`, `animal()`, unlabelled or
unmatched blocks, slopes, q4+, scale-side structured terms, extra random-effect
layers, incomplete or weighted pairs, non-Gaussian families, intervals, and
coverage remain outside this cell.

The authoritative route-by-route table is
`docs/design/211-structured-reml-status.md`; this likelihood section must not
be read as a family-wide or provider-wide promotion.

For diagonal or dense `meta_V(V = V)`, `drmTMB` reports the full restricted
Gaussian log likelihood:

```text
-0.5 * ((n - p) log(2 pi) + log|Sigma| +
        log|X' Sigma^{-1} X| + r' Sigma^{-1} r)
```

where `Sigma` is the total fitted observation covariance after known sampling
covariance and fitted heterogeneity have been added. `metafor` reports the
same REML estimates under a log-likelihood convention shifted by
`0.5 * log|X'X|`; comparator tests record this expected fixed-design determinant
shift.

For model selection, REML is not the default. AIC/BIC comparisons across
different fixed-effect formulas should use ML (`REML = FALSE`) because REML
integrates over the fitted fixed-effect design. REML is the reporting-grade
Gaussian mixed-model option for variance-component estimation within a fixed
mean structure. The bounded binomial O2 route is diagnostic-only and should
not be used for model selection or scientific reporting.

## Implemented Meta-Analytic Gaussian Regression

Meta-analysis uses the ordinary Gaussian family plus known sampling covariance.
It is not a separate family.

```text
y ~ MVN(mu, V_known + Sigma_unknown)
```

For diagonal `V`, written as `meta_V(V = vi)` in the location formula:

```text
y_i ~ Normal(mu_i, vi_i + sigma_i^2)
log(sigma_i) = X_sigma beta_sigma
```

For dense full or block-diagonal `V`, the implemented likelihood is:

```text
y ~ MVN(mu, V + diag(sigma_i^2))
```

Implementation notes:

- `vi` means known sampling variances, not known standard errors.
- A vector or data column supplies diagonal known sampling variances.
- A matrix supplies dense known sampling covariance and must be symmetric
  positive semidefinite after retained-row subsetting.
- `sigma_i` is the extra heterogeneity SD after known sampling error is added.
- `meta_V()` and deprecated `meta_known_V()` must be treated as covariance
  markers, not as ordinary fixed-effect predictors.
- The marker is removed before model-matrix construction.
- `predict(fit, dpar = "sigma")` returns the unknown heterogeneity SD;
  likelihood, Pearson residuals, and simulation include the known covariance.
- Simulation, missing-row, and likelihood-agreement tests with known `vi` and
  full `V` live in
  `tests/testthat/test-meta-known-v.R`.
- Sparse known covariance is planned for larger phylogenetic and spatial
  workloads.

In meta-analysis prose, `sigma` is the extra heterogeneity SD traditionally
called `tau`. The public API still uses `sigma` for consistency.

## Implemented Student-t Location-Scale-Shape

The first robust continuous likelihood is fixed-effect Student-t regression:

```text
y_i | mu_i, sigma_i, nu_i ~ Student-t(mu_i, sigma_i, nu_i)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_nu_i = X_nu[i, ] beta_nu
mu_i = eta_mu_i
sigma_i = exp(eta_sigma_i)
nu_i = 2 + exp(eta_nu_i)
```

The TMB likelihood includes all Student-t normalizing constants. The
expression below is the density. For `nu < 1e4` the compiled code evaluates
the lgamma difference directly. For `nu >= 1e4` it uses the Stirling series
in `a = nu/2`,

```text
lgamma(a + 1/2) - lgamma(a) - 0.5 log(2 a pi)
  = -0.5 log(2 pi) - 1/(8a) + 1/(192 a^3) - 1/(640 a^5) + ...
```

and `drm_log1p_nonnegative(z^2/nu)` for the kernel. Those two substitutions
are the same function: as `nu` grows the log-density tends to the Gaussian
log-density, and it no longer climbs above that limit because of lgamma
cancellation (#1462). `logLik()` reads this TMB objective.
`fitted_distribution()` uses `stats::dt()`, which was already stable. The
bivariate Student density (`model_type` 20) is a separate expression: in two
dimensions the lgamma difference is exactly `-log(2 pi)`, and the kernel
already uses `drm_log1p_nonnegative`.

```text
z_i = (y_i - mu_i) / sigma_i
log f(y_i) =
  lgamma((nu_i + 1) / 2) - lgamma(nu_i / 2)
  - 0.5 log(nu_i pi) - log(sigma_i)
  - 0.5 (nu_i + 1) log(1 + z_i^2 / nu_i)
```

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1, sigma ~ x2, nu ~ x3),
  family = student(),
  data = dat
)
```

Ordinary unlabelled `mu` random intercepts and independent numeric slopes add
grouped latent effects to `eta_mu_i`, with the same location-scale-shape
likelihood. One complete-data unlabelled correlated `(1 + x | g)` block is also
fitted when it is the only random or structured effect in the model. It uses the
same design-17 map as lognormal:
`rho_re = 0.99999999 * tanh(eta_cor_mu)` and
`u_cond,slope = rho_re * u_intercept + sqrt(1 - rho_re^2) * u_slope`.
Group-level correlation is `rho_re`, never residual `rho12`. Each of the two
standard deviations may have its own `sd()` formula. One unlabelled `spatial()`
intercept or one-slope route on `mu` is recovery-grade, and the exact
`nu ~ phylo(1 | id, tree = tree)` structured intercept is diagnostic-grade. A
complete-data ordinary location intercept can also use a predictor-dependent
latent SD, with `log(tau_g) = W_g alpha`; this is separate from residual
`sigma`. Current evidence for the independent-effect Student-t routes is a
synthetic fit smoke check only. Labelled `mu` slopes, correlated blocks with more
than one slope or beside another random effect, correlated blocks with
missing-response integration, `REML = TRUE` or `engine = "julia"`, `sigma` random
effects, other `nu` random effects, other structured providers, and known
sampling covariance remain planned. Interval coverage for the correlated block
has not been studied. The separate exact `biv_student()` source slice has one
shared intercept-only `nu` and does not inherit this univariate recovery
evidence.

For applied examples, the runnable Student-t question is a sensitivity question:
do conclusions about the location `mu` and scale `sigma` change when the
likelihood estimates the tail-shape parameter `nu` rather than assuming
Gaussian residual tails? This is complementary to `skew_normal()`, which targets
residual asymmetry rather than heavy tails.

## Implemented Skew-Normal Location-Scale-Shape

The first skew-normal path is for continuous responses where residual asymmetry
is part of the scientific question. It uses public moment parameters and
transforms internally to an Azzalini-style skew-normal density. Public `mu` is
the response mean, public `sigma` is the response standard deviation, and `nu`
is the slant or shape parameter:

```text
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_nu_i = X_nu[i, ] beta_nu
mu_i = eta_mu_i
sigma_i = exp(eta_sigma_i)
nu_i = eta_nu_i
delta_i = nu_i / sqrt(1 + nu_i^2)
omega_i = sigma_i / sqrt(1 - 2 * delta_i^2 / pi)
xi_i = mu_i - omega_i * delta_i * sqrt(2 / pi)
z_i = (y_i - xi_i) / omega_i
log f(y_i) = log(2) - log(omega_i) + log phi(z_i) + log Phi(nu_i z_i)
```

Here `phi()` and `Phi()` are the standard normal density and distribution
function. The TMB branch evaluates the last term with its tail-safe
`drm_log_pnorm(nu_i * z_i)` routine. The sign
convention is part of the public contract: `nu_i = 0` gives the Gaussian
location-scale likelihood, `nu_i > 0` gives right-skewed residuals, and
`nu_i < 0` gives left-skewed residuals. Source tests check this orientation
through the third central moment and deterministic recovery cases.

The transform makes `mu_i = E[y_i]` and `sigma_i = SD[y_i]` by construction.
That keeps `fitted()` and `sigma()` aligned with the public response-scale
semantics used by the other fixed-effect families. Source density-contract
tests record the scale map: `RTMBdist::dskewnorm2()` and similar moment-scale
APIs are natural public-scale comparators, while `sn::dsn()` and
`RTMBdist::dskewnorm()` remain useful after transforming to native `xi`,
`omega`, and `alpha`.

Matching R syntax:

```r
drmTMB(
  bf(y ~ x1, sigma ~ x2, nu ~ x3),
  family = skew_normal(),
  data = dat
)
```

The implementation is univariate and admits one ordinary unlabelled random
intercept or one independent numeric slope in `mu`, in addition to fixed
effects. Complete-data models also admit a predictor-dependent SD for an
ordinary location random intercept, `log(tau_g) = W_g alpha`. This adds a
group-level SD regression while leaving the skew-normal moment transformation
and residual slant unchanged. The current route has one synthetic recovery fit;
an independent likelihood oracle and interval calibration remain open.
Correlated or labelled `mu` slopes, predictor-dependent SDs for random slopes,
random effects in `sigma` or `nu`, bivariate responses, `rho12`, `meta_V(V = V)`,
deprecated `meta_known_V(V = V)`, `phylo()`, `spatial()`, `animal()`, and
`relmat()` structured terms, aliases such as `skew ~ x`, and latent `skew(id)`
syntax remain unsupported. The Arc 4c campaign supports
`inference_ready_with_caveats` profile intervals only for the independent
`(0 + x | id)` slope SD under its frozen DGP at true SD 0.50 and M >= 16; it
does not make the family generally inference-ready. See
`docs/dev-log/simulation-artifacts/2026-07-19-arc4c-mu-slope-coverage/README.md`.

## Planned Skew-T Shape Gate

The future skew-t path should come after the skew-normal gate because it has
two shape dimensions that can trade off: residual asymmetry and tail weight.
`tau` is reserved for a second shape parameter but is not current formula
syntax. Before implementation, choose one skew-t density, name its native
parameters, and decide whether `nu` controls asymmetry and `tau` controls tail
thickness:

```r
drmTMB(
  bf(y ~ x1, sigma ~ x2, nu ~ x3, tau ~ x4),
  family = skew_t(),
  data = dat
)
```

This example is planned syntax only. A fitted skew-t route needs density
comparators, skew-normal or Student-t limit checks, recovery for `sigma ~ x`,
`nu ~ x`, and `tau ~ x`, and false-positive checks showing that skewness,
tail thickness, heteroscedasticity, outliers, and ordinary random effects are
not being conflated.

## Implemented Lognormal Location-Scale

The first positive continuous likelihood is fixed-effect lognormal regression:

```text
log(y_i) | mu_i, sigma_i ~ Normal(mu_i, sigma_i^2)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = eta_mu_i
sigma_i = exp(eta_sigma_i)
```

The TMB likelihood is evaluated on the original positive response scale with
the log-Jacobian term:

```text
log_y_i = log(y_i)
log f(y_i) =
  log Normal(log_y_i | mu_i, sigma_i^2) - log_y_i
```

The arithmetic response mean is:

```text
E[y_i] = exp(mu_i + sigma_i^2 / 2)
```

Matching R syntax:

```r
drmTMB(
  bf(
    biomass ~ habitat + phylo(1 | species, tree = tree),
    sigma ~ treatment
  ),
  family = lognormal(),
  data = dat
)

drmTMB(
  bf(
    biomass ~ habitat + relmat(1 | species, K = K),
    sigma ~ treatment
  ),
  family = lognormal(),
  data = dat
)
```

Here `tree` is an ultrametric `phylo` object whose tip labels match `species`;
alternatively, `K` is a named positive-definite relatedness matrix. Supply its
named precision as `Q = Q` instead of `K = K` when that representation is
available.

The native ordinary-intercept SD extension uses
`bf(y ~ x + (1 | id), sigma ~ z, sd(id) ~ w)`. Here
`log(tau_g) = W_g alpha`, and the log-response covariance within group is
`diag(sigma_g^2) + tau_g^2 11'`. The response-scale marginal log likelihood
includes `-sum(log(y))`. Both `tau_g` and residual `sigma_i` describe variation
on the log-response scale; they are separate parameters. The first slice uses
complete data, unlabelled independent location intercepts and fixed sigma
regression. Its independent Cholesky reference supplies an exact numerical oracle.
Other combinations remain required programme work. Current build/check evidence
is retained in `docs/dev-log/general-sd-regression/evidence/lognormal-20261017/`.

A second complete-data slice models the SD of a random effect in the `sigma`
formula:

```r
drmTMB(
  bf(y ~ 1, sigma ~ 1 + (1 | id), sd(id, dpar = "sigma") ~ w),
  family = lognormal(),
  data = dat
)
```

For this model, `log(sigma_gi) = Z_gi gamma + tau_g u_g`, with
`u_g ~ Normal(0, 1)` and `log(tau_g) = W_g alpha`. The SD formula therefore
models the group SD of a latent effect on `log(sigma)`, not residual `sigma`
itself. The first route requires fixed-effect `mu`, one independent `sigma`
random intercept, and `w` constant within `id`. Fitting, point recovery,
coefficient covariance, group-SD prediction, and reduction to the existing
constant-SD model are checked. These are implementation checks, not interval
coverage evidence or Julia parity.

A separate complete-data `mu` route admits two coefficient-specific SD
formulas for one unlabelled ordinary correlated intercept-slope block:

```r
bf(
  y ~ x + (1 + x | id), sigma ~ 1,
  sd(id, dpar = "mu", coef = "(Intercept)") ~ w0,
  sd(id, dpar = "mu", coef = "x") ~ w1
)
```

The block correlation is constant across groups; `w0` and `w1` are each
constant within `id`. A synthetic test checks both SD slopes, group-level SD
predictions, and equivalence to the existing constant-SD q2 fit. Labelled or
larger blocks, interval calibration, and Julia parity remain open.

For lognormal fits, `predict(fit, dpar = "mu")` returns the log-scale
location parameter, `sigma(fit)` returns the log-scale standard deviation, and
`fitted(fit)` returns `E[y_i]` on the original response scale. The response
must be positive and finite after missing-row filtering. Ordinary unlabelled
`mu` random intercepts and independent numeric slopes enter the log-response
location predictor. Arc 3a additionally admits exactly one unlabelled q1
`phylo()` or `relmat()` intercept using `K` or `Q` in `mu`. If `b` is the structured field,
then `eta_mu_i = X_mu[i, ] beta_mu + b_group[i]`, with
`b ~ Normal(0, s_mu^2 K)` (or the equivalent precision representation).
`s_mu` is a covariance multiplier: level `g` has marginal SD
`s_mu * sqrt(K[g, g])`, or `s_mu * sqrt(solve(Q)[g, g])` for a precision input.
It is a common marginal SD only when the covariance has unit diagonal. The new
routes do not admit structured slopes, labels, `sigma` structure, another
random-effect layer, simultaneous structured providers, spatial/animal structure, REML, or a
bivariate lognormal response. The exact Arc 3a cells have point-fit recovery
evidence; intervals and coverage remain untested.

## Implemented Gamma Mean-CV

The first Gamma path is fixed-effect mean-CV regression:

```text
y_i | mu_i, sigma_i ~ Gamma(shape_i, scale_i)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
shape_i = 1 / sigma_i^2
scale_i = mu_i * sigma_i^2
E[y_i] = mu_i
Var[y_i] = mu_i^2 sigma_i^2
```

The TMB likelihood is:

```text
log f(y_i) =
  (shape_i - 1) log(y_i) - y_i / scale_i -
  log Gamma(shape_i) - shape_i log(scale_i)
```

Matching R syntax:

```r
drmTMB(
  bf(
    biomass ~ habitat + phylo(1 | species, tree = tree),
    sigma ~ treatment
  ),
  family = Gamma(link = "log"),
  data = dat
)
```

Here `tree` is an ultrametric `phylo` object whose tip labels match `species`.

For Gamma fits, `predict(fit, dpar = "mu")` and `fitted(fit)` return the
response mean. `sigma(fit)` returns the coefficient of variation, not the
residual standard deviation; the fitted residual standard deviation is
`mu_i * sigma_i`. The response must be positive and finite after missing-row
filtering. Ordinary unlabelled `mu` random intercepts and independent numeric
slopes enter the log-mean predictor. One complete-data unlabelled correlated
`(1 + x | g)` block is also fitted when it is the only random or structured
effect in the model. It uses the same design-17 map as lognormal:
`rho_re = 0.99999999 * tanh(eta_cor_mu)` and
`u_cond,slope = rho_re * u_intercept + sqrt(1 - rho_re^2) * u_slope`.
Group-level correlation is `rho_re`, never residual `rho12`. Each of the two
standard deviations may have its own `sd()` formula. Labels, more than one slope,
missing-response integration, `REML = TRUE` and `engine = "julia"` are refused
for this block, and its interval coverage has not been studied. The existing
`relmat()` intercept and
independent one-slope route remains fitted. Arc 3a additionally admits exactly
one unlabelled q1 `phylo()` intercept in `mu`, using
`eta_mu_i = X_mu[i, ] beta_mu + b_species[i]` and the same scaled structured
Gaussian prior `b ~ Normal(0, s_mu^2 K_phylo)`. For this phylogenetic route,
slopes, labels, `sigma` structure, another random-effect layer, simultaneous
structured providers, spatial effects, REML, and bivariate/mixed Gamma are
not admitted. Animal pedigrees have the separate q1 direct-SD route below.
`s_mu` is the phylogenetic covariance multiplier, so
species `g` has marginal SD `s_mu * sqrt(K_phylo[g, g])`.
The exact Arc 3a cell has point-fit recovery evidence; intervals and coverage
remain untested.

The Gamma animal-scale route uses the same mean-CV likelihood, with a
predictor-dependent multiplier on the existing animal covariance:

```text
log(tau_g) = W_g gamma
b ~ Normal(0, D A D)
D = diag(tau_1, ..., tau_G)
```

For example, `animal(1 | id, pedigree = pedigree)`,
`animal(1 | id, A = A)`, or `animal(1 | id, Ainv = Q)` in the `mu` formula
can be paired with `sd(id, level = "animal") ~ z`. The SD predictor must be constant
within each animal after missing-row filtering. The supplied pedigree scaling
is preserved, so the marginal SD is `tau_g * sqrt(A[g, g])`; the route does not
silently standardize the relationship matrix. This exact q1 route has a
synthetic point-recovery, constant-SD equivalence, and equivalent-likelihood
tests across these input forms. It does not establish interval coverage, Julia
parity, or support for other structured providers, slopes, labels, or
additional random-effect layers.

One complete-data native Gamma route also admits an unlabelled animal
intercept plus one numeric slope with two independent latent fields. Its
coefficient-specific scales are

```text
u0, u1 independently ~ Normal(0, A)
eta_mu_i = X_mu[i, ] beta_mu + tau0_g u0_g + x_i tau1_g u1_g
log(tau0_g) = W0_g alpha0
log(tau1_g) = W1_g alpha1
Cov(eta_mu_i, eta_mu_j) = A[g_i, g_j] * (
  tau0_gi tau0_gj + x_i x_j tau1_gi tau1_gj
)
```

The public formula selects each latent field separately with
`sd(id, level = "animal", dpar = "mu", coef = "(Intercept)") ~ z0` and
`sd(id, level = "animal", dpar = "mu", coef = "x") ~ z1`. It preserves the
existing independent-fields meaning of `animal(1 + x | id)` and does not
introduce intercept-slope correlation. The focused unit-diagonal pedigree
fixture checks point recovery, coefficient-specific predictions, simulation,
save/reload, and constant-SD equivalence. It refuses a zero slope loading and
the exact confounding case where `x` is globally constant and both SD designs
are the same constant. It does not establish the separate Gamma q1 slope-only
`A`/`Ainv` provider rows, Julia parity, or interval coverage; G3 breadth and G5
uncertainty gates remain open.

The labelled form `animal(1 + x | p | id, A = A)`, with the same two `coef`
selected SD formulas, instead fits a correlated block. The stored latent fields
stay unit scale and the per-row SDs multiply them, so the linear predictor adds
`s0_i u0_g + x_i s1_i u1_g` and the unit-scale prior is

```text
(u0, u1) ~ N(0, R (x) A),   R = [[1, rho], [rho, 1]]
rho = 0.999999 * tanh(eta_cor_phylo)
```

With `Q = A^-1`, `n` the number of animals and `q_ab = u_a' Q u_b`, the prior
contributes to the negative log likelihood

```text
0.5 * ( 2 n log(2 pi) + n log(1 - rho^2) - 2 log det Q
        + (q11 - 2 rho q12 + q22) / (1 - rho^2) )
```

The SDs do not appear in this term, because they enter only through the
per-row multipliers in the linear predictor. The correlation is reported as
`cor(mu:(Intercept),mu:x | p | id)`. A labelled term without `sd()` formulas is
refused. `tests/testthat/test-gamma-animal-q2-correlated-sd.R` checks the joint
objective (data plus latent prior, random effects as parameters) against an
independent dense-`A` R computation to 1e-6 on three fixed seeds, with five
emulated bugs that each move it by more than 1e-3, and a second case with a
raw non-unit-diagonal `A` in shuffled order that a correlation-normalised `A`
would fail. Recovery of `rho` uses a loose 0.4 band on three seeds, so the
fixtures are wiring and likelihood-assembly checks, not calibration. Native TMB
only: Julia Gamma remains independent, and interval coverage is open.

Limits of this route, stated because the G1 contract review asked for them
(`docs/dev-log/general-sd-regression/g1-joint-contract-review-20261101.md`,
section 5):

- The structured-field correlation is bounded at `0.999999`
  (`src/drmTMB.cpp`), whereas ordinary correlated random-effect blocks use
  `0.99999999`. The difference is deliberate (the phylogenetic and pair
  association guard was left unchanged), so the reported `rho` and its Wald or
  profile behaviour near the boundary differ between the two kinds of block.
- There is no base nesting fit. A labelled term without `sd()` formulas is
  refused, so "the base correlated fit is recovered when the SD slopes are
  zero" cannot be shown. The oracle and the independent unlabelled fit
  (`rho = 0`) stand in for it.
- There is no simulate-then-refit identity. Marginal simulation (`re.form = NA`)
  is admitted for native structured q2 fits with one SD formula per
  coefficient (Binomial, Poisson, NB2, Gaussian and Gamma; relmat, animal, phylo
  and spatial), including the labelled correlated block: each replicate draws
  unit-scale fields from `R (x) K` with the fitted `rho` and scales each
  coefficient's field by its fitted group SD. This is checked by moment
  comparisons in `tests/testthat/test-q2-sd-marginal-simulate.R` (exact
  Gaussian marginal covariance; sampled latent covariance against
  `D R (x) K D` for the other families), not by a simulate-then-refit recovery
  study. The route is still evidenced by the likelihood oracle and fixed-seed
  recovery. A fitted correlation other than the single structured
  cross-coefficient one, and families outside that list (for example Beta),
  stay refused.
- The identifiability fence refuses an identically zero slope loading and the
  case of a constant slope loading with identical constant SD designs. It does
  not refuse a constant slope loading `c` with the same non-constant SD design
  `w` on both coefficients. There the marginal contribution is
  `tau0(w) u0 + c tau1(w) u1`, identified only through the variation of `w`,
  and with few groups it is close to unidentified. Only the generic Hessian
  diagnostic reports this; full-rank SD designs are necessary, not sufficient.
- The constant `log_sd_phylo` is mapped off whenever SD formulas are present
  (`R/drmTMB.R`, random-effect map), and the coefficient-model gate now
  requires every observation to map to both selected SD rows, as the Binomial
  gate does. The test file asserts that `log_sd_phylo` is not a free parameter.

Native Gamma `mu` SD regression also admits crossed ordinary intercepts
`(1 | g) + (1 | h)` on distinct groups and an ordinary plus `relmat()` intercept
pair, each matched
to a dense Laplace oracle with the Gamma observed information, and an
independent same-group intercept and slope checked only by constant-SD
equivalence and prediction identity (its recovery is weak at 50 groups, so none
is claimed). The ordinary guard admits only those two shapes (crossed
intercepts on distinct groups, or one same-group intercept plus slope pair):
crossed slopes, a slope on a second group and chains of three or more terms are
refused. Julia parity and interval calibration remain open.

Native Gamma `mu` SD regression also admits one unlabelled ordinary intercept
`(1 | g)` beside one unlabelled q1 `animal()`, `phylo()` or `spatial()`
intercept, each with its own SD formula, with fixed `sigma` and complete
responses. The two latent effects enter the same log-mean predictor, with the
structured field's covariance scaled by its per-row SD. For each provider the
fitted log-likelihood matches a dense independent Laplace oracle at the fitted
values (tolerance 1e-5 absolute, non-unit-diagonal `K` stored in shuffled order),
and the constant-SD limit reproduces the additive fit
(`tests/testthat/test-gamma-iid-structured-sd-regression.R`). The ordinary
same-group intercept and slope pair, with a different SD predictor for each
coefficient, is also checked against a dense Laplace oracle at the fitted point
(`tests/testthat/test-nbinom2-gamma-same-group-sd-oracle.R`). This checks the
likelihood assembly only, not the optimiser or standard errors. Two ordinary
intercepts, an ordinary correlated block, an ordinary `sigma` random effect,
missing responses, and a structured slope beside an ordinary intercept stay
refused. Native TMB only: Julia parity is not claimed and no interval
calibration, coverage or simulation campaign exists.

For complete univariate data, a separate ordinary `sigma` random-intercept
route allows the SD of its latent log-CV effect to depend on group-level fixed
predictors:

```r
drmTMB(
  bf(
    biomass ~ habitat,
    sigma ~ 1 + (1 | site),
    sd(site, dpar = "sigma") ~ disturbance
  ),
  family = Gamma(link = "log"),
  data = dat
)
```

Here `sigma` is the Gamma coefficient of variation, and
`sd(site, dpar = "sigma")` models the SD of the random intercept added to
`log(sigma)`. This first cell requires fixed-effect `mu`, one independent
`sigma` intercept, complete responses, and predictors constant within site.
It does not add a free residual scale or change the Gamma mean-CV
parameterization. Synthetic recovery, finite coefficient covariance,
conditional output, save/reload, within-group validation, and constant-SD
equivalence checks pass for the native TMB route. Interval coverage and Julia
parity remain unverified.

## Implemented Tweedie Mean-Scale-Shape

The first Tweedie path is for non-negative semicontinuous responses with exact
zeros and positive continuous values. The implemented public-scale contract is:

```text
y_i | mu_i, sigma_i, nu_i ~ Tweedie(mu_i, phi_i, nu_i)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_nu_i = X_nu[i, ] beta_nu
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
phi_i = sigma_i^2
nu_i = 1 + plogis(eta_nu_i)
E[y_i] = mu_i
Var[y_i] = sigma_i^2 * mu_i^nu_i
1 < nu_i < 2
```

The TMB branch evaluates `dtweedie(y_i, mu_i, phi_i, nu_i, true)`, which
includes the Tweedie density normalizing terms. The first comparator remains
`glmmTMB::tweedie(link = "log")`, which reports Tweedie dispersion `phi`;
tests against that scale should compare `sigma_i^2` with `phi_i` and name the
transform explicitly. The focused test suite also compares an intercept-only
fitted log likelihood with a test-only compound Poisson-Gamma density fixture,
including exact-zero mass and positive-density terms.

Implemented first-slice R syntax:

```r
drmTMB(
  bf(biomass ~ habitat, sigma ~ habitat, nu ~ 1),
  family = tweedie(),
  data = dat
)
```

The implementation is univariate, with intercept-only `nu ~ 1` before
predictor-dependent power models. It admits one ordinary unlabelled random
intercept or one independent numeric slope in `mu`. Negative responses,
correlated or labelled `mu` slopes, random effects in `sigma` or `nu`,
bivariate Tweedie families, mixed-response routes, `rho12`, `meta_V(V = V)`,
zero-inflation or hurdle aliases, and structured effects remain unsupported.
The Arc 4c campaign supports `inference_ready_with_caveats` profile intervals
only for the independent `(0 + x | id)` slope SD under its frozen DGP at true
SD 0.50, Tweedie dispersion 1.4, power 1.5, and M >= 16. See
`docs/dev-log/simulation-artifacts/2026-07-19-arc4c-mu-slope-coverage/README.md`.

## Implemented Beta Mean-Scale

The first beta path is fixed-effect mean-scale regression for strict
continuous proportions:

```text
y_i | mu_i, sigma_i ~ Beta(alpha_i, beta_i)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = logit^{-1}(eta_mu_i)
sigma_i = exp(eta_sigma_i)
phi_i = 1 / sigma_i^2
alpha_i = mu_i phi_i
beta_i = (1 - mu_i) phi_i
E[y_i] = mu_i
Var[y_i] = mu_i (1 - mu_i) sigma_i^2 / (1 + sigma_i^2)
```

The first beta mixed-model slice adds ordinary grouped location random
intercepts and independent numeric slopes before the inverse-logit transform:

```text
eta_mu_i = X_mu[i, ] beta_mu + b0_id[i] + x_i b1_id[i]
b0_j = sd_mu_intercept u0_j
b1_j = sd_mu_slope u1_j
u0_j, u1_j ~ independent Normal(0, 1)
```

The TMB likelihood is:

```text
log f(y_i) =
  log Gamma(phi_i) - log Gamma(alpha_i) - log Gamma(beta_i) +
  (alpha_i - 1) log(y_i) + (beta_i - 1) log(1 - y_i)
```

Matching R syntax:

```r
drmTMB(
  bf(prop ~ habitat, sigma ~ treatment),
  family = beta_family(),
  data = dat
)

drmTMB(
  bf(prop ~ habitat + (1 | plot), sigma ~ treatment),
  family = beta_family(),
  data = dat
)

drmTMB(
  bf(prop ~ habitat + (0 + habitat_score | plot), sigma ~ treatment),
  family = beta_family(),
  data = dat
)
```

Native TMB also supports a predictor-dependent SD for one ordinary Beta
location intercept when responses are complete and `sigma` has fixed effects
only:

```r
drmTMB(
  bf(
    prop ~ habitat + (1 | plot),
    sigma ~ treatment,
    sd(plot) ~ site_covariate
  ),
  family = beta_family(),
  data = dat
)
```

The SD formula models the standard deviation of the latent logit-location
intercept. Its predictor must be constant within `plot`. One higher-information
synthetic recovery fit and a constant-SD equivalence check pass; interval
calibration remains open. This ordinary-group route cannot yet be combined
with Beta's separate phylogenetic direct-SD formula.

For beta fits, `predict(fit, dpar = "mu")` and `fitted(fit)` return the mean
proportion. `sigma(fit)` returns the public scale parameter, not beta
precision; internally `phi_i = 1 / sigma_i^2`. The response must be finite and
strictly between 0 and 1 after missing-row filtering. Ordinary unlabelled
`mu` random intercepts such as `(1 | plot)` and independent numeric slopes
such as `(0 + habitat_score | plot)` enter the logit-`mu` predictor.
Correlated slopes, labelled covariance blocks, `sigma` random effects, exact
0/1 boundary mass through `zero_one_beta()`, known sampling covariance,
structured terms, and bivariate or mixed beta models are later phases. Use
`stats::binomial()` for ordinary event probabilities and `beta_binomial()` for
overdispersed counted successes out of known trials.

## Implemented Zero-One Beta Mean-Scale-Boundary

Zero-one beta models are for continuous proportions where exact 0 and exact 1
are structural boundary outcomes. The interior beta component keeps the same
mean-scale contract as `beta_family()`:

```text
Pr(y_i = 0) = zoi_i (1 - coi_i)
Pr(y_i = 1) = zoi_i coi_i
Pr(0 < y_i < 1) = 1 - zoi_i
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_zoi_i = X_zoi[i, ] beta_zoi + Z_zoi[i, ] diag(sd_zoi) u_zoi
eta_coi_i = X_coi[i, ] beta_coi
sd_zoi_j = exp(log_sd_zoi_j)
u_zoi ~ Normal(0, I)
mu_raw_i = logit^{-1}(eta_mu_i)
mu_i = epsilon_mu + (1 - 2 epsilon_mu) mu_raw_i
sigma_i = exp(eta_sigma_i)
zoi_i = logit^{-1}(eta_zoi_i)
coi_i = logit^{-1}(eta_coi_i)
phi_i = 1 / sigma_i^2
alpha_i = max(mu_i phi_i, epsilon_shape)
beta_i = max((1 - mu_i) phi_i, epsilon_shape)
E[y_i] = (1 - zoi_i) mu_i + zoi_i coi_i
```

Here `epsilon_mu = 1e-12` and `epsilon_shape = 1e-8` are numerical guards in
the fitted likelihood, not changes to the public mean-scale parameterization.
The existing optional log-`sigma` soft clamp, when enabled, is applied before
`sigma_i = exp(eta_sigma_i)`. For the exact `mc-0577` route,
`Z_zoi[i, ] = x_i`, there is one grouping factor `id`, and

```text
eta_zoi_i = X_zoi[i, ] beta_zoi + x_i sd_zoi u_zoi,id[i]
sd_zoi = exp(log_sd_zoi)
u_zoi,g independently ~ Normal(0, 1).
```

The recovery runner calls this natural-scale standard deviation `tau`; thus
`tau` and `sd_zoi` name the same estimand. Under ML, TMB treats `u_zoi` as a
random parameter and uses its Laplace approximation to the marginal likelihood

```text
L_marginal(beta, log_sd_zoi) =
  integral [product_i Pr(y_i | u_zoi) ^ weight_i]
           phi(u_zoi; 0, I) du_zoi.
```

No Jacobian is added for `sd_zoi u_zoi`: this is the fitted non-centred
Gaussian representation, with the standard-normal density included explicitly.

The TMB likelihood is:

```text
log Pr(y_i = 0) = log(zoi_i) + log(1 - coi_i)
log Pr(y_i = 1) = log(zoi_i) + log(coi_i)
log f(0 < y_i < 1) =
  log(1 - zoi_i) +
  log Gamma(alpha_i + beta_i) - log Gamma(alpha_i) - log Gamma(beta_i) +
  (alpha_i - 1) log(y_i) + (beta_i - 1) log(1 - y_i)
```

Matching R syntax:

```r
drmTMB(
  bf(prop ~ habitat, sigma ~ treatment, zoi ~ drought, coi ~ canopy),
  family = zero_one_beta(),
  data = dat
)
```

For zero-one beta fits, `predict(fit, dpar = "mu")` returns the interior beta
mean, `predict(fit, dpar = "zoi")` returns the exact-boundary probability, and
`predict(fit, dpar = "coi")` returns the one-inflation probability conditional
on being at the boundary. `fitted(fit)` returns the unconditional response mean
including boundary mass, `(1 - zoi) * mu + zoi * coi`. `sigma(fit)` returns the
public beta scale parameter for the interior component. Ordinary unlabelled
`mu` random intercepts and independent numeric slopes are implemented. The
Arc 4c campaign supports `inference_ready_with_caveats` profile intervals only
for the independent `(0 + x | id)` slope SD under its frozen DGP at true SD
0.50, interior precision 6.25, 15% labelled structural-boundary allocation,
and M >= 16. Rare beta-labelled draws rounded to exactly one in that campaign,
so this evidence does not establish an exactly 15% observed-boundary design.
See `docs/dev-log/simulation-artifacts/2026-07-19-arc4c-mu-slope-coverage/README.md`.
Exact ordinary q1 `sigma ~ 1 + (1 | id)` and, separately,
`zoi ~ 1 + (1 | id)` random intercepts are point-fit-only, with direct targets
that are not profile-ready. The exact slope-only `zoi` route is also
point-fit-only and requires the same raw symbol in its fixed and random terms,
for example `zoi ~ x + (0 + x | id)`. It does not admit transformed or
mismatched symbols, an intercept-plus-slope term, labels, or covariance.
Correlated or labelled `mu` slopes, `coi` random effects, other `sigma`/`zoi`
slope shapes, joint/covariant and structured effects, profiles, intervals,
coverage, known sampling covariance, denominator syntax, bivariate bounded
responses, and mixed-response bounded models remain planned or unsupported.

## Implemented Beta-Binomial Mean-Overdispersion

Beta-binomial models keep the denominator in the likelihood:

```text
y_i | n_i, p_i ~ Binomial(n_i, p_i)
p_i | mu_i, sigma_i ~ Beta(alpha_i, beta_i)
eta_mu_i = X_mu[i, ] beta_mu + Z_mu[i, j] b_j
log(tau_j) = W_j alpha
tau_j = exp(W_j alpha)
b_j = tau_j u_j
u_j ~ Normal(0, 1)
# q1 animal-pedigree exception: u ~ Normal(0, A), b_g = exp(W_g alpha) u_g
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = logit^{-1}(eta_mu_i)
sigma_i = exp(eta_sigma_i)
phi_i = 1 / sigma_i^2
alpha_i = mu_i phi_i
beta_i = (1 - mu_i) phi_i
E[y_i / n_i] = mu_i
Var(y_i / n_i) =
  mu_i (1 - mu_i) (1 + n_i sigma_i^2) /
  (n_i (1 + sigma_i^2))
```

The TMB likelihood is:

```text
log Pr(y_i | n_i, mu_i, sigma_i) =
  log Gamma(n_i + 1) - log Gamma(y_i + 1) -
  log Gamma(n_i - y_i + 1) +
  log Gamma(phi_i) - log Gamma(n_i + phi_i) +
  log Gamma(y_i + alpha_i) - log Gamma(alpha_i) +
  log Gamma(n_i - y_i + beta_i) - log Gamma(beta_i)
```

Matching R syntax:

```r
drmTMB(
  bf(cbind(successes, failures) ~ habitat + (1 | tray),
     sigma ~ treatment, sd(tray) ~ temperature),
  family = beta_binomial(),
  data = dat
)

drmTMB(
  bf(cbind(successes, failures) ~ habitat + (0 + habitat_score | tray),
     sigma ~ treatment),
  family = beta_binomial(),
  data = dat
)

drmTMB(
  bf(cbind(successes, failures) ~ habitat +
       animal(1 | id, pedigree = pedigree),
     sigma ~ 1,
     sd(id, level = "animal") ~ z),
  family = beta_binomial(),
  data = dat
)
```

For beta-binomial fits, `predict(fit, dpar = "mu")` and `fitted(fit)` return
the success probability. `sigma(fit)` returns the public extra-binomial
variation scale; internally `phi_i = 1 / sigma_i^2`. The response counts must
be finite non-negative integers with positive row totals after missing-row
filtering. Ordinary unlabelled `mu` random intercepts such as `(1 | tray)` and
independent numeric slopes such as `(0 + habitat_score | tray)` enter the logit
success-probability predictor. Native TMB also fits one complete-data ordinary
random intercept on `sigma` when `mu` is fixed; a matching
`sd(id, dpar = "sigma") ~ z` formula makes that intercept's SD depend on a
group-level predictor. A live `engine = "julia"` bridge fit passes synthetic
recovery and target-prediction smoke checks; same-data numerical parity and
interval calibration remain unverified. Correlated slopes, labelled
covariance blocks, known sampling covariance, other structured terms, bivariate
or mixed beta-binomial models, and a possible successes/trials response alias
are later phases. The structured animal exception described below is limited
to one q1 `mu` intercept with pedigree, `A`, or `Ainv` input. One unlabelled
q1 `phylo()` or `relmat()` intercept is also admitted on `mu` (#1282).
The field has prior covariance `sd^2 Q^{-1}` when its SD is constant, so it
enters `eta_mu` without a second multiplication by the SD. With
`sd(id, level = "animal") ~ z` the field has unit scale and is multiplied by
the group's SD. `phylo()` combines with the ordinary `mu` terms, and `relmat()`
with one ordinary intercept and complete responses. No SD formula is fitted
next to `phylo()` or `relmat()`, including one for the ordinary effect.
Structured slopes, labels, simultaneous providers, and spatial terms remain
deferred.

For the complete-data native TMB direct-SD slice, `temperature` must be
constant within `tray`. The `sd(tray)` formula changes the latent intercept SD
on the logit success-probability scale; it does not replace beta-binomial
`sigma`, which controls extra-binomial variation within an observation. One
synthetic recovery fit, independent one-dimensional marginal-likelihood
quadrature, constant-SD equivalence, and profile/bootstrap routing checks pass.
They do not establish interval calibration. Other random effects on `sigma`,
SD formulas targeting slopes, structured effects, and missing-data combinations
remain outside the ordinary direct-SD slice. The separate animal-pedigree
route is complete-data, q1, native TMB, and fixed-`sigma`; use
`sd(id, level = "animal") ~ z` with `animal(1 | id, pedigree = pedigree)`,
`animal(1 | id, A = A)`, or `animal(1 | id, Ainv = Ainv)`. Synthetic tests
check pedigree recovery, constant-SD equivalence, predictions, founder
mapping, and marginal simulation. Supplied-matrix fits check recovery,
group-SD predictions, and likelihood agreement with pedigree under a joint
matrix-label permutation. Julia parity and interval calibration remain open.

## Implemented Cumulative-Logit Ordinal Location

The ordinal path is univariate and location-only, with fixed effects plus
ordinary `mu` random intercepts and independent numeric slopes. The public
`mc-0227` slope cell uses ML-Laplace and remains at `point_fit_recovery`. Its
retained M>=80 O3 study is package-private technical evidence and grants no
public `drmTMB()` interval or reporting permission:

```text
Pr(y_i <= k) = logit^{-1}(theta_k - mu_i)
mu_i = X_mu[i, ] beta_mu
theta_1 < theta_2 < ... < theta_{K-1}
```

The response is represented internally by integer category scores
`1, ..., K`. Ordered factor labels are retained on the fitted object so
simulation can return ordered categories with the original labels. The
location intercept is removed before fitting because a free intercept and free
cutpoints are not jointly identifiable; factor predictors keep ordinary
treatment-contrast columns after the intercept column is dropped.

For category `k`, the TMB branch evaluates:

```text
Pr(y_i = 1) = F(theta_1 - mu_i)
Pr(y_i = k) = F(theta_k - mu_i) - F(theta_{k-1} - mu_i), 1 < k < K
Pr(y_i = K) = 1 - F(theta_{K-1} - mu_i)
```

where `F(a) = logit^{-1}(a)`. The middle-category log probabilities use a
`log(1 - exp(x))` helper on the log-CDF scale so close cutpoints do not lose
the likelihood contribution to cancellation.

Matching R syntax:

```r
drmTMB(
  bf(score ~ habitat),
  family = cumulative_logit(),
  data = dat
)
```

For cumulative-logit fits, `predict(fit, dpar = "mu")` returns the latent
ordinal location. `fitted(fit)` returns the expected ordered-category score
`sum_k k * Pr(y_i = k)`, which is useful as a fitted response summary but is
not a measured continuous outcome. `sigma(fit)` returns a fixed unit vector
because this path fixes the latent logistic scale (unless a `disc` formula is
supplied; see below). The exact `mu ~ phylo(1 | id, tree = tree)` q1 intercept
has local point-fit/extractor evidence. Random effects or structured terms in
`disc`, correlated or labelled ordinary slopes, other structured providers,
known sampling covariance, bivariate ordinal models, and mixed-response
ordinal models are later phases.

### Discrimination (scale) submodel `disc ~ z` (#966)

Owner decision 24(a) (11 Oct 2026, issue #966) adds a fixed-effect
discrimination formula. It answers questions such as "do observers separate
the ordered categories more sharply in one habitat than another?" without
changing what the cutpoints mean:

```text
Pr(y_i <= k) = logit^{-1}(disc_i * (theta_k - mu_i))
log(disc_i)  = Z[i, ] gamma        (no intercept column)
```

Equivalently the latent variable is `y*_i = mu_i + e_i / disc_i` with
standard-logistic `e_i`, so the latent residual scale is `s_i = 1 / disc_i`;
`sigma(fit)` returns `1 / disc` for these fits.

**Identifiability contract.** The `disc` intercept is fixed at
`log(disc) = 0`, i.e. `disc = 1` at the reference row (`z = 0`, or the first
level of each factor). Reason: for any `c > 0`, replacing `theta` by
`c * theta`, `beta_mu` by `c * beta_mu`, and `disc` by `disc / c` leaves every
category probability unchanged, so an intercept for `log(disc)` is aliased
with the overall unit of the latent variable. This is the same constraint the
location intercept already imposes on the location side, and the same one
`ordinal::clm(scale = ~ z)` uses (Christensen, `ordinal` package
documentation, location-scale cumulative link models); clm models
`s = 1 / disc`, so its scale coefficients equal `-gamma`. Writing
`disc ~ 0 + z` is rejected because removing an already-fixed intercept would
let a full set of factor dummies re-introduce the aliased direction.
`disc ~ 1` (or no `disc` formula) gives `disc = 1` and reproduces the
location-only fit bit for bit.

Implementation: `disc` rides the otherwise-unused `X_sigma`/`beta_sigma` slot
of model_type 13, as hurdle `hu` rides `beta_zi`; `profile_fixef_internal()`
maps the public `disc` block to `beta_sigma`. When no `disc` design is
supplied `X_sigma` is the 1x1 dummy and the branch keeps `disc = 1` exactly.
The `disc` formula does not yet accept random effects, structured terms, or
offsets, and `engine = "julia"` refuses it (no DRM.jl counterpart).

Evidence (`tests/testthat/test-cumulative-logit-disc.R`): exact equality of
`disc ~ 1` with the location-only fit (`opt$par`, objective, `cov.fixed`,
fitted values); recovery of `beta_mu`, `gamma`, and cutpoints at n = 3000
within 4 SE; agreement with `ordinal::clm(score ~ x, scale = ~ z)` for
continuous and factor `z` (logLik to 1e-6, coefficients to 1e-4,
`zeta = -gamma`, SE to 1e-3).

Matching R syntax:

```r
drmTMB(
  bf(score ~ habitat, disc ~ observer_experience),
  family = cumulative_logit(),
  data = dat
)
```

## Implemented Poisson Mean

The first count path is mean regression on the log scale. The fixed-effect
version is:

```text
y_i | mu_i ~ Poisson(mu_i)
eta_mu_i = o_i + X_mu[i, ] beta_mu
mu_i = exp(eta_mu_i)
E[y_i] = Var[y_i] = mu_i
```

For exposure or effort models, `o_i` is the known offset supplied by standard
R syntax such as `offset(log(trap_nights))`. If no offset is present,
`o_i = 0`.

The TMB likelihood is:

```text
log f(y_i) = y_i log(mu_i) - mu_i - log(y_i!)
```

Matching R syntax:

```r
drmTMB(
  bf(count ~ habitat + offset(log(trap_nights))),
  family = poisson(link = "log"),
  data = dat
)
```

Ordinary unlabelled `mu` random intercepts and independent numeric slopes add
the usual grouped latent effects to `eta_mu_i`. The first structured
non-Gaussian path adds either one q=1 structured `mu` intercept or an
unlabelled intercept-plus-one-slope pair:

```text
eta_mu_i = o_i + X_mu[i, ] beta_mu + a0_level[i] + x_i a1_level[i]
a0 ~ Normal(0, sd_structured_intercept^2 A_structured)
a1 ~ Normal(0, sd_structured_slope^2 A_structured)
```

where `A_structured` is the tree, pair-of-trees Kronecker field, coordinate,
animal-model, or user-supplied relatedness covariance implied by `phylo()`,
`phylo_interaction()`, `spatial()`, `animal()`, or `relmat()`. The
`phylo_interaction()` count route is intercept-only in the plain route, except
for the slope-only Poisson and NB2 pair-level SD routes (see the predictor-dependent SD
sections); the one-slope count route is currently for `phylo()`, `spatial()`,
`animal()`, and `relmat()`. The TMB template
still uses the sparse precision `Q_phylo`, the latent vector `u_phylo`, and the
direct SD target `log_sd_phylo` for this shared
q=1 count route. This route is implemented for ordinary non-zero-inflated
Poisson and NB2 with one unlabelled q=1 structured `mu` intercept or
intercept-plus-one-slope term. It is not a pure structured slope, not a
multiple-slope route, not a labelled q=2/q=4 count block, and not a
zero-inflated structured route.

One scoped exception to the single-structured-type rule now exists on the
ordinary (non-zero-inflated) NB2 count location. Exactly two intercept-only
structured `mu` providers of distinct types may be combined — for example
`spatial(1 | site, coords = coords) + relmat(1 | id, Q = Q)` on a crossed
`site x id` design. The two fields carry separate group precisions (a spatial
coordinate kernel and a relatedness `Q`), so the TMB template adds a second
scoped field alongside the shared one: the sparse precision `Q_phylo2`, the
latent vector `u_phylo2`, and the direct SD target `log_sd_phylo2`. Each field
contributes an independent scalar GMRF (q=1, no among-endpoint correlation) to
the count `eta` and to the joint negative log-likelihood. The two summaries stay
addressable: `sdpars$mu` holds both SDs under their term labels, `ranef()`
exposes both structured blocks (for example `spatial_mu` and `relmat_mu`), and
`profile_targets()` lists both `sd:mu:` rows as direct targets. Every other
combination of more than one structured type — any slope-bearing pair, any
zero-inflated pair, any three-or-more-provider request, and every non-count
family — is still rejected pre-optimization; fit those structured layers one at a
time until their own combined-dependence recovery evidence exists. Users who need
a different structured combination should split the model into single-provider
fits for now.

The simulation-runner and artifact contract for promoting the phylogenetic route
beyond smoke-level evidence is recorded in
`docs/design/72-poisson-phylo-q1-runner-contract.md`; the spatial, animal, and
`relmat()` count routes currently have focused source-level recovery tests, and
the `phylo_interaction()` route has focused Gaussian, Poisson, and NB2 smoke
tests for the first pair-level field.

For Poisson fits, `predict(fit, dpar = "mu")` and `fitted(fit)` return the
count mean. There is no fitted `sigma` distributional parameter; `sigma(fit)`
returns a fixed unit dispersion vector for compatibility with base-R method
expectations. The response must contain non-negative integer counts after
missing-row filtering. MD9a allows one fixed-effect binary missing predictor in
an ordinary Poisson mean model; broader missing-predictor Poisson response
routes are not implied by the ordinary count likelihood. Known sampling
covariance, overdispersion, zero-inflated structured effects outside the exact
diagnostic-only `zi ~ spatial()` and fixed-`zi`
`mu ~ spatial()` intercept gates, bivariate Poisson, and mixed-response Poisson
models are later phases.

## Implemented Zero-Inflated Poisson Mean

Zero-inflated Poisson models reuse the ordinary Poisson family route and add a
formula for the structural-zero probability:

```text
y_i | mu_i, zi_i ~ zero-inflated Poisson(mu_i, zi_i)
eta_mu_i = o_i + X_mu[i, ] beta_mu
eta_zi_i = X_zi[i, ] beta_zi
mu_i = exp(eta_mu_i)
zi_i = logit^{-1}(eta_zi_i)
```

The probability mass is:

```text
Pr(y_i = 0) = zi_i + (1 - zi_i) exp(-mu_i)
Pr(y_i = y > 0) = (1 - zi_i) Poisson(y | mu_i)
E[y_i] = (1 - zi_i) mu_i
Var[y_i] = (1 - zi_i) mu_i (1 + zi_i mu_i)
```

Matching R syntax:

```r
drmTMB(
  drm_formula(count ~ habitat + offset(log(trap_nights)), zi ~ treatment),
  family = poisson(link = "log"),
  data = dat
)
```

Here `mu` is the conditional count mean among observations that are not
structural zeros. The structural-zero probability is `zi`, not a scale
parameter. Consequently, `predict(fit, dpar = "mu")` returns the conditional
mean, `predict(fit, dpar = "zi")` returns the zero-inflation probability, and
`fitted(fit)` returns the unconditional response mean `(1 - zi) * mu`.
`sigma(fit)` returns a fixed unit dispersion vector because no residual scale
parameter is fitted.

For complete data, the native TMB route also admits one ordinary `mu`
random intercept, optionally with a predictor-dependent latent SD:

```r
drmTMB(
  drm_formula(count ~ treatment + (1 | site), zi ~ treatment,
              sd(site) ~ habitat),
  family = poisson(),
  data = dat
)
```

The random intercept is added to `eta_mu` before the conditional Poisson mean
and zero-inflated mixture are evaluated. `sd(site) ~ habitat` models its SD
on that latent log-mean scale; `zi` remains fixed-effect only. This slice
admits one ordinary `mu` intercept and complete responses. Other random
effects, structured terms, and interval-calibration claims are not included.

## Implemented Negative Binomial 2 Mean-Dispersion

The first overdispersed count path is fixed-effect NB2 regression:

```text
y_i | mu_i, sigma_i ~ NB2(mu_i, size_i)
eta_mu_i = o_i + X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
size_i = 1 / sigma_i^2
E[y_i] = mu_i
Var[y_i] = mu_i + sigma_i^2 * mu_i^2
```

The TMB likelihood matches the `stats::dnbinom(mu = mu_i, size = size_i)`
mean parameterization:

```text
log f(y_i) =
  log Gamma(y_i + size_i) - log Gamma(size_i) - log Gamma(y_i + 1) +
  size_i [log(size_i) - log(size_i + mu_i)] +
  y_i [log(mu_i) - log(size_i + mu_i)]
```

The C++ template evaluates an algebraically equivalent form that cancels the
unstable `size_i = 1 / sigma_i^2` terms. With
`alpha_i = sigma_i^2`, it uses

```text
log f(y_i) =
  y_i eta_mu_i - log Gamma(y_i + 1)
  + C(y_i, alpha_i)
  - y_i log(1 + alpha_i mu_i)
  - log(1 + alpha_i mu_i) / alpha_i
```

where

```text
C(y_i, alpha_i) =
  sum_{j = 0}^{y_i - 1} log(1 + alpha_i j)
```

The template evaluates `C(y_i, alpha_i)` without an observed-count loop. For
ordinary count and overdispersion values it uses the closed form

```text
C(y_i, alpha_i) =
  log Gamma(y_i + 1 / alpha_i) -
  log Gamma(1 / alpha_i) +
  y_i log(alpha_i).
```

When `alpha_i y_i` is very small, the template uses the matching power-sum
series for `sum log(1 + alpha_i j)` to preserve the Poisson limit.

This form has the correct Poisson limit as `alpha_i` approaches zero and avoids
overflow from computing very large `size_i` or looping over very large observed
counts.

Matching R syntax:

```r
drmTMB(
  bf(count ~ habitat + offset(log(trap_nights)), sigma ~ treatment),
  family = nbinom2(),
  data = dat
)
```

For `nbinom2()` fits, `predict(fit, dpar = "mu")` and `fitted(fit)` return the
count mean. `sigma(fit)` returns the overdispersion scale in the variance
equation, not a residual standard deviation. Larger `sigma` means greater
extra-Poisson variation. Ordinary `mu` random intercepts and independent
numeric slopes are fitted for non-zero-inflated NB2 models. Ordinary
non-zero-inflated NB2 also fits one independent grouped random intercept in the
`sigma` formula:

```text
eta_mu_i = o_i + X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma + b_id[i]
b ~ Normal(0, sd_sigma^2)
```

This grouped effect is overdispersion heterogeneity on the log-`sigma` scale.
It is not a residual SD in the Gaussian sense and it is not a Poisson scale
parameter. The first structured NB2 route is the q=1 phylogenetic `mu`
intercept:

```text
eta_mu_i = o_i + X_mu[i, ] beta_mu + a_species[i]
a ~ Normal(0, sd_phylo^2 A)
eta_sigma_i = X_sigma[i, ] beta_sigma
```

This adds the same sparse `Q_phylo`, latent `u_phylo`, and direct
`log_sd_phylo` target as the ordinary Poisson q=1 route, but the count
likelihood remains NB2 and `sigma` remains fixed-effect overdispersion. It is
implemented for ordinary non-zero-inflated NB2 with one unlabelled q=1
structured `mu` intercept or intercept-plus-one-slope term from `phylo()`,
`spatial()`, `animal()`, or `relmat()`, or with one `phylo_interaction()`
intercept for a two-partner Kronecker field. Exact q1 structured `sigma`
intercept-plus-one-slope routes for those four single providers are recovery
grade. One exact crossed
`mu ~ spatial(1 | site, coords = coords) + relmat(1 | id, Q = Q)` route is
also recovery-only: both variance components recover on the crossed design,
but it has no interval or coverage promotion. Correlated NB2 slope blocks,
pure or multiple structured slopes, labelled covariance blocks, ordinary NB2
`sigma` slopes, labelled or joint `mu`/`sigma` covariance, richer or labelled
structured `sigma`, zero-inflated NB2 random or structured effects outside the
exact diagnostic-only fixed-`zi` `mu ~ spatial()` intercept gate,
simultaneous structured types beyond the exact crossed gate, binary incidence,
known sampling covariance, and bivariate or mixed negative-binomial models are
later phases.

For the separate predictor-dependent SD slice, one q1 phylogenetic `mu`
intercept may use `sd(species, level = "phylogenetic") ~ z` with complete
responses, fixed-effect `sigma`, and no other random or structured terms. The
synthetic check covers SD-slope recovery, group-level SD prediction, and
constant-SD equivalence; interval calibration and Julia parity remain open.

Native NB2 `mu` SD regression also admits, on complete data and native TMB only,
`relmat()` and coordinate `spatial()` intercepts, and slope-only `phylo()` and
`relmat()` coefficients, each matched to a dense Laplace oracle with the NB2
observed information (the slope-only phylo/relmat shapes also fit without
`sd()`). One ordinary intercept plus one `relmat()` (`K` or `Q`), `animal()`
(`A` or `Ainv`) or `phylo()` intercept, each with its own SD formula, matches a
dense Laplace oracle for the joint latent field `f = (f_ord, f_struct)` with
`eta = X beta + J f`, `J_b[i, l] = sd_b[l] 1(level(i) = l)` and NB2 observed
information `size mu (size + y) / (size + mu)^2`
(`test-nbinom2-batch5-sd-regression.R`, 150 expectations); crossed ordinary
intercepts, already admitted, are checked against the same oracle there. An
independent same-group intercept and slope with one `coef`-selected SD
formula each matches a dense Laplace oracle at the fitted point
(`test-nbinom2-gamma-same-group-sd-oracle.R`); the unselected form is checked only by
constant-SD equivalence and prediction identity.
NB2 `sigma`-side phylogenetic SD is not admitted. Marginal simulation
(`re.form = NA`) for NB2 structured slope SDs was admitted on 2026-11-01
(`test-nbinom2-structured-slope-marginal-simulate.R`), and for NB2 structured
q2 blocks in `test-q2-sd-marginal-simulate.R`. Julia parity and interval
calibration remain open.

## Implemented Zero-Truncated Negative Binomial 2

The positive-count NB2 path is fixed-effect zero-truncated regression:

```text
y_i | y_i > 0, mu_i, sigma_i ~ NB2(mu_i, size_i) truncated at zero
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
size_i = 1 / sigma_i^2
Z_i = 1 - NB2(0 | mu_i, size_i)
Pr(y_i = k | y_i > 0) = NB2(k | mu_i, size_i) / Z_i
E[y_i | y_i > 0] = mu_i / Z_i
```

The TMB branch reuses the AD-stable NB2 log-density and subtracts the
normalising constant:

```text
log f_trunc(y_i) = log f_NB2(y_i) - log(Z_i)
```

where `log(Z_i) = log(1 - exp(log Pr_NB2(0)))` is evaluated with a small
`log(1 - exp(x))` helper to avoid cancellation when almost all mass is at
zero. Matching R syntax:

```r
drmTMB(
  bf(count ~ habitat, sigma ~ treatment),
  family = truncated_nbinom2(),
  data = dat
)

drmTMB(
  bf(count ~ habitat + (0 + habitat_score | site), sigma ~ treatment),
  family = truncated_nbinom2(),
  data = dat
)
```

For `truncated_nbinom2()` fits, `predict(fit, dpar = "mu")` returns the
untruncated NB2 component mean, `sigma(fit)` returns the NB2 overdispersion
scale, and `fitted(fit)` returns the observed positive-count mean
`mu / (1 - Pr_NB2(0))`. The response must contain positive integer counts
after missing-row filtering unless a hurdle formula is supplied. Ordinary
unlabelled `mu` random intercepts and independent numeric slopes enter the
log-mean predictor for zero-truncated NB2 models. Hurdle NB2 also admits one
ordinary unlabelled `mu` random intercept. Its contribution changes the
positive-count NB2 mean and truncation normalizer; it does not enter the hurdle
probability. The exact `hu ~ relmat(1 | id, K/Q = ...)` q1 intercept remains
diagnostic-only. Correlated slopes, labelled covariance blocks, random effects
on `hu` or `sigma`, other structured combinations, and bivariate count models
remain outside this slice.

## Implemented Hurdle Negative Binomial 2

Hurdle NB2 models reuse `truncated_nbinom2()` and add a formula for the
hurdle-zero probability:

```text
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_hu_i = X_hu[i, ] beta_hu
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
hu_i = logit^{-1}(eta_hu_i)
size_i = 1 / sigma_i^2
Z_i = 1 - NB2(0 | mu_i, size_i)
```

The probability mass is:

```text
Pr(y_i = 0) = hu_i
Pr(y_i = k > 0) = (1 - hu_i) NB2(k | mu_i, size_i) / Z_i
E[y_i] = (1 - hu_i) mu_i / Z_i
```

The response variance used by Pearson residuals is the mixture variance:

```text
m_i = mu_i / Z_i
v_i = Var_NB2(y_i | y_i > 0, mu_i, sigma_i)
Var(y_i) = (1 - hu_i) v_i + hu_i (1 - hu_i) m_i^2
```

Matching R syntax:

```r
drmTMB(
  drm_formula(count ~ habitat, sigma ~ treatment, hu ~ survey_method),
  family = truncated_nbinom2(),
  data = dat
)
```

The hurdle route also supports one ordinary positive-count location intercept,
with an optional group-level SD regression:

```r
drmTMB(
  bf(count ~ habitat + (1 | site), sigma ~ treatment, hu ~ survey_method,
     sd(site) ~ elevation),
  family = truncated_nbinom2(),
  data = dat
)
```

For group `g`, this adds `tau_g u_g` to `eta_mu`, where `u_g ~ Normal(0, 1)`
and `log(tau_g) = W_g alpha`; the SD predictors must be constant within each
site. The random intercept affects the positive-count density and its
zero-truncation normalizer. The zero probability remains `hu`, with no random
effect on that predictor. Omitting `sd(site)` retains a constant random-effect
SD. This slice requires complete responses, fixed-effect `sigma`, and no
structured location or hurdle effects.

Here `mu` and `sigma` continue to describe the untruncated NB2 component.
`predict(fit, dpar = "hu")` returns the hurdle-zero probability. `fitted(fit)`
returns the unconditional response mean `(1 - hu) * mu / (1 - Pr_NB2(0))`.
Zeros are allowed only when the `hu` formula is present, and at least one
positive count must remain after missing-row filtering.

## Implemented Hurdle Poisson

Hurdle Poisson models use `truncated_poisson()` with an `hu ~ ...` formula
(the Poisson analogue of the hurdle NB2 route; `poisson()` with `hu` stays
refused and points to this spelling). The Poisson family has no `sigma`:

```text
eta_mu_i = X_mu[i, ] beta_mu,   mu_i = exp(eta_mu_i)
eta_hu_i = X_hu[i, ] beta_hu,   hu_i = logit^{-1}(eta_hu_i)
Z_i = 1 - exp(-mu_i)
```

```text
Pr(y_i = 0) = hu_i
Pr(y_i = k > 0) = (1 - hu_i) mu_i^k exp(-mu_i) / (k! Z_i)
E[y_i] = (1 - hu_i) mu_i / Z_i
```

`log(Z_i)` is computed as `log1mexp(-mu_i)` (`drm_log1mexp()`), so it stays
accurate for very small and very large `mu_i`. Without an `hu` formula the
model is the plain zero-truncated Poisson and requires strictly positive
counts. The likelihood factorises into a Bernoulli zero part and a
zero-truncated Poisson positive part, so the fit agrees with the
`glm(y == 0 ~ w, binomial)` plus `VGAM::vglm(y ~ x, pospoisson)` decomposition
(`tests/testthat/test-truncated-poisson-hurdle.R`). Random effects, structured
terms, offsets, missing-response masking, `mi()` predictors, `emmeans`
support, and the Julia bridge are not implemented for this family in this
slice and are refused with a message.

## Implemented Zero-Inflated Negative Binomial 2

Zero-inflated NB2 models reuse `nbinom2()` and add a formula for the
structural-zero probability:

```text
y_i | mu_i, sigma_i, zi_i ~ zero-inflated NB2(mu_i, sigma_i, zi_i)
eta_mu_i = X_mu[i, ] beta_mu
eta_sigma_i = X_sigma[i, ] beta_sigma
eta_zi_i = X_zi[i, ] beta_zi
mu_i = exp(eta_mu_i)
sigma_i = exp(eta_sigma_i)
zi_i = logit^{-1}(eta_zi_i)
size_i = 1 / sigma_i^2
```

The probability mass is:

```text
Pr(y_i = 0) = zi_i + (1 - zi_i) NB2(0 | mu_i, size_i)
Pr(y_i = y > 0) = (1 - zi_i) NB2(y | mu_i, size_i)
E[y_i] = (1 - zi_i) mu_i
Var[y_i] = (1 - zi_i) (mu_i + sigma_i^2 mu_i^2) + zi_i (1 - zi_i) mu_i^2
```

For the complete-response ordinary-intercept SD-regression slice,
`sd(group) ~ predictors` supplies `W_g` and `beta_sd_mu`. The latent SD
multiplies the conditional NB2 log-mean intercept before the zero-inflation
mixture. `sigma` and `zi` remain fixed-effect intercepts in this slice. Its
synthetic recovery, independent groupwise Laplace check, constant-SD
equivalence, wrong-group control, and fit-workflow tests do not establish
interval calibration. Random slopes, structured effects, other random-effect
targets, and missing responses remain unsupported here.

For that slice, the conditional mean is
`eta_mu_i = X_mu[i, ] beta_mu + b_{g(i)}`, where
`log(tau_g) = W_g beta_sd_mu` and `b_g = tau_g u_g` for
`u_g ~ Normal(0, 1)`.

Matching R syntax:

```r
drmTMB(
  drm_formula(count ~ habitat, sigma ~ treatment, zi ~ survey_method),
  family = nbinom2(),
  data = dat
)
```

Here `mu` is the conditional NB2 mean among observations that are not
structural zeros, `sigma` is the conditional NB2 overdispersion scale, and `zi`
is the structural-zero probability. Consequently, `predict(fit, dpar = "mu")`
returns the conditional mean, `sigma(fit)` returns the conditional
overdispersion scale, `predict(fit, dpar = "zi")` returns the zero-inflation
probability, and `fitted(fit)` returns `(1 - zi) * mu`.

## Implemented Bivariate Meta-Analytic Gaussian Regression

Bivariate meta-analysis must add known sampling covariance to the bivariate
Gaussian location-coscale likelihood. For observation or study `i`:

```text
y_i = [y1_i, y2_i]'
mu_i = [mu1_i, mu2_i]'

y_i | mu_i, S_i, Omega_i ~ MVN(mu_i, S_i + Omega_i)

S_i =
  [v1_i,   c12_i;
   c12_i, v2_i]

Omega_i =
  [sigma1_i^2,                  rho12_i sigma1_i sigma2_i;
   rho12_i sigma1_i sigma2_i,   sigma2_i^2]
```

`S_i` is known within-study sampling covariance supplied by `meta_V(V = V)`.
`Omega_i` is the unknown residual heterogeneity
covariance after known sampling covariance has been included. The fitted
`rho12_i` is not the known within-study sampling correlation; it should only be
called study-level if a separate study-level random effect is fitted.

Equivalently, with row-paired stacking:

```text
y_stack = [y1_1, y2_1, y1_2, y2_2, ..., y1_n, y2_n]'
y_stack ~ MVN(mu_stack, V_stack + Omega_stack)
```

where `V_stack` is the supplied known sampling covariance and `Omega_stack`
contains the fitted `sigma1`, `sigma2`, and `rho12` blocks.

The current dense-known-`V` implementation:

- requires complete bivariate rows;
- accepts a `2n` by `2n` dense or block-diagonal `V` in row-paired order;
- rejects duplicate `meta_V()` / deprecated `meta_known_V()` markers across
  `mu1` and `mu2`;
- provides `meta_vcov_bivariate()` to build the common block-diagonal `V` from
  `v1`, `v2`, and
  either `cov12` or `cor12`;
- documents sensitivity analysis when within-study correlations are unknown.

## Implemented Post-Fit Latent-Normal Association

This implemented post-0.6 development route is a separate post-fit object, not
a new TMB family or a joint `drmTMB()` likelihood. It starts from two
fixed-effect marginal fits made on the same complete paired analysis rows: a Gaussian response
`Y_G` and either a literal 0/1 Bernoulli response `Y_B` or ordinary NB2 count
`Y_N`. Either supplied input order is accepted; the Gaussian-first display is
conventional. Stage 1 is immutable in stage 2: it must not refit, profile,
update, or reweight either margin.

For frozen Gaussian location and scale `mu_i`, `sigma_i`, and frozen Bernoulli
probability `p_i`, define

```text
z_i = (y_Gi - mu_i) / sigma_i
c_i = qnorm(1 - p_i)
eta = 0.999999 * tanh(alpha)
```

The implemented latent-normal model is

```text
[Z_Gi, Z_Bi]' ~ Normal([0, 0]', [[1, eta], [eta, 1]])
Y_Bi = 1(Z_Bi > c_i)
r_i = Pr(Y_Bi = 1 | Z_Gi = z_i)
    = 1 - Phi((c_i - eta z_i) / sqrt(1 - eta^2))
```

so the stage-2 joint log likelihood is

```text
log L(alpha) = sum_i [
  log NormalDensity(y_Gi | mu_i, sigma_i)
  + y_Bi log(r_i) + (1 - y_Bi) log(1 - r_i)
]
```

The Gaussian term is constant in `alpha`, but documenting it keeps the joint
estimand explicit. Production evaluation must use stable log-normal-tail
calculations rather than `log(1 - pnorm(...))` in the tail.

For the ordinary-NB2 pair, freeze `mu_Ni` and `sigma_Ni`, where
`size_i = 1 / sigma_Ni^2` and `Var(Y_Ni) = mu_Ni + sigma_Ni^2 * mu_Ni^2`.
Define `F_i(k)` as the NB2 CDF, with `F_i(-1) = 0`, and

```text
a_i = qnorm(F_i(y_Ni - 1))
b_i = qnorm(F_i(y_Ni))
r_i = Phi((b_i - eta z_i) / sqrt(1 - eta^2))
    - Phi((a_i - eta z_i) / sqrt(1 - eta^2))
```

Its contribution is

```text
log NormalDensity(y_Gi | mu_Gi, sigma_Gi) + log(r_i).
```

At `eta = 0`, `r_i = F_i(y_Ni) - F_i(y_Ni - 1)`, exactly the NB2 mass.
Production constructs endpoints from log-CDF and log-survival values using the
smaller tail, then evaluates the normal interval in log space. It never
jitters, clips, floors, or replaces a collapsed CDF jump. Only the lower
endpoint for `y_Ni = 0` is analytically infinite. The Gaussian pair slices are
intercept-only. Separate reviewed adapters implement literal-Bernoulli x
literal-Bernoulli, literal-Bernoulli x ordinary-NB2, and ordinary-NB2 x
ordinary-NB2 rectangles. The Bernoulli x ordinary-NB2 route also admits an
intercept-bearing fixed-effect association design
`a_i = X_A[i, ] alpha`, with `eta_i = 0.999999 * tanh(a_i)`.

Stage-2 curvature alone conditions on the fitted margins and is not the public
uncertainty calculation. Let `q = (theta_1', theta_2', alpha')'` collect both
margin parameter vectors and the association coefficients, and let `U_i(q)`
stack the two margin scores with the association score. The implemented
two-stage Godambe covariance is

```text
H = -n^-1 sum_i d U_i(q) / d q'
J =  n^-1 sum_i U_i(q) U_i(q)'
Var(q_hat) = n^-1 H^-1 J H^-T
```

`vcov()` returns the named `alpha` block and `confint()` forms coefficient-wise
alpha-scale Wald intervals. Each adapter checks derivative stability, bread
rank, covariance finiteness, and positive variances; a failed check returns no
placeholder interval. This makes all admitted pair routes interval-feasible.
The retained high-information Bernoulli x ordinary-NB2 intercept campaign adds
coverage-backed `inference_ready_with_caveats` evidence for its named domain.

`eta` is a latent-normal association conditional on the frozen margins. It is
not bivariate-Gaussian residual coscale `rho12`, observed-scale correlation,
or a `corpairs()` random-effect extractor (the `corpair()` formula marker is a
different interface). Public output includes point estimates, numerical and
response-pattern diagnostics, and alpha-scale `vcov()` / `confint()` when the
fit-specific Godambe calculation succeeds. Intercept-only models also expose
`confint(object, type = "eta")`; `predict()` supplies delta-method eta standard
errors and transformed pointwise intervals from the same alpha covariance.
Profiles, simultaneous eta bands, residuals, quantiles, and `emmeans` remain
unavailable. These implementations exclude random, phylogenetic, or
structured association effects,
partial/missing pairs, offsets, weights, `mi()`, `meta_V()`, REML, binomial
trial-count responses, and zero-inflated, hurdle, or truncated NB2 responses.

## Implemented Bivariate Gaussian Location-Coscale

Bivariate Gaussian location-coscale:

```text
[y1_i, y2_i]' ~ MVN([mu1_i, mu2_i]', Omega_i)
mu1_i = X_mu1[i, ] beta_mu1 + b1_group[i]
mu2_i = X_mu2[i, ] beta_mu2 + b2_group[i]
log(sigma1_i) = X_sigma1[i, ] beta_sigma1
log(sigma2_i) = X_sigma2[i, ] beta_sigma2
eta_rho12_i = X_rho12[i, ] beta_rho12
rho12_i = tanh(eta_rho12_i)
Omega_i[1,1] = sigma1_i^2
Omega_i[2,2] = sigma2_i^2
Omega_i[1,2] = rho12_i * sigma1_i * sigma2_i
```

For fixed-effect models, `b1_group[i]` and `b2_group[i]` are zero. With matching
labelled random-intercept terms in `mu1` and `mu2`, they come from a
group-level covariance block:

```text
[b1_j, b2_j]' = diag(sd_mu1_id, sd_mu2_id) L_group [u1_j, u2_j]'
[u1_j, u2_j]' ~ Normal([0, 0]', I)
L_group =
  [1,          0;
   rho_group, sqrt(1 - rho_group^2)]
rho_group = 0.99999999 * tanh(eta_cor_mu)
```

With matching `phylo(1 | species, tree = tree)` terms in `mu1` and `mu2`,
the two phylogenetic mean deviations use the same augmented tree precision and
a two-state covariance matrix:

```text
a = [a_mu1, a_mu2]
a ~ MatrixNormal(0, Q_A^{-1}, Sigma_phylo)
Sigma_phylo =
  [sd_phylo_mu1^2, rho_phylo * sd_phylo_mu1 * sd_phylo_mu2;
   rho_phylo * sd_phylo_mu1 * sd_phylo_mu2, sd_phylo_mu2^2]
rho_phylo = 0.999999 * tanh(eta_cor_phylo)

mu1_i = X_mu1[i, ] beta_mu1 + a_mu1[species_i]
mu2_i = X_mu2[i, ] beta_mu2 + a_mu2[species_i]
```

Here `rho_phylo` is a phylogenetic mean-mean correlation, not residual
`rho12`. In this first fitted slice, `sigma1`, `sigma2`, and `rho12` remain
ordinary fixed-effect distributional parameters.

With labelled all-four phylogenetic terms, the same augmented tree precision
can carry four endpoint deviations:

```text
a = [a_mu1, a_mu2, a_sigma1, a_sigma2]
a ~ MatrixNormal(0, Q_A^{-1}, Sigma_phylo_q4)

mu1_i = X_mu1[i, ] beta_mu1 + a_mu1[species_i]
mu2_i = X_mu2[i, ] beta_mu2 + a_mu2[species_i]
log(sigma1_i) = X_sigma1[i, ] beta_sigma1 + a_sigma1[species_i]
log(sigma2_i) = X_sigma2[i, ] beta_sigma2 + a_sigma2[species_i]
```

If all four endpoints use the same label, `Sigma_phylo_q4` is one
unstructured four-endpoint covariance matrix and `corpairs()` reports six
phylogenetic rows. If `mu1`/`mu2` share one label and `sigma1`/`sigma2` share
another label for the same tree, `Sigma_phylo_q4` is block diagonal:

```text
Sigma_phylo_q4 =
  blockdiag(Sigma_phylo_location, Sigma_phylo_scale)
```

The block-diagonal fallback reports only the mean-mean and scale-scale
phylogenetic correlations. It deliberately omits mean-scale phylogenetic rows,
which is useful when a full q=4 block is too weakly identified but the protocol
still needs a phylogenetic scale-scale check.

The TMB implementation uses tiny boundary guards around `tanh()` for numerical
positive definiteness; the clean transforms above are the statistical model.

## Implemented Bivariate Lognormal Location-Coscale

`biv_lognormal()` is a separate exact-special likelihood, not a frozen-margin
copula fit. For complete positive pairs it evaluates a bivariate normal density
for the log responses and retains both Jacobians:

```text
[log(y1_i), log(y2_i)]' ~ MVN([mu1_i, mu2_i]', Omega)
log(sigma1) = beta_sigma1
log(sigma2) = beta_sigma2
rho12 = 0.999999 * tanh(beta_rho12)
log f(y1_i, y2_i) = log phi_2(log(y1_i), log(y2_i); mu_i, Omega)
                     - log(y1_i) - log(y2_i)
```

`rho12` is the within-pair residual correlation on the log-response scale.
In a native ML fit, use `(1 | p | group)` in both `mu1` and `mu2` to add
one pair of correlated log-scale intercepts:

```text
mu_j_i = X_j_i beta_j + u_j_group[i],  j = 1, 2
(u_1_g, u_2_g)' ~ MVN(0, D_group R_group D_group)
```

The Gaussian model on the logged responses has the same group SDs (diagonal
of `D_group`), group correlation (off-diagonal of `R_group`), and fixed
effects. Integrating over the group intercepts leaves the log-likelihood
Jacobian `-sum(log(y1) + log(y2))` unchanged.

`sigma1`, `sigma2`, and `rho12` are intercept-only. Weights, offsets,
incomplete pairs, non-positive or non-finite values, `meta_V`, other random
or structured effects, `mi()`, REML, and prediction intervals remain
unsupported. The Julia engine supports the fixed-effect specification.
For the exact fixed-effect `n = 100, 300, 1000` by `rho12 = 0,.5,.85`
campaign, direct profile, guarded Wald, and joint-bootstrap interval behaviour
is recorded; profile is primary only within that tested domain. No wider
capability claim follows.

## Implemented Bivariate Student-t Location-Scale-Coscale

`biv_student()` is an exact elliptical two-response Student-t likelihood with
one shared degrees-of-freedom parameter:

```text
[y1_i, y2_i]' ~ t_2([mu1_i, mu2_i]', D R(rho12) D, nu)
D = diag(sigma1, sigma2)
nu = 2 + exp(beta_nu)
rho12 = 0.999999 * tanh(beta_rho12)
```

`sigma1` and `sigma2` are Student-t scales; their marginal standard deviations
are `sigma_j * sqrt(nu / (nu - 2))`. Because the two margins share one
chi-squared scale-mixture draw, finite-`nu` responses remain dependent when
`rho12 = 0`, although their correlation is zero. The first slice admits
fixed-effect `mu1`/`mu2` and intercept-only `sigma1`, `sigma2`, `nu`, and
`rho12`, with complete finite pairs and implicit unit weights. Every interval,
random/structured, missing-pair, predictor-dependent scale/shape/correlation,
`meta_V`, `mi()`, REML, Julia, smoke, recovery, and capability route remains
deferred. The exact equation and symbolic alignment are in
`234-arc6-4-bivariate-student-contract.md`.

## Bivariate Gaussian syntax and covariance extensions

Location formulas for the two responses may differ. `rho12` is residual
response-response correlation, not a group-level random-effect correlation.

Implemented fixed-effect syntax:

```r
drmTMB(
  bf(
    mu1 = y1 ~ x1 + x2,
    mu2 = y2 ~ x1,
    sigma1 = ~ x1 + x2,
    sigma2 = ~ x1,
    rho12 = ~ x1 + x2
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

Implemented bivariate group-level random-intercept syntax:

```r
drmTMB(
  formula = bf(
    mu1 = y1 ~ x1 + x2 + (1 | p | ID),
    mu2 = y2 ~ x1      + (1 | p | ID),
    sigma1 = ~ x1 + x2,
    sigma2 = ~ x1,
    rho12 = ~ x1 + x2
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

Here the shared `p` label says that the two response-specific random intercepts
belong to one group-level covariance block. The model reports
`sdpars$mu["mu1:(1 | p | ID)"]`, `sdpars$mu["mu2:(1 | p | ID)"]`, and
`corpars$mu["cor(mu1:(Intercept),mu2:(Intercept) | p | ID)"]`.

Implemented slope-only bivariate group-level covariance syntax:

```r
drmTMB(
  formula = bf(
    mu1 = y1 ~ x1 + x2 + (0 + x2 | p | ID),
    mu2 = y2 ~ x1      + (0 + x2 | p | ID),
    sigma1 = ~ x1 + x2,
    sigma2 = ~ x1,
    rho12 = ~ x1 + x2
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

Here the shared `p` label and matching slope term fit one group-level
slope-slope correlation. The model reports
`sdpars$mu["mu1:(0 + x2 | p | ID)"]`,
`sdpars$mu["mu2:(0 + x2 | p | ID)"]`, and
`corpars$mu["cor(mu1:x2,mu2:x2 | p | ID)"]`; `corpairs()` and
`summary(fit)$covariance` expose the row with `class = "slope-slope"`. This is
an extractor and fitted-model gate, not a promotion of simulation recovery or a
new `rho12` path.

Implemented one-slope q=4 bivariate location covariance syntax:

```r
drmTMB(
  formula = bf(
    mu1 = y1 ~ x1 + x2 + (1 + x2 | p | ID),
    mu2 = y2 ~ x1      + (1 + x2 | p | ID),
    sigma1 = ~ x1 + x2,
    sigma2 = ~ x1,
    rho12 = ~ x1 + x2
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

Here the shared `p` label and matching intercept-plus-slope term fit one q=4
location block:

```text
mu1_ij = X_mu1[ij, ] beta_mu1 + b_0_1j + b_x_1j x_ij
mu2_ij = X_mu2[ij, ] beta_mu2 + b_0_2j + b_x_2j x_ij
[b_0_1j, b_x_1j, b_0_2j, b_x_2j]' ~ MVN(0, Sigma_mu_ID)
```

The correlations inside `Sigma_mu_ID` are group-level correlations among
location random effects. They are not residual `rho12`. The four SDs are direct
`log_sd_re_cov` profile targets exposed through `sdpars$mu`; the six q=4
correlations are derived rows in `corpars$re_cov`, `corpairs()`, and
`summary(fit)$covariance` with unavailable direct intervals.

The same location-only machinery also supports matching q=6 blocks with smoke
artifact routing when the two response formulas contain the same intercept plus
two numeric location coefficients:

```r
drmTMB(
  formula = bf(
    mu1 = y1 ~ x + z + (1 + x + z | p | ID),
    mu2 = y2 ~ x + z + (1 + x + z | p | ID),
    sigma1 = ~ 1,
    sigma2 = ~ 1,
    rho12 = ~ 1
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

This block estimates six location SDs and 15 group-level location
correlations. The q=6 SDs are direct `log_sd_re_cov` profile targets, and the
15 correlations are derived-unavailable interval rows in `corpars$re_cov`,
`corpairs()`, and `summary(fit)$covariance`.

Broader planned double-hierarchical bivariate syntax with simultaneous
location and scale random slopes:

```r
drmTMB(
  formula = bf(
    mu1 = y1 ~ x1 + x2 + (1 + x2 | p | ID),
    mu2 = y2 ~ x1      + (1 + x2 | p | ID),
    sigma1 = ~ x1 + x2 + (1 + x2 | p | ID),
    sigma2 = ~ x1      + (1 + x2 | p | ID),
    rho12 = ~ x1 + x2
  ),
  family = c(gaussian(), gaussian()),
  data = dat
)
```

This all-four one-slope endpoint would have eight latent effects per group and
therefore 8 SDs and 28 correlations. It remains planned until endpoint naming,
all-four block assembly, diagnostics, recovery tests, and interval-status rules
exist.

Implementation notes:

- TMB template: `src/drmTMB.cpp`.
- R builder: `R/drmTMB.R`.
- Positive `sigma1` and `sigma2` use log links.
- `rho12` uses `eta_rho12 = X_rho12 beta_rho12` and a bounded tanh transform
  `rho12 = 0.999999 * tanh(eta_rho12)` on the response scale so the
  covariance matrix stays positive definite even for extreme linear predictors.
- Simulation recovery tests live in `tests/testthat/test-biv-gaussian.R`.
- `mvbind(y1, y2) ~ x` is implemented as a formula shorthand that creates
  identical `mu1` and `mu2` design matrices.
- Dense known sampling covariance is implemented for complete-row bivariate
  Gaussian models through `meta_V(V = V)`, with deprecated
  `meta_known_V(V = V)` as a compatibility alias. Here `V` is a row-paired
  `2n` by `2n` matrix added to the fitted residual covariance.
- Matching labelled random intercepts in `mu1`/`mu2` and `sigma1`/`sigma2` are
  implemented as same-parameter group-level covariance blocks. They cannot yet
  be combined with `meta_V(V = V)`.
- Matching slope-only, q=4 one-slope, and q=6 two-slope labelled
  blocks in `mu1`/`mu2` are implemented as ordinary group-level location
  covariance blocks with smoke artifact routing for the q=4 and q=6 location
  routes. They cannot yet be combined with `meta_V(V = V)`, residual-scale
  slopes, or same-response location-scale slope covariance inside one larger
  block.
- One same-response `mu`/`sigma` covariance pair is implemented for `mu1` with
  `sigma1` or `mu2` with `sigma2`; the fitted q2 cases are matching random
  intercepts or matching slope-only terms such as `(0 + x | p | id)`.
- Reusing the same label in all four `mu1`, `mu2`, `sigma1`, and `sigma2`
  random-intercept formulas fits one ordinary q=4 latent covariance block:

  ```text
  u_j = [b_mu1_j, b_mu2_j, a_sigma1_j, a_sigma2_j]'
  u_j ~ MVN(0, Sigma_id)
  ```

  The `a_sigma*` entries enter `log(sigma*)`, so their SDs and correlations
  live on the residual-scale linear-predictor scale. The six correlations in
  `Sigma_id` are group-level latent correlations and remain separate from
  residual `rho12`.
- Family B direct location-SD formulas such as `sd1(id) ~ x_group` and
  `sd2(id) ~ x_group` are rejected for the same group when this q=4 block is
  present. Combining them would require a predictor-dependent q=4 covariance
  model, not the current constant q=4 block.
- The univariate Family B `sd_phylo(species) ~ x_species` model uses a
  non-centred tip-scaling contract. A unit phylogenetic base effect `v_aug`
  follows the sparse augmented tree precision, while the observed tip
  contribution is multiplied by `tau_l = exp(W_l alpha)`. The implied tip
  covariance is `D_tip A_tip D_tip`; internal nodes do not receive
  user-facing SD predictors. This direct-SD formula replaces the scalar
  `log_sd_phylo` target for the univariate location `phylo()` effect rather
  than adding a second SD layer.
- The implemented bivariate Family B direct-SD extension uses
  `sd_phylo1(species) ~ z1` for the `mu1` phylogenetic location-effect SD and
  `sd_phylo2(species) ~ z2` for the `mu2` phylogenetic location-effect SD. With
  a constant latent phylogenetic location-location correlation `rho_phylo`, the
  cross-response tip covariance is
  `Cov(a1_l, a2_m) = rho_phylo tau1_l A_lm tau2_m`. These formulas replace
  endpoint location SD parameters only; they do not target residual `sigma1`,
  residual `sigma2`, q=4 location-scale endpoint SDs, or residual `rho12`.
- Residual-scale bivariate slope covariance, all-four location-scale slope
  endpoints, `rho12` random effects, phylogenetic random slopes, and
  predictor-dependent q=4 phylogenetic or spatial correlations remain planned.
  The first ordinary matching slope-only, same-response q2 slope, and
  smoke-artifact-routed q=4/q=6 location `mu1`/`mu2` blocks are implemented, as
  are the first constant intercept-only bivariate phylogenetic/spatial q=4
  blocks for matching labelled terms in `mu1`, `mu2`, `sigma1`, and `sigma2`.
  The structured q=4 path supports the full one-label block and the two-label
  block-diagonal fallback where admitted by the structured layer.
- The selected q=2 predictor-dependent phylogenetic `corpair()` contract uses
  two independent unit tree fields and species-specific loadings. For each
  species `l`, `rho_l = tanh_guard(W_l alpha)`,
  `c_l = sqrt((1 + rho_l) / 2)`, and
  `d_l = sqrt((1 - rho_l) / 2)`, with
  `a1_l = tau1(c_l z1_l + d_l z2_l)` and
  `a2_l = tau2(c_l z1_l - d_l z2_l)`. This guarantees a positive-definite
  full phylogenetic covariance and reduces to the implemented constant
  bivariate phylogenetic covariance when `rho_l` is constant. The fitted
  implementation uses two independent unit augmented-tree effects and applies
  the loading transformation at observed tip nodes. This contract targets
  `mu1`-`mu2` only; predictor-dependent phylogenetic location-scale and
  scale-scale correlations require a q=4 contract.

## Review Requirements

Every likelihood must have simulation recovery tests before being treated as
implemented.
