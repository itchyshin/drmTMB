# Profile-Likelihood Confidence Intervals

Profile-likelihood confidence intervals should become part of `drmTMB` once
random-effect variance components, phylogenetic effects, spatial effects, and
double-hierarchical models are stable enough to need serious inference on
variance and correlation quantities.

## Current Status

Confidence intervals are implemented in three bounded routes. `confint(fit)`
uses the fast Wald route by default when `TMB::sdreport()` is available: fixed
effects, direct constant scale targets, random-effect SDs, random-effect
correlations, and constant residual `rho12` targets all receive direct
interval rows when the fitted object exposes the needed TMB parameter and
covariance. SD Wald intervals are computed on the fitted log-SD scale and then
exponentiated. Correlation Wald intervals are computed on the fitted
correlation-link scale, equivalent to a guarded Fisher z/atanh scale, and then
transformed back to correlations.

`confint(fit, parm = "fixef:mu:x", method = "profile")` profiles explicit
direct targets when likelihood shape matters. The default
`profile_engine = "auto"` uses the endpoint-only scalar profiler for direct
constant scale, random-effect SD, random-effect correlation, and constant
residual `rho12` targets when no `TMB::tmbprofile()` controls are supplied. It
preserves the general `TMB::tmbprofile()` path for fixed effects, `newdata`
row-specific profiles, linear combinations, and derived targets. Use
`profile_engine = "tmbprofile"` to force the previous full-profile route for
comparison and debugging, and use `profile_engine = "endpoint"` to require the
endpoint-only route. Profile output records the engine in `profile.engine`.
`profile_precision = "fast"` sets coarser `TMB::tmbprofile()` controls
(`ystep = 0.5`, `ytol = 2`) unless the caller supplies those controls directly,
so long-running variance-component profiles can still start with a quick first
pass on the general engine. Direct ordinary random-effect SD, ordinary
random-effect correlation, and phylogenetic `mu` SD targets are transformed
back to the response scale. Constant `sigma`, `sigma1`, `sigma2`, and residual
`rho12` can also be profiled as direct response-scale targets with names such
as `parm = "sigma"` or `parm = "rho12"`. When `sigma`, `sigma1`, `sigma2`, or
`rho12` depends on predictors, use `confint()` with `method = "profile"` and
`newdata` to profile each supplied row. The corresponding `rho12` call profiles
the fixed-effect linear predictor for that row and transforms the interval to
the response scale. The first direct covariance rows are also profile-ready:
the univariate and same-response bivariate `mu`/`sigma` random-intercept
correlations in `corpars$mu_sigma`, the bivariate `mu1`/`mu2` random-intercept
correlation in `corpars$mu`, and the bivariate `sigma1`/`sigma2`
random-intercept correlation in `corpars$sigma`. The fitted bivariate
phylogenetic `mu1`/`mu2` SDs and mean-mean correlation are also profile-ready
direct targets, and the first smoke test verifies that the phylogenetic
correlation interval is transformed back to the bounded correlation scale.
`summary(conf.int = TRUE, method = "profile", ci_parm = ...)` can attach these
direct profile intervals to the same parameter rows shown in
`summary(fit)$parameters`. `corpairs(conf.int = TRUE)` can attach
profile-likelihood intervals to fitted correlation-pair rows when their target
is profile-ready, and it records explicit status values for rows that are not
ready yet. `confint(..., method = "bootstrap")` runs parametric simulate/refit
percentile intervals for selected direct targets and records successful and
failed refits; `summary()` and `corpairs()` do not yet expose bootstrap
intervals directly. `profile_targets(fit)` lists fitted-object target names and
readiness notes; row-specific `newdata` targets are generated at call time.
Raw ordinal-coordinate and transformed ordinal-summary targets, modelled
group-SD, custom multi-row contrasts, conditional random-effect mode intervals,
and derived summary profile/bootstrap intervals remain planned.

## Phase 6 Slice 51 Target Audit

Slice 51 records the profile-inference boundary before adding more intervals.
The package already has profile code, but the next work should harden the
target inventory and output contracts rather than add undocumented profile
paths.

| Surface | Current interval status | Next Phase 6 work |
| --- | --- | --- |
| Fixed-effect coefficients | Wald intervals by default when `TMB::sdreport()` is computed; selected direct profile targets are available by explicit `fixef:<dpar>:<coef>` names. | Audit target names across families and improve failure messages for unsupported targets. |
| Constant residual scale and residual `rho12` | Wald intervals are returned by the default direct route, and direct profile intervals are available for constant `sigma`, `sigma1`, `sigma2`, and `rho12`. | Keep response-scale transformations explicit and test boundary behavior. |
| Predictor-dependent response-scale values | `confint(..., method = "profile", newdata = ...)` profiles supplied rows for scale, residual `rho12`, and fitted q2 `corpair()` values. | Slice 54 adds focused tests for bivariate `sigma1`/`sigma2`, q2 ordinary and phylogenetic `corpair()` rows, and ambiguous `newdata` requests. |
| Ordinary random-effect SDs and correlations | Selected direct SD and correlation targets receive default Wald intervals, are profile-ready, and appear in `profile_targets()`. | Align `summary()`, `corpairs()`, and target names for every fitted direct registry row. |
| Phylogenetic SDs and q2 correlations | Implemented direct targets include the first bivariate phylogenetic `mu1`/`mu2` SD and mean-mean correlation path. | Keep phylogenetic targets separate from residual `rho12`; add clearer diagnostics for weak SDs and boundary correlations. |
| Spatial SDs | The first univariate coordinate-spatial `mu` SD target is direct and profile-ready where the fitted object retained the TMB object. | Add coverage that spatial profile labels and diagnostics stay distinct from phylogenetic labels. |
| q4 ordinary and phylogenetic correlations | Point estimates are reported. Ordinary q4 and full phylogenetic q4 unstructured-correlation rows remain derived targets and not direct profile-ready; block-diagonal phylogenetic q4 fallback correlations are direct targets, but interval extraction can still fail when the likelihood profile is one-sided, boundary-limited, or numerically unstable. | Preserve explicit unavailable statuses for derived rows, and treat direct fallback rows as fit-specific diagnostics until recovery evidence is broader. |
| ICCs, repeatability, phylogenetic signal, and other nonlinear summaries | Slice 56 adds point-estimate derived-summary rows for simple Gaussian random-intercept repeatability and phylogenetic signal. | Design a fix-and-refit or reparameterized profile path before claiming derived confidence intervals. |

The linked Phase 6 tracking issue is
<https://github.com/itchyshin/drmTMB/issues/30>. The companion Phase 6b
tutorial issue is <https://github.com/itchyshin/drmTMB/issues/31>, because
profile intervals will need examples that show what is profile-ready and what
is status-only.

## Slice 164 Refreshed Target Inventory

