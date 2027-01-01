# drmTMB capability status (R <-> Julia parity view)

This file is the R-side input to the mission-control R <-> Julia parity board.
It re-projects the raw 676-cell model-surface ledger
(`docs/dev-log/dashboard/capability-ledger/cells.tsv`) and the per-family
reference table in `docs/dev-log/dashboard/capability-surface.md` onto
**model-level** capability names that could plausibly exist in the `DRM.jl`
twin too. The Julia twin publishes the same names in its own
`docs/design/capability-status.md`; the mission-control server matches rows by
name across the two files.

Status words are drawn from the ledger's own vocabulary:

- `implemented` -- capability_status `implemented` with a solid evidence tier
  (`interval_feasible` or better: `inference_ready_with_caveats`, `supported`).
- `scope-limited` -- implemented for some but not all cells inside the named
  capability (a real mix of `implemented` and `rejected_by_design` /
  `not_implemented` rows), per the per-family reference table's own
  "scope-limited (implemented N; rejected M)" phrasing.
- `point-fit-recovery` -- `capability_status = implemented` but the strongest
  evidence tier attached is `point_fit_recovery` or `diagnostic_only`: the
  route fits and recovers known parameters, with no interval, coverage, or
  inference-ready claim yet.
- `rejected` -- `capability_status = rejected_by_design`.
- `planned` -- `capability_status = not_implemented`, or a capability with no
  cells in the census at all.

This is a projection, not a replacement for the ledger. When this file and
`cells.tsv` disagree, the ledger wins.

## Response families

All 18 rows below are drawn from the missing-response execution board in
`capability-surface.md` (18/18 routes at G3, verified) and the model-surface
family census. "Implemented" here means the family fits via `drmTMB()` with a
fixed-effect location-scale (or location-only) formula and has passed direct
sentinel mutation + recovery evidence; it does **not** claim full interval or
structured-random-effect coverage for that family (see the separate
structure/estimator rows below for that).

| Capability | Status |
|---|---|
| Gaussian location-scale (ML) | implemented |
| Bivariate Gaussian coscale (rho12) | implemented |
| Student-t location-scale | implemented |
| LogNormal location-scale | implemented |
| Gamma location-scale | implemented |
| Poisson counts | implemented |
| NegBinomial2 (NB2) counts | implemented |
| Zero-inflated Poisson (ZIP) | implemented |
| Zero-inflated NB2 (ZINB) | implemented |
| Beta proportions | implemented |
| Truncated NB2 (zero-truncated counts) | implemented |
| Hurdle NB2 | implemented |
| Cumulative logit (ordinal) | implemented |
| Beta-binomial proportions | implemented |
| Zero-one-inflated beta | implemented |
| Tweedie (compound Poisson-Gamma) | implemented |
| Skew-normal location-scale | implemented |
| Binomial (logistic) | implemented |

## Random-effect structure

Gaussian carries the deepest structured-random-effect surface, so these rows
are scoped to Gaussian; the non-Gaussian row below summarizes the same
structure providers across the other families.

