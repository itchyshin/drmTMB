# Known Limitations

# `model.frame()`

`model.frame()` on a `drmTMB` fit stops with an error (#1700), because a fit
has one formula per distributional parameter. The stored frames are in
`fit$model$model_frame` (`$mu`, or `$mu1` and `$mu2` for a bivariate fit), if
the fit kept them (`drm_control(keep_model_frame = TRUE)`, the default). An
`engine = "julia"` fit does not store a model frame.

# Native discrete-family SD regression

Native ordinary scalar location-intercept SD formulas are point-checked for
Bernoulli/binomial and non-zero-inflated Poisson, with selector-aware outputs
and refitting checks. Native Poisson also has focused checks for one independent
unlabelled numeric slope SD, whose output is per unit of its covariate. Same-group
intercept-plus-slope pairs and crossed ordinary intercepts are admitted for the routes in
`docs/design/18-random-effect-scale-models.md`; other mixed or crossed slope layouts remain
required. Interval calibration, Julia public dispatch and the
remaining family/effect/provider combinations are still required by the active
general SD-regression programme. See `general-sd-regression/` for exact evidence.


Julia scalar iid SD-regression routes integrate each group with a fixed or
adaptive Gauss-Hermite rule, not an exact marginal (2026-11-02, batch 31
review). Against an exact per-group integral the Julia log-likelihood is off by
1e-3 to 1e-2 for most families, by up to 3.07 for ZeroOneBeta on a draw with
responses near the boundary, and by up to 0.12 for the zero-inflated Poisson
slope route. The Binomial iid correlated q2 route uses a 5-node adaptive rule
per axis and sits 0.009 to 0.082 below the 15-node value. Evidence for these
routes is scoped to likelihood assembly and selector alignment at the tested
fixtures; the ZeroOneBeta iid rows and the zero-inflated Poisson iid slope row
are not linked. Native TMB uses the Laplace approximation and is unaffected.
Update (2026-11-02, DRModels.jl `ab8b67127`): the ZeroOneBeta intercept route and plain
`(1 | g)` route are now adaptive, and the default adaptive node count is 41 for the
Beta, Gamma, beta-binomial, NB2, hurdle and truncated routes and 81 for the
zero-inflated Poisson slope. A new Julia test compares each family with an exact
per-group integral on several seeds, including the draws that failed before, at 1e-4.
The unlinked ledger rows can be relinked after a fresh review.

`fitted()` and `residuals()` on `engine = "julia"` fits with a structured
`relmat()`, `animal()` or `spatial()` term returned the population-level value
(random effects at zero), not the conditional mean native `fitted()` returns
(2026-11-02, batch 32; fitted values differed by up to 47 on the response scale).
Fixed in batch 34 (2026-11-03) for the Gaussian, Poisson, NB2, Gamma and Binomial
`sd(id, level = ...)` routes with `relmat()`, `animal()` (`A`; `Ainv` for Poisson and
Binomial) and coordinate `spatial()`, intercept, and slope where admitted, and for the Binomial animal
q2 block: DRModels.jl exports the field's conditional mode and the R bridge rebuilds
the conditional mean. If the conditional mode cannot be computed for a fit, `fitted()`
warns and keeps the population-level value. Still the population-level value, so still
different from `engine = "tmb"`: other structured fields fitted without an `sd(id, level = ...)` formula (measured
2026-11-03 on Gaussian and Poisson `relmat(1 | id, K = K)` and Poisson `animal(1 | id, A = A)`,
relative gaps 0.84 to 0.89), phylogenetic fields, Binomial routes with a structured field plus an
ordinary `(1 | g)` effect, `mesh` and crossed routes, and the Gamma animal
intercept-plus-slope route. Coefficients and the log-likelihood were never affected.

Update (2026-11-04, ML-first article lane, pending integration): stored-row
`predict(dpar = "mu")` now uses validated exported structured fields on the
Gaussian, Poisson, NB2, Gamma and Binomial routes above. Link predictions include
the fitted field contribution; response predictions apply the fitted family link.
Ordinary Gaussian conditional prediction was already available and retains its
separate validated payload path. A random-effect route without a valid retained
conditional payload is refused by stored `predict()`, rather than presented as a
conditional result. Explicit `newdata` remains fixed-effect prediction with random
effects set to zero, including for training rows passed explicitly. Binomial
`mu` response predictions now honor the fitted logit, probit or cloglog link on
both stored structured and explicit-newdata paths. Conditional `fitted()` now
rebuilds its fixed link predictor from retained coefficients when available, so
rounded Binomial population probabilities or an overflowing population mean do
not erase a cancelling structured contribution. Qualified structured response
residuals use the retained observed response, avoiding cancellation when rebasing
from a very large population mean. Older payload-only objects keep their prior
fallback. This does not add conditional newdata extrapolation, conditional
standard errors or direct-Julia fitted output.

Julia ZeroOneBeta iid slope SD fits (`(0 + x | id)` with `sd(id, coef = "x") ~ z`) on
boundary-heavy data can stop in the standard-error step with "matrix contains Infs or
NaNs" when an interior response is extremely close to 0 or 1 (about 1e-56 on two
measured seeds, 2026-11-03, batch 34). The point estimates converge; the standard
errors are not returned.

Update (2026-11-04): current-source probes of those two unchanged boundary-heavy
fixtures had mixed outcomes. Seed 20261409, minimum interior response about
`2.58e-56`, returned coefficients and convergence code zero; its standard-error
quality and gradient were not independently verified. Seed 20261412, minimum
interior response about `1.55e-311`, threw in the standard-error Hessian. No current
point-convergence claim follows from that failed public call. These probes neither
clip the responses nor establish a general repair. The preceding both-seed failure
and point-convergence account describes the historical 3 November measurement.
The predecessor and accepted frozen-source reruns each repeated the same mixed
outcomes; all six attempts across the three batches are retained. See
`general-sd-regression/gap-reproduction-20261104.tsv` for the complete accounting.

Read this ledger together with
`docs/design/168-r-julia-finish-capability-matrix.md`; when a status boundary
differs, the stricter fitted, planned, or unsupported row governs public claims.
For the six capabilities whose `engine = "julia"` bridge cell reads `UNCITED`
on `docs/design/parity-scoreboard.md` -- AGHQ, VA/ELBO, the q4 PLSM bivariate
structured effect, cross-family bivariate, missing-response handling and
`mi()` -- the boundary is written out in
`docs/design/parity-fenced-capabilities.md`: which decision fences each, what
to use instead today, and whether the fence is permanent or carries a stated
revisit condition.

- The Q-Series v1.0 release boundary is generated in
  `docs/dev-log/release-audits/q-series-v1-release-status.md`. It separates
  implemented/basic-working Gaussian structured-effect rows and
  basic-distribution recovery rows from post-v1.0 `inference_ready` and
  `supported` validation. This boundary does not authorize coverage, q4/q8
  promotion, broad bridge support, REML, AI-REML, or public-support wording.
- The beta `associate_pairs()` development object has five reviewed-pair
  classes only: fixed-effect Gaussian × literal 0/1 Bernoulli, Gaussian ×
  ordinary NB2, literal Bernoulli × literal Bernoulli, literal 0/1 Bernoulli ×
  ordinary NB2, and ordinary NB2 × ordinary NB2, on exactly the same complete
  rows with explicitly declared `kernel = latent_normal()`. All accept
  `association = ~ 1`. The literal Bernoulli × ordinary NB2 beta route alone
  accepts an intercept-bearing fixed-effect association formula with multiple
  predictors, factors, interactions, and explicit transformations. Its stored
  training design supports pointwise `newdata` association predictions. It
  freezes all stage-1 margin vectors (including NB2 `mu` and `sigma`) and
  supplies point estimates only when optimisation and count-interval diagnostics
  are acceptable. Every admitted route also supplies alpha-scale two-stage
  Godambe `vcov()` and Wald `confint()` output when fit-specific covariance
  diagnostics pass. Those routes are interval-feasible and warn where coverage
  is uncalibrated; Bernoulli × ordinary NB2 intercept is inference-ready with
  caveats in its retained high-information F4R domain. Intercept-only
  `confint(type = "eta")` and row-specific `predict(type = "eta", se.fit =
  TRUE, interval = "confidence")` derive bounded eta uncertainty from the
  alpha covariance and inherit the same warning and evidence tier. It is neither `rho12`
  nor an observed-scale correlation. Other family pairs, random/structured
  association effects, partial pairs, offsets, weights, `mi()`, `meta_V()`,
  REML, simultaneous eta bands, profiles, Julia, and CRAN release use remain
  outside this first contract. Arc 6.5 has retained Totoro recovery
  **HOLD** evidence, documented in
  `docs/dev-log/simulation-artifacts/2026-07-24-arc6-5-bernoulli-recovery/`:
  it is not a passing recovery result and makes no capability claim.
- Gaussian location-scale models are implemented with fixed effects and
  ordinary `mu` random effects: random intercepts, independent random slopes,
  one-slope correlated random intercept-slope blocks such as `(1 + x | id)` or
  `(1 + x | p | id)`, and q > 2 numeric multi-slope blocks such as
  `(1 + x1 + x2 | id)`. Larger q blocks are advanced, sample-size hungry fits;
  q > 2 SDs are direct profile targets, but q > 2 correlations are not direct
  profile interval targets yet.
- The first temporal route is univariate Gaussian ML only:
  `temporal(1 | id, time = occasion, structure = "ar1")` and
  `temporal(1 | id, time = elapsed, structure = "ou")` fit one stationary
  temporal intercept process with genuine gaps (integer for AR1, numeric for OU), constant
  residual `sigma`, and optionally one same-ID ordinary `(1 | id)` intercept.
  It rejects duplicate ID--occasion keys, weights other than one, REML,
  non-Gaussian families, temporal slopes, additional random effects, and other
  structured terms. Wald intervals and `vcov()` cover mean coefficients only
  when the full observed Hessian is positive definite; temporal SD,
  persistence, ordinary-intercept SD, and residual-SD intervals, forecasting,
  and `newdata` prediction remain unsupported. The final-source five-seed
  pilot had 4/5 interval availability in primary C1, so AR1 has no coverage
  or scientific-interval calibration claim yet. Both structures provide
  fixed-`mu` profile intervals with an irregular-Hessian warning. A retained
  3,000-fit OU campaign qualified those profiles in the exact U1--U3 cells;
  it is not a general temporal coverage claim. OU blocks Wald covariance and
  Wald intervals until the shared AR1 calibration prerequisite is resolved.
  The paired `phylo(1 | species, tree = tree) + temporal(1 | species,
  time = elapsed, structure = "ou")` Gaussian ML route is a separate,
  point-fit development slice: it separates a stable tree-correlated species
  intercept from independent within-species OU deviations. Its dense-likelihood,
  methods, and fixed-mean profile identities pass. Its retained 24-fixture
  recovery study missed the fixed-effect error threshold; the replacement G9b
  study (24 contrast fixtures plus 300 trees) met its point-recovery criteria.
  It has no qualified interval, forecast, `newdata`, variance, or
  decay-inference claim; interval-calibration gates G10--G13 have not run. It is not the future
  separable phylogeny-by-OU field.