Slice 164 refreshes the profile-target map before the profile/bootstrap revisit
continues. This is an inventory update, not new inference code.

| Surface | Public target pattern | Direct profile status | Interval status to show elsewhere |
| --- | --- | --- | --- |
| Fixed-effect coefficients | `fixef:<dpar>:<coef>` | Direct and profile-ready when the TMB object is retained. `confint(fit)` returns Wald intervals by default. | `wald` for default fixed-effect CIs; `profile` when explicitly profiled. |
| Constant distributional parameters | `sigma`, `sigma1`, `sigma2`, `rho12` | Direct only when the corresponding formula is constant. | `wald` by default when the optimized covariance is available; `profile_ready` in summaries unless requested; `profile` after a successful profile. |
| Predictor-dependent scale or residual correlation rows | Generated by `confint(..., method = "profile", newdata = ...)` for `sigma`, `sigma1`, `sigma2`, and `rho12`. | Row-specific direct linear-combination profiles are generated at call time, not listed as fitted-object targets. | `newdata_required` for fitted surface summaries until a supplied row is profiled. |
| Ordinary random-effect SDs and correlations | `sd:mu:<term>`, `sd:sigma:<term>`, `cor:mu:<pair>`, `cor:mu_sigma:<pair>` | Direct where the fitted block maps to a stored SD or correlation parameter. | `wald` by default when the optimized covariance is available; `profile_ready` or `profile` for selected profile runs; unavailable rows must explain the missing direct target. |
| Modelled group-level SD surfaces | `fixef:sd(group):<coef>` for the scale-model coefficients; fitted `sd(group)` rows are derived surfaces. | Coefficients are direct; fitted group-SD rows are derived and not direct profile targets. | `wald_unavailable` or `derived_interval_unavailable`, depending on the table. |
| Bivariate q2 random-effect covariance rows | `sd:mu:mu1:<term>`, `sd:mu:mu2:<term>`, `cor:mu:<pair>`, and matching `sigma1`/`sigma2` rows where implemented. | Direct for the implemented q2 block parameters. | `profile_ready` or `profile` for direct rows. |
| q4 ordinary or phylogenetic covariance rows | `corpairs()` and covariance-summary rows, but no direct q4 public profile target for derived unstructured correlations yet. | Derived, because reported endpoint correlations are functions of a larger covariance parameterization. | `derived_interval_unavailable`. |
| Phylogenetic and spatial SDs | `sd:mu:phylo(1 | species)` and `sd:mu:spatial(1 | site)` where the fitted object exposes those labels. | Direct for the implemented univariate structured SD paths and for fitted q2 phylogenetic mean-mean rows already covered by tests. | `profile_ready` or `profile`; weak-SD diagnostics still matter. |
| Derived summaries | `derived:repeatability(group)`, `derived:phylogenetic_signal(species)`, and future nonlinear summaries. | Derived and not direct profile-ready. | `derived_interval_unavailable` until a fix-and-refit or reparameterized derived-profile method exists. |
| Ordinal cutpoints | `ordinal:cutpoint:<cutpoint>` | Public constrained profile targets when the TMB object is retained; raw `ordinal:theta_ord:<cutpoint>` rows remain internal diagnostics. | Explicit `method = "profile"`, `profile_engine = "auto"` yields a pointwise latent-logistic cutpoint interval; calibration remains separate. |

The inventory rule for the next slices is simple: profile-ready usually means a
direct target maps to a current TMB parameter or linear combination and the
fitted object retained the TMB object. Public ordinal cutpoints are the
deliberate exception: their constrained profile maps the named cumulative
cutpoint onto the existing ordered `theta_ord` parameterization. In either
case, profile-ready means the profile can be attempted, not that every dataset
will cross the likelihood-ratio threshold on both sides.
Predictor-row profiles are valid only after the user supplies `newdata`;
derived summaries must stay status-only until a validated derived interval
method exists.

## Fast Scalar Endpoint Engine

The endpoint engine is deliberately narrower than `TMB::tmbprofile()`. For one
direct scalar target, it fixes that optimized internal parameter at a candidate
value, optimizes the remaining fixed parameters with `nlminb()`, warm-starts
from the previous constrained optimum, and solves each endpoint with
`uniroot()` against

```text
profile_nll(theta) - nll_hat = qchisq(level, 1) / 2.
```

The current endpoint implementation seeds the first bracket step from the
`TMB::sdreport()` covariance when it is available. Under a locally quadratic
profile, the internal-scale endpoint distance is approximately
`sqrt(qchisq(level, 1)) * se`; the implementation steps slightly beyond that
distance, then expands only if the likelihood-ratio cutoff has not been
crossed. If the covariance is unavailable or invalid, it falls back to the
fixed internal-scale step used by the first endpoint implementation. When a
single endpoint-supported target is profiled with Unix
`parallel = "multicore"`, the lower and upper endpoints are sent to separate
workers; when multiple targets are requested, multicore remains at the
target-loop level to avoid nested parallelism.

This is appropriate for direct log-SD, log-scale, and atanh-style correlation
parameters. It is not a derived-quantity engine: repeatability, phylogenetic
signal, q4 derived correlations, row-specific `newdata` linear combinations,
and arbitrary fixed-effect contrasts stay on the existing profile or status-only
paths until a separate method is designed. The development benchmark
`bench/profile-scalar-endpoint.R` compares `profile_engine = "tmbprofile"` and
`profile_engine = "endpoint"` on the same Gaussian phylogenetic fit, optionally
adding an `endpoint-multicore` row through `--endpoint-workers`. The
phylogenetic SD target remains the primary timing evidence.

## Slices 165-168 Profile Example Bridge

Slices 165-168 turn the refreshed inventory into the examples users should see
before the bootstrap and derived-interval revisit. They do not add a new profile
engine. They pin the boundary between direct fitted-object targets, row-specific
`newdata` targets, and derived rows that still need a later method.

Slice 165 records row-specific scale and residual-correlation profiles as the
standard examples for predictor-dependent distributional parameters:

```r
confint(fit, parm = "sigma", method = "profile", newdata = grid)
confint(fit_biv, parm = "sigma1", method = "profile", newdata = grid)
confint(fit_biv, parm = "sigma2", method = "profile", newdata = grid)
confint(fit_biv, parm = "rho12", method = "profile", newdata = grid)
```

Slice 166 keeps constant residual scale separate from predictor-dependent scale.
When the formula is `sigma ~ 1`, `parm = "sigma"` is a fitted-object target and
can be requested through `summary(conf.int = TRUE, method = "profile",
ci_parm = "sigma")` or `confint(fit, parm = "sigma", method = "profile")`.
When the formula is `sigma ~ x`, the response-scale target must be a supplied
row. In both cases, output must expose `profile.boundary` and `profile.message`
so users can identify one-sided or near-boundary intervals.