| Capability | Status |
|---|---|
| Gaussian random intercept (mean) | implemented |
| Gaussian random slope (mean) | implemented |
| Gaussian random effect on sigma (scale) | implemented |
| Gaussian phylogenetic random intercept (mean) | implemented |
| Gaussian spatial random intercept (mean) | implemented |
| Gaussian animal-model random intercept (mean) | implemented |
| Gaussian relmat random intercept (mean) | implemented |
| Non-Gaussian phylogenetic random intercept (mean) | scope-limited |
| Non-Gaussian phylogenetic location-scale (μ + log σ) | scope-limited |
| Poisson animal slope-only coefficient with predictor-dependent SD | point-fit-recovery |
| Gaussian ordinary correlated q3 and q4 blocks with one SD formula per coefficient (native only) | point-fit-recovery |
| Gaussian correlated q2, same-group, relmat/spatial, and mu + sigma joint predictor-dependent SDs (native only) | point-fit-recovery |
| Poisson phylo/relmat slope-only, same-group/crossed, and ordinary + structured intercept predictor-dependent SDs (native only) | point-fit-recovery |
| NB2 relmat/spatial intercept, phylo/relmat slope-only, and ordinary + structured intercept predictor-dependent SDs (native only) | point-fit-recovery |
| Poisson phylo_interaction intercept and slope-only pair-level predictor-dependent SDs (native only) | point-fit-recovery |
| Gamma crossed (distinct groups) and ordinary + relmat intercept predictor-dependent SDs (native only) | point-fit-recovery |
| Gamma animal correlated q2 (intercept + slope) with coefficient-specific SDs (native only) | point-fit-recovery |
| Gamma ordinary + animal/phylo/spatial intercept predictor-dependent SDs (native only) | point-fit-recovery |
| Gamma and NB2 same-group intercept + slope with `coef`-selected SDs (native only) | point-fit-recovery |
| Zero-inflated Poisson plain independent slope without `sd()` (native only) | point-fit-recovery |
| Gaussian structured q2 (animal, relmat, phylo; unlabelled and labelled) with coefficient-specific SDs (native only) | point-fit-recovery |
| Gaussian structured `sigma` intercept (phylo, animal, relmat, spatial) with predictor-dependent SD (native only) | point-fit-recovery |
| Gaussian and NB2 phylo_interaction pair-level predictor-dependent SDs (Gaussian slope-only; NB2 intercept and slope-only) (native only) | point-fit-recovery |
| Poisson and NB2 structured q2 (animal, relmat, phylo, spatial) with coefficient-specific SDs; NB2 labelled animal q2 (native only) | point-fit-recovery |
| Gamma slope-only phylo, spatial and relmat predictor-dependent SDs (native only) | point-fit-recovery |
| Binomial phylo and spatial q2 with coefficient-specific SDs (native only) | point-fit-recovery |
| NB2 and Gamma joint ordinary `mu` plus `sigma` intercepts, each with an SD formula (native only) | point-fit-recovery |
| Gaussian spatial q2 (unlabelled and labelled) with coefficient-specific SDs (native only) | point-fit-recovery |
| Poisson and NB2 labelled relmat q2 with coefficient-specific SDs (native only) | point-fit-recovery |
| Poisson, NB2 and Gamma ordinary `mu` SD regression with `miss_control(response = "include")` (native only) | point-fit-recovery |
| Julia bridge: Poisson, NB2 and Gamma `relmat` slope-only SD, NB2 and Gamma coordinate `spatial` slope-only SD, and NB2 animal slope-only SD (supplied `A`); `K` used as supplied | point-fit-recovery |
| Tweedie random intercept (mean) | implemented |
| Gaussian phylogenetic random intercept + slope, two SDs (mean) | implemented |

The native-only SD rows above were added on 2026-11-01. They come from
focused tests and evidence receipts (reviewed or not, per the ledger), not from `cells.tsv`, so under
this file's rule the ledger wins if it disagrees. `point-fit-recovery` here means
the route fits and matches a likelihood oracle or recovers a simulated value on
fixed fixtures; it is not an interval, coverage, Julia-parity or
inference-ready claim. The three rows added after batch 6 cite
`tests/testthat/test-gamma-iid-structured-sd-regression.R` (dense Laplace
oracle, one fixture seed per provider),
`tests/testthat/test-nbinom2-gamma-same-group-sd-oracle.R` (dense Laplace
oracle at the fitted point, one fixture per family) and
`tests/testthat/test-zi-poisson-plain-slope.R` (per-cluster quadrature oracle,
one synthetic dataset). Not listed because their only evidence is constant-SD
equivalence and prediction identity: nothing remains in that category for Poisson coordinate-spatial SD, which has a later hand-kernel dense Laplace oracle
(`test-poisson-spatial-sd-sensitivity-b26.R`). The Gamma correlated q2
row above has a joint-objective oracle at 1e-6 (including a raw non-unit-diagonal
`A` case) and a loose 0.4 recovery band, with no calibration; the Poisson animal
slope row's `pedigree` form has an independent oracle
(`test-poisson-animal-pedigree-sensitivity-b26.R`), while its supplied-`Ainv`
form is checked only against the `A =` fit. The seven rows added in batches 9 to 15 cite
`tests/testthat/test-gaussian-structured-q2-sd.R`,
`tests/testthat/test-gaussian-sigma-structured-sd.R`,
`tests/testthat/test-gaussian-phylo-interaction-slope-sd.R`,
`tests/testthat/test-nbinom2-phylo-interaction-sd.R`,
`tests/testthat/test-poisson-structured-q2-sd-regression.R`,
`tests/testthat/test-nbinom2-structured-q2-sd-regression.R`,
`tests/testthat/test-count-structured-q2-more-providers-sd.R`,
`tests/testthat/test-gamma-structured-slope-sd.R`,
`tests/testthat/test-binomial-phylo-spatial-q2-sd.R`,
`tests/testthat/test-gamma-mu-sigma-joint-sd.R`,
`tests/testthat/test-nbinom2-mu-sigma-joint-sd.R` and
`tests/testthat/test-nbinom2-mu-sigma-same-group-sd.R`; each fits a dense or exact
oracle at the fitted point on one fixture per provider. No
Julia counterpart exists for these rows, apart from the Julia bridge row above.
The four rows added on 2026-11-02 cite `tests/testthat/test-gaussian-spatial-q2-sd.R`
(exact marginal oracle), `tests/testthat/test-count-labelled-relmat-q2-sd.R`
(dense Laplace oracle), `tests/testthat/test-poisson-sd-missing-include.R` and
`tests/testthat/test-nb2-gamma-sd-missing-include.R` (complete-case equality and
dense Laplace oracles), and `tests/testthat/test-julia-b18-relmat-nb2-slope-sd-bridge.R`
(one live fixture per route against native TMB; the live blocks need a Julia
install). The Julia bridge row is `point-fit-recovery` on the bridge axis for one
fixture only. The non-unit-diagonal `K` refusal was removed on 2026-11-02 because Julia now
uses `K` as supplied (design 18, "Parity rows resolved 2026-11-02 (batch 28)"); no broader parity is claimed.