- Non-Gaussian `REML = TRUE` (#1742) is approximate, and experimental unless the
  model has a shape that passed the labelling simulation (below). It covers
  every one-response family that accepts an ordinary `mu` random effect (so not
  `truncated_poisson()`), when the model has at least one,
  including the earlier binomial cells `mc-0060` and `mc-0062`. The
  joint-Laplace result agrees with `glmmTMB(REML = TRUE)` in the ten families
  compared. `cumulative_logit()` differs by design: it also integrates the
  thresholds, in the coordinates first cutpoint and log gaps, and the result
  depends on those coordinates. The maintainer kept this choice on 31 December
  2026 after a simulation; with 10 groups and five slopes it overshot the group SD
  by 15%. In a tougher simulation (6 to 40 groups) leaving the thresholds out had
  less bias and a lower RMSE. The optional Gamma penalty on a random-intercept SD
  (`priors`, off by default, ordinal REML only) lowered both, but biases an SD of
  0.25 upward by about a third; it was simulated with one random intercept only,
  and no interval exists for such a fit. For two levels some such data sets have no finite REML maximum. The labelling
  simulation (`docs/dev-log/simulation-artifacts/2026-12-31-reml-label-plan/`)
  judged the group SD in 21 models with one random intercept. 17 passed; yes/no
  data (logit, probit, rare events) and `cumulative_logit()` failed, because with
  10 groups REML more often gave a far too large SD. `drm_reml_shape_simulated()`
  holds the rule: one random intercept, at least 10 groups with 5 rows on average
  (20 in a zero-inflated model), a
  `mu` intercept, at most five slopes with two of them between groups, constant other
  parameters, no weights or priors, and the native engine. Binomial and
  beta-binomial data also need at least 8 trials in every row and the logit link.
  Other shapes stay experimental. The rule does not look at the size of the SD (0.3
  to 1.2 simulated), very rare events, or data larger than those simulated (25
  groups, 20 rows per group on average, 30 trials). On the variance scale no model passed, Gaussian
  included. The simulation did not test the intervals the package reports, so
  their coverage is unknown. Fixed-only,
  structured, explicit missing-data and two-response non-Gaussian forms, and
  random effects outside `mu`, are refused. The retained
  cumulative-logit AGHQ plus Cox-Reid campaign (O3) concerns a
  package-private estimator and supplies no `drmTMB()` fit or reporting
  permission; public `mc-0227` stays ML `point_fit_recovery`.
- Residual-scale random intercepts, independent numeric random slopes, and
  UNLABELLED correlated intercept-slope blocks are implemented on log-`sigma` in
  the `sigma` formula as `sigma ~ x + (1 | id)`, `sigma ~ x + (0 + w | id)`, and
  `sigma ~ x + (1 + w | id)` (also the multi-slope `(1 + w1 + w2 | id)`). The
  correlated block was added 2026-07-08: the univariate C++ likelihood applies the
  same-dpar `eta_cor_sigma` conditioning, mirroring the `mu` loop; recovery of
  (SD-intercept, SD-slope, correlation) is validated in
  `scratchpad/correlated_scale_slope_recovery.R` (biases <= 0.006 at n_id=150,
  n_each=20). Consequently `y ~ x + (1 + x | id)` with `sigma ~ x + (1 + x | id)`
  -- the ordinary two-level DHGLM with correlated random slopes on BOTH the
  location and the scale -- now fits under ML and REML. Still planned: LABELLED
  univariate residual-scale slope covariance (`sigma ~ x + (1 + x | p | id)`) and
  the labelled cross-formula `mu`-`sigma` SLOPE block, i.e. the remaining q12
  mean-scale slope cross-correlation.
- The first univariate Gaussian cross-formula covariance block is implemented
  for matching labelled `mu` and `sigma` random intercepts, such as
  `y ~ x + (1 | p | id)` with `sigma ~ z + (1 | p | id)`.
- Random-effect scale formulae are implemented for one or more distinct
  unlabelled Gaussian `mu` random intercepts, such as `sd(id) ~ x_group` and
  `sd(site) ~ site_type`, and for bivariate Gaussian location random
  intercepts as `sd1(id) ~ x_group` and `sd2(id) ~ x_group`; predictors must be
  constant within the named grouping variable after missing-row filtering.
  The native ordinary Bernoulli/binomial intercept route also admits
  `sd(group) ~ predictors`, with independent point-recovery, constant-SD,
  prediction and workflow checks. Explicit `dpar = "mu"`,
  `coef = "(Intercept)"`, and matching `block` selectors work for unique
  ordinary scalar targets, including a labelled `(1 | p | id)`. Slopes and
  duplicate same-group intercepts remain outside this slice. Its interval calibration and Julia
  integration remain open under the general SD-regression programme.
  These direct-SD formulae target location random effects only. Names such as
  `sd_sigma1()` and `sd_sigma2()` are rejected because residual scale should be
  modelled through `sigma1` / `sigma2` formulas or through Family A scale
  random effects, not by mixing both formulations for the same latent layer.
  The same direct-SD syntax is rejected for a group that is already using the
  all-four ordinary q=4 Family A covariance block, because that would require a
  predictor-dependent four-dimensional covariance model.
  Explicit coefficient-specific targets such as
  `sd(id, dpar = "mu", coef = "x1") ~ x_group` are parsed as reserved grammar
  but rejected by `drmTMB()` until random-slope SD regression has a covariance
  model and tests.
- The narrow Beta q1 phylogenetic direct-SD route is an explicit exception to
  the ordinary-group routes above: `sd(spp_id, level =
  "phylogenetic") ~ x_tau` models the latent phylogenetic location SD `tau` in
  `y ~ x_mu + phylo(1 | spp_id, tree = tree)`, not family `sigma` or Beta
  precision `phi = sigma^-2`. Ratified cell `mc-0017` has profile-interval
  coverage evidence under the prospectively frozen interior-output DGP for
  the two `g = 1024, m = 4` arms, with mild anti-conservatism in the worst arm.
  This does not establish nominal coverage or extend to other designs.
  Hierarchical/random RHS effects in `sd()`, family-`sigma` phylogeny,
  phylogenetic random-effect slopes (q>1), labels, REML, and missing routes
  remain outside this route.
- Diagonal and dense full known-covariance Gaussian meta-analysis is
  implemented. Full-matrix `meta_V(V = V)` currently stores the retained
  covariance as a dense R matrix, with deprecated `meta_known_V(V = V)` retained
  only as a compatibility alias; `check_drm()` reports that row as a note with
  dimension, density, size, rank, and conditioning because dense `V` is a
  small-to-moderate route until sparse or block-sparse storage exists.
- A current inference limitation affects some Gaussian location-scale
  meta-analysis fits with known per-effect sampling variance and
  predictor-dependent residual heterogeneity, for example
  `bf(y ~ moderator + meta_V(V = v), sigma ~ moderator)`. These fits can
  converge and return plausible `mu` and `sigma` point estimates while
  `TMB::sdreport()` reports `pdHess = FALSE`. Treat Wald SEs and Wald
  confidence intervals from that fit as unreliable until `check_drm()` reports
  a positive-definite Hessian or a profile/bootstrap diagnostic supports the
  target. This is a Hessian/inference limitation, not a change to the additive
  known-`V` likelihood.
- Sparse fixed-effect matrices are implemented only for the first univariate
  Gaussian `mu` path through `drm_control(sparse_fixed = TRUE)`. The model must
  have fixed effects only, intercept-only `sigma`, no known covariance, no
  ordinary random effects, no direct-SD formulas, and no phylogenetic or
  spatial structured effects. Sparse `sigma`, bivariate, non-Gaussian,
  random-effect, and structured-effect fixed-effect matrices remain planned.
- Gaussian sufficient-statistic aggregation is implemented only for the first
  opt-in univariate Gaussian fixed-effect path through
  `drm_control(aggregate_gaussian = TRUE)`. Rows can be collapsed only when
  they share the same processed `mu` and `sigma` design state after row
  filtering. Random effects, direct-SD formulas, phylogenetic or spatial
  structured effects, known sampling covariance, bivariate models,
  non-Gaussian families, non-unit likelihood weights, and combined sparse
  fixed-effect matrices remain out of scope. Fitted-row predictions and
  residuals still use stored original-row model matrices and response vectors;
  no cell-level residual method is exposed yet.
- Missing-data support is a bounded current-preview surface, not a general
  missing-data analysis framework. `miss_control(response = "include")` is G3
  recovery-verified for univariate Gaussian, independent-observation bivariate
  Gaussian, Student-t, skew-normal, lognormal, Gamma, Tweedie, beta,
  zero-one beta, beta-binomial, cumulative-logit, binomial, Poisson, NB2, and
  non-hurdle truncated-NB2 responses, plus fixed-effect ZIP, ZINB2, and hurdle
  NB2 mixtures. Student-t, lognormal, Gamma,
  beta-binomial, and truncated NB2 have ordinary random-intercept recovery
  evidence; cumulative logit, skew-normal, Tweedie, and zero-one beta are
  fixed-effect only. The three count mixtures also have fixed-effect masking
  evidence only; their random and structured routes do not inherit the tick.
  These route-level ticks do not establish masking for every structured
  modifier. The fitted object preserves retained row accounting and fitted
  values while returning `NA` residuals for masked univariate responses. Dense
  known sampling covariance with partial bivariate response rows remains
  unsupported.
  `miss_control(predictor = "model")` fits one explicit `mi()` missing
  predictor at a time in univariate Gaussian location models, with fixed-effect
  family-aware predictor models plus the grouped and structured Gaussian
  covariate routes.   Beta and zero-one-Beta `mi()` use the frozen 15-node
  Gauss-Legendre rule; U-shaped Beta (`mu` 0.02 or 0.10 with `sigma = 1`)
  still has an `integrate()` logLik error of about `1.64e-2` (refs #1476).
  The worse U-shaped case with Beta shapes `(0.13, 0.31)` and `y` near
  the 0 pole is about `0.54` log units (#1531 cites `1.6e-2`, which
  understates that pole case). A successful TMB fit now warns with
  class `drmTMB_mi_quadrature_inaccurate` when any `mi()` term's
  estimated missing-row Beta / zero-one-Beta prior mean is within
  `0.10` of 0 or 1 (15-node error `4.65e-3` at `mu = 0.10`, `sigma = 1`
  and `4.81e-3` at `mu = 0.02`, `sigma = 1`). Gamma `mi()` uses a posterior-mode
  sinh-mapped trapezoid rule on `log(x)` at every CV. Against a log-space
  `integrate()` reference the per-row logLik error is under `1e-4` for
  Gaussian responses at CV 0.05 to 2 (worst `2.5e-5`, near the mode at
  CV 2) and for Poisson responses at CV 0.2 to 2 with `y` = 0, 1, 4, 30.
  Refs #1532: the rule now takes twelve Newton steps and 81 nodes on
  `t` in `[-7, 4]`, and meets `1e-4` per row at CV 3 and 5 (Gaussian
  response, prior mean 1 to 30, `y` from the pole to the tail) and for a
  Poisson response with `exp(eta)` about `8e3` at the prior mean (CV 0.5 and
  1.5). The classed warning still fires at fitted CV `>= 3`; its threshold
  was set from the earlier five-step, 51-node measurements and has not been
  re-derived. Poisson, binomial, NB2, and beta response models separately
  support one fixed-effect binary `mi()` predictor when the response is
  complete. Beta-binomial masking requires a complete success/failure pair per
  observed row; cumulative-logit masking requires an ordered factor and every
  declared category among observed responses. Multiple missing predictors,
  non-binary missing predictors in non-Gaussian response models, grouped or
  structured non-Gaussian predictor models,
  transformed or interacted `mi()` terms, EM/profile engines, REML for
  explicit missing-data routes, simulation-based imputation summaries,
  response imputation, measurement-error models, and pigauto interoperability
  remain planned.
- Exact `biv_lognormal()` and `biv_student()` fit direct complete-pair models.
  Native ML `biv_lognormal()` also fits one matched labelled random-intercept
  block in `mu1` and `mu2`. A retained direct
  fixed-effect calibration ladder supports profile as the primary constant
  `rho12` interval within the tested `n = 100, 300, 1000` and
  `rho12 = 0, .5, .85` DGP; Wald/bootstrap coverage is reported only as a
  grid-specific comparator. The Student-t route has fixed-effect `mu1`/`mu2`,
  intercept-only Student-t scales, one shared intercept-only `nu > 2`, and
  intercept-only scatter/residual `rho12`. At finite `nu`, `rho12 = 0` is
  uncorrelated but dependent. Student-t random effects, structured effects
  in either family, scale/shape/correlation predictors, missing pairs,
  explicit weights, offsets, `meta_V`, `mi()`, and REML remain deferred.
  The Julia engine admits fixed-effect fits for both families. Interval
  calibration for lognormal random-intercept fits remains unassessed.
- Bivariate Gaussian location-scale-coscale models are implemented with `mu1`,
  `mu2`, `sigma1`, `sigma2`, and `rho12` formulas. The first group-level
  bivariate covariance slices are implemented for matching labelled
  random-intercept terms in `mu1`/`mu2`, `sigma1`/`sigma2`, and one or more
  same-response `mu`/`sigma` pairs such as `mu1` with `sigma1` and `mu2` with
  `sigma2` under separate labels. The same labelled
  random-intercept term can also be used in all four bivariate formulas to fit
  one ordinary q=4 location-scale covariance block with all six latent
  correlations. `check_drm()` reports a first q4 diagnostic for group
  replication, tiny component SDs, and near-boundary latent correlations.
  Matching q=4 and q=6 location blocks in `mu1` and `mu2` are also fitted with
  smoke artifact routing. The matching residual-scale q=2 intercept block,
  `sigma1 = ~ 1 + (1 | p | id)` with `sigma2 = ~ 1 + (1 | p | id)`, has smoke
  and recovery artifact routing (`biv_gaussian_q2_scale`). The matching
  residual-scale q=2 slope-only block,
  `sigma1 = ~ x + (0 + x | p | id)` with
  `sigma2 = ~ x + (0 + x | p | id)`, has smoke and recovery artifact routing
  (`biv_gaussian_q2_scale_slope`). These two scale blocks report direct scale
  SDs in `sdpars$sigma`; the scale-scale correlations are group-level
  `corpars$sigma` rows and are separate from residual `rho12`. Matching
  same-response q=2 location-scale slope-only blocks, such as
  `mu1 = y1 ~ x + (0 + x | p | id)` with
  `sigma1 = ~ x + (0 + x | p | id)`, are also fitted with smoke and recovery
  artifact routing (`biv_gaussian_mu_sigma_slope`). The 2026-06-06 local
  500-replicate formal audit for that route is diagnostic rather than
  promotion evidence because convergence/positive-Hessian rates were 0.856 and
  0.884 and all-replicate fixed-effect Wald coverage was 0.796-0.850. A
  follow-up hardening audit refit the 130 weak replicates with stronger
  controls and did not rescue any of them; all remained false-convergence,
  `pdHess = FALSE` fits. The already-converged interval-available fits had
  fixed-effect Wald coverage of 0.930-0.972, and endpoint profiles worked on
  two clean representative fits for `rho12`, both slope SDs, and the
  same-response correlation, but broad profile/bootstrap coverage remains
  unrun. Random effects in `rho12`
  and predictor-dependent q=4 phylogenetic or spatial correlations are still
  planned; residual `rho12` should not be interpreted as a phylogenetic,
  spatial, or group-level covariance parameter.
- Phylogenetic, coordinate-spatial, animal-model, and `relmat()` random slopes
  should stay staged behind recovery evidence. The first univariate Gaussian
  `mu` slope is fitted for each structured route as independent intercept and
  slope fields with no intercept-slope `corpair()` row. Multiple random factors
  should be separate additive blocks, not one enlarged cross-factor covariance
  model. A later coefficient-aware `corpair()` design may target the bivariate
  slope1-slope2 plasticity-syndrome case for the same covariate across
  responses.
- Matching intercept-only `phylo(1 | species, tree = tree)` terms are fitted
  in bivariate Gaussian `mu1` and `mu2` formulas. This first phylogenetic
  bivariate slice estimates two phylogenetic location SDs and one phylogenetic
  mean-mean correlation while keeping `sigma1`, `sigma2`, and residual `rho12`
  as fixed-effect distributional parameters. Matching labelled phylogenetic
  terms across `mu1`, `mu2`, `sigma1`, and `sigma2` fit the first constant q=4
  location-scale block. A CRAN-safe recovery test checks broad fixed-effect,
  SD, residual-correlation, finite-gradient, and q=4 diagnostic behavior, but
  the six q=4 correlation intervals are currently derived targets rather than
  direct profile-ready targets. `summary(fit)$covariance` reports the fitted
  phylogenetic variance and covariance point summaries, and `check_drm()`
  reports separate bivariate phylogenetic q=2 and q=4 covariance diagnostics
  for near-boundary `corpars$phylo` values, weak species replication, location
  SDs that are tiny relative to matching residual scales, and tiny log-`sigma`
  endpoint SDs in q=4 models. Family B direct structured-SD formulas such as
  `sd_phylo(species) ~ x_species` are implemented for univariate phylogenetic
  location models, and `sd_phylo1()` / `sd_phylo2()` are implemented for
  matching bivariate phylogenetic location models. Spatial direct-SD siblings
  remain planned. `check_drm()` reports species replication
  and the fitted species-level SD range for each univariate or bivariate
  `sd_phylo*()` direct-SD endpoint, but broad recovery grids across tree shape,
  predictor strength, and weak SD surfaces remain future validation work. The
  bivariate `sd_phylo1()` / `sd_phylo2()` path is implemented as a
  location-only response-specific direct-SD model; it is not a way to model
  residual `sigma1` / `sigma2` random-effect SDs or q=4 phylogenetic
  location-scale endpoint SDs. Native `REML = TRUE` admits, for phylogenetic
  structured effects: mean-side (`mu`/`mu1`/`mu2`) effects; a matched
  mean-and-scale q2 block (univariate `mu`+`sigma` with a `1 | p | id`
  correlation, supported with N >= 250 to identify and N >= 1000 for the
  loc-scale correlation, doc 221); a direct-SD phylo scale (`sd_phylo*() ~ x`);
  and the bivariate BLOCK-DIAGONAL location-scale layout (a phylo mean block
  independent of a phylo scale block, distinct labels such as `1 | p | id` on
  `mu` and `1 | ps | id` on `sigma`). The block-diagonal scale-side random
  phylo is identifiable WITH per-group replication (the replication ladder
  shows n_each >= 5 -> ~100% pdHess and biases -> 0 at n_tip >= 150); it
  collapses at 1 obs/species (pdHess FALSE, scale correlation -> boundary),
  where a fixed `sd_phylo*()` scale (Model A+) should be used instead.
  UNIVARIATE ordinary (non-phylo) sigma random effects are also admitted under
  REML (2026-07-08): a residual-scale random intercept `(1 | id)`, an independent
  random slope `(0 + x | id)`, and the correlated mu-sigma block `(1 | p | id)`.
  REML debiases the scale-side variance component with adequate within-group
  REPLICATION (n_each >= ~8; at n_each = 3 it underperforms ML -- weak
  identification). A BIVARIATE labelled scale-side sigma block `(1 | s | id)` on
  `sigma1`/`sigma2` is likewise admitted under REML (2026-07-08): both scale-RE SDs
  recover under ML and REML, REML at least as good, pdHess 1.00. UNIVARIATE
  scale-side STRUCTURED effects -- `sigma ~ spatial(...)`, `sigma ~ animal(...)`,
  `sigma ~ relmat(...)` -- are also admitted under REML (2026-07-08, C1): a recovery
  ladder debiases the scale-side intercept SD 400/400 across the three providers
  (bias -> 0 with the group count) and REML profile-CI coverage clears the small-`g`
  inference floor (>= 0.926 vs 0.91). Arc 1a also admits narrowly bounded pure-`mu`
  univariate `spatial()`/`animal()`/`relmat()` intercept and independent one-slope
  REML routes with constant residual scale and no sigma random effect. Their
  `inference_ready_with_caveats` evidence covers only the discrete tested domains;
  labelled or multiple slopes and matched `mu+sigma` remain rejected. Arc 1b-S1
  admits one bivariate exception at `point_fit_recovery`: matching labelled
  fixed-covariance `spatial(1 | p | site, coords = coords)` intercepts in `mu1`
  and `mu2`, with intercept-only `sigma1`, `sigma2`, and `rho12`, complete
  response pairs, unit weights, no known `meta_V()` covariance, and no
  additional ordinary random, direct-SD, or `corpair()` layer. Arc 1b-S2R adds
  one separate bivariate exception at `point_fit_recovery`: matching labelled
  `relmat(1 | p | id, K = K)` intercepts in `mu1` and `mu2`. Both formulas must
  use the same label, group ordering, and supplied covariance matrix `K`; the
  same intercept-only, complete-pair, unit-weight, and no-extra-layer boundaries
  apply. Its independent dense oracle and 2,400 retained Totoro attempts passed
  every predeclared recovery gate. Other bivariate spatial shapes, bivariate
  `animal()` routes, supplied-`Q` `relmat()` REML, slopes, q4+, and bivariate
  scale-side structured paths remain rejected; intervals and coverage are not
  claimed for either exact bivariate exception. The DENSE
  (unstructured) q4 phylogenetic location-scale block is ALSO admitted under REML
  (2026-07-08): the earlier "sign-flip" verdict is superseded -- the DGP-to-endpoint
  mapping is correct (a single nonzero DGP correlation lands on the right pair with
  the right sign), and the apparent flip was an under-powered fit whose variance
  component collapsed, leaving its correlations unidentified. With adequate
  information (n_tip >= ~200 AND per-species replication n_each >= ~10) the dense q4
  converges and recovers, and REML is STRICTLY better than ML there (higher
  pdHess/convergence rate, variance components debiased toward truth). At 1
  obs/species it still collapses -- use the block-diagonal layout or a fixed
  `sd_phylo*()` scale. Bivariate mean-scale (`mu`-`sigma`) random-effect correlations
  and q > 2 labelled LOCATION covariance blocks are likewise admitted under REML
  (REML consistently less biased than ML on the block SDs). UNLABELLED correlated
  residual-scale intercept-slope blocks (`sigma ~ x + (1 + x | id)`) are also
  implemented and admitted under REML (2026-07-08). Still NOT implemented (under ML
  or REML): LABELLED univariate residual-scale slope covariance blocks, and the
  labelled cross-formula `mu`-`sigma` SLOPE block (the remaining q12 mean-scale
  slope cross-correlation). Matching labelled `animal()` and `relmat()`
  known-matrix terms are fitted for bivariate Gaussian q=2 `mu1`/`mu2`
  location covariance and for constant all-four q=4 location-scale blocks when
  `A`/`Ainv` or `K`/`Q` is supplied. Those rows use `corpars$animal` or
  `corpars$relmat`, `corpairs()`, `summary()$covariance`, profile-target
  status, and known-relatedness diagnostics. Pedigree construction at scale,
  exact A-matrix animal and K/Q relmat q1 `sigma` one-slope routes are fitted
  and inference-ready with caveats. Pedigree/Ainv bridge marshalling, multiple
  or labelled animal/`relmat()` slopes, slope correlations,
  predictor-dependent structured `corpair()` regressions, and generic
  direct-SD grammar remain planned.
- A phylogenetic random field on the **scale** (the `sigma1` / `sigma2`
  log-scale endpoints, and therefore the scale-scale and mean-scale q=4
  phylogenetic correlations) is **weakly identified, not non-identified**, at
  approximately one observation per tip. A per-species dispersion has no
  within-species replication to separate it from residual noise, so the
  likelihood is nearly flat in that direction; plain ML can diverge or sit on a
  near-flat ridge (`convergence = 1`, `pdHess = FALSE`, and the tiny-endpoint-SD
  note in `check_drm()`). A prior or penalty is what makes the component
  estimable, which is why a Bayesian fit returns a bounded but prior-sensitive
  estimate (de Villemereuil & Nakagawa 2014; Nakagawa et al. 2025). The
  supported analysis at one record per species is the mean-side phylogenetic
  model with a fixed-effect `sigma ~ predictors` scale (two location SDs, the
  mean-mean phylogenetic correlation, and residual `rho12`). The scale-side
  phylogenetic block needs either within-species replication (about five to ten
  records per species) or an explicit penalty/prior (the planned
  `estimator = "penalized"` path, or a Bayesian fit with a prior-sensitivity
  analysis). `pdHess = FALSE` here is a Wald-inference warning, not a reason to
  discard the point fit.
  Direct DRM.jl q4 profile/bootstrap machinery is useful design evidence, but
  it is not a native TMB route or an R-via-Julia bridge claim. Current
  mission-control rows keep direct Julia interval status, known bootstrap
  undercoverage, and unevaluated drmTMB coverage as separate facts.
- `corpairs()` currently reports only correlations that are already fitted:
  residual bivariate `rho12` summaries and ordinary univariate Gaussian `mu`
  random-effect correlations, plus the implemented univariate `mu`/`sigma`
  mean-scale random-intercept correlation and bivariate `mu1`/`mu2`
  random-intercept, `sigma1`/`sigma2` random-intercept, and response-specific
  bivariate `mu`/`sigma` random-intercept correlations. It reports all six
  ordinary q=4 all-four bivariate random-intercept correlations when that block
  is fitted, and it also reports the fitted bivariate phylogenetic mean-mean
  correlation, the six phylogenetic q=4 endpoint correlations,
  coordinate-spatial q=2 and constant q=4 rows, and animal/`relmat()`
  known-matrix q=2 and constant q=4 rows when those blocks are fitted. For the
  first ordinary q=2 predictor-dependent
  `corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~ x`
  route, `corpairs()` reports the fitted mean, range, and number of group-level
  latent correlation values. Study-level correlation pairs remain planned.
- Singular endpoint-specific `corpair()` formula syntax is fitted for ordinary
  q=2 and phylogenetic q=2 `mu1`/`mu2` location-location routes. Spatial,
  location-scale, scale-scale, and q=4 predictor-dependent latent correlation
  regressions remain planned. The fitted phylogenetic
  `corpair(..., level = "phylogenetic") ~ w` route uses two independent unit
  phylogenetic fields and species-specific loadings, targets only the
  phylogenetic `mu1`-`mu2` location-location row, and reports modelled mean,
  range, and species counts through `corpairs()`. Phylogenetic location-scale
  and scale-scale correlation regressions require a q=4 contract and remain
  deferred. Use `rho12 = ~ x` for residual within-observation correlation. For
  fitted q=2 `corpair()` routes,
  `confint(fit, parm = "corpair(...)", newdata = ...)` can profile
  response-scale latent correlations at supplied group-level predictor rows,
  but `corpairs(conf.int = TRUE)` marks the summary row as
  `derived_interval_unavailable` because it reports a mean and range over groups.
- Internal q4 phylogenetic algebra, the hidden TMB prior probe, and the public
  bivariate Gaussian q=4 phylogenetic location-scale endpoint now use the same
  endpoint order. The ordinary grouped q4 location-scale block, `mu1`/`mu2`
  phylogenetic location slice, and constant phylogenetic q4 location-scale block
  are fitted. Constant coordinate-spatial, animal, and `relmat()` q=4
  location-scale blocks are also fitted first slices. Predictor-dependent
  structured correlations and direct profile intervals for q4 derived
  correlations remain planned.
- `summary()`, `predict_parameters()`, and `marginal_parameters()` expose
  fitted response-scale parameter summaries for interpretation. `summary()` can
  attach opt-in Wald intervals and direct profile intervals for profile-ready
  rows, including the first univariate and same-response bivariate `mu`/`sigma`,
  bivariate `mu1`/`mu2`, and bivariate `sigma1`/`sigma2` random-intercept
  correlations, plus the first bivariate phylogenetic `mu1`/`mu2` mean-mean
  correlation. Ordinary q4 unstructured-correlation rows are listed by
  `profile_targets()` but are not direct profile-ready targets yet because the
  optimized `theta_re_cov` coordinates are not pairwise atanh correlations.
  Interval-aware summaries now carry explicit `conf.status` values, and profile
  interval rows carry `profile.boundary` plus `profile.message`. Direct
  response-scale `summary()` parameter rows can report delta-method standard
  errors when `TMB::sdreport()` succeeds, but descriptive fitted ranges and
  derived variance ratios still do not have standard errors. The current
  boundary diagnostics are endpoint flags, not a full profile-shape classifier:
  one-sided intervals and automatic recovery from non-monotone profiles remain
  planned. `confint(fit, method = "bootstrap")` is now implemented for direct
  fitted-model targets with stored model data, including direct fixed-effect,
  scale, random-effect SD, random-effect correlation, and residual-correlation
  rows. It is a slower simulation-refit audit rather than a replacement for
  Wald or endpoint-profile intervals. A direct bootstrap row is
  `conf.status = "bootstrap"` only when at least `max(10, R %/% 2)` refits
  return a finite estimate for that target. Fewer retained refits are
  `bootstrap_unavailable`, with missing endpoints and a `profile.message`
  that states the used count, the attempted count, and the floor. `summary(fit, conf.int = TRUE,
  method = "bootstrap")`, `corpairs(fit, conf.int = TRUE,
  method = "bootstrap")`, `newdata` bootstrap intervals, and bootstrap
  intervals for derived targets remain unsupported. The first marginal helper
  computes
  unweighted plug-in means only; it does not yet compute uncertainty, standard
  errors, contrasts, plots, or full `emmeans`-style marginalisation.
- Univariate lognormal location-scale models are implemented for positive
  finite responses. `mu` and `sigma` are on the log-response scale, and
  ordinary unlabelled `mu` random intercepts and independent numeric slopes
  such as `(1 | id) + (0 + x | id)` are fitted. One complete-data ordinary
  unlabelled correlated intercept-slope block `(1 + x | id)` is also fitted
  at `point_fit_recovery` (`mc-0720`) under the design-17 Cholesky; it is not
  the independent-slope cell `mc-0380`. One ordinary log-`sigma`
  random intercept is also fitted; its exact Arc 4a ledger domain is
  inference-ready with caveats and mildly anti-conservative coverage. The
  `mu` and `sigma` random-effect routes must be fitted separately; combining
  them is rejected.
  Arc 3a fits one recovery-grade unlabelled q1 `phylo()` or `relmat()` intercept using `K` or `Q` in `mu`.
  Labelled slopes, other structured routes,
  `sigma` structure, joint `mu`/`sigma`, simultaneous structured providers, spatial/animal,
  REML, missing-response for the correlated wedge, and interval validation
  beyond the stated designs remain open.
- Univariate Student-t location-scale-shape models are implemented for robust
  continuous responses, including fixed-effect `mu`, `sigma`, and `nu` formulas
  plus ordinary unlabelled `mu` random intercepts and independent numeric
  slopes. One row-specific Q-Series v1.0 local fit-only gate also fits
  `nu ~ phylo(1 | id, tree = tree)` and exposes extractors, but it has no
  interval, coverage, or broad shape-support claim. Student-t `nu` otherwise
  remains a fixed-effect tail-shape parameter; random effects in `sigma` or
  `nu`, skew-t shape random effects, correlated Student-t slopes beyond one
  complete-data unlabelled `(1 + x | id)` block in `mu`, and latent
  ID-level skewness syntax such as `skew(id) ~ x` are not yet implemented.
- Univariate skew-normal location-scale-shape models are implemented for
  residual asymmetry with `family = skew_normal()`.
  Public `mu` is the response mean, public `sigma` is the response standard
  deviation, and `nu` is residual slant on the identity scale. Ordinary
  unlabelled `mu` random intercepts and independent numeric slopes are fitted.
  Arc 4c promotes the exact independent-slope ledger cell to
  `inference_ready_with_caveats` for true SD 0.50 and M>=16 from a retained
  1,200-attempt-per-M profile-coverage campaign; this is not `supported` and
  does not generalise beyond that design. Random effects in `sigma` or `nu`,
  correlated or labelled `mu` slopes, `sd(group)` scale formulae, known
  sampling covariance, structured effects, bivariate skew-normal models,
  residual `rho12`, latent `skew(id)` syntax, and `skew` aliases are not yet
  implemented.
- Univariate Gamma mean-CV models are implemented for positive finite responses
  with `family = Gamma(link = "log")`. `mu` is the response mean and `sigma` is
  the coefficient of variation, and ordinary unlabelled `mu` random intercepts
  and independent numeric slopes such as `(1 | id) + (0 + x | id)` are fitted.
  One ordinary log-`sigma` random intercept is fitted at point-recovery grade.
  The `mu` and `sigma` random-effect routes must be fitted separately;
  combining them is rejected.
  The existing `relmat()` intercept/one-slope route remains recovery grade.
  Arc 3a also fits one recovery-grade unlabelled q1 `phylo()` intercept in `mu`.
  Native TMB also admits one unlabelled ordinary intercept `(1 | g)` beside one
  unlabelled q1 `animal()`, `phylo()` or `spatial()` intercept, with or without
  `sd()` formulas, for complete responses and fixed `sigma`; the evidence is a
  dense Laplace oracle on one fixture seed per provider, with no calibration and
  no Julia parity
  (`tests/testthat/test-gamma-iid-structured-sd-regression.R`).
  Non-log Gamma links, new-route slopes,
  labels, `sigma` structure, joint `mu`/`sigma`, other simultaneous structured
  providers and other spatial/animal shapes, REML, intervals/coverage, and
  bivariate or mixed Gamma remain rejected.
  Foreign zero-inflated, hurdle, or truncated stats `family` objects such as
  `glmmTMB::ziGamma()` are refused rather than silently fitted as
  `Gamma(link = "log")` (#1716).
- Fixed-effect univariate Poisson mean models are implemented for
  non-negative integer counts with `family = poisson(link = "log")`.
  The `mu` formula supports standard R exposure offsets such as
  `offset(log(trap_nights))`. Ordinary unlabelled `mu` random intercepts and
  independent numeric slopes such as `(1 | id) + (0 + x | id)` are implemented
  for non-zero-inflated Poisson models and enter the log-mean predictor.
  Zero-inflated Poisson models are implemented by
  adding `zi ~ predictors`; here `mu` is the conditional count mean and `zi` is
  the structural-zero probability. One row-specific Q-Series v1.0 local
  fit-only gate also fits `zi ~ spatial(1 | id, coords = coords)` and exposes
  extractors, but it has no interval, coverage, or broad inflation-support
  claim. Other `zi` random effects and `mu` random effects in the
  zero-inflated route remain planned and now error with zero-inflation-specific
  boundary messages. There is no modelled `sigma`
  parameter. The first structured count routes are fitted for one unlabelled
  q=1 `phylo()`, `spatial()`, `animal()`, or `relmat()` intercept in ordinary
  Poisson `mu`. One complete-data unlabelled ordinary `(1 + x | g)` Poisson
  block is `point_fit_recovery` (`mc-0718`) under the design-17 Cholesky;
  it is not an interval or coverage claim. Overdispersion, labelled ordinary
  Poisson covariance blocks, known sampling covariance, structured count
  slopes beyond the existing labelled q2 point-fits, zero-inflated structured
  effects beyond the exact Poisson spatial `zi` local-fit gate, simultaneous
  structured types within Poisson, and bivariate or mixed Poisson models remain
  planned.
- Fixed-effect univariate negative-binomial 2 mean-dispersion models are
  implemented for overdispersed counts with `family = nbinom2()`. `mu` is the
  count mean and `sigma` is an overdispersion scale in
  `Var(y) = mu + sigma^2 * mu^2`; it is not a residual standard deviation or
  NB size parameter. The `mu` formula supports standard R exposure offsets
  such as `offset(log(trap_nights))`. Zero-inflated NB2 models are implemented
  by adding `zi ~ predictors`; here `mu` and `sigma` describe the conditional
  count component and `zi` is the structural-zero probability. Zero-truncated NB2
  models are implemented with `family = truncated_nbinom2()` for positive
  counts; here `mu` and `sigma` describe the untruncated count component and
  `fitted()` returns the conditional positive-count mean. Hurdle NB2 models
  are implemented by adding `hu ~ predictors`; `hu` is the hurdle-zero
  probability and nonzero counts come from the zero-truncated NB2 component.
  Ordinary non-zero-inflated NB2 `mu` random intercepts and independent numeric
  slopes, one complete-data unlabelled ordinary `(1 + x | g)` NB2 block at
  `point_fit_recovery` (`mc-0719`) under the same design-17 Cholesky as Poisson,
  the first ordinary NB2 log-`sigma` random intercept, and ordinary
  zero-truncated NB2 `mu` random intercepts and independent numeric slopes are
  fitted. `mc-0719` is not an interval or coverage claim and is not the
  independent-slope cell `mc-0402`. Apart from the exact Poisson spatial `zi`, Poisson fixed-`zi` spatial
  `mu`, NB2 fixed-`zi` spatial `mu`, and truncated-NB2 hurdle
  `hu ~ relmat(1 | id, Q = Q)` local
  fit-only gates, random effects in `zi`, `hu`, or the count-side `mu` path of
  zero-inflated or hurdle models are not implemented yet, and cross-parameter
  covariance among count, dispersion, inflation, hurdle, or shape random
  effects remains future work. Ordinary Poisson/NB2 fit q=1
  `phylo()`, `spatial()`, `animal()`, or `relmat()` structured `mu`
  intercept-plus-one-slope routes on the log-mean scale; ordinary NB2 separately
  fits exact q=1 structured `sigma` intercept-plus-one-slope routes for those
  four providers at recovery grade. Pure, multiple, or labelled structured
  slopes, richer structured `sigma`, labelled count covariance, zero-inflated
  or hurdle structured effects beyond the exact
  Poisson spatial `zi`, Poisson fixed-`zi` spatial `mu`, NB2 fixed-`zi`
  spatial `mu`, and truncated-NB2
  relmat `hu` local-fit gates, known sampling covariance, correlated
  zero-truncated slopes, and bivariate or mixed
  negative-binomial models are not yet implemented.
- Univariate cumulative-logit ordinal models are implemented for ordered
  responses with `family = cumulative_logit()`. The routine path supports a
  `mu` location formula, ordered cutpoints, a fixed latent logistic scale, and
  ordinary `mu` random intercepts or independent numeric slopes. The public
  `mc-0227` independent-slope cell uses ML-Laplace and remains point-fit-
  recovery only; its retained M>=80 O3 study is package-private technical
  evidence with no public interval or reporting permission. One row-specific q=1
  `mu ~ phylo(1 | id, tree = tree)` intercept is
  also fitted at local point-fit/extractor grade. Correlated or labelled
  ordinary slopes, other structured providers, interval/coverage promotion for
  the phylogenetic gate, ordinal `sigma` or discrimination formulas, known
  sampling covariance, bivariate or mixed ordinal models, and non-logit ordinal
  links are not yet implemented.
- Fixed-effect univariate beta-binomial models are implemented for counted
  successes and failures with `family = beta_binomial()`. The first path
  supports `cbind(successes, failures)` responses, fixed-effect `sigma`
  formulas, known trial totals from row sums, and ordinary unlabelled `mu`
  random intercepts and independent numeric slopes. One unlabelled q1
  `phylo()` or `relmat()` intercept is admitted on `mu`; `phylo()` combines with
  ordinary `mu` terms and `relmat()` with one ordinary intercept and complete
  responses. No SD formula is fitted next to `phylo()` or `relmat()`, including
  one for the ordinary effect. There are no
  structured slopes, labelled structured blocks, spatial terms, correlated
  beta-binomial slopes, known sampling covariance, bivariate or mixed
  beta-binomial models, or successes/trials response alias. Native TMB also
  admits one ordinary `sigma` random intercept or independent numeric slope
  with fixed-effect `mu`. For continuous proportions with exact
  boundaries, `zero_one_beta()` implements fixed-effect `zoi` and `coi`.
  Exact ordinary ML point-fit-only exceptions additionally admit one `zoi`
  random intercept, one same-raw-symbol slope
  `zoi ~ x + (0 + x | id)`, one `coi ~ 1 + (1 | id)` random intercept, or one
  matching-raw-symbol `coi ~ x + (0 + x | id)` random slope. The `coi`
  evidence is limited to population-level point recovery at `M = 64` with 50
  observations per group; conditional modes can be weak in groups with sparse
  observed atoms or weak boundary-row predictor spread. Direct profiles,
  intervals, coverage, other atom shapes, transformed or mismatched slopes,
  and covariance among bounded-response distributional parameters remain
  unavailable. Beta-binomial evidence does
  not promote plain binomial interval calibration.
- Univariate Bernoulli/binomial logit models are implemented with
  `family = stats::binomial(link = "logit")`. The first path supports explicit
  0/1 event indicators and `cbind(successes, failures)` responses, stores
  trial totals from row sums, includes the binomial normalizing constant for
  `stats::glm()` log-likelihood, AIC, and BIC parity, and has no public
  `sigma`. Ordinary `mu` random intercepts and independent numeric slopes are
  fitted first slices. One complete-data native-TMB unlabelled correlated
  intercept-slope block `(1 + x | g)` recovers `sd0`, `sd1`, and group-level
  `rho_re` at `point_fit_recovery` in capability cell `mc-0717`; that cell is
  not the independent-slope cell `mc-0061`. A slope predictor that is constant
  within every group is rejected before the fit because `sd1` and `rho_re` are
  unidentified. The exact independent-slope domain in
  `mc-0061` is inference-ready with caveats; it does not authorize the correlated
  block, REML, missing-response, labelled, or mixed `(1 | g) + (1 + x | g)`
  neighbours. Non-logit links, factor response ordering, proportions plus
  `weights`, `weights = trials`, labelled or multiple correlated random slopes, structured effects,
  bivariate or mixed responses, and random-effect or structured
  `engine = "julia"` binomial remain unsupported. The Julia engine admits
  fixed-effect binomial only.
  Experimental `estimator = "mspl"` is narrower still: one q=1 or q=2 ordinary
  block, full-rank dense fixed design, finite offsets, and positive integer
  frequency weights. Its point estimates and predictions are locally tested;
  likelihood inference, Wald uncertainty, profiles, intervals, recovery,
  coverage, REML, and missing-response integration remain unavailable or unclaimed.
- Phylogenetic random effects are implemented for univariate Gaussian `mu` and
  `sigma` intercepts, matching univariate `mu`/`sigma` structured correlations,
  one numeric univariate Gaussian `mu` slope, matching bivariate Gaussian
  `mu1`/`mu2` location covariance, constant q=4 location-scale blocks, direct
  `sd_phylo*()` surfaces, q=2 phylogenetic `corpair()` regression, and ordinary
  Poisson q=1 `mu` intercepts. The tree must be an ultrametric `phylo` object
  with positive branch lengths, and every observed species must match a tip
  label. Observed species are the labels on rows that enter the fit. A
  `phylo()` fit warns and names a species that is not in the tree when its rows
  are dropped for a missing response; a species only on a row dropped for
  another incomplete input is dropped without a warning.
- `phylo_interaction(1 | partner1:partner2, tree1 = tree1, tree2 = tree2)`
  is fitted as one q=1 pair-level phylogenetic field for univariate Gaussian
  `mu` and ordinary Poisson/NB2 `mu`. It does not yet combine with separate
  partner main phylogenies, binary/Bernoulli incidence families, structured
  pair slopes, labelled count covariance, or simultaneous layers involving
  `phylo_interaction()`.
  Independent pair effects should use ordinary random effects with a
  precomputed pair column.
- Animal-model and generic known-relatedness structured effects have fitted
  Gaussian slices for `animal(1 | id, pedigree = pedigree)`,
  `animal(1 | id, A = A)`, `animal(1 | id, Ainv = Ainv)`,
  `relmat(1 | id, K = K)`, and `relmat(1 | id, Q = Q)` in `mu` and/or
  `sigma`; one numeric univariate Gaussian `mu` slope; the exact A-matrix
  animal and K/Q relmat q1 `sigma` one-slope routes; matching labelled
  bivariate q=2 `mu1`/`mu2` location covariance; and constant all-four q=4
  location-scale blocks. The exact sigma slopes are inference-ready with
  caveats. Pedigree/Ainv bridge marshalling, sparse large-pedigree construction,
  multiple or labelled structured slopes, slope correlations, predictor-dependent
  `corpair()` regression, non-Gaussian animal/relmat effects outside the exact
  Poisson/NB2 `mu`, NB2 `sigma`, beta animal, Gamma relmat, and truncated-NB2
  relmat `hu` gates, and generic direct-SD grammar remain planned. These
  relatedness inputs are
  distinct from meta-analysis `meta_V(V = V)`, which supplies known sampling
  covariance.
- Structured-effect markers outside the fitted paths, such as
  multiple or labelled structured slopes,
  predictor-dependent q=4 correlations, and non-Gaussian structured effects
  outside the exact row-specific gates in the live ledger are parsed and
  rejected clearly, but they are not yet routed into fitted likelihoods. The
  separate fixed-kappa `spatial(1 | site, mesh = mesh)` Gaussian `mu` intercept
  is fitted at `point_fit_recovery` for the exact tested fixed-domain
  `n = 128, 256` designs; the retained `n = 64` rung failed, and intervals,
  coverage, range, and broader mesh models remain unclaimed. The
  coordinate-based spatial paths,
  `spatial(1 | site, coords = coords)` and
  `spatial(1 + x | site, coords = coords)`, are fitted for univariate Gaussian
  `mu`; matching labelled bivariate `mu1`/`mu2`
  `spatial(1 | p | site, coords = coords)` terms fit the first q=2 spatial
  location covariance; and matching labelled all-four terms fit the constant
  q=4 spatial location-scale block. They are not the scalable mesh/SPDE route.
  The mesh/SPDE design and evidence gates are recorded in
  `docs/design/09-phylogenetic-and-spatial-speed.md`, while spatial slope
  correlations, spatial direct-SD surfaces, spatial `corpair()` regressions,
  pure, multiple, or labelled count spatial slopes, and zero-inflated spatial effects beyond the
  exact Poisson spatial `zi`, Poisson fixed-`zi` spatial `mu`, and NB2
  fixed-`zi` spatial `mu` local-fit gates
  remain planned.
- Except for ordinary Poisson/NB2 q=1 `mu` routes; the exact recovery-grade NB2
  q=1 `sigma` intercept-plus-one-slope routes; the recovery-grade truncated-NB2
  `hu ~ relmat(1 | id, K = K)` or `hu ~ relmat(1 | id, Q = Q)` intercept,
  Gamma `mu ~ relmat(1 + x | id, K = K)`, beta
  `mu ~ animal(1 + x | id, pedigree = ped)` and `sigma ~
  animal(1 | id, pedigree = ped)`, the exact recovery-only Beta
  `mu ~ phylo(1 | id, tree = tree)` intercept at tested `g = 1024, m = 4`,
  and Student-t `mu ~ spatial(1 + x | id,
  coords = coords)` routes; the Arc 3a Gamma
  `mu ~ phylo(1 | id, tree = tree)` and lognormal
  `mu ~ phylo(1 | id, tree = tree)`, `mu ~ relmat(1 | id, K = K)`, or
  `mu ~ relmat(1 | id, Q = Q)`
  intercepts; and the row-specific Student-t `nu ~ phylo(1 | id,
  tree = tree)`, cumulative-logit `mu ~ phylo(1 | id, tree = tree)`,
  zero-inflated Poisson `zi ~ spatial(1 | id, coords = coords)`, zero-inflated
  Poisson fixed-`zi` `mu ~ spatial(1 | id, coords = coords)`, and zero-inflated
  NB2 fixed-`zi` `mu ~ spatial(1 | id, coords = coords)` local-fit
  gates; and the recovery-only crossed NB2 `mu ~ spatial(1 | site, coords =
  coords) + relmat(1 | id, Q = Q)` two-provider route, non-Gaussian structured
  random effects are not implemented. `phylo()`,
  `spatial()`, `animal()`, and `relmat()` markers outside those exact routes
  now error in non-Gaussian models with a structured non-Gaussian boundary.
  The Beta exception is not a universal `g >= 1024` threshold: `g = 256` and
  `g = 512` recovery gates held, family `sigma` stays fixed-effect-only, and
  Beta phylogenetic random-effect slopes, labels/q2+, direct latent-`sd()` regression beyond
  the exact q1 phylogenetic location-SD route, and other untested Beta SD forms
  remain deferred. The q1 exception has profile-interval coverage evidence at
  `g = 1024, m = 4` with mild anti-conservatism in the worst arm; it does not
  establish nominal coverage or generalize to other designs.
  The exact Poisson labelled-scalar spatial count route
  `mu ~ spatial(1 | p | site, coords = coords)` also fits locally, but it is
  not q2/q4 covariance support. Beyond the exact exceptions above, pure,
  multiple, or labelled count structured slopes outside the exact ordinary
  Poisson q=2 intercept--slope routes for `phylo()`, `spatial()`, `animal()`,
  and `relmat()`, labelled q=4+ count covariance, simultaneous structured count types beyond that exact crossed
  NB2 `mu` gate, bounded, ordinal, shape,
  inflation, hurdle, and one-inflation structured effects need ordinary
  family-specific random-effect recovery and interval evidence before entering
  the fitted surface.
- `nbinom2()` structured `sigma` intercept-plus-one-slope terms
  (`sigma ~ phylo(1 + x | id, tree = tree)`, `spatial(...)`, `animal(...)`,
  `relmat(...)`) correctly target the scale predictor `log_sigma` as of 0.4.0.
  Earlier versions carried a routing bug that applied the structured
  contribution to the mean predictor `eta_mu` instead (`model_type == 7` lacked
  the `phylo_mu_dpar == 1` branch that the beta-family route at
  `src/drmTMB.cpp:2631-2643` uses), so a `sigma ~ phylo(...)` fit was numerically
  identical to a mean-phylo fit even though the reported SD was labelled
  `*_sigma`; 0.4.0 mirrors the beta dispatch in `model_type == 7`. These four
  rows are **recovery-grade only**: point-fit recovery is verified
  (`tests/testthat/test-nbinom2-sigma-structured-recovery.R` — a scale-DGP
  logLik gain with fitted-`sigma`-vs-truth correlation, plus a mean-DGP mis-wire
  regression guard), but intervals, coverage, and `supported` status remain out
  of scope.
- **Cross-platform reproducibility of recovery-grade structured routes.** The
  near-boundary optimizations these routes use — `nbinom2()`
  `sigma ~ phylo(1 + x | id)` dispersion structure, and REML q2 matched
  mean-and-scale phylogenetic location-scale blocks — are ill-conditioned near
  the variance boundary, so the optimizer can select a different local optimum or
  return a different convergence code across BLAS/LAPACK builds
  (macOS / Linux / Windows). A tight cross-platform assertion (exact
  `convergence == 0L`, or a delta-logLik threshold) is therefore not reproducible.
  Recovery is validated on the reference platform;
  `tests/testthat/test-nbinom2-sigma-structured-recovery.R` and
  `test-reml-phylo-location.R` are gated with `skip_fragile_recovery()` (skipped
  on CI by default, opt in with `DRMTMB_RUN_FRAGILE_RECOVERY=1`) so the
  release-tag full-OS-matrix check is not red on these recovery-grade
  diagnostics. This is a property of the estimator near the boundary, not a
  defect in the shipped fixed-effect / inference-ready surface.
  For the nbinom2 file specifically, the gate stays until Windows is
  measured. The cross-platform failure in #1444 is resolved: it was the TEST
  DATA, not the optimizer. `MASS::mvrnorm()` draws through `eigen()`, so the
  same seed gave different data on macOS and Linux; the generator now draws
  through `chol()`, and data and fitted gains are identical on both platforms
  over 32 seeds per case.
- Internal phylogenetic tree validation, dense Brownian covariance comparators,
  sparse augmented Brownian precision helpers, pure-R prior checks, hidden TMB
  prior parity checks, and fitted univariate Gaussian `mu` simulation tests now
  exist.
- The TMB template currently supports fixed effects, univariate Gaussian `mu`
  random intercepts, numeric random-slope terms, ordinary correlated
  intercept-slope blocks with optional covariance-block labels, univariate
  Gaussian residual-scale random intercepts, independent random slopes, and
  unlabelled ordinary correlated slope blocks in `sigma`, the first labelled
  univariate `mu`/`sigma` random-intercept
  covariance block, phylogenetic location and residual-scale structured
  intercepts, one-slope structured `mu` paths, q1 structured `sigma` one-slope
  paths, q=2 and q=4 structured
  covariance slices, first-slice known-relatedness Gaussian intercepts,
  plus one or more unlabelled Gaussian `mu` random-intercept scale formulae
  through `sd(group) ~ x_group`, matched labelled bivariate Gaussian
  `mu1`/`mu2` intercept and slope-only covariance blocks, matched labelled
  bivariate Gaussian `sigma1`/`sigma2` intercept and slope-only covariance
  blocks, response-specific `mu`/`sigma` random-intercept covariance blocks, and
  univariate Student-t models with fixed-effect `mu`,
  `sigma`, and `nu` plus ordinary unlabelled `mu` random intercepts and
  independent numeric slopes, plus the row-specific local fit-only Student-t
  `nu ~ phylo(1 | id, tree = tree)` gate.
  It also supports univariate lognormal models with `mu` and `sigma` on the
  log-response scale, univariate Gamma mean-CV models with positive response
  mean `mu` and coefficient of variation `sigma`, ordinary unlabelled
  zero-truncated NB2/lognormal/Gamma/beta/beta-binomial `mu` random intercepts
  and independent numeric slopes, univariate
  beta mean-scale models for strict `(0, 1)` proportions, fixed-effect univariate
  Poisson mean models, fixed-effect
  univariate negative-binomial 2 mean-dispersion models, zero-inflated variants
  for Poisson and NB2 through `zi ~ predictors`, a zero-truncated NB2 path for
  positive counts, a hurdle NB2 path through `hu ~ predictors`, a
  row-specific diagnostic-only zero-inflated Poisson
  `zi ~ spatial(1 | id, coords = coords)` gate, a row-specific diagnostic-only
  zero-inflated Poisson fixed-`zi`
  `mu ~ spatial(1 | id, coords = coords)` gate, a row-specific diagnostic-only
  zero-inflated NB2 fixed-`zi`
  `mu ~ spatial(1 | id, coords = coords)` gate, a fixed-effect univariate
  cumulative-logit ordinal path, and a fixed-effect univariate beta-binomial
  path.
- Cross-formula labelled covariance sharing beyond the implemented univariate
  intercept-only `mu`/`sigma` blocks, the first same-parameter bivariate
  intercept blocks, same-response bivariate `mu`/`sigma` pairs, and the ordinary
  all-four bivariate q4 intercept block plus the matching q4 and q6 bivariate
  location blocks, matching q2 bivariate `sigma1`/`sigma2` slope-only block,
  and matching same-response bivariate `mu`/`sigma` random-slope covariance,
  labelled or cross-formula residual-scale random-slope blocks, slope-specific
  random-effect scale targets, labelled-block random-effect
  scale targets, bivariate random-effect scale targets, Student-t `sigma` or `nu` random effects beyond the exact
  row-specific phylo `nu` gate, Student-t known-covariance
  models, broad Student-t phylogenetic models, richer bivariate Student-t
  models beyond the exact fixed-effect shared-`nu` source slice,
  labelled, mixed or multi-slope correlated blocks for Student-t, Gamma, beta,
  beta-binomial, zero-one beta and lognormal beyond one complete-data
  unlabelled `(1 + x | id)` block in `mu`,
  lognormal/Gamma `sigma` slopes, labelled or combined `sigma` random effects,
  beta/beta-binomial `sigma` random effects beyond the exact beta q1
  `sigma ~ animal()` intercept gate,
  lognormal/Gamma/beta/beta-binomial structured-effect models beyond the exact
  Arc 3a Gamma-phylo and lognormal-phylo/relmat q1 `mu` intercepts,
  Gamma-relatedness, and beta-animal point/recovery gates,
  beta exact-boundary mass, ordinal scale or discrimination models,
  count covariance labels and correlated count slopes, count hurdle or
  zero-inflation with random effects or structured effects beyond the exact
  Poisson spatial `zi`, Poisson fixed-`zi` spatial `mu`, truncated-NB2
  relatedness `hu`, and NB2 fixed-`zi` spatial `mu` local-fit gates,
  non-Gaussian structured routes beyond the ordinary Poisson/NB2 q=1 `mu`
  intercept slices for `phylo()`, `spatial()`, `animal()`, and `relmat()` and
  beyond the exact NB2 structured-`sigma`, Student-t phylo `nu`, Student-t
  spatial `mu`, Gamma relatedness `mu`, beta animal `mu`/`sigma`, ordinal phylo
  `mu`, Arc 3a Gamma phylogenetic `mu` and lognormal phylogenetic/relatedness
  `mu`, Poisson spatial `zi`, Poisson fixed-`zi` spatial `mu`, truncated-NB2
  relatedness `hu`, and NB2 fixed-`zi` spatial `mu` row-specific evidence
  gates,
  and additional non-Gaussian families beyond the first Student-t, skew-normal,
  lognormal, Gamma, beta, beta-binomial, Poisson, negative-binomial,
  zero-inflated, zero-truncated, and hurdle paths are planned but not yet
  implemented.
- Users should not substitute `sigma ~ x + (1 | id)` for `sd(id) ~ x_group`
  unless their scientific question is residual variability rather than
  among-group variation in the mean model.
- Sparse or block-sparse known sampling covariance for large meta-analysis and
  spatial workloads is planned but not yet implemented. The first sparse
  phylogenetic routes are implemented for univariate Gaussian `mu` random
  intercepts and matching bivariate Gaussian `mu1`/`mu2` random intercepts.
- `weights =` is implemented as ordinary likelihood weights: one
  non-negative finite weight per observation for univariate models, and one
  weight per complete response pair for bivariate models. Known sampling
  covariance remains `meta_V(V = V)`, not `weights`. Full dense
  `meta_V(V = V)` covariance paths currently reject non-unit weights because
  they are joint MVN likelihood blocks; deprecated `meta_known_V(V = V)` remains
  a compatibility alias. `REML = TRUE` is available for univariate Gaussian
  known-`V` fits only inside the current intercept-only `sigma` REML boundary.
- **Distributional-adequacy diagnostic scope.** `residuals(fit, type =
  "quantile")`, `worm_plot()`, and `qq_plot()` (#747) and
  `predict(type = "quantile")`/`exceedance()`/`centile_chart()`/plug-in
  intervals (#748) are built on a per-family `{d,p,q}` foundation
  (`fitted_distribution()`) promoted to `status = "reference"` for all 18
  fitted families, but the diagnostic has a narrower detection scope than
  "checks the model." A 400-seed gated campaign across all 18 families
  (tweedie: 99 of 400 seeds locally, 66/99 dispersion-arm non-convergence,
  full run deferred to Totoro)
  (`docs/dev-log/simulation-artifacts/2026-07-12-dg3-power-arm-gated/`,
  `summary-gated-full.tsv`) confirms type-I error at or below the nominal
  rate under a correctly specified fit (0.0025-0.025 at alpha = 0.05; the
  underlying KS+PIT statistic is conservative, so power is understated, not
  overstated). It reliably **detects** distributional shape/atom
  mis-specification a family cannot reabsorb through its own free
  parameters -- heavy tails fit as Gaussian, overdispersion or
  zero-inflation ignored by a family with no free dispersion parameter,
  ignored truncation, a missing zero/one atom -- with gated power >= 0.8 at
  n = 300-400 per arm (commonly 0.9-1.0). It has a genuine **structural
  blind spot**: a mis-specification that a fitted family's own free
  nuisance/dispersion/inflation parameter absorbs leaves the fitted-model
  residual marginally N(0,1) and is **not detectable** here -- for example
  heteroscedasticity absorbed by Student-t `nu` (power 0.035 at n = 300,
  versus 1.0 for the same heteroscedasticity under Gaussian, which has no
  absorbing parameter), missing zero-inflation absorbed by `nbinom2`
  `sigma` (power 0.035, versus 0.9625 under Poisson), a family's own
  constant dispersion parameter partially soaking up a truly
  covariate-varying dispersion (`beta_binomial`/`truncated_nbinom2`/
  `tweedie`: power 0.01-0.14, versus 0.81-1.0 for the same mis-specification
  in Gamma/beta/lognormal, which lack a matching absorbing structure), and
  zero-inflation/hurdle/zero-one-inflation *mechanism* mis-specification (a
  constant inflation probability fit when it truly varies with a covariate),
  which largely re-converges to the type-I rate regardless of sample size
  (tested to n = 3000: power stays at or below about 0.11 for
  `zi_nbinom2`/`zi_poisson`, flat at or below about 0.025 for
  `hurdle_nbinom2`/`zero_one_beta`). A mean-structure diagnostic, not this
  one, is what catches an absorbed mis-specification. Separately,
  `gamma`-vs-`lognormal` wrong-family detection is sample-size limited
  rather than structurally blind: power rises from about 0.19 at n = 300 to
  0.79 at n = 1000 and 1.0 at n = 3000, so that specific mis-specification
  needs n well above 1000 to be reliably caught. Throughout: adequacy is
  worded "no detectable departure", never "adequate"; residuals and centile
  outputs are fixed-effect-only (conditional on the fixed-effect prediction
  for random-effect or structured fits, not marginal); plug-in intervals
  carry `attr(., "calibrated") <- FALSE` and do not propagate `theta_hat`
  uncertainty; and a distributional-output/adequacy tick never changes or
  implies anything about a family's own inference-tier status (e.g.
  skew-normal's `diagnostic_hold` fit-quality status is unaffected by its
  DG2/DG3 promotion) -- see `tests/testthat/test-dg-firewall.R`. Calibrated
  coverage (DG4/DG5), uncertainty beyond `theta_hat`, random-effect/
  structured residual adequacy, and bivariate joint (non-marginal) outputs
  are separately authorized future work.
- `engine = "julia"` on Ubuntu with official Julia 1.12.x and CRAN
  JuliaCall 0.17.6 can SIGSEGV during `install_dependency.jl` (exit 139)
  when the apt R wrapper prefers system libunwind over Julia's
  (JuliaCall#238; sweep-oct16/t5, t7). drmTMB now preloads Julia's bundled
  `libunwind` before `julia_setup()`. A
  remaining crash is a classed `drmTMB_julia_host_setup_error`, not a
  silent host death, when the subprocess failure is catchable. In-process
  SIGSEGV still cannot be caught; start R with `LD_PRELOAD` on Julia's
  `libunwind.so.8` or use conda-forge Julia if the preload is not enough.
  This is a host-library fence, not a model-route fence.
- The first large-data storage controls are implemented through
  `drm_control(keep_data = FALSE, keep_model_frame = FALSE, keep_tmb_object = FALSE)`,
  including nested model-frame caches for direct-SD and fitted q=2
  `corpair()` models. Current fits still build ordinary R model frames and
  dense fixed-effect model matrices before optimization. Before claiming
  readiness for millions of rows, `drmTMB` still needs broader sparse
  fixed-effect matrices where appropriate, broader aggregation paths for
  repeated Gaussian rows, and repeated large phylogenetic benchmark runs beyond
  the initial optional harness in
  `bench/large-phylo-location.R`.
- `anova()` on a Poisson fit versus a nested NB2 fit, and on a model that
  adds one random-effect SD, reports the Self–Liang / Stram–Lee 50:50
  chi-bar p-value by default. That mixture is conservative when there are
  few groups: type-I at α = 0.05 is at most 5% and has no lower bound. On
  the t10 500-rep grids the recorded chi-bar rates were 3.0% (NB2 vs
  Poisson, n = 250) and 3.4% (`(1 | g)`, G = 25, m = 12), because 55–59%
  of likelihood-ratio statistics sat on the χ²₀ atom. Those rates are
  expected for the default. `anova(..., test = "bootstrap")` and
  `drm_lrtest(..., test = "bootstrap")` simulate from the reduced fit and
  return a finite-sample p-value with `nsim`, `seed`, and the number of
  failed refits. On the same t10 500-rep grids with `nsim = 99`,
  bootstrap type-I at `p < 0.05` was 3.8% (NB2) and 3.0% (`(1 | g)`);
  the Davison–Hinkley 5% reading `p <= 0.05` was 4.8% on NB2 and 3.0%
  on RE. At the default `nsim = 199` (same draws, 18 Oct 2026 rerun),
  `p < 0.05` was 4.2% on both cells (21/500 each). Julia `lrtest` still reports naive χ² unless
  `test = :bootstrap` is passed; call `lrt_boundary(..., q = 1)` for the
  chi-bar p-value (#1557, #1559, #1560, DRModels.jl #1115, #1116, #1118).
- Fixed-effect binomial, Poisson, and NB2 fits, and continuous
  location-scale fits whose scale predictor drives an exactly fitted
  observation onto the lower `log(sigma)` clamp, now return
  `convergence_status() = "degenerate"` and a warning-level
  `check_drm()` `mle_existence` row when the screened geometry has no
  finite maximum-likelihood estimate (Albert and Anderson 1984; Konis
  2007; Haberman 1974; Santos Silva and Tenreyro 2010). The screen does
  not change point estimates or `vcov()`. Random-effect, phylogenetic,
  `mi()` predictor, and MSPL routes are not screened. Zero-inflated
  Poisson is not screened, because a zero can come from the inflation
  process rather than the count cone. Both engines now expose
  `convergence_status()` ∈ {converged, boundary, degenerate} with the
  numeric cuts in `docs/design/278-twin-convergence-status.md`.
  `is_converged()` / `converged()` are `TRUE` only for `"converged"`.
  On the 750-fit t4 grid the engines now agree on the boolean in 716/750
  fits (was 512/750 on pin `ca3ddefa` / `f71b292`) and on the
  three-valued status in 689/750. The remaining 61 status disagreements
  are Julia `g_tol` / pseudo-inverse SEs versus R `nlminb` / Hessian
  screens (`docs/dev-log/evidence/2026-10-16-fx3b-t4-rescore.md`;
  #1554).

# NB2 animal kernel scaling differs between engines (resolved 2026-11-02)

Resolved: the NB2 animal SD routine already passed `normalize = false`, so Julia uses the
supplied raw `A`; the rescaling statement below came from a stale comment (design 18, "Parity
rows resolved 2026-11-02 (batch 28)"). The text below is the historical record.

For an NB2 `animal()` SD model with a non-unit-diagonal `A`, native TMB keeps
the supplied raw `A`, while `engine = "julia"` rescales `A` to a correlation
matrix before applying the SD multipliers
(`../general-sd-julia/src/negbinomial.jl:81-84`). The same formula therefore
has a different latent covariance in the two engines, and SD coefficients shift
by about `log sqrt(A_gg)` per node. Julia Gamma and Poisson animal routes use
raw `A`. This is an open parity row, not a convention; it is recorded in
`docs/design/18-random-effect-scale-models.md` (section "Kernel scaling by
provider and engine"). The existing native-versus-Julia Gamma q2 comparison
uses relative tolerance 0.25 and is a smoke check, not a tight scaling check.

# Poisson relmat kernel scaling differs between engines (resolved 2026-11-02)

Resolved: DRM.jl now uses a supplied `K` as given for Poisson, NB2 and Gamma relmat routes, and the
R bridge no longer refuses a non-unit-diagonal `K` (design 18, "Parity rows resolved 2026-11-02
(batch 28)"; `tests/testthat/test-julia-b28-relmat-raw-k-bridge.R`, one fixture per route, no
coverage claim). The text below is the historical record.

For a Poisson `relmat(0 + x | g)` slope-only SD model with a non-unit-diagonal
`K`, native TMB uses the supplied `K`, while DRM.jl rescales `K` to a
correlation matrix. On one fixture (`K = outer(s, s) * corr`) the logLik gap was
2.81 (native -2268.343, Julia -2271.155) and the SD intercept differed by 0.14.
The group SD regression does not absorb group-specific kernel scaling, so these
are different models. The R bridge refuses the route for a non-unit-diagonal `K`
and admits it for a unit-diagonal `K` (0.4^|i-j|, logLik gap 1.5e-5, one fixture).
The Binomial relmat slope bridge probably has the same mismatch and is unchecked.
NB2 relmat is reported correlation-normalised on the Julia side and is not
admitted. Recorded in `docs/design/18-random-effect-scale-models.md`.

# Native SD regression: state at the evening of 2026-11-01

Admitted natively on 2026-11-01 (each with an independent oracle at the fitted
point; full table in `docs/design/18-random-effect-scale-models.md`): structured q2
with coefficient SDs for Poisson and NB2 (animal, relmat, phylo, spatial),
Gaussian (animal, relmat, phylo, unlabelled and labelled) and Binomial (phylo,
spatial); NB2 labelled animal q2; Gamma slope-only phylo, spatial and relmat;
Gaussian and NB2 `phylo_interaction()` pair-level SDs; a Gaussian structured
`sigma` intercept; and joint ordinary `mu` plus `sigma` intercepts for NB2 and
Gamma. Test files are `test-gaussian-structured-q2-sd.R`,
`test-count-structured-q2-more-providers-sd.R`,
`test-poisson-structured-q2-sd-regression.R`,
`test-nbinom2-structured-q2-sd-regression.R`,
`test-binomial-phylo-spatial-q2-sd.R`, `test-gamma-structured-slope-sd.R`,
`test-gaussian-phylo-interaction-slope-sd.R`, `test-nbinom2-phylo-interaction-sd.R`,
`test-gaussian-sigma-structured-sd.R`, `test-gamma-mu-sigma-joint-sd.R`,
`test-nbinom2-mu-sigma-joint-sd.R` and `test-nbinom2-mu-sigma-same-group-sd.R`.
These are fixed-fixture likelihood-agreement checks, not calibration, coverage or
parity evidence.

Still limited or open:

- Most routes above have no Julia counterpart; the exceptions are the slope-only Julia bridge
  routes named below. The Julia bridge exempts
  ordinary mean bars that carry an `sd()` formula from the #1551 fence for Poisson,
  NB2, Gamma, Beta and Binomial (`test-julia-ordinary-sd-fence-exemption.R`, static
  tests only). The selected-coefficient label check was fixed for a sole `sd(id,
  coef = ...)` target (`test-julia-selected-sd-coef-label.R`); the live Poisson file
  `test-julia-poisson-sd.R` passed 30 and 0 on the Mac when this entry was written; live Julia
  blocks for other families have run since (see the evidence ledger).
- NB2 `sigma`-side phylogenetic SD stays held for a decision, because it opens the
  public base route `sigma ~ phylo(1 | sp)`.
- Update, later on 2026-11-01: labelled relmat q2 for Poisson and NB2, Gaussian spatial
  q2 (unlabelled and labelled), and `miss_control(response = "include")` for Poisson, NB2 and
  Gamma ordinary `mu` SD routes are now admitted natively (design 18 table); marginal
  `simulate()` of labelled q2 blocks was added. The Julia bridge also admits Poisson relmat
  slope-only SD (`K` used as supplied) and NB2 animal slope-only SD.
- Marginal `simulate(re.form = NA)` for Gamma q1 structured SD fits is refused by the
  family gate in `R/methods.R` (Gaussian, Binomial, Poisson, beta-binomial and NB2 only);
  no test pins this refusal yet.
- Still refused: labelled structured q2 for the phylo provider of Poisson, the spatial
  provider of NB2 and Gamma, and the relmat and spatial providers of Binomial (labelled
  Poisson animal and spatial, NB2 phylo, Gamma relmat and phylo, and Binomial animal and
  phylo were admitted in batch 32, design 18); Poisson and NB2 ordinary q3 with
  `sd()` (refusal pins, `test-ordinary-q3-sd.R`; Gaussian q3 and q4 now take one SD per coefficient); a sigma structured slope; a
  structured Gamma slope beside an ordinary intercept; zero inflation and
  `miss_control(response = "include")` for the structured q2 and slope shapes, sigma-target
  SD and zero-inflated SD routes.
- Marginal `simulate(re.form = NA)` of structured q2 SD fits was admitted later on
  2026-11-01 for Gaussian, Poisson, NB2, Gamma and Binomial, labelled blocks included
  (`test-q2-sd-marginal-simulate.R`); the earlier refusals for the labelled Gaussian block
  and Binomial phylo q2 no longer apply. Beta q2 stays refused.
- Kernel scaling is raw `A` natively and raw `A` or `K` on the Julia Poisson, NB2, Gamma, Beta and
  zero-one-beta routes (design 18, kernel scaling section). Still rescaled in Julia: Gaussian
  location-scale structured routes and the precomputed spatial kernel.
- The phylo and tree-based q2 oracles have unit-diagonal kernels, because trees enter
  as correlation matrices; non-unit-diagonal q2 is exercised for relmat and animal.