Slice 167 uses the exact `profile_targets()` row for direct random-effect SDs.
Intercept-only blocks can use short names such as `sd:mu:(1 | id)`, while
random-slope blocks keep the coefficient suffix, for example
`sd:mu:(1 + x | p | id):x`.

Slice 168 gives correlation examples without merging correlation layers.
Residual `rho12` is a distributional residual-correlation target; group-level,
location-scale, phylogenetic, or spatial random-effect correlations are separate
latent correlation rows such as `cor:mu:cor((Intercept),x | p | id)`,
`cor:mu_sigma:cor(mu:(Intercept),sigma:(Intercept) | p | id)`, or
`cor:phylo:cor(mu1:(Intercept),mu2:(Intercept) | phylo | species)`. Only rows
marked `profile_ready` by `profile_targets()` should be requested as direct
profile intervals.

## Slices 169-176 Interval-Readiness Gate

Slices 169-176 close the profile/bootstrap revisit before the Gaussian
random-slope block. The implemented claim is narrower than "all intervals are
done": direct Wald, direct profile, and direct `confint()` bootstrap intervals
have a stable status vocabulary, while derived q4 intervals remain blocked and
bootstrap intervals are not yet routed through `summary()` or `corpairs()`.

Slice 169 fixes the q4 boundary. Ordinary and phylogenetic q4 endpoint
correlations are reported from a fitted four-dimensional covariance block. A
reported endpoint correlation is:

```text
rho_ij = Sigma[i, j] / sqrt(Sigma[i, i] * Sigma[j, j])
```

and a reported covariance product is:

```text
cov_ij = sd_i * sd_j * rho_ij
```

Those rows are functions of several optimized covariance coordinates rather
than one direct atanh-correlation parameter. Until a reparameterized or
fix-and-refit derived-profile method exists, q4 correlations and covariance
products must stay `derived_interval_unavailable`.

Slice 170 audits parametric bootstrap feasibility. A safe bootstrap interval
method needs four pieces before it can become a public `confint()` method
value:

1. a deterministic simulation-and-refit harness that preserves formula
   preprocessing, offsets, known covariance, structured effects, and
   memory-light controls;
2. a target extractor that returns the same target names and row order as
   `confint()`, `summary()`, `corpairs()`, and prediction tables;
3. a failure ledger for non-convergence, missing covariance, boundary fits, and
   failed target extraction;
4. runtime controls and reproducibility rules for long bootstrap runs.

The first public route now passes this audit only for selected direct
`confint()` targets. `confint(..., method = "bootstrap")` simulates from the
fitted model, refits each simulated response with `se = FALSE` by default,
extracts the same direct target names, returns percentile intervals, and
records successful and failed refits. `method = "parametric_bootstrap"` still
fails before interval work begins. Bootstrap intervals for `summary()`,
`corpairs()`, prediction tables, derived q4 correlations, repeatability, and
phylogenetic signal remain separate work.

Bootstrap target selection uses the same direct-target gate as the fast Wald
route: fixed effects, direct fitted scale targets, direct random-effect SDs,
direct random-effect correlations, and constant residual `rho12` may be
selected. Derived modelled SD surfaces, q4 unstructured-correlation rows,
repeatability, phylogenetic signal, covariance products, and prediction-table
linear combinations stay out of the bootstrap target set until a validated
derived-interval method exists. If a user requests one of those derived targets
by exact name, `confint(..., method = "bootstrap")` should say that bootstrap is
currently direct-target only, rather than hiding the target behind a generic
unknown-target error. Broad target-set aliases such as `parm = "correlations"`
or `parm = "variance_components"` must use the full fitted-object inventory
before filtering bootstrap-supported rows, so they fail with the same
direct-target-only message whenever the alias would otherwise mix supported
direct rows with unsupported derived rows.

For direct positive scale and SD targets, the bootstrap route stores both the
response-scale estimate and the fitted log-scale estimate from each refit. It
takes percentile endpoints on the log scale and then applies the same `exp`
transformation used by Wald and profile intervals. This keeps refit-based SD
intervals strictly positive and avoids raw-scale percentile behavior near zero.
Fixed-effect coefficient intervals keep their fitted coefficient scale. Direct
correlation targets keep response-scale refit correlations for percentile
endpoints, rather than switching to Fisher-z or another link-scale percentile
rule. That keeps bootstrap intervals as an empirical refit distribution on the
reported correlation scale; coverage comparisons against link-scale correlation
percentiles remain a later simulation task.

Slice 173 keeps the evidence target modest. The focused tests for this gate
check the status vocabulary, unsupported-parametric-bootstrap errors, q4
derived status rows, the existing direct profile paths, and a tiny
simulate/refit bootstrap smoke path. Coverage simulations comparing Wald,
profile, and bootstrap intervals remain a later long-run simulation task.

Slice 174 records diagnostics boundaries. Profile rows can report
`profile.boundary` and `profile.message`; failed profile construction names
boundary, one-sided, non-monotone, and failed-inner-optimization profiles as
possible causes. `confint(method = "profile")` now forwards `parallel` and
`workers` to the independent target or `newdata` row loop, and `profile_maxit`
is the public per-target `TMB::tmbprofile()` step-budget guard. Bootstrap rows
report `bootstrap.n`, `bootstrap.failed`, `bootstrap.parallel`, and
`bootstrap.workers` so failed refits remain visible beside returned intervals.
Returned bootstrap tables also carry a `"bootstrap.diagnostics"` attribute with
one row per refit and target, recording refit convergence, target availability,
finite draw use, refit messages, and seed/backend/refit-control provenance.

Slice 175 centralizes the current interval vocabulary with internal helpers:

```text
interval_status_levels()
interval_source_levels()
```

The current status values are `wald`, `profile`, `bootstrap`, `profile_ready`,
`newdata_required`, `derived_interval_unavailable`, `wald_unavailable`,
`bootstrap_unavailable`, `target_unavailable`, `profile_unavailable`, and
`not_requested`. The current interval-source values are `wald`, `profile`,
`bootstrap`, and `not_available`.

Slice 176 closes this gate by keeping the next work honest: derived q4
intervals are not implemented, and bootstrap intervals are still direct
`confint()` targets rather than a package-wide interval route. Those limits are
documented, tested at the method boundary, and visible in status-bearing
output.

The first implementation must therefore start from a stable target inventory,
not from ad hoc parameter names in the C++ template. Public targets should be
named using user-facing quantities:

```text
fixef:mu:x
fixef:sigma:x
sigma
sigma1
sigma2
sd:mu:(1 | id)
sd:sigma:(1 | id)
sd:mu:phylo(1 | species)
sd:mu:mu1:phylo(1 | species)
cor:phylo:cor(mu1:(Intercept),mu2:(Intercept) | phylo | species)
cor:mu:cor((Intercept),x | id)
cor:mu_sigma:cor(mu:(Intercept),sigma:(Intercept) | p | id)
cor:mu:cor(mu1:(Intercept),mu2:(Intercept) | p | id)
fixef:rho12:(Intercept)
rho12
```