`Tweedie random intercept (mean)` is `implemented`:
`validate_tweedie_mu_random_terms()` (`R/drmTMB.R:11640-11662`) admits an
ordinary `(1 | g)` random intercept and an independent `(0 + x | g)` random
slope on `mu` for `tweedie()`, and
`tests/testthat/test-tweedie-location-scale.R:456-483` fits and recovers one.
This row was previously missing here even though DRM.jl lists it as
`implemented`; the capability already existed natively (2026-09-05
Julia-ahead census, `docs/dev-log/evidence/julia-r-parity/2026-09-05-julia-ahead-census.md`).

`Gaussian phylogenetic random intercept + slope, two SDs (mean)` is
`implemented`: `phylo(1 + x | species, tree = tree)` (`R/drmTMB.R:10819`)
always fits the independent two-SD model for Gaussian `mu`, because
`has_phylo_mu_q2_covariance` (`R/drmTMB.R:20063-20067`) is only set to 1 for
`spec$model_type %in% c("nbinom2", "poisson")` -- every other family,
Gaussian included, gets `has_phylo_mu_q2_covariance = 0`, which is the same
five-free-parameter independent model DRM.jl's `#620` replicates. This row
was also missing here (same 2026-09-05 census). The separate, already-known
asymmetry -- Poisson/NegBinomial2 fitting a *correlated* two-SD model under
the same formula (`has_phylo_mu_q2_covariance = 1`) -- is a different
capability, not this row.

`Gaussian phylogenetic random intercept (mean)` is `implemented`: both q=1
Gaussian `mu` phylogenetic random-intercept cells in `cells.tsv` are
`capability_status = implemented` and `location_checked = passed` at
`interval_feasible` or better -- ML `mc-0272` (`inference_ready_with_caveats`,
receipt `ev-mc-0272-campaign-rewire`, SR475 coverage 0.9832) and REML
`mc-0274` (`interval_feasible`, receipt
`ev-mc-0274-arc2-phylo-mu-sd-profile`). The coarser per-family summary
"phylo=scope-limited (implemented 4; rejected 1; not implemented 1)" reflects
the rejected q=2 labelled slope (`mc-0284`) and unimplemented univariate q=4
placeholder (`mc-0324`), neither of which is a random intercept. `Non-Gaussian
phylogenetic random intercept (mean)`
mixes `scope-limited` (lognormal, gamma, poisson, nbinom2, beta,
cumulative_logit, zero_one_beta; plus runtime-admitted binomial
[`parity-phylo-nongaussian.tsv:3`, `mc-0063`], beta_binomial
[`R/drmTMB.R:10378`, `mc-0037`], and tweedie [`R/drmTMB.R:8801`, `mc-0544`],
whose `cells.tsv` rows still lag as `rejected_by_design`, making 10 of 16
non-Gaussian families fitted at runtime) and 6 runtime-`rejected` families
(student, skew_normal, truncated_nbinom2, hurdle_nbinom2, zi_poisson,
zi_nbinom2) across the 16-family census, so it is reported at the coarser
`scope-limited` level here. `Non-Gaussian
phylogenetic location-scale (μ + log σ)` is `scope-limited` on the `sigma`
axis with `structure_provider = phylo` in `cells.tsv`: `implemented` for
`nbinom2` (`interval_feasible`, mc-0421) and `zero_one_beta`
(`point_fit_recovery`, mc-0593), `rejected_by_design` for `beta`,
`beta_binomial`, `gamma`, `hurdle_nbinom2`, `lognormal`, `skew_normal`,
`student`, `truncated_nbinom2`, `tweedie`, and `zi_nbinom2`, with no native
coupled `mu + sigma` phylogenetic route (`mc-0426` `not_implemented`).