These targets use labels stored in the fitted object, such as `sdpars` and
`corpars`, not the full model-building syntax. For example,
`sd:mu:phylo(1 | species)` identifies the fitted phylogenetic standard
deviation even though the original formula must provide the tree object through
syntax such as `phylo(1 | species, tree = tree)`.
For the first bivariate phylogenetic location slice,
`sd:mu:mu1:phylo(1 | species)` and `sd:mu:mu2:phylo(1 | species)` identify the
two fitted phylogenetic location SDs, while
`cor:phylo:cor(mu1:(Intercept),mu2:(Intercept) | phylo | species)` identifies
the phylogenetic mean-mean correlation. These names remain separate from the
residual target `rho12`.

Those names can then map internally to TMB parameters such as `beta_mu`,
`beta_sigma`, `log_sd_mu`, `log_sd_sigma`, `log_sd_phylo`, `eta_cor_mu`,
`eta_cor_mu_sigma`, `beta_sd_mu`, and `beta_rho12`. The short `sigma`,
`sigma1`, `sigma2`, and `rho12` targets are available only when the
corresponding model formula is constant. Predictor-dependent scale and
residual-correlation models expose their link-scale coefficients in
`profile_targets(fit)` and support row-specific response-scale profiles through
`newdata`; arbitrary contrasts remain planned.

## Phase 6 Slice 52 Target Namespace Contract

Slice 52 turns the target inventory into a small tested contract. Every row in
`profile_targets(fit)` must use these public columns:

```text
parm
target_class
dpar
term
tmb_parameter
index
estimate
link_estimate
scale
transformation
target_type
profile_ready
profile_note
```

The target name in `parm` is the string users pass to `confint()`. It should be
stable, user-facing, and based on fitted-model labels, not on raw TMB storage
details. `tmb_parameter` and `index` are allowed to expose the implementation
mapping because they are diagnostic columns, but they are not the public target
name.

`target_type` has only two meanings:

| Value | Meaning | Interval status |
| --- | --- | --- |
| `direct` | The row maps to one fitted TMB parameter or one TMB linear combination. | Can be profile-ready when the fitted object kept `fit$obj` and the internal parameter is present. |
| `derived` | The row is a reported point estimate from a transformed, multi-parameter, or surface-level quantity. | Not directly profile-ready until a direct reparameterization or fix-and-refit method exists. |

`profile_ready = TRUE` is deliberately stricter than "the optimizer vector has
this parameter". It means a direct target is available and the fitted object
retained the TMB automatic-differentiation object needed by
`TMB::tmbprofile()`. Memory-light fits created with
`drm_control(keep_tmb_object = FALSE)` still list their target names, but their
direct rows use:

```text
profile_ready = FALSE
profile_note = "tmb_object_required"
```

The currently allowed `profile_note` values are:

| Value | Use |
| --- | --- |
| `ready` | The direct target can be sent to `confint(..., method = "profile")`. |
| `tmb_object_required` | The target is otherwise direct, but the fit dropped `fit$obj`; refit with `drm_control(keep_tmb_object = TRUE)`. |
| `missing_tmb_parameter` | The fitted object does not contain the internal parameter needed for that direct target. |
| `derived_target` | The row is a derived SD or fitted surface, not a one-parameter profile target. |
| `derived_unstructured_correlation` | The row is an unstructured q4 correlation derived from a Cholesky-style covariance parameterization. |

The currently allowed `transformation` values are `linear_predictor`, `exp`,
`rho12_tanh`, `tanh`, `variance_ratio`, `derived_group_scale`,
`unstructured_corr`, and `ordered_cutpoint`. Slice 52 tests representative fixed-effect,
distributional-scale, random-effect SD, random-effect correlation, residual
correlation, ordinal cutpoint, modelled-SD, q4 derived-correlation, and
memory-light fitted-object rows against this contract.

## Phase 6 Slice 57 Output Integration

Slice 57 adds the first shared interval-status vocabulary to returned tables.
Successful `confint()` rows now include `conf.status = "wald"`,
`conf.status = "profile"`, or `conf.status = "bootstrap"` alongside the
existing `method` column. When
`summary(conf.int = TRUE)` attaches interval columns, fixed-effect and parameter
tables also carry `conf.status` so the reader can distinguish these states:

| Status | Meaning |
| --- | --- |
| `wald` | A Wald interval was returned for this row. |
| `profile` | A profile-likelihood interval was returned for this row. |
| `bootstrap` | A simulate/refit bootstrap interval was returned for this direct `confint()` target. |
| `profile_ready` | The row is a direct profile target, but this summary call did not request that target. |
| `newdata_required` | The row is a fitted surface summary; use `confint(..., newdata = ...)` to profile a supplied row. |
| `derived_interval_unavailable` | The point estimate is derived from multiple quantities and has no validated derived-interval method yet. |
| `wald_unavailable` | Wald intervals are not reported for this non-fixed-effect summary row, or fixed-effect Wald uncertainty is unavailable because `TMB::sdreport()` was skipped or failed. |
| `bootstrap_unavailable` | Fewer than `max(10, attempted %/% 2)` bootstrap refits returned a finite target estimate. `profile.message` reports the used count, the attempted count, and that floor. |
| `target_unavailable` | The row is a descriptive range or other summary with no current direct interval target. |

Wald intervals are now the fast default for direct variance-component and
correlation targets when the optimized covariance is available. They are a
screening and reporting route, not proof that boundary or skewed likelihood
uncertainty is symmetric. `profile_targets()` remains the inventory for
deciding which direct targets can be passed to
`confint(..., method = "profile")` or selected for
`confint(..., method = "bootstrap")`; `corpairs()` keeps its existing
`conf.status` column for latent and residual correlation-pair rows.

Slice 106 adds local delta-method standard errors to direct response-scale
`summary()` parameter rows when `TMB::sdreport()` succeeds. These standard
errors use the optimized TMB parameter covariance and the row's response-scale
transformation, such as `exp()` for SDs or guarded `tanh()` for correlations.
They are not a replacement for profile-likelihood confidence intervals, and
they are not reported for descriptive fitted ranges or derived variance ratios.

## Phase 6 Slice 58 Profile Diagnostics

Slice 58 adds lightweight diagnostics to successful profile-interval rows and
clearer failure messages for profiles that cannot be constructed. Successful
profile rows returned by `confint()` now include:

```text
profile.boundary
profile.message
```

The current diagnostic is deliberately simple. It reports `profile.message =
"ok"` for ordinary finite intervals, `"near_sd_boundary"` when a transformed SD
interval reaches the lower boundary guard, and `"near_correlation_boundary"`
when a transformed correlation interval approaches the correlation guard.
`profile.boundary` is `TRUE` for those boundary-like cases.

Failed `TMB::tmbprofile()` calls and failed interval extraction errors now say
that the failure can reflect a boundary, one-sided, non-monotone, or
failed-inner-optimization profile. This does not yet implement one-sided
profile intervals or automatic recovery from non-monotone profiles; it only
records the diagnostic pathway so later slices can add stronger recovery.

## Phase 6 Slice 59 Reader-Facing Contract

Slice 59 syncs public prose with the implemented output contract. Reader-facing
pages should teach three rules:

1. use `profile_targets(fit)` to find direct profile-ready targets;
2. read `conf.status` before interpreting confidence limits;
3. read `profile.boundary` and `profile.message` for profile intervals before
   treating an interval as well behaved.

The current documentation should not claim profile intervals for q=4 derived
correlations, repeatability, phylogenetic signal, conditional random-effect
modes, or marginal-effect helpers. Those rows may have point estimates and
explicit unavailable statuses, but their intervals remain future derived-profile
or bootstrap work.

## Phase 6 Slice 53 Direct Profile Robustness

Slice 53 keeps the same statistical targets but hardens the failure boundary
around direct profile calculations. `drmTMB` controls the target-specific
arguments passed to `TMB::tmbprofile()`:

```text
obj
name
lincomb
trace
```

Users choose the target with `parm` and may still tune profile controls such as
`ystep`, `ytol`, `maxit`, `parm.range`, `slice`, and `adaptive`. Passing
`obj`, `name`, `lincomb`, or `trace` through `...` now errors before entering
TMB, because those arguments would otherwise create ambiguous "which target is
being profiled?" calls.

Direct profile failures are caught and rethrown with the public target name:

```text
Profile likelihood failed while profiling target "fixef:mu:x".
```

The message points users back to `profile_targets(fit)`, profile controls, and
`check_drm(fit)`. Interval extraction from a completed TMB profile is also
wrapped separately, because a profile can be computed yet fail to cross the
likelihood-ratio threshold on both sides. This slice does not change the
likelihood, the target transformations, or which derived targets are
profile-ready.

## Phase 6 Slice 54 Response-Scale Row Profiles

Slice 54 treats row-specific profile intervals as a tested response-scale
contract. These calls profile a single fixed-effect linear predictor row and
then transform the interval back to the public parameter scale:

```r
confint(fit, parm = "sigma", newdata = grid, method = "profile")
confint(fit, parm = "sigma1", newdata = grid, method = "profile")
confint(fit, parm = "sigma2", newdata = grid, method = "profile")
confint(fit, parm = "rho12", newdata = grid, method = "profile")
confint(
  fit,
  parm = 'corpair(id, level = "group", block = "p", from = "mu1", to = "mu2")',
  newdata = grid,
  method = "profile"
)
confint(
  fit,
  parm = 'corpair(species, level = "phylogenetic", block = "p", from = "mu1", to = "mu2")',
  newdata = grid,
  method = "profile"
)
```

The `sigma*` rows use the exponential transformation, residual `rho12` uses the
guarded residual-correlation transform, and q=2 `corpair()` rows use the
guarded latent random-effect correlation transform. `newdata` targets are not
listed in `profile_targets(fit)`, because they are generated from supplied rows
at call time. `corpairs(conf.int = TRUE)` still reports `newdata_required` for
modelled q=2 `corpair()` summary rows: that summary is a mean/range over fitted
group or species correlations, whereas `confint(..., newdata = ...)` profiles
one supplied predictor row.

The row-profile path is intentionally single-target. It rejects missing
`parm`, multiple `parm` values, non-data-frame `newdata`, and empty `newdata`
before calling TMB. Arbitrary multi-row or multi-parameter contrasts remain a
later design target.

## Phase 6 Slice 55 Random-Effect SD and Correlation Intervals

Slice 55 closes the current direct random-effect interval contract. The fitted
targets covered by tests are:

- ordinary grouped SDs such as `sd:mu:(1 | id)`;
- ordinary grouped correlations such as
  `cor:mu:cor(mu1:(Intercept),mu2:(Intercept) | p | id)` and
  `cor:mu_sigma:cor(mu:(Intercept),sigma:(Intercept) | p | id)`;
- the first coordinate-spatial SD target,
  `sd:mu:spatial(1 | site)`;
- bivariate phylogenetic `mu1`/`mu2` SD targets such as
  `sd:mu:mu1:phylo(1 | species)`;
- the bivariate phylogenetic mean-mean correlation target
  `cor:phylo:cor(mu1:(Intercept),mu2:(Intercept) | phylo | species)`.

`summary(conf.int = TRUE, method = "profile", ci_parm = ...)` attaches
intervals to `summary(fit)$parameters` for the requested direct rows. For
random-effect covariance summaries, the same profile interval table is reused
to populate `correlation_conf.*`, `from_sd_conf.*`, and `to_sd_conf.*` columns
where those direct targets were requested. The nonlinear covariance itself is
still reported as `covariance_conf.status = "derived_interval_unavailable"`
because it combines multiple profiled quantities and is not yet a single direct
profile target.

`corpairs(conf.int = TRUE)` attaches profile-likelihood intervals only to
constant fitted correlation-pair rows whose `profile_targets()` row is
`profile_ready`. Modelled `corpair(...) ~ x` summary rows still report
`newdata_required`; q4 unstructured ordinary or phylogenetic rows still report
`derived_interval_unavailable`. This keeps constant latent correlations,
predictor-dependent latent correlations, residual `rho12`, and derived q4 rows
separate in both output and inference claims.

## Phase 6 Slice 56 Derived-Target Status

Slice 56 makes the first nonlinear variance-ratio summaries explicit without
pretending they are profile-ready. For a univariate Gaussian model with a
constant residual `sigma` and an intercept-only group random effect,
`summary(fit)$derived` reports:

```text
repeatability_group =
  sigma_group^2 / (sigma_group^2 + sigma^2)
```

The same rule gives a phylogenetic-signal point estimate for a univariate
Gaussian `phylo(1 | species, tree = tree)` location model:

```text
phylogenetic_signal =
  sigma_phylo^2 / (sigma_phylo^2 + sigma^2)
```

These rows also appear in `profile_targets()` as `target_class =
"derived-summary"`, `target_type = "derived"`, `transformation =
"variance_ratio"`, and `profile_note = "derived_target"`. They are deliberately
not profile-ready. If a user requests `conf.int = TRUE`, the summary marks the
row with `conf.status = "derived_interval_unavailable"` and leaves interval
bounds empty. If a user passes the derived target to `confint(..., method =
"profile")`, the call fails before starting `TMB::tmbprofile()`.