## Estimation and inference

| Capability | Status |
|---|---|
| REML (Gaussian fixed-effect location-scale) | point-fit-recovery |
| REML with ordinary random effects (Gaussian mean) | implemented |
| REML bivariate phylogenetic location-scale (q4, all axes) | implemented |
| Wald SEs and CIs (observed information) | implemented |
| Profile-likelihood CIs | implemented |
| Parametric bootstrap CIs | implemented |
| AGHQ adaptive-quadrature marginal estimator | planned |
| Variational (VA/ELBO) marginal estimator | planned |
| Chi-bar-square boundary LRT p-value | implemented |
| Model comparison suite (LRT/anova/AICc/weights/update) | scope-limited |
| Heritability/repeatability/ICC accessors | point-fit-recovery |

Evidence for the REML rows: `cells.tsv` mc-0261/mc-0263 (fixed-effect Gaussian
REML, `mu`/`sigma`) stays `point-fit-recovery` because `mc-0261` (`mu` fixed
REML) remains at `evidence_tier = point_fit_recovery` (no calibrated interval
claim when `sigma` carries covariates; `mc-0263` is `interval_feasible`
null-effect only). By contrast, all four ordinary random-effect Gaussian REML
cells mc-0265/mc-0267/mc-0269/mc-0271 (`mu`/`sigma` intercept and slope) are
`capability_status = implemented`, `location_checked = passed`, and
`evidence_tier = interval_feasible` (`ev-mc-0265-ordinary-intercept-expanded-profile-low`,
`ev-mc-0265-external-comparator`, `ev-mc-0267-ordinary-intercept-expanded-profile-low`,
`ev-mc-0269-arc1-reml-slope-profile`, `ev-mc-0271-ordinary-slope-profile-high`),
qualifying `REML with ordinary random effects (Gaussian mean)` as `implemented`. The q4 bivariate-phylogenetic REML row (`REML bivariate phylogenetic
location-scale (q4, all axes)`) is `implemented`: all eight `q4`
`biv_gaussian` phylogenetic REML location-scale cells in `cells.tsv` across
`mu1`, `mu2`, `sigma1`, and `sigma2` are `capability_status = implemented`,
`location_checked = passed`, and `evidence_tier = interval_feasible` --
block-diagonal `mc-0212..0215` (`ev-mc-0212/0213-phylo-q4-location-profile-high`,
`ev-mc-0214/0215-phylo-q4-scale-profile-high`) and dense shared-label
`mc-0216..0219` (`ev-mc-0216..0219-phylo-dense-q4-highinfo-profile`), with
`R/drmTMB.R:2605-2636` (`drm_apply_estimator_spec()`, with bivariate REML validation in `R/drmTMB.R:4607-4792` and q4 phylo admission at `:4745-4772`) and `tests/testthat/test-reml-bivariate.R:281-324`
marginalising fixed effects across all four axes (the `none` cells `mc-0220..0222`
are `q6`/`q8`/`q12`, not `q4`).

`AGHQ adaptive-quadrature marginal estimator` stays `planned`, but not because
nothing is written. `R/aghq-coxreid.R` (added 2026-07-18, commit `1ed90599b`)
implements a nested AGHQ inner marginalisation with a Cox-Reid outer adjustment
over a scalar random effect per cluster, validated in
`tests/testthat/test-aghq-coxreid.R`. That file marks itself "Internal; not
exported" and contributes no symbol to `NAMESPACE`, so there is no estimator a
user can select from `drmTMB()` -- which is what `planned` records here. The
accurate boundary is "implemented internally, not exposed", not "no
implementation in `R/`" as this paragraph previously said. AGHQ is also named as
a future remedy in ledger notes ("AGHQ/REML remedies planned"), so `planned`
remains the right word rather than `rejected`.