This is a status contract, not a derived-inference method. It tells readers
where the point estimate comes from and why the 95% interval is not yet
available. Future derived intervals for repeatability, ICCs, phylogenetic
signal with additional variance components, total variance, covariance
products, and q4 correlation functions should use a fix-and-refit or
reparameterized profile method.

## Core Definition

For a single parameter `theta`, the likelihood-ratio statistic is:

```text
D(theta_0) = 2 * (logLik_hat - logLik_profile(theta_0))
```

where `logLik_hat` is the joint maximum log likelihood and
`logLik_profile(theta_0)` is the maximum log likelihood after fixing `theta` at
`theta_0` and re-optimizing all other free parameters.

A 95% profile-likelihood confidence interval is the set of values where:

```text
logLik_hat - logLik_profile(theta) <= qchisq(0.95, df = 1) / 2
```

The right-hand side is approximately `1.92`.

This is a profile, not a slice: all nuisance parameters are re-optimized at each
candidate value.

## Preferred Implementation

The first implementation should use:

- `TMB::tmbprofile()` for direct TMB parameters;
- `uniroot()` to find lower and upper threshold crossings when both exist;
- warm starts from the joint MLE wherever possible;
- response-scale transformations after profiling on the stable internal scale.

This is preferable to a dense grid because most grid points do not matter. A
grid can still be useful for diagnostics and teaching plots.

The profile API should return a tidy data frame with at least:

```text
parm
estimate
conf.low
conf.high
scale
method
boundary
converged
message
```

Boundary and convergence flags are part of the result, not optional warnings
that disappear in scripts.

Boundary control flow should be explicit. If a lower variance-component bound
is the parameter-space boundary, such as `sd = 0`, the lower endpoint should be
reported as that boundary and `boundary = TRUE`. If only one interior root
exists, the other endpoint should be encoded as the boundary or as missing with
a clear `message`, depending on the parameter space. Nonregular cases should
not be silently turned into symmetric intervals.

## Quantity Classes

### Direct TMB Parameters

Examples:

- log random-effect SDs;
- log residual SD or dispersion parameters;
- raw ordinal coordinates (internal diagnostics, not public interval targets);
- transformed correlation parameters when they are direct entries in the TMB
  parameter vector.

These are the first target because `TMB::tmbprofile()` can profile them
directly by name.

Public ordinal cutpoints are different. A named
`ordinal:cutpoint:<label>` target is a cumulative threshold, not generally a
raw `theta_ord` coordinate, so `profile_engine = "auto"` uses its separate
constrained profile route rather than `TMB::tmbprofile()`.

Current high-value direct targets are:

```text
log_sd_mu          -> sdpars$mu
log_sd_sigma       -> sdpars$sigma
log_sd_phylo       -> sdpars$mu["phylo(1 | species)"]
log_sd_phylo       -> sdpars$mu["spatial(1 | site)"] in the first spatial slice
eta_cor_mu         -> corpars$mu
eta_cor_mu_sigma   -> corpars$mu_sigma
beta_rho12         -> fixed effects in residual correlation formulae
```

For `beta_rho12`, the profile is on the atanh linear-predictor scale unless a
single interpretable row-specific value is requested with `newdata` and
transformed back through `tanh()`.

### Linear Combinations

Examples:

- total variance as the sum of two variance components;
- simple contrasts of direct parameters on an internal scale.

Use TMB's `lincomb` machinery where the target is truly linear in the internal
parameterization.

Do not use `lincomb` for sums of variances unless the internal parameters are
already variances. A sum such as `sigma_phylo^2 + sigma_species^2` is nonlinear
in `log_sd_phylo` and `log_sd_mu`.

### Nonlinear Derived Quantities

Examples:

- ICCs;
- repeatability;
- heritability-like ratios;
- cross-trait correlations derived from covariance matrices;
- correlations among individual averages, mean-model slopes, residual scale,
  and scale-model slopes in double-hierarchical individual-difference models.

These are not direct `tmbprofile()` targets. The first robust path should be a
fix-and-refit profile:

1. choose a candidate derived value;
2. impose the corresponding constraint through a mapped or rebuilt TMB object;
3. re-optimize all other parameters;
4. use `uniroot()` to find where the profile log likelihood drops by `1.92`.

An alternative is to create a new TMB parameterization where the derived
quantity is a direct parameter, such as `(logit_ICC, log_total_variance)`, but
that is more invasive and should be reserved for high-value quantities.

For `drmTMB`, the first nonlinear derived targets are likely:

```text
ICC_study = omega_study^2 / (omega_study^2 + sigma^2)
phylogenetic_signal = sigma_phylo^2 /
  (sigma_phylo^2 + sigma_species^2 + sigma^2)
repeatability = sigma_group^2 / (sigma_group^2 + sigma^2)
```

These should be implemented only after the corresponding variance components
have stable extractors and simulation tests.

## Correlation Intervals

For a covariance matrix `Sigma`, a correlation is:

```text
rho_ij = Sigma[i, j] / sqrt(Sigma[i, i] * Sigma[j, j])
```

For a candidate `rho_0`, the constrained profile should enforce:

```text
Sigma[i, j] = rho_0 * sqrt(Sigma[i, i] * Sigma[j, j])
```

and then re-optimize all other parameters. This applies to group-level
correlations, not residual `rho12 ~ predictors`, unless the residual correlation
parameter is being profiled directly.

Candidate correlations should be searched on the open bounded response scale,
with numerical guards such as `(-0.999999, 0.999999)` rather than exactly
`[-1, 1]`. Direct TMB parameters such as `eta_cor_mu` and residual-correlation
linear predictors such as `beta_rho12` can be profiled internally on an
unbounded scale, but reported intervals for correlations must be transformed
back through `tanh()`. Profiles that approach the numerical guard should be
flagged as near-boundary intervals.

## Pitfalls And Fallbacks

- Boundary variance components can produce one-sided intervals. Return the
  boundary, such as zero, and flag the interval.
- Non-monotone or multi-modal profiles can invalidate simple `uniroot()` logic.
  Detect these cases and fall back to a plotted profile or parametric bootstrap.
- Constrained inner optimizations can fail near boundaries. Retry with perturbed
  starts before falling back.
- Wald intervals for variance components and correlations are the fast default
  for direct targets, but near-boundary or skewed likelihoods should be checked
  with targeted profiles or bootstrap refits before treating the bounds as
  final scientific evidence.

## First Implementation Slice

The first code slice should not attempt every interval type. It should expose a
target inventory while keeping the internal TMB mapping in one helper:

```r
profile_targets(fit)
```

This public helper is the target table behind the profile/confidence interval
API. It returns target names, target classes, internal TMB parameter names,
current estimates, transformation labels, whether the target is direct or
derived, and a short note explaining whether the target is ready for direct
profiling. `confint(fit, method = "profile")` accepts targets from this table.
Unsupported targets fail before expensive optimization.

A second internal helper now profiles direct fixed-effect targets from this
inventory, and the public `confint()` method exposes the first user-facing
slice:

```r
confint(fit, parm = "fixef:mu:x", method = "profile")
```

By default, `confint(fit)` returns fast Wald intervals for fixed-effect
coefficients and direct response-scale targets when the optimized covariance is
available. SD intervals use the fitted log-SD scale and correlations use the
guarded Fisher-z/atanh scale before being transformed back. Profile intervals
must be requested by name because they can be slow; for long phylogenetic or
spatial SD targets, `profile_precision = "fast"` gives a quicker first-pass
profile by passing coarser `ystep` and `ytol` controls to
`TMB::tmbprofile()`. The profile path wraps `TMB::tmbprofile()` for ready
fixed-effect, constant distributional-scale, ordinary random-effect SD,
ordinary random-effect correlation, phylogenetic `mu` SD, constant residual
`rho12`, univariate `mu`/`sigma` random-intercept covariance target rows,
bivariate Gaussian group-level `mu1`/`mu2` random-intercept SD and correlation
target rows, and row-specific `newdata` profiles for predictor-dependent
`sigma`, `sigma1`, `sigma2`, `rho12`, and fitted ordinary or phylogenetic q=2
`corpair()` values. `summary(conf.int = TRUE, method = "profile")` reuses the
same direct target table when `ci_parm` names one of these rows. Public ordinal
cutpoints use the separate constrained route; raw ordinal-coordinate,
modelled group-SD, custom multi-row contrast, and derived-summary targets still
fail before doing expensive optimization.

When the interval table is not enough, `profile(fit, parm = target)` returns
the full `TMB::tmbprofile()` curve for selected direct target rows. The returned
`profile.drmTMB` table reports profile values on the public target scale plus
likelihood-ratio distance, `2 * (profile_nll - min(profile_nll))`.
`plot(profile(fit, parm = target))` draws the diagnostic curve with the fitted
estimate, the confidence-level cutoff, and profile confidence endpoints when
they are available. The first article example profiles constant residual
`sigma` at `level = 0.95`; the focused test gate checks that the sampled curve
extends beyond the 95% cutoff below and above the interval.

`confint(..., method = "bootstrap")` is a separate simulate/refit route for
direct targets. It skips `TMB::sdreport()` during bootstrap refits by default,
because percentile intervals use refit point estimates. It should be reserved
for selected targets and audited with its refit counts, not used as a silent
replacement for the fast Wald table.

The first fitted targets should be direct parameters in this order:

1. fixed-effect coefficients for `mu`, `sigma`, `nu`, `zi`, `hu`, and `rho12`;
2. constant `sigma`, `sigma1`, `sigma2`, residual `rho12`, and row-specific
   `newdata` profiles for predictor-dependent scale, residual-correlation, and
   fitted ordinary q=2 `corpair()` values;
3. ordinary Gaussian random-effect SDs in `sdpars$mu`;
4. ordinary Gaussian random-effect correlations in `corpars$mu`;
5. univariate `mu`/`sigma` random-intercept SD and correlation rows, with the
   fitted correlation in `corpars$mu_sigma`;
6. bivariate Gaussian group-level `mu1`/`mu2` random-intercept SDs and
   correlations, still under the `mu` random-effect target namespace;
7. phylogenetic `mu` SDs;
8. ordinal cutpoints through the constrained public profile route.

Ordinal rows now distinguish public cumulative-cutpoint targets from raw
`theta_ord` diagnostics. The public `ordinal:cutpoint:<label>` route profiles
the ordered latent-logistic threshold; it does not relabel a raw log-gap.
`theta_ord` remains visible for diagnosis but cannot be requested as an
interval estimand.

Derived summaries such as simple Gaussian repeatability and phylogenetic signal
now have named point-estimate rows, but their profile intervals still wait for
a derived-quantity method. More complex ICCs with known sampling variance,
multiple variance components, double-hierarchical correlation-pair summaries,
and q4 covariance functions should not be treated as interval-ready.

## Implementation Stage

Do not treat profile CIs as complete for the Gaussian random-effect and
correlation phases. Add broader profile support after:

1. random-effect variance components are represented cleanly in fitted objects;
2. profile targets can be named consistently;
3. refit/update machinery can fix or map parameters reliably;
4. simulation tests cover boundary and sparse-group cases.

The first user-facing function should use the same target grammar exposed by
the fitted object:

```r
confint(fit, parm = "sd:mu:(1 | id)", method = "profile")
confint(fit, parm = "sd:mu:(1 + x | p | id):x", method = "profile")
confint(
  fit,
  parm = "cor:mu_sigma:cor(mu:(Intercept),sigma:(Intercept) | p | id)",
  method = "profile"
)
confint(fit, parm = "sd:mu:mu1:(1 | p | id)", method = "profile")
confint(
  fit,
  parm = "cor:mu:cor(mu1:(Intercept),mu2:(Intercept) | p | id)",
  method = "profile"
)
confint(fit, parm = "sd:mu:phylo(1 | species)", method = "profile")
confint(fit, parm = "cor:phylo:cor(mu1:(Intercept),mu2:(Intercept) | phylo | species)", method = "profile")
confint(fit, parm = "cor:mu:cor((Intercept),x | id)", method = "profile")
confint(fit, parm = "sigma", method = "profile", newdata = data.frame(x = 0))
confint(fit, parm = "rho12", method = "profile", newdata = data.frame(w = 0))
confint(
  fit,
  parm = 'corpair(id, level = "group", block = "p", from = "mu1", to = "mu2")',
  method = "profile",
  newdata = data.frame(w = 0)
)
confint(fit, parm = "derived:ICC(id)", method = "profile")
```

Multi-coefficient random-effect blocks should keep the fitted-object
coefficient suffix, such as `:x`, in the canonical target name. Intercept-only
blocks can keep the shorter target name shown by `sdpars`.
Bivariate `mu1`/`mu2` covariance blocks keep the response label in the term so
users can tell group-level targets such as `sd:mu:mu1:(1 | p | id)` apart from
the residual-correlation target `rho12`.

For the first fitted ordinary q=2 `corpair()` regression, `newdata` must contain
the group-level predictors used on the right-hand side of the `corpair()`
formula. The interval is for the response-scale latent random-effect
correlation at that supplied predictor row. The `corpairs(conf.int = TRUE)`
extractor still reports `newdata_required` for modelled rows because its
summary row is a mean and range over many fitted group-level correlations, not
one profile target.

The implementation should reject unsupported profile targets with a message
that lists available targets from the fitted object.

## Tests Required Before Implementation Is Done

Profile-likelihood support is done only when these checks exist:

- direct `log_sd_mu` and `log_sd_sigma` intervals recover the simulated SD on
  the response scale;