`Chi-bar-square boundary LRT p-value` moved from `planned` to `implemented` on
2026-09-05 (`#1116`, commit `b76d46537`). `R/lrt-boundary.R` ports DRM.jl's
`src/chibar.jl` and exports `chibar_pvalue()` and `lrt_boundary()`; both are in
`NAMESPACE`, documented in `man/lrt-boundary.Rd` and tested in
`tests/testthat/test-lrt-boundary.R`, carrying DRM.jl's REML and MAP guards plus
R-side additions (reported `df` checked against `q`, and refusal of ML-vs-REML
pairs, different-`nobs` pairs and MSPL fits). Evidence tier is that PR's own
live receipt at DRM.jl pin `430ef64cc`, quoted rather than restated: four
fixtures with `|dstat|` at most `4.84e-09`, and `chibar_pvalue()` against
`DRM.chibar_pvalue` agreeing to `1e-12` relative and `1e-10` on log p for `q = 1`
and `q = 2`. `profile.R` separately cites Self & Liang (1987) / Stram & Lee
(1994) for boundary-aware profile-CI flagging
(`conf.status = "wald_at_boundary"`); that flag is related but is a different
capability, and before this port it was all the package had.

BRIDGE AXIS for this pair (leaf `uncited-accessors`, 2026-09-05): the receipt
quoted above fits the R side NATIVELY, so it says nothing about
`engine = "julia"`. Measured against DRM.jl `aee371cc9` (the programme pin
`430ef64cc` is unusable -- it predates DRM.jl #646/#648), both verbs DO reach a
bridge fit. `chibar_pvalue()` is a pure function of `(statistic, q)` and needs
no fit at all, so it is engine-independent by construction. `lrt_boundary()`
admits a `drmTMB_julia` fit, and on a Gaussian random-intercept pair
(`n = 360`, `G = 30`) it reproduces DRM.jl's own `lrt_boundary` on the same
payload to `0.000e+00` on the statistic and `1.986e-76` on the p-value, and
agrees with the same pair fitted `engine = "tmb"` to `2.012e-11` across all
five reported fields. Ledgered `partial`, not `covered`: one fixture, ML only,
`q = 2` and REML still native-only
(`inst/extdata/julia-capabilities.tsv` `accessor_chibar_boundary`;
docs/dev-log/evidence/julia-r-parity/uncited-accessors/).

`Model comparison suite (LRT/anova/AICc/weights/update)` moved from `planned` to
`scope-limited` on the same day (`#1117`, commit `b21581f95`).
`R/model-comparison.R` ports DRM.jl's `src/comparison.jl`, and `aicc()` is
exported with `default` and `drmTMB` methods. The word is `scope-limited` rather
than `implemented` because the rest of the named suite is deliberately absent:
`drm_lrtest()` is implemented but not exported; `anova.drmTMB()` (`R/methods.R`)
now returns a likelihood-ratio table built on it (#1240), with the REML/MAP
guards, a boundary warning, and `lrt_boundary()`'s chi-bar-square p-value when
exactly one or two random-effect SDs are added or when a Poisson fit is
compared with a nested NB2 fit that adds only the `sigma` intercept (#1557).
That 50:50 default is conservative with few groups (type-I at most 5%, no
lower bound; t10 recorded 3.0% and 3.4%). `test = "bootstrap"` on
`anova()` and `drm_lrtest()` simulates from the reduced fit and returns
  `nsim`, `seed`, and the number of failed refits (#1559, #1560). On the
t10 500-rep grids with `nsim = 99`, bootstrap type-I at `p < 0.05` was
3.8% (NB2) and 3.0% (`(1 | g)`); at the default `nsim = 199` it was 4.2%
on both (21/500 each). `anova()` on an
`engine = "julia"` fit still refuses; there is no `update.drmTMB()` method in `NAMESPACE`; and `weights.drmTMB()`
returns the prior per-observation weights, not Akaike model weights -- DRM.jl's
`weights(fit)` returns `ones(nobs(fit))`, so this is a shared naming boundary
rather than an R-side gap.

BRIDGE AXIS for this suite (leaf `uncited-accessors`, 2026-09-05), measured
against DRM.jl `aee371cc9`. `aicc()` reaches an `engine = "julia"` fit: its
value comes from `aicc.default()`, which works because `logLik.drmTMB_julia()`
reports both `df` and `nobs`. Since #1498, `aicc()`, `AIC()` and `BIC()` have
`drmTMB_julia` methods that first run the same REML/MAP information-criterion
warning the native engine runs, then defer to those defaults. On
the Gaussian random-intercept fixture it equals DRM.jl's own `aicc(fit)` to
`0.000e+00` and `aicc(tmb_fit)` to `1.899e-11`. `drm_lrtest()` likewise runs on
two bridge fits and reproduces DRM.jl's `lrtest` exactly. Two bridge-side
defects were found and fixed: `anova()` had no `drmTMB_julia` method and failed
with a bare `UseMethod` error where the native engine gave drmTMB's own
refusal, and `weights()` fell through to `stats:::weights.default` and returned
`NULL` SILENTLY where the native engine returns a vector of ones. Since
`engine = "julia"` refuses the `weights` argument at fit time, a bridge fit is
unweighted by construction, so `weights.drmTMB_julia()` now returns the ones --
matching both the native engine and DRM.jl's `ones(nobs(fit))`
(`inst/extdata/julia-capabilities.tsv` `accessor_model_comparison`;
docs/dev-log/evidence/julia-r-parity/uncited-accessors/).


`Heritability/repeatability/ICC accessors` moved to `point-fit-recovery`:
`heritability()`/`icc()`/`repeatability()` (`R/heritability.R`,
`docs/design/259-heritability-icc-repeatability.md`) fit a Gaussian
structured-random-intercept model and recover the known variance ratio within
tolerance across seeded simulations, and report a delta-method Wald interval,
but that interval carries only a small-N sanity check, not a calibrated
coverage study -- hence `point-fit-recovery` rather than plain `implemented`.
That native-axis status was re-checked on 2026-09-05 and still holds. On the
BRIDGE axis the three accessors are FENCED: they are delta-method ratios on the
working (log-SD) scale and a `drmTMB_julia` fit exposes neither the working
parameter vector (`fit$opt$par`) nor the covariance of its structured SDs
(`fit$vcov` keeps fixed-effect coefficients only), so
`heritability.drmTMB_julia()` and its two siblings abort with an actionable
message naming `engine = "tmb"` instead of the bare `UseMethod` dispatch error
that preceded them. This is "not wired", not "not possible": measured
2026-09-05 (DRM.jl `aee371cc9`) the full bridge covariance one layer down
(`fit$bridge$vcov`) IS the working-scale matrix, matching TMB's `sdreport`
`log_sd_mu` entry to `1.824454e-02` vs `1.824453e-02`, and the h2 point formed
by hand from the bridge fit's `sdpars`/`sigma()` matches
`heritability(tmb_fit)$estimate` to `2.5e-12`
(docs/dev-log/evidence/julia-r-parity/uncited-accessors/).

## Bivariate structure and missing data

| Capability | Status |
|---|---|
| Bivariate structured random effect on all four axes (q4 PLSM) | point-fit-recovery |
| Cross-family bivariate (different families for y1 y2) | planned |
| Missing-response handling (native, per fitted route) | implemented |
| Missing-predictor imputation (mi()) | implemented |
| R to Julia bridge (engine=julia) | implemented |

`Bivariate structured random effect on all four axes` covers `biv_gaussian`
cells with `structure_provider` in `{phylo, spatial, animal, relmat}` on
`mu1`/`mu2`/`sigma1`/`sigma2` under ML: predominantly `diagnostic_only` /
`point_fit_recovery` evidence tiers on the flagship `phylo` (`mc-0093..0096`,
`diagnostic_only`, `singular convergence (7)` or `false convergence (8)`
without finite `vcov()`, re-confirmed 2027-01-01 on `drmTMB 0.9.0`) and
`spatial` (`mc-0115..0118`, demoted 2026-08-15 to `diagnostic_only`) slices,
even though single-target high-information `animal` (`mc-0137..0140`) and
`relmat` (`mc-0159..0162`) profiles reach `interval_feasible` -- so
`point-fit-recovery` overall (the REML `q4` subset is reported separately
above). `Cross-family
bivariate` has no cells in the 676-cell census at all -- the only bivariate
family is `biv_gaussian` -- so `planned`. `Missing-response handling` is
`implemented` on the strength of the independent missing-response execution
board (18/18 routes at G3, `R/missing-data.R`); `mi()` is an exported
NAMESPACE symbol used per-family for one binary missing predictor.
`R/julia-bridge.R` (4,363 lines) plus `tests/testthat/test-julia-bridge.R` and
`test-julia-phylo-q4-corpairs.R` back the bridge row.

## Snapshot

- 67 capabilities (45 shared with DRModels.jl plus 22 native-only SD rows), all
  `implemented`/`scope-limited`/`point-fit-recovery`/`rejected`/`planned` per
  the mapping above.
- Sources read: `docs/dev-log/dashboard/capability-ledger/cells.tsv`,
  `docs/dev-log/dashboard/capability-ledger/schema.json`,
  `docs/dev-log/dashboard/capability-surface.md`, `NAMESPACE`, and targeted
  `grep` over `R/` (`julia-bridge.R`, `profile.R`, `missing-data.R`,
  `meta-vcov.R`, `methods.R`) to confirm exported symbols.

## Row-name match against DRM.jl (verified 2026-09-05 at pin `d3efbad2f`)

Matching by row name is this file's entire purpose — the mission-control server
joins the two twins' boards on it, so a near-miss is silently as bad as an absent
row. That match is therefore verified here rather than assumed, and it is now
GENERATED: `tools/write-parity-matrix.R` re-derives the counts below from both
files on every run and writes the full join, one row per capability with every
cell cited, to `docs/design/parity-matrix.md` (see that file for the per-row
bridge route, ledger status, and boundary). The numbers here are copied from
that artefact; when the two disagree, regenerate the artefact and fix this
section, in that order.

Compared against `DRM.jl` `docs/design/capability-status.md` at the parity pin
`d3efbad2f402cffb01e08eaf4efb25888d5fed96` (read with `git show`, never a
working tree; this is the pin the 2026-09-05 Julia-ahead census used and
verified against `gh api repos/itchyshin/DRM.jl/commits/main`,
`docs/dev-log/evidence/julia-r-parity/2026-09-05-julia-ahead-census.md`):

| | count |
|---|---:|
| rows in this file | 45 |
| rows in DRM.jl's file | 48 |
| **matched exactly (byte-for-byte row name)** | **45** |
| near-misses (differ only by case, punctuation or spacing) | **0** |
| present only in this file | **0** |
| present only in DRM.jl's file | 3 |

**Every row in this file has an exact counterpart in the twin, and no row name
differs only cosmetically.** The join is sound in the direction that matters for
this file.

The three DRM.jl-only rows are:

- `Conjugate-EM Gaussian phylo-mean (`algorithm = :em`)`
- `Natural-gradient EM (`algorithm = :natgrad`)`
- `Fisher / observed-info metric (`lc_metric`)`

All three name **Julia-side algorithm choices**, not model capabilities:
they are alternative optimisers/metrics for problems drmTMB reaches by a
different route, so they have no natural R counterpart and their absence here
is correct rather than a gap.

The 2026-09-05 Julia-ahead census (same file) measured DRM.jl `origin/main`
at 48 rows with **5** DRM.jl-only names at that time -- not this file's
previous count of 47/4 (itself already a correction of an earlier stale
46/3). Two of those five were not Julia-ahead at all: `Tweedie random
intercept (mean)` and `Gaussian phylogenetic random intercept + slope, two
SDs (mean)` are both capabilities drmTMB already fits natively, and the
census traced each to live R source and a passing test (see the two new rows
in the "Random-effect structure" table above, and their citations). Adding
those two rows here brings this file's own row count from 43 to 45 and drops
the DRM.jl-only count from 5 to 3, which is the row-match audit above.
Earlier versions of this section counted 46/3, then 47/4, both stale as the
twin's own row count grew; the "algorithm choices" sentence above is now
scoped to exactly the three rows it is true of, with no unexplained
DRM.jl-only row left.

`Non-Gaussian phylogenetic location-scale (μ + log σ)` used to be a further
DRM.jl-only row -- a model capability the twin lists that this board did not
project. It is now in the "Random-effect structure" table above at
`scope-limited`, resolved from `cells.tsv` (`dpar = sigma`,
`structure_provider = phylo`) rather than asserted from this section.

This section is a name-match verification. It promotes nothing, and where this
file and `docs/dev-log/dashboard/capability-ledger/cells.tsv` disagree, the
ledger still wins.