- `log_sd_phylo` profile intervals work for the implemented
  `phylo(1 | species, tree = tree)` path and for the first fitted
  `spatial(1 | site, coords = coords)` path, where the same internal TMB
  parameter stores the single structured-effect SD;
- `profile_targets()` lists the fitted bivariate phylogenetic `mu1`/`mu2` SDs
  and mean-mean correlation separately from residual `rho12`;
- `eta_cor_phylo` profile intervals transform to bounded bivariate
  phylogenetic `mu1`/`mu2` correlations;
- `eta_cor_mu` profile intervals transform to bounded group-level correlations;
- `eta_cor_mu_sigma` profile intervals transform to bounded `mu`/`sigma`
  group-level correlations;
- `summary(conf.int = TRUE, method = "profile")` attaches finite bounds to
  profile-ready direct covariance rows;
- boundary SDs return one-sided intervals with `boundary = TRUE`;
- a small diagnostic grid agrees with the `uniroot()` bounds in at least one
  simple model;
- unsupported derived targets fail with a clear available-target message;
- `confint(..., method = "bootstrap")` returns direct-target intervals with
  successful and failed refit counts;
- long simulations compare profile, Wald, and bootstrap coverage for a small
  set of variance components.

## Slice 278 Interval Hardening Checkpoint

Slice 278 closes the pre-simulation interval audit as a status contract rather
than a broad interval-engine rewrite. The implemented fitted-model rules are:

| Target | Current route | Current boundary |
| --- | --- | --- |
| Fixed-effect `mu`, `sigma`, `nu`, `zi`, `hu`, and `rho12` coefficients | `confint(fit)` or `summary(fit, conf.int = TRUE)` returns Wald intervals on the fitted link scale when standard errors are available; explicit fixed-effect profile targets are also direct `profile_targets()` rows. | The coefficient interval is not a response-scale fitted-value interval. For Student-t `nu`, `fixef:nu:x` is on the `log(nu - 2)` coefficient scale. |
| Constant `sigma`, `sigma1`, `sigma2`, and residual `rho12` | `confint(fit)` returns default Wald intervals when the optimized covariance is available; `confint(..., method = "profile", parm = "sigma")` or `parm = "rho12"` profiles the direct target and reports response-scale endpoints. | Available only for constant formulae; predictor-dependent rows need `newdata`. |
| Predictor-dependent `sigma`, `sigma1`, `sigma2`, and residual `rho12` | `predict_parameters(..., newdata = grid, dpar = <dpar>, conf.int = TRUE)` returns row-specific Wald intervals on the fitted link scale and transforms them to the response scale. `confint(..., method = "profile", parm = <dpar>, newdata = grid)` profiles one supplied row at a time when likelihood shape is the target. | There is no single fitted-object response-scale target without a named row. |
| Random-effect SDs and direct q2 correlations | `confint(fit)` returns default Wald intervals when the optimized covariance is available; direct `sd:*` rows use log-SD intervals and direct `cor:*` rows use guarded Fisher-z/atanh intervals. Rows marked `profile_ready` can also be profiled and are transformed back to SD or correlation scale. | q4 unstructured endpoint correlations, covariance products, repeatability, and phylogenetic signal remain derived-status rows. |
| Fisher-z Wald correlation intervals | Direct fitted-model correlation targets now use the same guarded Fisher-z/atanh principle as the Phase 18 helper, then transform endpoints back to the correlation scale. | This is a fast direct-target route; profile or bootstrap intervals are still preferred when boundary likelihood shape is the scientific concern. |
| Bootstrap intervals | `confint(..., method = "bootstrap")` simulates, refits, extracts selected direct targets, and returns percentile intervals with refit success/failure counts. Positive scale and SD targets use log-scale refit estimates for percentiles before exponentiating endpoints. `method = "parametric_bootstrap"` still errors before interval work begins. | This is a direct `confint()` route only; `summary()`, `corpairs()`, prediction tables, and derived summaries still need separate bootstrap integration. |

The practical rule for reports is to use Wald intervals for routine fixed-effect
coefficients and for fast direct scale, SD, and correlation screening; use
targeted profile intervals when likelihood shape matters, with
`profile_precision = "fast"` as the quick first-pass setting for long
variance-component profiles; use bootstrap intervals when refit-based
uncertainty is worth the runtime and the refit ledger is inspected. Any
variance, covariance, or nonlinear summary that combines several fitted
quantities must keep
`derived_interval_unavailable` until a fix-and-refit or reparameterized derived
profile method is implemented and tested.

## Ordinal Cutpoint Profile Intervals

This section tells an applied ecology or evolution reader what an ordinal
cutpoint interval answers. It applies only to the initial public route:
an ML/Laplace `cumulative_logit()` fit and an explicit target named
`"ordinal:cutpoint:<label>"`. It does not broaden the default `confint()`
method or create an interval for any other ordinal quantity.

In distributional regression, **location** is the latent ordered-score shift,
**scale** is residual spread, and **shape** changes distributional form. A
**coscale** models residual correlation such as `rho12`; it is not part of a
univariate ordinal cutpoint. Here the latent logistic scale is fixed, so this
section concerns neither a fitted scale nor a shape or coscale parameter. It
concerns the boundaries between ordered categories on the latent logistic
location axis (see [Ordinal Scale And Discrimination](25-ordinal-scale-discrimination.md)).

For ordered categories, the public targets are cumulative thresholds
`c_1, ..., c_{K-1}`. A target such as
`"ordinal:cutpoint:medium|high"` is the latent-logistic boundary separating
those two categories. It is not a category probability, an expected category
score, or an ordinary observed response value. The raw TMB vector
`theta_ord` remains internal: users should not request
`"ordinal:theta_ord:<label>"` for an interval.

Use the profile route explicitly:

```r
confint(
  fit,
  parm = "ordinal:cutpoint:medium|high",
  method = "profile",
  profile_engine = "auto"
)
```

For this public target, `profile_engine = "auto"` selects the constrained
ordinal engine. Wald and bootstrap methods are deliberately unavailable for
ordinal cutpoints, and `confint(fit)` does not acquire cutpoint intervals by
default. The output contains two finite endpoints only when the profile crosses
the requested likelihood-ratio cutoff on both sides. If either endpoint fails,
the public result is unavailable with `profile_failed`; there is no one-sided
ordinal interval. A finite interval is evidence only for this fit, not a
promise that every dataset will yield two endpoints.

The interval is pointwise for one named threshold. It is not a simultaneous
band across cutpoints, a confidence interval for fitted category probabilities,
or a calibrated coverage claim. In particular, this implementation makes no
G5 or other calibration promotion. The planned DRAC campaign contract
[`2026-08-12-ordinal-cutpoint-profile-drac-contract.md`](../dev-log/interval-availability/2026-08-12-ordinal-cutpoint-profile-drac-contract.md)
separates whether the method returns an interval from whether repeated-use
coverage is adequate.
