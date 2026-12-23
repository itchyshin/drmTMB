#' Fit a distributional regression model with TMB
#'
#' `drmTMB()` is the main model-fitting entry point. The current implementation
#' supports univariate Gaussian location-scale models,
#' univariate Student-t and skew-normal location-scale-shape models, lognormal
#' location-scale models, Gamma mean-CV models for positive responses,
#' Tweedie mean-scale-power models for non-negative semicontinuous responses,
#' beta mean-scale models for strict proportions,
#' zero-one beta mean-scale-boundary models for continuous proportions with
#' structural exact zeroes or ones,
#' beta-binomial mean-overdispersion models for success counts,
#' fixed-effect Bernoulli/binomial event-probability models,
#' fixed-effect cumulative-logit ordinal location models, fixed-effect Poisson
#' mean, zero-inflated Poisson, negative-binomial mean-dispersion,
#' zero-inflated negative-binomial mean-dispersion, zero-truncated
#' negative-binomial mean-dispersion, and hurdle negative-binomial
#' mean-dispersion models for counts. Student-t, lognormal, Gamma, beta,
#' ordinary Poisson, ordinary negative-binomial, beta-binomial, and
#' zero-truncated negative-binomial `mu` formulas support ordinary unlabelled
#' random intercepts and independent numeric slopes where
#' documented. Every univariate `mu` formula may include a standard R
#' `offset()` term, which enters the location linear predictor as a known
#' constant. Read it on the family's own link scale: for log-link families
#' (Poisson, ordinary negative-binomial, Gamma, Tweedie) `offset(log(exposure))`
#' is the usual exposure or effort rate model; for identity-link families
#' (Gaussian, Student-t, lognormal, skew-normal) an offset is a known additive
#' shift of the mean; and for logit-link families (Bernoulli/binomial,
#' beta-binomial, beta, zero-one-beta, ordinal cumulative-logit) it is a known
#' log-odds shift, which is a calibration term rather than an exposure. A
#' zero-one-beta offset shifts only the interior beta component, leaving `zoi`
#' and `coi` unchanged, and an ordinal offset shifts the latent location
#' against fixed cutpoints. Zero-truncated and hurdle negative-binomial
#' responses, every bivariate family, and Gaussian sufficient-statistic
#' aggregation reject offsets: the first two renormalise their observed mean
#' over a restricted support, so an exposure term would not scale the reported
#' mean, and the others have no per-response offset contract yet. Offsets remain
#' restricted to `mu`; other distributional parameters reject them.
#' drmTMB also supports
#' Gaussian random intercepts, independent numeric random slopes,
#' and labelled or unlabelled correlated numeric random intercept-slope blocks
#' in the location formula,
#' known sampling covariance through `meta_V(V = V)` with
#' deprecated `meta_known_V(V = V)` retained as a compatibility alias,
#' residual-scale
#' random intercepts and independent numeric random slopes in the scale formula,
#' labelled `mu`/`sigma`
#' random-intercept covariance blocks, and one or more group-level
#' random-effect scale formulae such as `sd(id) ~ x_group`, plus
#' phylogenetic random intercepts, one numeric phylogenetic random slope, and
#' `sd_phylo(species) ~ x_species` direct-SD models in univariate Gaussian
#' location formulas, Gaussian `mu` animal-model and user-supplied relatedness
#' random intercepts and one numeric random slope, matching
#' bivariate Gaussian `mu1`/`mu2` location formulas, and matching labelled
#' bivariate Gaussian `mu1`/`mu2`/`sigma1`/`sigma2` phylogenetic
#' location-scale blocks, and coordinate-based spatial random intercepts and
#' one numeric coordinate-spatial slope in univariate Gaussian `mu`,
#' fixed-effect bivariate Gaussian distributional models, and matched labelled
#' bivariate Gaussian `mu1`/`mu2`, `sigma1`/`sigma2`, and same-response
#' `mu`/`sigma` random-intercept covariance blocks, including the first
#' matching slope-only `mu1`/`mu2` covariance block, the first all-four q=4
#' ordinary random-intercept covariance blocks, and
#' predictor-dependent q=2 ordinary or phylogenetic `corpair()` regressions.
#' The development branch also includes complete-response Bernoulli spatial
#' location intercepts or slope-only effects with a matching formula such as
#' `sd(site, level = "spatial") ~ z`, for logit, probit,
#' or complementary-log-log links. For a slope, the random-effect predictor
#' must vary within sites; the SD-formula predictors must be constant within
#' sites. These Bernoulli spatial SD routes have focused recovery and output
#' checks, but their interval coverage and R-to-Julia parity are not established.
#' Bivariate Gaussian location formulas may be written explicitly as
#' `mu1 = y1 ~ ...`, `mu2 = y2 ~ ...`, or with `mvbind(y1, y2) ~ ...` shorthand
#' when both responses share the same location predictors.
#'
#' @param formula A `drm_formula` object created by [drm_formula()] or [bf()].
#' @param family A response family, such as [stats::gaussian()], [student()],
#'   [skew_normal()], [lognormal()], [stats::Gamma()] with `link = "log"`,
#'   \code{\link[=tweedie]{tweedie()}}, [beta_family()], [zero_one_beta()],
#'   [beta_binomial()], [stats::binomial()] with `link = "logit"`, `"probit"`,
#'   or `"cloglog"`,
#'   [cumulative_logit()], [stats::poisson()] with `link = "log"`, [nbinom2()],
#'   [truncated_nbinom2()], or [biv_gaussian()]. Adding
#'   `zi ~ predictors` to a Poisson or `nbinom2()` model fits the corresponding
#'   zero-inflated count model. Adding `hu ~ predictors` to a
#'   `truncated_nbinom2()` model fits a hurdle count model whose nonzero counts
#'   use the zero-truncated NB2 component. The current
#'   bivariate Gaussian engine also accepts
#'   `family = c(gaussian(), gaussian())` and
#'   `family = list(gaussian(), gaussian())`.
#' @param data A data frame.
#' @param weights Optional non-negative likelihood weights. These are row
#'   log-likelihood multipliers, not known sampling variances. For
#'   meta-analytic sampling variance or covariance, use [meta_V()] in the model
#'   formula instead.
#' @param control Optional list passed to [stats::nlminb()], or a
#'   [drm_control()] object when optimizer settings and fitted-object storage
#'   choices should be supplied together.
#' @param impute Optional named list of predictor models for the current
#'   missing-predictor routes. Most routes use one entry. The Gaussian response
#'   also supports two entries for two independent `mi()` predictors: either two
#'   Gaussian models or one Gaussian and one binary model, both with fixed
#'   effects. This two-predictor route is available with the native engine, not
#'   the Julia bridge. Bare formulas such as `list(x = x ~ z)`
#'   define Gaussian models for numeric missing predictors. Use
#'   [impute_model()] for explicit predictor families, such as
#'   `list(treatment = impute_model(treatment ~ z, family = binomial()))` for
#'   a binary predictor, `list(score = impute_model(score ~ z, family =
#'   cumulative_logit()))` for an ordered predictor, or
#'   `list(habitat = impute_model(habitat ~ z, family = categorical()))` for
#'   an unordered predictor, or
#'   `list(cover = impute_model(cover ~ z, family = beta_family()))` for a strict
#'   proportion predictor in `(0, 1)`, or
#'   `list(cover = impute_model(cover ~ z, family = zero_one_beta()))` for a
#'   boundary proportion predictor in `[0, 1]`, or
#'   `list(cover = impute_model(success ~ z, family = beta_binomial(), trials =
#'   trials))` for a denominator-aware success/trial proportion predictor, or
#'   `list(abundance = impute_model(abundance ~ z, family = poisson()))` or
#'   `list(abundance = impute_model(abundance ~ z, family = nbinom2()))` for a
#'   count predictor, including
#'   `list(abundance = impute_model(abundance ~ z, family =
#'   truncated_nbinom2()))` for a positive zero-truncated count predictor, or
#'   `list(biomass = impute_model(biomass ~ z, family = lognormal()))` for a
#'   positive continuous predictor, or
#'   `list(biomass = impute_model(biomass ~ z, family = Gamma(link = "log")))`
#'   for a Gamma positive continuous predictor, or
#'   `list(biomass = impute_model(biomass ~ z, family = tweedie()))` for a
#'   non-negative semi-continuous predictor with exact zeros. Grouped Gaussian
#'   covariate models use syntax such as
#'   `list(x = x ~ z + (1 | group))`; structured Gaussian covariate models use
#'   explicit syntax such as `list(x = x ~ z + relmat(1 | line, Q = Q))`.
#'   Most fitted routes use a univariate Gaussian formula containing one `mi(x)`
#'   location term and `missing = miss_control(predictor = "model")`. That
#'   Gaussian response also accepts two independent fixed-effect predictor
#'   models: two Gaussian models or one Gaussian and one binary model, on the
#'   native engine only. No other two-predictor family pair is supported. The first
#'   non-Gaussian response route also supports `family = poisson()` with one
#'   fixed-effect binary `mi()` predictor modelled by `family = binomial()`.
#' @param missing Missing-data policy created by [miss_control()]. The default
#' keeps the existing complete-case behaviour. Among currently supported models,
#'   `missing = miss_control(response = "include")` is implemented for
#'   univariate Gaussian response masks, bivariate Gaussian partial-response
#'   rows without dense known covariance, and the documented count and
#'   positive-continuous routes (including Poisson, NB2, Gamma and Binomial
#'   ordinary `mu` random effects with `sd()` formulas, and Poisson, NB2 and
#'   Gamma with one structured animal, relmat, phylo or spatial intercept that
#'   has its own `sd(group, level = ...)` formula, or with one animal
#'   intercept-plus-slope block that has one `sd()` formula per coefficient).
#'   `missing = miss_control(predictor = "model")` is implemented for one `mi()`
#'   missing predictor in the documented family-specific routes. A univariate
#'   Gaussian response also supports two independent `mi()` predictors with
#'   fixed-effect models: two Gaussian models or one Gaussian plus one binary
#'   model, on the native engine only. No other two-predictor family pair is
#'   supported. For one predictor in the Gaussian location model, numeric
#'   Gaussian predictors may use a
#'   fixed-effect, one random-intercept, or one intercept-only structured
#'   Gaussian `impute` formula; binary, ordered categorical, unordered
#'   categorical, strict beta/proportion, zero-one beta boundary-proportion,
#'   beta-binomial denominator-aware proportion, Poisson, negative-binomial, or
#'   zero-truncated negative-binomial count, lognormal positive continuous,
#'   Gamma positive continuous, and Tweedie semi-continuous predictors may use
#'   one fixed-effect family-aware `impute_model()`. Poisson, binomial,
#'   nbinom2, beta, Gamma, lognormal, beta-binomial, and student responses
#'   each support one fixed-effect binary missing predictor with a
#'   Bernoulli/logit `impute_model()`, complete responses, and no random
#'   or structured response terms. `nbinom2()` also admits one
#'   fixed-effect Gaussian `impute_model()` for a continuous missing
#'   predictor (k = 1; no grouped/structured predictor model).
#' @param engine Computational engine. The default `"tmb"` uses the native
#'   `drmTMB` TMB backend. `"julia"` routes an admitted model to the DRModels.jl
#'   bridge: Gaussian, bivariate Gaussian, Student-t, lognormal, Poisson,
#'   NB2, Gamma, Beta, and Binomial on the fixed-effect route (several with
#'   an additional large-p `phylo()` or coupled location-scale phylo route),
#'   plus `truncated_nbinom2()`, `zero_one_beta()`, `tweedie()`,
#'   `beta_binomial()`, `skew_normal()`, `cumulative_logit()`,
#'   `biv_student()`, and `biv_lognormal()` on the fixed-effect route only.
#'   Same-target live tests use coefficients and log-likelihood within
#'   1e-4 and Wald SEs within 1e-3 relative against `engine = "tmb"`.
#'   Measured gaps at DRModels.jl source pin 19e5e2fe for `skew_normal()`,
#'   `cumulative_logit()`, `biv_student()`, and `biv_lognormal()` sit
#'   inside those bars; see NEWS and
#'   `tests/testthat/test-julia-family-skew_normal.R`,
#'   `test-julia-family-cumulative_logit.R`,
#'   `test-julia-family-biv_student.R`, and
#'   `test-julia-family-biv_lognormal.R`.
#'   These comparisons do not establish the same tolerances for every admitted
#'   family. See
#'   \code{vignette("julia-engine", package = "drmTMB")} for the full
#'   family-by-route table and current boundaries. `engine = "julia"` needs
#'   a local DRModels.jl checkout and the optional `JuliaCall` package, and
#'   it is not a drop-in replacement for every native-TMB workflow.
#'   `engine = "julia"` is exported but **experimental**: the first call in
#'   an R session prints a one-time notice, and the bridge is not being
#'   widened beyond the families and routes listed above.
#' @param REML Logical; use restricted maximum likelihood where the selected
#'   engine supports it. Native `engine = "tmb"` restricts the likelihood by
#'   marginalising the admitted fixed-effect mean coefficients. Validated
#'   Gaussian routes include ordinary random effects;
#'   mean-side [phylo()], [spatial()], [animal()], and [relmat()] effects; known
#'   sampling covariance through [meta_V()]; non-unit likelihood `weights`; and
#'   selected scale-side random or structured effects. Mean-side `spatial()`,
#'   `animal()`, and `relmat()` REML is deliberately limited to an unlabelled
#'   intercept or independent intercept-plus-one-numeric-slope term with a
#'   constant residual scale (`sigma ~ 1`, with no sigma random effect).
#'   Slope-only, labelled, multiple-slope, and matched non-phylogenetic
#'   mean-scale REML remain outside that route. The two bivariate
#' non-phylogenetic exceptions are matching labelled two-axis (`q = 2`) fixed-covariance
#'   location intercepts for `spatial(1 | p | site, coords = coords)` and
#'   `relmat(1 | p | id, K = K)` in `mu1` and `mu2`, with intercept-only
#'   `sigma1`, `sigma2`, and `rho12`, complete response pairs, unit weights, no
#'   known [meta_V()] covariance, and no additional ordinary random effect,
#' direct-SD formula, or `corpair()` regression. Only point-estimate recovery
#' has been checked for both; bivariate `relmat(..., Q = Q)` REML is unsupported.
#'   Aggregation and ordinary direct `sd()` scale formulae also remain
#'   unsupported under REML. For `binomial()` models, the bounded native route
#'   requires exactly one ordinary unlabelled `mu` random intercept or exactly
#'   one independent numeric slope. Fixed-only and multiple-term binomial
#'   models, correlated or labelled covariance blocks, structured effects,
#'   missing-data engines, and other extensions are not admitted under REML;
#'   use `REML = FALSE` for those models. The binomial route has diagnostic
#'   parity and finite-uncertainty evidence, not calibrated interval or coverage
#'   evidence. Every other non-Gaussian family rejects `REML = TRUE`; use
#' `REML = FALSE`. An internal experimental AGHQ plus Cox-Reid estimator is
#'   not a `drmTMB()` argument and is not what `REML = TRUE` runs. Public
#'   cumulative-logit random-slope fits remain maximum likelihood
#' and have point-estimate recovery evidence only.
#'   `engine = "julia"` admits `REML = TRUE` only on named routes. Checked
#'   Gaussian examples include fixed-effect location-scale, an ordinary `mu`
#'   intercept with numeric-only mean predictors, mean-only and scale-side
#'   phylogenetic terms, and selected
#'   `sd()`/`sd_phylo()` location-scale-scale fits. Documented bivariate
#'   Gaussian shapes include the residual-only model with constant `sigma1`,
#'   `sigma2`, and `rho12`; matching q = 2 mean intercepts with phylogenetic,
#'   spatial, or supplied-relatedness structure; and a q = 4 phylogenetic
#'   route. The residual-only and q = 2 cells have same-target bridge tests;
#'   the q = 4 route has no same-target R-bridge parity claim.
#'   The bridge also admits the measured Poisson phylogenetic-intercept
#'   REML cell. It refuses a Poisson ordinary `mu` `(1 | g)` before REML
#'   dispatch. A separately tested direct DRM.jl fit for that shape does not
#'   make it available through the R bridge. Gaussian ordinary mean effects with factor, character, or logical predictors
#'   are also refused before Julia starts. These are route-specific point-fit
#'   or same-target checks, not blanket interval or coverage permissions.
#'   Requests outside the admitted shapes may be refused by the bridge or
#'   DRModels.jl; do not infer bridge REML support from a family name alone.
#'
#'   Under native `REML = TRUE`, admitted mean fixed-effect coefficients are
#'   marginalised in the TMB objective rather than estimated as ordinary fixed
#'   parameters. [summary.drmTMB()] and [vcov.drmTMB()] can still report finite
#'   Wald standard errors for those coefficients from the full `sdreport`
#'   covariance, but [confint.drmTMB()] does not currently form Wald or profile
#'   intervals for REML-integrated mean coefficients. Wald rows return `NA`
#'   bounds with `conf.status = "wald_unavailable"`, and profiling such a mean
#'   coefficient can fail because the coefficient is not a top-level TMB
#'   parameter. Use `confint(..., method = "bootstrap")` when an interval for a
#'   REML mean coefficient is needed.
#' @param penalty Optional penalty / prior built by [drm_phylo_penalty()], or
#'   `NULL` (default) for plain maximum likelihood. A non-`NULL` penalty
#'   switches the fit to a penalized / maximum-a-posteriori (MAP) estimator that
#'   regularises a weakly-identified phylogenetic standard deviation; the fit is
#'   labeled `MAP` and `logLik()` returns the unpenalized data log-likelihood.
#'   Native `engine = "tmb"` only.
#' @param priors Optional fixed-effect normal priors, ridge penalties, or a
#'   Gamma prior on a random-intercept SD, created by [drm_priors()] or
#'   specified in a prior table; see [drm_resolve_priors()] for table syntax.
#'   Fixed-effect priors support Gaussian identity and binomial logit models
#'   with complete data and unit weights; Gaussian models may also include one or
#'   two independent mean random intercepts with distinct grouping partitions. The SD prior
#'   supports a complete-data, unit-weight Gaussian ML model with one or two
#'   unlabelled independent mean random intercepts, selected by group and
#'   `(Intercept)`. It acts on the
#'   natural SD scale and can be combined with fixed-effect priors. The Julia
#'   bridge currently refuses factor predictors in Gaussian mean
#'   random-intercept formulas. [drm_resolve_priors()] previews selections.
#'   Active priors produce
#'   penalized/MAP point estimates. Covariance is local penalized-Hessian
#'   curvature, not calibrated sampling covariance. Confidence intervals and
#'   likelihood comparisons are not implemented. Cannot be combined with
#'   `REML`, `estimator = "mspl"`, or `penalty`.
#' @param estimator Estimator for the native TMB route. The default `"ml"`
#'   preserves ordinary maximum likelihood. Experimental `"mspl"` implements
#'   the clean-room maximum softly-penalized likelihood criterion for one
#'   complete Bernoulli or grouped-binomial model with one ordinary
#'   q = 1 or correlated q = 2 grouping block. Supported links are
#'   `"logit"`, `"probit"` and `"cloglog"`. Kosmidis and Firth (2021,
#'   Theorem 1 and Section 3.1) establish finiteness for Jeffreys-prior
#'   penalised binomial fixed-effect GLMs under their conditions, including
#'   full-rank design and links such as logit, probit, and cloglog. That result
#'   motivates the fixed-effect penalty; it does not prove finiteness or
#'   interval calibration for a mixed model fitted through TMB-Laplace.
#'   drmTMB has directly checked its three link implementations in named
#'   Bernoulli mixed-model settings.
#'   Three limits are worth stating. The soft-penalty scale below is a *logit*
#'   delta-method constant, kept unchanged for all three links because using it
#'   for probit and cloglog was measured to cost about 1% of one standard error
#'   -- measured at `q = 1` with two fixed-effect columns, and not at `q = 2`.
#'   Under deep separation with a random slope the standard error is frequently
#'   unavailable for **every** link, logit included (see the `NA` note below);
#' in the most extreme scenarios measured this affected the large majority of
#' converged fits. The comparisons for probit and cloglog used **Bernoulli**
#'   responses with two fixed-effect columns, so grouped-binomial and wider
#'   designs inherit the `n_eff` extrapolation described next without direct
#'   measurement, for any link. For grouped binomial data, the
#'   soft-penalty scale `c_n = 2 * sqrt(p / n_eff)` uses
#'   `n_eff = sum(trials * frequency)`, the retained total number of Bernoulli
#'   trials, in place of the source paper's row count `n`; the two agree
#'   exactly when every row is a single Bernoulli trial (`trials = frequency
#'   = 1`). This is a deliberate grouped-data extension, not a claim that
#'   Sterzinger and Kosmidis's (2023) results carry over unchanged.
#'   `vcov()` and the `std_error`
#'   column of `summary()` are available: they invert the Hessian of the
#'   *unpenalized* Laplace log-likelihood evaluated at the MSPL estimate, so the
#'   penalty is used to obtain a finite estimate but not to describe sampling
#'   variability. **A standard error is reported; an interval is not claimed.**
#'   Likelihood comparisons (`logLik()`, `AIC`, `BIC`, `anova()`), profiles, and
#'   `confint()` remain deliberately unavailable. Do not form
#'   `coef ± 1.96 * se` by hand: separated binomial GLM results do not
#'   calibrate an interval for this mixed-model estimator, and the package
#'   has not admitted one. When the
#'   information matrix is not positive definite the standard errors are `NA`
#'   with a `drmTMB_mspl_wald_unavailable` warning rather than a fabricated
#'   number.
#' @param ... Reserved for future model options.
#'
#' @return A `drmTMB` fit object.
#' @export
#'
#' @examples
#' set.seed(20260525)
#' dat <- data.frame(
#'   y = 0.2 + 0.6 * seq(-1, 1, length.out = 24) + rnorm(24, sd = 0.5),
#'   x = seq(-1, 1, length.out = 24)
#' )
#' fit <- drmTMB(bf(y ~ x, sigma ~ 1), data = dat)
#' fit
drmTMB <- function(
  formula,
  family = stats::gaussian(),
  data,
  weights = NULL,
  control = list(),
  impute = NULL,
  missing = miss_control(),
  engine = c("tmb", "julia"),
  REML = FALSE,
  penalty = NULL,
  estimator = c("ml", "mspl"),
  ...,
  priors = NULL
) {
  fit_call <- match.call()
  family <- drm_eval_family_arg(substitute(family), parent.frame())
  if (!inherits(formula, "drm_formula")) {
    cli::cli_abort(
      "{.arg formula} must be created with {.fn drm_formula} or {.fn bf}."
    )
  }
  # `meta_V()` returns NULL. A trailing marker is often bound to `weights`
  # rather than `...`, so inspect the full unevaluated call (#1900).
  drm_abort_misplaced_formula_markers(
    match.call(expand.dots = FALSE),
    call_env = environment()
  )
  # Inspect `...` without forcing it: `subset = cyl == 4` must not fail with
  # "object 'cyl' not found" before this guard can name the argument (#1486).
  if (...length() > 0L) {
    drm_abort_unused_dots(
      names(match.call(expand.dots = FALSE)$...),
      n_dots = ...length(),
      call = environment()
    )
  }
  if (!is.data.frame(data)) {
    if (is.data.frame(family)) {
      cli::cli_abort(c(
        "{.fn drmTMB} expects {.code (formula, family, data)}, not {.code (formula, data, family)} as in {.fn glm}.",
        "x" = "{.arg family} received a data frame and {.arg data} received a family object.",
        "i" = "Use {.code drmTMB(bf(...), family = gaussian(), data = mydata)} or pass arguments in {.pkg drmTMB} order."
      ))
    }
    if (drm_is_likely_family_object(data)) {
      cli::cli_abort(c(
        "{.fn drmTMB} expects {.code (formula, family, data)}, not {.code (formula, data, family)} as in {.fn glm}.",
        "x" = "{.arg data} must be a data frame, not a family object.",
        "i" = "Pass the data frame as {.code data = ...} or as the third positional argument after {.arg family}."
      ))
    }
    cli::cli_abort("{.arg data} must be a data frame.")
  }
  # An unused factor level (e.g. left over from a `subset()` without
  # `droplevels()`) gives a design-matrix column of all zeros, which makes
  # the fit's Hessian singular: point estimates come back exactly right, but
  # every standard error is NA (Dinnage audit Md-E). Drop unused levels from
  # the factor columns that enter a FIXED-EFFECT design matrix, once, up
  # front. Responses, `mi()` predictors and random-effect / structured-marker
  # grouping variables keep their declared level sets: an ordinal response or
  # an imputed ordinal predictor with an empty category must still reach its
  # own "empty category" refusal rather than be silently re-levelled.
  # `droplevels()` itself rebuilds the factor and drops a contrasts
  # attribute, so `contrasts(f) <- contr.sum(3)` became treatment columns.
  # The helper drops unused levels and puts that attribute back (#1495).
  # `missing = miss_control(response = "include")` keeps rows with a missing
  # response; a malformed `missing` is reported by its own check below.
  keeps_missing_response <- identical(
    tryCatch(drm_parse_missing_control(missing)$response, error = function(e) NULL),
    "include"
  )
  data <- drm_droplevels_fixed_predictors(
    data, formula, drop_response = !keeps_missing_response
  )
  engine <- match.arg(engine)
  # Keep `weights` with the environment it was written in: a wrapper that
  # forwards `...` can have a variable with the same name (#1450, #1792).
  weights_expr <- NULL
  weights_env <- parent.frame()
  if (!base::missing(weights)) {
    weights_quo <- rlang::enquo0(weights)
    weights_expr <- rlang::quo_get_expr(weights_quo)
    weights_env <- rlang::quo_get_env(weights_quo)
  }
  estimator <- drm_match_estimator(estimator)
  if (is.data.frame(priors)) {
    priors <- drm_normalize_prior_table(priors, formula, family, data,
      REML = REML, estimator = estimator, penalty = penalty, impute = impute, control = control)
    # Save exact model-matrix targets so update cannot re-expand broad rules.
    prior_preview <- drm_resolve_priors_native(formula, family, data, priors)
    fit_call$priors <- drm_freeze_table_prior_specs(priors, prior_preview)
  }
  drm_validate_fixed_prior_request(priors, formula, family, data,
    REML = REML, estimator = estimator, penalty = penalty, impute = impute,
    control = control)
  # `biv_student()` used to abort here for `engine = "julia"` ("the Julia route
  # is deferred"), a family-specific gate that fired BEFORE the Julia family
  # registry was ever consulted. It is retired (A4, 2026-09-05): the registry
  # row in R/julia-family-registry.R is now the single admission authority for
  # this family, exactly as it is for every other one, and DRM.jl's
  # `_bridge_family("biv_student")` (src/bridge.jl) plus its bivariate Student-t
  # route (src/bivariate_student.jl) fit the same target -- measured at pin
  # 430ef64cc, see tests/testthat/test-julia-family-biv_student.R.
  drm_reject_smooth_terms(formula)
  drm_reject_censored_responses(formula)
  formula <- drm_desugar_double_bars(formula, data)
  formula_env <- drm_formula_env(formula, parent.frame())
  if (identical(engine, "julia") && drm_formula_has_temporal(formula)) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep effects are implemented only by the native TMB Gaussian route.",
      "i" = "Use {.code engine = \"tmb\"} with {.code family = gaussian()}."
    ))
  }
  if (identical(engine, "julia")) {
    if (drm_prior_uses_native_only_targets(priors, formula = formula)) {
      cli::cli_abort(c(
        "The Julia bridge prior-table contract does not support this combination of prior targets.",
        "i" = "Use {.code engine = \"tmb\"} for prior combinations outside the admitted bridge contract."
      ))
    }
    if (drm_is_mspl(estimator)) {
      cli::cli_abort(
        "Experimental MSPL is implemented only for {.code engine = \"tmb\"}."
      )
    }
    if (!is.null(penalty)) {
      cli::cli_abort(
        "{.arg penalty} is not supported with {.code engine = \"julia\"} yet."
      )
    }
    drm_julia_experimental_notice()
    has_prior_sd_target <- !is.null(priors) && any(vapply(priors, function(p) {
      inherits(p, c("drm_sd_prior", "drm_residual_sd_prior"))
    }, logical(1)))
    weights_absent <- drm_julia_weights_absent(
      base::missing(weights), weights_expr, data, weights_env
    )
    if (has_prior_sd_target && !weights_absent) {
      bridge_weights <- drm_julia_sd_prior_weights(weights_expr, data, weights_env)
      return(drmTMB_julia_bridge(
        formula = formula, family = family, data = data, env = formula_env,
        weights_missing = FALSE, weights = bridge_weights, control = control,
        impute = impute, missing = missing, REML = drm_control_flag(REML, "REML"),
        priors = priors, call = fit_call
      ))
    }
    return(drmTMB_julia_bridge(
      formula = formula,
      family = family,
      data = data,
      env = formula_env,
      weights_missing = weights_absent,
      control = control,
      impute = impute,
      missing = missing,
      REML = drm_control_flag(REML, "REML"),
      priors = priors,
      call = fit_call
    ))
  }
  control <- if (drm_fixed_priors_active(priors)) drm_prior_control(control) else drm_parse_control(control)
  missing_control <- drm_parse_missing_control(missing)
  # A-2 (#1332, #1484): fail on NA predictors only when the caller supplies
  # `missing =` with a control built as `miss_control()` or
  # `miss_control(predictor = "fail")`, not when they only set
  # `response = "include"` (row drop for incomplete predictors stays). The
  # evaluated control decides, so `missing = ctl` behaves like its literal call.
  if (
    "missing" %in% names(as.list(fit_call))[-1L] &&
      drm_missing_explicit_predictor_fail(missing)
  ) {
    drm_validate_complete_predictors(formula, data)
  }
  REML <- drm_control_flag(REML, "REML")
  penalty <- drm_parse_phylo_penalty(penalty)

  weights_full <- evaluate_likelihood_weights_arg(
    weights_expr = weights_expr,
    data = data,
    env = weights_env
  )
  drm_validate_fixed_prior_request(priors, formula, family, data,
    REML = REML, estimator = estimator, penalty = penalty, impute = impute,
    weights = weights_full, control = control)
  drm_abort_mi_zero_weight_missing_in_data(data, weights_full, impute)

  family_type <- drm_family_type(family)
  if (drm_formula_has_temporal(formula) && !identical(family_type, "gaussian")) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep effects are implemented only for univariate Gaussian models.",
      "i" = "Use {.code family = gaussian()} with a temporal term in the {.code mu} formula."
    ))
  }
  if (drm_formula_has_temporal(formula) && isTRUE(REML)) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep Gaussian models currently use maximum likelihood.",
      "i" = "Set {.code REML = FALSE}."
    ))
  }
  drm_validate_mspl_request(
    estimator = estimator,
    engine = engine,
    family = family,
    family_type = family_type,
    REML = REML,
    penalty = penalty,
    impute = impute,
    missing_control = missing_control,
    control = control
  )
  n_rows_before_mspl_filter <- nrow(data)
  input_data <- data
  mspl_frequency_rows <- drm_mspl_filter_frequency_rows(
    data,
    weights_full,
    estimator
  )
  data <- mspl_frequency_rows$data
  weights_full <- mspl_frequency_rows$weights
  if (
    family_type %in% c("biv_lognormal", "biv_student") &&
      !is.null(weights_expr)
  ) {
    family_label <- paste0(family_type, "()")
    cli::cli_abort(
      "{.val {family_label}} does not support a {.arg weights} argument; implicit likelihood weights are one."
    )
  }
  if (identical(family_type, "biv_student") && !is.null(penalty)) {
    cli::cli_abort(
      "{.fn biv_student} does not support {.arg penalty}; penalized fits are deferred."
    )
  }
  # Binomial O2 joint-Laplace restricted likelihood (doc 224): `binomial` is admitted. Marginalising
  # `beta_mu` via the existing Laplace fold IS the joint-Laplace restricted likelihood,
  # which equals glmmTMB(REML = TRUE) (identical fixed-effect-into-random construction).
  # Other non-Gaussian families remain gated: their nominal object is the external
  # nested AGHQ + Cox-Reid-style observed-information profile, not this fold.
  if (isTRUE(REML) && !family_type %in% c("gaussian", "biv_gaussian", "binomial")) {
    cli::cli_abort(c(
      "{.arg REML} is implemented for univariate/bivariate Gaussian and binomial models.",
      "i" = "Use {.code family = gaussian()}, {.code biv_gaussian()}, or {.code binomial()}, or set {.code REML = FALSE}."
    ))
  }
  if (
    isTRUE(REML) &&
      drm_reml_missing_engine_engages(
        missing_control,
        formula,
        data
      )
  ) {
    if (
      identical(missing_control$response, "include") &&
        drm_reml_formula_has_structured_location(formula) &&
        drm_reml_response_is_missing(formula, data)
    ) {
      drm_abort_reml_structured_missing_response()
    }
    cli::cli_abort(c(
      "{.arg REML} is not implemented with explicit missing-data engines yet.",
      "x" = "The model variables contain missing values and {.arg missing} requests a non-default engine.",
      "i" = "Use the default {.code missing = miss_control()}, drop the incomplete rows, or set {.code REML = FALSE}."
    ))
  }
  if (isTRUE(REML) && !is.null(penalty)) {
    cli::cli_abort(c(
      "{.arg REML} and {.arg penalty} cannot be combined.",
      "i" = "A penalized fit is a maximum-a-posteriori (MAP) estimator and REML is a restricted-likelihood estimator; they are different estimators of the variance components.",
      "i" = "Use one of {.code REML = TRUE} or {.code penalty = drm_phylo_penalty(...)}, not both."
    ))
  }
  if (
    identical(missing_control$response, "include") &&
      !family_type %in% drm_missing_response_families()
  ) {
    cli::cli_abort(c(
      "{.code miss_control(response = \"include\")} is not implemented for the {.val {family_type}} response family yet.",
      "x" = "Missing-response masking is currently validated for {.code gaussian()}, {.code biv_gaussian()}, {.fn biv_lognormal}, {.fn biv_student}, {.fn student}, {.fn skew_normal}, {.fn lognormal}, {.code Gamma(link = \"log\")}, {.fn tweedie}, {.code binomial()}, {.code poisson()}, {.code nbinom2()}, {.code beta_family()}, {.fn zero_one_beta}, {.fn beta_binomial}, {.fn cumulative_logit}, and the non-hurdle {.fn truncated_nbinom2} route.",
      "i" = "Use {.code missing = miss_control(response = \"drop\")} (complete-case) for a {.val {family_type}} response until its observed-data likelihood slice lands."
    ))
  }
  if (
    identical(missing_control$predictor, "model") &&
      !family_type %in% drm_missing_predictor_families()
  ) {
    cli::cli_abort(c(
      "{.code miss_control(predictor = \"model\")} is not implemented for the {.val {family_type}} response family yet.",
      "x" = "Missing-predictor {.fn mi} models are currently validated only for {.code gaussian()} responses (the broad predictor-family catalogue), {.code nbinom2()} responses (one binary or one Gaussian missing predictor), and {.code poisson()}/{.code binomial()}/{.code beta_family()}/{.code Gamma(link = \"log\")}/{.fn lognormal}/{.fn beta_binomial}/{.fn student} responses (one binary missing predictor).",
      "i" = "Use complete predictors, or {.code missing = miss_control(predictor = \"fail\")}, for a {.val {family_type}} response until its {.fn mi} slice lands."
    ))
  }
  if (!family_type %in% drm_missing_predictor_families() && !is.null(impute)) {
    cli::cli_abort(c(
      "{.arg impute} is not implemented for the {.val {family_type}} response family yet.",
      "x" = "{.fn mi} predictor models are currently validated only for {.code gaussian()}, {.code poisson()}, {.code binomial()}, {.code nbinom2()}, {.code beta_family()}, {.code Gamma(link = \"log\")}, {.fn lognormal}, {.fn beta_binomial}, and {.fn student} responses.",
      "i" = "Drop {.arg impute} (or use a supported response) for a {.val {family_type}} model until its {.fn mi} slice lands."
    ))
  }
  if (isTRUE(control$sparse_fixed) && !identical(family_type, "gaussian")) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices are implemented only for univariate Gaussian models in this phase.",
      "i" = "Use {.code family = gaussian()} with a fixed-effect {.code mu} formula, or set {.code sparse_fixed = FALSE}."
    ))
  }
  if (
    isTRUE(control$aggregate_gaussian) &&
      !identical(family_type, "gaussian")
  ) {
    cli::cli_abort(c(
      "Gaussian aggregation is implemented only for univariate Gaussian models in this phase.",
      "i" = "Use {.code family = gaussian()} with a fixed-effect {.code mu} formula, or set {.code aggregate_gaussian = FALSE}."
    ))
  }
  if (!identical(family_type, "biv_gaussian")) {
    reject_corpair_formula_entries(formula$entries)
  }
  spec <- switch(
    family_type,
    gaussian = drm_build_gaussian_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      control = control,
      impute = impute,
      missing = missing_control
    ),
    student = drm_build_student_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    skew_normal = drm_build_skew_normal_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    lognormal = drm_build_lognormal_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    gamma = drm_build_gamma_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    tweedie = drm_build_tweedie_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    beta = drm_build_beta_ls_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    zero_one_beta = drm_build_zero_one_beta_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    beta_binomial = drm_build_beta_binomial_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    binomial = drm_build_binomial_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control,
      link = family$link
    ),
    cumulative_logit = drm_build_cumulative_logit_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    poisson = drm_build_poisson_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    nbinom2 = drm_build_nbinom2_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      impute = impute,
      missing = missing_control
    ),
    truncated_nbinom2 = drm_build_truncated_nbinom2_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    biv_gaussian = drm_build_biv_gaussian_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    biv_lognormal = drm_build_biv_lognormal_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    ),
    biv_student = drm_build_biv_student_spec(
      formula,
      data,
      env = formula_env,
      weights = weights_full,
      missing = missing_control
    )
  )

  # check_drm()'s dropped_rows row reads spec$keep, a logical vector the
  # family builders compute relative to the (possibly MSPL-filtered) `data`
  # above -- so it never saw rows MSPL discarded before any builder ran, and
  # reported "no rows were dropped" even when MSPL had discarded some
  # (Dinnage audit Md-N). Re-express spec$keep relative to the ORIGINAL
  # input data by threading mspl_frequency_rows$kept through: FALSE for every
  # row MSPL discarded, and the builder's own keep value for every row MSPL
  # kept. A no-op when MSPL is not in use (kept is then seq_len(nrow(data))).
  if (!is.null(spec$keep)) {
    keep_full <- rep(FALSE, n_rows_before_mspl_filter)
    keep_full[mspl_frequency_rows$kept] <- spec$keep
    spec$keep <- keep_full
  }
  spec$input_data <- input_data

  drm_fit_spec(
    spec = spec,
    formula = formula,
    family = family,
    control = control,
    REML = REML,
    penalty = penalty,
    estimator = estimator,
    priors = priors,
    fit_call = fit_call
  )
}

drm_prior_penalty_hessian <- function(spec, opt) {
  n <- length(opt$par)
  hessian <- matrix(0, n, n)
  parameter_names <- names(opt$par)
  add_diagonal <- function(position, value) {
    if (length(position) == 1L && !is.na(position) &&
        is.finite(value) && position >= 1L && position <= n) {
      hessian[position, position] <<- hessian[position, position] + value
    }
  }

  fixed <- spec$resolved_priors
  if (is.data.frame(fixed) && nrow(fixed) > 0L) {
    for (i in seq_len(nrow(fixed))) {
      positions <- which(parameter_names == paste0("beta_", fixed$dpar[[i]]))
      column <- as.integer(fixed$matrix_column[[i]])
      if (length(positions) < column) next
      position <- positions[[column]]
      delta <- opt$par[[position]] - fixed$mean[[i]]
      value <- if (identical(fixed$kind[[i]], "student_t")) {
        df <- fixed$df[[i]]
        scale2 <- fixed$sd[[i]]^2
        (df + 1) * (df * scale2 - delta^2) / (df * scale2 + delta^2)^2
      } else {
        fixed$precision[[i]]
      }
      add_diagonal(position, value)
    }
  }

  sd_count <- length(spec$tmb_data$prior_sd_index)
  if (sd_count > 0L) {
    for (i in seq_len(sd_count)) {
      dpar_code <- spec$tmb_data$prior_sd_dpar[[i]]
      parameter <- if (dpar_code == 0L) "log_sd_mu" else "beta_sigma"
      index <- spec$tmb_data$prior_sd_index[[i]] + 1L
      positions <- which(parameter_names == parameter)
      if (length(positions) < index) next
      position <- positions[[index]]
      add_diagonal(position,
        spec$tmb_data$prior_sd_rate[[i]] * exp(opt$par[[position]]))
    }
  }

  correlation_priors <- spec$resolved_correlation_prior
  if (is.data.frame(correlation_priors) && nrow(correlation_priors) > 0L) {
    for (i in seq_len(nrow(correlation_priors))) {
      target <- correlation_priors[i, , drop = FALSE]
      is_rho12 <- identical(target$dpar[[1L]], "rho12")
      parameter <- if (is_rho12) "beta_rho12" else "eta_cor_mu"
      positions <- which(parameter_names == parameter)
      index <- if (is_rho12) 1L else match(target$block[[1L]], spec$random$mu$cor_labels)
      if (is.na(index) || length(positions) < index) next
      position <- positions[[index]]
      bound <- if (is_rho12) 0.999999 else 0.99999999
      gradient <- function(x) {
        rho <- bound * tanh(x)
        2 * (target$eta[[1L]] - 1) * rho * bound * (1 - tanh(x)^2) /
          (1 - rho^2)
      }
      step <- 1e-5 * max(1, abs(opt$par[[position]]))
      curvature <- (gradient(opt$par[[position]] + step) -
        gradient(opt$par[[position]] - step)) / (2 * step)
      add_diagonal(position, curvature)
    }
  }
  hessian
}

drm_fit_hessian_diagnostics <- function(obj, opt, sdr, spec, prior_active) {
  # Respect skipped uncertainty for ordinary and experimental MSPL fits.
  # Prior fits still need curvature for their convergence classification.
  if (is.null(sdr) && (!prior_active || identical(spec$estimator, "MSPL"))) {
    return(list(
      pd_penalized = NA, covariance_penalized = NULL,
      pd_unpenalized = NA,
      prior_held_params = data.frame(name = character(), kind = character()),
      hessian_penalized = NULL, hessian_unpenalized = NULL
    ))
  }
  covariance <- if (is.null(sdr)) NULL else sdr$cov.fixed
  pd_penalized <- if (is.null(sdr)) NA else isTRUE(sdr$pdHess)
  hessian_penalized <- if (
    is.matrix(covariance) && nrow(covariance) == length(opt$par) &&
      ncol(covariance) == length(opt$par) && all(is.finite(covariance))
  ) {
    tryCatch(solve(covariance), error = function(e) NULL)
  } else if (prior_active) {
    # This is the same marginal fixed-effect Hessian used by TMB::sdreport,
    # without computing or reporting standard errors when they were skipped.
    hessian <- tryCatch(stats::optimHess(opt$par, obj$fn, obj$gr),
      error = function(e) NULL)
    if (!is.null(hessian) && all(is.finite(hessian))) {
      pd_penalized <- !inherits(try(chol(hessian), silent = TRUE), "try-error")
      covariance <- tryCatch(solve(hessian), error = function(e) NULL)
    }
    hessian
  } else {
    NULL
  }
  if (!is.null(hessian_penalized) && all(is.finite(hessian_penalized))) {
    prior_hessian <- drm_prior_penalty_hessian(spec, opt)
    hessian_unpenalized <- hessian_penalized - prior_hessian
    held <- drm_prior_held_parameters(
      hessian_penalized,
      hessian_unpenalized,
      names(opt$par)
    )
    values <- tryCatch(
      eigen((hessian_unpenalized + t(hessian_unpenalized)) / 2,
        symmetric = TRUE, only.values = TRUE)$values,
      error = function(e) numeric()
    )
    scale <- if (length(values) > 0L) max(1, max(abs(values))) else Inf
    pd_unpenalized <- length(values) == length(opt$par) &&
      all(is.finite(values)) && min(values) > 1e-8 * scale
  } else {
    hessian_unpenalized <- NULL
    held <- data.frame(name = character(), kind = character())
    pd_unpenalized <- FALSE
  }
  list(
    pd_penalized = isTRUE(pd_penalized) && !is.null(hessian_penalized),
    covariance_penalized = if (isTRUE(pd_penalized)) covariance else NULL,
    pd_unpenalized = isTRUE(pd_unpenalized),
    prior_held_params = held,
    hessian_penalized = hessian_penalized,
    hessian_unpenalized = hessian_unpenalized
  )
}

drm_fit_spec <- function(
  spec,
  formula,
  family,
  control,
  REML = FALSE,
  penalty = NULL,
  estimator = "ml",
  fit_call = NULL,
  priors = NULL
) {
  if (is.null(fit_call)) {
    fit_call <- match.call()
  }
  fit_once <- function(spec, control) {
    drm_fit_spec_once(
      spec = spec, formula = formula, family = family, control = control,
      REML = REML, penalty = penalty, estimator = estimator,
      fit_call = fit_call, priors = priors
    )
  }
  if (!drm_skew_normal_slant_restarts_wanted(spec, control)) {
    return(fit_once(spec, control))
  }
  drm_skew_normal_slant_restarts(spec, control, fit_once)
}

# Slant restarts for a skew-normal fit with random effects.
#
# In the mean-and-SD parameterisation that `skew_normal()` uses, the score in
# the slant `nu` is exactly zero at `nu = 0`, so the Gaussian fit is always a
# stationary point. The start takes the sign of the slant from the sample
# skewness of the fixed-effect residuals (`skew_normal_nu_start()`). Without
# random effects that sign is the sign of the likelihood's own preference, so
# the optimiser moves away from zero. With random effects those residuals
# still contain the group effects, the sign can be wrong, and the optimiser
# then walks down to `nu = 0` and stops there with code 0 (19 of 120 simulated
# `(1 | g)` data sets; which ones depended on the units of the response).
#
# The fit is therefore rerun from its own estimates with the slant intercept
# at +2 and at -2 (other `nu` coefficients at 0). A rerun replaces the fit only
# when its log-likelihood is higher by more than `gain` and
# `convergence_status()` calls it "converged" or "boundary", so a slant that
# runs away is never preferred. A user-supplied `start` or `multi_start > 1`
# switches the reruns off. Same rule as DRModels.jl `_skew_re_slant_restarts`.
drm_skew_normal_slant_restarts_wanted <- function(spec, control) {
  identical(spec$model_type, "skew_normal") &&
    length(spec$random_names) > 0L &&
    isTRUE(NCOL(spec$X$nu) > 0L) &&
    length(control$start) == 0L &&
    is.null(spec[["start_override"]]) &&
    !isTRUE(control$multi_start > 1L)
}

drm_skew_normal_slant_restarts <- function(
  spec,
  control,
  fit_once,
  slants = c(2, -2),
  gain = 1e-5
) {
  # The reruns read the estimates from the TMB object, so every run keeps the
  # whole fit; the user's storage settings are applied once, to the chosen fit.
  control_run <- control
  control_run$keep_tmb_object <- TRUE
  control_run$keep_data <- TRUE
  control_run$keep_model_frame <- TRUE
  run <- function(spec) {
    conditions <- list()
    fit <- withCallingHandlers(
      fit_once(spec, control_run),
      warning = function(w) {
        conditions[[length(conditions) + 1L]] <<- w
        invokeRestart("muffleWarning")
      },
      message = function(m) {
        conditions[[length(conditions) + 1L]] <<- m
        invokeRestart("muffleMessage")
      }
    )
    list(fit = fit, conditions = conditions)
  }
  best <- run(spec)
  estimates <- tryCatch(
    best$fit$obj$env$parList(
      best$fit$opt$par,
      par = best$fit$tmb_state$last.par.best
    ),
    error = function(e) NULL
  )
  attempts <- data.frame(
    slant_start = NA_real_,
    logLik = as.numeric(best$fit$logLik),
    convergence_status = as.character(convergence_status(best$fit))[[1L]],
    selected = TRUE,
    stringsAsFactors = FALSE
  )
  usable <- !is.null(estimates) &&
    all(is.finite(unlist(estimates[names(spec$start)], use.names = FALSE)))
  if (usable) {
    restart_spec <- spec
    for (name in intersect(names(spec$start), names(estimates))) {
      if (length(spec$start[[name]]) == length(estimates[[name]])) {
        restart_spec$start[[name]][] <- estimates[[name]]
      }
    }
    intercept <- match("(Intercept)", colnames(spec$X$nu), nomatch = 1L)
    for (slant in slants) {
      restart_spec$start$beta_nu[] <- 0
      restart_spec$start$beta_nu[[intercept]] <- slant
      candidate <- tryCatch(run(restart_spec), error = function(e) NULL)
      row <- data.frame(
        slant_start = slant,
        logLik = NA_real_,
        convergence_status = "error",
        selected = FALSE,
        stringsAsFactors = FALSE
      )
      if (!is.null(candidate)) {
        row$logLik <- as.numeric(candidate$fit$logLik)
        row$convergence_status <-
          as.character(convergence_status(candidate$fit))[[1L]]
        best_loglik <- as.numeric(best$fit$logLik)
        if (
          is.finite(row$logLik) &&
            row$convergence_status %in% c("converged", "boundary") &&
            (!is.finite(best_loglik) || row$logLik > best_loglik + gain)
        ) {
          best <- candidate
          attempts$selected <- FALSE
          row$selected <- TRUE
        }
      }
      attempts <- rbind(attempts, row)
    }
  }
  for (condition in best$conditions) {
    if (inherits(condition, "warning")) warning(condition) else message(condition)
  }
  fit <- best$fit
  fit$slant_restart_attempts <- attempts
  drm_apply_storage_control(fit, control)
}

drm_fit_spec_once <- function(
  spec,
  formula,
  family,
  control,
  REML = FALSE,
  penalty = NULL,
  estimator = "ml",
  fit_call = NULL,
  priors = NULL
) {
  if (is.null(priors) && !is.null(spec$priors)) priors <- spec$priors
  if (is.null(fit_call)) {
    fit_call <- match.call()
  }

  if (
    isTRUE(REML) &&
      is.list(spec$structured) &&
      is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has)
  ) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep models are currently implemented with maximum likelihood only.",
      "i" = "Use {.code REML = FALSE}."
    ))
  }

  spec$response_names <- drm_spec_response_names(spec)
  spec <- add_covariance_probe_parameter(spec)
  drm_validate_binomial_q2_context(spec, REML = REML)
  spec <- drm_apply_estimator_spec(
    spec,
    REML = REML,
    estimator = estimator
  )
  spec <- drm_apply_phylo_penalty_spec(spec, penalty)
  if (!is.null(priors)) {
    drm_validate_fixed_prior_request(priors, formula, family, spec$data,
      REML = REML, estimator = estimator, penalty = penalty, control = control)
    drm_validate_fixed_prior_designs(spec)
    spec <- drm_apply_fixed_priors_spec(spec, priors, formula = formula, family = family)
    spec$priors <- priors
    if (drm_fixed_priors_active(priors)) spec$estimator <- "MAP"
  }
  if (is.null(control$logsigma_clamp)) {
    spec$tmb_data$use_logsigma_clamp <- 0L
    spec$tmb_data$logsigma_clamp <- c(-12, 12, 3)
  } else {
    spec$tmb_data$use_logsigma_clamp <- 1L
    spec$tmb_data$logsigma_clamp <- c(
      control$logsigma_clamp[[1L]],
      control$logsigma_clamp[[2L]],
      control$logsigma_clamp_margin
    )
  }
  # Per-group direct-SD ADREPORT is opt-in: it makes the joint ADREPORT covariance
  # n_group x n_group, which `vcov()` reads under REML. See `drm_control()`.
  spec$tmb_data$report_group_sd <- as.integer(isTRUE(control$se_group_sd))
  if (!is.null(control$start) && length(control$start) > 0L) {
    public_override <- drm_translate_public_start_override(spec, control$start)
    base_override <- if (is.null(spec$start_override)) list() else spec$start_override
    spec$start_override <- utils::modifyList(base_override, public_override)
  }
  spec <- drm_apply_start_override(spec)
  spec <- drm_complete_shared_tmb_parameters(spec)

  # First-slice response rescaling (#1751): fit simple Gaussian / Student-t
  # location-scale models on y / sd(y), then evaluate on the original data with
  # the clamp band shifted by log(scale), so the retained objective is the
  # fitted likelihood in original units. NULL = ordinary path.
  rescale_pre <- NULL
  rescale_plan <- drm_rescale_plan(spec, control, REML, estimator, priors, penalty)
  if (!is.null(rescale_plan)) {
    rescale_pre <- drm_rescale_prefit(spec, control, rescale_plan)
    if (!is.null(rescale_pre)) {
      spec$tmb_data$logsigma_clamp[1:2] <-
        spec$tmb_data$logsigma_clamp[1:2] + log(rescale_plan$scale)
      spec$rescale_y <- list(scale = rescale_plan$scale)
    }
  }

  mi_quad_abort <- drm_spec_uses_mi_quadrature_abort(spec)
  obj <- tryCatch(
    TMB::MakeADFun(
      data = spec$tmb_data,
      parameters = spec$start,
      map = spec$map,
      random = spec$tmb_random_names,
      DLL = "drmTMB",
      silent = TRUE
    ),
    error = function(e) {
      if (isTRUE(mi_quad_abort)) {
        drm_rethrow_mi_quadrature_error(e)
      }
      stop(e)
    }
  )
  if (isTRUE(mi_quad_abort)) {
    drm_probe_mi_quadrature_objective(obj, obj$par, "starting")
  }

  temporal_starts <- if (
    is.list(spec$structured) &&
      is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has)
  ) {
    drm_temporal_persistence_starts(obj, spec$structured$temporal_mu)
  } else {
    NULL
  }
  if (
    !is.null(temporal_starts) &&
      !is.null(control$multi_start) &&
      control$multi_start > 1L
  ) {
    cli::cli_warn(c(
      "{.code drm_control(multi_start = {control$multi_start})} is not used for temporal fits.",
      "i" = "Temporal fits use fixed structure-specific starting values instead; inspect {.code fit$temporal_start_attempts}."
    ))
  }
  if (!is.null(rescale_pre)) {
    rescale_pre <- drm_rescale_finish(rescale_pre, obj)
    optimizer <- rescale_pre$optimizer
  } else {
    optimizer <- drm_optimize_with_preset_retry(
      obj,
      control,
      starts = temporal_starts
    )
    if (length(temporal_starts) > 1L || isTRUE(control$multi_start > 1L)) {
      drm_restore_start_state(obj, optimizer$opt)
    }
  }
  attr(optimizer$opt, "drm_start_state") <- NULL
  if (!is.null(temporal_starts) && is.data.frame(optimizer$start_attempts)) {
    temporal_structure <- spec$structured$temporal_mu$structure
    theta_position <- match("theta_temporal", names(obj$par))
    if (identical(temporal_structure, "ar1")) {
      optimizer$start_attempts$persistence_start <- vapply(
        temporal_starts,
        function(start) tanh(start[[theta_position]]),
        numeric(1L)
      )
    } else if (identical(temporal_structure, "homtoep")) {
      theta_positions <- which(names(obj$par) == "theta_temporal")
      for (lag in seq_along(theta_positions)) {
        optimizer$start_attempts[[paste0("partial_autocorrelation_lag", lag, "_start")]] <- vapply(
          temporal_starts,
          function(start) tanh(start[[theta_positions[[lag]]]]),
          numeric(1L)
        )
      }
    } else {
      optimizer$start_attempts$decay_start <- vapply(
        temporal_starts,
        function(start) exp(start[[theta_position]]),
        numeric(1L)
      )
    }
  }
  opt <- optimizer$opt
  if (isTRUE(control$newton_polish) && is.null(rescale_pre)) {
    opt <- drm_newton_polish(opt, obj$fn, obj$gr)
    optimizer$opt <- opt
    optimizer$selected$objective <- opt$objective
    optimizer$selected$convergence <- opt$convergence
    optimizer$selected$message <- opt$message
    selected_attempt <- which(optimizer$attempts$selected)
    optimizer$attempts$objective[selected_attempt] <- opt$objective
    optimizer$attempts$convergence[selected_attempt] <- opt$convergence
    optimizer$attempts$message[selected_attempt] <- if (is.null(opt$message)) {
      NA_character_
    } else {
      opt$message
    }
  }
  restarted <- if (is.null(rescale_pre)) drm_restart_false_convergence(
    opt,
    obj,
    control = optimizer$selected$control,
    method = control$optimizer_method
  ) else opt
  if (!identical(restarted, opt)) {
    opt <- restarted
    optimizer$opt <- opt
    optimizer$selected$objective <- opt$objective
    optimizer$selected$convergence <- opt$convergence
    optimizer$selected$message <- opt$message
    selected_attempt <- which(optimizer$attempts$selected)
    optimizer$attempts$objective[selected_attempt] <- opt$objective
    optimizer$attempts$convergence[selected_attempt] <- opt$convergence
    optimizer$attempts$message[selected_attempt] <- opt$message
  }
  if (isTRUE(mi_quad_abort)) {
    drm_probe_mi_quadrature_objective(obj, opt$par, "fitted")
  }
  drm_warn_mi_quadrature_inaccurate(spec, obj$env$parList())
  drm_warn_if_not_converged(opt)
  drm_warn_if_nonfinite_objective(opt)
  drm_pin_tmb_object_to_optimum(obj, opt)
  drm_warn_if_clamp_active(obj, spec)
  tmb_state <- drm_tmb_selected_state(obj, opt)

  # Store the final outer gradient at `opt$par` here, at fit time, so it is a
  # property of the fit rather than something computed lazily (and only when
  # `obj` was retained) inside `check_drm()`'s `check_fixed_gradient()`
  # (`R/check.R`). `obj$gr()` mutates `obj$env$last.par` as a side effect
  # (independent of the `par` argument it is handed), so re-pin to `tmb_state`
  # immediately after -- this evaluation must not leak into what `report()`
  # sees below, per the selected-optimum invariant (docs/design/35).
  fit_gradient <- drm_fit_gradient(obj, opt)
  # A rescaled fit reports the gradient the optimizer actually drove to zero (on
  # the standardised scale), so the convergence flag does not depend on units.
  if (!is.null(rescale_pre)) fit_gradient <- rescale_pre$gradient
  drm_pin_tmb_object_to_optimum(obj, opt, tmb_state)
  if (!is.null(spec$resolved_sd_prior)) {
    checked <- drm_sd_prior_check_score(opt, fit_gradient$gradient, spec$tmb_data$prior_sd_index + 1L)
    if (!identical(checked$convergence, opt$convergence)) {
      opt <- checked
      optimizer$selected$convergence <- opt$convergence
      optimizer$selected$message <- opt$message
      selected_attempt <- which(optimizer$attempts$selected)
      optimizer$attempts$convergence[selected_attempt] <- opt$convergence
      optimizer$attempts$message[selected_attempt] <- opt$message
      drm_warn_if_not_converged(opt)
    }
  }

  uncertainty <- drm_compute_uncertainty(
    obj,
    opt,
    control,
    estimator = spec$estimator,
    hessian_fixed = if (!is.null(rescale_pre)) rescale_pre$hessian else NULL
  )
  sdr <- uncertainty$sdr
  prior_active <- drm_fixed_priors_active(priors)
  prior_hessian <- drm_fit_hessian_diagnostics(obj, opt, sdr, spec, prior_active)
  drm_pin_tmb_object_to_optimum(obj, opt, tmb_state)
  relative_gradient <- if (!is.null(rescale_pre)) {
    # The stored gradient is the standardised one; pair it with the
    # standardised parameters and objective.
    drm_convergence_relative_gradient(
      fit_gradient$gradient,
      rescale_pre$par_internal,
      rescale_pre$objective_internal
    )
  } else drm_convergence_relative_gradient(
    fit_gradient$gradient,
    opt$par,
    opt$objective
  )
  # sdreport() can leave the mutable full parameter vector at a Hessian
  # perturbation. Use the selected pre-SE state for random/marginalized entries;
  # parList still takes fixed parameters from opt$par and does not mutate obj.
  par_list <- obj$env$parList(opt$par, par = tmb_state$last.par.best)
  par <- split_tmb_parameters(par_list, spec)
  missing_data <- drm_finalize_missing_data(spec$missing_data, par_list, spec)

  # Report AT the optimum. `drm_compute_uncertainty()` above runs
  # `TMB::sdreport()`, whose finite-difference Hessian stencil leaves
  # `obj$env$last.par` a step away from the optimum (measured: 1e-3). A bare
  # `obj$report()` defaults to `last.par`, so reporting here evaluated every
  # REPORT()ed quantity at that perturbed state -- which made `phylo_penalty`,
  # and therefore `logLik`, wrong for every penalized fit whenever standard
  # errors were requested.
  #
  # `tmb_state` was captured at line 621, BEFORE sdreport, so it holds the clean
  # optimum. Pass it to `report()` rather than re-pinning with
  # `drm_pin_tmb_object_to_optimum()`: the pin MUTATES `obj$env$last.par`, and
  # that mutation persists into the returned fit, changing the state every later
  # consumer sees (conditional modes, fitted effects). Reporting is a read, so it
  # must not have a side effect -- this evaluates at the optimum and leaves the
  # object exactly as it found it.
  objective_report <- obj$report(tmb_state$last.par.best)
  phylo_penalty_report <- objective_report$phylo_penalty
  phylo_penalty_value <- if (is.null(phylo_penalty_report)) {
    0
  } else {
    as.numeric(phylo_penalty_report)
  }
  fixed_prior_value <- if (is.null(objective_report$fixed_prior_penalty)) 0 else
    as.numeric(objective_report$fixed_prior_penalty)
  sd_prior_value <- if (is.null(objective_report$sd_prior_penalty)) 0 else
    as.numeric(objective_report$sd_prior_penalty)
  residual_sd_prior_value <- if (is.null(objective_report$residual_sd_prior_penalty)) 0 else
    as.numeric(objective_report$residual_sd_prior_penalty)
  correlation_prior_value <- if (is.null(objective_report$correlation_prior_penalty)) 0 else
    as.numeric(objective_report$correlation_prior_penalty)
  sd_prior_values <- numeric()
  if (!is.null(spec$resolved_sd_prior)) {
    random_prior_index <- which(spec$tmb_data$prior_sd_dpar == 0L)
    random_sd_index <- spec$tmb_data$prior_sd_index[random_prior_index] + 1L
    sd_eta <- opt$par[which(names(opt$par) == "log_sd_mu")[random_sd_index]]
    sd_prior_values <- -stats::dgamma(exp(sd_eta), shape = spec$resolved_sd_prior$shape,
                                     rate = spec$resolved_sd_prior$rate, log = TRUE)
    names(sd_prior_values) <- spec$resolved_sd_prior$group
  }
  prior_gradient <- likelihood_gradient <- NULL
  if (!is.null(priors)) {
    prior_gradient <- rep(0, length(opt$par))
    resolved <- spec$resolved_priors
    for (i in if (is.null(resolved)) integer() else which(resolved$precision > 0)) {
      positions <- which(names(opt$par) == paste0("beta_", resolved$dpar[[i]]))
      pos <- positions[[resolved$matrix_column[[i]]]]
      delta <- opt$par[[pos]] - resolved$mean[[i]]
      prior_gradient[[pos]] <- if (identical(resolved$kind[[i]], "student_t")) {
        (resolved$df[[i]] + 1) * delta /
          (resolved$df[[i]] * resolved$sd[[i]]^2 + delta^2)
      } else if (identical(resolved$kind[[i]], "normal")) {
        delta * resolved$precision[[i]]
      } else {
        prior_gradient[[pos]] + delta * resolved$precision[[i]]
      }
    }
    if (!is.null(spec$resolved_sd_prior)) {
      random_prior_index <- which(spec$tmb_data$prior_sd_dpar == 0L)
      pos <- which(names(opt$par) == "log_sd_mu")[
        spec$tmb_data$prior_sd_index[random_prior_index] + 1L]
      prior_gradient[pos] <- spec$resolved_sd_prior$rate * exp(opt$par[pos]) -
        (spec$resolved_sd_prior$shape - 1)
    }
    if (!is.null(spec$resolved_residual_sd_prior)) {
      pos <- which(names(opt$par) == "beta_sigma")[[1L]]
      prior_gradient[pos] <- spec$resolved_residual_sd_prior$rate * exp(opt$par[pos]) -
        (spec$resolved_residual_sd_prior$shape - 1)
    }
    if (!is.null(spec$resolved_correlation_prior)) {
      for (i in seq_len(nrow(spec$resolved_correlation_prior))) {
        target <- spec$resolved_correlation_prior[i, , drop = FALSE]
        is_rho12 <- identical(target$dpar[[1L]], "rho12")
        parameter <- if (is_rho12) "beta_rho12" else "eta_cor_mu"
        index <- if (is_rho12) 1L else match(target$block[[1L]], spec$random$mu$cor_labels)
        pos <- which(names(opt$par) == parameter)[[index]]
        bound <- target$support_guard[[1L]]
        rho <- bound * tanh(opt$par[[pos]])
        prior_gradient[pos] <- prior_gradient[pos] +
          2 * (target$eta[[1L]] - 1) * rho * bound * (1 - tanh(opt$par[[pos]])^2) /
          (1 - rho^2)
      }
    }
    likelihood_gradient <- fit_gradient$gradient - prior_gradient
  }

  mspl <- if (identical(spec$estimator, "MSPL")) {
    drm_finalize_mspl_fit(spec, obj, opt, objective_report)
  } else {
    NULL
  }
  stored_loglik <- if (identical(spec$estimator, "MSPL")) {
    NA_real_
  } else {
    -opt$objective + phylo_penalty_value + fixed_prior_value + sd_prior_value +
      residual_sd_prior_value + correlation_prior_value
  }

  fit <- list(
    call = fit_call,
    formula = formula,
    family = family,
    data = spec$data,
    model = spec,
    obj = obj,
    opt = opt,
    sdr = sdr,
    sdreport = sdr,
    uncertainty = uncertainty$state,
    tmb_state = tmb_state,
    par = par,
    coefficients = par,
    sdpars = split_tmb_sdpars(par_list, spec),
    corpars = split_tmb_corpars(par_list, spec),
    decaypars = split_tmb_decaypars(par_list, spec),
    random_effects = split_tmb_random_effects(par_list, spec),
    ordinal = ordinal_fit_info(par_list, spec),
    missing_data = missing_data,
    logLik = stored_loglik,
    df = drm_fit_df(spec, opt),
    nobs = spec$nobs,
    estimator = spec$estimator,
    estimator_exact = drm_estimator_exact(spec),
    penalty = spec$penalty,
    phylo_penalty = phylo_penalty_value,
    priors = spec$priors,
    resolved_priors = spec$resolved_priors,
    resolved_sd_prior = spec$resolved_sd_prior,
    resolved_residual_sd_prior = spec$resolved_residual_sd_prior,
    resolved_correlation_prior = spec$resolved_correlation_prior,
    fixed_prior_penalty = fixed_prior_value,
    sd_prior_penalty = sd_prior_value,
    residual_sd_prior_penalty = if (drm_fixed_priors_active(priors)) residual_sd_prior_value else NULL,
    correlation_prior_penalty = if (drm_fixed_priors_active(priors)) correlation_prior_value else NULL,
    log_prior = if (drm_fixed_priors_active(priors))
      -(fixed_prior_value + sd_prior_value + residual_sd_prior_value + correlation_prior_value) else NULL,
    prior_gradient = prior_gradient,
    likelihood_gradient = likelihood_gradient,
    penalized_objective = if (!is.null(priors)) opt$objective else NULL,
    covariance_interpretation = if (drm_fixed_priors_active(priors))
      "local_penalized_hessian_curvature; not calibrated sampling covariance" else NULL,
    mspl = mspl,
    REML = isTRUE(REML),
    optimizer_used = optimizer$selected,
    optimizer_attempts = optimizer$attempts,
    temporal_start_attempts = optimizer$start_attempts,
    gradient = fit_gradient$gradient,
    gradient_max_component = fit_gradient$max_component,
    provenance = drm_provenance()
  )
  if (!is.null(spec$resolved_sd_prior) && identical(spec$random$mu$n_terms, 2L)) {
    fit$sd_prior_penalties <- sd_prior_values
  }
  if (is.null(temporal_starts)) {
    # Only temporal fits carry a start-attempt table.
    fit$temporal_start_attempts <- NULL
  }
  class(fit) <- "drmTMB"
  fit$relative_gradient <- relative_gradient
  fit$pd_hessian <- prior_hessian$pd_penalized
  if (!is.null(rescale_pre)) {
    # Unit-free convergence inputs for a rescaled fit (#1751): the standardised
    # covariance goes with the standardised gradient stored above, and
    # definiteness is read from the standardised Hessian, because the
    # original-unit covariance cannot be inverted back for a large scale.
    if (is.matrix(rescale_pre$convergence_covariance)) {
      fit$convergence_covariance <- rescale_pre$convergence_covariance
    }
    if (
      !is.null(rescale_pre$pd_hessian) && !is.null(sdr) && isTRUE(sdr$pdHess)
    ) {
      fit$pd_hessian <- rescale_pre$pd_hessian
    }
  }
  if (is.null(sdr) || is.null(sdr$cov.fixed)) {
    fit$convergence_covariance <- prior_hessian$covariance_penalized
  }
  if (prior_active) {
    fit$penalized <- TRUE
    fit$penalised <- TRUE
    fit$objective <- -as.numeric(opt$objective)
    fit$relative_gradient <- relative_gradient
    fit$pd_hessian_penalised <- prior_hessian$pd_penalized
    fit$pd_hessian_unpenalised <- prior_hessian$pd_unpenalized
    fit$prior_held_params <- prior_hessian$prior_held_params
    fit$se_type <- "penalised"
  }
  drm_warn_if_degenerate_status(fit)
  drm_apply_storage_control(fit, control)
}

drm_complete_shared_tmb_parameters <- function(spec) {
  # The C++ objective has one shared parameter signature. Keep newly introduced
  # atom-effect carriers inert outside their explicitly admitted model route.
  has_zoi_re <- identical(spec$model_type, "zero_one_beta") &&
    is.list(spec$random) && is.list(spec$random$zoi) &&
    isTRUE(spec$random$zoi$n_re > 0L)
  has_coi_re <- identical(spec$model_type, "zero_one_beta") &&
    is.list(spec$random) && is.list(spec$random$coi) &&
    isTRUE(spec$random$coi$n_re > 0L)
  if (is.null(spec$start$beta_sd_sigma)) spec$start$beta_sd_sigma <- 0
  if (is.null(spec$map$beta_sd_sigma)) spec$map$beta_sd_sigma <- factor(NA)
  if (is.null(spec$start$u_zoi)) spec$start$u_zoi <- 0
  if (is.null(spec$start$log_sd_zoi)) spec$start$log_sd_zoi <- 0
  if (is.null(spec$map$u_zoi) && !has_zoi_re) spec$map$u_zoi <- factor(NA)
  if (is.null(spec$map$log_sd_zoi) && !has_zoi_re) spec$map$log_sd_zoi <- factor(NA)
  if (is.null(spec$start$u_coi)) spec$start$u_coi <- 0
  if (is.null(spec$start$log_sd_coi)) spec$start$log_sd_coi <- 0
  if (is.null(spec$map$u_coi) && !has_coi_re) spec$map$u_coi <- factor(NA)
  if (is.null(spec$map$log_sd_coi) && !has_coi_re) spec$map$log_sd_coi <- factor(NA)
  spec
}

# Build the starting points for a multi-start fit: the principled start
# (unperturbed) followed by `n_start - 1` reproducibly perturbed starts. A fixed
# seed keeps fits reproducible; the global RNG state is saved and restored so a
# multi-start fit does not perturb the caller's random stream.
drm_perturbed_starts <- function(par, n_start) {
  if (n_start <= 1L || length(par) == 0L) {
    return(list(par))
  }
  out <- vector("list", n_start)
  out[[1L]] <- par
  saved <- if (exists(".Random.seed", envir = globalenv())) {
    get(".Random.seed", envir = globalenv())
  } else {
    NULL
  }
  on.exit(
    {
      if (is.null(saved)) {
        suppressWarnings(rm(".Random.seed", envir = globalenv()))
      } else {
        assign(".Random.seed", saved, envir = globalenv())
      }
    },
    add = TRUE
  )
  set.seed(20260616L)
  for (k in 2:n_start) {
    out[[k]] <- par + stats::rnorm(length(par), mean = 0, sd = 0.5)
  }
  out
}

# Run a single optimizer preset from `n_start` starting points and return the
# converged result with the lowest objective, or the lowest finite objective
# when no start converged. With n_start == 1 this is exactly the
# single-start call, so the default fit is unchanged. If every start errors, the
# last error is re-raised for the caller's tryCatch to record. The per-start
# table (with wall-clock timings) is attached as the `drm_start_attempts`
# attribute only when the caller supplied explicit `starts` (temporal fits), so
# every other fit's `opt` stays exactly as before. Explicit starts always run
# serially so the recorded timings stay per-start wall-clock times.
# For a TMB object, the full parameter vector (random effects included) at the
# chosen start's lowest objective is attached as `drm_start_state`. TMB's own
# `last.par.best` keeps the lowest objective over all starts, which can belong
# to a start that was not chosen; see `drm_restore_start_state()`.
drm_optimize_multistart <- function(
  obj,
  optimizer,
  control_opt,
  n_start,
  plan = NULL,
  starts = NULL
) {
  record_starts <- !is.null(starts)
  if (is.null(starts)) {
    starts <- drm_perturbed_starts(obj$par, n_start)
  }
  run_start <- function(start) {
    elapsed_start <- proc.time()[["elapsed"]]
    objective <- obj$fn
    state <- NULL
    if (is.environment(obj$env)) {
      state_value <- Inf
      objective <- function(...) {
        value <- obj$fn(...)
        if (is.finite(value) && value < state_value) {
          state_value <<- value
          state <<- obj$env$last.par
        }
        value
      }
    }
    res <- tryCatch(
      optimizer(
        start = start,
        objective = objective,
        gradient = obj$gr,
        control = control_opt
      ),
      error = function(e) e
    )
    attr(res, "drm_start_state") <- state
    attr(res, "drm_elapsed") <- proc.time()[["elapsed"]] - elapsed_start
    res
  }
  parallel_starts <- n_start > 1L && !record_starts && is.list(plan) &&
    !identical(plan$backend, "none") && isTRUE(plan$workers > 1L)
  results <- if (parallel_starts) {
    # Every worker begins from the parent's untouched TMB state (issue #1248).
    drm_parallel_lapply(starts, run_start, plan)
  } else {
    NULL
  }
  best <- NULL
  last_error <- NULL
  start_rows <- vector("list", length(starts))
  for (start_index in seq_along(starts)) {
    res <- if (parallel_starts) {
      results[[start_index]]
    } else {
      run_start(starts[[start_index]])
    }
    elapsed <- attr(res, "drm_elapsed")
    attr(res, "drm_elapsed") <- NULL
    if (inherits(res, "error")) {
      last_error <- res
      start_rows[[start_index]] <- data.frame(
        start = as.integer(start_index),
        status = "error",
        convergence = NA_integer_,
        objective = NA_real_,
        elapsed_sec = elapsed,
        selected = FALSE,
        stringsAsFactors = FALSE
      )
      next
    }
    obj_value <- if (length(res$objective) == 1L && is.finite(res$objective)) {
      res$objective
    } else {
      Inf
    }
    start_rows[[start_index]] <- data.frame(
      start = as.integer(start_index),
      status = "ok",
      convergence = as.integer(res$convergence),
      objective = as.numeric(res$objective),
      elapsed_sec = elapsed,
      selected = FALSE,
      stringsAsFactors = FALSE
    )
    # A converged start is never displaced by a non-converged one, however
    # low its objective: a failed inner solve can fake a better logLik
    # (issue #1800). Among equally (non-)converged starts, lowest objective.
    # A start with a non-finite objective does not count as converged.
    res_ok <- is.finite(obj_value) &&
      isTRUE(as.integer(res$convergence) == 0L)
    if (
      is.null(best) ||
        (res_ok && !best$ok) ||
        (res_ok == best$ok && obj_value < best$value)
    ) {
      best <- list(opt = res, value = obj_value, index = start_index, ok = res_ok)
    }
  }
  if (is.null(best)) {
    stop(last_error)
  }
  if (parallel_starts && length(best$opt$par) == length(obj$par)) {
    # Workers cannot update the parent's TMB environment, so evaluate the
    # winning start here: last.par and last.par.best then hold its optimum
    # (and inner random-effect mode) as they would after a serial run.
    obj$fn(best$opt$par)
    obj$gr(best$opt$par)
  }
  if (record_starts) {
    start_rows[[best$index]]$selected <- TRUE
    attr(best$opt, "drm_start_attempts") <- do.call(rbind, start_rows)
  }
  best$opt
}

# Put the full parameter vector of the chosen start back into the TMB object.
# Without this the fixed effects come from the chosen start and the random
# effects from whichever start had the lowest objective (issue #1800).
drm_restore_start_state <- function(obj, opt) {
  state <- attr(opt, "drm_start_state")
  if (is.null(state)) {
    return(invisible(FALSE))
  }
  obj$env$last.par <- state
  obj$env$last.par.best <- state
  obj$env$value.best <- as.numeric(opt$objective)
  invisible(TRUE)
}

drm_temporal_persistence_starts <- function(obj, temporal) {
  position <- match("theta_temporal", names(obj$par))
  if (is.na(position)) {
    cli::cli_abort("Internal temporal start error: theta_temporal is not an outer TMB parameter.")
  }
  if (identical(temporal$structure, "ar1")) {
    positive <- obj$par
    negative <- obj$par
    positive[[position]] <- atanh(0.3)
    negative[[position]] <- -atanh(0.3)
    return(list(positive, negative))
  }
  if (identical(temporal$structure, "homtoep")) {
    positions <- which(names(obj$par) == "theta_temporal")
    if (length(positions) != temporal$n_occasions - 1L) {
      cli::cli_abort("Internal HOMTOEP start error: the native parameter count does not match the schedule.")
    }
    start <- obj$par
    start[positions] <- atanh(0.3)
    return(list(start))
  }
  positive_gaps <- temporal$gap[temporal$gap > 0]
  reference_gap <- stats::median(positive_gaps)
  if (!is.finite(reference_gap) || reference_gap <= 0) {
    cli::cli_abort("Internal temporal OU start error: a positive elapsed-time gap is required.")
  }
  lapply(c(0.3, 0.7), function(reference_correlation) {
    start <- obj$par
    start[[position]] <- log(-log(reference_correlation) / reference_gap)
    start
  })
}

drm_multistart_plan <- function(control, n_start) {
  parallel <- control$parallel
  if (is.null(parallel) || identical(parallel, "none") || n_start <= 1L) {
    return(list(backend = "none", workers = 1L))
  }
  bootstrap_parallel_plan(n_start, parallel = parallel, workers = control$workers)
}

# Adapt optim's interface and result names to the nlminb-shaped fit contract.
drm_optim_adapter <- function(method, optim_fn = stats::optim) {
  force(method)
  force(optim_fn)
  function(start, objective, gradient, control) {
    result <- optim_fn(
      par = start,
      fn = objective,
      gr = if (identical(method, "Nelder-Mead")) NULL else gradient,
      method = method,
      control = control
    )
    list(
      par = result$par,
      objective = result$value,
      convergence = result$convergence,
      message = if (is.null(result$message)) NA_character_ else result$message,
      evaluations = result$counts
    )
  }
}


drm_optimize_with_preset_retry <- function(
  obj,
  control,
  optimizer = stats::nlminb,
  fallback_fn = stats::optim,
  warn = TRUE,
  starts = NULL
) {
  n_start <- if (is.null(control$multi_start)) 1L else control$multi_start
  multistart_plan <- drm_multistart_plan(control, n_start)
  method <- control$optimizer_method
  if (!is.null(method) && !identical(method, "nlminb")) {
    elapsed_start <- proc.time()[["elapsed"]]
    opt <- drm_optimize_multistart(
      obj, drm_optim_adapter(method, fallback_fn), control$optimizer,
      n_start, plan = multistart_plan, starts = starts
    )
    row <- drm_optimizer_attempt_row(
      attempt = 1L,
      preset = NA_character_,
      control = control$optimizer,
      status = "ok",
      convergence = opt$convergence,
      message = opt$message,
      objective = opt$objective,
      elapsed_sec = proc.time()[["elapsed"]] - elapsed_start,
      selected = TRUE,
      optimizer = method
    )
    return(list(
      opt = opt,
      selected = drm_optimizer_selected_record(row),
      attempts = row,
      start_attempts = attr(opt, "drm_start_attempts")
    ))
  }
  attempt_specs <- drm_optimizer_attempt_specs(control)
  rows <- vector("list", length(attempt_specs))
  opts <- vector("list", length(attempt_specs))
  last_error <- NULL

  for (i in seq_along(attempt_specs)) {
    spec <- attempt_specs[[i]]
    elapsed_start <- proc.time()[["elapsed"]]
    result <- tryCatch(
      list(
        ok = TRUE,
        value = drm_optimize_multistart(
          obj,
          optimizer,
          spec$control,
          n_start,
          plan = multistart_plan,
          starts = starts
        )
      ),
      error = function(e) list(ok = FALSE, value = e)
    )
    elapsed <- proc.time()[["elapsed"]] - elapsed_start

    if (isTRUE(result$ok)) {
      opt <- result$value
      opts[[i]] <- opt
      converged <- identical(as.integer(opt$convergence), 0L) &&
        length(opt$objective) == 1L &&
        is.finite(opt$objective)
      rows[[i]] <- drm_optimizer_attempt_row(
        attempt = i,
        preset = spec$preset,
        control = spec$control,
        status = "ok",
        convergence = opt$convergence,
        message = opt$message,
        objective = opt$objective,
        elapsed_sec = elapsed,
        selected = converged
      )
      if (converged) {
        attempts <- drm_optimizer_attempts_frame(rows[seq_len(i)])
        selected <- drm_optimizer_selected_record(attempts[i, , drop = FALSE])
        if (isTRUE(warn) && i > 1L) {
          cli::cli_warn(c(
            "{.fn drmTMB} escalated {.fn stats::nlminb} to the {.val {spec$preset}} optimizer preset to reach convergence.",
            "i" = "An earlier preset errored or did not converge; inspect {.code fit$optimizer_attempts}."
          ))
        }
        return(list(
          opt = opt,
          selected = selected,
          attempts = attempts,
          start_attempts = attr(opt, "drm_start_attempts")
        ))
      }
      # A non-converged result (false convergence or non-finite objective) is not
      # accepted: escalate to the next preset in the ladder, keeping this attempt
      # as a candidate in case no preset converges cleanly.
      next
    }

    last_error <- result$value
    rows[[i]] <- drm_optimizer_attempt_row(
      attempt = i,
      preset = spec$preset,
      control = spec$control,
      status = "error",
      convergence = NA_integer_,
      message = conditionMessage(last_error),
      objective = NA_real_,
      elapsed_sec = elapsed,
      selected = FALSE
    )
  }

  # C3: optional fallback optimizer (for example optim BFGS) when no nlminb
  # preset converged. A different algorithm can succeed on a numerically awkward
  # but identified problem; opt-in via drm_control(fallback_optimizer = ).
  fallback <- control$fallback_optimizer
  if (!is.null(fallback)) {
    fb_attempt <- length(attempt_specs) + 1L
    fb_control <- list(maxit = 1000L)
    fb_start <- proc.time()[["elapsed"]]
    fb_res <- tryCatch(
      drm_optimize_multistart(
        obj,
        drm_optim_adapter(fallback, fallback_fn),
        fb_control,
        n_start = 1L
      ),
      error = function(e) e
    )
    fb_elapsed <- proc.time()[["elapsed"]] - fb_start
    if (inherits(fb_res, "error")) {
      last_error <- fb_res
      rows[[fb_attempt]] <- drm_optimizer_attempt_row(
        attempt = fb_attempt,
        preset = paste0("fallback:", fallback),
        control = fb_control,
        status = "error",
        convergence = NA_integer_,
        message = conditionMessage(fb_res),
        objective = NA_real_,
        elapsed_sec = fb_elapsed,
        selected = FALSE,
        optimizer = fallback
      )
    } else {
      fb_message <- fb_res$message
      fb_opt <- fb_res
      opts[[fb_attempt]] <- fb_opt
      fb_converged <- identical(as.integer(fb_opt$convergence), 0L) &&
        length(fb_opt$objective) == 1L &&
        is.finite(fb_opt$objective)
      rows[[fb_attempt]] <- drm_optimizer_attempt_row(
        attempt = fb_attempt,
        preset = paste0("fallback:", fallback),
        control = fb_control,
        status = "ok",
        convergence = fb_opt$convergence,
        message = fb_message,
        objective = fb_opt$objective,
        elapsed_sec = fb_elapsed,
        selected = fb_converged,
        optimizer = fallback
      )
      if (fb_converged) {
        attempts <- drm_optimizer_attempts_frame(rows)
        selected <- drm_optimizer_selected_record(
          attempts[attempts$attempt == fb_attempt, , drop = FALSE]
        )
        if (isTRUE(warn)) {
          cli::cli_warn(c(
            "{.fn drmTMB} converged with the {.val {fallback}} fallback optimizer after the {.fn stats::nlminb} presets did not.",
            "i" = "Inspect {.code fit$optimizer_attempts}."
          ))
        }
        return(list(opt = fb_opt, selected = selected, attempts = attempts))
      }
    }
  }

  # No preset converged cleanly. If any attempt produced a result, return the
  # best of them (lowest finite objective) so the user gets the most-converged
  # fit; the fit-time convergence warning then flags it. Only abort if every
  # attempt errored.
  ok_idx <- which(!vapply(opts, is.null, logical(1L)))
  if (length(ok_idx) > 0L) {
    objectives <- vapply(
      ok_idx,
      function(i) {
        value <- opts[[i]]$objective
        if (length(value) == 1L && is.finite(value)) value else Inf
      },
      numeric(1L)
    )
    best_i <- ok_idx[[which.min(objectives)]]
    for (j in seq_along(rows)) {
      if (!is.null(rows[[j]])) {
        rows[[j]]$selected <- j == best_i
      }
    }
    attempts <- drm_optimizer_attempts_frame(rows)
    selected_row <- attempts[attempts$attempt == best_i, , drop = FALSE]
    selected <- drm_optimizer_selected_record(selected_row)
    return(list(
      opt = opts[[best_i]],
      selected = selected,
      attempts = attempts,
      start_attempts = attr(opts[[best_i]], "drm_start_attempts")
    ))
  }

  attempts <- drm_optimizer_attempts_frame(rows)
  if (nrow(attempts) == 1L) {
    stop(last_error)
  }
  cli::cli_abort(
    c(
      "{.fn drmTMB} failed in all {.fn stats::nlminb} optimizer preset attempts.",
      "i" = "Attempted presets: {.val {attempts$optimizer_preset}}.",
      "i" = "Inspect model structure, starting values, and data scale before increasing optimizer complexity."
    ),
    parent = last_error
  )
}

# #1130: nlminb's own stopping rules (`rel.tol`, `x.tol`) trigger on a
# relative change in the objective or the step, not on the gradient norm. On
# a flat or weakly-curved surface (for example a variance component
# identified by few groups), nlminb can report "relative convergence" while
# `obj$gr()` at that point is still nowhere near zero -- observed on the
# #1130 fixture as coefficients ~1e-5 away from the true optimum, invisible
# at the training rows but amplified at extrapolated newdata. Tightening
# `rel.tol`/`x.tol` does not reliably fix this: pushed to 1e-14 on that same
# fixture, nlminb instead reports "singular convergence" and moves the
# estimate a *similar* distance, this time driven by finite-difference noise
# in nlminb's own line search (docs/design/2026-09-03-nlminb-newton-polish.md
# has the measurements).
#
# `drm_newton_polish()` instead uses the exact TMB outer gradient
# (`obj$gr()`, already exact up to the inner Laplace solve) and a numerical
# Hessian built by finite-differencing that exact gradient
# (`stats::optimHess()`), then takes plain Newton steps until the gradient's
# max absolute component is at or below `grad_tol` or `max_iter` is reached.
# This is immune to the relative-objective stopping-rule pathology above: it
# only stops when the actual gradient is small, and a step is accepted only
# if it does not increase the objective (a guard against a bad local Hessian
# estimate). Cost is `max_iter` extra Hessian builds (each ~`2 * length(par)`
# extra gradient evaluations) on top of the ordinary nlminb fit; skipped
# entirely when the reported optimum is already inside `grad_tol`. Opt-out
# via `drm_control(newton_polish = FALSE)`.
#
# `fn`/`gr` take the exact TMB `obj$fn`/`obj$gr` signature (a plain function of
# the full or free parameter vector to a scalar objective / gradient vector) so
# this same polish can be reused on a *constrained* endpoint solve's free
# parameters (`R/profile.R`, `profile_endpoint_evaluator()`), not just the
# unconstrained fit. Passing mismatched `fn`/`gr` -- one polished, one not --
# would bias a profile-likelihood comparison between the two (#1130 CI
# follow-up): the polished side reaches a lower nll for free, which the
# unpolished side cannot match, artificially narrowing the interval.
drm_newton_polish <- function(
  opt,
  fn,
  gr,
  grad_tol = 1e-8,
  max_iter = 3L,
  trust_radius = 1,
  max_backtrack = 4L
) {
  par <- opt$par
  grad <- tryCatch(as.numeric(gr(par)), error = function(e) NULL)
  if (is.null(grad) || !all(is.finite(grad))) {
    return(opt)
  }
  if (max(abs(grad)) <= grad_tol) {
    return(opt)
  }
  objective <- as.numeric(opt$objective)
  polished <- FALSE
  for (i in seq_len(max_iter)) {
    he <- tryCatch(
      stats::optimHess(par, fn, gr),
      error = function(e) NULL
    )
    if (is.null(he) || !all(is.finite(he))) {
      break
    }
    step <- tryCatch(solve(he, grad), error = function(e) NULL)
    if (is.null(step) || !all(is.finite(step))) {
      break
    }
    # #1441: a plain Newton step on an ill-conditioned Hessian can overshoot
    # badly. On a Tweedie y = 0.01 fixture
    # (tests/testthat/test-numeric-kernel-oracle.R:552) the unguarded step
    # moved beta_sigma from -6.35 to -23.6 and beta_nu from 2.44 to -24.4 --
    # about 27x `trust_radius` below -- landing at a point where TMB's
    # dtweedie bound-search loops for ~1e9 iterations and fn()/gr() never
    # return (docs/dev-log; see test-newton-polish-guard.R). Cap the step's
    # max-abs component to `trust_radius`, then backtrack (halve, up to
    # `max_backtrack` times) if it does not improve the objective, before
    # giving up on this iteration. `trust_radius = 1` is generous for a
    # *polish* step -- nlminb has already converged approximately, so a
    # well-conditioned polish step is empirically far smaller than 1 on
    # every existing fixture (test-newton-polish-guard.R) -- while still
    # well inside the ~27x overshoot that caused the hang.
    step_max <- max(abs(step))
    if (is.finite(step_max) && step_max > trust_radius) {
      step <- step * (trust_radius / step_max)
    }
    accepted <- FALSE
    grad_new <- NULL
    objective_new <- NA_real_
    for (bt in seq_len(max_backtrack + 1L)) {
      par_new <- par - step
      # `fn()` (TMB's `obj$fn`) returns a value carrying a stray `logarithm`
      # attribute that nlminb's own `$objective` never has. Assigning it
      # unstripped leaked the attribute through `stored_loglik` into the
      # public `logLik()` object and broke test-animal-relmat-gaussian.R
      # (Rose f3 pass, 2026-09-03). Strip it at the source, where the value
      # enters the polish.
      objective_new <- tryCatch(
        as.numeric(fn(par_new)),
        error = function(e) NA_real_
      )
      if (is.finite(objective_new) && objective_new <= objective + 1e-8) {
        grad_new <- tryCatch(as.numeric(gr(par_new)), error = function(e) NULL)
        if (!is.null(grad_new) && all(is.finite(grad_new))) {
          accepted <- TRUE
          break
        }
      }
      step <- step / 2
    }
    if (!accepted) {
      break
    }
    par <- par_new
    grad <- grad_new
    objective <- objective_new
    polished <- TRUE
    if (max(abs(grad)) <= grad_tol) {
      break
    }
  }
  if (!polished) {
    return(opt)
  }
  opt$par <- stats::setNames(par, names(opt$par))
  opt$objective <- objective
  if (max(abs(grad)) <= grad_tol) {
    opt$convergence <- 0L
    opt$message <- sprintf(
      "converged (Newton polish; max |gradient| = %.3g)",
      max(abs(grad))
    )
  }
  opt
}

# nlminb can stop with "false convergence (8)" on a point that is already a
# stationary point: its step-acceptance test cannot find an objective decrease,
# although the exact TMB gradient there is ~1e-8 (bivariate q2 phylo REML in
# tests/testthat/test-julia-biv-q2-reml.R: false convergence with
# max |gradient| = 2.7e-8 and a positive-definite Hessian, from the same start
# in all three presets, so the preset ladder cannot clear it; a restart of
# nlminb from its own endpoint returns code 0 at the identical point). This
# helper makes that one restart and accepts it only when ALL of the following
# hold: nlminb itself reports code 0, the objective did not increase, and the
# exact gradient `obj$gr()` at the restarted point is at most `grad_tol`. It
# never changes `rel.tol`, `x.tol` or any other convergence criterion, and it
# leaves a result with a larger gradient (a genuinely non-converged fit) as
# nlminb reported it.
drm_restart_false_convergence <- function(
  opt,
  obj,
  control = list(),
  method = NULL,
  grad_tol = 1e-6
) {
  if (!is.null(method) && !identical(method, "nlminb")) {
    return(opt)
  }
  if (
    !identical(as.integer(opt$convergence), 1L) ||
      !grepl("false convergence", as.character(opt$message)[1L], fixed = TRUE)
  ) {
    return(opt)
  }
  restart <- tryCatch(
    stats::nlminb(
      start = opt$par,
      objective = obj$fn,
      gradient = obj$gr,
      control = if (is.null(control)) list() else control
    ),
    error = function(e) NULL
  )
  if (
    is.null(restart) ||
      !identical(as.integer(restart$convergence), 0L) ||
      length(restart$objective) != 1L ||
      !is.finite(restart$objective) ||
      restart$objective > as.numeric(opt$objective) + 1e-8
  ) {
    return(opt)
  }
  grad <- tryCatch(as.numeric(obj$gr(restart$par)), error = function(e) NULL)
  if (is.null(grad) || !all(is.finite(grad)) || max(abs(grad)) > grad_tol) {
    return(opt)
  }
  opt$par <- restart$par
  opt$objective <- restart$objective
  opt$convergence <- 0L
  opt$iterations <- restart$iterations
  opt$evaluations <- restart$evaluations
  opt$message <- sprintf(
    "converged (nlminb restart after false convergence; max |gradient| = %.3g)",
    max(abs(grad))
  )
  opt
}

drm_optimizer_attempt_specs <- function(control) {
  current <- control$optimizer_preset
  ladder <- c("default", "careful", "robust")
  current_index <- match(current, ladder)
  custom_optimizer <- length(control$optimizer) > 0L &&
    !identical(control$optimizer, drm_control_optimizer(list(), current))
  if (is.na(current_index) || isTRUE(custom_optimizer)) {
    return(list(list(preset = current, control = control$optimizer)))
  }
  lapply(ladder[current_index:length(ladder)], function(preset) {
    list(
      preset = preset,
      control = drm_control_optimizer(list(), preset)
    )
  })
}

drm_optimizer_attempt_row <- function(
  attempt,
  preset,
  control,
  status,
  convergence,
  message,
  objective,
  elapsed_sec,
  selected,
  optimizer = "nlminb"
) {
  data.frame(
    attempt = as.integer(attempt),
    optimizer = optimizer,
    optimizer_preset = as.character(preset),
    status = as.character(status),
    convergence = as.integer(convergence),
    message = as.character(if (is.null(message)) NA_character_ else message),
    objective = as.numeric(objective),
    elapsed_sec = as.numeric(elapsed_sec),
    selected = as.logical(selected),
    stringsAsFactors = FALSE
  ) |>
    cbind(control = I(list(control)))
}

drm_optimizer_attempts_frame <- function(rows) {
  rows <- Filter(Negate(is.null), rows)
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

drm_optimizer_selected_record <- function(row) {
  list(
    optimizer = row$optimizer[[1L]],
    optimizer_preset = row$optimizer_preset[[1L]],
    attempt = row$attempt[[1L]],
    retried = row$attempt[[1L]] > 1L,
    convergence = row$convergence[[1L]],
    message = row$message[[1L]],
    objective = row$objective[[1L]],
    control = row$control[[1L]]
  )
}

drm_apply_estimator_spec <- function(
  spec,
  REML = FALSE,
  estimator = "ml"
) {
  estimator <- drm_match_estimator(estimator)
  spec$tmb_data$use_mspl <- 0L
  spec$tmb_data$mspl_c_n <- 0
  spec$tmb_data$mspl_q <- 0L
  if (drm_is_mspl(estimator)) {
    mspl <- drm_validate_mspl_spec(spec)
    # A separated ordinary-ML GLM start can already be numerically infinite, so
    # the experimental route uses a deterministic finite origin rather than a
    # GLM start. Slopes begin at zero.
    #
    # The INTERCEPT does not, because zero is a deterministic origin but not
    # always a usable one. At beta = 0 the implied event rate is the link's
    # value at eta = 0: 0.5 for logit and probit, but 1 - exp(-1) = 0.632 for
    # cloglog. A design with one event in 120 therefore starts about 4.8 log
    # units from its own intercept, and the optimizer can wander into a region
    # where the objective is NaN. Measured before this changed: all 33 cloglog
    # MSPL optimizer failures in the G1 campaign (of 11,000 fits) came from
    # there, and all three optimizer presets fail identically because they vary
    # only iter.max/eval.max, never the start.
    #
    # Setting the intercept to the link of the observed event rate keeps every
    # property the paragraph above asks for -- deterministic, finite, and
    # independent of a possibly-divergent GLM fit -- while starting inside the
    # data's own scale. The rate is clamped by half an observation so the link
    # stays finite for an all-zero or all-one response, which is exactly the
    # separated case this estimator exists for.
    #
    # Measured effect (docs/dev-log/simulation-artifacts/2026-08-11-mspl-nonlogit-links):
    # cloglog optimizer failures 33 -> 28 at full replication, and 120
    # previously-passing fits across all four link/orientation conditions still
    # pass with beta moving at a median of ~1e-7. It is an improvement, not a
    # cure: the residue is q2 with 0-3 events, where plain ML also fails.
    start_beta <- rep(0, mspl$p)
    beta_names <- colnames(spec$X$mu)
    intercept_at <- match("(Intercept)", beta_names)
    if (!is.na(intercept_at)) {
      # Weight by frequency as well as trials. Everywhere else in MSPL the
      # effective size is `trials * frequency` (`mspl_c_n()`'s `n_eff`), and a
      # start derived from an unweighted rate would describe a different dataset
      # than the one being fitted whenever rows carry multiplicities.
      freq <- if (is.null(spec$weights)) rep(1, length(spec$y)) else spec$weights
      total_trials <- sum(round(spec$trials) * round(freq))
      observed <- sum(spec$y * round(freq)) / max(total_trials, 1)
      guard <- 1 / (2 * max(total_trials, 1))
      observed <- min(max(observed, guard), 1 - guard)
      start_beta[intercept_at] <- stats::binomial(
        link = drm_mspl_link_name(spec$tmb_data$link_code)
      )$linkfun(observed)
    }
    spec$start$beta_mu <- stats::setNames(start_beta, beta_names)
    spec$estimator <- "MSPL"
    spec$tmb_random_names <- spec$random_names
    spec$mspl <- mspl
    spec$tmb_data$use_mspl <- 1L
    spec$tmb_data$mspl_c_n <- mspl$c_n
    spec$tmb_data$mspl_q <- mspl$q
    return(spec)
  }
  if (!isTRUE(REML)) {
    spec$estimator <- "ML"
    spec$tmb_random_names <- spec$random_names
    return(spec)
  }

  drm_validate_reml_spec(spec)
  spec$estimator <- "REML"
  mean_fixed <- if (identical(spec$model_type, "biv_gaussian")) {
    c("beta_mu1", "beta_mu2")
  } else {
    "beta_mu"
  }
  # Scale-side REML (first slice, intercept-validated): when a sigma variance
  # component is present, also marginalize the sigma fixed effect(s) so TMB's
  # Laplace step restricts the likelihood for the scale coefficients too. This
  # is a Gaussian joint-Laplace restricted likelihood that debiases the downward-biased
  # sigma random-effect SD at small group counts (Noether math review,
  # 2026-07-06: the log-link Jacobian is captured by AD, so no analytic term is
  # missing). Gated on a sigma effect so mean-only REML is byte-identical.
  sigma_n_re <- spec$random$sigma$n_re
  has_sigma_re <- !is.null(sigma_n_re) && sigma_n_re > 0L
  if (!has_sigma_re && isTRUE(spec$structured$phylo_mu$has)) {
    eps <- tryCatch(
      phylo_mu_endpoint_dpars(spec$structured$phylo_mu),
      error = function(e) character()
    )
    has_sigma_re <- any(sub("[0-9]+$", "", eps) == "sigma")
  }
  scale_fixed <- if (has_sigma_re) {
    if (identical(spec$model_type, "biv_gaussian")) {
      c("beta_sigma1", "beta_sigma2")
    } else {
      "beta_sigma"
    }
  } else {
    character()
  }
  spec$tmb_random_names <- c(spec$random_names, mean_fixed, scale_fixed)
  spec
}

drm_estimator_exact <- function(spec) {
  if (!identical(spec$estimator, "REML")) {
    return(NA)
  }
  if (!identical(spec$model_type, "gaussian") &&
      !identical(spec$model_type, "biv_gaussian")) {
    return(FALSE)
  }
  scale_terms <- c("beta_sigma", "beta_sigma1", "beta_sigma2")
  !any(scale_terms %in% spec$tmb_random_names)
}

drm_start_override_empty_record <- function() {
  data.frame(
    parameter = character(),
    n_value = integer(),
    n_applied = integer(),
    n_mapped = integer(),
    stringsAsFactors = FALSE
  )
}

drm_apply_start_override <- function(spec) {
  override <- spec[["start_override"]]
  if (is.null(override)) {
    spec$start_override <- NULL
    spec$start_override_applied <- drm_start_override_empty_record()
    return(spec)
  }

  drm_validate_start_override(spec, override)

  applied <- vector("list", length(override))
  override_names <- names(override)
  for (i in seq_along(override)) {
    parameter <- override_names[[i]]
    target <- spec$start[[parameter]]
    value <- override[[i]]
    value <- drm_align_start_override_value(
      value = value,
      target = target,
      parameter = parameter
    )

    map <- if (is.null(spec$map)) {
      NULL
    } else {
      spec$map[[parameter]]
    }
    mapped <- drm_start_override_mapped_slots(
      map = map,
      n = length(target),
      parameter = parameter
    )
    candidate <- target
    candidate[!mapped] <- value[!mapped]
    spec$start[[parameter]] <- candidate

    applied[[i]] <- data.frame(
      parameter = parameter,
      n_value = length(value),
      n_applied = sum(!mapped),
      n_mapped = sum(mapped),
      stringsAsFactors = FALSE
    )
  }

  spec$start_override_applied <- do.call(rbind, applied)
  rownames(spec$start_override_applied) <- NULL
  spec
}

drm_validate_start_override <- function(spec, override) {
  if (!is.list(override) || is.data.frame(override)) {
    cli::cli_abort(
      "Internal start overrides must be a named list."
    )
  }

  override_names <- names(override)
  if (
    is.null(override_names) ||
      length(override_names) != length(override) ||
      anyNA(override_names) ||
      any(override_names == "")
  ) {
    cli::cli_abort(
      "Internal start overrides must name every TMB start component."
    )
  }
  duplicated_names <- unique(override_names[duplicated(override_names)])
  if (length(duplicated_names) > 0L) {
    cli::cli_abort(c(
      "Internal start overrides must not duplicate component names.",
      "x" = "Duplicated component{?s}: {.val {duplicated_names}}."
    ))
  }

  unknown <- setdiff(override_names, names(spec$start))
  if (length(unknown) > 0L) {
    cli::cli_abort(c(
      "Internal start overrides can only target existing TMB start components.",
      "x" = "Unknown component{?s}: {.val {unknown}}."
    ))
  }

  for (parameter in override_names) {
    value <- override[[parameter]]
    target <- spec$start[[parameter]]
    if (!is.atomic(value) || !is.numeric(value) || !is.null(dim(value))) {
      cli::cli_abort(c(
        "Internal start override values must be numeric vectors.",
        "x" = "Component {.val {parameter}} is not a numeric vector."
      ))
    }
    if (length(value) != length(target)) {
      cli::cli_abort(c(
        "Internal start override values must match existing start lengths.",
        "x" = "Component {.val {parameter}} has length {length(value)}; expected {length(target)}."
      ))
    }
    if (!all(is.finite(value))) {
      cli::cli_abort(c(
        "Internal start override values must be finite.",
        "x" = "Component {.val {parameter}} contains non-finite values."
      ))
    }
  }

  invisible(TRUE)
}

drm_align_start_override_value <- function(value, target, parameter) {
  target_names <- names(target)
  value_names <- names(value)
  if (!is.null(target_names) && !is.null(value_names)) {
    if (
      anyNA(value_names) ||
        any(value_names == "") ||
        ((any(duplicated(target_names)) || any(duplicated(value_names))) &&
          !identical(value_names, target_names)) ||
        (!any(duplicated(target_names)) &&
          !any(duplicated(value_names)) &&
          !identical(sort(value_names), sort(target_names)))
    ) {
      cli::cli_abort(c(
        "Named internal start overrides must match existing parameter names.",
        "x" = "Component {.val {parameter}} has names that do not match its target."
      ))
    }
    if (!any(duplicated(target_names)) && !any(duplicated(value_names))) {
      value <- value[target_names]
    }
  }
  if (!is.null(target_names)) {
    names(value) <- target_names
  }
  value
}

drm_start_override_mapped_slots <- function(map, n, parameter) {
  if (is.null(map)) {
    return(rep(FALSE, n))
  }
  if (length(map) == 1L && is.na(map[[1L]])) {
    return(rep(TRUE, n))
  }
  if (length(map) != n) {
    cli::cli_abort(c(
      "Internal start override map length does not match the start vector.",
      "x" = "Component {.val {parameter}} has map length {length(map)}; expected {n}."
    ))
  }
  is.na(map)
}

# Public start contract (docs/design/35-optimizer-start-map-multistart.md,
# "Public Start Contract"): a validated translation layer from public start
# labels ("fixef:<dpar>:<column>", "sd:<dpar>:<term>", "cor:<dpar>:<term>")
# to the internal `spec$start_override` component-keyed format already
# consumed by `drm_apply_start_override()`. Nothing new happens at the TMB
# boundary; this only builds the same shape the private hook already
# validates and applies.
drm_translate_public_start_override <- function(spec, start) {
  labels <- names(start)
  override <- list()
  for (i in seq_along(start)) {
    label <- labels[[i]]
    value <- start[[i]]
    parsed <- drm_parse_public_start_label(label)
    if (is.null(parsed)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "Labels must use the {.code fixef:<dpar>:<column>}, {.code sd:<dpar>:<term>}, {.code cor:<dpar>:<term>}, {.code phylo_sd:<axis>}, {.code phylo_cor:<axis1>:<axis2>}, or {.code phylo_theta:<axis1>:<axis2>} format."
      ))
    }
    if (identical(parsed$family, "u")) {
      cli::cli_abort(c(
        "Start label {.val {label}} addresses a latent random effect.",
        "x" = "Labels of the form {.val u:<dpar>:<term>} target the latent random effect ({.code u}), which is not part of the public start contract.",
        "i" = "Only {.code fixef:}, {.code sd:}, and {.code cor:} labels are supported."
      ))
    }
    resolved <- drm_resolve_public_start_target(spec, parsed, value, label)
    component <- resolved$component
    if (is.null(override[[component]])) {
      override[[component]] <- spec$start[[component]]
    }
    override[[component]][[resolved$index]] <- resolved$value
  }
  drm_warn_if_start_saturates_logsigma_clamp(spec, override)
  override
}

# Defect A2-D1 (adversarial pass, 2026-09-01): a `fixef:sigma:`-family start
# placed outside the log(sigma) soft-clamp band lands in the clamp's fully
# saturated tail, where the softclamp derivative is ~0 in floating point. The
# optimizer then sees an already-flat gradient at the start itself and
# reports a spurious `nlminb` convergence code 0 without ever moving --
# "converged" is arithmetically true and scientifically false. This computes
# the actual per-row `log(sigma)` linear predictor implied by the *proposed*
# start (baseline defaults plus the override) and warns before optimization
# ever runs when it already lies outside the configured band, so the failure
# mode is diagnosed at its source (the start) rather than discovered later as
# an unexplained non-convergent-looking "success". This never edits the
# user's start value -- only reports the condition, per the public start
# contract's invariant that a start changes only where the optimizer begins.
# Direct random-effect SD starts use the same raw group-level predictors as the
# profile diagnostic; they are distinct from residual sigma starts.
drm_warn_if_start_saturates_logsigma_clamp <- function(spec, override) {
  fields <- drm_active_logsigma_clamp_fields(spec)
  if (length(fields) == 0L) {
    return(invisible(FALSE))
  }
  if (!identical(as.integer(spec$tmb_data$use_logsigma_clamp), 1L)) {
    return(invisible(FALSE))
  }
  band <- spec$tmb_data$logsigma_clamp
  if (length(band) < 2L || anyNA(band[1:2])) {
    return(invisible(FALSE))
  }
  lo <- band[[1L]]
  hi <- band[[2L]]
  sigma_components <- intersect(
    names(override),
    c("beta_sigma", "beta_sigma1", "beta_sigma2")
  )
  for (component in sigma_components) {
    dpar <- sub("^beta_", "", component)
    X <- spec$X[[dpar]]
    beta <- override[[component]]
    if (is.null(X) || is.null(beta) || ncol(X) != length(beta)) {
      next
    }
    eta <- as.vector(X %*% beta)
    eta <- eta[is.finite(eta)]
    if (length(eta) == 0L || !any(eta > hi | eta < lo)) {
      next
    }
    clamped <- pmin(pmax(eta, lo), hi)
    extreme <- eta[[which.max(abs(eta - clamped))]]
    cli::cli_warn(
      c(
        "{.arg start} places {.code log(sigma)} for {.val {dpar}} outside the configured clamp band [{.val {lo}}, {.val {hi}}] (reaches {.val {round(extreme, 1)}}).",
        "i" = "The optimizer may see a locally flat objective at this start and report a spurious convergence without ever moving away from it. Choose a start inside the band, or widen it with {.code drm_control(logsigma_clamp = )}."
      ),
      class = "drmTMB_start_clamp_saturated_warning"
    )
  }
  if (
    any(c("beta_sd_mu", "beta_sd_sigma") %in% names(override)) &&
      any(fields %in% drm_latent_sd_clamp_fields())
  ) {
    par <- utils::modifyList(spec$start, override)
    direct_values <- drm_direct_sd_logscale_values(par, spec)
    for (target in names(direct_values)) {
      eta <- unname(direct_values[[target]])
      eta <- eta[is.finite(eta)]
      if (length(eta) == 0L || !any(eta > hi | eta < lo)) {
        next
      }
      clamped <- pmin(pmax(eta, lo), hi)
      extreme <- eta[[which.max(abs(eta - clamped))]]
      cli::cli_warn(
        c(
          "{.arg start} places latent random-effect {.code log(SD)} for {.val {target}} outside the configured clamp band [{.val {lo}}, {.val {hi}}] (reaches {.val {round(extreme, 1)}}).",
          "i" = "The optimizer may see a locally flat objective at this start and report spurious convergence. Choose a latent SD start inside the band, or widen it with {.code drm_control(logsigma_clamp = )}."
        ),
        class = "drmTMB_start_clamp_saturated_warning"
      )
    }
  }
  invisible(TRUE)
}

drm_parse_public_start_label <- function(label) {
  if (!is.character(label) || length(label) != 1L || is.na(label)) {
    return(NULL)
  }
  # Phylo covariance block families (design 35, "Phylo Covariance Block"; N3,
  # 2026-09-03; split N3b, 2026-09-03): `phylo_sd:<axis>` (one axis),
  # `phylo_cor:<axis1>:<axis2>` (a pair, ALWAYS a bounded correlation), and
  # `phylo_theta:<axis1>:<axis2>` (a pair, the DENSE-block-only raw Cholesky
  # working parameter) address the q>=2 phylogenetic location/scale
  # covariance block's working parameters (`log_sd_phylo`/`eta_cor_phylo`/
  # `theta_phylo`), which live outside `spec$random` and so cannot be named
  # `<dpar>` the way an ordinary random-effect term can. These have their own
  # arity (2 and 3 segments respectively, vs. the generic family's fixed 3)
  # so they are parsed before the generic `family:dpar:target` pattern.
  m <- regmatches(label, regexec("^phylo_sd:(.+)$", label))[[1L]]
  if (length(m) == 2L) {
    return(list(family = "phylo_sd", dpar = NA_character_, target = m[[2L]]))
  }
  m <- regmatches(label, regexec("^phylo_cor:([^:]+):(.+)$", label))[[1L]]
  if (length(m) == 3L) {
    return(list(family = "phylo_cor", dpar = m[[2L]], target = m[[3L]]))
  }
  # `phylo_theta:<axis1>:<axis2>` (N3b, 2026-09-03): the honest counterpart to
  # `phylo_cor:` for a DENSE q > 2 phylo block, where the working parameter is
  # a raw `UNSTRUCTURED_CORR_t` Cholesky entry with no correlation meaning in
  # isolation. See `drm_resolve_public_start_target()` for the split.
  m <- regmatches(label, regexec("^phylo_theta:([^:]+):(.+)$", label))[[1L]]
  if (length(m) == 3L) {
    return(list(family = "phylo_theta", dpar = m[[2L]], target = m[[3L]]))
  }
  m <- regmatches(label, regexec("^([^:]+):([^:]+):(.+)$", label))[[1L]]
  if (length(m) != 4L) {
    return(NULL)
  }
  list(family = m[[2L]], dpar = m[[3L]], target = m[[4L]])
}

# Axis labels for a structured (phylogenetic/spatial/animal/relmat) mu
# covariance block, in the SAME order as `log_sd_phylo` and the rows/columns
# of `obj$report()$phylo_q4_covariance` (design 35, "Phylo Covariance Block").
# For the common case (one axis per endpoint dpar, e.g. `mu1`, `mu2`,
# `sigma1`, `sigma2`) the axis label is just the dpar name; if the same dpar
# appears more than once (an intercept-and-slope block on one dpar) the
# coefficient name is appended to disambiguate.
drm_phylo_mu_axis_labels <- function(phylo_mu) {
  dpars <- phylo_mu_endpoint_dpars(phylo_mu)
  if (!anyDuplicated(dpars)) {
    return(dpars)
  }
  paste0(dpars, ":", structured_mu_endpoint_coef_names(phylo_mu))
}

# Position of the `theta_phylo` working parameter for a dense (single-block,
# q > 2) phylo covariance's axis pair, matching TMB's `UNSTRUCTURED_CORR_t`
# Cholesky fill order exactly as replicated by `tmb_unstructured_corr_matrix()`:
# lower-triangle cells (row > col, 1-indexed axis positions) filled in
# row-ascending, then column-ascending order, e.g. for q = 4 the order is
# (mu1,mu2), (mu1,sigma1), (mu2,sigma1), (mu1,sigma2), (mu2,sigma2), (sigma1,sigma2).
# The mapping was checked on a fitted fixture by confirming that
# `tmb_unstructured_corr_matrix(theta_phylo)` reproduces
# `cov2cor(report()$phylo_q4_covariance)` (N3 after-task note, 2026-09-03).
# Entry k is the raw Cholesky-space coordinate of cell k, NOT that cell's
# correlation: because each Cholesky row is renormalised, perturbing entry k
# moves every correlation cell in the same row (Rose N3 pass, 2026-09-03),
# which is why the public family is named `phylo_theta:` and carries no
# transform. Returns NA if the pair is not found among the axis labels.
# `phylo_cor:` starts invert TMB's bounded map rho = 0.999999 * tanh(eta)
# (src/drmTMB.cpp), so the invertible range is |value| < 0.999999, not
# |value| < 1: atanh(value / 0.999999) is NaN just inside the open unit interval
# (Rose N3 pass, 2026-09-03). Refuse there instead of passing NaN to the optimizer.
drm_phylo_cor_bound <- 0.999999
drm_check_phylo_cor_start_value <- function(value, label, what) {
  if (!is.finite(value) || !(abs(value) < drm_phylo_cor_bound)) {
    cli::cli_abort(c(
      "Start label {.val {label}} must be a correlation with |value| < {drm_phylo_cor_bound}.",
      "x" = "{.code phylo_cor:} starts for {what} are given on the natural correlation scale, which drmTMB bounds at {drm_phylo_cor_bound} * tanh(eta)."
    ))
  }
  invisible(value)
}

drm_phylo_mu_dense_theta_index <- function(phylo_mu, axis1, axis2) {
  axis_labels <- drm_phylo_mu_axis_labels(phylo_mu)
  a <- match(axis1, axis_labels)
  b <- match(axis2, axis_labels)
  if (is.na(a) || is.na(b) || a == b) {
    return(NA_integer_)
  }
  row <- max(a, b)
  col <- min(a, b)
  q <- length(axis_labels)
  cells <- which(lower.tri(matrix(0, q, q)), arr.ind = TRUE)
  cells <- cells[order(cells[, "row"], cells[, "col"]), , drop = FALSE]
  pos <- which(cells[, "row"] == row & cells[, "col"] == col)
  if (length(pos) != 1L) {
    return(NA_integer_)
  }
  pos
}

drm_resolve_public_start_target <- function(spec, parsed, value, label) {
  family <- parsed$family
  dpar <- parsed$dpar
  target <- parsed$target

  if (identical(family, "fixef")) {
    component <- paste0("beta_", dpar)
    baseline <- spec$start[[component]]
    target_names <- names(baseline)
    if (is.null(baseline) || is.null(target_names) || !(target %in% target_names)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "{.val {target}} is not a fixed-effect coefficient of {.val {dpar}} in this model."
      ))
    }
    # Defect A2-D2 (adversarial pass, 2026-09-01): under REML, `drm_apply_estimator_spec()`
    # folds this component's fixed effects into the Laplace random block
    # (`spec$tmb_random_names`) so they are integrated out of the outer
    # objective, not optimized as free coordinates. A `fixef:` start therefore
    # has no fixed point to seed and was previously accepted silently with no
    # effect on the fit. Error instead, matching `objective_at()`'s refusal of
    # the same labels under REML, so the two verbs agree on what the shared
    # label vocabulary means.
    if (isTRUE(component %in% spec$tmb_random_names)) {
      cli::cli_abort(c(
        "Start label {.val {label}} cannot be honored under REML.",
        "x" = "REML integrates the {.val {dpar}} fixed effects out of the outer objective (they are folded into the Laplace random block), so there is no free coordinate for a {.code fixef:} start to seed.",
        "i" = "Use {.code REML = FALSE} to give {.val {dpar}} fixed effects a {.code fixef:} start, or omit this label under REML."
      ))
    }
    return(list(
      component = component,
      index = match(target, target_names),
      value = as.numeric(value)
    ))
  }

  if (identical(family, "sd")) {
    component <- paste0("log_sd_", dpar)
    term_labels <- spec$random[[dpar]]$labels
    if (is.null(spec$start[[component]]) || is.null(term_labels) || !(target %in% term_labels)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "{.val {target}} is not a random-effect standard-deviation term of {.val {dpar}} in this model."
      ))
    }
    if (!(value > 0)) {
      cli::cli_abort(c(
        "Start label {.val {label}} must be a positive number.",
        "x" = "{.code sd:} starts are given on the natural (positive) scale."
      ))
    }
    return(list(
      component = component,
      index = match(target, term_labels),
      value = log(value)
    ))
  }

  if (identical(family, "cor")) {
    component <- paste0("eta_cor_", dpar)
    cor_labels <- spec$random[[dpar]]$cor_labels
    if (is.null(spec$start[[component]]) || is.null(cor_labels) || !(target %in% cor_labels)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "{.val {target}} is not a random-effect correlation term of {.val {dpar}} in this model."
      ))
    }
    if (!(value > -1) || !(value < 1)) {
      cli::cli_abort(c(
        "Start label {.val {label}} must be strictly between -1 and 1.",
        "x" = "{.code cor:} starts are given on the natural correlation scale."
      ))
    }
    return(list(
      component = component,
      index = match(target, cor_labels),
      value = atanh(value)
    ))
  }

  # Phylo covariance block families (design 35, "Phylo Covariance Block"; N3,
  # 2026-09-03; split N3b, 2026-09-03). `spec$structured$phylo_mu` is the
  # q >= 2 structured location/scale block itself (`log_sd_phylo`,
  # `eta_cor_phylo`/`theta_phylo`), which lives outside `spec$random` and
  # outside the ordinary `<dpar>` vocabulary -- see `drm_phylo_mu_axis_labels()`
  # and `drm_phylo_mu_dense_theta_index()` just above.
  #
  # `phylo_cor:<axis1>:<axis2>` ALWAYS denotes a correlation strictly in
  # (-1, 1): the q = 2 scalar `eta_cor_phylo`, or (for a block-diagonal
  # q > 2 block) the one `theta_phylo` entry a labelled 2-endpoint block
  # contributes directly (no Cholesky reconstruction needed). For a DENSE
  # q > 2 block, `theta_phylo` entries are raw TMB `UNSTRUCTURED_CORR_t`
  # Cholesky-space working parameters with no correlation meaning in
  # isolation (the correlation matrix is the nonlinear `L %*% t(L)` ->
  # `cov2cor()` of ALL entries together; see `tmb_unstructured_corr_matrix()`),
  # so `phylo_cor:` REFUSES there and points at the honestly-named
  # `phylo_theta:<axis1>:<axis2>` instead, which addresses the SAME
  # `theta_phylo` position on its own raw, unconstrained scale -- no
  # transform, and no bounded-correlation meaning claimed. `phylo_theta:` is
  # the dense-only counterpart; it refuses for q = 2 or block-diagonal
  # q > 2, where `phylo_cor:` is already the correct, honest family.
  if (
    identical(family, "phylo_sd") ||
      identical(family, "phylo_cor") ||
      identical(family, "phylo_theta")
  ) {
    phylo_mu <- spec$structured$phylo_mu
    if (!isTRUE(phylo_mu$has)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "This model has no phylogenetic (or other structured) location/scale covariance block."
      ))
    }
    axis_labels <- drm_phylo_mu_axis_labels(phylo_mu)

    if (identical(family, "phylo_sd")) {
      axis <- target
      if (!(axis %in% axis_labels)) {
        cli::cli_abort(c(
          "Unknown public start label {.val {label}}.",
          "x" = "{.val {axis}} is not a phylogenetic covariance axis in this model.",
          "i" = "Available axes: {.val {axis_labels}}."
        ))
      }
      if (!(value > 0)) {
        cli::cli_abort(c(
          "Start label {.val {label}} must be a positive number.",
          "x" = "{.code phylo_sd:} starts are given on the natural (positive) scale."
        ))
      }
      return(list(
        component = "log_sd_phylo",
        index = match(axis, axis_labels),
        value = log(value)
      ))
    }

    # phylo_cor:/phylo_theta:: `dpar` and `target` hold the two axes (the
    # parser captures the first axis as `dpar` and the rest of the label,
    # greedily, as `target`).
    axis1 <- dpar
    axis2 <- target
    if (!(axis1 %in% axis_labels) || !(axis2 %in% axis_labels) || identical(axis1, axis2)) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "{.val {axis1}}:{.val {axis2}} is not a phylogenetic covariance axis pair in this model.",
        "i" = "Available axes: {.val {axis_labels}}."
      ))
    }
    q <- structured_mu_q(phylo_mu)
    dense <- q > 2L && !phylo_mu_is_block_diagonal(phylo_mu)

    if (identical(family, "phylo_theta")) {
      if (!dense) {
        cli::cli_abort(c(
          "Start label {.val {label}} does not apply to this phylogenetic covariance block.",
          "x" = "This block is q = 2 or block-diagonal, where its working parameter IS already a bounded correlation.",
          "i" = "Use {.code phylo_cor:{axis1}:{axis2}} instead."
        ))
      }
      pos <- drm_phylo_mu_dense_theta_index(phylo_mu, axis1, axis2)
      if (is.na(pos)) {
        cli::cli_abort(c(
          "Unknown public start label {.val {label}}.",
          "x" = "{.val {axis1}}:{.val {axis2}} could not be mapped to a {.code theta_phylo} working parameter."
        ))
      }
      return(list(
        component = "theta_phylo",
        index = pos,
        value = as.numeric(value)
      ))
    }

    # phylo_cor: from here on -- ALWAYS a bounded correlation strictly in
    # (-1, 1). A dense block has no honest value to offer here (see the
    # header comment), so it refuses and points at `phylo_theta:` instead.
    if (dense) {
      cli::cli_abort(c(
        "Start label {.val {label}} cannot be honored: this phylogenetic covariance block is dense.",
        "x" = "Its working parameters are raw {.code UNSTRUCTURED_CORR_t} Cholesky entries, not pairwise correlations, so no {.code phylo_cor:} value would be honest here.",
        "i" = "Use {.code phylo_theta:{axis1}:{axis2}} to address the same working parameter on its own raw (unconstrained) scale."
      ))
    }
    if (q <= 2L) {
      # Exactly one pair, a single scalar `eta_cor_phylo` on the SAME bounded
      # tanh scale as the ordinary `cor:` family (now 0.99999999 * tanh(eta), #1190; see
      # `split_tmb_corpars()`).
      drm_check_phylo_cor_start_value(value, label, "a q = 2 phylogenetic block")
      return(list(
        component = "eta_cor_phylo",
        index = 1L,
        value = atanh(value / drm_phylo_cor_bound)
      ))
    }
    # Block-diagonal q > 2: each labelled 2-endpoint block contributes one
    # `theta_phylo` entry that IS a bounded tanh-transformed correlation
    # directly (no Cholesky reconstruction needed; see
    # `split_tmb_corpars()`'s block-diagonal branch), so this stays on the
    # same natural correlation scale as `cor:` and the q = 2 case above.
    pairs <- phylo_mu_pair_table(phylo_mu)
    pos <- which(
      (pairs$from_dpar == axis1 & pairs$to_dpar == axis2) |
        (pairs$from_dpar == axis2 & pairs$to_dpar == axis1)
    )
    if (length(pos) != 1L) {
      cli::cli_abort(c(
        "Unknown public start label {.val {label}}.",
        "x" = "{.val {axis1}} and {.val {axis2}} are not in the same labelled phylogenetic covariance block."
      ))
    }
    drm_check_phylo_cor_start_value(value, label, "a block-diagonal phylogenetic covariance")
    return(list(
      component = "theta_phylo",
      index = pos,
      value = atanh(value / drm_phylo_cor_bound)
    ))
  }

  cli::cli_abort(c(
    "Unknown public start label {.val {label}}.",
    "x" = "Labels must use the {.code fixef:<dpar>:<column>}, {.code sd:<dpar>:<term>}, {.code cor:<dpar>:<term>}, {.code phylo_sd:<axis>}, {.code phylo_cor:<axis1>:<axis2>}, or {.code phylo_theta:<axis1>:<axis2>} format."
  ))
}

drm_qgt2_staged_start_override <- function(
  source_fit,
  target_spec,
  copy_theta_re_cov = FALSE,
  theta_re_cov_shrink = 0.85,
  strategy = "qgt2-staged-start"
) {
  if (isTRUE(copy_theta_re_cov)) {
    theta_re_cov_shrink <- drm_qgt2_validate_theta_shrink(
      theta_re_cov_shrink
    )
  }
  if (!is.list(source_fit) || !is.list(source_fit$model)) {
    cli::cli_abort(
      "Internal q>2 staged starts require a fitted source {.cls drmTMB} object."
    )
  }
  if (!is.list(target_spec) || !is.list(target_spec$start)) {
    cli::cli_abort(
      "Internal q>2 staged starts require a target model specification."
    )
  }

  fixed <- drm_qgt2_fixed_effect_start_override(source_fit, target_spec)
  sd <- drm_qgt2_log_sd_start_override(source_fit, target_spec)
  theta <- if (isTRUE(copy_theta_re_cov)) {
    drm_qgt2_theta_start_override(
      source_fit,
      target_spec,
      shrink = theta_re_cov_shrink
    )
  } else {
    list(
      override = list(),
      matches = drm_empty_qgt2_theta_match_table(),
      status = "not_requested"
    )
  }
  override <- c(fixed$override, sd$override, theta$override)
  override <- override[lengths(override) > 0L]

  list(
    override = override,
    provenance = list(
      strategy = strategy,
      source_model_type = drm_start_override_scalar(
        source_fit$model$model_type,
        NA_character_
      ),
      target_model_type = drm_start_override_scalar(
        target_spec$model_type,
        NA_character_
      ),
      fixed_effect_matches = fixed$matches,
      qgt2_sd_matches = sd$matches,
      qgt2_theta_matches = theta$matches,
      theta_re_cov = theta$status,
      theta_re_cov_shrink = if (isTRUE(copy_theta_re_cov)) {
        theta_re_cov_shrink
      } else {
        NA_real_
      }
    )
  )
}

drm_qgt2_staged_fit_diagnostic <- function(
  source_fit,
  target_spec,
  formula,
  family,
  control,
  REML = FALSE,
  penalty = NULL,
  copy_theta_re_cov = FALSE,
  theta_re_cov_shrink = 0.85,
  fit_spec = drm_fit_spec
) {
  if (!is.function(fit_spec)) {
    cli::cli_abort(
      "Internal q>2 staged fit diagnostics require a fit-spec function."
    )
  }

  mapped <- drm_qgt2_staged_start_override(
    source_fit = source_fit,
    target_spec = target_spec,
    copy_theta_re_cov = copy_theta_re_cov,
    theta_re_cov_shrink = theta_re_cov_shrink
  )

  cold <- drm_qgt2_capture_staged_fit(
    label = "cold",
    spec = target_spec,
    formula = formula,
    family = family,
    control = control,
    REML = REML,
    penalty = penalty,
    fit_spec = fit_spec
  )

  staged_spec <- target_spec
  staged_spec$start_override <- mapped$override
  staged <- drm_qgt2_capture_staged_fit(
    label = "staged",
    spec = staged_spec,
    formula = formula,
    family = family,
    control = control,
    REML = REML,
    penalty = penalty,
    fit_spec = fit_spec
  )

  list(
    strategy = "qgt2-staged-fit-diagnostic",
    provenance = mapped$provenance,
    fits = list(cold = cold, staged = staged),
    comparison = drm_qgt2_staged_fit_comparison(cold, staged)
  )
}

drm_qgt2_capture_staged_fit <- function(
  label,
  spec,
  formula,
  family,
  control,
  REML,
  penalty,
  fit_spec
) {
  captured_warnings <- character()
  elapsed_start <- proc.time()[["elapsed"]]
  fit <- tryCatch(
    withCallingHandlers(
      fit_spec(
        spec = spec,
        formula = formula,
        family = family,
        control = control,
        REML = REML,
        penalty = penalty,
        fit_call = substitute(
          drm_qgt2_staged_fit_diagnostic(label = value),
          list(value = label)
        )
      ),
      warning = function(w) {
        captured_warnings <<- c(captured_warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    ),
    error = function(e) e
  )
  elapsed <- proc.time()[["elapsed"]] - elapsed_start

  if (inherits(fit, "error")) {
    return(list(
      label = label,
      ok = FALSE,
      fit = NULL,
      metrics = drm_qgt2_staged_fit_metrics(
        fit = NULL,
        label = label,
        ok = FALSE,
        elapsed = elapsed,
        warnings = captured_warnings,
        error = conditionMessage(fit)
      )
    ))
  }

  list(
    label = label,
    ok = TRUE,
    fit = fit,
    metrics = drm_qgt2_staged_fit_metrics(
      fit = fit,
      label = label,
      ok = TRUE,
      elapsed = elapsed,
      warnings = captured_warnings,
      error = NA_character_
    )
  )
}

drm_qgt2_staged_fit_metrics <- function(
  fit,
  label,
  ok,
  elapsed,
  warnings,
  error
) {
  convergence <- NA_integer_
  pdHess <- NA
  objective <- NA_real_
  logLik <- NA_real_
  df <- NA_real_
  nobs <- NA_real_
  optimizer_method <- NA_character_
  optimizer_preset <- NA_character_
  optimizer_attempt_count <- NA_integer_
  optimizer_selected_attempt <- NA_character_
  optimizer_retried <- NA
  optimizer_attempt_presets <- NA_character_
  optimizer_attempt_statuses <- NA_character_
  optimizer_message <- NA_character_
  iterations <- NA_real_
  function_evaluations <- NA_real_
  gradient_evaluations <- NA_real_
  iter_max <- NA_real_
  eval_max <- NA_real_
  maxit <- NA_real_
  budget_status <- NA_character_
  sdreport_status <- NA_character_
  sdreport_message <- NA_character_
  se_requested <- NA
  fixed_gradient_status <- NA_character_
  max_abs_gradient <- NA_real_
  max_gradient_component <- NA_character_
  gradient_tolerance <- 1e-4
  failure_mode <- NA_character_
  failure_detail <- NA_character_

  if (!isTRUE(ok)) {
    failure_mode <- "fit_error"
    failure_detail <- error
    budget_status <- "not_evaluated"
    sdreport_status <- "not_available"
    fixed_gradient_status <- "not_available"
  }

  if (isTRUE(ok)) {
    convergence <- as.integer(fit$opt$convergence)
    if (!is.null(fit$sdr) && !is.null(fit$sdr$pdHess)) {
      pdHess <- isTRUE(fit$sdr$pdHess)
    }
    objective <- as.numeric(fit$opt$objective)
    logLik <- tryCatch(
      as.numeric(drm_stored_loglik(fit)),
      error = function(e) NA_real_
    )
    df <- as.numeric(fit$df)
    nobs <- as.numeric(fit$nobs)
    if (!is.null(fit$optimizer_used$optimizer_preset)) {
      optimizer_preset <- as.character(fit$optimizer_used$optimizer_preset)
    }
    attempts <- drm_qgt2_optimizer_attempts(fit)
    optimizer_method <- attempts$optimizer
    if (is.na(optimizer_method)) {
      optimizer_method <- drm_qgt2_scalar_character(fit$control$optimizer_method)
    }
    if (is.na(optimizer_method)) optimizer_method <- "nlminb"
    optimizer_attempt_count <- attempts$count
    optimizer_selected_attempt <- attempts$selected
    optimizer_retried <- isTRUE(attempts$count > 1L)
    optimizer_attempt_presets <- attempts$presets
    optimizer_attempt_statuses <- attempts$statuses
    optimizer_message <- drm_qgt2_scalar_character(fit$opt$message)
    iterations <- drm_qgt2_scalar_numeric(fit$opt$iterations)
    function_evaluations <- drm_qgt2_named_numeric(
      fit$opt$evaluations,
      "function"
    )
    if (is.na(function_evaluations)) {
      function_evaluations <- drm_qgt2_named_numeric(fit$opt$counts, "function")
    }
    gradient_evaluations <- drm_qgt2_named_numeric(
      fit$opt$evaluations,
      "gradient"
    )
    if (is.na(gradient_evaluations)) {
      gradient_evaluations <- drm_qgt2_named_numeric(fit$opt$counts, "gradient")
    }
    optimizer_control <- fit$optimizer_used$control
    if (is.null(optimizer_control)) optimizer_control <- fit$control$optimizer
    iter_max <- drm_qgt2_named_numeric(optimizer_control, "iter.max")
    eval_max <- drm_qgt2_named_numeric(optimizer_control, "eval.max")
    maxit <- drm_qgt2_named_numeric(optimizer_control, "maxit")
    se_requested <- if (!is.null(fit$control$se)) {
      isTRUE(fit$control$se)
    } else {
      NA
    }
    sdreport_message <- drm_qgt2_scalar_character(fit$sdr$message)
    sdreport_status <- if (is.null(fit$sdr)) {
      "not_available"
    } else if (isTRUE(pdHess)) {
      "positive_hessian"
    } else {
      "nonpositive_hessian"
    }
    gradient <- tryCatch(
      fit$obj$gr(fit$opt$par),
      error = function(e) NA_real_
    )
    if (is.numeric(gradient) && any(is.finite(gradient))) {
      max_abs_gradient <- max(abs(gradient), na.rm = TRUE)
      max_index <- which.max(abs(gradient))
      gradient_names <- names(gradient)
      max_gradient_component <- if (
        !is.null(gradient_names) &&
          length(gradient_names) >= max_index &&
          !is.na(gradient_names[[max_index]]) &&
          nzchar(gradient_names[[max_index]])
      ) {
        gradient_names[[max_index]]
      } else {
        NA_character_
      }
      if (is.na(max_gradient_component)) {
        max_gradient_component <- as.character(max_index)
      }
      fixed_gradient_status <- if (max_abs_gradient <= gradient_tolerance) {
        "ok"
      } else {
        "warning"
      }
    } else {
      fixed_gradient_status <- "not_available"
    }
    budget_status <- drm_qgt2_budget_status(
      convergence = convergence,
      iterations = iterations,
      function_evaluations = function_evaluations,
      iter_max = iter_max,
      eval_max = eval_max,
      optimizer_method = optimizer_method,
      maxit = maxit
    )
    failure <- drm_qgt2_failure_status(
      convergence = convergence,
      pdHess = pdHess,
      fixed_gradient_status = fixed_gradient_status,
      warning_count = length(warnings),
      error = error
    )
    failure_mode <- failure$mode
    failure_detail <- failure$detail
  }

  data.frame(
    label = label,
    ok = isTRUE(ok),
    convergence = convergence,
    pdHess = pdHess,
    objective = objective,
    logLik = logLik,
    df = df,
    nobs = nobs,
    elapsed_sec = as.numeric(elapsed),
    optimizer_method = optimizer_method,
    optimizer_preset = optimizer_preset,
    optimizer_attempt_count = optimizer_attempt_count,
    optimizer_selected_attempt = optimizer_selected_attempt,
    optimizer_retried = optimizer_retried,
    optimizer_attempt_presets = optimizer_attempt_presets,
    optimizer_attempt_statuses = optimizer_attempt_statuses,
    optimizer_message = optimizer_message,
    iterations = iterations,
    function_evaluations = function_evaluations,
    gradient_evaluations = gradient_evaluations,
    iter_max = iter_max,
    eval_max = eval_max,
    maxit = maxit,
    budget_status = budget_status,
    sdreport_status = sdreport_status,
    sdreport_message = sdreport_message,
    se_requested = se_requested,
    fixed_gradient_status = fixed_gradient_status,
    max_abs_gradient = max_abs_gradient,
    max_gradient_component = max_gradient_component,
    gradient_tolerance = gradient_tolerance,
    failure_mode = failure_mode,
    failure_detail = failure_detail,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    error = error,
    stringsAsFactors = FALSE
  )
}

drm_qgt2_optimizer_attempts <- function(fit) {
  used <- fit$optimizer_used
  method <- drm_qgt2_scalar_character(used[["optimizer"]])
  selected <- drm_qgt2_scalar_character(used$optimizer_preset)
  if (is.na(selected)) selected <- method
  attempts <- fit$optimizer_attempts
  if (is.data.frame(attempts) && nrow(attempts) > 0L) {
    selected_index <- if ("selected" %in% names(attempts)) {
      which(attempts$selected %in% TRUE)
    } else {
      integer()
    }
    if (length(selected_index) != 1L &&
        "attempt" %in% names(attempts) && length(used$attempt) == 1L) {
      selected_index <- which(attempts$attempt %in% used$attempt)
    }
    if (length(selected_index) != 1L && nrow(attempts) == 1L) {
      selected_index <- 1L
    }
    if (length(selected_index) == 1L) {
      row <- attempts[selected_index, , drop = FALSE]
      row_method <- drm_qgt2_scalar_character(row[["optimizer"]])
      if (!is.na(row_method)) method <- row_method
      selected <- drm_qgt2_scalar_character(row$optimizer_preset)
      if (is.na(selected)) selected <- method
    }
    presets <- if ("optimizer_preset" %in% names(attempts)) {
      paste(attempts$optimizer_preset, collapse = " | ")
    } else {
      NA_character_
    }
    statuses <- if ("status" %in% names(attempts)) {
      paste(attempts$status, collapse = " | ")
    } else if ("convergence" %in% names(attempts)) {
      paste0("convergence=", paste(attempts$convergence, collapse = " | "))
    } else {
      NA_character_
    }
    return(list(
      count = nrow(attempts), selected = selected, presets = presets,
      statuses = statuses, optimizer = method
    ))
  }
  list(
    count = 1L, selected = selected,
    presets = drm_qgt2_scalar_character(used$optimizer_preset),
    statuses = NA_character_, optimizer = method
  )
}

drm_qgt2_scalar_character <- function(x) {
  if (is.null(x) || length(x) == 0L || is.na(x[[1L]])) {
    return(NA_character_)
  }
  as.character(x[[1L]])
}

drm_qgt2_scalar_numeric <- function(x) {
  if (is.null(x) || length(x) == 0L || is.na(x[[1L]])) {
    return(NA_real_)
  }
  as.numeric(x[[1L]])
}

drm_qgt2_named_numeric <- function(x, name) {
  if (is.null(x) || !name %in% names(x)) {
    return(NA_real_)
  }
  as.numeric(x[[name]])
}

drm_qgt2_budget_status <- function(
  convergence,
  iterations,
  function_evaluations,
  iter_max,
  eval_max,
  optimizer_method = "nlminb",
  maxit = NA_real_
) {
  if (identical(convergence, 0L)) {
    return("converged")
  }
  if (!identical(optimizer_method, "nlminb")) {
    # optim reports maxit exhaustion with code 1, but returns no iteration count.
    if (identical(convergence, 1L)) return("iteration_budget_reached")
    return("nonconverged_before_budget_or_unknown")
  }
  if (
    is.finite(iterations) &&
      is.finite(iter_max) &&
      iterations >= iter_max
  ) {
    return("iteration_budget_reached")
  }
  if (
    is.finite(function_evaluations) &&
      is.finite(eval_max) &&
      function_evaluations >= eval_max
  ) {
    return("evaluation_budget_reached")
  }
  "nonconverged_before_budget_or_unknown"
}

drm_qgt2_failure_status <- function(
  convergence,
  pdHess,
  fixed_gradient_status,
  warning_count,
  error
) {
  if (!is.na(error)) {
    return(list(mode = "fit_error", detail = error))
  }
  if (!identical(convergence, 0L)) {
    return(list(
      mode = "optimizer_nonconvergence",
      detail = paste0("convergence=", convergence)
    ))
  }
  if (!isTRUE(pdHess)) {
    return(list(mode = "nonpositive_hessian", detail = "pdHess is not TRUE"))
  }
  if (identical(fixed_gradient_status, "warning")) {
    return(list(
      mode = "fixed_gradient_warning",
      detail = fixed_gradient_status
    ))
  }
  if (warning_count > 0L) {
    return(list(
      mode = "warning",
      detail = paste0("warning_count=", warning_count)
    ))
  }
  list(mode = "none", detail = NA_character_)
}

drm_qgt2_staged_fit_comparison <- function(cold, staged) {
  metrics <- rbind(cold$metrics, staged$metrics)
  numeric_metrics <- c("objective", "logLik", "elapsed_sec")
  deltas <- lapply(numeric_metrics, function(metric) {
    cold_value <- cold$metrics[[metric]]
    staged_value <- staged$metrics[[metric]]
    data.frame(
      metric = metric,
      cold = cold_value,
      staged = staged_value,
      staged_minus_cold = staged_value - cold_value,
      stringsAsFactors = FALSE
    )
  })
  list(
    metrics = metrics,
    deltas = do.call(rbind, deltas)
  )
}

drm_qgt2_fixed_effect_start_override <- function(source_fit, target_spec) {
  dpar_parameter <- c(
    mu1 = "beta_mu1",
    mu2 = "beta_mu2",
    sigma1 = "beta_sigma1",
    sigma2 = "beta_sigma2",
    rho12 = "beta_rho12"
  )
  override <- list()
  match_rows <- list()
  for (dpar in names(dpar_parameter)) {
    parameter <- dpar_parameter[[dpar]]
    current <- target_spec$start[[parameter]]
    source <- source_fit$coefficients[[dpar]]
    if (is.null(current) || is.null(source)) {
      next
    }
    target_names <- names(current)
    if (is.null(target_names)) {
      target_names <- colnames(target_spec$X[[dpar]])
    }
    if (is.null(target_names)) {
      next
    }
    source_names <- names(source)
    if (is.null(source_names)) {
      source_names <- target_names[seq_len(min(
        length(target_names),
        length(source)
      ))]
      names(source) <- source_names
    }
    common <- intersect(target_names, source_names)
    proposed <- current
    if (length(common) > 0L) {
      proposed[match(common, target_names)] <- source[common]
    }
    names(proposed) <- names(current)
    override[[parameter]] <- proposed
    match_rows[[length(match_rows) + 1L]] <- data.frame(
      dpar = dpar,
      parameter = parameter,
      n_target = length(current),
      n_source = length(source),
      n_matched = length(common),
      matched = paste(common, collapse = ","),
      stringsAsFactors = FALSE
    )
  }
  list(
    override = override,
    matches = drm_rbind_or_empty(
      match_rows,
      c("dpar", "parameter", "n_target", "n_source", "n_matched", "matched")
    )
  )
}

drm_qgt2_log_sd_start_override <- function(source_fit, target_spec) {
  target_registry <- target_spec$random$covariance_blocks
  target_members <- qgt2_covariance_members(target_registry)
  if (nrow(target_members) == 0L || is.null(target_spec$start$log_sd_re_cov)) {
    return(list(
      override = list(),
      matches = drm_empty_qgt2_sd_match_table()
    ))
  }

  source_sd <- drm_qgt2_source_log_sd_by_key(source_fit)
  target_keys <- drm_qgt2_member_start_keys(target_members)
  proposed <- target_spec$start$log_sd_re_cov
  common <- intersect(target_keys, names(source_sd))
  if (length(common) > 0L) {
    proposed[match(common, target_keys)] <- source_sd[common]
  }
  names(proposed) <- names(target_spec$start$log_sd_re_cov)

  matches <- data.frame(
    key = target_keys,
    dpar = target_members$dpar,
    coef = target_members$coef,
    source_matched = target_keys %in% names(source_sd),
    stringsAsFactors = FALSE
  )
  list(
    override = list(log_sd_re_cov = proposed),
    matches = matches
  )
}

drm_qgt2_source_log_sd_by_key <- function(source_fit) {
  registry <- source_fit$model$random$covariance_blocks
  members <- qgt2_covariance_members(registry)
  if (nrow(members) == 0L) {
    return(stats::setNames(numeric(), character()))
  }
  keys <- drm_qgt2_member_start_keys(members)
  out <- rep(NA_real_, length(keys))
  for (i in seq_len(nrow(members))) {
    sd_value <- covariance_registry_member_sd(
      source_fit,
      members[i, , drop = FALSE]
    )
    if (is.finite(sd_value) && sd_value > 0) {
      out[[i]] <- log(sd_value)
    }
  }
  ok <- is.finite(out)
  stats::setNames(out[ok], keys[ok])
}

drm_qgt2_theta_start_override <- function(
  source_fit,
  target_spec,
  shrink = 0.85
) {
  shrink <- drm_qgt2_validate_theta_shrink(shrink)
  target_registry <- target_spec$random$covariance_blocks
  target_blocks <- qgt2_covariance_blocks(target_registry)
  if (
    nrow(target_blocks) == 0L ||
      is.null(target_spec$start$theta_re_cov) ||
      length(target_spec$start$theta_re_cov) == 0L
  ) {
    return(list(
      override = list(),
      matches = drm_empty_qgt2_theta_match_table(),
      status = "no_target_theta_re_cov"
    ))
  }

  source_cor <- drm_qgt2_source_cor_by_pair(source_fit)
  if (length(source_cor) == 0L) {
    return(list(
      override = list(),
      matches = drm_empty_qgt2_theta_match_table(),
      status = "no_source_correlations"
    ))
  }

  proposed <- target_spec$start$theta_re_cov
  target_pairs <- qgt2_covariance_pairs(target_registry)
  target_members <- qgt2_covariance_members(target_registry)
  match_rows <- list()
  theta_offset <- 0L
  for (block_i in seq_len(nrow(target_blocks))) {
    block <- target_blocks[block_i, , drop = FALSE]
    q <- block$n_members[[1L]]
    n_theta <- choose(q, 2L)
    block_members <- target_members[
      target_members$block_id0 == block$block_id0[[1L]],
      ,
      drop = FALSE
    ]
    block_pairs <- target_pairs[
      target_pairs$block_id0 == block$block_id0[[1L]],
      ,
      drop = FALSE
    ]
    block_corr <- diag(q)
    copied <- block_pairs$parameter %in% names(source_cor)
    if (any(copied)) {
      copied_values <- shrink * source_cor[block_pairs$parameter[copied]]
      copied_values <- drm_qgt2_guard_theta_correlations(copied_values)
      for (j in which(copied)) {
        from <- block_pairs$from_member_id0[[j]] + 1L
        to <- block_pairs$to_member_id0[[j]] + 1L
        block_corr[from, to] <- copied_values[[block_pairs$parameter[[j]]]]
        block_corr[to, from] <- block_corr[from, to]
      }
      regularized <- drm_qgt2_regularize_correlation_start(block_corr)
      theta <- correlation_matrix_to_tmb_unstructured_theta(
        regularized$corr
      )
      proposed[seq.int(theta_offset + 1L, length.out = n_theta)] <- theta
      reconstructed <- tmb_unstructured_corr_matrix(theta)
    } else {
      regularized <- list(corr = block_corr, shrink_factor = 1, min_eigen = 1)
      reconstructed <- block_corr
    }

    block_rows <- lapply(seq_len(nrow(block_pairs)), function(j) {
      from <- block_pairs$from_member_id0[[j]] + 1L
      to <- block_pairs$to_member_id0[[j]] + 1L
      parameter <- block_pairs$parameter[[j]]
      data.frame(
        parameter = parameter,
        from_key = drm_qgt2_member_start_keys(block_members[
          from,
          ,
          drop = FALSE
        ]),
        to_key = drm_qgt2_member_start_keys(block_members[to, , drop = FALSE]),
        source_matched = copied[[j]],
        source_correlation = if (copied[[j]]) {
          source_cor[[parameter]]
        } else {
          NA_real_
        },
        copied_correlation = block_corr[from, to],
        reconstructed_correlation = reconstructed[from, to],
        block_shrink_factor = regularized$shrink_factor,
        block_min_eigen = regularized$min_eigen,
        stringsAsFactors = FALSE
      )
    })
    match_rows <- c(match_rows, block_rows)
    theta_offset <- theta_offset + n_theta
  }

  names(proposed) <- names(target_spec$start$theta_re_cov)
  matches <- drm_rbind_or_empty(
    match_rows,
    c(
      "parameter",
      "from_key",
      "to_key",
      "source_matched",
      "source_correlation",
      "copied_correlation",
      "reconstructed_correlation",
      "block_shrink_factor",
      "block_min_eigen"
    )
  )
  if (!any(matches$source_matched)) {
    return(list(
      override = list(),
      matches = matches,
      status = "no_matching_pair_keys"
    ))
  }
  list(
    override = list(theta_re_cov = proposed),
    matches = matches,
    status = "copied_by_pair_key"
  )
}

drm_qgt2_source_cor_by_pair <- function(source_fit) {
  if (!is.list(source_fit$corpars)) {
    return(stats::setNames(numeric(), character()))
  }
  source_cor <- source_fit$corpars$re_cov
  if (is.null(source_cor) || length(source_cor) == 0L) {
    return(stats::setNames(numeric(), character()))
  }
  if (is.null(names(source_cor))) {
    source_pairs <- qgt2_covariance_pairs(
      source_fit$model$random$covariance_blocks
    )
    names(source_cor) <- source_pairs$parameter[seq_along(source_cor)]
  }
  ok <- is.finite(source_cor) &
    !is.na(names(source_cor)) &
    nzchar(names(source_cor))
  source_cor[ok]
}

drm_qgt2_validate_theta_shrink <- function(shrink) {
  if (
    !is.numeric(shrink) ||
      length(shrink) != 1L ||
      !is.finite(shrink) ||
      shrink <= 0 ||
      shrink > 1
  ) {
    cli::cli_abort(
      "{.arg theta_re_cov_shrink} must be one finite number in (0, 1]."
    )
  }
  shrink
}

drm_qgt2_guard_theta_correlations <- function(x, guard = 0.98) {
  pmax(pmin(x, guard), -guard)
}

drm_qgt2_regularize_correlation_start <- function(
  corr,
  min_eigen = 1e-6,
  shrink_step = 0.75,
  max_iter = 12L
) {
  offdiag <- corr
  diag(offdiag) <- 0
  for (i in seq_len(max_iter + 1L)) {
    factor <- shrink_step^(i - 1L)
    candidate <- diag(nrow(corr)) + factor * offdiag
    eigenvalues <- tryCatch(
      eigen(candidate, symmetric = TRUE, only.values = TRUE)$values,
      error = function(e) NA_real_
    )
    min_value <- min(eigenvalues)
    if (is.finite(min_value) && min_value > min_eigen) {
      return(list(
        corr = candidate,
        shrink_factor = factor,
        min_eigen = min_value
      ))
    }
  }
  list(
    corr = diag(nrow(corr)),
    shrink_factor = 0,
    min_eigen = 1
  )
}

correlation_matrix_to_tmb_unstructured_theta <- function(corr) {
  if (
    !is.matrix(corr) ||
      nrow(corr) != ncol(corr) ||
      any(!is.finite(corr))
  ) {
    cli::cli_abort(
      "Internal error: correlation-to-theta conversion requires a finite square matrix."
    )
  }
  if (!isTRUE(all.equal(diag(corr), rep(1, nrow(corr))))) {
    cli::cli_abort(
      "Internal error: correlation-to-theta conversion requires unit diagonal."
    )
  }
  lower_chol <- tryCatch(
    t(chol(corr)),
    error = function(e) e
  )
  if (inherits(lower_chol, "error")) {
    cli::cli_abort(
      "Internal error: correlation-to-theta conversion requires a positive-definite matrix."
    )
  }
  diagonal <- diag(lower_chol)
  if (any(!is.finite(diagonal)) || any(diagonal <= 0)) {
    cli::cli_abort(
      "Internal error: correlation-to-theta Cholesky factor has invalid diagonal."
    )
  }
  lower_unit <- sweep(lower_chol, 1L, diagonal, "/")
  lower <- which(lower.tri(lower_unit), arr.ind = TRUE)
  lower <- lower[order(lower[, "row"], lower[, "col"]), , drop = FALSE]
  theta <- lower_unit[lower]
  reconstructed <- tmb_unstructured_corr_matrix(theta)
  if (max(abs(reconstructed - corr)) > 1e-8) {
    cli::cli_abort(
      "Internal error: packed theta did not reconstruct the requested correlation matrix."
    )
  }
  theta
}

drm_qgt2_member_start_keys <- function(members) {
  if (!is.data.frame(members) || nrow(members) == 0L) {
    return(character())
  }
  paste0(
    "group=",
    members$group,
    ";block=",
    members$block_label,
    ";dpar=",
    members$dpar,
    ";coef=",
    members$coef
  )
}

drm_empty_qgt2_sd_match_table <- function() {
  data.frame(
    key = character(),
    dpar = character(),
    coef = character(),
    source_matched = logical(),
    stringsAsFactors = FALSE
  )
}

drm_empty_qgt2_theta_match_table <- function() {
  data.frame(
    parameter = character(),
    from_key = character(),
    to_key = character(),
    source_matched = logical(),
    source_correlation = numeric(),
    copied_correlation = numeric(),
    reconstructed_correlation = numeric(),
    block_shrink_factor = numeric(),
    block_min_eigen = numeric(),
    stringsAsFactors = FALSE
  )
}

drm_rbind_or_empty <- function(rows, columns) {
  if (length(rows) == 0L) {
    return(stats::setNames(
      data.frame(matrix(ncol = length(columns), nrow = 0L)),
      columns
    ))
  }
  do.call(rbind, rows)
}

drm_start_override_scalar <- function(x, default) {
  if (length(x) == 1L && !is.null(x)) {
    return(x)
  }
  default
}

# Does the requested missing-data engine actually ENGAGE on this data?
#
# `miss_control(response = "include")` and `miss_control(predictor = "model")` are
# exact no-ops when the model variables contain no missing values: the retained
# rows, the design, and the likelihood are identical to the defaults. The previous
# REML gate tested the *setting* rather than whether the engine engages, so it
# rejected complete-case fits that merely passed `missing =` explicitly (reported
# by A. Mizuno on drmTMB v0.2.0, 2026-07-08).
#
# Narrow the gate, do not remove it: an engine that really engages is still
# unvalidated under REML. If we cannot prove the absence of missingness (e.g. the
# formula's columns cannot be resolved), keep rejecting.
drm_reml_missing_engine_engages <- function(missing_control, formula, data) {
  default_response <- identical(missing_control$response, "drop")
  default_predictor <- identical(missing_control$predictor, "fail")
  if (default_response && default_predictor) {
    return(FALSE)
  }
  needed <- tryCatch(
    drm_julia_needed_columns(formula),
    error = function(e) NULL
  )
  if (is.null(needed) || !is.data.frame(data)) {
    return(TRUE)
  }
  present <- intersect(needed, names(data))
  if (length(present) == 0L) {
    return(TRUE)
  }
  anyNA(data[, present, drop = FALSE])
}

drm_reml_formula_has_structured_location <- function(formula) {
  location_dpars <- c("mu", "mu1", "mu2")
  marker_types <- c("phylo", "spatial", "animal", "relmat")
  any(vapply(
    formula$entries,
    function(entry) {
      if (!entry$dpar %in% location_dpars) {
        return(FALSE)
      }
      length(Filter(
        function(term) term$type %in% marker_types,
        entry$structured
      )) > 0L
    },
    logical(1)
  ))
}

drm_reml_response_is_missing <- function(formula, data) {
  if (!is.data.frame(data)) {
    return(FALSE)
  }
  responses <- unlist(lapply(formula$entries, function(entry) {
    if (is.na(entry$response) || !entry$dpar %in% c("mu", "mu1", "mu2")) {
      return(character())
    }
    drm_julia_expand_response_columns(entry$response)
  }))
  anyNA(data[, intersect(responses, names(data)), drop = FALSE])
}

drm_abort_reml_structured_missing_response <- function() {
  cli::cli_abort(c(
    paste0(
      "{.arg REML} is not supported with {.code miss_control(response = \"include\")} ",
      "when the location formula has structured effects ",
      "({.fn phylo}, {.fn spatial}, {.fn animal}, or {.fn relmat})."
    ),
    "i" = "Set {.code REML = FALSE} for maximum-likelihood estimation on the observed entries.",
    "i" = "Use the default {.code missing = miss_control()} (complete-case) to keep {.code REML = TRUE} on rows with all responses observed."
  ), class = "drmTMB_reml_structured_missing_response_unsupported")
}

drm_reml_admits_mean_structured_provider <- function(
  structured,
  X_sigma,
  sigma_n_re
) {
  if (!isTRUE(structured$has)) {
    return(FALSE)
  }
  if (
    is.null(X_sigma) ||
      ncol(X_sigma) != 1L ||
      !identical(colnames(X_sigma), "(Intercept)")
  ) {
    return(FALSE)
  }
  if (
    is.null(sigma_n_re) ||
      length(sigma_n_re) != 1L ||
      is.na(sigma_n_re) ||
      sigma_n_re != 0L
  ) {
    return(FALSE)
  }
  if (!structured_mu_type(structured) %in% c("spatial", "animal", "relmat")) {
    return(FALSE)
  }

  dpars <- sub("[0-9]+$", "", phylo_mu_endpoint_dpars(structured))
  if (length(dpars) == 0L || !all(dpars == "mu")) {
    return(FALSE)
  }

  covariance_labels <- phylo_mu_endpoint_covariance_labels(structured)
  unlabelled <- all(is.na(covariance_labels) | !nzchar(covariance_labels))
  if (
    !unlabelled || !identical(phylo_mu_covariance_mode(structured), "scalar")
  ) {
    return(FALSE)
  }

  q <- structured_mu_q(structured)
  coef_names <- structured_mu_endpoint_coef_names(structured)
  intercept_only <- q == 1L && identical(coef_names, "(Intercept)")
  intercept_one_slope <- q == 2L &&
    length(coef_names) == 2L &&
    identical(coef_names[[1L]], "(Intercept)") &&
    is.character(coef_names[[2L]]) &&
    nzchar(coef_names[[2L]])

  intercept_only || intercept_one_slope
}

drm_reml_admits_biv_exact_q2_intercept <- function(
  spec,
  provider,
  representation
) {
  structured <- spec$structured$phylo_mu
  if (
    !isTRUE(structured$has) ||
      !identical(structured_mu_type(structured), provider) ||
      !identical(structured$structure, representation) ||
      structured_mu_q(structured) != 2L ||
      !identical(phylo_mu_endpoint_dpars(structured), c("mu1", "mu2")) ||
      !identical(
        structured_mu_endpoint_coef_names(structured),
        c("(Intercept)", "(Intercept)")
      ) ||
      !identical(phylo_mu_covariance_mode(structured), "scalar")
  ) {
    return(FALSE)
  }

  labels <- phylo_mu_endpoint_covariance_labels(structured)
  one_labelled_block <- length(labels) == 2L &&
    all(!is.na(labels) & nzchar(labels)) &&
    identical(labels[[1L]], labels[[2L]]) &&
    identical(phylo_mu_block_ids(structured), c(1L, 1L)) &&
    length(structured$block_labels) == 1L &&
    identical(structured$block_labels[[1L]], labels[[1L]])
  if (!one_labelled_block) {
    return(FALSE)
  }

  intercept_only_fixed <- vapply(
    c("sigma1", "sigma2", "rho12"),
    function(dpar) {
      X <- spec$X[[dpar]]
      !is.null(X) &&
        ncol(X) == 1L &&
        identical(colnames(X), "(Intercept)")
    },
    logical(1L)
  )
  no_ordinary_random <- isTRUE(spec$random$mu$n_re == 0L) &&
    isTRUE(spec$random$sigma$n_re == 0L) &&
    isTRUE(spec$random$mu_sigma$n_cors == 0L) &&
    isTRUE(spec$random$covariance_blocks$n_blocks == 0L)
  no_direct_scale <- isTRUE(spec$random_scale$mu$n_models == 0L) &&
    isTRUE(spec$random_scale$phylo$n_models == 0L)
  no_corpair_regression <- isTRUE(spec$random$mu$cor_model$n_models == 0L)
  complete_pairs <- isTRUE(all(spec$missing_data$observed_y1)) &&
    isTRUE(all(spec$missing_data$observed_y2))

  all(intercept_only_fixed) &&
    no_ordinary_random &&
    no_direct_scale &&
    no_corpair_regression &&
    identical(spec$V_known_type, "none") &&
    !isTRUE(spec$has_known_v) &&
    isTRUE(all(spec$weights == 1)) &&
    complete_pairs
}

drm_reml_admits_biv_spatial_q2_intercept <- function(spec) {
  drm_reml_admits_biv_exact_q2_intercept(
    spec,
    provider = "spatial",
    representation = "coords"
  )
}

drm_reml_admits_biv_relmat_q2_intercept <- function(spec) {
  drm_reml_admits_biv_exact_q2_intercept(
    spec,
    provider = "relmat",
    representation = "K"
  )
}

# leaf-biv-animal-reml (2026-09-05): the bivariate q2 exact-covariance REML
# route is provider-agnostic in TMB (src/drmTMB.cpp has no branch on marker
# identity for this route) and in DRM.jl's own REML implementation (kind ===
# :animal and kind === :relmat both call the IDENTICAL
# make_coevo_problem_from_covariance() path, bit-identical loglik measured on
# a matched fixture). The prior refusal of animal() here was a recorded SCOPE
# decision (docs/design/211-structured-reml-status.md), not a mathematical
# objection, so this widens admission to the supplied-`A` representation
# exactly as relmat's supplied-`K` representation is admitted. Precision
# (`Ainv`) and pedigree-built (`pedigree`) animal representations stay
# refused (representation != "A").
drm_reml_admits_biv_animal_q2_intercept <- function(spec) {
  drm_reml_admits_biv_exact_q2_intercept(
    spec,
    provider = "animal",
    representation = "A"
  )
}

drm_validate_reml_spec <- function(spec) {
  if (identical(spec$model_type, "biv_gaussian")) {
    return(drm_validate_reml_spec_biv(spec))
  }
  mesh_spatial_mu <- if (is.list(spec$structured)) {
    spec$structured$mesh_spatial_mu
  } else {
    NULL
  }
  if (is.list(mesh_spatial_mu) && isTRUE(mesh_spatial_mu$has)) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented for fixed-kappa mesh spatial fields.",
      "i" = "The current mesh/SPDE slice is ML-only; use {.code REML = FALSE}."
    ))
  }
  # Binomial O2 joint-Laplace restricted likelihood (doc 224): admitted alongside Gaussian.
  if (!spec$model_type %in% c("gaussian", "binomial")) {
    cli::cli_abort(
      "{.arg REML} is implemented for univariate/bivariate Gaussian and binomial models."
    )
  }
  if (identical(spec$model_type, "binomial")) {
    n_mu_terms <- spec$random$mu$n_terms
    if (!isTRUE(n_mu_terms == 1L) || !isTRUE(spec$random$mu$n_cors == 0L)) {
      cli::cli_abort(c(
        "Binomial {.arg REML} requires exactly one admitted ordinary unlabelled {.code mu} random-effect term.",
        "x" = if (isTRUE(n_mu_terms == 0L)) {
          "The model has no ordinary {.code mu} random intercept or independent numeric slope."
        } else {
          "The model has multiple or correlated ordinary {.code mu} random-effect coefficients."
        },
        "i" = "Use exactly one term such as {.code (1 | group)} or {.code (0 + x | group)}, or use {.code REML = FALSE} for maximum likelihood."
      ))
    }
  }
  if (isTRUE(spec$sparse_fixed$mu)) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented with sparse fixed-effect matrices yet.",
      "i" = "Use {.code control = drm_control(sparse_fixed = FALSE)} or set {.code REML = FALSE}."
    ))
  }
  gaussian_aggregation <- if (is.list(spec$aggregation)) {
    spec$aggregation$gaussian
  } else {
    NULL
  }
  if (is.list(gaussian_aggregation) && isTRUE(gaussian_aggregation$enabled)) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented with Gaussian row aggregation yet.",
      "i" = "Use {.code control = drm_control(aggregate_gaussian = FALSE)} or set {.code REML = FALSE}."
    ))
  }
  # A fixed-effect `sigma ~ predictors` model is allowed under REML: REML restricts
  # the likelihood for the mean fixed effects regardless of the scale model, and the
  # restricted likelihood with a heteroscedastic residual (V = diag(sigma_i^2) +
  # random-effect covariance) is exact for a Gaussian.
  #
  # ORDINARY sigma random effects are ALSO admitted under REML (2026-07-08): a
  # residual-scale random intercept `(1 | id)`, an independent random slope
  # `(0 + x | id)`, and the matched mean-scale block `(1 | p | id)`. `beta_sigma` is
  # marginalized in drm_apply_estimator_spec, so the restricted likelihood adjusts for
  # the scale intercept and debiases the scale-side variance component. Recovery
  # ladders (scratchpad/reml_ordinary_sigma_re_probe.R) show REML debiases the
  # scale-RE SD vs ML with adequate within-group REPLICATION -- uniform across
  # intercept, slope, and correlated blocks: n_each >= ~8 -> REML less biased and both
  # converge; at n_each = 3 the component is weakly identified and REML UNDERPERFORMS
  # ML (use ML or add replication). q > 2 scale blocks stay rejected below.
  # q > 2 labelled covariance blocks (e.g. a mu-side `(1 + x1 + x2 | id)` q3 block) are
  # admitted under REML (2026-07-08). A recovery ladder
  # (scratchpad/reml_parity_gaps_3A_ladder.R, n_id=60) shows REML is CONSISTENTLY less
  # biased than ML on every block SD at n_each = 5 and 10 -- the classic REML
  # variance-component debiasing. Larger q blocks remain advanced, sample-size hungry
  # fits (see docs/dev-log/known-limitations.md); pdHess is a want, not a gate.
  # Phylogenetic direct-SD scale (`sd_phylo(...) ~ predictors`, heteroscedastic phylo
  # variance) is admitted under REML: it is a location-side variance component the
  # restricted likelihood debiases (validated 2026-07-07 -- runs, recovers, REML gamma
  # coefficients closer to truth than ML, pdHess=TRUE, finite Wald SEs via cov.fixed).
  # Ordinary direct-SD scale formulae remain unvalidated and rejected.
  if (spec$random_scale$mu$n_models > 0L) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented with direct ordinary random-effect scale formulae yet.",
      "i" = "Use a phylogenetic direct-SD scale ({.code sd_phylo(...) ~ ...}), ordinary location random effects, or set {.code REML = FALSE}."
    ))
  }
  phylo_mu <- spec$structured$phylo_mu
  if (isTRUE(phylo_mu$has)) {
    # Scale-side (sigma-endpoint) spatial/animal/relatedness structured effects are
    # admitted under REML (2026-07-08, C1). Like the ordinary scale REs above,
    # `beta_sigma` is marginalized in drm_apply_estimator_spec, so the restricted
    # likelihood debiases the scale-side variance component; the fit mechanism is
    # unchanged (this is an R-side gate relaxation only). A recovery + coverage
    # campaign (Totoro; scratchpad/reml_provider_ladder_parallel.R N=400 recovery,
    # scratchpad/c1_coverage_driver.R N=300 profile coverage) shows REML debiases the
    # scale-side intercept SD 400/400 across spatial/animal/relmat with bias -> 0 as
    # g grows, and REML profile-CI coverage clears the small-g inference_ready floor
    # in every cell (>= 0.926 vs a 0.91 g=8 floor). MEAN-side non-phylo structured
    # effects spanning both endpoints remain rejected; the bivariate validator has
    # its own exact Arc 1b-S1 spatial-q2 exception. Arc 1a admits only pure mean-side,
    # unlabelled intercept-only or intercept-plus-one-slope terms for those three
    # providers. The Gaussian engine and random set are unchanged: `u_phylo` and
    # `beta_mu` are already marginalized exactly.
    structured_type <- structured_mu_type(phylo_mu)
    scale_side_only <- length(phylo_mu_dpar_codes(phylo_mu)) > 0L &&
      all(phylo_mu_dpar_codes(phylo_mu) == 1L)
    mean_provider_admitted <- drm_reml_admits_mean_structured_provider(
      phylo_mu,
      spec$X$sigma,
      spec$random$sigma$n_re
    )
    if (
      !identical(structured_type, "phylo") &&
        !scale_side_only &&
        !mean_provider_admitted
    ) {
      cli::cli_abort(c(
        "{.arg REML} supports phylogenetic ({.fn phylo}) structured effects, scale-side {.fn spatial}/{.fn animal}/{.fn relmat} effects, and pure mean-side unlabelled intercept or intercept-plus-one-slope effects for those three providers.",
        "i" = "These mean-side routes require a constant residual scale ({.code sigma ~ 1}, with no sigma random effect); slope-only, labelled, multiple-slope, heteroscedastic-sigma, and matched mean-scale non-phylogenetic structured effects remain unvalidated. Use an admitted shape or set {.code REML = FALSE}."
      ))
    }
    # A PURE scale-side phylo effect (a sigma endpoint, no mean endpoint) AND a
    # MATCHED mean-and-scale phylo effect (both endpoints -- the q2 2x2 block, e.g.
    # `1 | p | species`) are both admitted under REML. `beta_sigma` is marginalized
    # in drm_apply_estimator_spec, so the restricted likelihood already adjusts for
    # the coupled scale coefficients (Gaussian joint-Laplace restricted likelihood;
    # Noether 2026-07-06) -- no separate adjustment term is needed. The earlier N=120 "REML
    # degrades the mean-side SD" arbiter (2026-07-06) was BELOW q2's N>=250
    # identifiability floor and is SUPERSEDED (2026-07-07): the sample-size ladder
    # (N=250..2000, 30 seeds, doc 221) shows REML is LESS biased than ML on sd_mu at
    # every n, debiases sd_sigma throughout, and recovers the loc-scale correlation
    # (needs N>=1000 to identify). pdHess concordance REML 0.97 > ML 0.93.
  }
  if (qr(as.matrix(spec$X$mu))$rank < ncol(spec$X$mu)) {
    cli::cli_abort(c(
      "{.arg REML} requires a full-rank dense {.code mu} fixed-effect design in this first slice.",
      "i" = "Remove aliased fixed-effect columns or set {.code REML = FALSE}."
    ))
  }
  invisible(TRUE)
}

# REML validation for the bivariate Gaussian model. TMB marginalises beta_mu1 and
# beta_mu2 (Laplace), which forms the exact Gaussian restricted likelihood by
# integrating the location fixed effects. Recovery evidence quantifies the remaining
# finite-sample bias in covariance and correlation estimators. Phylogenetic effects and exact
# fixed-covariance spatial/relmat q2 location-intercept cells are admitted here,
# validated against independent bivariate restricted-likelihood references and
# recovery evidence. The broader phylogenetic surface has a sample-size ladder (doc 221:
# biases collapse to 0 with n, REML debiases the variance components at every n, and
# REML/ML SEs agree). Outside the admitted phylogenetic layouts, the two exact
# exceptions reject slopes, scale-side/q4 blocks, relmat Q, range estimation,
# additional random or direct-SD layers, corpair regression, known covariance,
# and incomplete/weighted pairs. (Checks mirror drm_validate_reml_spec for shared
# model-agnostic fields.)
drm_validate_reml_spec_biv <- function(spec) {
  if (isTRUE(spec$sparse_fixed$mu1) || isTRUE(spec$sparse_fixed$mu2)) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented with sparse fixed-effect matrices yet.",
      "i" = "Use {.code control = drm_control(sparse_fixed = FALSE)} or set {.code REML = FALSE}."
    ))
  }
  # ORDINARY sigma random effects are admitted under REML for bivariate models too
  # (2026-07-08): a labelled scale-side block `(1 | s | id)` on `sigma1`/`sigma2`
  # (bivariate sigma REs require an explicit covariance-block label). `beta_sigma1`
  # and `beta_sigma2` are marginalized in drm_apply_estimator_spec. A bivariate
  # recovery ladder (scratchpad/reml_biv_sigma_re_probe.R, n_id=60) shows both
  # scale-RE SDs recover under ML and REML (REML at least as good; slightly better on
  # the scale-RE correlation at low replication), pdHess 1.00.
  #
  # Bivariate MEAN-scale (`mu`-`sigma`) random-effect correlations are ALSO admitted
  # (2026-07-08) -- e.g. a labelled `(1 | p | id)` block spanning `mu1` and `sigma1`.
  # A recovery ladder (scratchpad/reml_parity_gaps_3A_ladder.R, n_id=60) shows both SDs
  # and the mean-scale correlation recover under ML and REML with small biases (<=0.06),
  # REML at least as good on the scale-side SD.
  #
  # q > 2 labelled covariance blocks are likewise admitted under REML (2026-07-08); the
  # same ladder shows REML CONSISTENTLY less biased than ML on all block SDs (the
  # classic REML variance-component debiasing). Larger q blocks stay sample-size hungry
  # (see docs/dev-log/known-limitations.md); pdHess is a want, not a gate.
  # Phylogenetic direct-SD scale (`sd_phylo1/sd_phylo2 ~ predictors`) with location
  # `phylo` means is admitted under REML (Ayumi's corrected model; same location-side
  # debiasing as the univariate case). Ordinary direct-SD scale formulae stay rejected;
  # the q4-block guard (do not combine sd_phylo with a q=4 phylo block) is separate.
  if (spec$random_scale$mu$n_models > 0L) {
    cli::cli_abort(c(
      "{.arg REML} is not implemented with direct ordinary random-effect scale formulae for bivariate models yet.",
      "i" = "Use a phylogenetic direct-SD scale ({.code sd_phylo1/sd_phylo2 ~ ...}) with location {.fn phylo} terms, or set {.code REML = FALSE}."
    ))
  }
  phylo_mu <- spec$structured$phylo_mu
  if (isTRUE(phylo_mu$has)) {
    structured_type <- structured_mu_type(phylo_mu)
    spatial_q2_admitted <-
      drm_reml_admits_biv_spatial_q2_intercept(spec)
    relmat_q2_admitted <-
      drm_reml_admits_biv_relmat_q2_intercept(spec)
    animal_q2_admitted <-
      drm_reml_admits_biv_animal_q2_intercept(spec)
    if (
      !identical(structured_type, "phylo") &&
        !spatial_q2_admitted &&
        !relmat_q2_admitted &&
        !animal_q2_admitted
    ) {
      cli::cli_abort(c(
        "For bivariate models, {.arg REML} supports phylogenetic ({.fn phylo}) structured effects and exact fixed-covariance spatial, supplied-{.code K} relmat, or supplied-{.code A} animal q2 location blocks.",
        "i" = "The spatial exception requires matching labelled {.code spatial(1 | p | site, coords = coords)} intercepts in {.code mu1} and {.code mu2}, constant {.code sigma1}, {.code sigma2}, and {.code rho12}, complete response pairs, unit weights, and no other random-effect layer.",
        "i" = "The relatedness exception has the same boundaries and requires matching labelled {.code relmat(1 | p | id, K = K)} or {.code animal(1 | p | id, A = A)} intercepts; supplied precision {.code Q}/{.code Ainv}, pedigree-built animal matrices, slopes, q4+, and scale-side bivariate relmat/animal REML routes remain deferred.",
        "i" = "Known covariance, missing or weighted response pairs, and additional random, direct-SD, or corpair layers remain outside both exact exceptions; use an admitted cell or set {.code REML = FALSE}."
      ))
    }
    # Scale-side phylo endpoints are admitted under REML in ALL covariance layouts
    # (2026-07-08): block-diagonal, dense (unstructured) q4, and scale-only.
    #
    # BLOCK-DIAGONAL (phylo location block ⊥ phylo scale block -- distinct labels, e.g.
    # `1 | p | sp` on mu1/mu2 and `1 | ps | sp` on sigma1/sigma2): no mean-scale
    # cross-covariance, identifiable WITH per-group replication
    # (scratchpad/reml_blockdiag_replication_ladder.R: n_each >= 5 -> 100% pdHess,
    # biases -> 0).
    #
    # DENSE q4 (one shared label across all four endpoints, carrying the mean-scale
    # cross-covariances) is ALSO admitted. The earlier "sign-flip + always collapses"
    # verdict is SUPERSEDED: scratchpad/q4_signflip_diagnostic.R proves the
    # DGP<->endpoint mapping is CORRECT (a single nonzero DGP correlation lands on the
    # right pair with the right sign) -- the apparent sign-flip was a symptom of an
    # UNDER-POWERED fit whose variance component collapsed, leaving its correlations
    # unidentified. With adequate information (n_tip >= ~200 AND per-species
    # replication n_each >= ~10) the dense q4 converges and recovers, and REML is
    # STRICTLY BETTER than ML there: higher pdHess/convergence rate (0.75 vs 0.50 at
    # n_tip=200) and variance components debiased toward truth
    # (scratchpad/reml_dense_q4_ladder.R). Rejecting it under REML while ML admits it
    # would be an inverted gate.
    #
    # DATA CAVEAT (not a gate): at 1 obs/species, or n_tip/n_each below the above, the
    # dense q4 collapses (pdHess FALSE, nuisance correlations pinned at the boundary).
    # Use the block-diagonal layout or a FIXED sd_phylo1/sd_phylo2 scale (Model A+) for
    # species-mean data. pdHess is a want, not a gate -- route CIs through
    # profile/bootstrap.
  }
  if (
    qr(as.matrix(spec$X$mu1))$rank < ncol(spec$X$mu1) ||
      qr(as.matrix(spec$X$mu2))$rank < ncol(spec$X$mu2)
  ) {
    cli::cli_abort(c(
      "{.arg REML} requires full-rank dense {.code mu1} and {.code mu2} fixed-effect designs.",
      "i" = "Remove aliased fixed-effect columns or set {.code REML = FALSE}."
    ))
  }
  invisible(TRUE)
}

drm_fit_df <- function(spec, opt) {
  df <- length(opt$par)
  if (identical(spec$estimator, "REML")) {
    # Add back every fixed-effect block TMB marginalized into the Laplace `random`
    # block so `df` counts them as model parameters. `tmb_random_names`
    # (drm_apply_estimator_spec) is the record of what was marginalized: `beta_mu`
    # is always there under REML, and `beta_sigma` is there iff a sigma variance
    # component made the scale coefficients restricted too. Reading it -- rather
    # than re-deriving the `has_sigma_re` gate -- keeps `df` in lockstep with the
    # actual marginalization, so a scale-side REML fit's df (and hence AIC/BIC)
    # counts its sigma fixed effects instead of silently under-counting them.
    marginalized <- spec$tmb_random_names
    blocks <- if (identical(spec$model_type, "biv_gaussian")) {
      c(
        beta_mu1 = "mu1",
        beta_mu2 = "mu2",
        beta_sigma1 = "sigma1",
        beta_sigma2 = "sigma2"
      )
    } else {
      c(beta_mu = "mu", beta_sigma = "sigma")
    }
    for (par_name in names(blocks)) {
      x_name <- blocks[[par_name]]
      if (par_name %in% marginalized && !is.null(spec$X[[x_name]])) {
        df <- df + ncol(spec$X[[x_name]])
      }
    }
  }
  df
}

drm_compute_uncertainty <- function(obj, opt, control, estimator = "ML", hessian_fixed = NULL) {
  if (identical(estimator, "MSPL")) {
    return(list(
      sdr = NULL,
      state = drm_uncertainty_state(
        status = "unsupported",
        se = FALSE,
        message = paste(
          "TMB::sdreport() is intentionally skipped for experimental MSPL",
          "fits. Fixed-effect Wald standard errors, when available, are",
          "computed separately from the unpenalized-Laplace Hessian at the",
          "MSPL estimate (see fit$mspl$wald and vcov()); confidence",
          "intervals remain unsupported."
        )
      )
    ))
  }
  if (!isTRUE(control$se)) {
    return(list(
      sdr = NULL,
      state = drm_uncertainty_state(
        status = "skipped",
        se = FALSE,
        message = paste(
          "TMB::sdreport() was skipped because",
          "drm_control(se = FALSE) was used."
        )
      )
    ))
  }

  # `getReportCovariance = TRUE` (TMB's default) builds the full covariance of
  # every ADREPORTed quantity. A direct-SD surface ADREPORTs one SD per group
  # (`sd_phylo_group`, src/drmTMB.cpp), so that matrix is n_group x n_group and
  # its cost is quadratic in the number of groups. Guard against a legacy plain
  # list `control` (field absent => NULL) silently flipping the TRUE default.
  report_covariance <- if (is.null(control$se_report_covariance)) {
    TRUE
  } else {
    isTRUE(control$se_report_covariance)
  }
  sdr <- tryCatch(
    TMB::sdreport(
      obj,
      par.fixed = opt$par,
      hessian.fixed = hessian_fixed,
      getReportCovariance = report_covariance,
      skip.delta.method = isTRUE(control$se_skip_delta_method)
    ),
    error = function(e) e
  )
  if (inherits(sdr, "error")) {
    return(list(
      sdr = NULL,
      state = drm_uncertainty_state(
        status = "failed",
        se = TRUE,
        message = paste("TMB::sdreport() failed:", conditionMessage(sdr)),
        sdr_error = conditionMessage(sdr)
      )
    ))
  }

  list(
    sdr = sdr,
    state = drm_uncertainty_state(
      status = "ok",
      se = TRUE,
      message = "TMB::sdreport() completed successfully."
    )
  )
}

drm_uncertainty_state <- function(
  status,
  se,
  message,
  sdr_error = NA_character_
) {
  list(
    status = status,
    se = se,
    message = message,
    sdr_error = sdr_error
  )
}

drm_tmb_selected_state <- function(obj, opt) {
  list(
    last.par = obj$env$last.par,
    last.par.best = obj$env$last.par.best,
    opt.par = opt$par
  )
}

drm_pin_tmb_object_to_optimum <- function(obj, opt, state = NULL) {
  if (
    is.null(obj) ||
      is.null(obj$env) ||
      is.null(opt) ||
      is.null(opt$par)
  ) {
    return(invisible(FALSE))
  }
  if (
    is.list(state) &&
      !is.null(state$last.par) &&
      !is.null(state$last.par.best)
  ) {
    obj$env$last.par <- state$last.par
    obj$env$last.par.best <- state$last.par.best
    return(invisible(TRUE))
  }
  fixed <- obj$env$lfixed()
  if (
    is.logical(fixed) &&
      length(fixed) == length(obj$env$last.par) &&
      sum(fixed) == length(opt$par)
  ) {
    last_par <- obj$env$last.par
    last_par[fixed] <- opt$par
    obj$env$last.par <- last_par
  } else if (length(obj$env$last.par) == length(opt$par)) {
    obj$env$last.par <- opt$par
  }

  if (length(obj$env$last.par.best) == length(opt$par)) {
    obj$env$last.par.best <- opt$par
  } else if (
    is.logical(fixed) &&
      length(fixed) == length(obj$env$last.par.best) &&
      sum(fixed) == length(opt$par)
  ) {
    last_par_best <- obj$env$last.par.best
    last_par_best[fixed] <- opt$par
    obj$env$last.par.best <- last_par_best
  }
  invisible(TRUE)
}

# Stationarity gate for an optimiser-successful SD-prior fit (D4, 17 Dec 2026).
# The variance check is unchanged. The score check is the shared scale-relative
# rule, not an absolute `max|g| > 1e-6` cutoff:
#   max_i(|g_i| * max(1, |theta_i|)) / max(1, |objective|)
#   > drm_twin_relative_gradient_tolerance (1e-4).
# At max|g| = 1e-5, |theta_i| <= 1 and |objective| = 100 the relative gradient
# is 1e-7, so the fit stays at code 0. A non-finite or empty gradient still
# fails here. A non-finite or underflowed exp(2 * eta) still fails in the
# variance check before this score test.
drm_sd_prior_check_score <- function(opt, gradient, target_index = NULL) {
  eta <- unname(opt$par[which(names(opt$par) == "log_sd_mu")])
  if (!is.null(target_index)) eta <- eta[target_index]
  if (identical(as.integer(opt$convergence), 0L) &&
      (!length(eta) || any(!is.finite(eta)) || any(!is.finite(exp(2 * eta))) || any(exp(2 * eta) == 0))) {
    opt$convergence <- 1L
    opt$message <- "SD prior fit has a nonfinite or underflowed random-effect variance; convergence not established"
    return(opt)
  }
  if (identical(as.integer(opt$convergence), 0L) &&
      (!length(gradient) || any(!is.finite(gradient)) ||
         drm_convergence_relative_gradient(gradient, opt$par, opt$objective) >
           drm_twin_relative_gradient_tolerance)) {
    opt$convergence <- 1L
    opt$message <- "SD prior fit has a nonzero or nonfinite full score; convergence not established"
  }
  opt
}

# Compute the final outer gradient at `opt$par`, at fit time, so it is stored
# on the fit rather than reconstructed lazily (and only when `obj` was kept)
# inside `check_drm()`'s `check_fixed_gradient()` (`R/check.R`). Uses
# `fixed_gradient_component_label()` (also `R/check.R`) for the worst-component
# label, so a stored value and the live `check_drm()` row always agree -- one
# label rule, not two copies that can drift apart.
drm_fit_gradient <- function(obj, opt) {
  gradient <- tryCatch(
    as.numeric(obj$gr(opt$par)),
    error = function(e) NULL
  )
  if (is.null(gradient) || !all(is.finite(gradient))) {
    return(list(gradient = gradient, max_component = NA_character_))
  }
  names(gradient) <- names(opt$par)
  max_index <- if (length(gradient) > 0L) which.max(abs(gradient)) else NA_integer_
  max_component <- fixed_gradient_component_label(list(opt = opt), gradient, max_index)
  list(gradient = gradient, max_component = max_component)
}

# Interpret an nlminb convergence code. Returns NULL when the optimizer reported
# convergence (code 0) and a short human label otherwise, surfacing the PORT
# message (for example "false convergence (8)").
drm_convergence_label <- function(convergence, message = NULL) {
  if (length(convergence) != 1L || is.na(convergence)) {
    return(NULL)
  }
  if (identical(as.integer(convergence), 0L)) {
    return(NULL)
  }
  has_message <- length(message) == 1L &&
    !is.na(message) &&
    nzchar(message)
  if (has_message) {
    sprintf(
      "optimizer reported non-convergence (code %s: %s)",
      convergence,
      message
    )
  } else {
    sprintf("optimizer reported non-convergence (code %s)", convergence)
  }
}

# Warn at fit time when the optimizer did not converge, so a non-converged fit
# is never returned looking fine. Suppressible like any warning.
drm_warn_if_not_converged <- function(opt) {
  label <- drm_convergence_label(opt$convergence, opt$message)
  if (is.null(label)) {
    return(invisible(FALSE))
  }
  cli::cli_warn(
    c(
      "{.fn drmTMB}: {label}.",
      "i" = "Treat the estimates and standard errors with caution. Inspect {.code fit$optimizer_attempts} and run {.fn check_drm} to diagnose; consider rescaling the data, within-group replication, or a penalized/MAP fit."
    ),
    class = "drmTMB_convergence_warning"
  )
  invisible(TRUE)
}

drm_degenerate_status_geometry_hint <- function(fit) {
  hit <- drm_mle_nonexistent(fit)
  if (!is.null(hit)) {
    return(switch(
      hit$reason,
      binomial_separation = paste(
        "Binomial / Bernoulli fixed-effect design has (quasi-)complete separation;",
        "the maximum-likelihood estimate does not exist."
      ),
      count_mle_nonexistent = paste(
        "The Poisson / NB2 maximum-likelihood estimate does not exist for this",
        "fixed-effect design (all-zero counts, or positives only on a face of",
        "the covariate cone)."
      ),
      unbounded_location_scale = paste(
        "A scale predictor drives an exactly fitted observation to the lower",
        "log(sigma) clamp; the location-scale likelihood has no finite maximum."
      ),
      constant_response = paste(
        "Every observed response is the same value and the location model",
        "reproduces it exactly; the likelihood has no finite maximum."
      ),
      paste0("The maximum-likelihood estimate does not exist (", hit$reason, ").")
    ))
  }
  if (drm_fixed_effect_rank_deficient(fit)) {
    return("The fixed-effect design is rank-deficient (collinearity or aliasing).")
  }
  NULL
}

drm_warn_if_degenerate_status <- function(fit) {
  if (!inherits(fit, "drmTMB")) {
    return(invisible(FALSE))
  }
  if (!identical(as.integer(fit$opt$convergence), 0L)) {
    return(invisible(FALSE))
  }
  if (!identical(convergence_status(fit), "degenerate")) {
    return(invisible(FALSE))
  }
  geometry <- drm_degenerate_status_geometry_hint(fit)
  cli::cli_warn(
    c(
      "{.fn drmTMB}: the fit is {.val degenerate} although the optimizer reported convergence (code 0).",
      if (!is.null(geometry)) c("i" = geometry),
      "i" = "Treat the estimates and standard errors with caution. Inspect {.code fit$optimizer_attempts} and run {.fn check_drm} to diagnose; consider rescaling the data, within-group replication, or a penalized/MAP fit."
    ),
    class = "drmTMB_degenerate_status_warning"
  )
  invisible(TRUE)
}

# Warn at fit time when the optimized objective is not finite. TMB normally
# returns a finite objective at the reported optimum, so this is a defensive
# guard: a non-finite objective means the fit never reached a usable optimum and
# its log-likelihood, estimates, and SEs are meaningless, but the optimizer may
# not have thrown an error.
drm_warn_if_nonfinite_objective <- function(opt) {
  objective <- opt$objective
  if (length(objective) == 1L && is.finite(objective)) {
    return(invisible(FALSE))
  }
  cli::cli_warn(
    c(
      "{.fn drmTMB}: the optimized objective is not finite.",
      "i" = "The fit did not reach a usable optimum; its log-likelihood, estimates, and standard errors are unreliable. Inspect {.code fit$optimizer_attempts} and run {.fn check_drm}; rescale or simplify the model before refitting."
    ),
    class = "drmTMB_nonfinite_objective_warning"
  )
  invisible(TRUE)
}

# Detect whether a selected log-scale soft-clamp is active at the optimum.
# The default selects residual log(sigma) only: residual-sigma accessors also
# call this predicate and must not treat latent random-effect SD as residual
# sigma. Fit/check diagnostics pass the fields selected by the model registry.
# Model types whose main-likelihood scale is wrapped by the log(sigma) soft-clamp
# (Wave 2). Count families without a scale (poisson, zi_poisson, cumulative_logit)
# are excluded. Keep in sync with the clamp call sites in src/drmTMB.cpp.
drm_clamped_scale_families <- function() {
  c(
    "gaussian",
    "biv_gaussian",
    "biv_lognormal",
    "biv_student",
    "student",
    "skew_normal",
    "lognormal",
    "gamma",
    "tweedie",
    "beta",
    "zero_one_beta",
    "beta_binomial",
    "nbinom2",
    "truncated_nbinom2",
    "hurdle_nbinom2",
    "zi_nbinom2"
  )
}

# REPORT names of the raw log(SD) group predictors, one per direct-SD block.
# Every block reports the raw linear predictor; the clamp is applied where the
# likelihood exponentiates it (src/drmTMB.cpp, drm_softclamp_log_sd).
drm_latent_sd_clamp_fields <- function() {
  c(
    "log_sd_mu_group",
    "log_sd_phylo_group",
    "log_sd_phylo2_group",
    "log_sd_sigma_group"
  )
}

drm_active_logsigma_clamp_fields <- function(spec) {
  fields <- if (isTRUE(spec$model_type %in% drm_clamped_scale_families())) {
    c("log_sigma", "log_sigma1", "log_sigma2")
  } else {
    character()
  }
  random_scale <- spec$random_scale
  if (is.list(random_scale)) {
    if (
      is.list(random_scale$mu) &&
        isTRUE(random_scale$mu$n_models > 0L)
    ) {
      fields <- c(fields, "log_sd_mu_group")
    }
    if (
      is.list(random_scale$phylo) &&
        isTRUE(random_scale$phylo$n_models > 0L)
    ) {
      fields <- c(fields, "log_sd_phylo_group")
    }
    if (
      is.list(random_scale$phylo2) &&
        isTRUE(random_scale$phylo2$n_models > 0L)
    ) {
      fields <- c(fields, "log_sd_phylo2_group")
    }
    if (
      is.list(random_scale$sigma) &&
        isTRUE(random_scale$sigma$n_models > 0L)
    ) {
      fields <- c(fields, "log_sd_sigma_group")
    }
  }
  unique(fields)
}

drm_logsigma_clamp_active <- function(
  report,
  tmb_data,
  fields = c("log_sigma", "log_sigma1", "log_sigma2")
) {
  enabled <- tmb_data$use_logsigma_clamp
  if (length(enabled) != 1L || !identical(as.integer(enabled), 1L)) {
    return(NULL)
  }
  band <- tmb_data$logsigma_clamp
  if (length(band) < 2L || anyNA(band[1:2])) {
    return(NULL)
  }
  lo <- band[[1L]]
  hi <- band[[2L]]
  # Match exact REPORT names; imputation fields are deliberately not selected.
  selected <- intersect(fields, names(report))
  if (!length(selected)) {
    return(NULL)
  }
  values <- unlist(report[selected], use.names = FALSE)
  value_fields <- rep.int(selected, lengths(report[selected]))
  finite <- is.finite(values)
  values <- values[finite]
  value_fields <- value_fields[finite]
  # Both bounds are reported. The UPPER arm stays a warning-strength signal: it
  # flags artificial convergence from a runaway scale (sigma -> Inf / overflow).
  # The LOWER arm (sigma -> 0) is often a legitimate result (e.g. meta-analysis
  # tau = 0), so callers should report it as a note rather than a warning -- but
  # it must be reported, because the same lower-clamp arm also fires when the
  # response is on a small numeric scale and the scale coefficient is badly
  # wrong (Dinnage audit C1). Same predicate as R/profile.R:4197.
  if (length(values) == 0L) {
    return(NULL)
  }
  hit_hi <- any(values > hi)
  hit_lo <- any(values < lo)
  if (!hit_hi && !hit_lo) {
    return(NULL)
  }
  chosen <- if (hit_hi) which.max(values) else which.min(values)
  field <- value_fields[[chosen]]
  list(
    value = values[[chosen]],
    arm = if (hit_hi) "upper" else "lower",
    field = field,
    kind = if (field %in% drm_latent_sd_clamp_fields()) {
      "latent random-effect SD"
    } else {
      "residual sigma"
    },
    lo = lo,
    hi = hi
  )
}

# Warn at fit time when the log(sigma) clamp is active at the optimum. The clamp
# keeps a runaway scale finite, but a fit that settles on it may have converged
# artificially (flat saturated tail), so estimates and SEs there are unreliable.
drm_warn_if_clamp_active <- function(obj, spec) {
  fields <- drm_active_logsigma_clamp_fields(spec)
  if (length(fields) == 0L) {
    return(invisible(FALSE))
  }
  report <- tryCatch(obj$report(), error = function(e) NULL)
  if (is.null(report)) {
    return(invisible(FALSE))
  }
  info <- drm_logsigma_clamp_active(report, spec$tmb_data, fields = fields)
  # The lower arm (sigma -> 0) is often a legitimate result (e.g. meta-analysis
  # tau = 0); it is surfaced by check_drm() (as a note, not a warning) rather
  # than raised as a fit-time cli warning here, to avoid warning on every
  # variance-zero boundary fit. Only the upper (runaway-scale) arm warns.
  if (is.null(info) || !identical(info$arm, "upper")) {
    return(drm_warn_if_scale_spread(report))
  }
  if (identical(info$kind, "latent random-effect SD")) {
    cli::cli_warn(
      c(
        "{.fn drmTMB}: the latent random-effect {.code log(SD)} clamp is active at the optimum (the fitted log(SD) reached {.val {round(info$value, 1)}}, above the band upper bound {.val {info$hi}}).",
        "i" = "The group-level SD predictor may be in the saturated tail, so its estimates and standard errors can be unreliable. Check the group-level design and replication, inspect the SD profile, or widen the band with {.code drm_control(logsigma_clamp = )}; {.fn check_drm} reports the fit state."
      ),
      class = "drmTMB_clamp_active_warning"
    )
    return(invisible(TRUE))
  }
  cli::cli_warn(
    c(
      "{.fn drmTMB}: the {.code log(sigma)} clamp is active at the optimum (the fitted {.code log(sigma)} reached {.val {round(info$value, 1)}}, above the band upper bound {.val {info$hi}}).",
      "i" = "The scale ran to the upper clamp, so the fit may have converged artificially: estimates and standard errors near the clamp are unreliable. Rescale the response, widen the band with {.code drm_control(logsigma_clamp = )}, add within-group replication, or use a penalized/MAP fit; {.fn check_drm} reports the fit state."
    ),
    class = "drmTMB_clamp_active_warning"
  )
  invisible(TRUE)
}

# Unit-free scale-spread guard, the same bare rule as DRModels.jl#1066
# (`_SCALE_RUNOFF_LOG_SPREAD`): flag a fit whose fitted log(sigma) spans more
# than log(1e4) across observations within one scale. Rescaling the response
# shifts every log(sigma) equally, so the spread is unit-free. A `sigma ~ 1`
# fit has zero spread and never fires. Unlike the clamp arms it does not need
# the clamp to be hit, and it reads only the main-likelihood scales (the
# missing-predictor `log_sigma_*_mi` scales are excluded).
drm_logsigma_scale_spread <- function(report, threshold = log(1e4)) {
  fields <- report[names(report) %in% c("log_sigma", "log_sigma1", "log_sigma2")]
  spreads <- vapply(
    fields,
    function(x) {
      x <- as.numeric(x)
      x <- x[is.finite(x)]
      if (length(x) < 2L) 0 else diff(range(x))
    },
    numeric(1L)
  )
  if (length(spreads) == 0L || max(spreads) <= threshold) {
    return(NULL)
  }
  list(spread = max(spreads), threshold = threshold)
}

drm_warn_if_scale_spread <- function(report) {
  info <- drm_logsigma_scale_spread(report)
  if (is.null(info)) {
    return(invisible(FALSE))
  }
  cli::cli_warn(
    c(
      "{.fn drmTMB}: the fitted {.code log(sigma)} spans {.val {round(info$spread, 1)}} across observations, more than {.code log(1e4)} = {.val {round(info$threshold, 1)}}.",
      "i" = "A scale range wider than 10^4 usually means the scale is running off (or the design is extreme), so the reported convergence, estimates and standard errors may be unreliable even when the clamp is not hit. Rescale the response, simplify the {.code sigma} formula, or use a penalized/MAP fit; {.fn check_drm} reports the fit state."
    ),
    class = "drmTMB_scale_spread_warning"
  )
  invisible(TRUE)
}

reject_corpair_formula_entries <- function(entries) {
  is_corpair <- vapply(
    entries,
    function(entry) is.list(entry$corpair),
    logical(1L)
  )
  if (!any(is_corpair)) {
    return(invisible(NULL))
  }
  labels <- vapply(
    entries[is_corpair],
    function(entry) entry$dpar,
    character(1L)
  )
  cli::cli_abort(c(
    "{.fn corpair} formula syntax is reserved but not implemented yet.",
    "x" = "Unsupported formula{?s}: {.val {labels}}.",
    "i" = "{.code rho12 = ~ x} models residual within-observation correlation; {.fn corpairs} extracts fitted latent random-effect correlations.",
    "i" = "Predictor-dependent latent random-effect correlations will come after constant ordinary q4 diagnostics are stable."
  ))
}

drm_spec_response_names <- function(spec) {
  response_dpars <- if (
    spec$model_type %in% c("biv_gaussian", "biv_lognormal", "biv_student")
  ) {
    c("mu1", "mu2")
  } else {
    "mu"
  }
  out <- stats::setNames(
    as.list(rep(NA_character_, length(response_dpars))),
    response_dpars
  )
  for (dpar in response_dpars) {
    mf <- spec$model_frame[[dpar]]
    if (is.data.frame(mf) && ncol(mf) > 0L) {
      out[[dpar]] <- names(mf)[[1L]]
    }
  }
  out
}

# Codes must match src/drm_numeric.h:103 (drm_binom_log_mu).
drm_binomial_links <- function() c("logit", "probit", "cloglog")

drm_binomial_link_code <- function(link) switch(link, logit = 0L, probit = 1L, cloglog = 2L,
  cli::cli_abort("Internal error: unsupported binomial link {.val {link}}."))

drm_family_type <- function(family) {
  if (is.function(family) && identical(family, base::beta)) {
    drm_abort_base_beta_as_family()
  }
  if (inherits(family, "family") && identical(family$family, "gaussian")) {
    if (!identical(family$link, "identity")) {
      cli::cli_abort(c(
        "{.pkg drmTMB} Gaussian models currently require {.code gaussian()}, identity link.",
        "x" = "Received Gaussian link {.val {family$link}}.",
        "i" = "The implemented Gaussian contract is {.code mu = X_mu beta_mu} on the identity scale."
      ))
    }
    return("gaussian")
  }
  if (inherits(family, "family") && identical(family$family, "Gamma")) {
    if (!identical(family$link, "log")) {
      cli::cli_abort(c(
        "{.pkg drmTMB} Gamma models currently require {.code Gamma(link = \"log\")}.",
        "x" = "Received Gamma link {.val {family$link}}.",
        "i" = "The implemented Gamma contract is {.code log(mu) = X_mu beta_mu} and {.code log(sigma) = X_sigma beta_sigma}, where {.code sigma} is the coefficient of variation."
      ))
    }
    return("gamma")
  }
  if (inherits(family, "family") && identical(family$family, "poisson")) {
    if (!identical(family$link, "log")) {
      cli::cli_abort(c(
        "{.pkg drmTMB} Poisson models currently require {.code poisson(link = \"log\")}.",
        "x" = "Received Poisson link {.val {family$link}}.",
        "i" = "The implemented Poisson contract is {.code log(mu) = X_mu beta_mu}."
      ))
    }
    return("poisson")
  }
  if (inherits(family, "family") && identical(family$family, "binomial")) {
    if (!family$link %in% drm_binomial_links()) {
      cli::cli_abort(c(
        "{.pkg drmTMB} binomial models support {.code binomial(link = \"logit\")}, {.code binomial(link = \"probit\")}, and {.code binomial(link = \"cloglog\")}.",
        "x" = "Received binomial link {.val {family$link}}.",
        "i" = "The binomial-response contract is {.code link(mu) = X_mu beta_mu}; use {.code cbind(successes, failures)} for trial denominators."
      ))
    }
    return("binomial")
  }
  if (inherits(family, "drm_family") && identical(family$name, "nbinom2")) {
    return("nbinom2")
  }
  if (inherits(family, "drm_family") && identical(family$name, "tweedie")) {
    return("tweedie")
  }
  if (
    inherits(family, "drm_family") &&
      identical(family$name, "truncated_nbinom2")
  ) {
    return("truncated_nbinom2")
  }
  if (inherits(family, "drm_family") && identical(family$name, "beta")) {
    return("beta")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "zero_one_beta")
  ) {
    return("zero_one_beta")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "beta_binomial")
  ) {
    return("beta_binomial")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "cumulative_logit")
  ) {
    return("cumulative_logit")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "biv_lognormal")
  ) {
    return("biv_lognormal")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "biv_student")
  ) {
    return("biv_student")
  }
  if (
    inherits(family, "drm_family") && identical(family$name, "biv_gaussian")
  ) {
    return("biv_gaussian")
  }
  if (inherits(family, "drm_family") && identical(family$name, "student")) {
    return("student")
  }
  if (inherits(family, "drm_family") && identical(family$name, "skew_normal")) {
    return("skew_normal")
  }
  if (inherits(family, "drm_family") && identical(family$name, "lognormal")) {
    return("lognormal")
  }
  composed <- drm_composed_families(family)
  if (!is.null(composed)) {
    family_names <- vapply(composed, `[[`, character(1), "family")
    if (length(family_names) != 2L) {
      cli::cli_abort(c(
        "{.pkg drmTMB} currently supports one-response and two-response models only.",
        "x" = "Received {length(family_names)} response families: {.val {family_names}}.",
        "i" = "Use a single family such as {.fn gaussian} or a two-response family such as {.code c(gaussian(), gaussian())}."
      ))
    }
    if (identical(family_names, c("gaussian", "gaussian"))) {
      for (comp in composed) {
        if (!identical(comp$link, "identity")) {
          cli::cli_abort(c(
            "{.pkg drmTMB} Gaussian models currently require {.code gaussian()}, identity link.",
            "x" = "Received Gaussian link {.val {comp$link}}.",
            "i" = "The implemented Gaussian contract is {.code mu = X_mu beta_mu} on the identity scale."
          ))
        }
      }
      return("biv_gaussian")
    }
    cli::cli_abort(c(
      "Mixed-response bivariate families are not implemented yet.",
      "x" = "Requested families: {.val {family_names}}.",
      "i" = "Only {.code family = c(gaussian(), gaussian())} or {.code family = list(gaussian(), gaussian())} is currently routed to the bivariate Gaussian engine."
    ))
  }
  drm_maybe_abort_foreign_stats_family(family)
  drm_maybe_abort_foreign_near_name_family(family)
  cli::cli_abort(
    "Currently supported families are {.code gaussian()}, {.fn student}, {.fn skew_normal}, {.fn lognormal}, {.fn biv_lognormal}, {.fn biv_student}, {.code Gamma(link = \"log\")}, {.fn tweedie}, {.fn beta_family}, {.fn zero_one_beta}, {.fn beta_binomial}, {.code binomial(link = \"logit\"/\"probit\"/\"cloglog\")}, {.fn cumulative_logit}, {.code poisson(link = \"log\")}, {.fn nbinom2}, {.fn truncated_nbinom2}, {.fn biv_gaussian}, {.code c(gaussian(), gaussian())}, and {.code list(gaussian(), gaussian())}. Zero-inflated Poisson and NB2 models use the same family route plus a {.code zi ~ ...} formula; hurdle NB2 models use {.fn truncated_nbinom2} plus a {.code hu ~ ...} formula."
  )
}

drm_composed_families <- function(family) {
  if (
    is.list(family) &&
      !inherits(family, "family") &&
      !inherits(family, "drm_family") &&
      length(family) >= 2L &&
      all(vapply(family, is_r_family_object, logical(1)))
  ) {
    return(family)
  }
  if (
    !is.list(family) ||
      inherits(family, "family") ||
      inherits(family, "drm_family")
  ) {
    return(NULL)
  }
  family_starts <- which(names(family) == "family")
  if (length(family_starts) < 2L || family_starts[[1L]] != 1L) {
    return(NULL)
  }
  family_ends <- c(family_starts[-1L] - 1L, length(family))
  families <- Map(
    function(start, end) {
      out <- family[seq.int(start, end)]
      class(out) <- "family"
      out
    },
    family_starts,
    family_ends
  )
  if (!all(vapply(families, is_r_family_object, logical(1)))) {
    return(NULL)
  }
  families
}

is_r_family_object <- function(x) {
  inherits(x, "family") && is.character(x$family) && length(x$family) == 1L
}

drm_is_likely_family_object <- function(x) {
  inherits(x, "drm_family") || is_r_family_object(x)
}

drm_build_gaussian_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  control = drm_control(),
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_spatial(") |
    startsWith(dpars, "sd_animal(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Univariate Gaussian models only support {.code mu} and {.code sigma}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = "Name each parameter formula in {.fn bf}, such as {.code bf(y ~ x, sigma ~ x)}."
    ))
  }

  if (sum(dpars[!is_sd_dpar] == "mu") != 1L) {
    cli::cli_abort(
      "A univariate Gaussian model requires exactly one location formula."
    )
  }
  if (sum(dpars[!is_sd_dpar] == "sigma") > 1L) {
    cli::cli_abort(
      "A univariate Gaussian model can have at most one residual {.code sigma} formula."
    )
  }
  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_dpar <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_dpar) > 0L) {
    cli::cli_abort(c(
      "Gaussian random-effect SD formulas can target {.code mu} or {.code sigma}.",
      "x" = "Unsupported target{?s}: {.val {unsupported_sd_dpar}}."
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  sd_phylo_entries <- if (any(is_sd_phylo_dpar)) {
    entries[is_sd_phylo_dpar]
  } else {
    list()
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Use {.code family = c(gaussian(), gaussian())} or explicit formulas such as {.code mu1 = y1 ~ x} and {.code mu2 = y2 ~ x}."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  mu_entry$rhs <- meta$rhs
  V_known_full <- evaluate_known_v(meta$V, data, env)
  mu_temporal <- extract_gaussian_mu_temporal_term(mu_entry)
  mu_entry$rhs <- mu_temporal$rhs
  validate_temporal_raw_data(mu_temporal$term, data)
  if (!is.null(mu_temporal$term) && !is.null(weights) && any(weights != 1)) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep Gaussian models currently require unit likelihood weights.",
      "i" = "Remove {.arg weights} or supply one weight for every observation while the unweighted marginal covariance route is fitted."
    ))
  }
  if (!is.null(mu_temporal$term) && (
    !is.null(meta$V) ||
      length(sd_mu_entries) > 0L ||
      length(sd_phylo_entries) > 0L ||
      !is.null(impute) ||
      include_missing_response ||
      identical(missing$predictor, "model") ||
      isTRUE(control$sparse_fixed) ||
      isTRUE(control$aggregate_gaussian)
  )) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep Gaussian models do not support this additional modelling feature yet.",
      "i" = "Use fixed mean predictors and offsets, {.code sigma ~ 1}, and at most one matching {.code (1 | id)} intercept."
    ))
  }
  if (any(vapply(
    sigma_entry$structured,
    function(term) identical(term$type, "temporal"),
    logical(1)
  ))) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep effects are only implemented for the Gaussian {.code mu} formula.",
      "i" = "Use {.code y ~ temporal(1 | id, time = occasion, structure = \"ar1\")} or {.code y ~ temporal(1 | id, time = elapsed, structure = \"ou\")}, with {.code sigma ~ 1}."
    ))
  }
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(
    mu_entry,
    allow_slope = TRUE
  )
  mu_entry$rhs <- mu_phylo_interaction$rhs
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry, allow_mesh = TRUE)
  mu_entry$rhs <- mu_spatial$rhs
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  sigma_phylo <- extract_gaussian_mu_phylo_term(sigma_entry, dpar = "sigma")
  sigma_entry$rhs <- sigma_phylo$rhs
  sigma_spatial <- extract_gaussian_mu_spatial_term(
    sigma_entry,
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_spatial$rhs
  sigma_animal <- extract_gaussian_mu_known_term(
    sigma_entry,
    "animal",
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_animal$rhs
  sigma_relmat <- extract_gaussian_mu_known_term(
    sigma_entry,
    "relmat",
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_relmat$rhs
  raw_structured_terms <- list(
    phylo = list(mu = mu_phylo$term, sigma = sigma_phylo$term),
    phylo_interaction = list(mu = mu_phylo_interaction$term, sigma = NULL),
    spatial = list(mu = mu_spatial$term, sigma = sigma_spatial$term),
    animal = list(mu = mu_animal$term, sigma = sigma_animal$term),
    relmat = list(mu = mu_relmat$term, sigma = sigma_relmat$term)
  )
  active_structured <- names(raw_structured_terms)[
    vapply(
      raw_structured_terms,
      function(terms) {
        !is.null(terms$mu) || !is.null(terms$sigma)
      },
      logical(1)
    )
  ]
  if (length(active_structured) > 1L) {
    cli::cli_abort(c(
      "Only one structured effect type is implemented per univariate Gaussian model.",
      "x" = "The model contains structured effect types: {.val {active_structured}}.",
      "i" = "Fit one structured layer at a time until multiple structured layers have their own identifiability checks."
    ))
  }
  paired_phylo_temporal_ou <- validate_phylo_temporal_ou_pair(
    mu_temporal$term, mu_phylo$term, data, env
  )
  if (!is.null(mu_temporal$term) && length(active_structured) > 0L &&
      !isTRUE(paired_phylo_temporal_ou)) {
    cli::cli_abort(c(
      "Temporal AR1, OU, and homtoep models cannot be combined with another structured effect in this slice.",
      "x" = "The model also contains {.val {active_structured}}.",
      "i" = "The only admitted combined route is {.code phylo(1 | species, tree = tree) + temporal(1 | species, time = elapsed, structure = \"ou\")}."
    ))
  }
  structured_terms <- lapply(
    names(raw_structured_terms),
    function(marker) {
      combine_univariate_structured_terms(
        raw_structured_terms[[marker]]$mu,
        raw_structured_terms[[marker]]$sigma,
        marker = marker,
        allow_labelled_mu_q2_sd = length(sd_phylo_entries) > 0L &&
          marker %in% c("animal", "relmat", "phylo", "spatial")
      )
    }
  )
  names(structured_terms) <- names(raw_structured_terms)
  structured_term <- if (length(active_structured) == 1L) {
    structured_terms[[active_structured]]
  } else {
    NULL
  }
  mesh_spatial_term <- if (
    identical(active_structured, "spatial") &&
      !is.null(structured_term) &&
      identical(structured_term$structure, "mesh")
  ) {
    validate_gaussian_mesh_spatial_term(structured_term, sigma_entry, data)
    structured_term
  } else {
    NULL
  }
  if (!is.null(mesh_spatial_term)) {
    structured_term <- NULL
  }
  mu_phylo$term <- structured_terms$phylo
  mu_phylo_interaction$term <- structured_terms$phylo_interaction
  mu_spatial$term <- structured_terms$spatial
  mu_animal$term <- structured_terms$animal
  mu_relmat$term <- structured_terms$relmat
  mu_re <- extract_random_mu_terms(mu_entry$rhs, "mu")
  mu_entry$rhs <- mu_re$rhs
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_temporal_gaussian_terms(
    mu_temporal$term,
    mu_re,
    sigma_re,
    sigma_entry$rhs,
    data,
    paired_phylo_stable = paired_phylo_temporal_ou
  )
  if (!is.null(mesh_spatial_term) && length(mu_re$terms) > 0L) {
    cli::cli_abort(
      "The first mesh spatial route cannot yet be combined with ordinary random effects."
    )
  }
  active_mu_terms <- remove_qgt2_random_mu_terms(mu_re$terms)
  # q3 and q4 unlabelled correlated blocks admit per-coefficient sd() formulas
  # through the re_cov registry; larger blocks remain refused.
  gaussian_re_cov_sd_terms <- Filter(function(term) {
    length(term$coef_names) >= 3L
  }, mu_re$terms)
  gaussian_re_cov_sd <- length(sd_mu_entries) > 0L &&
    length(gaussian_re_cov_sd_terms) == 1L &&
    length(gaussian_re_cov_sd_terms[[1L]]$coef_names) %in% 3:4 &&
    identical(gaussian_re_cov_sd_terms[[1L]]$type, "correlated_block") &&
    is.null(gaussian_re_cov_sd_terms[[1L]]$covariance_label)
  if (length(sd_mu_entries) > 0L &&
      length(active_mu_terms) < length(mu_re$terms) &&
      !gaussian_re_cov_sd) {
    cli::cli_abort(c(
      "Gaussian ordinary {.code sd()} regression cannot be combined with a correlated random-effect block of five or more coefficients, a labelled block, or more than one such block.",
      "i" = "Use independent terms, an unlabelled {.code (1 + x | group)} block of two coefficients, or one unlabelled block of three or four coefficients with {.code sd()} formulas."
    ))
  }
  allow_gaussian_structured_q2_sd <-
    !is.null(structured_term) &&
    structured_mu_type(structured_term) %in% c("animal", "relmat", "phylo", "spatial") &&
    length(structured_term$coef_names) == 2L &&
    identical(structured_term$coef_names[[1L]], "(Intercept)") &&
    identical(phylo_mu_endpoint_dpars(structured_term), c("mu", "mu")) &&
    length(sd_phylo_entries) > 0L
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    structured_term,
    allow_multiple_coefficients = allow_gaussian_structured_q2_sd,
    allow_sigma_endpoint = TRUE
  )
  if (allow_gaussian_structured_q2_sd) {
    selected_coefficients <- vapply(
      sd_phylo_targets, `[[`, integer(1L), "target_coef"
    )
    if (anyDuplicated(selected_coefficients) ||
        !setequal(selected_coefficients, seq_along(structured_term$coef_names))) {
      cli::cli_abort(c(
        "Gaussian {structured_mu_type(structured_term)} intercept-slope SD regression requires one SD formula for each coefficient.",
        "x" = "Select exactly {.val {structured_term$coef_names}} with separate {.code coef} selectors.",
        "i" = "Each latent structured field has its own SD regression."
      ))
    }
    if (anyDuplicated(vapply(sd_phylo_entries, `[[`, character(1L), "dpar"))) {
      for (i in seq_along(sd_phylo_entries)) {
        coef_name <- structured_term$coef_names[[
          sd_phylo_targets[[i]]$target_coef
        ]]
        sd_phylo_entries[[i]]$dpar <- format_sd_lhs_dpar(
          paste0("sd_", structured_mu_type(structured_term)),
          sd_phylo_targets[[i]]$group, "mu", coef_name,
          NA_character_
        )
        sd_phylo_targets[[i]]$dpar <- sd_phylo_entries[[i]]$dpar
      }
    }
  }
  mi_setup <- drm_prepare_gaussian_mi_setup(
    mu_entry$rhs,
    impute,
    missing,
    allow_k2 = TRUE
  )
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  mi_setup2 <- drm_mi_setup_second(mi_setup)
  sparse_mu <- isTRUE(control$sparse_fixed)
  aggregate_gaussian <- isTRUE(control$aggregate_gaussian)
  if (length(sd_sigma_entries) > 0L &&
      (include_missing_response || include_missing_predictor ||
       aggregate_gaussian || !is.null(structured_term) ||
       length(sigma_re$terms) != 1L ||
       !sigma_re$terms[[1L]]$type %in% c("intercept", "slope") ||
       length(sigma_re$terms[[1L]]$coef_names) != 1L ||
       !is.null(sigma_re$terms[[1L]]$covariance_label))) {
    cli::cli_abort(c(
      "Gaussian sigma-endpoint SD regression currently supports one independent sigma random intercept or numeric random slope, no structured terms, and complete unaggregated data.",
      "i" = "Use one {.code (1 | group)} or {.code (0 + x | group)} term in {.code sigma}, no structured terms, and a group-constant SD predictor."
    ))
  }
  if (any(vapply(
    sd_phylo_targets,
    function(target) identical(target$target_dpar, "sigma"),
    logical(1L)
  )) && (include_missing_response || include_missing_predictor ||
         !is.null(meta$V) || length(mu_re$terms) > 0L ||
         length(sigma_re$terms) > 0L)) {
    cli::cli_abort(c(
      "Gaussian sigma-endpoint structured SD regression is implemented for one structured sigma intercept alone.",
      "x" = "It cannot yet be combined with ordinary random effects, {.fn meta_V}, or missing-data models.",
      "i" = "Use {.code y ~ x}, {.code sigma ~ 1 + phylo(1 | group, tree = tree)} (or {.fn animal}, {.fn relmat}, {.fn spatial}) and {.code sd(group, level = ..., dpar = \"sigma\") ~ z}."
    ))
  }
  if (include_missing_predictor && sparse_mu) {
    cli::cli_abort(c(
      "Gaussian {.fn mi} predictor models are not implemented with sparse fixed-effect matrices in MD3a.",
      "i" = "Set {.code sparse_fixed = FALSE} for the current Gaussian {.fn mi} route."
    ))
  }
  if (include_missing_response && aggregate_gaussian) {
    cli::cli_abort(c(
      "Gaussian response-missingness masks are not implemented with Gaussian aggregation in MD1.",
      "i" = "Set {.code aggregate_gaussian = FALSE} or use the default {.code missing = miss_control(response = \"drop\")}."
    ))
  }
  if (include_missing_predictor && aggregate_gaussian) {
    cli::cli_abort(c(
      "Gaussian {.fn mi} predictor models are not implemented with Gaussian aggregation in MD3a.",
      "i" = "Set {.code aggregate_gaussian = FALSE} for the current Gaussian {.fn mi} route."
    ))
  }
  if (aggregate_gaussian) {
    validate_gaussian_aggregation_gaussian(
      meta = meta,
      mu_phylo = mu_phylo,
      mu_phylo_interaction = mu_phylo_interaction,
      mu_spatial = mu_spatial,
      mu_animal = mu_animal,
      mu_relmat = mu_relmat,
      mu_re = mu_re,
      sigma_re = sigma_re,
      sd_mu_entries = sd_mu_entries,
      sd_phylo_entries = sd_phylo_entries,
      sparse_mu = sparse_mu
    )
  }
  if (sparse_mu) {
    validate_sparse_fixed_gaussian(
      meta = meta,
      mu_phylo = mu_phylo,
      mu_phylo_interaction = mu_phylo_interaction,
      mu_spatial = mu_spatial,
      mu_animal = mu_animal,
      mu_relmat = mu_relmat,
      mu_re = mu_re,
      sigma_re = sigma_re,
      sd_mu_entries = sd_mu_entries,
      sd_phylo_entries = sd_phylo_entries,
      sigma_entry = sigma_entry
    )
  }

  if (aggregate_gaussian && formula_contains_call(mu_entry$rhs, "offset")) {
    cli::cli_abort(c(
      "Gaussian aggregation does not support {.fn offset} terms in the {.code mu} formula.",
      "x" = "Aggregation reduces rows to group summaries, so a row-level offset has no aggregated counterpart.",
      "i" = "Use {.code control = drm_control(aggregate_gaussian = FALSE)} to fit the row-level model with its offset."
    ))
  }
  drm_reject_phase1_terms(mu_entry$rhs, "mu", allow_offset = TRUE)
  drm_reject_phase1_terms(sigma_entry$rhs, "sigma")
  for (sd_mu_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_mu_entry$rhs, sd_mu_entry$dpar)
  }
  for (sd_sigma_entry in sd_sigma_entries) {
    drm_reject_phase1_terms(sd_sigma_entry$rhs, sd_sigma_entry$dpar)
  }
  for (sd_phylo_entry in sd_phylo_entries) {
    drm_reject_phase1_terms(sd_phylo_entry$rhs, sd_phylo_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_sigma <- lapply(sd_sigma_entries, drm_entry_formula, response = FALSE)
  f_sd_phylo <- lapply(sd_phylo_entries, drm_entry_formula, response = FALSE)

  mu_model_vars <- if (include_missing_response) {
    all.vars(stats::delete.response(stats::terms(f_mu)))
  } else {
    all.vars(f_mu)
  }
  if (include_missing_predictor) {
    mu_model_vars <- setdiff(mu_model_vars, drm_mi_setup_variables(mi_setup))
  }
  impute_vars <- if (include_missing_predictor) {
    c(
      all.vars(stats::delete.response(stats::terms(mi_setup$formula))),
      mi_setup$trials_variable,
      if (is.list(mi_setup$random) && isTRUE(mi_setup$random$enabled)) {
        mi_setup$random$group
      },
      if (
        is.list(mi_setup$structured) &&
          isTRUE(mi_setup$structured$enabled)
      ) {
        structured_mu_vars(mi_setup$structured$term)
      },
      if (is.list(mi_setup2)) {
        c(
          all.vars(stats::delete.response(stats::terms(mi_setup2$formula))),
          mi_setup2$trials_variable
        )
      }
    )
  } else {
    character(0)
  }
  if (include_missing_predictor) {
    response_vars <- all.vars(f_mu[[2L]])
    response_in_impute <- intersect(impute_vars, response_vars)
    if (length(response_in_impute) > 0L) {
      cli::cli_abort(c(
        "The first {.arg impute} slice does not allow response variables as predictor-model covariates.",
        "x" = "Remove response variable{?s} {.val {response_in_impute}} from the {.arg impute} formula."
      ))
    }
  }
  vars <- unique(c(
    mu_model_vars,
    all.vars(f_sigma),
    impute_vars,
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_sigma, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_phylo, all.vars), use.names = FALSE),
    structured_mu_vars(structured_term),
    structured_mu_vars(mesh_spatial_term),
    if (!is.null(mu_temporal$term)) {
      c(mu_temporal$term$group, mu_temporal$term$time)
    },
    vapply(
      sd_mu_entries,
      function(entry) parse_sd_lhs(entry$lhs)$group,
      character(1)
    ),
    vapply(
      sd_sigma_entries,
      function(entry) parse_sd_lhs(entry$lhs)$group,
      character(1)
    ),
    vapply(sd_phylo_targets, `[[`, character(1), "group"),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms)
  ))
  if (length(vars) > 0L) {
    model_keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    model_keep <- rep(TRUE, nrow(data))
  }
  if (
    (include_missing_response || include_missing_predictor) && any(!model_keep)
  ) {
    cli::cli_abort(c(
      "Missing predictors, grouping variables, or structured-effect inputs outside explicit {.fn mi} terms are not implemented for current missing-data slices.",
      "x" = "{sum(!model_keep)} data row{?s} {?has/have} missing model-input value{?s}.",
      "i" = "Keep ordinary predictors complete, or model one supported missing predictor with {.fn mi} and {.arg impute}."
    ))
  }

  V_known_model <- subset_known_v(V_known_full, model_keep, validate = FALSE)
  keep <- model_keep
  keep[model_keep] <- known_v_complete(V_known_model)
  drm_warn_phylo_species_not_in_tree(
    data,
    list(mu_phylo$term, sigma_phylo$term),
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  V_known <- subset_known_v(V_known_full, keep)
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )
  if (aggregate_gaussian) {
    drm_validate_gaussian_aggregation_weights(weights_model)
  }

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "Gaussian",
    V_known = V_known
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  V_known <- aligned$V_known
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "Gaussian")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && any(!observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing Gaussian response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed Gaussian response is required for fitting."
    )
  }
  if (!all(is.finite(y_raw[observed_y]))) {
    cli::cli_abort(
      "Gaussian models require finite observed response values."
    )
  }
  warn_zero_known_v(V_known, observed_y)
  response_sentinel <- if (include_missing_response) {
    drm_missing_response_sentinel()
  } else {
    NA_real_
  }
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }
  if (
    include_missing_response &&
      identical(V_known$type, "matrix") &&
      any(!observed_y)
  ) {
    cli::cli_abort(c(
      "Gaussian response-missingness masks are not implemented for dense known sampling covariance matrices in MD1.",
      "i" = "Use diagonal {.fn meta_V} variances, complete responses, or the default complete-case response policy."
    ))
  }
  if (
    include_missing_predictor &&
      identical(V_known$type, "matrix") &&
      mi_setup$family %in%
        c(
          "bernoulli",
          "ordinal",
          "categorical",
          "beta",
          "zero_one_beta",
          "beta_binomial",
          "poisson",
          "nbinom2",
          "truncated_nbinom2",
          "lognormal",
          "gamma",
          "tweedie"
        )
  ) {
    cli::cli_abort(c(
      "Non-Gaussian {.fn mi} predictor models are not implemented with dense known sampling covariance matrices.",
      "i" = "Use diagonal known variances, complete the non-Gaussian predictor, or fit a supported Gaussian {.fn mi} predictor model."
    ))
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  missing_predictor2 <- if (is.list(mi_setup2)) {
    drm_build_gaussian_missing_predictor_model(
      mi_setup2,
      data_model,
      env = env
    )
  } else {
    drm_empty_missing_predictor_model(nrow(data_model))
  }
  if (include_missing_predictor) {
    missing_response_value <- if (is.null(missing_predictor$response_value)) {
      missing_predictor$x
    } else {
      missing_predictor$response_value
    }
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_response_value
    if (isTRUE(missing_predictor2$enabled)) {
      if (!missing_predictor2$model_column %in% names(mf_mu)) {
        cli::cli_abort(
          "Internal {.fn mi} model-frame error: second missing predictor column was not retained."
        )
      }
      mf_mu[[missing_predictor2$model_column]] <- missing_predictor2$x
    }
  }

  terms_mu <- stats::delete.response(stats::terms(mf_mu))
  X_mu <- drm_fixed_effect_matrix(terms_mu, mf_mu, sparse = sparse_mu)
  if (include_missing_predictor) {
    if (missing_predictor$family %in% c("ordinal", "categorical")) {
      missing_predictor <- drm_missing_predictor_state_design(
        missing_predictor,
        mf_mu,
        terms_mu,
        X_mu
      )
    } else {
      missing_predictor$mu_col <- match(
        missing_predictor$model_column,
        colnames(X_mu)
      )
      if (is.na(missing_predictor$mu_col)) {
        cli::cli_abort(
          "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
        )
      }
    }
    if (isTRUE(missing_predictor2$enabled)) {
      missing_predictor2$mu_col <- match(
        missing_predictor2$model_column,
        colnames(X_mu)
      )
      if (is.na(missing_predictor2$mu_col)) {
        cli::cli_abort(
          "Internal {.fn mi} design-matrix error: second missing predictor coefficient column was not found."
        )
      }
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma")
  if (sparse_mu) {
    validate_sparse_fixed_gaussian_design(X_sigma)
  }
  gaussian_aggregation <- if (aggregate_gaussian) {
    drm_gaussian_aggregation(
      y = y,
      X_mu = X_mu,
      X_sigma = X_sigma,
      weights = weights_model
    )
  } else {
    empty_gaussian_aggregation()
  }
  re_mu_registry <- build_random_mu_structure(mu_re$terms, data_model)
  re_mu <- build_random_mu_structure(active_mu_terms, data_model)
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    if (gaussian_re_cov_sd) re_mu_registry else re_mu,
    family_label = "Gaussian",
    allow_slopes = TRUE,
    allow_independent_same_group = TRUE,
    allow_correlated_q2 = TRUE,
    allow_correlated_blocks = gaussian_re_cov_sd
  )
  if (gaussian_re_cov_sd) {
    block_term <- which(vapply(mu_re$terms, function(term) {
      length(term$coef_names) >= 3L
    }, logical(1L)))
    if (!all(vapply(sd_mu_targets, function(target) {
      identical(target$identity$target_term, block_term)
    }, logical(1L)))) {
      cli::cli_abort(c(
        "Gaussian per-coefficient SD regression for a correlated block of three or four coefficients can only target that block.",
        "i" = "Remove {.code sd()} formulas that target other random-effect terms, or fit them without the q3 block."
      ))
    }
  }
  sd_sigma_targets <- drm_scalar_sd_mu_targets(
    sd_sigma_entries,
    sigma_re$terms,
    re_sigma,
    family_label = "Gaussian",
    allow_slopes = TRUE,
    target_dpar = "sigma"
  )
  re_mu_sigma <- build_mu_sigma_random_covariance(re_mu, re_sigma)
  re_cov_blocks <- build_labelled_covariance_block_registry(
    re_mu,
    re_sigma,
    re_mu_sigma,
    re_mu_full = re_mu_registry,
    re_mu_full_terms = mu_re$terms
  )
  sd_mu <- build_sd_mu_structure(
    sd_mu_entries,
    sd_mu_targets,
    if (gaussian_re_cov_sd) re_mu_registry else re_mu,
    data_model
  )
  if (gaussian_re_cov_sd) {
    sd_mu <- drm_attach_re_cov_sd_rows(sd_mu, re_cov_blocks, re_mu$n_re)
  }
  sd_sigma <- build_sd_mu_structure(
    sd_sigma_entries,
    sd_sigma_targets,
    re_sigma,
    data_model
  )
  phylo_mu <- build_structured_mu_structure(structured_term, data_model, env)
  if (isTRUE(paired_phylo_temporal_ou)) {
    phylo_mu$paired_temporal_ou <- TRUE
  }
  temporal_mu <- build_temporal_mu_structure(
    mu_temporal$term,
    data_model,
    has_ordinary_intercept = length(mu_re$terms) == 1L,
    paired_phylo_stable = paired_phylo_temporal_ou
  )
  if (!is.null(mesh_spatial_term) &&
      (include_missing_response || include_missing_predictor)) {
    cli::cli_abort(c(
      "The first mesh spatial route does not support missing-data models.",
      "i" = "Use complete rows with {.code missing = miss_control()} for this ML-only mesh slice."
    ))
  }
  mesh_spatial_mu <- build_mesh_spatial_mu_structure(
    mesh_spatial_term, data_model, env
  )
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  if (allow_gaussian_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(
      phylo_mu, sd_phylo, family_label = "Gaussian"
    )
  }

  if (length(y) != nrow(X_sigma)) {
    cli::cli_abort(
      "Internal model-frame mismatch between {.code mu} and {.code sigma}."
    )
  }

  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model and known-variance missingness rules."
    )
  }

  start <- gaussian_ls_start(
    y,
    X_mu,
    X_sigma,
    V_known$diag,
    re_mu,
    re_sigma,
    sd_mu,
    re_mu_sigma,
    sd_phylo,
    re_cov_blocks,
    sd_sigma = sd_sigma,
    observed_y = observed_y
  )
  start <- c(start, gaussian_ls_dummy_start(phylo_mu, y = y[observed_y]))
  if (isTRUE(temporal_mu$has)) {
    temporal_components <- if (length(mu_re$terms) == 1L) 3 else 2
    temporal_var <- stats::var(
      y[observed_y] - as.vector(
        X_mu[observed_y, , drop = FALSE] %*% start$beta_mu
      )
    )
    if (!is.finite(temporal_var) || temporal_var <= 0) {
      temporal_var <- 1
    }
    component_sd <- sqrt(temporal_var / temporal_components)
    if (identical(temporal_mu$structure, "homtoep")) {
      # Kept at their declared dimensions so TMB can apply the fixed map.
      start$u_temporal <- numeric(temporal_mu$n_re)
      start$log_sd_temporal <- 0
    } else {
      start$beta_sigma[[1L]] <- log(component_sd)
      if (length(mu_re$terms) == 1L) {
        start$log_sd_mu[] <- log(component_sd)
      }
      start$u_temporal <- numeric(temporal_mu$n_re)
      start$log_sd_temporal <- log(component_sd)
    }
    start$theta_temporal <- if (identical(temporal_mu$structure, "homtoep")) {
      rep(atanh(0.3), temporal_mu$n_occasions - 1L)
    } else {
      atanh(0.3)
    }
  }
  if (isTRUE(mesh_spatial_mu$has)) {
    start$u_phylo2 <- numeric(mesh_spatial_mu$n_re)
    start$log_sd_phylo2 <- log(mesh_spatial_field_scale_start(
      mesh_spatial_mu, y[observed_y]
    ))
  }
  if (include_missing_predictor) {
    start$beta_mi <- missing_predictor$beta_start
    start$log_sigma_mi <- missing_predictor$log_sigma_start
    start$x_miss <- missing_predictor$x_miss_start
    start$u_mi_group <- missing_predictor$u_group_start
    start$log_sd_mi_group <- missing_predictor$log_sd_group_start
    start$u_mi_struct <- missing_predictor$u_structured_start
    start$log_sd_mi_struct <- missing_predictor$log_sd_structured_start
    if (identical(missing_predictor$family, "ordinal")) {
      start$theta_ord <- missing_predictor$theta_start
    }
    if (identical(missing_predictor$family, "zero_one_beta")) {
      start$beta_zoi <- missing_predictor$zoi_start
      start$beta_coi <- missing_predictor$coi_start
    }
    if (isTRUE(missing_predictor2$enabled)) {
      start$beta_mi2 <- missing_predictor2$beta_start
      start$log_sigma_mi2 <- missing_predictor2$log_sigma_start
      start$x_miss2 <- missing_predictor2$x_miss_start
    }
  }
  predictor_metadata <- c(
    drm_missing_predictor_metadata(
      missing_predictor,
      original_row = which(keep)
    ),
    drm_missing_predictor_metadata(
      missing_predictor2,
      original_row = which(keep),
      latent_name = "x_miss2"
    )
  )
  missing_data <- new_drm_missing_data(
    control = missing,
    original_row = which(keep),
    model_row = seq_along(y),
    observed_y = observed_y,
    response_sentinel = response_sentinel,
    predictors = predictor_metadata,
    version = if (include_missing_predictor) {
      if (identical(missing_predictor$family, "bernoulli")) {
        "MD6a"
      } else if (identical(missing_predictor$family, "ordinal")) {
        "MD6b"
      } else if (identical(missing_predictor$family, "categorical")) {
        "MD6c"
      } else if (identical(missing_predictor$family, "beta")) {
        "MD7a"
      } else if (identical(missing_predictor$family, "poisson")) {
        "MD7b"
      } else if (identical(missing_predictor$family, "nbinom2")) {
        "MD7c"
      } else if (identical(missing_predictor$family, "zero_one_beta")) {
        "MD7d"
      } else if (identical(missing_predictor$family, "truncated_nbinom2")) {
        "MD7e"
      } else if (identical(missing_predictor$family, "beta_binomial")) {
        "MD7f"
      } else if (identical(missing_predictor$family, "lognormal")) {
        "MD8a"
      } else if (identical(missing_predictor$family, "gamma")) {
        "MD8b"
      } else if (identical(missing_predictor$family, "tweedie")) {
        "MD8c"
      } else if (isTRUE(missing_predictor$structured$enabled)) {
        "MD4"
      } else if (isTRUE(missing_predictor$random$enabled)) {
        "MD3b"
      } else {
        "MD3a"
      }
    } else {
      "MD1"
    }
  )

  spec <- list(
    model_type = "gaussian",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = V_known$V,
    V_known_diag = V_known$diag,
    V_known_type = V_known$type,
    has_known_v = !is.null(meta$V),
    X = c(
      list(mu = X_mu, sigma = X_sigma),
      sd_mu$X_list,
      sd_sigma$X_list,
      sd_phylo$X_list
    ),
    terms = c(
      list(
        mu = terms_mu,
        sigma = stats::terms(mf_sigma)
      ),
      sd_mu$terms_list,
      sd_sigma$terms_list,
      sd_phylo$terms_list
    ),
    model_frame = c(
      list(mu = mf_mu, sigma = mf_sigma),
      sd_mu$model_frame_list,
      sd_sigma$model_frame_list,
      sd_phylo$model_frame_list
    ),
    random = list(
      mu = re_mu,
      sigma = re_sigma,
      mu_sigma = re_mu_sigma,
      covariance_blocks = re_cov_blocks
    ),
    aggregation = list(gaussian = gaussian_aggregation),
    random_scale = list(mu = sd_mu, sigma = sd_sigma, phylo = sd_phylo),
    structured = list(
      phylo_mu = phylo_mu,
      mesh_spatial_mu = mesh_spatial_mu,
      temporal_mu = temporal_mu
    ),
    missing_predictor = missing_predictor,
    missing_predictor2 = missing_predictor2,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", sd_mu$dpars, sd_sigma$dpars, sd_phylo$dpars),
    start = start,
    map = {
      map <- gaussian_ls_map(
        re_mu,
        re_sigma,
        sd_mu,
        phylo_mu,
        re_mu_sigma,
        sd_phylo,
        sd_sigma = sd_sigma,
        temporal_mu = temporal_mu
      )
      if (!is.null(sd_mu$re_cov_sd_row0)) {
        qgt2_members <- qgt2_covariance_members(re_cov_blocks)
        modelled <- qgt2_members$source_term_id0 %in%
          (unname(sd_mu$target_coef) - 1L)
        sd_map <- seq_len(nrow(qgt2_members))
        sd_map[modelled] <- NA_integer_
        map$log_sd_re_cov <- factor(sd_map)
      }
      if (
        include_missing_predictor &&
          identical(missing_predictor$family, "ordinal")
      ) {
        map$theta_ord <- NULL
      }
      map
    },
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (re_cov_blocks$n_qgt2_re > 0L) "u_re_cov",
      if (isTRUE(phylo_mu$has)) "u_phylo",
      if (isTRUE(mesh_spatial_mu$has)) "u_phylo2",
      if (isTRUE(temporal_mu$has) && !identical(temporal_mu$structure, "homtoep")) "u_temporal",
      if (
        include_missing_predictor &&
          identical(missing_predictor$family, "gaussian")
      ) {
        "x_miss"
      },
      if (isTRUE(missing_predictor2$enabled)) {
        "x_miss2"
      },
      if (
        include_missing_predictor && isTRUE(missing_predictor$random$enabled)
      ) {
        "u_mi_group"
      },
      if (
        include_missing_predictor &&
          isTRUE(missing_predictor$structured$enabled)
      ) {
        "u_mi_struct"
      }
    ),
    sparse_fixed = list(mu = sparse_mu)
  )
  spec$missing_data <- missing_data
  check_weights_known_covariance(spec)
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- spec$missing_data$counts$likelihood_rows
  spec
}

validate_sparse_fixed_gaussian <- function(
  meta,
  mu_phylo,
  mu_phylo_interaction = list(term = NULL),
  mu_spatial,
  mu_animal,
  mu_relmat,
  mu_re,
  sigma_re,
  sd_mu_entries,
  sd_phylo_entries,
  sigma_entry
) {
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices are not implemented with known sampling covariance yet.",
      "i" = "Refit without {.code meta_V()} or set {.code sparse_fixed = FALSE}."
    ))
  }
  structured_terms <- list(
    mu_phylo$term,
    mu_phylo_interaction$term,
    mu_spatial$term,
    mu_animal$term,
    mu_relmat$term
  )
  if (any(!vapply(structured_terms, is.null, logical(1)))) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices are not implemented with structured random effects yet.",
      "i" = "Fit the phylogenetic, spatial, animal, or relatedness model with dense fixed-effect matrices in this phase."
    ))
  }
  if (length(mu_re$terms) > 0L || length(sigma_re$terms) > 0L) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices are not implemented with ordinary random effects yet.",
      "i" = "Use a fixed-effect Gaussian location model first, or set {.code sparse_fixed = FALSE}."
    ))
  }
  if (length(sd_mu_entries) > 0L || length(sd_phylo_entries) > 0L) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices are not implemented with direct random-effect SD models yet.",
      "i" = "Use the dense path for {.code sd()} and {.code sd_phylo()} models in this phase."
    ))
  }
  if (!is_intercept_one(sigma_entry$rhs)) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices currently require intercept-only {.code sigma}.",
      "i" = "Use {.code sigma = ~ 1} or set {.code sparse_fixed = FALSE}."
    ))
  }
}

validate_sparse_fixed_gaussian_design <- function(X_sigma) {
  if (ncol(X_sigma) != 1L || !identical(colnames(X_sigma), "(Intercept)")) {
    cli::cli_abort(c(
      "Sparse fixed-effect matrices currently require intercept-only {.code sigma}.",
      "i" = "Use {.code sigma = ~ 1} or set {.code sparse_fixed = FALSE}."
    ))
  }
}

drm_build_student_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_animal(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_targets <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_targets) > 0L) {
    cli::cli_abort(c(
      "Student-t random-effect SD formulas currently support only the {.code mu} endpoint.",
      "x" = "Unsupported endpoint{?s}: {.val {unsupported_sd_targets}}."
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  sd_phylo_entries <- entries[is_sd_phylo_dpar]
  if (length(sd_sigma_entries) > 0L) {
    cli::cli_abort(c(
      "Student-t random-effect SD formulas currently support only the {.code mu} endpoint.",
      "i" = "Remove {.code dpar = \"sigma\"}; Student scale-endpoint SD regression is not implemented yet."
    ))
  }
  drm_reject_unimplemented_structured_sd_entries(
    sd_phylo_entries,
    family = "Student-t"
  )

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "nu"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Student-t models only support {.code mu}, {.code sigma}, and {.code nu}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A Student-t model requires exactly one location formula.")
  }
  for (optional in c("sigma", "nu")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "A Student-t model can have at most one {.code {optional}} formula."
      )
    }
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  nu_entry <- if (any(dpars == "nu")) {
    entries[[which(dpars == "nu")]]
  } else {
    default_dpar_entry("nu", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Student-t models currently support one response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn student} models yet.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_spatial <- extract_gaussian_mu_known_term(mu_entry, "spatial")
  mu_entry$rhs <- mu_spatial$rhs
  validate_student_spatial_mu_structured_term(mu_spatial$term)
  nu_phylo <- extract_gaussian_mu_phylo_term(nu_entry, dpar = "nu")
  nu_entry$rhs <- nu_phylo$rhs
  if (!is.null(nu_phylo$term)) {
    nu_phylo$term$dpars <- "nu"
  }
  validate_student_phylo_nu_structured_term(nu_phylo$term)
  if (!is.null(mu_spatial$term) && !is.null(nu_phylo$term)) {
    cli::cli_abort(c(
      "{.fn student} structured effects currently admit only one endpoint-specific route at a time.",
      "x" = "The formula contains both {.code mu} spatial and {.code nu} phylo structured terms.",
      "i" = "Fit the Student location or shape structured recovery slice separately until location-shape recovery evidence exists."
    ))
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_student_mu_random_terms(mu_re$terms)
  if (length(sd_mu_entries) > 0L) {
    if (include_missing_response || !is.null(impute)) {
      cli::cli_abort(
        "Student-t random-effect SD regression currently requires complete responses and no {.arg impute} model."
      )
    }
    if (!is.null(mu_spatial$term) || !is.null(nu_phylo$term)) {
      cli::cli_abort(
        "Student-t SD regression currently supports ordinary location intercepts or independent slopes; remove structured effects."
      )
    }
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_student_sigma_random_terms(sigma_re$terms)
  if (length(sd_mu_entries) > 0L && length(sigma_re$terms) > 0L) {
    cli::cli_abort(
      "Student-t SD regression does not yet allow random effects on {.code sigma}."
    )
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first student-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a student response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L ||
        length(sigma_re$terms) > 0L ||
        !is.null(mu_spatial$term) ||
        !is.null(nu_phylo$term))
  ) {
    cli::cli_abort(c(
      "The first student-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma}/{.code nu} only.",
      "i" = "Remove random or structured terms for the {.fn mi} predictor slice."
    ))
  }

  for (entry in list(mu_entry, sigma_entry, nu_entry)) drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  for (entry in sd_mu_entries) drm_reject_phase1_terms(entry$rhs, entry$dpar)
  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_nu <- drm_entry_formula(nu_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    all.vars(f_nu),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    vapply(
      sd_mu_entries,
      function(entry) parse_sd_lhs(entry$lhs)$group,
      character(1)
    ),
    random_effect_vars(mu_re$terms),
    structured_mu_vars(mu_spatial$term),
    structured_mu_vars(nu_phylo$term),
    impute_vars
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    nu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_nu <- stats::model.frame(
    f_nu,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "Student-t"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "Student-t")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing Student-t response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed Student-t response is required for fitting."
    )
  }
  if (!all(is.finite(y_raw[observed_y]))) {
    cli::cli_abort(
      "Student-t models require finite observed response values."
    )
  }
  response_sentinel <- if (include_missing_response) {
    drm_missing_response_sentinel()
  } else {
    NA_real_
  }
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  X_nu <- stats::model.matrix(stats::terms(mf_nu), mf_nu)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Student-t")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Student-t")
  drm_abort_if_nonfinite_fit_design(X_nu, dpar = "nu", family = "Student-t")

  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  if (!all(c(nrow(X_sigma), nrow(X_nu)) == length(y))) {
    cli::cli_abort("Internal model-frame mismatch in Student-t model.")
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Student-t",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  student_structured_term <- if (!is.null(nu_phylo$term)) {
    nu_phylo$term
  } else {
    mu_spatial$term
  }
  phylo_mu <- build_structured_mu_structure(
    student_structured_term,
    data_model,
    env
  )

  spec <- list(
    model_type = "student",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = list(mu = X_mu, sigma = X_sigma, nu = X_nu, sd_mu = sd_mu$X),
    terms = list(mu = stats::delete.response(stats::terms(mf_mu)), sigma = stats::terms(mf_sigma), nu = stats::terms(mf_nu), sd_mu = sd_mu$terms_list),
    model_frame = list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu, sd_mu = sd_mu$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = empty_sd_phylo_structure()
    ),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", "nu", sd_mu$dpars),
    start = student_ls_start(
      y,
      X_mu,
      X_sigma,
      X_nu,
      re_mu = re_mu,
      phylo_mu = phylo_mu,
      observed_y = observed_y,
      sd_mu = sd_mu
    ),
    map = student_ls_map(re_mu, phylo_mu, sd_mu = sd_mu),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-student-mi"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T2-student"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_skew_normal_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_animal(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) "mu" else target
  }, character(1L))
  unsupported_sd_dpar <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_dpar) > 0L) {
    cli::cli_abort("Beta-binomial SD formulas can target {.code mu} or {.code sigma}.")
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  sd_phylo_entries <- entries[is_sd_phylo_dpar]
  drm_reject_unimplemented_structured_sd_entries(
    sd_phylo_entries,
    family = "Skew-normal"
  )

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "nu"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn skew_normal} models only support {.code mu}, {.code sigma}, and {.code nu}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = "Use canonical residual-shape syntax such as {.code bf(y ~ x, sigma ~ z, nu ~ w)}; aliases such as {.code skew ~ w} or latent {.code skew(id) ~ w} remain planned."
    ))
  }
  mu_responses <- vapply(
    entries[dpars == "mu"],
    function(entry) {
      if (is.na(entry$response)) {
        return(NA_character_)
      }
      entry$response
    },
    character(1L)
  )
  unsupported_skew_response <- mu_responses[
    !is.na(mu_responses) & grepl("^skew\\(", mu_responses)
  ]
  if (length(unsupported_skew_response) > 0L) {
    cli::cli_abort(c(
      "{.fn skew_normal} models use {.code nu} for fixed-effect residual slant.",
      "x" = "Latent skewness syntax such as {.code {unsupported_skew_response[[1L]]} ~ ...} is not implemented.",
      "i" = "Use {.code bf(y ~ x, sigma ~ z, nu ~ w)} for the fixed-effect first slice."
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A {.fn skew_normal} model requires exactly one location formula."
    )
  }
  for (optional in c("sigma", "nu")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "A {.fn skew_normal} model can have at most one {.code {optional}} formula."
      )
    }
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  nu_entry <- if (any(dpars == "nu")) {
    entries[[which(dpars == "nu")]]
  } else {
    default_dpar_entry("nu", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "{.fn skew_normal} models currently support one continuous response."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn skew_normal} models require a single continuous response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} belongs to denominator-aware count or proportion families."
    ))
  }
  if (!is.na(nu_entry$response)) {
    cli::cli_abort(
      "The {.code nu} formula must be one-sided, for example {.code nu ~ w}."
    )
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn skew_normal} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_skew_normal_mu_random_terms(mu_re$terms)
  if (length(sd_mu_entries) > 0L && include_missing_response) {
    cli::cli_abort(
      "Skew-normal random-effect SD regression currently requires complete responses."
    )
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_skew_normal_random_terms(sigma_re$terms, "sigma")
  nu_re <- extract_random_mu_terms(nu_entry$rhs, "nu")
  nu_entry$rhs <- nu_re$rhs
  validate_skew_normal_random_terms(nu_re$terms, "nu")

  for (entry in list(mu_entry, sigma_entry, nu_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  for (entry in sd_mu_entries) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_nu <- drm_entry_formula(nu_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    all.vars(f_nu),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    vapply(sd_mu_entries, function(entry) parse_sd_lhs(entry$lhs)$group,
           character(1)),
    random_effect_vars(mu_re$terms)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response) stats::na.pass else stats::na.omit
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_nu <- stats::model.frame(
    f_nu,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "skew-normal"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "skew-normal")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (length(y_raw) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  if (!is.null(dim(y_raw))) {
    cli::cli_abort(
      "{.fn skew_normal} models require a single continuous response."
    )
  }
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing skew-normal response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed skew-normal response is required for fitting."
    )
  }
  if (!all(is.finite(y_raw[observed_y]))) {
    cli::cli_abort(c(
      "{.fn skew_normal} models require finite continuous response values.",
      "x" = "The response {.val {mu_entry$response}} contains non-finite values after missing-row filtering."
    ))
  }
  response_sentinel <- if (include_missing_response) {
    drm_missing_response_sentinel()
  } else {
    NA_real_
  }
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  X_nu <- stats::model.matrix(stats::terms(mf_nu), mf_nu)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "skew-normal")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "skew-normal")
  drm_abort_if_nonfinite_fit_design(X_nu, dpar = "nu", family = "skew-normal")

  if (!all(c(nrow(X_sigma), nrow(X_nu)) == length(y))) {
    cli::cli_abort("Internal model-frame mismatch in skew-normal model.")
  }

  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Skew-normal",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)

  spec <- list(
    model_type = "skew_normal",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = list(mu = X_mu, sigma = X_sigma, nu = X_nu, sd_mu = sd_mu$X),
    terms = c(list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma),
      nu = stats::terms(mf_nu)
    ), sd_mu$terms_list),
    model_frame = c(list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu),
                    sd_mu$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = empty_sd_phylo_structure()
    ),
    structured = list(phylo_mu = empty_phylo_mu_structure()),
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", "nu", sd_mu$dpars),
    start = skew_normal_ls_start(
      y,
      X_mu,
      X_sigma,
      X_nu,
      re_mu = re_mu,
      observed_y = observed_y,
      sd_mu = sd_mu
    ),
    map = skew_normal_ls_map(re_mu, sd_mu = sd_mu),
    random_names = if (re_mu$n_re > 0L) "u_mu" else NULL
  )
  spec$missing_data <- if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T2-skew-normal"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_lognormal_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_dpar <- startsWith(dpars, "sd(")
  sd_entries <- entries[is_sd_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_dpar <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_dpar) > 0L) {
    cli::cli_abort(c(
      "Lognormal random-effect SD formulas can target {.code mu} or {.code sigma}.",
      "x" = "Unsupported target{?s}: {.val {unsupported_sd_dpar}}."
    ))
  }

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Lognormal models only support {.code mu} and {.code sigma}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A lognormal model requires exactly one location formula.")
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "A lognormal model can have at most one residual {.code sigma} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Lognormal models currently support one positive response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn lognormal} models yet.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  validate_positive_continuous_structured_provider_surface(
    mu_entry,
    family_label = "lognormal"
  )
  validate_positive_continuous_sigma_structured_surface(
    sigma_entry,
    family_label = "lognormal"
  )
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  mu_structured_term <- select_positive_continuous_mu_structured_term(
    list(phylo = mu_phylo$term, relmat = mu_relmat$term),
    family_label = "lognormal"
  )
  validate_positive_continuous_mu_structured_term(
    mu_structured_term,
    family_label = "lognormal"
  )
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_positive_continuous_mu_random_terms(mu_re$terms, "{.fn lognormal}")
  if (include_missing_response) {
    has_ordinary_correlated <- any(vapply(
      mu_re$terms,
      function(term) term$type %in% c("correlated_slope", "correlated_block"),
      logical(1L)
    ))
    if (isTRUE(has_ordinary_correlated)) {
      cli::cli_abort(c(
        "Ordinary lognormal correlated {.code (1 + x | g)} blocks are not implemented with missing-response integration.",
        "i" = "Use complete data, or the independent form {.code (1 | g) + (0 + x | g)}."
      ))
    }
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_positive_continuous_sigma_random_terms(
    sigma_re$terms,
    "{.fn lognormal}",
    mu_terms = mu_re$terms,
    allow_slopes = length(sd_sigma_entries) > 0L
  )
  validate_positive_continuous_structured_combinations(
    mu_structured_term,
    mu_re$terms,
    sigma_re$terms,
    family_label = "lognormal"
  )

  if (length(sd_mu_entries) > 0L && length(sd_sigma_entries) > 0L) {
    cli::cli_abort(
      "Lognormal mu- and sigma-endpoint SD formulas cannot be combined in this first sigma-endpoint slice."
    )
  }
  if (length(sd_mu_entries) > 0L &&
      (include_missing_response || !is.null(mu_structured_term) ||
       length(sigma_re$terms) > 0L)) {
    cli::cli_abort(c(
      "Lognormal ordinary random-effect SD regression currently requires complete data, scalar mu intercept or independent-slope targets, and fixed sigma regression.",
      "i" = "Remove structured effects, sigma random effects and missing-response inclusion for this SD slice."
    ))
  }
  if (length(sd_sigma_entries) > 0L &&
      (include_missing_response || !is.null(mu_structured_term) ||
       length(mu_re$terms) > 0L || length(sigma_re$terms) != 1L ||
       !sigma_re$terms[[1L]]$type %in% c("intercept", "slope") ||
       !is.null(sigma_re$terms[[1L]]$covariance_label))) {
    cli::cli_abort(c(
      "Lognormal sigma-endpoint SD regression currently supports one complete-data independent sigma random intercept or numeric slope and fixed mu regression.",
      "i" = "Use one {.code (1 | group)} or {.code (0 + x | group)} term in {.code sigma}, no random effects in {.code mu}, and a group-constant SD predictor."
    ))
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first lognormal-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a lognormal response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L ||
        length(sigma_re$terms) > 0L ||
        !is.null(mu_structured_term))
  ) {
    cli::cli_abort(c(
      "The first lognormal-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma} only.",
      "i" = "Remove random or structured terms for the {.fn mi} predictor slice."
    ))
  }

  if (length(sd_mu_entries) > 0L && include_missing_predictor) {
    cli::cli_abort("Lognormal ordinary random-effect SD regression requires complete data without {.fn mi}.")
  }
  for (sd_entry in c(sd_mu_entries, sd_sigma_entries)) {
    drm_reject_phase1_terms(sd_entry$rhs, sd_entry$dpar)
  }
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_sigma <- lapply(sd_sigma_entries, drm_entry_formula, response = FALSE)

  for (entry in list(mu_entry, sigma_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms),
    structured_mu_vars(mu_structured_term),
    impute_vars,
    unlist(lapply(c(f_sd_mu, f_sd_sigma), all.vars), use.names = FALSE)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "lognormal"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "Lognormal")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (length(y_raw) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing lognormal response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed lognormal response is required for fitting."
    )
  }
  y_obs <- y_raw[observed_y]
  if (!all(is.finite(y_obs)) || any(y_obs <= 0)) {
    cli::cli_abort(c(
      "Lognormal models require positive finite response values.",
      "x" = "The response {.val {mu_entry$response}} contains zero, negative, or non-finite values after missing-row filtering."
    ))
  }
  response_sentinel <- if (include_missing_response) 1 else NA_real_
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Lognormal")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Lognormal")

  if (nrow(X_sigma) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in lognormal model.")
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "lognormal",
    allow_slopes = TRUE,
    allow_correlated_q2 = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  sd_sigma_targets <- drm_scalar_sd_mu_targets(
    sd_sigma_entries,
    sigma_re$terms,
    re_sigma,
    family_label = "lognormal",
    target_dpar = "sigma",
    allow_slopes = TRUE
  )
  sd_sigma <- build_sd_mu_structure(
    sd_sigma_entries,
    sd_sigma_targets,
    re_sigma,
    data_model
  )
  re_mu_sigma <- build_mu_sigma_random_covariance(re_mu, re_sigma)
  phylo_mu <- build_structured_mu_structure(
    mu_structured_term,
    data_model,
    env
  )

  spec <- list(
    model_type = "lognormal",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = c(list(mu = X_mu, sigma = X_sigma), sd_mu$X_list, sd_sigma$X_list),
    terms = c(list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma)
    ), sd_mu$terms_list, sd_sigma$terms_list),
    model_frame = c(list(mu = mf_mu, sigma = mf_sigma),
                    sd_mu$model_frame_list, sd_sigma$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = re_sigma,
      mu_sigma = re_mu_sigma
    ),
    random_scale = list(mu = sd_mu, sigma = sd_sigma),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", sd_mu$dpars, sd_sigma$dpars),
    start = lognormal_ls_start(
      y,
      X_mu,
      X_sigma,
      re_mu = re_mu,
      re_sigma = re_sigma,
      phylo_mu = phylo_mu,
      sd_mu = sd_mu,
      sd_sigma = sd_sigma,
      observed_y = observed_y
    ),
    map = lognormal_ls_map(
      re_mu, phylo_mu, re_sigma = re_sigma, sd_mu = sd_mu,
      sd_sigma = sd_sigma
    ),
    random_names = {
      rn <- c(
        if (re_mu$n_re > 0L) "u_mu",
        if (re_sigma$n_re > 0L) "u_sigma",
        if (isTRUE(phylo_mu$has)) "u_phylo"
      )
      if (length(rn)) rn else NULL
    }
  )
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-lognormal-mi"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T2-lognormal"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_gamma_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_simple_dpar <- startsWith(dpars, "sd(")
  sd_entries <- entries[is_sd_simple_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_dpar <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_dpar) > 0L) {
    cli::cli_abort(c(
      "Gamma random-effect SD formulas can target {.code mu} or {.code sigma}.",
      "x" = "Unsupported target{?s}: {.val {unsupported_sd_dpar}}."
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_animal(") |
    startsWith(dpars, "sd_spatial(")
  is_sd_dpar <- is_sd_simple_dpar | is_sd_phylo_dpar
  sd_phylo_entries <- entries[is_sd_phylo_dpar]

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Gamma models only support {.code mu} and {.code sigma}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A Gamma model requires exactly one location formula.")
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "A Gamma model can have at most one residual {.code sigma} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Gamma models currently support one positive response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn Gamma} models yet.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  validate_positive_continuous_structured_provider_surface(
    mu_entry,
    family_label = "Gamma"
  )
  validate_positive_continuous_sigma_structured_surface(
    sigma_entry,
    family_label = "Gamma"
  )
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry)
  mu_entry$rhs <- mu_spatial$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  mu_structured_term <- select_positive_continuous_mu_structured_term(
    list(
      phylo = mu_phylo$term,
      relmat = mu_relmat$term,
      animal = mu_animal$term,
      spatial = mu_spatial$term
    ),
    family_label = "Gamma"
  )
  validate_positive_continuous_mu_structured_term(
    mu_structured_term,
    family_label = "Gamma",
    preserve_gamma_relmat_slope = TRUE,
    allow_gamma_animal_slope_only = TRUE,
    allow_gamma_phylo_slope = TRUE,
    allow_gamma_spatial_slope = TRUE
  )
  if (include_missing_response && !is.null(mu_structured_term) &&
      structured_mu_type(mu_structured_term) %in% c("phylo", "spatial") &&
      (structured_term_is_intercept_one_slope(mu_structured_term) ||
        structured_term_is_slope_only(mu_structured_term))) {
    cli::cli_abort("Gamma tree or coordinate-spatial intercept-slope regression requires complete responses.")
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_positive_continuous_mu_random_terms(mu_re$terms, "{.fn Gamma}")
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  # Joint ordinary mu + sigma random intercepts are admitted only when BOTH
  # carry their own SD formula (model_type 5 builds both blocks independently).
  gamma_joint_ordinary_sd <- length(sd_mu_entries) > 0L &&
    length(sd_sigma_entries) > 0L && length(sd_phylo_entries) == 0L &&
    is.null(mu_structured_term) &&
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "intercept") &&
    is.null(mu_re$terms[[1L]]$covariance_label) &&
    length(sigma_re$terms) == 1L &&
    identical(sigma_re$terms[[1L]]$type, "intercept") &&
    is.null(sigma_re$terms[[1L]]$covariance_label)
  validate_positive_continuous_sigma_random_terms(
    sigma_re$terms,
    "{.fn Gamma}",
    mu_terms = if (gamma_joint_ordinary_sd) list() else mu_re$terms,
    allow_slopes = length(sd_sigma_entries) > 0L
  )
  validate_positive_continuous_structured_combinations(
    mu_structured_term,
    mu_re$terms,
    sigma_re$terms,
    family_label = "Gamma",
    preserve_gamma_relmat = TRUE
  )

  if (length(sd_mu_entries) > 0L || length(sd_sigma_entries) > 0L ||
      length(sd_phylo_entries) > 0L) {
    # Ordinary mu-target SD regression and one unlabelled q1 structured
    # intercept (animal, relmat, phylo or coordinate-spatial) with its own SD
    # formula mask missing responses in the C++ likelihood (observed_y guard,
    # model_type 5; the structured prior does not depend on y, so a group with
    # no observed response stays in the field prior). Sigma-target, joint,
    # slope, q2, labelled and ordinary-beside-structured routes still require
    # complete responses.
    gamma_include_structured_q1_sd <- length(sd_phylo_entries) > 0L &&
      length(sd_mu_entries) == 0L && length(sd_sigma_entries) == 0L &&
      !is.null(mu_structured_term) &&
      structured_term_is_intercept_only(mu_structured_term) &&
      is.null(mu_structured_term$covariance_label) &&
      length(mu_re$terms) == 0L && length(sigma_re$terms) == 0L
    # Animal intercept plus one slope (q = 2), one SD formula per coefficient.
    gamma_include_structured_q2_sd <- length(sd_phylo_entries) == 2L &&
      length(sd_mu_entries) == 0L && length(sd_sigma_entries) == 0L &&
      !is.null(mu_structured_term) &&
      identical(structured_mu_type(mu_structured_term), "animal") &&
      length(mu_structured_term$coef_names) == 2L &&
      identical(mu_structured_term$coef_names[[1L]], "(Intercept)") &&
      length(mu_re$terms) == 0L && length(sigma_re$terms) == 0L
    if (include_missing_response &&
        !gamma_include_structured_q1_sd &&
        !gamma_include_structured_q2_sd &&
        (length(sd_sigma_entries) > 0L || length(sd_phylo_entries) > 0L ||
          !is.null(mu_structured_term))) {
      cli::cli_abort(c(
        "Gamma random-effect SD regression currently requires complete responses.",
        "i" = "Remove {.code miss_control(response = \"include\")} for this model; only ordinary {.code mu} intercept or independent-slope SD regression, or one structured intercept with its own SD formula, accepts missing responses."
      ))
    }
    gamma_scalar_terms <- length(mu_re$terms) > 1L &&
      all(vapply(mu_re$terms, function(term) {
        term$type %in% c("intercept", "slope") && length(term$coef_names) == 1L
      }, logical(1L)))
    gamma_mu_groups <- vapply(
      mu_re$terms, function(term) as.character(term$group)[[1L]], character(1L)
    )
    # Two scalar terms on one group (intercept + independent slope), or crossed
    # intercepts on distinct groups. Crossed slopes and longer chains stay closed.
    gamma_same_group_pair <- gamma_scalar_terms &&
      ((length(mu_re$terms) == 2L && length(unique(gamma_mu_groups)) == 1L) ||
        (all(vapply(mu_re$terms, function(term) {
          identical(term$type, "intercept")
        }, logical(1L))) &&
          !anyDuplicated(gamma_mu_groups)))
    # An ordinary SD formula alone beside one unlabelled q1 structured
    # intercept and one ordinary intercept (the structured SD stays a scalar).
    gamma_iid_structured_ordinary_sd <- length(sd_mu_entries) > 0L &&
      length(sd_sigma_entries) == 0L && !is.null(mu_structured_term) &&
      structured_term_is_intercept_only(mu_structured_term) &&
      is.null(mu_structured_term$covariance_label) &&
      length(mu_re$terms) == 1L &&
      identical(mu_re$terms[[1L]]$type, "intercept") &&
      is.null(mu_re$terms[[1L]]$covariance_label)
    if ((!gamma_joint_ordinary_sd &&
          length(sd_mu_entries) > 0L && length(sd_sigma_entries) > 0L) ||
        (!gamma_joint_ordinary_sd && length(sd_mu_entries) > 0L &&
          ((length(mu_re$terms) > 1L && !gamma_same_group_pair) ||
            length(sigma_re$terms) > 0L)) ||
        (!gamma_joint_ordinary_sd && length(sd_sigma_entries) > 0L &&
          (!is.null(mu_structured_term) || length(mu_re$terms) > 0L ||
            length(sigma_re$terms) != 1L ||
            !sigma_re$terms[[1L]]$type %in% c("intercept", "slope") ||
            length(sigma_re$terms[[1L]]$coef_names) != 1L ||
            !is.null(sigma_re$terms[[1L]]$covariance_label))) ||
        (!is.null(mu_structured_term) && length(sd_phylo_entries) == 0L &&
          !gamma_iid_structured_ordinary_sd)) {
      cli::cli_abort(c(
        "Gamma random-effect SD regression currently supports one endpoint at a time: ordinary {.code mu} intercept or independent slope with fixed sigma, structured mu targets, or one ordinary sigma intercept or independent slope with fixed mu.",
        "i" = "For sigma-endpoint SD regression, use one {.code (1 | group)} or {.code (0 + x | group)} term in {.code sigma}, no random or structured terms in {.code mu}, and a group-constant SD predictor."
      ))
    }
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first Gamma-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a Gamma response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L ||
        length(sigma_re$terms) > 0L ||
        !is.null(mu_structured_term))
  ) {
    cli::cli_abort(c(
      "The first Gamma-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma} only.",
      "i" = "Remove random or structured terms for the {.fn mi} predictor slice."
    ))
  }

  for (entry in list(mu_entry, sigma_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  for (sd_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_entry$rhs, sd_entry$dpar)
  }
  for (sd_entry in sd_sigma_entries) {
    drm_reject_phase1_terms(sd_entry$rhs, sd_entry$dpar)
  }
  for (sd_entry in sd_phylo_entries) {
    drm_reject_phase1_terms(sd_entry$rhs, sd_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms),
    unlist(lapply(sd_mu_entries, function(entry) all.vars(entry$rhs)),
           use.names = FALSE),
    unlist(lapply(sd_sigma_entries, function(entry) all.vars(entry$rhs)),
           use.names = FALSE),
    unlist(lapply(sd_phylo_entries, function(entry) all.vars(entry$rhs)),
           use.names = FALSE),
    structured_mu_vars(mu_structured_term),
    impute_vars
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "Gamma"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "Gamma")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (length(y_raw) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing Gamma response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed Gamma response is required for fitting."
    )
  }
  y_obs <- y_raw[observed_y]
  if (!all(is.finite(y_obs)) || any(y_obs <= 0)) {
    cli::cli_abort(c(
      "Gamma models require positive finite response values.",
      "x" = "The response {.val {mu_entry$response}} contains zero, negative, or non-finite values after missing-row filtering."
    ))
  }
  response_sentinel <- if (include_missing_response) 1 else NA_real_
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Gamma")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Gamma")

  if (nrow(X_sigma) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in Gamma model.")
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  phylo_mu <- build_structured_mu_structure(mu_structured_term, data_model, env)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Gamma",
    allow_slopes = TRUE,
    allow_independent_same_group = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  if (
    !is.null(mu_structured_term) &&
      !is.null(mu_structured_term$covariance_label) &&
      length(sd_phylo_entries) == 0L
  ) {
    cli::cli_abort(c(
      "Gamma labelled structured intercept-slope correlation requires predictor-dependent SD formulas.",
      "x" = "Requested labelled structured term: {.code {mu_structured_term$label}} without {.fn sd} formulas.",
      "i" = "Add {.code sd(id, level = \"animal\", dpar = \"mu\", coef = ...)} for the intercept and the slope, or remove the covariance label."
    ))
  }
  allow_gamma_structured_q2_sd <-
    !is.null(mu_structured_term) &&
    structured_mu_type(mu_structured_term) %in% c("animal", "relmat", "phylo", "spatial") &&
    length(mu_structured_term$coef_names) == 2L &&
    identical(mu_structured_term$coef_names[[1L]], "(Intercept)") &&
    length(sd_phylo_entries) > 0L
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    mu_structured_term,
    allow_multiple_coefficients = allow_gamma_structured_q2_sd
  )
  if (allow_gamma_structured_q2_sd) {
    selected_coefficients <- vapply(
      sd_phylo_targets, `[[`, integer(1L), "target_coef"
    )
    if (anyDuplicated(selected_coefficients) ||
        !setequal(selected_coefficients, seq_along(mu_structured_term$coef_names))) {
      cli::cli_abort(c(
        "Gamma {structured_mu_type(mu_structured_term)} intercept-slope SD regression requires one SD formula for each coefficient.",
        "x" = "Select exactly {.val {mu_structured_term$coef_names}} with separate {.code coef} selectors.",
        "i" = "Each latent structured field has its own independent SD regression."
      ))
    }
    if (anyDuplicated(vapply(sd_phylo_entries, `[[`, character(1L), "dpar"))) {
      for (i in seq_along(sd_phylo_entries)) {
        coef_name <- mu_structured_term$coef_names[[
          sd_phylo_targets[[i]]$target_coef
        ]]
        sd_phylo_entries[[i]]$dpar <- format_sd_lhs_dpar(
          paste0("sd_", structured_mu_type(mu_structured_term)),
          sd_phylo_targets[[i]]$group, "mu", coef_name,
          NA_character_
        )
        sd_phylo_targets[[i]]$dpar <- sd_phylo_entries[[i]]$dpar
      }
    }
  }
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  if (allow_gamma_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(phylo_mu, sd_phylo)
  }
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  sd_sigma_targets <- drm_scalar_sd_mu_targets(
    sd_sigma_entries,
    sigma_re$terms,
    re_sigma,
    family_label = "Gamma",
    allow_slopes = TRUE,
    target_dpar = "sigma"
  )
  sd_sigma <- build_sd_mu_structure(
    sd_sigma_entries,
    sd_sigma_targets,
    re_sigma,
    data_model
  )
  re_mu_sigma <- build_mu_sigma_random_covariance(re_mu, re_sigma)
  spec <- list(
    model_type = "gamma",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = c(list(mu = X_mu, sigma = X_sigma), sd_mu$X_list,
          sd_phylo$X_list, sd_sigma$X_list),
    terms = c(list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma)
    ), sd_mu$terms_list, sd_phylo$terms_list, sd_sigma$terms_list),
    model_frame = c(
      list(mu = mf_mu, sigma = mf_sigma),
      sd_mu$model_frame_list,
      sd_phylo$model_frame_list,
      sd_sigma$model_frame_list
    ),
    random = list(
      mu = re_mu,
      sigma = re_sigma,
      mu_sigma = re_mu_sigma
    ),
    random_scale = list(mu = sd_mu, phylo = sd_phylo, sigma = sd_sigma),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", sd_mu$dpars, sd_phylo$dpars, sd_sigma$dpars),
    start = gamma_ls_start(
      y,
      X_mu,
      X_sigma,
      re_mu = re_mu,
      re_sigma = re_sigma,
      phylo_mu = phylo_mu,
      sd_mu = sd_mu,
      sd_phylo = sd_phylo,
      sd_sigma = sd_sigma,
      observed_y = observed_y
    ),
    map = gamma_ls_map(
      re_mu, phylo_mu, re_sigma = re_sigma, sd_mu = sd_mu,
      sd_phylo = sd_phylo, sd_sigma = sd_sigma
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-gamma-mi"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T2-gamma"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_tweedie_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar
  sd_mu_entries <- entries[is_sd_mu_dpar]
  sd_phylo_entries <- entries[is_sd_phylo_dpar]

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "nu"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn tweedie} models only support {.code mu}, {.code sigma}, and intercept-only {.code nu}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A {.fn tweedie} model requires exactly one location formula."
    )
  }
  for (optional in c("sigma", "nu")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "A {.fn tweedie} model can have at most one {.code {optional}} formula."
      )
    }
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  nu_entry <- if (any(dpars == "nu")) {
    entries[[which(dpars == "nu")]]
  } else {
    default_dpar_entry("nu", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "{.fn tweedie} models currently support one non-negative response."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn tweedie} models require a single non-negative response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} belongs to denominator-aware count or proportion families."
    ))
  }
  if (!is.na(nu_entry$response)) {
    cli::cli_abort(
      "The {.code nu} formula must be one-sided, for example {.code nu ~ 1}."
    )
  }

  validate_positive_continuous_structured_provider_surface(
    mu_entry,
    family_label = "Tweedie"
  )
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  mu_structured_term <- select_positive_continuous_mu_structured_term(
    list(phylo = mu_phylo$term, relmat = mu_relmat$term),
    family_label = "Tweedie"
  )
  validate_positive_continuous_mu_structured_term(
    mu_structured_term,
    family_label = "Tweedie"
  )

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn tweedie} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_tweedie_mu_random_terms(mu_re$terms)
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_tweedie_random_terms(sigma_re$terms, "sigma")
  nu_re <- extract_random_mu_terms(nu_entry$rhs, "nu")
  nu_entry$rhs <- nu_re$rhs
  validate_tweedie_random_terms(nu_re$terms, "nu")

  if (length(sd_mu_entries) + length(sd_phylo_entries) > 0L) {
    if (include_missing_response) {
      cli::cli_abort(
        "Tweedie random-effect SD regression currently requires complete responses."
      )
    }
    if (length(mu_re$terms) > 1L || length(sigma_re$terms) > 0L ||
        length(nu_re$terms) > 0L) {
      cli::cli_abort(c(
        "Tweedie random-effect SD regression currently supports one ordinary {.code mu} intercept or one independent numeric slope with fixed-effect {.code sigma} and {.code nu}.",
        "i" = "Remove additional random-effect terms before fitting this route."
      ))
    }
    if (length(sd_phylo_entries) > 0L && length(mu_re$terms) > 0L) {
      cli::cli_abort(
        "Tweedie structured random-effect SD regression currently requires the structured effect to be the only random effect on {.code mu}."
      )
    }
  }

  for (entry in list(mu_entry, sigma_entry, nu_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  for (sd_entry in c(sd_mu_entries, sd_phylo_entries)) {
    drm_reject_phase1_terms(sd_entry$rhs, sd_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_nu <- drm_entry_formula(nu_entry, response = FALSE)

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    all.vars(f_nu),
    random_effect_vars(mu_re$terms),
    structured_mu_vars(mu_structured_term),
    unlist(lapply(c(sd_mu_entries, sd_phylo_entries), function(entry) all.vars(entry$rhs)),
           use.names = FALSE)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response) stats::na.pass else stats::na.omit
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_nu <- stats::model.frame(
    f_nu,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "Tweedie"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  drm_reject_factor_response(y_raw, mu_entry$response, "Tweedie")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (length(y_raw) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  if (!is.null(dim(y_raw))) {
    cli::cli_abort(
      "{.fn tweedie} models require a single non-negative response."
    )
  }
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing Tweedie response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed Tweedie response is required for fitting."
    )
  }
  y_obs <- y_raw[observed_y]
  if (!all(is.finite(y_obs)) || any(y_obs < 0)) {
    cli::cli_abort(c(
      "{.fn tweedie} models require non-negative finite response values.",
      "x" = "The response {.val {mu_entry$response}} contains negative or non-finite values after missing-row filtering."
    ))
  }
  response_sentinel <- if (include_missing_response) 0 else NA_real_
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  X_nu <- stats::model.matrix(stats::terms(mf_nu), mf_nu)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Tweedie")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Tweedie")
  drm_abort_if_nonfinite_fit_design(X_nu, dpar = "nu", family = "Tweedie")

  if (!all(c(nrow(X_sigma), nrow(X_nu)) == length(y))) {
    cli::cli_abort("Internal model-frame mismatch in Tweedie model.")
  }
  if (
    ncol(X_nu) != 1L ||
      !identical(colnames(X_nu), "(Intercept)")
  ) {
    cli::cli_abort(c(
      "{.fn tweedie} currently supports only intercept-only {.code nu ~ 1}.",
      "i" = "Predictor-dependent Tweedie power models are deferred until fixed-effect {.code mu}, {.code sigma}, and constant {.code nu} recovery is stable."
    ))
  }

  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  phylo_mu <- build_structured_mu_structure(mu_structured_term, data_model, env)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Tweedie",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    mu_structured_term
  )
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )

  spec <- list(
    model_type = "tweedie",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = c(
      list(mu = X_mu, sigma = X_sigma, nu = X_nu),
      sd_mu$X_list,
      sd_phylo$X_list
    ),
    terms = c(list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma),
      nu = stats::terms(mf_nu)
    ), sd_mu$terms_list, sd_phylo$terms_list),
    model_frame = c(list(mu = mf_mu, sigma = mf_sigma, nu = mf_nu),
                    sd_mu$model_frame_list, sd_phylo$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = sd_phylo
    ),
    structured = list(phylo_mu = phylo_mu),
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", "nu", sd_mu$dpars, sd_phylo$dpars),
    start = tweedie_ls_start(
      y,
      X_mu,
      X_sigma,
      X_nu,
      re_mu = re_mu,
      sd_mu = sd_mu,
      phylo_mu = phylo_mu,
      sd_phylo = sd_phylo,
      observed_y = observed_y
    ),
    map = tweedie_ls_map(
      re_mu,
      sd_mu = sd_mu,
      phylo_mu = phylo_mu,
      sd_phylo = sd_phylo
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  spec$missing_data <- if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T3-tweedie"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_beta_ls_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_animal(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_spatial(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_targets <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_targets) > 0L) {
    cli::cli_abort(c(
      "Beta random-effect SD formulas can target {.code mu} or {.code sigma}.",
      "x" = "Unsupported target{?s}: {.val {unsupported_sd_targets}}."
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  if (length(sd_sigma_entries) > 0L) {
    cli::cli_abort(
      "Ordinary {.code sigma} random-effect SD regression is not implemented for {.fn beta}."
    )
  }

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma"))
  reject_planned_bounded_inflation(
    entries = entries,
    unsupported = unsupported,
    family_label = "beta_family()"
  )
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Beta models only support {.code mu} and {.code sigma}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A beta model requires exactly one location formula.")
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "A beta model can have at most one scale {.code sigma} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  sd_phylo_entries <- if (any(is_sd_phylo_dpar)) {
    entries[is_sd_phylo_dpar]
  } else {
    list()
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Beta models currently support one strict proportion response."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "Beta models currently require a single strict proportion response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} is planned for {.fn beta_binomial}, not {.fn beta}."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn beta} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  validate_beta_phylo_mu_structured_term(mu_phylo$term)
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  validate_beta_animal_mu_structured_term(mu_animal$term)
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  if (!is.null(mu_relmat$term) &&
      (!is.null(mu_relmat$term$covariance_label) ||
       !(structured_term_is_intercept_only(mu_relmat$term) ||
         structured_term_is_intercept_one_slope(mu_relmat$term)))) {
    cli::cli_abort(c(
      "Beta relmat mu effects require an unlabelled intercept-only or intercept-plus-one-slope term.",
      "i" = "Use {.code relmat(1 | id, K = K)} or {.code relmat(1 + x | id, K = K)} (or {.code Q = Q}); slope-only, multiple-slope and labelled relmat terms remain outside this route."
    ))
  }
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry)
  mu_entry$rhs <- mu_spatial$rhs
  if (!is.null(mu_spatial$term) &&
      (!identical(mu_spatial$term$structure, "coords") ||
       !is.null(mu_spatial$term$covariance_label) ||
       !(structured_term_is_intercept_only(mu_spatial$term) ||
         structured_term_is_intercept_one_slope(mu_spatial$term)))) {
    cli::cli_abort(c(
      "Beta coordinate-spatial mu effects require an unlabelled intercept-only or intercept-plus-one-slope term.",
      "i" = "Use {.code spatial(1 | id, coords = coords)} or {.code spatial(1 + x | id, coords = coords)}; slope-only, multiple slopes, labels and meshes remain outside this route."
    ))
  }
  sigma_animal <- extract_gaussian_mu_known_term(
    sigma_entry,
    "animal",
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_animal$rhs
  if (!is.null(sigma_animal$term)) {
    sigma_animal$term$dpars <- "sigma"
  }
  validate_beta_animal_sigma_structured_term(sigma_animal$term)
  if (sum(!is.null(mu_phylo$term), !is.null(mu_animal$term),
          !is.null(mu_relmat$term), !is.null(mu_spatial$term)) > 1L) {
    cli::cli_abort(c(
      "A {.fn beta} model can use only one structured {.code mu} provider in this route.",
      "x" = "The formula contains more than one of {.fn phylo}, {.fn animal}, {.fn relmat} and {.fn spatial}.",
      "i" = "Use one supported unlabelled structured term in {.code mu}; simultaneous structured providers remain deferred."
    ))
  }
  beta_mu_structured_term <- if (!is.null(mu_phylo$term)) {
    mu_phylo$term
  } else if (!is.null(mu_animal$term)) {
    mu_animal$term
  } else if (!is.null(mu_relmat$term)) {
    mu_relmat$term
  } else {
    mu_spatial$term
  }
  if (!is.null(beta_mu_structured_term) && !is.null(sigma_animal$term)) {
    cli::cli_abort(c(
      "{.fn beta} structured effects currently support one endpoint at a time.",
      "x" = "The formula contains a structured {.code mu} term and {.fn animal} in {.code sigma}.",
      "i" = "Keep {.code sigma} fixed-effect-only when {.code mu} contains a structured term; q2/q4 beta location-scale blocks remain deferred."
    ))
  }
  beta_structured_term <- if (!is.null(sigma_animal$term)) {
    sigma_animal$term
  } else {
    beta_mu_structured_term
  }
  beta_phylo_q2 <- !is.null(mu_phylo$term) &&
    structured_term_is_intercept_one_slope(mu_phylo$term)
  allow_beta_structured_q2_sd <- length(sd_phylo_entries) > 0L &&
    !is.null(beta_mu_structured_term) &&
    structured_mu_type(beta_mu_structured_term) %in% c("animal", "relmat", "phylo", "spatial") &&
    structured_term_is_intercept_one_slope(beta_mu_structured_term)
  if (allow_beta_structured_q2_sd &&
      !identical(structured_mu_type(beta_mu_structured_term), "phylo") &&
      !(beta_mu_structured_term$structure %in%
        c("A", "Ainv", "pedigree", "K", "Q", "coords"))) {
    cli::cli_abort(c(
      "Beta structured intercept-slope SD regression requires A, Ainv, pedigree, K, Q or coordinate input.",
      "i" = "Use {.code animal(1 + x | id, A = A)}, {.code Ainv = Ainv}, {.code pedigree = pedigree}, {.code relmat(1 + x | id, K = K)} / {.code Q = Q}, or {.code spatial(1 + x | id, coords = coords)}."
    ))
  }
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    beta_structured_term,
    allow_multiple_coefficients = allow_beta_structured_q2_sd
  )
  if (allow_beta_structured_q2_sd) {
    selected_coefficients <- vapply(
      sd_phylo_targets, `[[`, integer(1L), "target_coef"
    )
    if (anyDuplicated(selected_coefficients) ||
        !setequal(selected_coefficients, seq_along(beta_mu_structured_term$coef_names))) {
      cli::cli_abort(c(
        "Beta {structured_mu_type(beta_mu_structured_term)} intercept-slope SD regression requires one SD formula for each coefficient.",
        "x" = "Select exactly {.val {beta_mu_structured_term$coef_names}} with separate {.code coef} selectors."
      ))
    }
    if (anyDuplicated(vapply(sd_phylo_entries, `[[`, character(1L), "dpar"))) {
      for (i in seq_along(sd_phylo_entries)) {
        coef_name <- beta_mu_structured_term$coef_names[[
          sd_phylo_targets[[i]]$target_coef
        ]]
        sd_phylo_entries[[i]]$dpar <- format_sd_lhs_dpar(
          paste0("sd_", structured_mu_type(beta_mu_structured_term)),
          sd_phylo_targets[[i]]$group, "mu", coef_name,
          NA_character_
        )
        sd_phylo_targets[[i]]$dpar <- sd_phylo_entries[[i]]$dpar
      }
    }
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_beta_mu_random_terms(mu_re$terms)
  if (!is.null(beta_mu_structured_term) && length(mu_re$terms) > 0L) {
    cli::cli_abort(c(
      "A {.fn beta} {.fn {structured_mu_type(beta_mu_structured_term)}} {.code mu} effect cannot yet be combined with an ordinary {.code mu} random effect.",
      "i" = "Use either the structured term or an ordinary {.code (1 | id)} term for this q1 prerequisite, not both."
    ))
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_beta_sigma_random_terms(sigma_re$terms)
  if ((allow_beta_structured_q2_sd || beta_phylo_q2 ||
       !is.null(mu_relmat$term) || !is.null(mu_spatial$term)) &&
      (length(mu_re$terms) > 0L || length(sigma_re$terms) > 0L)) {
    cli::cli_abort(c(
      "Beta structured intercept-slope regression requires fixed sigma regression and no other random effects.",
      "i" = "Keep one unlabelled animal, relmat, phylo or spatial intercept-plus-slope term in mu; SD regression needs two matching group-level formulas."
    ))
  }

  if (length(c(sd_mu_entries, sd_sigma_entries)) > 0L) {
    if (length(mu_re$terms) == 0L) {
      cli::cli_abort(c(
        "No ordinary random-effect term matches the Beta {.code sd()} formula.",
        "i" = "Add a matching ordinary {.code (1 | group)} term to {.code mu}; structured effects require their own selector."
      ))
    }
    if (include_missing_response) {
      cli::cli_abort(
        "Beta ordinary random-effect SD regression currently requires complete responses."
      )
    }
    if (length(sd_phylo_entries) > 0L) {
      cli::cli_abort(c(
        "Beta ordinary and phylogenetic direct-SD models cannot yet be combined.",
        "i" = "Fit one {.code sd()} target type at a time; the separate phylogenetic scale route remains supported."
      ))
    }
    if (length(mu_re$terms) > 1L || length(sigma_re$terms) > 0L ||
        !is.null(beta_mu_structured_term)) {
      cli::cli_abort(c(
        "Beta ordinary random-effect SD regression currently supports one ordinary {.code mu} intercept or independent slope with fixed-effect {.code sigma}.",
        "i" = "Remove additional random or structured terms before fitting this route."
      ))
    }
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first beta-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a beta response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if ((!is.null(mu_relmat$term) || !is.null(mu_spatial$term) || beta_phylo_q2) &&
      (include_missing_response || include_missing_predictor)) {
    cli::cli_abort("Beta structured intercept-slope regression requires complete responses and predictors.")
  }
  if (
    length(sd_phylo_entries) > 0L &&
      (include_missing_response || include_missing_predictor)
  ) {
    cli::cli_abort(c(
      "Beta structured random-effect SD regression is not implemented with missing-data routes.",
      "i" = "Use complete responses and predictors for {.code sd(species, level = \"phylogenetic\") ~ ...}; missing-response and {.fn mi} combinations remain deferred."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L ||
        length(sigma_re$terms) > 0L ||
        !is.null(beta_mu_structured_term) ||
        !is.null(sigma_animal$term))
  ) {
    cli::cli_abort(c(
      "The first beta-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma} only.",
      "i" = "Remove random or structured terms for the {.fn mi} predictor slice."
    ))
  }

  for (entry in c(list(mu_entry, sigma_entry), sd_mu_entries,
                   sd_phylo_entries)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  sd_phylo_vars <- unique(unlist(lapply(
    sd_phylo_entries,
    function(entry) all.vars(drm_entry_formula(entry, response = FALSE))
  )))

  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }
  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    random_effect_vars(mu_re$terms),
    structured_mu_vars(beta_mu_structured_term),
    structured_mu_vars(sigma_animal$term),
    unlist(lapply(sd_mu_entries, function(entry) all.vars(entry$rhs)),
           use.names = FALSE),
    sd_phylo_vars,
    impute_vars
  ))
  # response = "include": keep missing-response rows, so exclude the response
  # from the complete-case rule (predictors are still required complete).
  # predictor = "model": keep missing-predictor rows (exclude the mi() variable;
  # impute covariates stay required-complete).
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "beta"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y <- stats::model.response(mf_mu)
  drm_reject_factor_response(y, mu_entry$response, "Beta")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (!is.null(dim(y))) {
    cli::cli_abort(c(
      "Beta models currently require a single strict proportion response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} is planned for {.fn beta_binomial}, not {.fn beta}."
    ))
  }
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing beta response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed beta response is required for fitting."
    )
  }
  y_obs <- y[observed_y]
  if (!all(is.finite(y_obs)) || any(y_obs <= 0) || any(y_obs >= 1)) {
    cli::cli_abort(c(
      "Beta models require response values strictly between 0 and 1.",
      "x" = "The response {.val {mu_entry$response}} contains boundary, out-of-range, or non-finite values after missing-row filtering."
    ))
  }
  if (include_missing_response && !all(observed_y)) {
    # Masked rows keep complete predictors but contribute no likelihood; the
    # placeholder 0 sits OUTSIDE (0,1) so any guard leak fails loud (log(0)).
    # The C++ observed_y guard drops the density, so it is never taped.
    y[!observed_y] <- 0
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Beta")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Beta")

  if (nrow(X_sigma) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in beta model.")
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Beta",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(
    sd_mu_entries,
    sd_mu_targets,
    re_mu,
    data_model
  )
  phylo_mu <- build_structured_mu_structure(
    beta_structured_term,
    data_model,
    env
  )
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  if (allow_beta_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(
      phylo_mu, sd_phylo, family_label = "Beta"
    )
  }

  spec <- list(
    model_type = "beta",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = c(
      list(mu = X_mu, sigma = X_sigma),
      sd_mu$X_list,
      sd_phylo$X_list
    ),
    terms = c(
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        sigma = stats::terms(mf_sigma)
      ),
      sd_mu$terms_list,
      sd_phylo$terms_list
    ),
    model_frame = c(
      list(mu = mf_mu, sigma = mf_sigma),
      sd_mu$model_frame_list,
      sd_phylo$model_frame_list
    ),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = sd_phylo
    ),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", sd_mu$dpars, sd_phylo$dpars),
    start = if (include_missing_response) {
      beta_ls_start(
        y,
        X_mu,
        X_sigma,
        re_mu = re_mu,
        phylo_mu = phylo_mu,
        sd_mu = sd_mu,
        sd_phylo = sd_phylo,
        observed_y = observed_y
      )
    } else {
      beta_ls_start(
        y,
        X_mu,
        X_sigma,
        re_mu = re_mu,
        phylo_mu = phylo_mu,
        sd_mu = sd_mu,
        sd_phylo = sd_phylo
      )
    },
    map = beta_ls_map(re_mu, phylo_mu, sd_phylo, sd_mu = sd_mu),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-beta-mi"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = 0
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_zero_one_beta_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_animal_dpar <- startsWith(dpars, "sd_animal(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_animal_dpar
  sd_mu_entries <- entries[is_sd_mu_dpar]
  sd_phylo_entries <- entries[is_sd_animal_dpar]
  drm_reject_unimplemented_structured_sd_entries(
    sd_phylo_entries,
    family = "Zero-one beta"
  )

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "zoi", "coi"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Zero-one beta models only support {.code mu}, {.code sigma}, {.code zoi}, and {.code coi}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A zero-one beta model requires exactly one location formula."
    )
  }
  for (optional in c("sigma", "zoi", "coi")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "A zero-one beta model can have at most one {.code {optional}} formula."
      )
    }
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  zoi_entry <- if (any(dpars == "zoi")) {
    entries[[which(dpars == "zoi")]]
  } else {
    default_dpar_entry("zoi", quote(1))
  }
  coi_entry <- if (any(dpars == "coi")) {
    entries[[which(dpars == "coi")]]
  } else {
    default_dpar_entry("coi", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Zero-one beta models currently support one bounded proportion response."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "Zero-one beta models require a single continuous bounded response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} belongs to {.fn beta_binomial}, not {.fn zero_one_beta}."
    ))
  }

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_zero_one_beta_mu_random_terms(mu_re$terms)
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  zoi_re <- extract_random_mu_terms(zoi_entry$rhs, "zoi")
  zoi_entry$rhs <- zoi_re$rhs
  coi_re <- extract_random_mu_terms(coi_entry$rhs, "coi")
  coi_entry$rhs <- coi_re$rhs
  validate_zero_one_beta_sigma_random_terms(
    sigma_re$terms,
    mu_terms = mu_re$terms,
    zoi_terms = zoi_re$terms,
    coi_terms = coi_re$terms
  )
  validate_zero_one_beta_zoi_random_terms(
    zoi_re$terms,
    mu_terms = mu_re$terms,
    sigma_terms = sigma_re$terms,
    coi_terms = coi_re$terms
  )
  validate_zero_one_beta_coi_random_terms(
    coi_re$terms,
    mu_terms = mu_re$terms,
    sigma_terms = sigma_re$terms,
    zoi_terms = zoi_re$terms
  )
  if (include_missing_response && length(zoi_re$terms) > 0L) {
    cli::cli_abort(c(
      "The zero-one-beta zoi q1 random-effect gate does not support missing responses.",
      "i" = "Use complete observed responses with either {.code zoi ~ 1 + (1 | id)} or the same-raw-symbol slope form {.code zoi ~ x + (0 + x | id)}."
    ))
  }
  if (include_missing_response && length(coi_re$terms) > 0L) {
    cli::cli_abort(c(
      "The zero-one-beta coi q1 random-effect gate does not support missing responses.",
      "i" = "Use complete observed responses with {.code coi ~ 1 + (1 | id)} or the same-raw-symbol slope form {.code coi ~ x + (0 + x | id)}."
    ))
  }
  if (length(sigma_re$terms) > 0L) {
    validate_zero_one_beta_sigma_q1_fixed_rhs(
      sigma_entry$rhs,
      zoi_entry$rhs,
      coi_entry$rhs,
      sigma_terms = sigma_re$terms
    )
  }
  if (length(zoi_re$terms) > 0L) {
    validate_zero_one_beta_zoi_q1_fixed_rhs(
      sigma_entry$rhs,
      zoi_entry$rhs,
      coi_entry$rhs,
      zoi_terms = zoi_re$terms
    )
  }
  if (length(coi_re$terms) > 0L) {
    validate_zero_one_beta_coi_q1_fixed_rhs(
      sigma_entry$rhs,
      zoi_entry$rhs,
      coi_entry$rhs,
      coi_terms = coi_re$terms
    )
  }
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  validate_zero_one_beta_mu_phylo_term(mu_phylo$term)
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  validate_zero_one_beta_mu_animal_term(mu_animal$term)
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  validate_zero_one_beta_mu_relmat_term(mu_relmat$term)
  mu_spatial <- extract_gaussian_mu_known_term(mu_entry, "spatial")
  mu_entry$rhs <- mu_spatial$rhs
  validate_zero_one_beta_mu_spatial_term(mu_spatial$term)
  mu_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(mu_entry)
  mu_entry$rhs <- mu_phylo_interaction$rhs
  validate_zero_one_beta_mu_phylo_interaction_term(mu_phylo_interaction$term)
  if (sum(!vapply(list(mu_phylo$term, mu_animal$term, mu_relmat$term, mu_spatial$term, mu_phylo_interaction$term), is.null, logical(1L))) > 1L) {
    cli::cli_abort("A zero-one-beta model can use only one structured mu provider in this q1 gate.")
  }
  mu_structured <- if (!is.null(mu_phylo$term)) mu_phylo$term else if (!is.null(mu_animal$term)) mu_animal$term else if (!is.null(mu_relmat$term)) mu_relmat$term else if (!is.null(mu_spatial$term)) mu_spatial$term else mu_phylo_interaction$term
  sigma_phylo <- extract_gaussian_mu_phylo_term(sigma_entry, dpar = "sigma")
  sigma_entry$rhs <- sigma_phylo$rhs
  sigma_animal <- extract_gaussian_mu_known_term(sigma_entry, "animal", dpar = "sigma")
  sigma_entry$rhs <- sigma_animal$rhs
  sigma_relmat <- extract_gaussian_mu_known_term(sigma_entry, "relmat", dpar = "sigma")
  sigma_entry$rhs <- sigma_relmat$rhs
  sigma_spatial <- extract_gaussian_mu_spatial_term(sigma_entry, dpar = "sigma")
  sigma_entry$rhs <- sigma_spatial$rhs
  sigma_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(sigma_entry, dpar = "sigma")
  sigma_entry$rhs <- sigma_phylo_interaction$rhs
  if (!is.null(sigma_phylo$term)) {
    validate_zero_one_beta_sigma_phylo_term(sigma_phylo$term)
    sigma_phylo$term$dpars <- "sigma"
  }
  if (!is.null(sigma_animal$term)) {
    validate_zero_one_beta_sigma_animal_term(sigma_animal$term)
    sigma_animal$term$dpars <- "sigma"
  }
  if (!is.null(sigma_relmat$term)) {
    validate_zero_one_beta_sigma_relmat_term(sigma_relmat$term)
    sigma_relmat$term$dpars <- "sigma"
  }
  if (!is.null(sigma_spatial$term)) {
    validate_zero_one_beta_sigma_spatial_term(sigma_spatial$term)
    sigma_spatial$term$dpars <- "sigma"
  }
  if (!is.null(sigma_phylo_interaction$term)) {
    validate_zero_one_beta_sigma_phylo_interaction_term(sigma_phylo_interaction$term)
    sigma_phylo_interaction$term$dpars <- "sigma"
  }
  if (sum(!vapply(list(sigma_phylo$term, sigma_animal$term, sigma_relmat$term, sigma_spatial$term, sigma_phylo_interaction$term), is.null, logical(1L))) > 1L) {
    cli::cli_abort("A zero-one-beta sigma formula can use only one structured provider in this q1 gate.")
  }
  sigma_structured <- if (!is.null(sigma_phylo$term)) sigma_phylo$term else if (!is.null(sigma_animal$term)) sigma_animal$term else if (!is.null(sigma_relmat$term)) sigma_relmat$term else if (!is.null(sigma_spatial$term)) sigma_spatial$term else sigma_phylo_interaction$term
  if (!is.null(mu_structured) && !is.null(sigma_structured)) {
    cli::cli_abort("A zero-one-beta q1 structured sigma effect cannot be combined with a structured mu effect in this gate.")
  }
  if (!is.null(mu_structured) && length(mu_re$terms) > 0L) {
    cli::cli_abort("A zero-one-beta structured mu effect cannot be combined with an ordinary mu random effect in this q1 gate.")
  }
  if (!is.null(mu_structured) && length(sigma_re$terms) > 0L) {
    cli::cli_abort("A zero-one-beta sigma random intercept cannot be combined with a structured mu effect in this q1 gate.")
  }
  if (!is.null(mu_structured) && length(zoi_re$terms) > 0L) {
    cli::cli_abort("A zero-one-beta zoi random intercept cannot be combined with a structured mu effect in this q1 gate.")
  }
  if (!is.null(mu_structured) && length(coi_re$terms) > 0L) {
    cli::cli_abort("A zero-one-beta coi random effect cannot be combined with a structured mu effect in this q1 gate.")
  }

  zoi_phylo <- extract_gaussian_mu_phylo_term(zoi_entry, dpar = "zoi")
  zoi_entry$rhs <- zoi_phylo$rhs
  zoi_animal <- extract_gaussian_mu_known_term(zoi_entry, "animal", dpar = "zoi")
  zoi_entry$rhs <- zoi_animal$rhs
  zoi_relmat <- extract_gaussian_mu_known_term(zoi_entry, "relmat", dpar = "zoi")
  zoi_entry$rhs <- zoi_relmat$rhs
  zoi_spatial <- extract_gaussian_mu_spatial_term(zoi_entry, dpar = "zoi")
  zoi_entry$rhs <- zoi_spatial$rhs
  zoi_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(zoi_entry, dpar = "zoi")
  zoi_entry$rhs <- zoi_phylo_interaction$rhs
  if (!is.null(zoi_phylo$term)) {
    validate_zero_one_beta_atom_phylo_term(zoi_phylo$term, "zoi")
    zoi_phylo$term$dpars <- "zoi"
  }
  if (!is.null(zoi_animal$term)) {
    validate_zero_one_beta_atom_animal_term(zoi_animal$term, "zoi")
    zoi_animal$term$dpars <- "zoi"
  }
  if (!is.null(zoi_relmat$term)) {
    validate_zero_one_beta_atom_relmat_term(zoi_relmat$term, "zoi")
    zoi_relmat$term$dpars <- "zoi"
  }
  if (!is.null(zoi_spatial$term)) {
    validate_zero_one_beta_atom_spatial_term(zoi_spatial$term, "zoi")
    zoi_spatial$term$dpars <- "zoi"
  }
  if (!is.null(zoi_phylo_interaction$term)) {
    validate_zero_one_beta_atom_phylo_interaction_term(zoi_phylo_interaction$term, "zoi")
    zoi_phylo_interaction$term$dpars <- "zoi"
  }
  if (sum(!vapply(list(zoi_phylo$term, zoi_animal$term, zoi_relmat$term, zoi_spatial$term, zoi_phylo_interaction$term), is.null, logical(1L))) > 1L) {
    cli::cli_abort("A zero-one-beta zoi formula can use only one structured provider in this q1 gate.")
  }
  zoi_structured <- if (!is.null(zoi_phylo$term)) zoi_phylo$term else if (!is.null(zoi_animal$term)) zoi_animal$term else if (!is.null(zoi_relmat$term)) zoi_relmat$term else if (!is.null(zoi_spatial$term)) zoi_spatial$term else zoi_phylo_interaction$term

  coi_phylo <- extract_gaussian_mu_phylo_term(coi_entry, dpar = "coi")
  coi_entry$rhs <- coi_phylo$rhs
  coi_animal <- extract_gaussian_mu_known_term(coi_entry, "animal", dpar = "coi")
  coi_entry$rhs <- coi_animal$rhs
  coi_relmat <- extract_gaussian_mu_known_term(coi_entry, "relmat", dpar = "coi")
  coi_entry$rhs <- coi_relmat$rhs
  coi_spatial <- extract_gaussian_mu_spatial_term(coi_entry, dpar = "coi")
  coi_entry$rhs <- coi_spatial$rhs
  coi_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(coi_entry, dpar = "coi")
  coi_entry$rhs <- coi_phylo_interaction$rhs
  if (!is.null(coi_phylo$term)) {
    validate_zero_one_beta_atom_phylo_term(coi_phylo$term, "coi")
    coi_phylo$term$dpars <- "coi"
  }
  if (!is.null(coi_animal$term)) {
    validate_zero_one_beta_atom_animal_term(coi_animal$term, "coi")
    coi_animal$term$dpars <- "coi"
  }
  if (!is.null(coi_relmat$term)) {
    validate_zero_one_beta_atom_relmat_term(coi_relmat$term, "coi")
    coi_relmat$term$dpars <- "coi"
  }
  if (!is.null(coi_spatial$term)) {
    validate_zero_one_beta_atom_spatial_term(coi_spatial$term, "coi")
    coi_spatial$term$dpars <- "coi"
  }
  if (!is.null(coi_phylo_interaction$term)) {
    validate_zero_one_beta_atom_phylo_interaction_term(coi_phylo_interaction$term, "coi")
    coi_phylo_interaction$term$dpars <- "coi"
  }
  if (sum(!vapply(list(coi_phylo$term, coi_animal$term, coi_relmat$term, coi_spatial$term, coi_phylo_interaction$term), is.null, logical(1L))) > 1L) {
    cli::cli_abort("A zero-one-beta coi formula can use only one structured provider in this q1 gate.")
  }
  coi_structured <- if (!is.null(coi_phylo$term)) coi_phylo$term else if (!is.null(coi_animal$term)) coi_animal$term else if (!is.null(coi_relmat$term)) coi_relmat$term else if (!is.null(coi_spatial$term)) coi_spatial$term else coi_phylo_interaction$term

  if (include_missing_response && !is.null(zoi_structured)) {
    cli::cli_abort(c(
      "The zero-one-beta zoi q1 structured-effect gate does not support missing responses.",
      "i" = "Use complete observed responses with a structured zoi provider such as {.fn phylo}, {.fn animal}, {.fn relmat}, or {.fn phylo_interaction}."
    ))
  }
  if (include_missing_response && !is.null(coi_structured)) {
    cli::cli_abort(c(
      "The zero-one-beta coi q1 structured-effect gate does not support missing responses.",
      "i" = "Use complete observed responses with a structured coi provider such as {.fn phylo}, {.fn animal}, {.fn relmat}, or {.fn phylo_interaction}."
    ))
  }

  structured_endpoints <- list(
    mu = mu_structured,
    sigma = sigma_structured,
    zoi = zoi_structured,
    coi = coi_structured
  )
  n_structured_endpoints <- sum(
    !vapply(structured_endpoints, is.null, logical(1L))
  )
  if (length(sd_mu_entries) > 0L) {
    if (include_missing_response) {
      cli::cli_abort(
        "Zero-one beta random-effect SD regression currently requires complete responses."
      )
    }
    if (
      length(sd_mu_entries) != 1L ||
        length(mu_re$terms) != 1L ||
        !(mu_re$terms[[1L]]$type %in% c("intercept", "slope"))
    ) {
      cli::cli_abort(c(
        "Zero-one beta random-effect SD regression requires one ordinary {.code mu} intercept or independent slope.",
        "i" = "Remove additional random-effect terms and select the coefficient with {.code sd(group, coef = \"name\") ~ predictors}."
      ))
    }
    if (
      any(c(length(sigma_re$terms), length(zoi_re$terms),
            length(coi_re$terms)) > 0L) ||
        n_structured_endpoints > 0L
    ) {
      cli::cli_abort(c(
        "Zero-one beta SD regression currently supports a {.code mu} random intercept without other random effects.",
        "i" = "Remove random effects from {.code sigma}, {.code zoi}, and {.code coi}, and remove structured effects for this slice."
      ))
    }
  }
  if (n_structured_endpoints > 1L) {
    active <- names(structured_endpoints)[
      !vapply(structured_endpoints, is.null, logical(1L))
    ]
    cli::cli_abort(c(
      "A zero-one-beta model can use a structured effect on exactly one of {.code mu}, {.code sigma}, {.code zoi}, or {.code coi} in this q1 gate.",
      "x" = "Structured effects were found on {.val {active}} and cannot be combined."
    ))
  }
  any_ordinary_re <- any(c(
    length(mu_re$terms), length(sigma_re$terms),
    length(zoi_re$terms), length(coi_re$terms)
  ) > 0L)
  if (!is.null(zoi_structured) && any_ordinary_re) {
    cli::cli_abort("A zero-one-beta q1 structured zoi effect cannot be combined with ordinary random effects in this gate.")
  }
  if (!is.null(coi_structured) && any_ordinary_re) {
    cli::cli_abort("A zero-one-beta q1 structured coi effect cannot be combined with ordinary random effects in this gate.")
  }

  for (entry in list(mu_entry, sigma_entry, zoi_entry, coi_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  for (entry in sd_mu_entries) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_zoi <- drm_entry_formula(zoi_entry, response = FALSE)
  f_coi <- drm_entry_formula(coi_entry, response = FALSE)

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    all.vars(f_zoi),
    all.vars(f_coi),
    unlist(lapply(sd_mu_entries, all.vars), use.names = FALSE),
    vapply(
      sd_mu_entries,
      function(entry) parse_sd_lhs(entry$lhs)$group,
      character(1L)
    ),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms),
    random_effect_vars(zoi_re$terms),
    random_effect_vars(coi_re$terms),
    structured_mu_vars(mu_structured),
    structured_mu_vars(zoi_structured),
    structured_mu_vars(coi_structured)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    list(
      mu_phylo$term,
      sigma_phylo$term,
      zoi_phylo$term,
      coi_phylo$term
    ),
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response) stats::na.pass else stats::na.omit
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_zoi <- stats::model.frame(
    f_zoi,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_coi <- stats::model.frame(
    f_coi,
    data = data_model,
    na.action = stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, zoi = mf_zoi, coi = mf_coi),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "zero-one-inflated beta"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing zero-one beta response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed zero-one beta response is required for fitting."
    )
  }
  y_obs <- prepare_zero_one_beta_response(
    y_raw[observed_y],
    response = mu_entry$response
  )
  response_sentinel <- if (include_missing_response) 0 else NA_real_
  y <- as.numeric(y_raw)
  if (include_missing_response) {
    y[!observed_y] <- response_sentinel
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  X_zoi <- stats::model.matrix(stats::terms(mf_zoi), mf_zoi)
  X_coi <- stats::model.matrix(stats::terms(mf_coi), mf_coi)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Zero-one beta")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "Zero-one beta")
  drm_abort_if_nonfinite_fit_design(X_zoi, dpar = "zoi", family = "Zero-one beta")
  drm_abort_if_nonfinite_fit_design(X_coi, dpar = "coi", family = "Zero-one beta")

  if (any(c(nrow(X_sigma), nrow(X_zoi), nrow(X_coi)) != length(y))) {
    cli::cli_abort("Internal model-frame mismatch in zero-one beta model.")
  }

  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Zero-one beta",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  re_zoi <- build_random_zoi_structure(zoi_re$terms, data_model)
  re_coi <- build_random_coi_structure(coi_re$terms, data_model)
  if (!is.null(sigma_structured) && any(c(re_mu$n_re, re_sigma$n_re, re_zoi$n_re, re_coi$n_re) > 0L)) {
    cli::cli_abort("A zero-one-beta q1 structured sigma effect cannot be combined with ordinary random effects in this gate.")
  }
  structured_term <- if (!is.null(mu_structured)) {
    mu_structured
  } else if (!is.null(sigma_structured)) {
    sigma_structured
  } else if (!is.null(zoi_structured)) {
    zoi_structured
  } else {
    coi_structured
  }
  phylo_mu <- build_structured_mu_structure(structured_term, data_model, env)

  spec <- list(
    model_type = "zero_one_beta",
    offset = list(mu = offset_mu),
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = list(mu = X_mu, sigma = X_sigma, zoi = X_zoi, coi = X_coi),
    terms = list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma),
      zoi = stats::terms(mf_zoi),
      coi = stats::terms(mf_coi)
    ),
    model_frame = list(
      mu = mf_mu,
      sigma = mf_sigma,
      zoi = mf_zoi,
      coi = mf_coi
    ),
    random = list(
      mu = re_mu,
      sigma = re_sigma,
      zoi = re_zoi,
      coi = re_coi,
      mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re)
    ),
    random_scale = list(mu = sd_mu),
    structured = list(phylo_mu = phylo_mu),
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", "zoi", "coi", sd_mu$dpars),
    start = zero_one_beta_start(
      y,
      X_mu,
      X_sigma,
      X_zoi,
      X_coi,
      re_mu = re_mu,
      re_sigma = re_sigma,
      re_zoi = re_zoi,
      re_coi = re_coi,
      phylo_mu = phylo_mu,
      sd_mu = sd_mu,
      observed_y = observed_y
    ),
    map = zero_one_beta_map(
      re_mu,
      phylo_mu,
      re_sigma = re_sigma,
      re_zoi = re_zoi,
      re_coi = re_coi,
      sd_mu = sd_mu
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (re_zoi$n_re > 0L) "u_zoi",
      if (re_coi$n_re > 0L) "u_coi",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  spec$missing_data <- if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T3-zero-one-beta"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_beta_binomial_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_structured_dpar <- startsWith(dpars, "sd_animal(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_structured_dpar
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) "mu" else target
  }, character(1L))
  unsupported_sd_dpar <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_dpar) > 0L) {
    cli::cli_abort("Beta-binomial SD formulas can target {.code mu} or {.code sigma}.")
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  sd_phylo_entries <- entries[is_sd_structured_dpar]

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma"))
  reject_planned_bounded_inflation(
    entries = entries,
    unsupported = unsupported,
    family_label = "beta_binomial()"
  )
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Beta-binomial models only support {.code mu} and {.code sigma}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A beta-binomial model requires exactly one location formula."
    )
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "A beta-binomial model can have at most one overdispersion {.code sigma} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a denominator-aware response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn beta_binomial} models currently support one two-column count response.",
      "x" = "{.fn mvbind} shorthand is only available for two-response Gaussian models."
    ))
  }
  if (!is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn beta_binomial} models require two-column count syntax on the left-hand side.",
      "i" = "Use {.code bf(cbind(successes, failures) ~ predictors, sigma ~ predictors)}."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn beta_binomial} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  validate_beta_animal_mu_structured_term(mu_animal$term)
  beta_binomial_mu_structured_term <- mu_animal$term
  if (!is.null(beta_binomial_mu_structured_term) && length(sd_mu_entries) > 0L) {
    cli::cli_abort(c(
      "Beta-binomial animal effects use a structured SD target.",
      "x" = "An ordinary {.code sd()} formula cannot target {.fn animal}.",
      "i" = "Use {.code sd(id, level = \"animal\")} with the matching animal term."
    ))
  }
  if (length(sd_phylo_entries) > 0L && is.null(beta_binomial_mu_structured_term)) {
    cli::cli_abort(
      "No animal {.code mu} random-effect term matches the structured SD formula."
    )
  }
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    beta_binomial_mu_structured_term
  )

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_beta_binomial_mu_random_terms(mu_re$terms)
  if (!is.null(beta_binomial_mu_structured_term) && length(mu_re$terms) > 0L) {
    cli::cli_abort(
      "Beta-binomial animal effects cannot yet be combined with ordinary {.code mu} random effects."
    )
  }
  if (length(sd_mu_entries) > 0L) {
    if (include_missing_response || !is.null(impute)) {
      cli::cli_abort(
        "Beta-binomial random-effect SD regression currently requires complete responses and no {.arg impute} model."
      )
    }
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_beta_binomial_sigma_random_terms(sigma_re$terms)
  if (length(sigma_re$terms) > 0L &&
      (include_missing_response || !is.null(impute))) {
    cli::cli_abort(
      "Beta-binomial sigma random effects currently require complete responses and no imputation model."
    )
  }
  if (length(sigma_re$terms) > 0L &&
      (length(mu_re$terms) > 0L ||
       !is.null(beta_binomial_mu_structured_term))) {
    cli::cli_abort(
      "Beta-binomial sigma random effects currently require fixed mu and no structured mu effect."
    )
  }
  if (length(sd_sigma_entries) > 0L &&
      length(sigma_re$terms) != 1L) {
    cli::cli_abort(
      "Beta-binomial sigma SD regression requires one matching sigma random coefficient."
    )
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first beta-binomial-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a beta-binomial response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L || length(sigma_re$terms) > 0L ||
       !is.null(beta_binomial_mu_structured_term))
  ) {
    cli::cli_abort(c(
      "The first beta-binomial-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma} only.",
      "i" = "Remove random or structured terms for the {.fn mi} predictor slice."
    ))
  }

  for (entry in list(mu_entry, sigma_entry)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar, allow_offset = identical(entry$dpar, "mu"))
  }
  for (entry in c(sd_mu_entries, sd_sigma_entries, sd_phylo_entries)) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_sigma <- lapply(sd_sigma_entries, drm_entry_formula, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }

  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_sigma, all.vars), use.names = FALSE),
    vapply(sd_mu_entries, function(entry) parse_sd_lhs(entry$lhs)$group,
           character(1)),
    vapply(sd_sigma_entries, function(entry) parse_sd_lhs(entry$lhs)$group,
           character(1)),
    structured_mu_vars(beta_binomial_mu_structured_term),
    unlist(lapply(sd_phylo_entries, function(entry) all.vars(entry$rhs)),
           use.names = FALSE),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms),
    impute_vars
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_sd_sigma <- lapply(f_sd_sigma, stats::model.frame,
                        data = data_model, na.action = stats::na.omit)
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, sd_sigma = mf_sd_sigma),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "beta-binomial"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  response_raw <- stats::model.response(mf_mu)
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  if (is.null(dim(response_raw)) || ncol(response_raw) != 2L) {
    cli::cli_abort(
      "{.fn beta_binomial} requires a two-column count response."
    )
  }
  observed_y <- stats::complete.cases(response_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a partial beta-binomial response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one complete observed beta-binomial response row is required for fitting."
    )
  }
  response_obs <- prepare_betabinomial_response(
    response_raw[observed_y, , drop = FALSE],
    response = mu_entry$response
  )
  response_sentinel <- c(successes = 0, failures = 1, trials = 1)
  response <- list(
    successes = rep(response_sentinel[["successes"]], nrow(response_raw)),
    failures = rep(response_sentinel[["failures"]], nrow(response_raw)),
    trials = rep(response_sentinel[["trials"]], nrow(response_raw)),
    success_name = response_obs$success_name,
    failure_name = response_obs$failure_name
  )
  response$successes[observed_y] <- response_obs$successes
  response$failures[observed_y] <- response_obs$failures
  response$trials[observed_y] <- response_obs$trials

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "beta-binomial")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "beta-binomial")
  if (nrow(X_sigma) != length(response$successes)) {
    cli::cli_abort("Internal model-frame mismatch in beta-binomial model.")
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "Beta-binomial",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  sd_sigma_targets <- drm_scalar_sd_mu_targets(
    sd_sigma_entries, sigma_re$terms, re_sigma,
    family_label = "Beta-binomial", allow_slopes = TRUE,
    target_dpar = "sigma"
  )
  sd_sigma <- build_sd_mu_structure(
    sd_sigma_entries, sd_sigma_targets, re_sigma, data_model
  )
  phylo_mu <- build_structured_mu_structure(
    beta_binomial_mu_structured_term, data_model, env
  )
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries, sd_phylo_targets, phylo_mu, data_model
  )

  spec <- list(
    model_type = "beta_binomial",
    offset = list(mu = offset_mu),
    y = as.numeric(response$successes),
    trials = as.numeric(response$trials),
    failures = as.numeric(response$failures),
    weights = weights_model,
    V_known = rep(0, length(response$successes)),
    V_known_diag = rep(0, length(response$successes)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = c(
      list(mu = X_mu, sigma = X_sigma, sd_mu = sd_mu$X,
           sd_sigma = sd_sigma$X),
      sd_phylo$X_list
    ),
    terms = list(
      mu = stats::delete.response(stats::terms(mf_mu)),
      sigma = stats::terms(mf_sigma),
      sd_mu = sd_mu$terms_list,
      sd_sigma = sd_sigma$terms_list,
      sd_phylo = sd_phylo$terms_list
    ),
    model_frame = list(mu = mf_mu, sigma = mf_sigma,
                       sd_mu = sd_mu$model_frame_list,
                       sd_sigma = mf_sd_sigma,
                       sd_phylo = sd_phylo$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = re_sigma
    ),
    random_scale = list(mu = sd_mu, sigma = sd_sigma, phylo = sd_phylo),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    denominator = c(
      response[c("success_name", "failure_name", "trials")],
      list(encoding = "cbind(successes, failures)")
    ),
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", "sigma", sd_mu$dpars, sd_sigma$dpars, sd_phylo$dpars),
    start = beta_binomial_start(
      response$successes,
      response$failures,
      X_mu,
      X_sigma,
      re_mu = re_mu,
      re_sigma = re_sigma,
      observed_y = observed_y,
      sd_mu = sd_mu,
      sd_sigma = sd_sigma,
      phylo_mu = phylo_mu,
      sd_phylo = sd_phylo
    ),
    map = beta_binomial_map(
      re_mu, re_sigma = re_sigma, sd_mu = sd_mu, sd_sigma = sd_sigma,
      phylo_mu = phylo_mu, sd_phylo = sd_phylo
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-beta-binomial-mi"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T4-beta-binomial"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_binomial_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control(),
  link = "logit"
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_animal(") |
    startsWith(dpars, "sd_spatial(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar

  unsupported <- setdiff(dpars[!is_sd_dpar], "mu")
  reject_planned_bounded_inflation(
    entries = entries,
    unsupported = unsupported,
    family_label = "binomial()"
  )
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "Binomial models currently support only the {.code mu} event-probability formula.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = "Use {.fn beta_binomial} for overdispersed success counts with a fitted {.code sigma} parameter."
    ))
  }
  sd_mu_entries <- entries[is_sd_mu_dpar]
  sd_phylo_entries <- entries[is_sd_phylo_dpar]
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A binomial model requires exactly one location formula.")
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a binomial response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Binomial models currently support one response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for binomial models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_binomial_mu_random_terms(mu_re$terms)
  has_unlabelled_q2 <-
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "correlated_slope") &&
    is.null(mu_re$terms[[1L]]$covariance_label)
  has_unlabelled_correlated <-
    length(mu_re$terms) == 1L &&
    mu_re$terms[[1L]]$type %in% c("correlated_slope", "correlated_block") &&
    length(mu_re$terms[[1L]]$coef_names) >= 2L &&
    is.null(mu_re$terms[[1L]]$covariance_label)
  if (length(sd_mu_entries) > 0L && (has_unlabelled_q2 || has_unlabelled_correlated) &&
      include_missing_response) {
    cli::cli_abort(
      "Binomial correlated random-effect SD regression currently requires complete responses."
    )
  }
  # The ordinary member registry needs the built latent index. Parse only
  # grouping names here for row filtering; resolve the target after building it.
  sd_mu_groups <- vapply(sd_mu_entries, function(entry) {
    parse_sd_lhs(entry$lhs)$group
  }, character(1L))
  # Binomial structured location effects use the shared Q-based covariance
  # route. The provider gate admits one unlabelled q1 phylo(), animal(),
  # relmat(), or coordinate-spatial field, plus tested phylo+spatial,
  # phylo+relmat, animal+relmat, and animal+spatial q1 intercept pairs.
  # Existing single-field slope routes remain separate. Each predictor-
  # dependent scale uses matching group rows and preserves its provider's
  # kernel.
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry, allow_mesh = TRUE)
  mu_entry$rhs <- mu_spatial$rhs
  mu_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(
    mu_entry, allow_slope = TRUE
  )
  mu_entry$rhs <- mu_phylo_interaction$rhs
  structured_terms <- Filter(Negate(is.null), list(
    phylo = mu_phylo$term, animal = mu_animal$term,
    relmat = mu_relmat$term, spatial = mu_spatial$term,
    phylo_interaction = mu_phylo_interaction$term
  ))
  binomial_active_structured_types <- names(structured_terms)
  binomial_supported_pair_sets <- list(
    c("phylo", "spatial"),
    c("phylo", "relmat"),
    c("phylo", "animal"),
    c("animal", "relmat"),
    c("animal", "spatial")
  )
  binomial_pair_is_supported <- length(binomial_active_structured_types) == 2L &&
    any(vapply(
      binomial_supported_pair_sets,
      function(types) setequal(binomial_active_structured_types, types),
      logical(1L)
    ))
  binomial_structured_pair <- if (binomial_pair_is_supported) {
    select_count_mu_structured_pair(
      structured_terms,
      allow_pair_types = binomial_active_structured_types
    )
  } else {
    NULL
  }
  if (length(structured_terms) > 1L && is.null(binomial_structured_pair)) {
    cli::cli_abort(c(
      "This Binomial route admits one structured provider or one of its supported q1 provider pairs.",
      "x" = "The formula contains multiple structured providers.",
      "i" = "The fitted pairs are phylogenetic plus spatial, phylogenetic plus relatedness, phylogenetic plus animal, animal plus relatedness, and animal plus spatial intercepts."
    ))
  }
  binomial_structured_term <- if (!is.null(binomial_structured_pair)) {
    binomial_structured_pair$primary
  } else if (length(structured_terms) > 0L) {
    structured_terms[[1L]]
  } else NULL
  binomial_structured_term2 <- if (!is.null(binomial_structured_pair)) {
    binomial_structured_pair$secondary
  } else NULL
  binomial_mesh_spatial <- !is.null(binomial_structured_term) &&
    identical(structured_mu_type(binomial_structured_term), "spatial") &&
    identical(binomial_structured_term$structure, "mesh")
  if (!is.null(binomial_structured_pair) && (
    length(mu_re$terms) > 0L || length(sd_mu_entries) > 0L ||
      length(sd_phylo_entries) != 2L || include_missing_response ||
      binomial_mesh_spatial
  )) {
    cli::cli_abort(c(
      "The first Binomial structured-provider pair requires two matching SD formulas.",
      "x" = "It does not combine with ordinary random effects, mesh fields, or missing responses yet."
    ))
  }
  if (binomial_mesh_spatial && (
    !(structured_term_is_intercept_only(binomial_structured_term) ||
      structured_term_is_slope_only(binomial_structured_term)) ||
      length(mu_re$terms) > 0L || length(sd_mu_entries) > 0L ||
      length(sd_phylo_entries) != 1L || include_missing_response
  )) {
    cli::cli_abort(c(
      "The first Binomial mesh route requires one spatial intercept or one spatial slope and one matching spatial SD formula.",
      "x" = "It does not yet support additional random effects, multiple SD targets, or missing responses."
    ))
  }
  allow_binomial_phylo_interaction <-
    identical(structured_mu_type(binomial_structured_term), "phylo_interaction") &&
    structured_term_is_intercept_only(binomial_structured_term) &&
    length(mu_re$terms) == 0L &&
    length(sd_mu_entries) == 0L &&
    !include_missing_response
  allow_binomial_phylo_interaction_slope <-
    identical(structured_mu_type(binomial_structured_term), "phylo_interaction") &&
    length(binomial_structured_term$coef_names) == 1L &&
    !identical(binomial_structured_term$coef_names, "(Intercept)") &&
    length(sd_phylo_entries) == 1L &&
    identical(parse_sd_lhs(sd_phylo_entries[[1L]]$lhs)$level,
              "phylogenetic_interaction") &&
    length(sd_mu_entries) == 0L &&
    length(mu_re$terms) == 0L &&
    !include_missing_response
  allow_binomial_phylo_slope <-
    identical(structured_mu_type(binomial_structured_term), "phylo") &&
    length(binomial_structured_term$coef_names) == 1L &&
    !identical(binomial_structured_term$coef_names, "(Intercept)") &&
    length(sd_phylo_entries) == 1L &&
    startsWith(sd_phylo_entries[[1L]]$dpar, "sd_phylo(") &&
    length(sd_mu_entries) == 0L &&
    length(mu_re$terms) == 0L &&
    !include_missing_response
  allow_binomial_relmat_slope <-
    identical(structured_mu_type(binomial_structured_term), "relmat") &&
    length(binomial_structured_term$coef_names) == 1L &&
    !identical(binomial_structured_term$coef_names, "(Intercept)") &&
    length(sd_phylo_entries) == 1L &&
    startsWith(sd_phylo_entries[[1L]]$dpar, "sd_relmat(") &&
    length(sd_mu_entries) == 0L &&
    length(mu_re$terms) == 0L &&
    !include_missing_response
  allow_binomial_relmat_q2_base <-
    identical(link, "logit") &&
    identical(structured_mu_type(binomial_structured_term), "relmat") &&
    binomial_structured_term$structure %in% c("K", "Q") &&
    structured_term_is_intercept_one_slope(binomial_structured_term) &&
    is.null(binomial_structured_term$covariance_label) &&
    length(mu_re$terms) == 0L &&
    length(sd_mu_entries) == 0L &&
    is.null(binomial_structured_term2) &&
    !include_missing_response
  allow_binomial_phylo_q2_base <-
    identical(link, "logit") &&
    identical(structured_mu_type(binomial_structured_term), "phylo") &&
    structured_term_is_intercept_one_slope(binomial_structured_term) &&
    (is.null(binomial_structured_term$covariance_label) ||
       drm_binomial_labelled_q2_ok(binomial_structured_term, sd_phylo_entries, link)) &&
    length(mu_re$terms) == 0L &&
    length(sd_mu_entries) == 0L &&
    is.null(binomial_structured_term2) &&
    !include_missing_response
  allow_binomial_spatial_q2_base <-
    identical(link, "logit") &&
    identical(structured_mu_type(binomial_structured_term), "spatial") &&
    identical(binomial_structured_term$structure, "coords") &&
    structured_term_is_intercept_one_slope(binomial_structured_term) &&
    is.null(binomial_structured_term$covariance_label) &&
    length(mu_re$terms) == 0L &&
    length(sd_mu_entries) == 0L &&
    is.null(binomial_structured_term2) &&
    !include_missing_response
  allow_binomial_relmat_q2_sd <-
    (allow_binomial_relmat_q2_base || allow_binomial_phylo_q2_base ||
       allow_binomial_spatial_q2_base) && length(sd_phylo_entries) > 0L
  allow_binomial_animal_q2_base <-
    identical(structured_mu_type(binomial_structured_term), "animal") &&
    binomial_structured_term$structure %in% c("A", "Ainv", "pedigree") &&
    structured_term_is_intercept_one_slope(binomial_structured_term) &&
    (is.null(binomial_structured_term$covariance_label) ||
       drm_binomial_labelled_q2_ok(binomial_structured_term, sd_phylo_entries, link)) &&
    length(mu_re$terms) == 0L &&
    length(sd_mu_entries) == 0L &&
    is.null(binomial_structured_term2) &&
    !include_missing_response
  allow_binomial_animal_q2_sd <-
    allow_binomial_animal_q2_base && length(sd_phylo_entries) == 2L &&
    all(vapply(sd_phylo_entries, function(entry) {
      startsWith(entry$dpar, "sd_animal(")
    }, logical(1L)))
  allow_binomial_structured_q2_sd <-
    allow_binomial_relmat_q2_sd || allow_binomial_animal_q2_sd
  allow_binomial_spatial_slope <-
    identical(structured_mu_type(binomial_structured_term), "spatial") &&
    length(binomial_structured_term$coef_names) == 1L &&
    !identical(binomial_structured_term$coef_names, "(Intercept)") &&
    length(sd_phylo_entries) == 1L &&
    startsWith(sd_phylo_entries[[1L]]$dpar, "sd_spatial(") &&
    length(sd_mu_entries) == 0L &&
    length(mu_re$terms) == 0L &&
    !include_missing_response
  allow_phylo_with_ordinary <-
    identical(structured_mu_type(binomial_structured_term), "phylo") &&
    structured_term_is_intercept_only(binomial_structured_term)
  allow_binomial_relmat_iid <-
    identical(structured_mu_type(binomial_structured_term), "relmat") &&
    structured_term_is_intercept_only(binomial_structured_term) &&
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "intercept") &&
    length(sd_mu_entries) <= 1L &&
    length(sd_phylo_entries) <= 1L &&
    (length(sd_phylo_entries) == 0L ||
      startsWith(sd_phylo_entries[[1L]]$dpar, "sd_relmat(")) &&
    !include_missing_response
  allow_animal_iid <-
    identical(structured_mu_type(binomial_structured_term), "animal") &&
    length(binomial_structured_term$coef_names) == 1L &&
    (structured_term_is_intercept_only(binomial_structured_term) ||
       length(sd_mu_entries) == 1L) &&
    is.null(binomial_structured_term$covariance_label) &&
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "intercept") &&
    is.null(mu_re$terms[[1L]]$covariance_label) &&
    length(sd_mu_entries) <= 1L &&
    (length(sd_phylo_entries) == 0L || (
      length(sd_phylo_entries) == 1L &&
        startsWith(sd_phylo_entries[[1L]]$dpar, "sd_animal(")
    )) &&
    !include_missing_response
  allow_binomial_animal_slope <-
    identical(structured_mu_type(binomial_structured_term), "animal") &&
    (length(sd_phylo_entries) == 0L || (
      length(sd_phylo_entries) == 1L &&
        startsWith(sd_phylo_entries[[1L]]$dpar, "sd_animal(")
    )) &&
    length(sd_mu_entries) == 0L &&
    !include_missing_response
  validate_binomial_structured_mu_term(
    binomial_structured_term,
    mu_re$terms,
    allow_ordinary = allow_phylo_with_ordinary,
    allow_relmat_iid = allow_binomial_relmat_iid,
    allow_animal_iid = allow_animal_iid,
    allow_animal_slope = allow_binomial_animal_slope || allow_animal_iid,
    allow_phylo_slope = allow_binomial_phylo_slope,
    allow_relmat_slope = allow_binomial_relmat_slope,
    allow_relmat_q2_base = allow_binomial_relmat_q2_base,
    allow_phylo_q2_base = allow_binomial_phylo_q2_base,
    allow_spatial_q2_base = allow_binomial_spatial_q2_base,
    allow_animal_q2_base = allow_binomial_animal_q2_sd,
    allow_labelled_q2 = drm_binomial_labelled_q2_ok(
      binomial_structured_term, sd_phylo_entries, link
    ),
    allow_spatial_slope = allow_binomial_spatial_slope,
    allow_phylo_interaction = allow_binomial_phylo_interaction,
    allow_phylo_interaction_slope = allow_binomial_phylo_interaction_slope
  )
  sd_level_for_term <- function(term) {
    if (is.null(term)) return(NA_character_)
    switch(
      structured_mu_type(term),
      phylo = "phylogenetic",
      phylo_interaction = "phylogenetic_interaction",
      structured_mu_type(term)
    )
  }
  sd_entry_levels <- vapply(sd_phylo_entries, function(entry) {
    parse_sd_lhs(entry$lhs)$level
  }, character(1L))
  primary_level <- sd_level_for_term(binomial_structured_term)
  secondary_level <- sd_level_for_term(binomial_structured_term2)
  sd_primary_entries <- sd_phylo_entries[sd_entry_levels == primary_level]
  sd_secondary_entries <- sd_phylo_entries[
    !is.na(secondary_level) & sd_entry_levels == secondary_level
  ]
  if (length(sd_primary_entries) + length(sd_secondary_entries) !=
      length(sd_phylo_entries)) {
    cli::cli_abort(c(
      "Each Binomial structured SD formula must match one location provider.",
      "x" = "Available providers are {.val {unique(na.omit(c(primary_level, secondary_level)))}}."
    ))
  }
  if (!is.null(binomial_structured_pair) && (
    length(sd_primary_entries) != 1L || length(sd_secondary_entries) != 1L ||
      length(sd_mu_entries) > 0L || length(mu_re$terms) > 0L ||
      include_missing_response
  )) {
    cli::cli_abort(c(
      "The first Binomial structured-provider pair requires one SD formula per provider.",
      "x" = "It does not combine with ordinary random effects or missing responses yet."
    ))
  }
  sd_primary_targets <- parse_sd_phylo_entries(
    sd_primary_entries, binomial_structured_term,
    allow_multiple_coefficients = allow_binomial_structured_q2_sd
  )
  if (allow_binomial_structured_q2_sd) {
    selected <- vapply(sd_primary_targets, `[[`, integer(1L), "target_coef")
    if (length(selected) != 2L || anyDuplicated(selected) ||
        !setequal(selected, 1:2)) {
      cli::cli_abort(c(
        "Binomial structured intercept-slope SD regression requires one SD formula for each coefficient.",
        "i" = "Select exactly (Intercept) and the numeric slope with separate coef selectors."
      ))
    }
    for (i in seq_along(sd_primary_entries)) {
      sd_primary_entries[[i]]$dpar <- format_sd_lhs_dpar(
        paste0("sd_", structured_mu_type(binomial_structured_term)),
        sd_primary_targets[[i]]$group, "mu",
        binomial_structured_term$coef_names[[selected[[i]]]], NA_character_
      )
      sd_primary_targets[[i]]$dpar <- sd_primary_entries[[i]]$dpar
    }
    if (anyDuplicated(vapply(sd_primary_targets, `[[`, character(1L), "dpar"))) {
      cli::cli_abort("Binomial structured SD targets must have distinct canonical names.")
    }
  }
  sd_phylo_targets <- c(
    sd_primary_targets,
    parse_sd_phylo_entries(sd_secondary_entries, binomial_structured_term2)
  )
  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first binomial-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a binomial response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (include_missing_predictor && length(mu_re$terms) > 0L) {
    cli::cli_abort(c(
      "A binomial {.code mu} random intercept cannot yet be combined with missing-predictor {.fn mi}.",
      "i" = "Use one of a {.code (1 | id)} random intercept or {.code miss_control(predictor = \"model\")}, not both."
    ))
  }
  if (include_missing_predictor && !is.null(binomial_structured_term)) {
    cli::cli_abort(c(
      "A binomial {.fn {structured_mu_type(binomial_structured_term)}} effect cannot yet be combined with missing-predictor {.fn mi}.",
      "i" = "Fit the structured slice without {.code miss_control(predictor = \"model\")}."
    ))
  }
  drm_reject_phase1_terms(mu_entry$rhs, mu_entry$dpar, allow_offset = TRUE)
  for (sd_mu_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_mu_entry$rhs, sd_mu_entry$dpar)
  }
  for (sd_phylo_entry in sd_phylo_entries) {
    drm_reject_phase1_terms(sd_phylo_entry$rhs, sd_phylo_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_phylo <- lapply(sd_phylo_entries, drm_entry_formula, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }
  vars <- unique(c(
    all.vars(f_mu),
    impute_vars,
    structured_mu_vars(binomial_structured_term),
    structured_mu_vars(binomial_structured_term2),
    random_effect_vars(mu_re$terms),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_phylo, all.vars), use.names = FALSE),
    sd_mu_groups
  ))
  if (length(sd_phylo_targets) > 0L) {
    vars <- unique(c(
      vars,
      vapply(sd_phylo_targets, `[[`, character(1), "group")
    ))
  }
  # response = "include": keep missing-response rows (exclude the response from
  # the complete-case rule). predictor = "model": keep missing-predictor rows
  # (exclude the mi() variable); impute-model covariates stay complete.
  keep_vars <- vars
  if (include_missing_response) {
    keep_vars <- setdiff(keep_vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    keep_vars <- setdiff(keep_vars, mi_setup$variable)
  }
  if (length(keep_vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, keep_vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = all.vars(f_mu[[2L]]),
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "binomial"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  raw_response <- stats::model.response(mf_mu)
  if (length(raw_response) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- if (is.null(dim(raw_response))) {
    !is.na(raw_response)
  } else {
    stats::complete.cases(raw_response)
  }
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing binomial response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed binomial response is required for fitting."
    )
  }
  if (include_missing_response && !all(observed_y)) {
    # Masked rows keep complete predictors but contribute no likelihood; give
    # them a valid placeholder (0 successes, 1 trial) so the response parser
    # accepts them. The C++ observed_y guard drops their density, so the
    # placeholder never enters the likelihood (masking == complete-case).
    if (is.null(dim(raw_response))) {
      raw_response[!observed_y] <- 0
    } else {
      raw_response[!observed_y, 1L] <- 0
      raw_response[!observed_y, 2L] <- 1
    }
  }
  response <- prepare_binomial_response(
    raw_response,
    response = mu_entry$response,
    has_weights = !is.null(weights)
  )
  if ((allow_binomial_relmat_q2_base || allow_binomial_animal_q2_sd ||
       allow_binomial_phylo_q2_base || allow_binomial_spatial_q2_base) &&
      (!is.null(dim(raw_response)) || !is.numeric(raw_response) ||
       any(!raw_response %in% c(0, 1)) ||
       any(response$trials != 1) || !is.null(weights))) {
    cli::cli_abort(
      "Binomial structured intercept-slope SD regression requires unweighted 0/1 Bernoulli responses."
    )
  }
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }

  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "binomial")
  if (nrow(X_mu) != length(response$successes)) {
    cli::cli_abort("Internal model-frame mismatch in binomial model.")
  }

  re_mu <- build_random_mu_structure(
    mu_re$terms, data_model,
    binomial_correlated = has_unlabelled_correlated
  )
  sd_mu_targets <- drm_binomial_sd_mu_targets(
    sd_mu_entries, mu_re$terms, re_mu
  )
  sd_mu <- build_sd_mu_structure(
    sd_mu_entries, sd_mu_targets, re_mu, data_model
  )
  mesh_spatial_mu <- if (binomial_mesh_spatial) {
    build_mesh_spatial_mu_structure(binomial_structured_term, data_model, env)
  } else {
    NULL
  }
  phylo_mu <- if (binomial_mesh_spatial) {
    empty_phylo_mu_structure()
  } else {
    build_structured_mu_structure(binomial_structured_term, data_model, env)
  }
  phylo_mu2 <- if (!is.null(binomial_structured_term2)) {
    build_structured_mu_structure(binomial_structured_term2, data_model, env)
  } else {
    empty_phylo_mu_structure()
  }
  sd_phylo_mu <- phylo_mu
  if (binomial_mesh_spatial) {
    mesh_groups <- unique(as.character(data_model[[binomial_structured_term$group]]))
    sd_phylo_mu <- empty_phylo_mu_structure()
    sd_phylo_mu$has <- TRUE
    sd_phylo_mu$type <- "spatial"
    sd_phylo_mu$group <- binomial_structured_term$group
    sd_phylo_mu$n_re <- length(mesh_groups)
    sd_phylo_mu$coef_names <- binomial_structured_term$coef_names
    sd_phylo_mu$dpars <- "mu"
    sd_phylo_mu$value <- matrix(mesh_spatial_mu$value, ncol = 1L)
    sd_phylo_mu$group_levels <- mesh_groups
    sd_phylo_mu$species_levels <- mesh_groups
    sd_phylo_mu$node_labels <- mesh_groups
  }
  sd_phylo <- build_sd_phylo_structure(
    sd_primary_entries,
    parse_sd_phylo_entries(
      sd_primary_entries, binomial_structured_term,
      allow_multiple_coefficients = allow_binomial_structured_q2_sd
    ),
    sd_phylo_mu,
    data_model
  )
  if (allow_binomial_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(
      phylo_mu, sd_phylo, family_label = "Binomial"
    )
    if (!identical(dim(sd_phylo$observation_sd_row0_by_coef),
                   c(length(response$successes), 2L)) ||
        any(sd_phylo$observation_sd_row0_by_coef < 0L)) {
      cli::cli_abort(
        "Binomial structured intercept-slope SD rows must cover both fields for every observed response."
      )
    }
  }
  sd_phylo2 <- build_sd_phylo_structure(
    sd_secondary_entries,
    parse_sd_phylo_entries(sd_secondary_entries, binomial_structured_term2),
    phylo_mu2,
    data_model
  )

  spec <- list(
    model_type = "binomial",
    link = link,
    y = as.numeric(response$successes),
    trials = as.numeric(response$trials),
    failures = as.numeric(response$failures),
    weights = weights_model,
    V_known = rep(0, length(response$successes)),
    V_known_diag = rep(0, length(response$successes)),
    V_known_type = "none",
    has_known_v = FALSE,
    offset = list(mu = offset_mu),
    X = c(list(mu = X_mu), sd_mu$X_list, sd_phylo$X_list, sd_phylo2$X_list),
    terms = c(
      list(mu = stats::delete.response(stats::terms(mf_mu))),
      sd_mu$terms_list,
      sd_phylo$terms_list,
      sd_phylo2$terms_list
    ),
    model_frame = c(
      list(mu = mf_mu), sd_mu$model_frame_list, sd_phylo$model_frame_list,
      sd_phylo2$model_frame_list
    ),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = sd_phylo,
      phylo2 = sd_phylo2
    ),
    structured = list(
      phylo_mu = phylo_mu,
      phylo_mu2 = phylo_mu2,
      mesh_spatial_mu = mesh_spatial_mu %||% empty_mesh_spatial_mu_structure()
    ),
    missing_predictor = missing_predictor,
    denominator = response[
      c("success_name", "failure_name", "trials", "encoding")
    ],
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", sd_mu$dpars, sd_phylo$dpars, sd_phylo2$dpars),
    start = binomial_start(
      response$successes,
      response$failures,
      X_mu,
      offset_mu,
      re_mu = re_mu,
      sd_mu = sd_mu,
      observed_y = observed_y,
      link = link,
      weights = weights_model,
      phylo_mu = phylo_mu,
      sd_phylo = sd_phylo,
      phylo_mu2 = phylo_mu2,
      sd_phylo2 = sd_phylo2
    ),
    map = binomial_map(re_mu, phylo_mu, sd_mu, sd_phylo),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo",
      if (isTRUE(mesh_spatial_mu$has) || isTRUE(phylo_mu2$has)) "u_phylo2"
    )
  )
  if (sd_phylo2$n_models > 0L) {
    spec$map$log_sd_phylo2 <- factor(NA)
  }
  if (isTRUE(mesh_spatial_mu$has)) {
    spec$start$u_phylo2 <- numeric(mesh_spatial_mu$n_re)
    link_start <- stats::make.link(link)$linkfun(pmin(
      pmax((response$successes + 0.5) / (response$trials + 1), 1e-4),
      1 - 1e-4
    ))
    mesh_scale_start <- mesh_spatial_field_scale_start(
      mesh_spatial_mu,
      link_start
    )
    mesh_dpar <- sd_phylo$dpars[[1L]]
    mesh_intercept <- match(
      "(Intercept)",
      sd_phylo$coef_names_list[[mesh_dpar]]
    )
    if (!is.na(mesh_intercept)) {
      beta_index <- sd_phylo$coef_index[[mesh_dpar]][[mesh_intercept]]
      spec$start$beta_sd_mu[[beta_index]] <- log(mesh_scale_start)
    }
    # This mesh route estimates scale through beta_sd_mu by group. The shared
    # Gaussian mesh scalar is unused here and must not remain as a flat TMB
    # parameter.
    spec$map$log_sd_phylo2 <- factor(NA)
  }
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = "MD-binomial-mi"
    )
  } else {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = if (include_missing_response) 0 else NA_real_
    )
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- spec$missing_data$counts$likelihood_rows
  spec
}

drm_build_cumulative_logit_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_dpar <- startsWith(dpars, "sd(")

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "disc"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} models support only a {.code mu} location formula and a {.code disc} discrimination formula.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = "Model the latent scale with {.code disc ~ z}; the latent residual scale is {.code 1 / disc}."
    ))
  }
  sd_mu_entries <- entries[is_sd_dpar]
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A {.fn cumulative_logit} model requires exactly one location formula."
    )
  }
  if (sum(dpars == "disc") > 1L) {
    cli::cli_abort(
      "A {.fn cumulative_logit} model accepts at most one {.code disc} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  disc_entry <- if (any(dpars == "disc")) entries[[which(dpars == "disc")]]
  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include an ordinal response on the left-hand side."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} models currently support one ordered response.",
      "x" = "{.fn mvbind} shorthand is only available for two-response Gaussian models."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} models require a single ordered response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} is planned for beta-binomial models, not ordinal models."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn cumulative_logit} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  validate_ordinal_phylo_mu_structured_term(mu_phylo$term)
  if (formula_contains_structured_marker(mu_entry$rhs)) {
    drm_reject_phase1_terms(mu_entry$rhs, mu_entry$dpar, allow_offset = TRUE)
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_cumulative_logit_mu_random_terms(mu_re$terms)
  if (length(sd_mu_entries) > 0L) {
    if (include_missing_response) {
      cli::cli_abort(
        "Cumulative-logit random-effect SD regression currently requires complete responses."
      )
    }
    if (
      length(sd_mu_entries) != 1L ||
        length(mu_re$terms) != 1L ||
        !(mu_re$terms[[1L]]$type %in% c("intercept", "slope"))
    ) {
      cli::cli_abort(c(
        "Random-effect scale formulae for the cumulative-logit slice require one ordinary {.code mu} random intercept or one independent numeric slope.",
        "i" = "Remove additional random-effect terms; select a slope with {.code sd(group, coef = 'x') ~ predictors}."
      ))
    }
    if (!is.null(mu_phylo$term)) {
      cli::cli_abort(
        "Cumulative-logit SD regression does not yet combine ordinary and structured random effects."
      )
    }
  }
  if (!is.null(mu_phylo$term) && length(mu_re$terms) > 0L) {
    cli::cli_abort(c(
      "A {.fn cumulative_logit} phylogenetic effect cannot yet be combined with an ordinary {.code mu} random intercept.",
      "i" = "Use one of {.code phylo(1 | species)} or {.code (1 | id)} for this slice."
    ))
  }
  drm_reject_phase1_terms(mu_entry$rhs, mu_entry$dpar, allow_offset = TRUE)
  for (entry in sd_mu_entries) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }
  f_disc <- ordinal_disc_formula(disc_entry)

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  vars <- unique(c(
    all.vars(f_mu),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    vapply(sd_mu_entries, function(entry) parse_sd_lhs(entry$lhs)$group,
           character(1)),
    random_effect_vars(mu_re$terms),
    if (!is.null(f_disc)) all.vars(f_disc)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response) stats::na.pass else stats::na.omit
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "cumulative logit"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y_raw <- stats::model.response(mf_mu)
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  if (length(y_raw) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying ordinal model missingness rules."
    )
  }
  if (include_missing_response && !is.ordered(y_raw)) {
    cli::cli_abort(c(
      "Cumulative-logit missing-response fits require an ordered-factor response.",
      "i" = "Convert integer scores with {.code ordered(score, levels = ...)} so declared categories and cutpoints remain identifiable after masking."
    ))
  }
  observed_y <- !is.na(y_raw)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing ordinal response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed ordinal response is required for fitting."
    )
  }
  ordinal_obs <- prepare_ordinal_response(
    y_raw[observed_y],
    response = mu_entry$response
  )
  response_sentinel <- 1L
  y <- as.integer(y_raw)
  y[!observed_y] <- response_sentinel
  ordinal <- ordinal_obs
  ordinal$y <- y

  terms_mu <- stats::delete.response(stats::terms(mf_mu))
  X_mu <- ordinal_mu_model_matrix(terms_mu, mf_mu)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "cumulative-logit")
  phylo_mu <- build_structured_mu_structure(mu_phylo$term, data_model, env)

  if (nrow(X_mu) != length(ordinal$y)) {
    cli::cli_abort("Internal model-frame mismatch in cumulative_logit model.")
  }

  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "cumulative-logit",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  disc <- ordinal_disc_design(f_disc, data_model)
  if (isTRUE(disc$has) && identical(ordinal$n_categories, 2L)) {
    # One cutpoint: the single logit is disc * (theta - mu), so a predictor in
    # `disc` is confounded with the location coefficients (#1714).
    cli::cli_abort(c(
      "A {.fn cumulative_logit} model with two ordered categories cannot have predictors in {.code disc}.",
      "x" = "With one cutpoint the single logit is {.code disc * (theta - mu)}, so the {.code disc} and {.code mu} coefficients are not separately identified.",
      "i" = "Drop the {.code disc} formula, or use {.fn binomial} for a binary response."
    ))
  }

  spec <- list(
    model_type = "cumulative_logit",
    offset = list(mu = offset_mu),
    y = as.numeric(ordinal$y),
    weights = weights_model,
    V_known = rep(0, length(ordinal$y)),
    V_known_diag = rep(0, length(ordinal$y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = list(mu = X_mu),
    terms = list(mu = terms_mu),
    model_frame = list(mu = mf_mu),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = empty_sd_phylo_structure()
    ),
    structured = list(phylo_mu = phylo_mu),
    ordinal = ordinal[c("levels", "n_categories", "response")],
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c("mu", sd_mu$dpars),
    start = cumulative_logit_start(
      ordinal$y,
      X_mu,
      ordinal$n_categories,
      phylo_mu = phylo_mu,
      re_mu = re_mu,
      sd_mu = sd_mu,
      observed_y = observed_y
    ),
    map = cumulative_logit_map(
      phylo_mu, re_mu, sd_mu,
      has_disc = disc$has
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  if (disc$has) {
    # `disc ~ z` (#966) rides the otherwise-unused beta_sigma slot, as hurdle
    # `hu` rides beta_zi; `disc ~ 1` leaves `disc$has` FALSE so the spec, and
    # hence the fit, is byte-identical to the location-only model.
    spec$X$disc <- disc$X
    spec$terms$disc <- disc$terms
    spec$model_frame$disc <- disc$model_frame
    spec$dpars <- c("mu", sd_mu$dpars, "disc")
    spec$start$beta_sigma <- stats::setNames(
      rep(0, ncol(disc$X)),
      colnames(disc$X)
    )
  }
  spec$missing_data <- if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = "MR-T4-cumulative-logit"
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_poisson_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_animal(") |
    startsWith(dpars, "sd_spatial(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "zi"))
  if (length(unsupported) > 0L) {
    hint <- if ("hu" %in% unsupported) {
      "Hurdle {.code hu} is not implemented for {.code poisson()} (twin parity: DRModels.jl may accept {.code hu}); use {.fn truncated_nbinom2} with {.code hu ~ ...} for hurdle count models."
    } else {
      drm_unsupported_dpar_hint()
    }
    cli::cli_abort(c(
      "Poisson models only support {.code mu} and optional {.code zi}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = hint
    ))
  }
  sd_mu_entries <- entries[is_sd_mu_dpar]
  sd_phylo_entries <- entries[is_sd_phylo_dpar]
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort("A Poisson model requires exactly one location formula.")
  }
  if (sum(dpars == "zi") > 1L) {
    cli::cli_abort(
      "A Poisson model can have at most one zero-inflation {.code zi} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  zi_entry <- if (any(dpars == "zi")) {
    entries[[which(dpars == "zi")]]
  } else {
    NULL
  }
  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (!is.null(zi_entry) && !is.na(zi_entry$response)) {
    cli::cli_abort(
      "The {.code zi} formula must be one-sided, for example {.code zi ~ habitat}."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "Poisson models currently support one count response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for Poisson models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(mu_entry, allow_slope = TRUE)
  mu_entry$rhs <- mu_phylo_interaction$rhs
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry)
  mu_entry$rhs <- mu_spatial$rhs
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  zi_spatial <- list(rhs = NULL, term = NULL)
  if (!is.null(zi_entry)) {
    zi_spatial <- extract_gaussian_mu_spatial_term(zi_entry, dpar = "zi")
    zi_entry$rhs <- zi_spatial$rhs
    if (!is.null(zi_spatial$term)) {
      zi_spatial$term$dpars <- "zi"
    }
  }
  mu_structured_term <- select_count_mu_structured_term(
    list(
      phylo = mu_phylo$term,
      phylo_interaction = mu_phylo_interaction$term,
      spatial = mu_spatial$term,
      animal = mu_animal$term,
      relmat = mu_relmat$term
    ),
    family_label = "Poisson"
  )
  # Unlabelled structured intercept-plus-slope (q = 2) block whose two latent
  # fields each carry their own predictor-dependent SD formula (animal route).
  allow_poisson_structured_q2_sd <-
    !is.null(mu_structured_term) &&
    structured_mu_type(mu_structured_term) %in%
      c("animal", "relmat", "phylo", "spatial") &&
    (is.null(mu_structured_term$covariance_label) ||
       structured_mu_type(mu_structured_term) %in%
         c("relmat", "animal", "spatial")) &&
    length(mu_structured_term$coef_names) == 2L &&
    identical(mu_structured_term$coef_names[[1L]], "(Intercept)") &&
    length(sd_phylo_entries) > 0L
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    mu_structured_term,
    allow_multiple_coefficients = allow_poisson_structured_q2_sd
  )
  if (allow_poisson_structured_q2_sd) {
    selected_coefficients <- vapply(
      sd_phylo_targets, `[[`, integer(1L), "target_coef"
    )
    if (anyDuplicated(selected_coefficients) ||
        !setequal(selected_coefficients, seq_along(mu_structured_term$coef_names))) {
      cli::cli_abort(c(
        "Poisson {structured_mu_type(mu_structured_term)} intercept-slope SD regression requires one SD formula for each coefficient.",
        "x" = "Select exactly {.val {mu_structured_term$coef_names}} with separate {.code coef} selectors.",
        "i" = "Each latent structured field has its own independent SD regression."
      ))
    }
    if (anyDuplicated(vapply(sd_phylo_entries, `[[`, character(1L), "dpar"))) {
      for (i in seq_along(sd_phylo_entries)) {
        coef_name <- mu_structured_term$coef_names[[
          sd_phylo_targets[[i]]$target_coef
        ]]
        sd_phylo_entries[[i]]$dpar <- format_sd_lhs_dpar(
          paste0("sd_", structured_mu_type(mu_structured_term)),
          sd_phylo_targets[[i]]$group, "mu", coef_name,
          NA_character_
        )
        sd_phylo_targets[[i]]$dpar <- sd_phylo_entries[[i]]$dpar
      }
    }
  }
  # One unlabelled ordinary intercept alongside one unlabelled q1 structured
  # intercept (relmat, animal or phylo) may carry separate SD formulas.
  mu_re_probe <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  poisson_iid_structured <- !is.null(mu_structured_term) &&
    structured_mu_type(mu_structured_term) %in% c("relmat", "animal", "phylo") &&
    structured_term_is_intercept_only(mu_structured_term) &&
    is.null(mu_structured_term$covariance_label) &&
    length(mu_re_probe$terms) == 1L &&
    identical(mu_re_probe$terms[[1L]]$type, "intercept") &&
    is.null(mu_re_probe$terms[[1L]]$covariance_label) &&
    is.null(zi_entry)
  # Missing responses (miss_control(response = "include")) are admitted for one
  # unlabelled q1 structured intercept or slope-only term with its own SD
  # formula, optionally with one ordinary intercept and its own SD formula
  # beside a relmat, animal or phylo intercept: the C++ observed_y mask drops
  # only the masked row's density, and the latent field keeps its prior for
  # every node.
  poisson_structured_include_ok <- !is.null(mu_structured_term) &&
    structured_mu_type(mu_structured_term) %in%
      c("relmat", "animal", "phylo", "spatial") &&
    (structured_term_is_intercept_only(mu_structured_term) ||
       (structured_term_is_slope_only(mu_structured_term) &&
          length(mu_re_probe$terms) == 0L)) &&
    is.null(mu_structured_term$covariance_label) &&
    length(sd_phylo_entries) == 1L &&
    (length(sd_mu_entries) == 0L || poisson_iid_structured) &&
    is.null(zi_entry)
  # The animal intercept-plus-slope (q = 2) block with one SD formula per
  # coefficient is admitted too: the q2 prior does not depend on y either.
  poisson_structured_include_ok <- poisson_structured_include_ok ||
    (allow_poisson_structured_q2_sd &&
       identical(structured_mu_type(mu_structured_term), "animal") &&
       is.null(mu_structured_term$covariance_label) &&
       length(sd_phylo_entries) == 2L &&
       length(sd_mu_entries) == 0L && is.null(zi_entry))
  if (length(sd_phylo_entries) > 0L &&
      (!is.null(zi_entry) ||
       (length(sd_mu_entries) > 0L && !poisson_iid_structured) ||
       (include_missing_response && !poisson_structured_include_ok))) {
    cli::cli_abort(c(
      "Poisson structured SD regression currently requires a non-inflated model with complete responses. An ordinary {.code sd()} formula is allowed only for one ordinary intercept beside one relmat, animal or phylogenetic intercept. Missing responses are allowed only for one structured intercept or slope-only term with its own {.code sd()} formula (optionally with one ordinary intercept beside a relmat, animal or phylogenetic intercept), or one animal intercept-plus-slope block with one {.code sd()} formula per coefficient.",
      "i" = "Fit one structured SD target at a time, using {.code sd(group, level = \"phylogenetic\")}, {.code sd(group, level = \"animal\")}, or {.code sd(group, level = \"relmat\")}."
    ))
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_poisson_mu_random_terms(
    mu_re$terms, has_zi = !is.null(zi_entry),
    allow_labelled_intercepts = is.null(mu_structured_term) &&
      !include_missing_response,
    allow_zero_inflated_intercept = TRUE,
    allow_zero_inflated_independent_slope = !include_missing_response
  )
  if (include_missing_response) {
    has_ordinary_correlated <- any(vapply(
      mu_re$terms,
      function(term) term$type %in% c("correlated_slope", "correlated_block"),
      logical(1L)
    ))
    if (isTRUE(has_ordinary_correlated)) {
      cli::cli_abort(c(
        "Ordinary Poisson correlated {.code (1 + x | g)} blocks are not implemented with missing-response integration.",
        "i" = "Use complete data, or the independent form {.code (1 | g) + (0 + x | g)}."
      ))
    }
  }
  validate_count_structured_mu_term(
    mu_structured_term,
    mu_re$terms,
    has_zi = !is.null(zi_entry),
    allow_structured_plus_ordinary = TRUE,
    structured_plus_ordinary_types = c(
      "spatial",
      if (poisson_iid_structured) structured_mu_type(mu_structured_term)
    ),
    allow_labelled_scalar_structured_mu = TRUE,
    labelled_scalar_structured_mu_types = "spatial",
    allow_labelled_intercept_slope_structured_mu = TRUE,
    labelled_intercept_slope_structured_mu_types = c(
      "phylo", "spatial", "animal", "relmat"
    ),
    allow_zero_inflated_structured_mu = TRUE,
    zero_inflated_structured_mu_types = "spatial",
    allow_slope_only_structured_mu = TRUE,
    slope_only_structured_mu_types = c(
      "spatial", "animal", "relmat", "phylo", "phylo_interaction"
    ),
    family_label = "Poisson",
    inflated_label = "Zero-inflated Poisson"
  )
  validate_poisson_spatial_zi_structured_term(
    zi_spatial$term,
    mu_re$terms,
    mu_structured_term
  )
  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (length(sd_phylo_entries) > 0L && include_missing_predictor) {
    cli::cli_abort(
      "Poisson structured SD regression currently requires complete predictor data."
    )
  }
  # Missing responses with miss_control(response = "include") are admitted for
  # ordinary SD regression: the C++ observed_y mask drops the masked row's
  # density, so the fit equals the complete-case fit on the observed rows.
  if (length(sd_mu_entries) > 0L &&
      (include_missing_predictor ||
       (include_missing_response && !is.null(zi_entry)) ||
       (!is.null(mu_structured_term) && !poisson_iid_structured))) {
    cli::cli_abort("Poisson ordinary {.code sd()} regression currently requires complete predictors (no {.fn mi} predictor), and no structured random effect other than one relmat, animal or phylogenetic intercept. Missing responses are allowed only for a non-inflated model with ordinary random effects and no structured term.")
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for a Poisson response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (include_missing_predictor && !identical(mi_setup$family, "bernoulli")) {
    cli::cli_abort(c(
      "The first Poisson-response {.fn mi} slice supports one binary missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} for this slice."
    ))
  }
  if (include_missing_predictor && !is.null(zi_entry)) {
    # D-23: mi() in mu only; ZIP mixture in the 2-point sum; eta_zi
    # from observed-only predictors. zi ~ mi(x) is a different estimand.
    if (formula_contains_call(zi_entry$rhs, "mi")) {
      cli::cli_abort(c(
        "Zero-inflated Poisson cannot carry {.fn mi} on {.code zi}.",
        "x" = "{.fn mi} is legal only in {.code mu}. A path to {.code zi} is not a path to the conditional mean.",
        "i" = "Use {.code zi ~ 1} or {.code zi ~} fully observed covariates."
      ))
    }
    if (mi_setup$variable %in% all.vars(zi_entry$rhs)) {
      cli::cli_abort(c(
        "Zero-inflated Poisson cannot use the missing predictor on {.code zi}.",
        "x" = "{.code eta_zi} must come from observed-only predictors.",
        "i" = "Use {.code zi ~ 1} or drop {.val {mi_setup$variable}} from the {.code zi} formula."
      ))
    }
    if (
      !is.null(zi_spatial$term) ||
        formula_contains_call(zi_entry$rhs, "|")
    ) {
      cli::cli_abort(c(
        "The first zero-inflated Poisson {.fn mi} slice is fixed-effect {.code mu} and {.code zi} only.",
        "i" = "Remove random or structured terms from {.code zi}, or drop {.fn mi}."
      ))
    }
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L || !is.null(mu_structured_term))
  ) {
    cli::cli_abort(c(
      "Poisson-response {.fn mi} predictor models are fixed-effect only in the first slice.",
      "i" = "Remove random or structured terms from the Poisson {.code mu} formula, or fit the Gaussian-response missing-predictor route."
    ))
  }
  drm_reject_phase1_terms(mu_entry$rhs, mu_entry$dpar, allow_offset = TRUE)
  if (!is.null(zi_entry)) {
    drm_reject_phase1_terms(zi_entry$rhs, zi_entry$dpar)
  }
  for (sd_mu_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_mu_entry$rhs, sd_mu_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_phylo <- lapply(sd_phylo_entries, drm_entry_formula, response = FALSE)
  sd_mu_groups <- vapply(sd_mu_entries, function(entry) {
    parse_sd_lhs(entry$lhs)$group
  }, character(1L))
  f_zi <- if (!is.null(zi_entry)) {
    drm_entry_formula(zi_entry, response = FALSE)
  } else {
    NULL
  }
  mu_model_vars <- all.vars(f_mu)
  if (include_missing_predictor) {
    mu_model_vars <- setdiff(mu_model_vars, mi_setup$variable)
  }
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }
  if (include_missing_predictor) {
    response_vars <- all.vars(f_mu[[2L]])
    response_in_impute <- intersect(impute_vars, response_vars)
    if (length(response_in_impute) > 0L) {
      cli::cli_abort(c(
        "The first Poisson-response {.arg impute} slice does not allow response variables as predictor-model covariates.",
        "x" = "Remove response variable{?s} {.val {response_in_impute}} from the {.arg impute} formula."
      ))
    }
  }
  vars <- unique(c(
    mu_model_vars,
    if (!is.null(f_zi)) all.vars(f_zi),
    impute_vars,
    structured_mu_vars(mu_structured_term),
    structured_mu_vars(zi_spatial$term),
    random_effect_vars(mu_re$terms),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_phylo, all.vars), use.names = FALSE),
    if (length(sd_phylo_targets) > 0L) {
      vapply(sd_phylo_targets, `[[`, character(1L), "group")
    },
    sd_mu_groups
  ))
  # response = "include": keep missing-response rows, so exclude the response
  # from the complete-case rule (predictors are still required complete).
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  if (include_missing_predictor && any(!keep)) {
    cli::cli_abort(c(
      "Missing predictors, grouping variables, or structured-effect inputs outside explicit {.fn mi} terms are not implemented for the Poisson-response missing-predictor slice.",
      "x" = "{sum(!keep)} data row{?s} {?has/have} missing model-input value{?s}.",
      "i" = "Keep ordinary predictors complete, or model one supported binary missing predictor with {.fn mi} and {.arg impute}."
    ))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    mu_phylo$term,
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_predictor || include_missing_response) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_zi <- if (!is.null(f_zi)) {
    stats::model.frame(f_zi, data = data_model, na.action = stats::na.omit)
  } else {
    NULL
  }
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, zi = mf_zi),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "Poisson"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y <- stats::model.response(mf_mu)
  drm_reject_factor_response(y, mu_entry$response, "Poisson")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")

  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing Poisson response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed Poisson response is required for fitting."
    )
  }
  count_tolerance <- sqrt(.Machine$double.eps)
  y_obs <- y[observed_y]
  if (
    !all(is.finite(y_obs)) ||
      any(y_obs < 0) ||
      any(abs(y_obs - round(y_obs)) > count_tolerance)
  ) {
    cli::cli_abort(c(
      "Poisson models require non-negative integer count response values.",
      "x" = "The response {.val {mu_entry$response}} contains negative, non-integer, or non-finite values after missing-row filtering."
    ))
  }
  if (include_missing_response && !all(observed_y)) {
    # Masked rows keep complete predictors but contribute no likelihood; give
    # them a valid placeholder count (0) so the response parser accepts them.
    # The C++ observed_y guard drops their density, so the placeholder never
    # enters the likelihood (masking == complete-case).
    y[!observed_y] <- 0
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_zi <- if (!is.null(mf_zi)) {
    stats::model.matrix(stats::terms(mf_zi), mf_zi)
  } else {
    NULL
  }
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "Poisson")
  if (!is.null(X_zi) && nrow(X_zi) != length(y)) {
    cli::cli_abort(
      "Internal model-frame mismatch in zero-inflated Poisson model."
    )
  }
  if (!is.null(X_zi) && ncol(X_zi) == 0L) {
    cli::cli_abort(c(
      "Cannot fit a zero-column {.code zi} formula in a zero-inflated Poisson model.",
      "i" = "Use a formula with an intercept or predictors, such as {.code zi ~ 1} or {.code zi ~ habitat}."
    ))
  }
  has_zi <- !is.null(X_zi)
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  sd_mu_targets <- drm_poisson_sd_mu_targets(sd_mu_entries, mu_re$terms, re_mu)
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu,
                                data_model)
  poisson_structured_term <- if (!is.null(zi_spatial$term)) {
    zi_spatial$term
  } else {
    mu_structured_term
  }
  phylo_mu <- build_structured_mu_structure(
    poisson_structured_term,
    data_model,
    env
  )
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  if (allow_poisson_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(
      phylo_mu, sd_phylo, family_label = "Poisson"
    )
  }
  start <- if (has_zi && include_missing_response) {
    zi_poisson_start(
      y[observed_y],
      X_mu[observed_y, , drop = FALSE],
      X_zi[observed_y, , drop = FALSE],
      if (length(offset_mu) == nrow(X_mu)) offset_mu[observed_y] else offset_mu,
      re_mu = re_mu,
      sd_mu = sd_mu,
      phylo_mu = phylo_mu
    )
  } else if (has_zi) {
    zi_poisson_start(
      y, X_mu, X_zi, offset_mu, re_mu = re_mu, sd_mu = sd_mu,
      phylo_mu = phylo_mu
    )
  } else if (include_missing_response) {
    poisson_start(
      y[observed_y],
      X_mu[observed_y, , drop = FALSE],
      if (length(offset_mu) == nrow(X_mu)) offset_mu[observed_y] else offset_mu,
      re_mu = re_mu,
      sd_mu = sd_mu,
      phylo_mu = phylo_mu,
      sd_phylo = sd_phylo
    )
  } else {
    poisson_start(y, X_mu, offset_mu, re_mu = re_mu, sd_mu = sd_mu,
                  phylo_mu = phylo_mu, sd_phylo = sd_phylo)
  }
  if (include_missing_predictor) {
    start$beta_mi <- missing_predictor$beta_start
  }
  missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(y),
      observed_y = rep(TRUE, length(y)),
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = if (!is.null(zi_entry)) "MD-zi-poisson-mi" else "MD9a"
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(y),
      observed_y = observed_y,
      response_sentinel = 0
    )
  } else {
    NULL
  }

  spec <- list(
    model_type = if (has_zi) "zi_poisson" else "poisson",
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    offset = list(mu = offset_mu),
    X = c(if (has_zi) list(mu = X_mu, zi = X_zi) else list(mu = X_mu),
          sd_mu$X_list, sd_phylo$X_list),
    terms = c(if (has_zi) {
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        zi = stats::terms(mf_zi)
      )
    } else {
      list(mu = stats::delete.response(stats::terms(mf_mu)))
    }, sd_mu$terms_list, sd_phylo$terms_list),
    model_frame = c(if (has_zi) {
      list(mu = mf_mu, zi = mf_zi)
    } else {
      list(mu = mf_mu)
    }, sd_mu$model_frame_list, sd_phylo$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(mu = sd_mu, phylo = sd_phylo),
    structured = list(phylo_mu = phylo_mu),
    missing_predictor = missing_predictor,
    missing_data = missing_data,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c(if (has_zi) c("mu", "zi") else "mu", sd_mu$dpars,
              sd_phylo$dpars),
    start = start,
    map = if (has_zi) {
      zi_poisson_map(phylo_mu = phylo_mu, re_mu = re_mu, sd_mu = sd_mu)
    } else {
      poisson_map(re_mu, phylo_mu, sd_mu, sd_phylo)
    },
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_predictor || include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_poisson_sd_mu_targets <- function(entries, terms, re_mu) {
  if (length(entries) == 0L) return(list())
  if (length(terms) == 0L) {
    cli::cli_abort(
      "Random-effect scale formula has no matching Poisson {.code mu} random-effect term."
    )
  }
  targets <- drm_scalar_sd_mu_targets(entries, terms, re_mu,
    family_label = "Poisson", allow_slopes = TRUE,
    allow_correlated_q2 = TRUE, allow_independent_same_group = TRUE)
  term_groups <- vapply(
    terms, function(term) as.character(term$group)[[1L]], character(1L)
  )
  if (length(terms) != 1L && length(unique(term_groups)) != 1L &&
      any(vapply(terms,
        function(term) identical(term$type, "slope"), logical(1L)))) {
    cli::cli_abort(c(
      "Poisson {.code sd()} regression with random slopes currently requires one independent slope-only term, or an independent intercept and slope on one group.",
      "i" = "Mixed intercept/slope and crossed slope layouts need separate likelihood and recovery checks."
    ))
  }
  targets
}

drm_build_nbinom2_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  impute = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_mu_dpar <- startsWith(dpars, "sd(")
  is_sd_structured_dpar <- startsWith(dpars, "sd_animal(") |
    startsWith(dpars, "sd_phylo(") |
    startsWith(dpars, "sd_relmat(") |
    startsWith(dpars, "sd_spatial(")
  sd_entries <- entries[is_sd_mu_dpar]
  sd_target_dpar <- vapply(sd_entries, function(entry) {
    target <- parse_sd_lhs(entry$lhs)$target_dpar
    if (is.null(target) || length(target) != 1L || is.na(target)) {
      "mu"
    } else {
      target
    }
  }, character(1L))
  unsupported_sd_targets <- setdiff(unique(sd_target_dpar), c("mu", "sigma"))
  if (length(unsupported_sd_targets) > 0L) {
    cli::cli_abort(c(
      "NB2 random-effect SD formulas can target {.code mu} or {.code sigma}.",
      "x" = "Unsupported target{?s}: {.val {unsupported_sd_targets}}."
    ))
  }
  sd_mu_entries <- sd_entries[sd_target_dpar == "mu"]
  sd_sigma_entries <- sd_entries[sd_target_dpar == "sigma"]
  is_sd_dpar <- is_sd_mu_dpar | is_sd_structured_dpar
  sd_phylo_entries <- entries[is_sd_structured_dpar]

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "zi"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn nbinom2} models only support {.code mu}, {.code sigma}, and optional {.code zi}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  # Ordinary mu-target SD regression masks missing responses in the C++
  # likelihood (observed_y guard). Sigma-target, structured and zero-inflated
  # SD routes still require complete data.
  if ((length(sd_sigma_entries) > 0L ||
       (length(sd_mu_entries) > 0L && "zi" %in% dpars)) &&
      include_missing_response) {
    cli::cli_abort(
      "NB2 ordinary {.code sd()} regression currently requires complete data."
    )
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "An {.fn nbinom2} model requires exactly one location formula."
    )
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "An {.fn nbinom2} model can have at most one overdispersion {.code sigma} formula."
    )
  }
  if (sum(dpars == "zi") > 1L) {
    cli::cli_abort(
      "An {.fn nbinom2} model can have at most one zero-inflation {.code zi} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  zi_entry <- if (any(dpars == "zi")) {
    entries[[which(dpars == "zi")]]
  } else {
    NULL
  }
  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (!is.null(zi_entry) && !is.na(zi_entry$response)) {
    cli::cli_abort(
      "The {.code zi} formula must be one-sided, for example {.code zi ~ habitat}."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "{.fn nbinom2} models currently support one count response."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn nbinom2} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs
  mu_phylo <- extract_gaussian_mu_phylo_term(mu_entry)
  mu_entry$rhs <- mu_phylo$rhs
  mu_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(mu_entry, allow_slope = TRUE)
  mu_entry$rhs <- mu_phylo_interaction$rhs
  mu_spatial <- extract_gaussian_mu_spatial_term(mu_entry)
  mu_entry$rhs <- mu_spatial$rhs
  mu_animal <- extract_gaussian_mu_known_term(mu_entry, "animal")
  mu_entry$rhs <- mu_animal$rhs
  mu_relmat <- extract_gaussian_mu_known_term(mu_entry, "relmat")
  mu_entry$rhs <- mu_relmat$rhs
  # Scoped simultaneous two-provider location field (M5 row 105): a spatial
  # coordinate kernel plus a relatedness `Q`, each intercept-only, only in the
  # ordinary (non-zero-inflated) NB2 count model on `mu`.
  mu_structured_candidates <- list(
    phylo = mu_phylo$term,
    phylo_interaction = mu_phylo_interaction$term,
    spatial = mu_spatial$term,
    animal = mu_animal$term,
    relmat = mu_relmat$term
  )
  mu_structured_pair_types <- if (is.null(zi_entry)) {
    c("phylo", "spatial", "animal", "relmat")
  } else {
    character(0)
  }
  mu_structured_pair <- select_count_mu_structured_pair(
    mu_structured_candidates,
    allow_pair_types = mu_structured_pair_types
  )
  mu_structured_term <- select_count_mu_structured_term(
    mu_structured_candidates,
    family_label = "NB2",
    allow_pair_types = mu_structured_pair_types
  )
  mu_structured_term2 <- if (!is.null(mu_structured_pair)) {
    mu_structured_pair$secondary
  } else {
    NULL
  }
  # Structured SD regression accepts missing responses only for one unlabelled
  # q1 structured intercept or slope-only term with its own SD formula, plus
  # at most one ordinary SD formula (the ordinary-plus-structured iid shape is
  # checked again below against nb2_iid_structured), and no zero inflation
  # (the C++ observed_y mask drops only the masked row's density; the latent
  # field keeps its prior for every node).
  if (include_missing_response && length(sd_phylo_entries) > 0L &&
      !(!is.null(mu_structured_term) && is.null(mu_structured_term2) &&
          structured_mu_type(mu_structured_term) %in%
            c("relmat", "animal", "phylo", "spatial") &&
          (structured_term_is_intercept_only(mu_structured_term) ||
             (structured_term_is_slope_only(mu_structured_term) &&
                length(sd_mu_entries) == 0L)) &&
          is.null(mu_structured_term$covariance_label) &&
          length(sd_phylo_entries) == 1L && length(sd_mu_entries) <= 1L &&
          is.null(zi_entry)) &&
      !(!is.null(mu_structured_term) && is.null(mu_structured_term2) &&
          identical(structured_mu_type(mu_structured_term), "animal") &&
          length(mu_structured_term$coef_names) == 2L &&
          identical(mu_structured_term$coef_names[[1L]], "(Intercept)") &&
          length(sd_phylo_entries) == 2L && length(sd_mu_entries) == 0L &&
          is.null(zi_entry))) {
    cli::cli_abort(c(
      "NB2 ordinary {.code sd()} regression currently requires complete data.",
      "i" = "Missing responses are allowed only for one structured intercept or slope-only term with its own {.code sd()} formula, optionally with one ordinary intercept beside a relmat, animal or phylogenetic intercept, and no zero-inflation terms."
    ))
  }
  sigma_phylo <- extract_gaussian_mu_phylo_term(sigma_entry, dpar = "sigma")
  sigma_entry$rhs <- sigma_phylo$rhs
  sigma_phylo_interaction <- extract_gaussian_mu_phylo_interaction_term(
    sigma_entry,
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_phylo_interaction$rhs
  sigma_spatial <- extract_gaussian_mu_spatial_term(
    sigma_entry,
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_spatial$rhs
  sigma_animal <- extract_gaussian_mu_known_term(
    sigma_entry,
    "animal",
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_animal$rhs
  sigma_relmat <- extract_gaussian_mu_known_term(
    sigma_entry,
    "relmat",
    dpar = "sigma"
  )
  sigma_entry$rhs <- sigma_relmat$rhs
  sigma_structured_term <- select_count_sigma_structured_term(
    list(
      phylo = sigma_phylo$term,
      phylo_interaction = sigma_phylo_interaction$term,
      spatial = sigma_spatial$term,
      animal = sigma_animal$term,
      relmat = sigma_relmat$term
    ),
    family_label = "NB2"
  )
  if (!is.null(sigma_structured_term)) {
    sigma_structured_term$dpars <- "sigma"
  }
  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_poisson_mu_random_terms(
    mu_re$terms,
    has_zi = !is.null(zi_entry),
    family_label = "NB2",
    inflated_label = "Zero-inflated NB2",
    allow_zero_inflated_intercept = !include_missing_response,
    allow_zero_inflated_independent_slope = !include_missing_response
  )
  # One unlabelled ordinary intercept alongside one unlabelled q1 structured
  # intercept (relmat, animal or phylo) may carry separate SD formulas.
  nb2_iid_structured <- !is.null(mu_structured_term) &&
    is.null(mu_structured_term2) &&
    structured_mu_type(mu_structured_term) %in% c("relmat", "animal", "phylo") &&
    structured_term_is_intercept_only(mu_structured_term) &&
    is.null(mu_structured_term$covariance_label) &&
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "intercept") &&
    is.null(mu_re$terms[[1L]]$covariance_label) &&
    is.null(zi_entry)
  if (include_missing_response) {
    has_ordinary_correlated <- any(vapply(
      mu_re$terms,
      function(term) term$type %in% c("correlated_slope", "correlated_block"),
      logical(1L)
    ))
    if (isTRUE(has_ordinary_correlated)) {
      cli::cli_abort(c(
        "Ordinary NB2 correlated {.code (1 + x | g)} blocks are not implemented with missing-response integration.",
        "i" = "Use complete data, or the independent form {.code (1 | g) + (0 + x | g)}."
      ))
    }
  }
  validate_count_structured_mu_term(
    mu_structured_term,
    mu_re$terms,
    has_zi = !is.null(zi_entry),
    allow_structured_plus_ordinary = TRUE,
    structured_plus_ordinary_types = if (nb2_iid_structured) {
      structured_mu_type(mu_structured_term)
    },
    allow_zero_inflated_structured_mu = TRUE,
    zero_inflated_structured_mu_types = "spatial",
    allow_labelled_intercept_slope_structured_mu = TRUE,
    labelled_intercept_slope_structured_mu_types = c(
      "phylo",
      if (length(sd_phylo_entries) > 0L) c("animal", "relmat")
    ),
    allow_slope_only_structured_mu = TRUE,
    slope_only_structured_mu_types = c(
      "spatial", "animal", "relmat", "phylo", "phylo_interaction"
    ),
    family_label = "NB2",
    inflated_label = "Zero-inflated NB2"
  )
  if (!is.null(mu_structured_term2)) {
    # The secondary field is admitted only alongside the primary (both
    # intercept-only, no zi); run it through the same guard so any residual
    # ordinary-RE / covariance-label combination is still rejected.
    validate_count_structured_mu_term(
      mu_structured_term2,
      mu_re$terms,
      has_zi = !is.null(zi_entry),
      family_label = "NB2",
      inflated_label = "Zero-inflated NB2"
    )
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  zi_is_intercept_only <- !is.null(zi_entry) &&
    identical(deparse1(zi_entry$rhs), "1")
  sigma_is_intercept_only <- identical(deparse1(sigma_entry$rhs), "1")
  validate_count_structured_sigma_term(
    sigma_structured_term,
    sigma_terms = sigma_re$terms,
    mu_terms = mu_re$terms,
    mu_structured_term = mu_structured_term,
    has_zi = !is.null(zi_entry),
    zi_is_intercept_only = zi_is_intercept_only,
    sigma_is_intercept_only = sigma_is_intercept_only,
    family_label = "NB2",
    inflated_label = "Zero-inflated NB2"
  )
  validate_nbinom2_sigma_random_terms(
    sigma_re$terms,
    mu_terms = mu_re$terms,
    structured_term = mu_structured_term,
    has_zi = !is.null(zi_entry),
    zi_is_intercept_only = zi_is_intercept_only,
    sigma_is_intercept_only = sigma_is_intercept_only,
    allow_independent_slope = is.null(zi_entry) &&
      !include_missing_response &&
      length(sigma_re$terms) == 1L &&
      identical(sigma_re$terms[[1L]]$type, "slope") &&
      is.null(sigma_re$terms[[1L]]$covariance_label) &&
      length(mu_re$terms) == 0L && is.null(mu_structured_term) &&
      is.null(mu_structured_term2) && is.null(sigma_structured_term),
    allow_joint_ordinary_mu = is.null(zi_entry) &&
      !include_missing_response &&
      length(sd_mu_entries) == 1L && length(sd_sigma_entries) == 1L &&
      length(mu_re$terms) == 1L &&
      identical(mu_re$terms[[1L]]$type, "intercept") &&
      is.null(mu_re$terms[[1L]]$covariance_label) &&
      length(sigma_re$terms) == 1L &&
      identical(sigma_re$terms[[1L]]$type, "intercept") &&
      is.null(sigma_re$terms[[1L]]$covariance_label) &&
      is.null(mu_structured_term) && is.null(mu_structured_term2) &&
      is.null(sigma_structured_term)
  )
  # Animal intercept plus one slope (q2): one SD formula per coefficient.
  allow_nb2_structured_q2_sd <- length(sd_phylo_entries) > 0L &&
    !is.null(mu_structured_term) &&
    (structured_mu_type(mu_structured_term) %in%
       c("animal", "relmat", "phylo") ||
       (identical(structured_mu_type(mu_structured_term), "spatial") &&
          is.null(mu_structured_term$covariance_label))) &&
    length(mu_structured_term$coef_names) == 2L &&
    identical(mu_structured_term$coef_names[[1L]], "(Intercept)")
  if (length(sd_phylo_entries) > 0L && (
    length(sd_phylo_entries) != (if (allow_nb2_structured_q2_sd) 2L else 1L) ||
      (length(sd_mu_entries) > 0L && !nb2_iid_structured) ||
      (length(mu_re$terms) > 0L && !nb2_iid_structured) ||
      length(sigma_re$terms) > 0L ||
      !is.null(zi_entry) ||
      !is.null(mu_structured_term2) ||
      !is.null(sigma_structured_term) ||
      is.null(mu_structured_term) ||
      !structured_mu_type(mu_structured_term) %in%
        c("animal", "phylo", "relmat", "spatial", "phylo_interaction")
  )) {
    cli::cli_abort(c(
      "NB2 structured SD regression currently supports one animal, phylogenetic, related-matrix or spatial location coefficient, or an {.code animal(1 + x | id)} intercept plus one slope with one SD formula per coefficient.",
      "i" = "Use one q1 {.code animal()} or {.code phylo()} location term with a matching structured {.code sd(group, level = ...)} formula; remove other random, structured, sigma, or zero-inflation terms."
    ))
  }
  sd_phylo_targets <- parse_sd_phylo_entries(
    sd_phylo_entries,
    mu_structured_term,
    allow_multiple_coefficients = allow_nb2_structured_q2_sd
  )
  if (allow_nb2_structured_q2_sd) {
    selected_coefficients <- vapply(
      sd_phylo_targets, `[[`, integer(1L), "target_coef"
    )
    if (anyDuplicated(selected_coefficients) ||
        !setequal(selected_coefficients, seq_along(mu_structured_term$coef_names))) {
      cli::cli_abort(c(
        "NB2 {structured_mu_type(mu_structured_term)} intercept-slope SD regression requires one SD formula for each coefficient.",
        "x" = "Select exactly {.val {mu_structured_term$coef_names}} with separate {.code coef} selectors.",
        "i" = "Each latent structured field has its own independent SD regression."
      ))
    }
    if (anyDuplicated(vapply(sd_phylo_entries, `[[`, character(1L), "dpar"))) {
      for (i in seq_along(sd_phylo_entries)) {
        coef_name <- mu_structured_term$coef_names[[
          sd_phylo_targets[[i]]$target_coef
        ]]
        sd_phylo_entries[[i]]$dpar <- format_sd_lhs_dpar(
          paste0("sd_", structured_mu_type(mu_structured_term)),
          sd_phylo_targets[[i]]$group, "mu", coef_name,
          NA_character_
        )
        sd_phylo_targets[[i]]$dpar <- sd_phylo_entries[[i]]$dpar
      }
    }
  }

  mi_setup <- drm_prepare_gaussian_mi_setup(mu_entry$rhs, impute, missing)
  include_missing_predictor <- isTRUE(mi_setup$enabled)
  if (length(sd_mu_entries) > 0L && include_missing_predictor) {
    cli::cli_abort(
      "NB2 ordinary {.code sd()} regression currently requires complete data without {.fn mi}."
    )
  }
  if (length(sd_phylo_entries) > 0L && include_missing_predictor) {
    cli::cli_abort(
      "NB2 structured random-effect SD regression currently requires complete data without {.fn mi}."
    )
  }
  if (
    include_missing_predictor &&
      !identical(mi_setup$family, "bernoulli") &&
      !identical(mi_setup$family, "gaussian")
  ) {
    cli::cli_abort(c(
      "The first nbinom2-response {.fn mi} slice supports one binary or one Gaussian missing predictor.",
      "x" = "The supplied predictor model uses family {.val {mi_setup$family}}.",
      "i" = "Use {.code impute_model(x ~ z, family = binomial())} or {.code impute_model(x ~ z, family = gaussian())}."
    ))
  }
  if (
    include_missing_predictor &&
      identical(mi_setup$family, "gaussian") &&
      (isTRUE(mi_setup$random$enabled) || isTRUE(mi_setup$structured$enabled))
  ) {
    cli::cli_abort(c(
      "The first nbinom2-response Gaussian {.fn mi} slice is a fixed-effect predictor model only.",
      "i" = "Drop grouped or structured terms from the {.arg impute} formula."
    ))
  }
  if (include_missing_response && include_missing_predictor) {
    cli::cli_abort(c(
      "Missing-response masking and missing-predictor {.fn mi} are not implemented together for an nbinom2 response yet.",
      "i" = "Use one of {.code miss_control(response = \"include\")} or {.code miss_control(predictor = \"model\")}."
    ))
  }
  if (
    include_missing_predictor &&
      (length(mu_re$terms) > 0L ||
        length(sigma_re$terms) > 0L ||
        !is.null(mu_structured_term) ||
        !is.null(mu_structured_term2) ||
        !is.null(sigma_structured_term) ||
        !is.null(zi_entry))
  ) {
    cli::cli_abort(c(
      "The first nbinom2-response {.fn mi} slice is fixed-effect {.code mu}/{.code sigma} only.",
      "i" = "Remove random, structured, or zero-inflation terms for the {.fn mi} predictor slice."
    ))
  }
  for (entry in c(
    list(mu_entry, sigma_entry),
    if (!is.null(zi_entry)) list(zi_entry)
  )) {
    drm_reject_phase1_terms(
      entry$rhs,
      entry$dpar,
      allow_offset = identical(entry$dpar, "mu")
    )
  }
  for (sd_mu_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_mu_entry$rhs, sd_mu_entry$dpar)
  }
  for (sd_sigma_entry in sd_sigma_entries) {
    drm_reject_phase1_terms(sd_sigma_entry$rhs, sd_sigma_entry$dpar)
  }
  for (sd_phylo_entry in sd_phylo_entries) {
    drm_reject_phase1_terms(sd_phylo_entry$rhs, sd_phylo_entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_zi <- if (!is.null(zi_entry)) {
    drm_entry_formula(zi_entry, response = FALSE)
  } else {
    NULL
  }
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_sigma <- lapply(sd_sigma_entries, drm_entry_formula, response = FALSE)
  f_sd_phylo <- lapply(sd_phylo_entries, drm_entry_formula, response = FALSE)
  impute_vars <- if (include_missing_predictor) {
    all.vars(stats::delete.response(stats::terms(mi_setup$formula)))
  } else {
    character(0)
  }
  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    if (!is.null(f_zi)) all.vars(f_zi),
    structured_mu_vars(mu_structured_term),
    structured_mu_vars(mu_structured_term2),
    structured_mu_vars(sigma_structured_term),
    random_effect_vars(mu_re$terms),
    random_effect_vars(sigma_re$terms),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_sigma, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_phylo, all.vars), use.names = FALSE),
    if (length(sd_phylo_targets) > 0L) {
      vapply(sd_phylo_targets, `[[`, character(1L), "group")
    },
    impute_vars
  ))
  # response = "include": keep missing-response rows. predictor = "model": keep
  # missing-predictor rows (exclude the mi() variable; impute covariates stay).
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (include_missing_predictor) {
    vars <- setdiff(vars, mi_setup$variable)
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    list(mu_phylo$term, sigma_phylo$term),
    env,
    rows = keep,
    response = mu_entry$response,
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response || include_missing_predictor) {
      stats::na.pass
    } else {
      stats::na.omit
    }
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_sd_sigma <- lapply(f_sd_sigma, stats::model.frame,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_zi <- if (!is.null(f_zi)) {
    stats::model.frame(f_zi, data = data_model, na.action = stats::na.omit)
  } else {
    NULL
  }
  aligned <- drm_apply_model_frame_rows(
    frames = list(
      mu = mf_mu,
      sigma = mf_sigma,
      sd_sigma = mf_sd_sigma,
      zi = mf_zi
    ),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "nbinom2"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y <- stats::model.response(mf_mu)
  drm_reject_factor_response(y, mu_entry$response, "NB2")
  offset_mu <- drm_model_offset(mf_mu, dpar = "mu")
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing nbinom2 response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed nbinom2 response is required for fitting."
    )
  }
  count_tolerance <- sqrt(.Machine$double.eps)
  y_obs <- y[observed_y]
  if (
    !all(is.finite(y_obs)) ||
      any(y_obs < 0) ||
      any(abs(y_obs - round(y_obs)) > count_tolerance)
  ) {
    cli::cli_abort(c(
      "{.fn nbinom2} models require non-negative integer count response values.",
      "x" = "The response {.val {mu_entry$response}} contains negative, non-integer, or non-finite values after missing-row filtering."
    ))
  }
  if (include_missing_response && !all(observed_y)) {
    # Masked rows keep complete predictors but contribute no likelihood; give
    # them a valid placeholder count (0). The C++ observed_y guard drops their
    # density, so the placeholder never enters the likelihood.
    y[!observed_y] <- 0
  }

  missing_predictor <- drm_build_gaussian_missing_predictor_model(
    mi_setup,
    data_model,
    env = env
  )
  if (include_missing_predictor) {
    if (!missing_predictor$model_column %in% names(mf_mu)) {
      cli::cli_abort(
        "Internal {.fn mi} model-frame error: missing predictor column was not retained."
      )
    }
    mf_mu[[missing_predictor$model_column]] <- missing_predictor$x
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  if (include_missing_predictor) {
    missing_predictor$mu_col <- match(
      missing_predictor$model_column,
      colnames(X_mu)
    )
    if (is.na(missing_predictor$mu_col)) {
      cli::cli_abort(
        "Internal {.fn mi} design-matrix error: missing predictor coefficient column was not found."
      )
    }
  }
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "nbinom2")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "nbinom2")
  X_sd_sigma <- lapply(mf_sd_sigma, function(mf) {
    stats::model.matrix(stats::terms(mf), mf)
  })
  X_zi <- if (!is.null(mf_zi)) {
    stats::model.matrix(stats::terms(mf_zi), mf_zi)
  } else {
    NULL
  }

  if (nrow(X_sigma) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in nbinom2 model.")
  }
  if (!is.null(X_zi) && nrow(X_zi) != length(y)) {
    cli::cli_abort(
      "Internal model-frame mismatch in zero-inflated nbinom2 model."
    )
  }
  if (!is.null(X_zi) && ncol(X_zi) == 0L) {
    cli::cli_abort(c(
      "Cannot fit a zero-column {.code zi} formula in a zero-inflated nbinom2 model.",
      "i" = "Use a formula with an intercept or predictors, such as {.code zi ~ 1} or {.code zi ~ habitat}."
    ))
  }
  has_zi <- !is.null(X_zi)
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  re_sigma <- build_random_sigma_structure(sigma_re$terms, data_model)
  # Scoped joint ordinary gate: one independent mu random intercept with its own
  # SD formula plus one independent sigma random intercept with its own SD
  # formula, complete data, no zi, no structured fields.
  nb2_joint_ordinary_sd <- is.null(zi_entry) &&
    !include_missing_response && !include_missing_predictor &&
    length(sd_mu_entries) == 1L && length(sd_sigma_entries) == 1L &&
    length(mu_re$terms) == 1L &&
    identical(mu_re$terms[[1L]]$type, "intercept") &&
    is.null(mu_re$terms[[1L]]$covariance_label) &&
    length(sigma_re$terms) == 1L &&
    identical(sigma_re$terms[[1L]]$type, "intercept") &&
    is.null(sigma_re$terms[[1L]]$covariance_label) &&
    is.null(mu_structured_term) && is.null(mu_structured_term2) &&
    is.null(sigma_structured_term)
  if (length(sd_sigma_entries) > 0L && !nb2_joint_ordinary_sd && (
    include_missing_response || include_missing_predictor ||
      length(sd_mu_entries) > 0L ||
      length(mu_re$terms) > 0L || !is.null(mu_structured_term) ||
      !is.null(mu_structured_term2) || !is.null(sigma_structured_term) ||
      length(sigma_re$terms) != 1L ||
      !sigma_re$terms[[1L]]$type %in% c("intercept", "slope") ||
      length(sigma_re$terms[[1L]]$coef_names) != 1L ||
      !is.null(sigma_re$terms[[1L]]$covariance_label)
  )) {
    cli::cli_abort(c(
      "NB2 sigma-endpoint SD regression currently supports one independent sigma random intercept or numeric random slope, fixed mu regression, and complete univariate data.",
      "i" = "Use one {.code (1 | group)} or {.code (0 + x | group)} term in {.code sigma}, no other random effects, and a group-constant SD predictor."
    ))
  }
  if (length(sd_mu_entries) > 0L && length(sigma_re$terms) > 0L &&
      !nb2_joint_ordinary_sd) {
    cli::cli_abort(
      "NB2 ordinary {.code sd()} regression is not yet admitted with random effects on {.code sigma}."
    )
  }
  if (length(sd_mu_entries) > 0L &&
      ((!is.null(mu_structured_term) && !nb2_iid_structured) ||
       !is.null(mu_structured_term2) ||
       !is.null(sigma_structured_term))) {
    cli::cli_abort(
      "NB2 ordinary {.code sd()} regression is not yet admitted with structured random effects other than one relmat, animal or phylogenetic intercept."
    )
  }
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "NB2",
    allow_slopes = TRUE,
    allow_correlated_q2 = TRUE,
    allow_independent_same_group = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  sd_sigma_targets <- drm_scalar_sd_mu_targets(
    sd_sigma_entries,
    sigma_re$terms,
    re_sigma,
    family_label = "NB2",
    allow_slopes = TRUE,
    target_dpar = "sigma"
  )
  sd_sigma <- build_sd_mu_structure(
    sd_sigma_entries,
    sd_sigma_targets,
    re_sigma,
    data_model
  )
  count_structured_term <- if (!is.null(sigma_structured_term)) {
    sigma_structured_term
  } else {
    mu_structured_term
  }
  phylo_mu <- build_structured_mu_structure(
    count_structured_term,
    data_model,
    env
  )
  # Scoped second structured location field (its own group precision). It is only
  # populated for the admitted intercept-only two-provider NB2 combo; every
  # existing single-field path leaves it empty.
  phylo_mu2 <- if (!is.null(mu_structured_term2)) {
    build_structured_mu_structure(mu_structured_term2, data_model, env)
  } else {
    empty_phylo_mu_structure()
  }
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  if (allow_nb2_structured_q2_sd) {
    validate_gamma_animal_q2_sd_identifiability(
      phylo_mu, sd_phylo, family_label = "NB2"
    )
  }

  spec <- list(
    model_type = if (has_zi) "zi_nbinom2" else "nbinom2",
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    offset = list(mu = offset_mu),
    X = c(if (has_zi) {
      list(mu = X_mu, sigma = X_sigma, zi = X_zi)
    } else {
      list(mu = X_mu, sigma = X_sigma)
    }, sd_mu$X_list, sd_sigma$X_list, sd_phylo$X_list),
    terms = c(if (has_zi) {
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        sigma = stats::terms(mf_sigma),
        zi = stats::terms(mf_zi)
      )
    } else {
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        sigma = stats::terms(mf_sigma)
      )
    }, sd_mu$terms_list, sd_sigma$terms_list, sd_phylo$terms_list),
    model_frame = c(if (has_zi) {
      list(mu = mf_mu, sigma = mf_sigma, zi = mf_zi)
    } else {
      list(mu = mf_mu, sigma = mf_sigma)
    }, sd_mu$model_frame_list, sd_sigma$model_frame_list,
       sd_phylo$model_frame_list),
    random = list(
      mu = re_mu,
      sigma = re_sigma
    ),
    random_scale = list(mu = sd_mu, sigma = sd_sigma, phylo = sd_phylo),
    structured = list(phylo_mu = phylo_mu, phylo_mu2 = phylo_mu2),
    missing_predictor = missing_predictor,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = c(
      if (has_zi) c("mu", "sigma", "zi") else c("mu", "sigma"),
      sd_mu$dpars,
      sd_sigma$dpars,
      sd_phylo$dpars
    ),
    start = if (has_zi && include_missing_response) {
      zi_nbinom2_start(
        y[observed_y],
        X_mu[observed_y, , drop = FALSE],
        X_sigma[observed_y, , drop = FALSE],
        X_zi[observed_y, , drop = FALSE],
        if (length(offset_mu) == nrow(X_mu)) {
          offset_mu[observed_y]
        } else {
          offset_mu
        },
        phylo_mu,
        re_sigma = re_sigma
      )
    } else if (has_zi) {
      zi_nbinom2_start(
        y, X_mu, X_sigma, X_zi, offset_mu, phylo_mu,
        re_mu = re_mu,
        re_sigma = re_sigma,
        sd_mu = sd_mu,
        sd_sigma = sd_sigma
      )
    } else if (include_missing_response) {
      nbinom2_start(
        y[observed_y],
        X_mu[observed_y, , drop = FALSE],
        X_sigma[observed_y, , drop = FALSE],
        if (length(offset_mu) == nrow(X_mu)) {
          offset_mu[observed_y]
        } else {
          offset_mu
        },
        re_mu = re_mu,
        re_sigma = re_sigma,
        phylo_mu = phylo_mu,
        sd_mu = sd_mu,
        sd_sigma = sd_sigma,
        sd_phylo = sd_phylo
      )
    } else {
      nbinom2_start(
        y,
        X_mu,
        X_sigma,
        offset_mu,
        re_mu = re_mu,
        re_sigma = re_sigma,
        phylo_mu = phylo_mu,
        sd_mu = sd_mu,
        sd_sigma = sd_sigma,
        sd_phylo = sd_phylo
      )
    },
    map = if (has_zi) {
      zi_nbinom2_map(
        phylo_mu = phylo_mu,
        re_mu = re_mu,
        re_sigma = re_sigma,
        sd_mu = sd_mu,
        sd_sigma = sd_sigma
      )
    } else {
      nbinom2_map(re_mu, phylo_mu, re_sigma, sd_mu, sd_phylo, sd_sigma)
    },
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (isTRUE(phylo_mu$has)) "u_phylo",
      if (isTRUE(phylo_mu2$has)) "u_phylo2",
      if (
        include_missing_predictor &&
          identical(missing_predictor$family, "gaussian")
      ) {
        "x_miss"
      }
    )
  )
  spec <- add_structured_mu2_parameters(spec, phylo_mu2, y)
  if (include_missing_predictor) {
    spec$start$beta_mi <- missing_predictor$beta_start
    if (identical(missing_predictor$family, "gaussian")) {
      spec$start$log_sigma_mi <- missing_predictor$log_sigma_start
      spec$start$x_miss <- missing_predictor$x_miss_start
    }
  }
  spec$missing_data <- if (include_missing_predictor) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = NA_real_,
      predictors = drm_missing_predictor_metadata(
        missing_predictor,
        original_row = which(keep)
      ),
      version = if (identical(missing_predictor$family, "gaussian")) {
        "MD-nbinom2-gaussian-mi"
      } else {
        "MD-nbinom2-mi"
      }
    )
  } else if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(spec$y),
      observed_y = observed_y,
      response_sentinel = 0
    )
  } else {
    NULL
  }
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response || include_missing_predictor) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}

drm_build_truncated_nbinom2_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_sd_dpar <- startsWith(dpars, "sd(")
  sd_mu_entries <- entries[is_sd_dpar]

  unsupported <- setdiff(dpars[!is_sd_dpar], c("mu", "sigma", "hu"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} models only support {.code mu}, optional {.code sigma}, and optional {.code hu}.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  if (sum(dpars == "mu") != 1L) {
    cli::cli_abort(
      "A {.fn truncated_nbinom2} model requires exactly one location formula."
    )
  }
  if (sum(dpars == "sigma") > 1L) {
    cli::cli_abort(
      "A {.fn truncated_nbinom2} model can have at most one overdispersion {.code sigma} formula."
    )
  }
  if (sum(dpars == "hu") > 1L) {
    cli::cli_abort(
      "A {.fn truncated_nbinom2} model can have at most one hurdle {.code hu} formula."
    )
  }

  mu_entry <- entries[[which(dpars == "mu")]]
  sigma_entry <- if (any(dpars == "sigma")) {
    entries[[which(dpars == "sigma")]]
  } else {
    default_dpar_entry("sigma", quote(1))
  }
  hu_entry <- if (any(dpars == "hu")) {
    entries[[which(dpars == "hu")]]
  } else {
    NULL
  }
  has_hu <- !is.null(hu_entry)

  if (is.na(mu_entry$response)) {
    cli::cli_abort(
      "The {.code mu} formula must include a response on the left-hand side."
    )
  }
  if (!is.null(hu_entry) && !is.na(hu_entry$response)) {
    cli::cli_abort(
      "The {.code hu} formula must be one-sided, for example {.code hu ~ survey_method}."
    )
  }
  if (is_mvbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand is only available for two-response Gaussian models.",
      "x" = "{.fn truncated_nbinom2} models currently support one positive-count response."
    ))
  }
  if (is_cbind_lhs(mu_entry$lhs)) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} models require a single positive-count response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} is planned for beta-binomial models, not zero-truncated count models."
    ))
  }

  meta <- extract_meta_known_v(mu_entry$rhs)
  if (!is.null(meta$V)) {
    cli::cli_abort(c(
      "{.fn meta_V} is not implemented for {.fn truncated_nbinom2} models.",
      "i" = "Use {.code family = gaussian()} for Gaussian meta-analysis with known sampling covariance."
    ))
  }
  mu_entry$rhs <- meta$rhs
  hu_relmat <- list(rhs = NULL, term = NULL)
  if (!is.null(hu_entry)) {
    hu_relmat <- extract_gaussian_mu_known_term(
      hu_entry,
      "relmat",
      dpar = "hu"
    )
    if (!is.null(hu_relmat$term)) {
      hu_relmat$term$dpars <- "hu"
    }
    hu_entry$rhs <- hu_relmat$rhs
    validate_truncated_nbinom2_relmat_hu_structured_term(hu_relmat$term)
  }

  mu_re <- extract_random_mu_terms(mu_entry$rhs, mu_entry$dpar)
  mu_entry$rhs <- mu_re$rhs
  validate_truncated_nbinom2_mu_random_terms(
    mu_re$terms,
    has_hu = has_hu,
    allow_hurdle_intercept = has_hu,
    allow_hurdle_slope = has_hu && length(sd_mu_entries) > 0L
  )
  if (length(sd_mu_entries) > 0L) {
    if (include_missing_response) {
      cli::cli_abort(
        "Truncated NB2 random-effect SD regression currently requires complete responses."
      )
    }
    if (
      length(sd_mu_entries) != 1L ||
        length(mu_re$terms) != 1L ||
        !mu_re$terms[[1L]]$type %in% c("intercept", "slope")
    ) {
      cli::cli_abort(c(
        "Random-effect scale formulae for the first truncated NB2 SD slice require one ordinary {.code mu} intercept or one independent {.code mu} slope with a matching {.code sd()} target.",
        "i" = "Remove additional random-effect terms and target one coefficient with {.code sd(group, coef = \"x\") ~ predictors}."
      ))
    }
  }
  sigma_re <- extract_random_sigma_terms(sigma_entry$rhs, "sigma")
  sigma_entry$rhs <- sigma_re$rhs
  validate_truncated_nbinom2_sigma_random_terms(sigma_re$terms)
  if (
    has_hu && length(sd_mu_entries) > 0L &&
      (length(sigma_re$terms) > 0L || !is.null(hu_relmat$term))
  ) {
    cli::cli_abort(c(
      "Hurdle NB2 direct {.code sd()} regression currently supports one ordinary positive-count location coefficient only.",
      "i" = "Remove overdispersion random effects and structured hurdle effects while using {.code sd(group) ~ predictors}."
    ))
  }

  for (entry in c(
    list(mu_entry, sigma_entry),
    if (!is.null(hu_entry)) list(hu_entry)
  )) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }
  for (entry in sd_mu_entries) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }

  f_mu <- drm_entry_formula(mu_entry, response = TRUE)
  f_sigma <- drm_entry_formula(sigma_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_hu <- if (!is.null(hu_entry)) {
    drm_entry_formula(hu_entry, response = FALSE)
  } else {
    NULL
  }
  vars <- unique(c(
    all.vars(f_mu),
    all.vars(f_sigma),
    if (!is.null(f_hu)) all.vars(f_hu),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    vapply(sd_mu_entries, function(entry) parse_sd_lhs(entry$lhs)$group,
           character(1)),
    structured_mu_vars(hu_relmat$term),
    random_effect_vars(mu_re$terms)
  ))
  if (include_missing_response) {
    vars <- setdiff(vars, all.vars(f_mu[[2L]]))
  }
  if (length(vars) > 0L) {
    keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  } else {
    keep <- rep(TRUE, nrow(data))
  }
  data_model <- data[keep, , drop = FALSE]
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  mf_mu <- stats::model.frame(
    f_mu,
    data = data_model,
    na.action = if (include_missing_response) stats::na.pass else stats::na.omit
  )
  mf_sigma <- stats::model.frame(
    f_sigma,
    data = data_model,
    na.action = stats::na.omit
  )
  mf_hu <- if (!is.null(f_hu)) {
    stats::model.frame(f_hu, data = data_model, na.action = stats::na.omit)
  } else {
    NULL
  }
  aligned <- drm_apply_model_frame_rows(
    frames = list(mu = mf_mu, sigma = mf_sigma, hu = mf_hu),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "truncated or hurdle nbinom2"
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  y <- stats::model.response(mf_mu)
  drm_reject_factor_response(y, mu_entry$response, "Zero-truncated NB2")

  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  observed_y <- !is.na(y)
  if (!include_missing_response && !all(observed_y)) {
    cli::cli_abort(
      "Internal complete-case filter left a missing truncated NB2 response."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "At least one observed truncated NB2 response is required for fitting."
    )
  }
  count_tolerance <- sqrt(.Machine$double.eps)
  y_obs <- y[observed_y]
  invalid_count <- !all(is.finite(y_obs)) ||
    any(abs(y_obs - round(y_obs)) > count_tolerance)
  invalid_truncated <- invalid_count || any(y_obs <= 0)
  invalid_hurdle <- invalid_count || any(y_obs < 0)
  if ((!has_hu && invalid_truncated) || (has_hu && invalid_hurdle)) {
    cli::cli_abort(c(
      if (has_hu) {
        "{.fn truncated_nbinom2} hurdle models require non-negative integer count response values."
      } else {
        "{.fn truncated_nbinom2} models require positive integer count response values."
      },
      "x" = if (has_hu) {
        "The response {.val {mu_entry$response}} contains negative, non-integer, or non-finite values after missing-row filtering."
      } else {
        "The response {.val {mu_entry$response}} contains zero, negative, non-integer, or non-finite values after missing-row filtering."
      }
    ))
  }
  if (has_hu && !any(y_obs > 0)) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} hurdle models need at least one positive count after missing-row filtering.",
      "x" = "The positive-count NB2 component cannot be estimated from all-zero responses."
    ))
  }
  response_sentinel <- if (has_hu) 0L else 1L
  if (include_missing_response && !all(observed_y)) {
    y[!observed_y] <- response_sentinel
  }

  X_mu <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu)),
    mf_mu
  )
  X_sigma <- stats::model.matrix(stats::terms(mf_sigma), mf_sigma)
  drm_abort_if_nonfinite_fit_design(X_mu, dpar = "mu", family = "truncated_nbinom2")
  drm_abort_if_nonfinite_fit_design(X_sigma, dpar = "sigma", family = "truncated_nbinom2")
  X_hu <- if (!is.null(mf_hu)) {
    stats::model.matrix(stats::terms(mf_hu), mf_hu)
  } else {
    NULL
  }
  if (nrow(X_sigma) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in truncated_nbinom2 model.")
  }
  if (!is.null(X_hu) && nrow(X_hu) != length(y)) {
    cli::cli_abort("Internal model-frame mismatch in hurdle nbinom2 model.")
  }
  if (!is.null(X_hu) && ncol(X_hu) == 0L) {
    cli::cli_abort(c(
      "Cannot fit a zero-column {.code hu} formula in a hurdle nbinom2 model.",
      "i" = "Use a formula with an intercept or predictors, such as {.code hu ~ 1} or {.code hu ~ survey_method}."
    ))
  }
  re_mu <- build_random_mu_structure(mu_re$terms, data_model)
  phylo_mu <- build_structured_mu_structure(hu_relmat$term, data_model, env)
  sd_mu_targets <- drm_scalar_sd_mu_targets(
    sd_mu_entries,
    mu_re$terms,
    re_mu,
    family_label = "truncated NB2",
    allow_slopes = TRUE
  )
  sd_mu <- build_sd_mu_structure(sd_mu_entries, sd_mu_targets, re_mu, data_model)
  if (has_hu && length(sd_mu_entries) > 0L) {
    sd_dpar <- sd_mu$dpars[[1L]]
    sd_group <- sd_mu$group[[sd_dpar]]
    positive_groups <- unique(as.character(data_model[[sd_group]][y > 0]))
    positive_rows <- match(
      positive_groups,
      sd_mu$group_levels_list[[sd_dpar]]
    )
    if (anyNA(positive_rows)) {
      cli::cli_abort(
        "Internal error: failed to align positive-count groups with the hurdle SD design."
      )
    }
    positive_sd_design <- sd_mu$X_list[[sd_dpar]][
      positive_rows, , drop = FALSE
    ]
    if (qr(positive_sd_design)$rank < ncol(positive_sd_design)) {
      cli::cli_abort(c(
        "Hurdle NB2 direct {.code sd()} regression requires a full-rank SD design across groups with positive counts.",
        "i" = "All-zero groups inform {.code hu} but provide no information about the count-side random-effect SD."
      ))
    }
  }
  start <- if (has_hu && include_missing_response) {
      hurdle_nbinom2_start(
      y[observed_y],
      X_mu[observed_y, , drop = FALSE],
      X_sigma[observed_y, , drop = FALSE],
      X_hu[observed_y, , drop = FALSE],
      phylo_mu = phylo_mu,
      re_mu = re_mu,
      sd_mu = sd_mu
    )
  } else if (has_hu) {
    hurdle_nbinom2_start(
      y, X_mu, X_sigma, X_hu,
      phylo_mu = phylo_mu,
      re_mu = re_mu,
      sd_mu = sd_mu
    )
  } else if (include_missing_response) {
    truncated_nbinom2_start(
      y[observed_y],
      X_mu[observed_y, , drop = FALSE],
      X_sigma[observed_y, , drop = FALSE],
      re_mu = re_mu,
      sd_mu = sd_mu
    )
  } else {
    truncated_nbinom2_start(y, X_mu, X_sigma, re_mu = re_mu, sd_mu = sd_mu)
  }
  missing_data <- if (include_missing_response) {
    new_drm_missing_data(
      control = missing,
      original_row = which(keep),
      model_row = seq_along(y),
      observed_y = observed_y,
      response_sentinel = response_sentinel,
      version = if (has_hu) {
        "MR-T6-hurdle-nbinom2"
      } else {
        "MR-T5-truncated-nbinom2"
      }
    )
  } else {
    NULL
  }

  spec <- list(
    model_type = if (has_hu) "hurdle_nbinom2" else "truncated_nbinom2",
    y = as.numeric(y),
    weights = weights_model,
    V_known = rep(0, length(y)),
    V_known_diag = rep(0, length(y)),
    V_known_type = "none",
    has_known_v = FALSE,
    X = if (has_hu) {
      list(mu = X_mu, sigma = X_sigma, hu = X_hu)
    } else {
      list(mu = X_mu, sigma = X_sigma)
    },
    terms = if (has_hu) {
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        sigma = stats::terms(mf_sigma),
        hu = stats::terms(mf_hu)
      )
    } else {
      list(
        mu = stats::delete.response(stats::terms(mf_mu)),
        sigma = stats::terms(mf_sigma)
      )
    },
    model_frame = if (has_hu) {
      list(mu = mf_mu, sigma = mf_sigma, hu = mf_hu)
    } else {
      list(mu = mf_mu, sigma = mf_sigma)
    },
    random = list(
      mu = re_mu,
      sigma = empty_random_sigma_structure(nrow(data_model))
    ),
    random_scale = list(
      mu = sd_mu,
      phylo = empty_sd_phylo_structure()
    ),
    structured = list(phylo_mu = phylo_mu),
    missing_data = missing_data,
    data = data_model,
    variables = vars,
    keep = keep,
    dpars = if (has_hu) {
      c("mu", "sigma", "hu", sd_mu$dpars)
    } else {
      c("mu", "sigma", sd_mu$dpars)
    },
    start = start,
    map = if (has_hu) {
      hurdle_nbinom2_map(phylo_mu = phylo_mu, re_mu = re_mu, sd_mu = sd_mu)
    } else {
      truncated_nbinom2_map(re_mu, sd_mu)
    },
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- if (include_missing_response) {
    spec$missing_data$counts$likelihood_rows
  } else {
    length(spec$y)
  }
  spec
}


drm_build_biv_gaussian_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control(),
  require_complete_pair = FALSE,
  response_family_label = "bivariate Gaussian"
) {
  missing <- drm_parse_missing_control(missing)
  include_missing_response <- identical(missing$response, "include")

  entries <- expand_biv_mvbind_entries(formula$entries)
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  is_corpair_dpar <- vapply(
    entries,
    function(entry) is.list(entry$corpair),
    logical(1L)
  )
  corpair_entries <- entries[is_corpair_dpar]
  entries <- entries[!is_corpair_dpar]
  dpars <- dpars[!is_corpair_dpar]
  is_sd_mu_dpar <- startsWith(dpars, "sd1(") | startsWith(dpars, "sd2(")
  is_sd_phylo_dpar <- startsWith(dpars, "sd_phylo1(") |
    startsWith(dpars, "sd_phylo2(")
  is_sd_dpar <- is_sd_mu_dpar | is_sd_phylo_dpar
  allowed <- c("mu1", "mu2", "sigma1", "sigma2", "rho12")
  unsupported <- setdiff(dpars[!is_sd_dpar], allowed)
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn biv_gaussian} models only support {.code mu1}, {.code mu2}, {.code sigma1}, {.code sigma2}, {.code rho12}, bivariate ordinary location random-effect SD formulas {.code sd1(group)} / {.code sd2(group)}, bivariate phylogenetic location random-effect SD formulas {.code sd_phylo1(group)} / {.code sd_phylo2(group)}, and the first ordinary or phylogenetic location-location {.fn corpair} formulas.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  for (required in c("mu1", "mu2")) {
    if (sum(dpars == required) != 1L) {
      cli::cli_abort(
        "{.fn biv_gaussian} requires exactly one {.code {required}} formula."
      )
    }
  }
  for (optional in c("sigma1", "sigma2", "rho12")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "{.fn biv_gaussian} can have at most one {.code {optional}} formula."
      )
    }
  }
  sd_mu_entries <- if (any(is_sd_mu_dpar)) {
    entries[is_sd_mu_dpar]
  } else {
    list()
  }
  sd_phylo_entries <- if (any(is_sd_phylo_dpar)) {
    entries[is_sd_phylo_dpar]
  } else {
    list()
  }

  mu1_entry <- entries[[which(dpars == "mu1")]]
  mu2_entry <- entries[[which(dpars == "mu2")]]
  sigma1_entry <- if (any(dpars == "sigma1")) {
    entries[[which(dpars == "sigma1")]]
  } else {
    default_dpar_entry("sigma1", quote(1))
  }
  sigma2_entry <- if (any(dpars == "sigma2")) {
    entries[[which(dpars == "sigma2")]]
  } else {
    default_dpar_entry("sigma2", quote(1))
  }
  rho12_entry <- if (any(dpars == "rho12")) {
    entries[[which(dpars == "rho12")]]
  } else {
    default_dpar_entry("rho12", quote(1))
  }

  if (is.na(mu1_entry$response) || is.na(mu2_entry$response)) {
    cli::cli_abort(
      "{.code mu1} and {.code mu2} formulas must include responses on the left-hand side."
    )
  }

  meta_mu1 <- extract_meta_known_v(mu1_entry$rhs)
  meta_mu2 <- extract_meta_known_v(mu2_entry$rhs)
  if (!is.null(meta_mu1$V) && !is.null(meta_mu2$V)) {
    cli::cli_abort(c(
      "Only one {.fn meta_V} term is supported in a bivariate model.",
      "i" = "{.fn meta_V} is a model-level known-covariance marker even if it appears in a location formula."
    ))
  }
  mu1_entry$rhs <- meta_mu1$rhs
  mu2_entry$rhs <- meta_mu2$rhs
  meta <- if (!is.null(meta_mu1$V)) meta_mu1 else meta_mu2

  structured_q4_terms <- list(
    phylo = detect_biv_phylo_q4_terms(
      mu1_entry,
      mu2_entry,
      sigma1_entry,
      sigma2_entry
    ),
    spatial = detect_biv_spatial_q4_terms(
      mu1_entry,
      mu2_entry,
      sigma1_entry,
      sigma2_entry
    ),
    animal = detect_biv_known_q4_terms(
      mu1_entry,
      mu2_entry,
      sigma1_entry,
      sigma2_entry,
      "animal"
    ),
    relmat = detect_biv_known_q4_terms(
      mu1_entry,
      mu2_entry,
      sigma1_entry,
      sigma2_entry,
      "relmat"
    )
  )
  active_structured_q4 <- names(structured_q4_terms)[
    vapply(structured_q4_terms, `[[`, logical(1L), "has")
  ]
  if (length(active_structured_q4) > 1L) {
    cli::cli_abort(c(
      "Bivariate q=4 structured location-scale blocks can use one structured source at a time.",
      "x" = "Structured q=4 sources supplied: {.val {active_structured_q4}}.",
      "i" = "Fit one of {.fn phylo}, {.fn spatial}, {.fn animal}, or {.fn relmat} first; combined structural layers need separate identifiability checks."
    ))
  }

  phylo_mu_terms <- NULL
  spatial_mu_terms <- NULL
  animal_mu_terms <- NULL
  relmat_mu_terms <- NULL
  if (length(active_structured_q4) == 1L) {
    q4_marker <- active_structured_q4[[1L]]
    q4_terms <- structured_q4_terms[[q4_marker]]
    if (identical(q4_marker, "phylo") && length(sd_phylo_entries) > 0L) {
      cli::cli_abort(c(
        "Do not combine bivariate {.fn sd_phylo1} / {.fn sd_phylo2} formulas with a phylogenetic q=4 location-scale block.",
        "x" = "The matching labelled {.fn phylo} terms across {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2} already define a Family A q=4 covariance block.",
        "i" = "Use bivariate {.fn sd_phylo1} / {.fn sd_phylo2} only with matching phylogenetic location terms in {.code mu1} and {.code mu2}."
      ))
    }
    mu1_entry$rhs <- remove_structured_marker_terms(mu1_entry$rhs, q4_marker)
    mu2_entry$rhs <- remove_structured_marker_terms(mu2_entry$rhs, q4_marker)
    sigma1_entry$rhs <- remove_structured_marker_terms(
      sigma1_entry$rhs,
      q4_marker
    )
    sigma2_entry$rhs <- remove_structured_marker_terms(
      sigma2_entry$rhs,
      q4_marker
    )
    q4_mu_terms <- list(
      mu1 = list(rhs = mu1_entry$rhs, term = NULL),
      mu2 = list(rhs = mu2_entry$rhs, term = NULL),
      term = q4_terms$term
    )
    phylo_mu_terms <- if (identical(q4_marker, "phylo")) {
      q4_mu_terms
    } else {
      list(
        mu1 = list(rhs = mu1_entry$rhs, term = NULL),
        mu2 = list(rhs = mu2_entry$rhs, term = NULL),
        term = NULL
      )
    }
    spatial_mu_terms <- if (identical(q4_marker, "spatial")) {
      q4_mu_terms
    } else {
      list(
        mu1 = list(rhs = mu1_entry$rhs, term = NULL),
        mu2 = list(rhs = mu2_entry$rhs, term = NULL),
        term = NULL
      )
    }
    animal_mu_terms <- if (identical(q4_marker, "animal")) {
      q4_mu_terms
    } else {
      list(
        mu1 = list(rhs = mu1_entry$rhs, term = NULL),
        mu2 = list(rhs = mu2_entry$rhs, term = NULL),
        term = NULL
      )
    }
    relmat_mu_terms <- if (identical(q4_marker, "relmat")) {
      q4_mu_terms
    } else {
      list(
        mu1 = list(rhs = mu1_entry$rhs, term = NULL),
        mu2 = list(rhs = mu2_entry$rhs, term = NULL),
        term = NULL
      )
    }
  }

  if (is.null(spatial_mu_terms)) {
    spatial_mu_terms <- guard_biv_spatial_mu_terms(mu1_entry, mu2_entry)
    mu1_entry$rhs <- spatial_mu_terms$mu1$rhs
    mu2_entry$rhs <- spatial_mu_terms$mu2$rhs
  }
  if (is.null(phylo_mu_terms)) {
    phylo_mu_terms <- guard_biv_phylo_mu_terms(mu1_entry, mu2_entry)
    mu1_entry$rhs <- phylo_mu_terms$mu1$rhs
    mu2_entry$rhs <- phylo_mu_terms$mu2$rhs
  }
  if (is.null(animal_mu_terms)) {
    animal_mu_terms <- guard_biv_known_mu_terms(mu1_entry, mu2_entry, "animal")
    mu1_entry$rhs <- animal_mu_terms$mu1$rhs
    mu2_entry$rhs <- animal_mu_terms$mu2$rhs
  }
  if (is.null(relmat_mu_terms)) {
    relmat_mu_terms <- guard_biv_known_mu_terms(mu1_entry, mu2_entry, "relmat")
    mu1_entry$rhs <- relmat_mu_terms$mu1$rhs
    mu2_entry$rhs <- relmat_mu_terms$mu2$rhs
  }

  active_structured_mu <- list(
    spatial = spatial_mu_terms$term,
    phylo = phylo_mu_terms$term,
    animal = animal_mu_terms$term,
    relmat = relmat_mu_terms$term
  )
  active_structured_mu <- names(active_structured_mu)[
    !vapply(active_structured_mu, is.null, logical(1L))
  ]
  if (length(active_structured_mu) > 1L) {
    cli::cli_abort(c(
      "Bivariate Gaussian models can use one structured location-covariance source at a time.",
      "x" = "Structured sources supplied: {.val {active_structured_mu}}.",
      "i" = "Fit one matched structured block at a time; combined phylogenetic, spatial, animal, or relatedness covariance layers need a separate identifiability design."
    ))
  }
  structured_mu_terms <- if (!is.null(spatial_mu_terms$term)) {
    spatial_mu_terms
  } else if (!is.null(phylo_mu_terms$term)) {
    phylo_mu_terms
  } else if (!is.null(animal_mu_terms$term)) {
    animal_mu_terms
  } else {
    relmat_mu_terms
  }

  mu1_re <- extract_random_mu_terms(mu1_entry$rhs, "mu1")
  mu1_entry$rhs <- mu1_re$rhs
  mu2_re <- extract_random_mu_terms(mu2_entry$rhs, "mu2")
  mu2_entry$rhs <- mu2_re$rhs
  sigma1_re <- extract_random_sigma_terms(sigma1_entry$rhs, "sigma1")
  sigma1_entry$rhs <- sigma1_re$rhs
  sigma2_re <- extract_random_sigma_terms(sigma2_entry$rhs, "sigma2")
  sigma2_entry$rhs <- sigma2_re$rhs
  q4_covariance_blocks <- detect_biv_q4_covariance_blocks(
    mu1_re$terms,
    mu2_re$terms,
    sigma1_re$terms,
    sigma2_re$terms
  )
  mu_qgt2_covariance_blocks <- if (length(q4_covariance_blocks) > 0L) {
    list()
  } else {
    detect_biv_mu_qgt2_covariance_blocks(
      mu1_re$terms,
      mu2_re$terms
    )
  }
  reject_biv_sd_mu_q4_mixture(sd_mu_entries, q4_covariance_blocks)
  if (
    !is.null(meta$V) &&
      (length(mu1_re$terms) > 0L ||
        length(mu2_re$terms) > 0L ||
        length(sigma1_re$terms) > 0L ||
        length(sigma2_re$terms) > 0L ||
        !is.null(structured_mu_terms$term))
  ) {
    cli::cli_abort(c(
      "Bivariate Gaussian random effects cannot yet be combined with {.fn meta_V}.",
      "i" = "Fit bivariate group-level covariance blocks without known sampling covariance first."
    ))
  }
  if (length(q4_covariance_blocks) == 0L) {
    reject_biv_cross_parameter_label_reuse(
      mu1_re$terms,
      mu2_re$terms,
      sigma1_re$terms,
      sigma2_re$terms
    )
  }
  active_qgt2_covariance_blocks <- c(
    q4_covariance_blocks,
    mu_qgt2_covariance_blocks
  )
  active_mu1_terms <- remove_biv_q4_terms(
    mu1_re$terms,
    active_qgt2_covariance_blocks
  )
  active_mu2_terms <- remove_biv_q4_terms(
    mu2_re$terms,
    active_qgt2_covariance_blocks
  )
  active_sigma1_terms <- remove_biv_q4_terms(
    sigma1_re$terms,
    q4_covariance_blocks
  )
  active_sigma2_terms <- remove_biv_q4_terms(
    sigma2_re$terms,
    q4_covariance_blocks
  )

  for (entry in list(
    mu1_entry,
    mu2_entry,
    sigma1_entry,
    sigma2_entry,
    rho12_entry
  )) {
    drm_reject_phase1_terms(entry$rhs, entry$dpar)
  }
  for (sd_mu_entry in sd_mu_entries) {
    drm_reject_phase1_terms(sd_mu_entry$rhs, sd_mu_entry$dpar)
  }
  for (sd_phylo_entry in sd_phylo_entries) {
    drm_reject_phase1_terms(sd_phylo_entry$rhs, sd_phylo_entry$dpar)
  }

  f_mu1 <- drm_entry_formula(mu1_entry, response = TRUE)
  f_mu2 <- drm_entry_formula(mu2_entry, response = TRUE)
  f_sigma1 <- drm_entry_formula(sigma1_entry, response = FALSE)
  f_sigma2 <- drm_entry_formula(sigma2_entry, response = FALSE)
  f_rho12 <- drm_entry_formula(rho12_entry, response = FALSE)
  f_sd_mu <- lapply(sd_mu_entries, drm_entry_formula, response = FALSE)
  f_sd_phylo <- lapply(sd_phylo_entries, drm_entry_formula, response = FALSE)
  f_corpair <- lapply(corpair_entries, drm_entry_formula, response = FALSE)
  mu1_model_vars <- if (include_missing_response) {
    all.vars(stats::delete.response(stats::terms(f_mu1)))
  } else {
    all.vars(f_mu1)
  }
  mu2_model_vars <- if (include_missing_response) {
    all.vars(stats::delete.response(stats::terms(f_mu2)))
  } else {
    all.vars(f_mu2)
  }
  sd_mu_groups <- vapply(
    sd_mu_entries,
    function(entry) parse_sd_lhs(entry$lhs)$group,
    character(1L)
  )
  sd_phylo_groups <- vapply(
    sd_phylo_entries,
    function(entry) parse_sd_lhs(entry$lhs)$group,
    character(1L)
  )
  corpair_groups <- vapply(
    corpair_entries,
    function(entry) entry$corpair$group,
    character(1L)
  )

  vars <- unique(c(
    mu1_model_vars,
    mu2_model_vars,
    all.vars(f_sigma1),
    all.vars(f_sigma2),
    all.vars(f_rho12),
    unlist(lapply(f_sd_mu, all.vars), use.names = FALSE),
    unlist(lapply(f_sd_phylo, all.vars), use.names = FALSE),
    unlist(lapply(f_corpair, all.vars), use.names = FALSE),
    structured_mu_vars(structured_mu_terms$term),
    sd_mu_groups,
    sd_phylo_groups,
    corpair_groups,
    random_effect_vars(mu1_re$terms),
    random_effect_vars(mu2_re$terms),
    random_effect_vars(sigma1_re$terms),
    random_effect_vars(sigma2_re$terms)
  ))
  keep <- stats::complete.cases(drm_subset_model_columns(data, vars))
  if (include_missing_response && any(!keep)) {
    cli::cli_abort(c(
      "Missing predictors, grouping variables, or structured-effect inputs are not supported when partial response pairs are kept.",
      "i" = "Use complete predictors with {.code missing = miss_control(response = \"include\")}, or keep the default complete-case response policy."
    ))
  }
  drm_warn_phylo_species_not_in_tree(
    data,
    phylo_mu_terms$term,
    env,
    rows = keep,
    response = c(mu1_entry$response, mu2_entry$response),
    drop_missing_response = !isTRUE(include_missing_response)
  )
  data_model <- data[keep, , drop = FALSE]
  V_known_full <- evaluate_biv_known_v(meta$V, data, env)
  V_known <- subset_biv_known_v(V_known_full, keep)
  weights_model <- subset_likelihood_weights(
    weights,
    keep,
    nrow(data),
    sum(keep)
  )

  model_na_action <- if (include_missing_response) {
    stats::na.pass
  } else {
    stats::na.omit
  }

  mf_mu1 <- stats::model.frame(
    f_mu1,
    data = data_model,
    na.action = model_na_action
  )
  mf_mu2 <- stats::model.frame(
    f_mu2,
    data = data_model,
    na.action = model_na_action
  )
  mf_sigma1 <- stats::model.frame(
    f_sigma1,
    data = data_model,
    na.action = model_na_action
  )
  mf_sigma2 <- stats::model.frame(
    f_sigma2,
    data = data_model,
    na.action = model_na_action
  )
  mf_rho12 <- stats::model.frame(
    f_rho12,
    data = data_model,
    na.action = model_na_action
  )
  aligned <- drm_apply_model_frame_rows(
    frames = list(
      mu1 = mf_mu1,
      mu2 = mf_mu2,
      sigma1 = mf_sigma1,
      sigma2 = mf_sigma2,
      rho12 = mf_rho12
    ),
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = "bivariate Gaussian",
    V_known = V_known,
    biv = TRUE
  )
  data_model <- aligned$data_model
  weights_model <- aligned$weights_model
  keep <- aligned$keep
  V_known <- aligned$V_known

  y1_raw <- stats::model.response(mf_mu1)
  y2_raw <- stats::model.response(mf_mu2)
  drm_reject_factor_response(y1_raw, mu1_entry$response, response_family_label)
  drm_reject_factor_response(y2_raw, mu2_entry$response, response_family_label)
  observed_y1 <- !is.na(y1_raw)
  observed_y2 <- !is.na(y2_raw)
  if (!include_missing_response && any(!observed_y1 | !observed_y2)) {
    cli::cli_abort("Internal bivariate Gaussian complete-case filtering error.")
  }
  if (require_complete_pair && !any(observed_y1 & observed_y2)) {
    cli::cli_abort("At least one complete response pair is required to estimate {.code rho12}.")
  }
  if (!any(observed_y1 | observed_y2)) {
    cli::cli_abort(
      "No observations with at least one observed response remain after applying bivariate response missingness rules."
    )
  }
  response_sentinel <- if (include_missing_response) {
    drm_missing_response_sentinel()
  } else {
    NA_real_
  }
  y1 <- as.numeric(y1_raw)
  y2 <- as.numeric(y2_raw)
  if (include_missing_response) {
    y1[!observed_y1] <- response_sentinel
    y2[!observed_y2] <- response_sentinel
  }
  if (!all(is.finite(y1[observed_y1]))) {
    cli::cli_abort(c(
      "Gaussian models require finite observed response values.",
      "x" = "Non-finite values are in {.code y1}."
    ))
  }
  if (!all(is.finite(y2[observed_y2]))) {
    cli::cli_abort(c(
      "Gaussian models require finite observed response values.",
      "x" = "Non-finite values are in {.code y2}."
    ))
  }
  if (
    include_missing_response &&
      identical(V_known$type, "matrix") &&
      any(!observed_y1 | !observed_y2)
  ) {
    cli::cli_abort(c(
      "Bivariate response-missingness masks are not implemented for dense known sampling covariance matrices in MD2.",
      "i" = "Use complete response pairs with {.fn meta_V}, or fit the independent-observation bivariate Gaussian slice first."
    ))
  }
  X_mu1 <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu1)),
    mf_mu1
  )
  X_mu2 <- stats::model.matrix(
    stats::delete.response(stats::terms(mf_mu2)),
    mf_mu2
  )
  X_sigma1 <- stats::model.matrix(stats::terms(mf_sigma1), mf_sigma1)
  X_sigma2 <- stats::model.matrix(stats::terms(mf_sigma2), mf_sigma2)
  X_rho12 <- stats::model.matrix(stats::terms(mf_rho12), mf_rho12)
  drm_abort_if_nonfinite_fit_design(X_mu1, dpar = "mu1")
  drm_abort_if_nonfinite_fit_design(X_mu2, dpar = "mu2")
  drm_abort_if_nonfinite_fit_design(X_sigma1, dpar = "sigma1")
  drm_abort_if_nonfinite_fit_design(X_sigma2, dpar = "sigma2")
  drm_abort_if_nonfinite_fit_design(X_rho12, dpar = "rho12")
  if (include_missing_response) {
    drm_warn_weak_biv_rho12_identifiability(
      complete_pairs = sum(observed_y1 & observed_y2),
      rho12_parameter_count = ncol(X_rho12)
    )
  }
  re_mu_registry <- build_biv_mu_random_structure(
    mu1_re$terms,
    mu2_re$terms,
    data_model
  )
  re_sigma_registry <- build_biv_sigma_random_structure(
    sigma1_re$terms,
    sigma2_re$terms,
    data_model,
    allow_qgt2 = length(q4_covariance_blocks) > 0L
  )
  re_mu <- build_biv_mu_random_structure(
    active_mu1_terms,
    active_mu2_terms,
    data_model
  )
  phylo_mu <- build_structured_mu_structure(
    structured_mu_terms$term,
    data_model,
    env
  )
  re_mu$cor_model <- build_biv_mu_corpair_model(
    corpair_entries,
    f_corpair,
    re_mu,
    phylo_mu,
    data_model
  )
  sd_mu_targets <- parse_biv_sd_mu_entries(sd_mu_entries, re_mu)
  re_sigma <- build_biv_sigma_random_structure(
    active_sigma1_terms,
    active_sigma2_terms,
    data_model
  )
  sd_mu <- build_sd_mu_structure(
    sd_mu_entries,
    sd_mu_targets,
    re_mu,
    data_model
  )
  sd_phylo_targets <- parse_biv_sd_phylo_entries(
    sd_phylo_entries,
    phylo_mu
  )
  if (
    isTRUE(corpair_model_is_phylogenetic(re_mu$cor_model)) &&
      length(sd_phylo_entries) > 0L
  ) {
    cli::cli_abort(c(
      "Do not combine phylogenetic {.fn corpair} regression with bivariate {.fn sd_phylo1} / {.fn sd_phylo2} formulas in this phase.",
      "x" = "{.fn corpair} changes the phylogenetic location-location correlation surface, while {.fn sd_phylo1} / {.fn sd_phylo2} model direct location random-effect SD surfaces.",
      "i" = "Fit the predictor-dependent phylogenetic correlation route first with constant phylogenetic SDs."
    ))
  }
  sd_phylo <- build_sd_phylo_structure(
    sd_phylo_entries,
    sd_phylo_targets,
    phylo_mu,
    data_model
  )
  re_mu_sigma <- build_mu_sigma_random_covariance(re_mu, re_sigma)
  validate_biv_random_covariance_surface(re_mu, re_sigma, re_mu_sigma)
  re_cov_blocks <- build_labelled_covariance_block_registry(
    re_mu,
    re_sigma,
    re_mu_sigma,
    q4_blocks = q4_covariance_blocks,
    mu_qgt2_blocks = mu_qgt2_covariance_blocks,
    re_mu_full = re_mu_registry,
    re_sigma_full = re_sigma_registry
  )

  n <- length(y1)
  if (n == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying bivariate model missingness rules."
    )
  }
  if (!all(c(length(y2), nrow(X_sigma1), nrow(X_sigma2), nrow(X_rho12)) == n)) {
    cli::cli_abort("Internal model-frame mismatch in bivariate Gaussian model.")
  }

  start <- biv_gaussian_start(
    y1,
    y2,
    X_mu1,
    X_mu2,
    X_sigma1,
    X_sigma2,
    X_rho12,
    V_known_diag = V_known$diag,
    re_mu = re_mu,
    re_sigma = re_sigma,
    re_mu_sigma = re_mu_sigma,
    phylo_mu = phylo_mu,
    sd_mu = sd_mu,
    sd_phylo = sd_phylo,
    re_cov_blocks = re_cov_blocks,
    observed_y1 = observed_y1,
    observed_y2 = observed_y2
  )
  missing_data <- new_drm_biv_missing_data(
    control = missing,
    original_row = which(keep),
    model_row = seq_along(y1),
    observed_y1 = observed_y1,
    observed_y2 = observed_y2,
    response_sentinel = response_sentinel
  )

  spec <- list(
    model_type = "biv_gaussian",
    y1 = as.numeric(y1),
    y2 = as.numeric(y2),
    weights = weights_model,
    V_known = V_known$V,
    V_known_diag = V_known$diag,
    V_known_type = V_known$type,
    has_known_v = !is.null(meta$V),
    X = c(
      list(
        mu1 = X_mu1,
        mu2 = X_mu2,
        sigma1 = X_sigma1,
        sigma2 = X_sigma2,
        rho12 = X_rho12
      ),
      sd_mu$X_list,
      sd_phylo$X_list,
      re_mu$cor_model$X_list
    ),
    terms = c(
      list(
        mu1 = stats::delete.response(stats::terms(mf_mu1)),
        mu2 = stats::delete.response(stats::terms(mf_mu2)),
        sigma1 = stats::terms(mf_sigma1),
        sigma2 = stats::terms(mf_sigma2),
        rho12 = stats::terms(mf_rho12)
      ),
      sd_mu$terms_list,
      sd_phylo$terms_list,
      re_mu$cor_model$terms_list
    ),
    model_frame = c(
      list(
        mu1 = mf_mu1,
        mu2 = mf_mu2,
        sigma1 = mf_sigma1,
        sigma2 = mf_sigma2,
        rho12 = mf_rho12
      ),
      sd_mu$model_frame_list,
      sd_phylo$model_frame_list,
      re_mu$cor_model$model_frame_list
    ),
    data = data_model,
    random = list(
      mu = re_mu,
      sigma = re_sigma,
      mu_sigma = re_mu_sigma,
      covariance_blocks = re_cov_blocks
    ),
    random_scale = list(mu = sd_mu, phylo = sd_phylo),
    structured = list(phylo_mu = phylo_mu),
    variables = vars,
    keep = keep,
    missing_data = missing_data,
    dpars = c(
      "mu1",
      "mu2",
      "sigma1",
      "sigma2",
      "rho12",
      sd_mu$dpars,
      sd_phylo$dpars,
      re_mu$cor_model$dpars
    ),
    start = start,
    map = biv_gaussian_map(
      re_mu,
      re_sigma,
      re_mu_sigma,
      phylo_mu,
      sd_mu,
      sd_phylo
    ),
    random_names = c(
      if (re_mu$n_re > 0L) "u_mu",
      if (re_sigma$n_re > 0L) "u_sigma",
      if (re_cov_blocks$n_qgt2_re > 0L) "u_re_cov",
      if (isTRUE(phylo_mu$has)) "u_phylo"
    )
  )
  check_weights_known_covariance(spec)
  spec$tmb_data <- add_covariance_block_tmb_data(
    make_tmb_data(spec),
    spec
  )
  spec$nobs <- spec$missing_data$counts$likelihood_rows
  spec
}

drm_build_biv_lognormal_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_partial <- identical(missing$response, "include")
  if (!include_partial && !identical(missing$response, "drop")) {
    cli::cli_abort(
      "{.fn biv_lognormal} currently requires `response = \"drop\"` or `response = \"include\"`."
    )
  }
  entries <- expand_biv_mvbind_entries(formula$entries)
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  unsupported <- setdiff(dpars, c("mu1", "mu2", "sigma1", "sigma2", "rho12"))
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn biv_lognormal} supports only {.code mu1}, {.code mu2}, {.code sigma1}, {.code sigma2}, and {.code rho12} formulas.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = drm_unsupported_dpar_hint()
    ))
  }
  has_bar_term <- vapply(entries, function(entry) {
    grepl("|", paste(deparse(entry$rhs), collapse = " "), fixed = TRUE)
  }, logical(1L))
  has_random_intercepts <- any(has_bar_term)
  if (has_random_intercepts) {
    barred_entries <- entries[has_bar_term]
    barred_dpars <- dpars[has_bar_term]
    re <- lapply(barred_entries, function(entry) {
      extract_random_mu_terms(entry$rhs, entry$dpar)
    })
    is_labelled_intercept <- vapply(re, function(location) {
      length(location$terms) == 1L &&
        identical(location$terms[[1L]]$type, "intercept") &&
        !is.null(location$terms[[1L]]$covariance_label) &&
        !formula_contains_call(location$rhs, "|") &&
        !formula_contains_call(location$rhs, "||")
    }, logical(1L))
    block_key <- c("group", "covariance_label")
    if (
      !identical(sort(barred_dpars), c("mu1", "mu2")) ||
        !all(is_labelled_intercept) ||
        !identical(re[[1L]]$terms[[1L]][block_key], re[[2L]]$terms[[1L]][block_key])
    ) {
      cli::cli_abort(c(
        "{.fn biv_lognormal} supports fixed-effect formulas and one matched labelled random-intercept block across {.code mu1} and {.code mu2}.",
        "i" = "Use the same {.code (1 | p | group)} term in both location formulas."
      ))
    }
  }
  response_entries <- entries[match(c("mu1", "mu2"), dpars)]
  response_names <- vapply(response_entries, `[[`, character(1), "response")
  if (all(response_names %in% names(data))) {
    responses <- lapply(response_names, function(name) data[[name]])
    if (!include_partial && any(vapply(responses, function(y) any(!is.finite(y) | is.na(y)), logical(1L)))) {
      cli::cli_abort(
        "{.fn biv_lognormal} currently requires complete, finite response pairs."
      )
    }
  }
  spec <- drm_build_biv_gaussian_spec(
    formula = formula, data = data, env = env, weights = weights, missing = missing,
    require_complete_pair = include_partial,
    response_family_label = "bivariate lognormal"
  )
  constant_dpars <- c("sigma1", "sigma2", "rho12")
  has_offset <- vapply(spec$terms[c("mu1", "mu2", constant_dpars)], function(x) {
    length(attr(x, "offset")) > 0L
  }, logical(1L))
  intercept_only <- vapply(spec$terms[constant_dpars], function(term) {
    identical(attr(term, "intercept"), 1L) &&
      length(attr(term, "term.labels")) == 0L
  }, logical(1L))
  if (
    ((include_partial || has_random_intercepts) && !all(intercept_only)) ||
      any(vapply(spec$X[constant_dpars], ncol, integer(1L)) != 1L) ||
      any(has_offset) ||
      spec$random$sigma$n_re > 0L || spec$has_known_v ||
      isTRUE(spec$structured$phylo_mu$has)
  ) {
    cli::cli_abort(c(
      "{.fn biv_lognormal} requires intercept-only {.code sigma1}, {.code sigma2}, and {.code rho12}.",
      "i" = "Structured effects, {.fn meta_V}, offsets, and sigma/rho predictors are deferred."
    ))
  }
  observed_y1 <- spec$missing_data$observed_y1
  observed_y2 <- spec$missing_data$observed_y2
  if (has_random_intercepts && !all(observed_y1 & observed_y2)) {
    cli::cli_abort(c(
      "{.fn biv_lognormal} random-intercept fits require complete response pairs.",
      "i" = "Partly missing pairs are only supported for fixed-effect {.code mu1}/{.code mu2}."
    ))
  }
  if (any(spec$y1[observed_y1] <= 0) || any(spec$y2[observed_y2] <= 0)) {
    cli::cli_abort(
      "{.fn biv_lognormal} requires finite, strictly positive values in both responses."
    )
  }
  spec$y1[observed_y1] <- log(spec$y1[observed_y1])
  spec$y2[observed_y2] <- log(spec$y2[observed_y2])
  spec$model_type <- "biv_lognormal"
  spec$start <- biv_gaussian_start(
    spec$y1, spec$y2, spec$X$mu1, spec$X$mu2, spec$X$sigma1,
    spec$X$sigma2, spec$X$rho12, V_known_diag = numeric(2L * length(spec$y1)),
    re_mu = spec$random$mu, re_sigma = spec$random$sigma,
    re_mu_sigma = spec$random$mu_sigma, phylo_mu = spec$structured$phylo_mu,
    sd_mu = spec$random_scale$mu, sd_phylo = spec$random_scale$phylo,
    re_cov_blocks = spec$random$covariance_blocks,
    observed_y1 = observed_y1,
    observed_y2 = observed_y2
  )
  spec$tmb_data <- add_covariance_block_tmb_data(make_tmb_data(spec), spec)
  spec
}

drm_build_biv_student_spec <- function(
  formula,
  data,
  env = parent.frame(),
  weights = NULL,
  missing = miss_control()
) {
  missing <- drm_parse_missing_control(missing)
  include_partial <- identical(missing$response, "include")
  if (!include_partial && !identical(missing$response, "drop")) {
    cli::cli_abort(
      "{.fn biv_student} currently requires `response = \"drop\"` or `response = \"include\"`."
    )
  }

  entries <- expand_biv_mvbind_entries(formula$entries)
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  allowed <- c("mu1", "mu2", "sigma1", "sigma2", "nu", "rho12")
  unsupported <- setdiff(dpars, allowed)
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.fn biv_student} supports only {.code mu1}, {.code mu2}, {.code sigma1}, {.code sigma2}, one shared {.code nu}, and {.code rho12} formulas.",
      "x" = "Unsupported parameter{?s}: {.val {unsupported}}.",
      "i" = "Separate {.code nu1}/{.code nu2} parameters are not part of the shared-nu bivariate Student-t contract."
    ))
  }
  for (required in c("mu1", "mu2")) {
    if (sum(dpars == required) != 1L) {
      cli::cli_abort(
        "{.fn biv_student} requires exactly one {.code {required}} formula."
      )
    }
  }
  for (optional in c("sigma1", "sigma2", "nu", "rho12")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "{.fn biv_student} can have at most one {.code {optional}} formula."
      )
    }
  }

  has_bar_term <- vapply(entries, function(entry) {
    grepl("|", paste(deparse(entry$rhs), collapse = " "), fixed = TRUE)
  }, logical(1L))
  if (any(has_bar_term)) {
    cli::cli_abort(
      "{.fn biv_student} currently allows fixed-effect formulas only; random and structured effects are deferred."
    )
  }
  has_mi_term <- vapply(
    entries,
    function(entry) formula_contains_call(entry$rhs, "mi"),
    logical(1L)
  )
  if (any(has_mi_term)) {
    cli::cli_abort(
      "{.fn biv_student} does not support {.fn mi}; missing-predictor models are deferred."
    )
  }

  response_entries <- entries[match(c("mu1", "mu2"), dpars)]
  response_names <- vapply(response_entries, `[[`, character(1L), "response")
  if (all(response_names %in% names(data))) {
    responses <- lapply(response_names, function(name) data[[name]])
    if (
      !include_partial && any(vapply(
        responses,
        function(y) any(is.na(y) | !is.finite(y)),
        logical(1L)
      ))
    ) {
      cli::cli_abort(
        "{.fn biv_student} currently requires complete, finite response pairs."
      )
    }
  }

  nu_entry <- if (any(dpars == "nu")) {
    entries[[which(dpars == "nu")]]
  } else {
    default_dpar_entry("nu", quote(1))
  }
  gaussian_formula <- formula
  gaussian_formula$entries <- entries[dpars != "nu"]
  spec <- drm_build_biv_gaussian_spec(
    formula = gaussian_formula,
    data = data,
    env = env,
    weights = weights,
    missing = missing,
    require_complete_pair = include_partial,
    response_family_label = "bivariate Student-t"
  )

  drm_reject_phase1_terms(nu_entry$rhs, "nu")
  f_nu <- drm_entry_formula(nu_entry, response = FALSE)
  mf_nu <- stats::model.frame(
    f_nu,
    data = spec$data,
    na.action = stats::na.omit
  )
  X_nu <- stats::model.matrix(stats::terms(mf_nu), mf_nu)
  if (nrow(X_nu) != length(spec$y1)) {
    cli::cli_abort(
      "{.fn biv_student} requires complete predictors for its shared {.code nu} formula."
    )
  }

  constant_dpars <- c("sigma1", "sigma2", "nu", "rho12")
  term_list <- c(spec$terms[c("mu1", "mu2", "sigma1", "sigma2", "rho12")],
    list(nu = stats::terms(mf_nu))
  )
  has_offset <- vapply(term_list, function(x) {
    length(attr(x, "offset")) > 0L
  }, logical(1L))
  is_intercept_only <- vapply(
    term_list[constant_dpars],
    function(x) {
      identical(attr(x, "intercept"), 1L) &&
        length(attr(x, "term.labels")) == 0L
    },
    logical(1L)
  )
  if (
    !all(is_intercept_only) ||
      any(has_offset) ||
      spec$random$mu$n_re > 0L ||
      spec$random$sigma$n_re > 0L ||
      spec$has_known_v ||
      isTRUE(spec$structured$phylo_mu$has)
  ) {
    cli::cli_abort(c(
      "{.fn biv_student} currently allows fixed-effect {.code mu1}/{.code mu2} only, with intercept-only {.code sigma1}, {.code sigma2}, shared {.code nu}, and {.code rho12}.",
      "i" = "Random or structured effects, {.fn meta_V}, offsets, and sigma/nu/rho predictors are deferred."
    ))
  }
  if (any(!is.finite(spec$y1)) || any(!is.finite(spec$y2))) {
    cli::cli_abort(
      "{.fn biv_student} currently requires complete, finite response pairs."
    )
  }

  spec$model_type <- "biv_student"
  spec$X$nu <- X_nu
  spec$terms$nu <- stats::terms(mf_nu)
  spec$model_frame$nu <- mf_nu
  spec$dpars <- c("mu1", "mu2", "sigma1", "sigma2", "nu", "rho12")
  beta_nu <- numeric(ncol(X_nu))
  beta_nu[[1L]] <- log(8)
  names(beta_nu) <- colnames(X_nu)
  spec$start$beta_nu <- beta_nu
  spec$map$beta_nu <- NULL
  spec$tmb_data <- add_covariance_block_tmb_data(make_tmb_data(spec), spec)
  spec
}

expand_biv_mvbind_entries <- function(entries) {
  dpars <- vapply(entries, `[[`, character(1), "dpar")
  has_mvbind <- vapply(
    entries,
    function(entry) {
      is_mvbind_lhs(entry$lhs)
    },
    logical(1)
  )

  if (!any(has_mvbind)) {
    return(entries)
  }
  if (sum(has_mvbind) > 1L) {
    cli::cli_abort(
      "{.fn mvbind} shorthand can appear only once in a bivariate model."
    )
  }

  mvbind_index <- which(has_mvbind)
  if (!identical(dpars[[mvbind_index]], "mu")) {
    cli::cli_abort(
      "{.fn mvbind} shorthand must be an unnamed bivariate location formula."
    )
  }
  if (any(dpars %in% c("mu1", "mu2"))) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand cannot be combined with explicit {.code mu1} or {.code mu2} formulas.",
      "i" = "Use either {.code mvbind(y1, y2) ~ x} for identical location predictors or separate {.code mu1 = y1 ~ ...} and {.code mu2 = y2 ~ ...} formulas."
    ))
  }

  responses <- parse_mvbind_lhs(entries[[mvbind_index]]$lhs)
  mu1_entry <- mvbind_location_entry(
    entries[[mvbind_index]],
    "mu1",
    responses[[1L]]
  )
  mu2_entry <- mvbind_location_entry(
    entries[[mvbind_index]],
    "mu2",
    responses[[2L]]
  )

  before <- if (mvbind_index > 1L) {
    entries[seq_len(mvbind_index - 1L)]
  } else {
    list()
  }
  after <- if (mvbind_index < length(entries)) {
    entries[seq.int(mvbind_index + 1L, length(entries))]
  } else {
    list()
  }
  out <- c(before, list(mu1_entry, mu2_entry), after)
  class(out) <- class(entries)
  out
}

is_mvbind_lhs <- function(lhs) {
  lhs <- strip_parens(lhs)
  is.call(lhs) && identical(lhs[[1L]], as.name("mvbind"))
}

is_cbind_lhs <- function(lhs) {
  lhs <- strip_parens(lhs)
  is.call(lhs) && identical(lhs[[1L]], as.name("cbind"))
}

parse_mvbind_lhs <- function(lhs) {
  lhs <- strip_parens(lhs)
  args <- as.list(lhs)[-1L]
  arg_names <- names(args)
  if (is.null(arg_names)) {
    arg_names <- rep("", length(args))
  }
  arg_names[is.na(arg_names)] <- ""
  valid <- length(args) == 2L &&
    all(!nzchar(arg_names)) &&
    all(vapply(args, is.symbol, logical(1)))
  if (!valid) {
    cli::cli_abort(c(
      "{.fn mvbind} shorthand currently requires exactly two unnamed response variables.",
      "x" = "Use syntax like {.code mvbind(y1, y2) ~ x}.",
      "i" = "For different location predictors, use explicit {.code mu1 = y1 ~ ...} and {.code mu2 = y2 ~ ...} formulas."
    ))
  }
  vapply(args, as.character, character(1))
}

mvbind_location_entry <- function(entry, dpar, response) {
  entry$dpar <- dpar
  entry$response <- response
  entry$lhs <- as.name(response)
  entry$expr <- call("~", as.name(response), entry$rhs)
  entry$source_name <- dpar
  entry$structured <- collect_structured_effects(entry$rhs, dpar)
  entry
}

default_dpar_entry <- function(dpar, rhs) {
  list(
    position = NA_integer_,
    dpar = dpar,
    response = NA_character_,
    lhs = NULL,
    rhs = rhs,
    expr = call("~", rhs),
    source_name = dpar,
    structured = list()
  )
}

drm_entry_formula <- function(entry, response = FALSE) {
  if (response) {
    lhs <- if (!is.null(entry$lhs)) entry$lhs else as.name(entry$response)
    expr <- call("~", lhs, entry$rhs)
  } else {
    expr <- call("~", entry$rhs)
  }
  stats::as.formula(expr, env = parent.frame())
}

drm_reject_unimplemented_structured_sd_entries <- function(entries, family) {
  if (length(entries) == 0L) {
    return(invisible(NULL))
  }

  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  target_type <- ifelse(
    startsWith(dpars, "sd_phylo("),
    "phylogenetic",
    ifelse(
      startsWith(dpars, "sd_animal("),
      "animal",
      ifelse(startsWith(dpars, "sd_relmat("), "relatedness-matrix", "structured")
    )
  )
  target_types <- paste(unique(target_type), collapse = ", ")

  cli::cli_abort(c(
    sprintf(
      "%s %s random-effect SD regression is not implemented yet.",
      family,
      target_types
    ),
    "x" = "This family builder would otherwise silently ignore the structured SD formula.",
    "i" = "Remove the structured SD formula or use an ordinary {.code sd(group)} target supported by this family."
  ))
}

drm_reject_phase1_terms <- function(rhs, dpar, allow_offset = FALSE) {
  structured_markers <- structured_marker_names()
  structured <- structured_markers[vapply(
    structured_markers,
    function(name) formula_contains_call(rhs, name),
    logical(1)
  )]
  if (length(structured) > 0L) {
    message <- c(
      "Structured-effect syntax is planned, not implemented.",
      "x" = "The {.code {dpar}} formula contains structured marker{?s}: {.val {structured}}.",
      "i" = "Implemented structured paths cover the fitted Gaussian {.fn phylo}, {.fn spatial}, {.fn animal}, and {.fn relmat} slices, ordinary Poisson/NB2 q=1 {.code mu} intercept slices for {.fn phylo}, {.fn phylo_interaction}, {.fn spatial}, {.fn animal}, and {.fn relmat}, ordinary Poisson/NB2 q=1 {.code mu} unlabelled one-slope slices for {.fn phylo}, {.fn spatial}, {.fn animal}, and {.fn relmat}, ordinary NB2 q=1 {.code sigma} unlabelled one-slope slices for {.fn phylo}, {.fn spatial}, {.fn animal}, and {.fn relmat}, zero-one-beta q=1 unlabelled intercept slices on exactly one of {.code mu}, {.code sigma}, {.code zoi}, or {.code coi} for {.fn phylo}, {.fn animal}, {.fn relmat}, and {.fn phylo_interaction} (the {.fn spatial} provider is deferred for the {.code zoi}/{.code coi} atoms pending the mesh/SPDE lane), one strict-Beta q=1 unlabelled {.code mu} intercept slice for {.fn relmat}, and binomial q=1 unlabelled {.code mu} intercept slices for {.fn phylo} or {.fn relmat}.",
      "i" = "Structured non-Gaussian paths beyond those gates, including ordinal, shape, hurdle, labelled count covariance, structured count slope-only routes outside the admitted Poisson animal direct-SD and fixed-covariance spatial gates, multiple structured count slopes, structured count scale routes outside the NB2 one-slope gate, and zero-one-beta structured slopes, labels, q>=2 fields, or simultaneous endpoints, remain deferred until family-specific recovery evidence is stable.",
      "i" = "Beta-binomial structured {.code mu} effects admit only {.fn animal} intercept and one-slope terms; beta-binomial {.fn phylo} and {.fn relmat} are deferred (not a statistical limit; DRModels.jl fits BetaBinomial {.fn phylo}), tracked in drmTMB issue 1282."
    )
    cli::cli_abort(message)
  }

  # mi() is legal only in the univariate mean formula (mu); on every other
  # parameter it was previously parsed and silently discarded, since the
  # public mi() stub is just `function(x) x` and no non-mu formula path
  # extracts or rejects it (Dinnage audit Md-D). Checked ahead of the
  # shared `unsupported` list below so it applies uniformly.
  if (!identical(dpar, "mu") && formula_contains_call(rhs, "mi")) {
    cli::cli_abort(c(
      "{.fn mi} is not supported outside the {.code mu} formula.",
      "x" = "The {.code {dpar}} formula contains {.fn mi}.",
      "i" = "{.fn mi} models missing values in a predictor of the conditional mean; use ordinary covariates or drop {.fn mi} from {.code {dpar}}."
    ))
  }

  unsupported <- c("|", "meta_known_V", "meta_V", "gr", "phylo", "spatial")
  if (!isTRUE(allow_offset)) {
    unsupported <- c(unsupported, "offset")
  }
  hits <- unsupported[vapply(
    unsupported,
    function(name) formula_contains_call(rhs, name),
    logical(1)
  )]
  if (length(hits) > 0L) {
    if ("|" %in% hits && dpar %in% c("zi", "hu", "zoi", "coi")) {
      cli::cli_abort(c(
        "{inflation_random_effect_label(dpar)} random effects are not implemented.",
        "x" = "The {.code {dpar}} formula contains a random-effect bar term.",
        "i" = "Keep the {.code {dpar}} formula fixed-effect for now, such as {.code {dpar} ~ x}.",
        "i" = "Inflation, hurdle, and one-inflation random effects need family-specific likelihood, extractor, interval, and recovery-test support before fitting.",
        "i" = "Cross-parameter covariance with {.code mu}, {.code sigma}, or shape random effects remains future work after the separate random-effect paths are stable."
      ))
    }
    if ("|" %in% hits && dpar %in% c("nu", "tau")) {
      cli::cli_abort(c(
        "Shape random effects are not implemented.",
        "x" = "The {.code {dpar}} formula contains a random-effect bar term.",
        "i" = "Keep shape formulas fixed-effect for now, such as {.code nu ~ x}.",
        "i" = "Student-t {.code nu} models tail shape; skew-normal fixed-effect {.code nu} models residual slant; skew-normal and skew-t shape random effects need separate likelihood recovery before fitting.",
        "i" = "Latent group-level skewness, such as future {.code skew(id) ~ x}, remains design-only until simulations separate it from residual skewness and heteroscedasticity."
      ))
    }
    if ("|" %in% hits && identical(dpar, "sigma")) {
      cli::cli_abort(c(
        "Non-Gaussian {.code sigma} random effects are not implemented.",
        "x" = "The {.code sigma} formula contains a random-effect bar term.",
        "i" = "Keep non-Gaussian scale formulas fixed-effect for now, such as {.code sigma ~ z}.",
        "i" = "Gaussian residual-scale random effects are implemented separately; ordinary NB2, lognormal, and Gamma have a first log-sigma random-intercept gate, while Student-t, beta, beta-binomial, truncated NB2, and hurdle NB2 scale random effects need family-specific likelihood and recovery tests before fitting."
      ))
    }
    if (
      "|" %in% hits && dpar %in% c("mu1", "mu2", "sigma1", "sigma2", "rho12")
    ) {
      cli::cli_abort(c(
        "This bivariate random-effect syntax is not implemented.",
        "x" = "The {.code {dpar}} formula contains unsupported model terms: {.val {hits}}.",
        "i" = "Implemented bivariate random-effect paths are matching labelled random intercepts in {.code mu1}/{.code mu2}, same-response {.code mu}/{.code sigma}, or {.code sigma1}/{.code sigma2}; matching slope-only {.code mu1}/{.code mu2}, same-response {.code mu}/{.code sigma}, or {.code sigma1}/{.code sigma2} blocks such as {.code (0 + x | p | id)}; and selected q > 2 location blocks.",
        "i" = "Residual {.code rho12} is a within-observation correlation, not a group-level random-effect correlation."
      ))
    }
    if ("|" %in% hits) {
      cli::cli_abort(c(
        "This formula contains unsupported model terms.",
        "x" = "The {.code {dpar}} formula contains unsupported term{?s}: {.val {hits}}.",
        "i" = "Only selected one-response non-Gaussian {.code mu} formulas fit ordinary unlabelled random intercepts and independent numeric slopes.",
        "i" = "Unsupported family paths and parameters retain explicit messages until their likelihood, extractor, diagnostic, and recovery tests exist."
      ))
    }
    cli::cli_abort(c(
      "This formula contains unsupported model terms.",
      "x" = "The {.code {dpar}} formula contains unsupported term{?s}: {.val {hits}}."
    ))
  }
}

formula_contains_structured_marker <- function(rhs) {
  any(vapply(
    structured_marker_names(),
    function(name) formula_contains_call(rhs, name),
    logical(1)
  ))
}

inflation_random_effect_label <- function(dpar) {
  switch(
    dpar,
    zi = "Zero-inflation",
    hu = "Hurdle",
    zoi = "Zero-one-inflation",
    coi = "One-inflation",
    "Inflation"
  )
}

reject_planned_bounded_inflation <- function(
  entries,
  unsupported,
  family_label
) {
  inflation <- intersect(unsupported, c("zoi", "coi"))
  if (length(inflation) == 0L) {
    return(invisible(NULL))
  }
  entry_dpars <- vapply(entries, `[[`, character(1), "dpar")
  inflation_entries <- entries[entry_dpars %in% inflation]
  has_random <- any(vapply(
    inflation_entries,
    function(entry) formula_contains_call(entry$rhs, "|"),
    logical(1)
  ))
  if (has_random) {
    cli::cli_abort(c(
      "Zero-one-inflated bounded-response random effects are not implemented.",
      "x" = "{family_label} models do not support distributional parameter{?s}: {.val {inflation}}.",
      "i" = "Implement fixed-effect {.code zoi} and {.code coi} likelihoods first for exact-zero and exact-one proportions.",
      "i" = "Random effects and cross-parameter covariance for {.code zoi} and {.code coi} come later, after bounded-response recovery tests and interval checks."
    ))
  }
  cli::cli_abort(c(
    "Zero-one-inflated bounded-response likelihoods are planned, not implemented.",
    "x" = "{family_label} models do not support distributional parameter{?s}: {.val {inflation}}.",
    "i" = "Use strict {.fn beta} or denominator-aware {.fn beta_binomial} models for data without exact boundary values.",
    "i" = "Future fixed-effect {.code zoi} and {.code coi} likelihoods must land before their random effects or covariance blocks."
  ))
}

extract_random_mu_terms <- function(rhs, dpar) {
  terms <- flatten_plus_terms(rhs)
  is_re <- vapply(terms, is_random_bar_call, logical(1))
  if (!any(is_re)) {
    return(list(rhs = rhs, terms = list()))
  }

  re_terms <- lapply(terms[is_re], parse_random_mu_term, dpar = dpar)
  clean_terms <- terms[!is_re]
  list(rhs = rebuild_plus_terms(clean_terms), terms = re_terms)
}

extract_random_sigma_terms <- function(rhs, dpar) {
  terms <- flatten_plus_terms(rhs)
  is_re <- vapply(terms, is_random_bar_call, logical(1))
  if (!any(is_re)) {
    return(list(rhs = rhs, terms = list()))
  }

  re_terms <- lapply(terms[is_re], parse_random_sigma_term, dpar = dpar)
  clean_terms <- terms[!is_re]
  list(rhs = rebuild_plus_terms(clean_terms), terms = re_terms)
}

validate_poisson_mu_random_terms <- function(
  terms,
  has_zi = FALSE,
  family_label = "Poisson",
  inflated_label = "Zero-inflated Poisson",
  allow_labelled_intercepts = FALSE,
  allow_zero_inflated_intercept = FALSE,
  allow_zero_inflated_independent_slope = FALSE
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  family_label <- as.character(family_label)[[1L]]
  inflated_label <- as.character(inflated_label)[[1L]]
  if (isTRUE(has_zi)) {
    zi_intercept <- isTRUE(allow_zero_inflated_intercept) &&
      length(terms) == 1L &&
      identical(terms[[1L]]$type, "intercept") &&
      is.null(terms[[1L]]$covariance_label)
    zi_slope <- isTRUE(allow_zero_inflated_independent_slope) &&
      length(terms) == 1L &&
      identical(terms[[1L]]$type, "slope") &&
      is.null(terms[[1L]]$covariance_label)
    if (!zi_intercept && !zi_slope) {
      labels <- vapply(terms, `[[`, character(1L), "label")
      cli::cli_abort(c(
        "{inflated_label} random effects currently support one ordinary {family_label} {.code mu} intercept or one independent numeric slope.",
        "x" = "Requested random-effect term{?s}: {.code {labels}}.",
        "i" = "Use {.code count ~ 1 + (1 | id)} or {.code count ~ 1 + (0 + x | id)} with a fixed-effect {.code zi} formula; a matching {.code sd(id)} formula may add predictor-dependent group scales. Other random-effect shapes remain unsupported in this slice."
      ))
    }
    return(invisible(terms))
  }
  has_correlated_block <- vapply(
    terms,
    function(term) term$type %in% c("correlated_slope", "correlated_block"),
    logical(1L)
  )
  if (any(has_correlated_block)) {
    count_wedge <-
      family_label %in% c("Poisson", "NB2") &&
      length(terms) == 1L &&
      identical(terms[[1L]]$type, "correlated_slope") &&
      is.null(terms[[1L]]$covariance_label)
    if (!count_wedge) {
      labels <- vapply(terms, `[[`, character(1L), "label")
      cli::cli_abort(c(
        "Ordinary correlated {family_label} random effects support one unlabelled Poisson intercept-slope block or the matching ordinary NB2 block.",
        "x" = "Requested random-effect term{?s}: {.code {labels}}.",
        "i" = "Use exactly {.code count ~ x + (1 + x | id)} with {.code family = poisson()} or {.fn nbinom2} and complete data.",
        "i" = "Zero-inflated or truncated counts, labelled covariance blocks, additional random-effect terms, and multiple random slopes remain unsupported."
      ))
    }
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        (!is.null(term$covariance_label) &&
           !(isTRUE(allow_labelled_intercepts) &&
             identical(family_label, "Poisson") &&
             identical(term$type, "intercept")))
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {family_label} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code count ~ x + (1 | id)} or {.code count ~ x + (0 + x | id)}.",
      "i" = "Ordinary Poisson and ordinary NB2 also admit one complete-data unlabelled {.code (1 + x | id)} block; unique labelled scalar Poisson intercepts require the complete-data ordinary route. Labelled ordinary NB2 intercepts and labelled ordinary count slopes remain planned."
    ))
  }
  invisible(terms)
}

select_count_mu_structured_term <- function(
  structured_terms,
  family_label,
  allow_pair_types = character(0)
) {
  active_structured <- names(structured_terms)[
    !vapply(structured_terms, is.null, logical(1L))
  ]
  if (
    length(active_structured) == 2L &&
      count_mu_structured_pair_is_admissible(
        structured_terms[active_structured],
        allow_pair_types
      )
  ) {
    # Scoped two-provider location field (M5 row 105): exactly two intercept-only
    # structured `mu` fields, each carrying its OWN group precision (e.g. a
    # spatial coordinate kernel plus a relatedness `Q`). The canonical field
    # order is fixed by the caller's provider list so downstream naming
    # (`spatial_mu` vs `relmat_mu`, `log_sd_phylo` vs `log_sd_phylo2`) is stable.
    return(structured_terms[[active_structured[[1L]]]])
  }
  if (length(active_structured) > 1L) {
    family_label <- as.character(family_label)[[1L]]
    cli::cli_abort(c(
      "Only one structured {.code mu} effect type is implemented per {family_label} count model.",
      "x" = "The model contains structured effect types: {.val {active_structured}}.",
      "i" = "Fit one of {.fn phylo}, {.fn phylo_interaction}, {.fn spatial}, {.fn animal}, or {.fn relmat} at a time until combined structured-dependence recovery tests exist."
    ))
  }
  if (length(active_structured) == 0L) {
    return(NULL)
  }
  structured_terms[[active_structured]]
}

# Exactly-two-provider structured `mu` admission for the scoped second field.
# Both providers must be listed in `allow_pair_types`, be distinct types, and be
# intercept-only (q = 1). Any other combination stays rejected by the caller.
count_mu_structured_pair_is_admissible <- function(
  active_terms,
  allow_pair_types
) {
  if (length(active_terms) != 2L || length(allow_pair_types) < 2L) {
    return(FALSE)
  }
  types <- names(active_terms)
  if (!all(types %in% allow_pair_types) || length(unique(types)) != 2L) {
    return(FALSE)
  }
  all(vapply(active_terms, structured_term_is_intercept_only, logical(1L)))
}

# Select the ordered (primary, secondary) pair when two providers are admitted,
# else `NULL`. Field order follows the caller's provider list so that the first
# provider becomes the primary `phylo_mu` field and the second becomes the
# scoped `phylo_mu2` field.
select_count_mu_structured_pair <- function(
  structured_terms,
  allow_pair_types = character(0)
) {
  active_structured <- names(structured_terms)[
    !vapply(structured_terms, is.null, logical(1L))
  ]
  if (
    length(active_structured) != 2L ||
      !count_mu_structured_pair_is_admissible(
        structured_terms[active_structured],
        allow_pair_types
      )
  ) {
    return(NULL)
  }
  list(
    primary = structured_terms[[active_structured[[1L]]]],
    secondary = structured_terms[[active_structured[[2L]]]]
  )
}

validate_count_structured_mu_term <- function(
  term,
  ordinary_terms,
  has_zi = FALSE,
  allow_structured_plus_ordinary = FALSE,
  structured_plus_ordinary_types = character(0),
  allow_labelled_scalar_structured_mu = FALSE,
  labelled_scalar_structured_mu_types = character(0),
  allow_labelled_intercept_slope_structured_mu = FALSE,
  labelled_intercept_slope_structured_mu_types = character(0),
  allow_zero_inflated_structured_mu = FALSE,
  zero_inflated_structured_mu_types = character(0),
  allow_slope_only_structured_mu = FALSE,
  slope_only_structured_mu_types = character(0),
  family_label,
  inflated_label
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  family_label <- as.character(family_label)[[1L]]
  inflated_label <- as.character(inflated_label)[[1L]]
  marker <- structured_mu_type(term)
  example <- switch(
    marker,
    phylo = "phylo(1 | species, tree = tree)",
    phylo_interaction = "phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)",
    spatial = "spatial(1 | site, coords = coords)",
    animal = "animal(1 | id, Ainv = Ainv)",
    relmat = "relmat(1 | id, Q = Q)",
    paste0(marker, "(1 | id, ...)")
  )
  zero_inflated_structured_mu_allowed <- isTRUE(
    allow_zero_inflated_structured_mu
  ) &&
    marker %in% zero_inflated_structured_mu_types
  structured_plus_ordinary_allowed <- isTRUE(
    allow_structured_plus_ordinary
  ) &&
    marker %in% structured_plus_ordinary_types
  labelled_scalar_structured_mu_allowed <- isTRUE(
    allow_labelled_scalar_structured_mu
  ) &&
    marker %in% labelled_scalar_structured_mu_types &&
    !isTRUE(has_zi) &&
    structured_term_is_intercept_only(term)
  labelled_intercept_slope_structured_mu_allowed <- isTRUE(
    allow_labelled_intercept_slope_structured_mu
  ) &&
    marker %in% labelled_intercept_slope_structured_mu_types &&
    !isTRUE(has_zi) &&
    structured_term_is_intercept_one_slope(term)
  slope_only_structured_mu_allowed <- isTRUE(
    allow_slope_only_structured_mu
  ) &&
    marker %in% slope_only_structured_mu_types &&
    structured_term_is_slope_only(term)
  if (isTRUE(has_zi) && !isTRUE(zero_inflated_structured_mu_allowed)) {
    cli::cli_abort(c(
      "{family_label} structured {.code mu} effects are implemented only for ordinary {family_label} models.",
      "x" = "{inflated_label} structured random effects are planned but not implemented.",
      "i" = "Fit {.code count ~ x + {example}} without a {.code zi} formula, or use fixed-effect {.code zi ~ predictors} until zero-inflated structured recovery tests exist."
    ))
  }
  if (
    isTRUE(has_zi) &&
      isTRUE(zero_inflated_structured_mu_allowed) &&
      !structured_term_is_intercept_only(term)
  ) {
    cli::cli_abort(c(
      "{inflated_label} structured {.code mu} effects currently support only the first {.fn {marker}} intercept gate.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Keep structured zero-inflated slopes, labelled q=2/q=4 covariance, intervals, coverage, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (
    length(ordinary_terms) > 0L && !isTRUE(structured_plus_ordinary_allowed)
  ) {
    cli::cli_abort(c(
      "{family_label} structured {.code mu} effects cannot be combined with ordinary {.code mu} random effects in this first gate.",
      "x" = "The formula contains both {.fn {marker}} and ordinary random-effect bar terms.",
      "i" = "Fit the structured count model or the ordinary grouped count model separately until combined-dependence recovery tests exist."
    ))
  }
  if (
    !is.null(term$covariance_label) &&
      !isTRUE(labelled_scalar_structured_mu_allowed) &&
      !isTRUE(labelled_intercept_slope_structured_mu_allowed)
  ) {
    labelled_contract <- if (isTRUE(allow_labelled_intercept_slope_structured_mu)) {
      "only the implemented labelled covariance forms"
    } else {
      "only unlabelled q=1 intercepts"
    }
    cli::cli_abort(c(
      "{family_label} structured {.code mu} effects currently support {labelled_contract}.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code {example}}; labelled q=2/q=4 and predictor-dependent structured correlation routes remain planned unless their exact family/provider route is implemented."
    ))
  }
  count_supported_term <- structured_term_is_intercept_only(term) ||
    structured_term_is_intercept_one_slope(term) ||
    slope_only_structured_mu_allowed
  if (!isTRUE(count_supported_term)) {
    cli::cli_abort(c(
      "{family_label} structured {.code mu} effects currently support only unlabelled intercept-only or one-slope structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code {example}} or the corresponding {.code 1 + x} one-slope form for this count structured-dependence gate; labelled count covariance, multiple slopes, and structured count scale routes remain planned."
    ))
  }
  invisible(NULL)
}

validate_poisson_spatial_zi_structured_term <- function(
  term,
  mu_terms,
  mu_structured_term
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "spatial")) {
    cli::cli_abort(c(
      "Zero-inflated Poisson structured {.code zi} effects currently admit only the first {.fn spatial} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn animal}, {.fn relmat}, structured slopes, q2/q4, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (length(mu_terms) > 0L || !is.null(mu_structured_term)) {
    cli::cli_abort(c(
      "Zero-inflated Poisson structured {.code zi} effects cannot be combined with {.code mu} random effects in this first zero-inflation gate.",
      "x" = "The formula contains a structured {.code zi} effect plus an ordinary or structured {.code mu} random effect.",
      "i" = "Fit the structured zero-inflation route or the count-location route separately until joint recovery tests exist."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-inflated Poisson {.fn spatial} {.code zi} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code zi ~ spatial(1 | id, coords = coords)} for the v1.0 recovery gate."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
    cli::cli_abort(c(
      "Zero-inflated Poisson {.fn spatial} {.code zi} effects currently support only intercept-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Structured zero-inflation slopes, q2/q4 covariance, and count location-inflation blocks remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

select_count_sigma_structured_term <- function(structured_terms, family_label) {
  active_structured <- names(structured_terms)[
    !vapply(structured_terms, is.null, logical(1L))
  ]
  if (length(active_structured) > 1L) {
    family_label <- as.character(family_label)[[1L]]
    cli::cli_abort(c(
      "Only one structured {.code sigma} effect type is implemented per {family_label} count model.",
      "x" = "The model contains structured effect types: {.val {active_structured}}.",
      "i" = "Fit one of {.fn phylo}, {.fn phylo_interaction}, {.fn spatial}, {.fn animal}, or {.fn relmat} at a time until combined structured scale-dependence recovery tests exist."
    ))
  }
  if (length(active_structured) == 0L) {
    return(NULL)
  }
  structured_terms[[active_structured]]
}

validate_count_structured_sigma_term <- function(
  term,
  sigma_terms,
  mu_terms,
  mu_structured_term = NULL,
  has_zi = FALSE,
  zi_is_intercept_only = FALSE,
  sigma_is_intercept_only = FALSE,
  family_label,
  inflated_label
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  family_label <- as.character(family_label)[[1L]]
  inflated_label <- as.character(inflated_label)[[1L]]
  marker <- structured_mu_type(term)
  example <- switch(
    marker,
    phylo = "phylo(1 + x | species, tree = tree)",
    spatial = "spatial(1 + x | site, coords = coords)",
    animal = "animal(1 + x | id, Ainv = Ainv)",
    relmat = "relmat(1 + x | id, Q = Q)",
    phylo_interaction = "phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)",
    paste0(marker, "(1 + x | id, ...)")
  )
  zi_phylo_interaction_gate <- isTRUE(has_zi) &&
    identical(marker, "phylo_interaction") &&
    isTRUE(zi_is_intercept_only) &&
    isTRUE(sigma_is_intercept_only)
  if (isTRUE(has_zi) && !zi_phylo_interaction_gate) {
    cli::cli_abort(c(
      "Only the exact zero-inflated {family_label} {.code sigma} phylo-interaction q1 gate is implemented.",
      "x" = "{inflated_label} structured scale effects require {.code zi ~ 1}, fixed intercept-only {.code sigma}, and {.code phylo_interaction(1 | plant:pollinator, ...)}.",
      "i" = "Fit {.code bf(count ~ x, sigma ~ phylo_interaction(1 | plant:pollinator, ...), zi ~ 1)} or remove {.code zi}."
    ))
  }
  if (length(mu_terms) > 0L || !is.null(mu_structured_term)) {
    cli::cli_abort(c(
      "{family_label} structured {.code sigma} effects cannot be combined with {.code mu} random effects in this first scale gate.",
      "x" = "The formula contains a structured {.code sigma} effect plus an ordinary or structured {.code mu} random effect.",
      "i" = "Fit the {family_label} mean random-effect model or the structured scale model separately until joint recovery tests exist."
    ))
  }
  if (length(sigma_terms) > 0L) {
    cli::cli_abort(c(
      "{family_label} structured {.code sigma} effects cannot be combined with ordinary {.code sigma} random effects in this first scale gate.",
      "x" = "The formula contains both {.fn {marker}} and ordinary scale random-effect bar terms.",
      "i" = "Use one structured scale term such as {.code sigma ~ {example}} until combined scale random-effect recovery tests exist."
    ))
  }
  if (!is.null(term$covariance_label)) {
    supported_label_form <- if (identical(marker, "phylo_interaction")) {
      "unlabelled independent intercept-only terms"
    } else {
      "unlabelled independent one-slope terms"
    }
    cli::cli_abort(c(
      "{family_label} structured {.code sigma} effects currently support only {supported_label_form}.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code {example}}; labelled scale covariance, q2/q4, and cross-parameter covariance routes remain planned."
    ))
  }
  valid_structure <- if (identical(marker, "phylo_interaction")) {
    structured_term_is_intercept_only(term)
  } else {
    structured_term_is_intercept_one_slope(term)
  }
  if (!valid_structure) {
    supported_form <- if (identical(marker, "phylo_interaction")) {
      "unlabelled q1 intercept-only"
    } else {
      "unlabelled intercept-plus-one-slope"
    }
    cli::cli_abort(c(
      "{family_label} structured {.code sigma} effects currently support only {supported_form} structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code {example}} for this count structured-scale gate; multiple slopes, labelled covariance, q2/q4, and structured count location-scale blocks remain planned."
    ))
  }
  invisible(NULL)
}

validate_nbinom2_sigma_random_terms <- function(
  terms,
  mu_terms = list(),
  structured_term = NULL,
  has_zi = FALSE,
  zi_is_intercept_only = FALSE,
  sigma_is_intercept_only = FALSE,
  allow_independent_slope = FALSE,
  allow_joint_ordinary_mu = FALSE
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  zi_iid_gate <- isTRUE(has_zi) &&
    isTRUE(zi_is_intercept_only) &&
    isTRUE(sigma_is_intercept_only) &&
    length(terms) == 1L &&
    identical(terms[[1L]]$type, "intercept") &&
    is.null(terms[[1L]]$covariance_label) &&
    length(mu_terms) == 0L && is.null(structured_term)
  if (isTRUE(has_zi) && !zi_iid_gate) {
    cli::cli_abort(c(
      "Only the exact zero-inflated NB2 {.code sigma} random-intercept q1 gate is implemented.",
      "x" = "This gate requires fixed-effect {.code mu}, {.code sigma ~ 1 + (1 | id)}, and {.code zi ~ 1}.",
      "i" = "Remove sigma slopes, labels, structured terms, and mu random effects."
    ))
  }
  if ((length(mu_terms) > 0L && !isTRUE(allow_joint_ordinary_mu)) ||
      !is.null(structured_term)) {
    cli::cli_abort(c(
      "NB2 {.code sigma} random intercepts cannot be combined with {.code mu} random effects in this first gate.",
      "x" = "The formula contains a {.code sigma} random effect plus an ordinary or structured {.code mu} random effect.",
      "i" = "Fit the NB2 mean random-effect model or the NB2 overdispersion random-intercept model separately until joint recovery tests exist."
    ))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      (!identical(term$type, "intercept") &&
        !(isTRUE(allow_independent_slope) &&
          identical(term$type, "slope"))) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "NB2 {.code sigma} random effects currently allow independent intercepts and one numeric slope in a fixed-mean, non-inflated model.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(count ~ x, sigma ~ z + (1 | id))}.",
      "i" = "Use one unlabelled numeric slope at most; labelled covariance blocks and cross-parameter covariance remain planned."
    ))
  }
  invisible(terms)
}

validate_truncated_nbinom2_mu_random_terms <- function(
  terms,
  has_hu = FALSE,
  allow_hurdle_intercept = FALSE,
  allow_hurdle_slope = FALSE
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  hurdle_term_ok <- length(terms) == 1L &&
    is.null(terms[[1L]]$covariance_label) &&
    (identical(terms[[1L]]$type, "intercept") &&
      isTRUE(allow_hurdle_intercept) ||
      identical(terms[[1L]]$type, "slope") &&
        isTRUE(allow_hurdle_slope))
  if (isTRUE(has_hu) && !hurdle_term_ok) {
    cli::cli_abort(c(
      "Hurdle {.fn truncated_nbinom2} supports one ordinary {.code mu} random intercept, or one independent slope with a matching direct {.code sd()} formula.",
      "x" = "Hurdle-side random effects, unmodelled slopes, correlated slopes, and additional positive-count random-effect terms are not admitted.",
      "i" = "For a slope, use one selected coefficient, such as {.code bf(count ~ x + (0 + x | id), sigma ~ 1, hu ~ 1, sd(id, coef = \"x\") ~ z)}."
    ))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn truncated_nbinom2} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(count ~ x + (1 | id) + (0 + x | id), sigma ~ z)}.",
      "i" = "Correlated slopes, labelled covariance blocks, and structured effects remain outside this ordinary-effect slice."
    ))
  }
  invisible(terms)
}

validate_truncated_nbinom2_sigma_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  cli::cli_abort(c(
    "Non-Gaussian {.code sigma} random effects are not implemented for {.fn truncated_nbinom2}.",
    "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
    "i" = "This slice adds only ordinary positive-count {.code mu} random intercepts; overdispersion random effects need their own recovery tests."
  ))
}

validate_student_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn student} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z, nu ~ 1)}.",
      "i" = "The only structured Student-t gate is the row-specific {.code spatial(1 | id, coords = coords)} {.code mu} route; correlated Student-t slopes, labelled covariance blocks, other structured effects, scale random effects, and shape random effects remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_student_spatial_mu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "spatial")) {
    cli::cli_abort(c(
      "{.fn student} structured {.code mu} effects currently admit only the first {.fn spatial} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn animal}, {.fn relmat}, structured slopes, scale routes, q2/q4, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn student} {.fn spatial} {.code mu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code spatial(1 | id, coords = coords)} for the v1.0 recovery gate."
    ))
  }
  if (
    !structured_term_is_intercept_only(term) &&
      !structured_term_is_intercept_one_slope(term)
  ) {
    cli::cli_abort(c(
      "{.fn student} {.fn spatial} {.code mu} effects currently support only unlabelled intercept-only or one-slope structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code spatial(1 | id, coords = coords)} or the {.code 1 + x} one-slope form; multiple or labelled Student-t slopes, q2/q4 covariance, and scale-side routes remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_student_phylo_nu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "phylo")) {
    cli::cli_abort(c(
      "{.fn student} structured {.code nu} effects currently admit only the first {.fn phylo} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn spatial}, {.fn animal}, {.fn relmat}, structured slopes, scale routes, q2/q4, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn student} {.fn phylo} {.code nu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code phylo(1 | id, tree = tree)} for the v1.0 recovery gate."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
    cli::cli_abort(c(
      "{.fn student} {.fn phylo} {.code nu} effects currently support only intercept-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Structured Student-t shape slopes, q2/q4 covariance, and location-shape blocks remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_ordinal_phylo_mu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "phylo")) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} structured {.code mu} effects currently admit only the first {.fn phylo} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn spatial}, {.fn animal}, {.fn relmat}, ordinal structured slopes, q2/q4, scale/discrimination formulas, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} {.fn phylo} {.code mu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code phylo(1 | id, tree = tree)} for the v1.0 local fit-only gate."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} {.fn phylo} {.code mu} effects currently support only intercept-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Ordinal structured slopes, q2/q4 covariance, scale-side routes, intervals, coverage, REML, and AI-REML remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_student_sigma_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  cli::cli_abort(c(
    "Non-Gaussian {.code sigma} random effects are not implemented for {.fn student}.",
    "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
    "i" = "This slice adds only ordinary Student-t {.code mu} random intercepts; residual-scale random effects need their own likelihood and recovery tests."
  ))
}

validate_skew_normal_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn skew_normal} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z)}.",
      "i" = "Correlated skew-normal slopes, labelled covariance blocks, and scale/shape random effects remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_skew_normal_random_terms <- function(terms, dpar) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  cli::cli_abort(c(
    "{.fn skew_normal} random effects are not implemented in this first fixed-effect slice.",
    "x" = "The {.code {dpar}} formula contains unsupported random-effect term{?s}: {.code {labels}}.",
    "i" = "Use fixed-effect formulas such as {.code bf(y ~ x, sigma ~ z, nu ~ w)}.",
    "i" = "Residual-shape random effects, residual-scale random effects, ordinary grouped skew-normal random effects, and latent {.code skew(id)} syntax need separate likelihood, extractor, interval, and simulation-recovery evidence."
  ))
}

validate_zero_one_beta_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn zero_one_beta} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z)}.",
      "i" = "Correlated zero-one-beta slopes, scale/inflation random effects, and labelled covariance blocks remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_zero_one_beta_sigma_random_terms <- function(
  terms,
  mu_terms = list(),
  zoi_terms = list(),
  coi_terms = list()
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  if (length(mu_terms) > 0L || length(zoi_terms) > 0L || length(coi_terms) > 0L) {
    cli::cli_abort(c(
      "Zero-one-beta {.code sigma} random intercepts cannot be combined with other random effects in this q1 gate.",
      "x" = "The formula contains a {.code sigma} random effect and another random-effect component.",
      "i" = "Fit either {.code y ~ x + (1 | id)} or {.code bf(y ~ x, sigma ~ 1 + (1 | id), zoi ~ 1, coi ~ 1)} until joint recovery tests exist."
    ))
  }
  unsupported <- vapply(terms, function(term) {
    !(term$type %in% c("intercept", "slope")) || !is.null(term$covariance_label)
  }, logical(1L))
  if (any(unsupported) || length(terms) != 1L) {
    labels <- vapply(terms, `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only one independent {.fn zero_one_beta} {.code sigma} random intercept or slope is implemented in this q1 gate.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(y ~ x, sigma ~ 1 + (1 | id), zoi ~ 1, coi ~ 1)} or the exact slope-only form {.code bf(y ~ x, sigma ~ x + (0 + x | id), zoi ~ 1, coi ~ 1)}.",
      "i" = "Zero-one-beta {.code sigma} slopes, labelled covariance blocks, structured scale effects, and cross-parameter covariance remain deferred until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_zero_one_beta_zoi_random_terms <- function(
  terms,
  mu_terms = list(),
  sigma_terms = list(),
  coi_terms = list()
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  if (length(mu_terms) > 0L || length(sigma_terms) > 0L || length(coi_terms) > 0L) {
    cli::cli_abort(c(
      "Zero-one-beta {.code zoi} random effects cannot be combined with other random effects in this q1 gate.",
      "x" = "The formula contains a {.code zoi} random effect and another random-effect component.",
      "i" = "Use {.code bf(y ~ x, sigma ~ 1, zoi ~ 1 + (1 | id), coi ~ 1)}."
    ))
  }
  unsupported <- vapply(
    terms,
    function(term) !(term$type %in% c("intercept", "slope")) || !is.null(term$covariance_label),
    logical(1L)
  )
  if (any(unsupported) || length(terms) != 1L) {
    labels <- vapply(terms, `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only one independent {.fn zero_one_beta} {.code zoi} random intercept or slope is implemented in this q1 gate.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use the exact slope-only form {.code bf(y ~ x, sigma ~ 1, zoi ~ x + (0 + x | id), coi ~ 1)}; labelled covariance, structured atom effects, and cross-parameter covariance remain deferred."
    ))
  }
  invisible(terms)
}

validate_zero_one_beta_coi_random_terms <- function(
  terms,
  mu_terms = list(),
  sigma_terms = list(),
  zoi_terms = list()
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  if (length(mu_terms) > 0L || length(sigma_terms) > 0L || length(zoi_terms) > 0L) {
    cli::cli_abort(c(
      "Zero-one-beta {.code coi} random effects cannot be combined with other random effects in this q1 gate.",
      "x" = "The formula contains a {.code coi} random effect and another random-effect component.",
      "i" = "Use {.code coi ~ 1 + (1 | id)} or the exact same-raw-symbol slope form {.code coi ~ x + (0 + x | id)}."
    ))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) || !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported) || length(terms) != 1L) {
    labels <- vapply(terms, `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only one independent {.fn zero_one_beta} {.code coi} random intercept or slope is implemented in this q1 gate.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code coi ~ 1 + (1 | id)} or the exact same-raw-symbol slope form {.code coi ~ x + (0 + x | id)}.",
      "i" = "Transformed or mismatched predictors, correlated or labelled terms, structured effects, and cross-parameter covariance remain deferred."
    ))
  }
  invisible(terms)
}

validate_zero_one_beta_coi_q1_fixed_rhs <- function(
  sigma_rhs,
  zoi_rhs,
  coi_rhs,
  coi_terms
) {
  is_slope <- identical(coi_terms[[1L]]$type, "slope")
  coi_ok <- if (is_slope) {
    is.symbol(coi_rhs) &&
      identical(as.character(coi_rhs), coi_terms[[1L]]$variable)
  } else {
    is_intercept_one(coi_rhs)
  }
  if (
    !is_intercept_one(sigma_rhs) ||
      !is_intercept_one(zoi_rhs) ||
      !coi_ok
  ) {
    cli::cli_abort(c(
      "The zero-one-beta coi q1 gate requires {.code sigma ~ 1}, {.code zoi ~ 1}, and an exact matching fixed and random coi predictor.",
      "x" = "Predictor-dependent scale, zero-inflation, or one-inflation terms need separate recovery evidence.",
      "i" = "Use {.code coi ~ 1 + (1 | id)} or the exact same-raw-symbol slope form {.code coi ~ x + (0 + x | id)}."
    ))
  }
  invisible(NULL)
}

validate_zero_one_beta_sigma_q1_fixed_rhs <- function(sigma_rhs, zoi_rhs, coi_rhs, sigma_terms) {
  is_slope <- identical(sigma_terms[[1L]]$type, "slope")
  sigma_ok <- if (is_slope) {
    is.symbol(sigma_rhs) &&
      identical(as.character(sigma_rhs), sigma_terms[[1L]]$variable)
  } else {
    is_intercept_one(sigma_rhs)
  }
  if (
    !sigma_ok ||
      !is_intercept_one(zoi_rhs) ||
      !is_intercept_one(coi_rhs)
  ) {
    cli::cli_abort(c(
      "The zero-one-beta sigma q1 gate requires fixed identical untransformed sigma predictors, {.code zoi ~ 1}, and {.code coi ~ 1} components.",
      "x" = "Predictor-dependent sigma, zero-inflation, or one-inflation terms need separate recovery evidence.",
      "i" = "Use {.code bf(y ~ x, sigma ~ 1 + (1 | id), zoi ~ 1, coi ~ 1)}."
    ))
  }
  invisible(NULL)
}

validate_zero_one_beta_zoi_q1_fixed_rhs <- function(sigma_rhs, zoi_rhs, coi_rhs, zoi_terms) {
  is_slope <- identical(zoi_terms[[1L]]$type, "slope")
  zoi_ok <- if (is_slope) {
    is.symbol(zoi_rhs) && identical(as.character(zoi_rhs), zoi_terms[[1L]]$variable)
  } else {
    is_intercept_one(zoi_rhs)
  }
  if (!is_intercept_one(sigma_rhs) || !zoi_ok || !is_intercept_one(coi_rhs)) {
    cli::cli_abort(c(
      "The zero-one-beta zoi q1 gate requires {.code sigma ~ 1}, an exact matching fixed and random zoi predictor, and {.code coi ~ 1}.",
      "x" = "Predictor-dependent sigma, zero-inflation, or one-inflation terms need separate recovery evidence.",
      "i" = "Use {.code bf(y ~ x, sigma ~ 1, zoi ~ 1 + (1 | id), coi ~ 1)} or the exact slope-only form {.code bf(y ~ x, sigma ~ 1, zoi ~ x + (0 + x | id), coi ~ 1)}."
    ))
  }
  invisible(NULL)
}

validate_zero_one_beta_mu_phylo_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort("Zero-one-beta structured mu currently supports only one unlabelled q1 phylo(1 | species, tree = tree) intercept.")
  }
  invisible(term)
}

validate_zero_one_beta_sigma_phylo_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured sigma currently supports only one unlabelled q1 {.code phylo(1 | species, tree = tree)} intercept.",
      "i" = "Structured sigma slopes, labels, non-phylogenetic providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_sigma_animal_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "animal") || !identical(term$structure, "Ainv") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured sigma currently supports only one unlabelled q1 {.code animal(1 | species, Ainv = Ainv)} intercept.",
      "i" = "Pedigree/A inputs, slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_sigma_relmat_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "relmat") || !identical(term$structure, "K") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured sigma currently supports only one unlabelled q1 {.code relmat(1 | species, K = K)} intercept.",
      "i" = "Q inputs, slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_sigma_spatial_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "spatial") || !identical(term$structure, "coords") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured sigma currently supports only one unlabelled q1 {.code spatial(1 | site, coords = coords)} intercept.",
      "i" = "Mesh/range inputs, slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_sigma_phylo_interaction_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo_interaction") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured sigma currently supports only one unlabelled q1 {.code phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)} intercept.",
      "i" = "Slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_mu_animal_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "animal") || !identical(term$structure, "Ainv") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort("Zero-one-beta structured mu currently supports only one unlabelled q1 animal(1 | species, Ainv = Ainv) intercept.")
  }
  invisible(term)
}

validate_zero_one_beta_mu_relmat_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "relmat") || !identical(term$structure, "K") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort("Zero-one-beta structured mu currently supports only one unlabelled q1 relmat(1 | species, K = K) intercept.")
  }
  invisible(term)
}

validate_zero_one_beta_mu_spatial_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "spatial") || !identical(term$structure, "coords") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort("Zero-one-beta structured mu currently supports only one unlabelled q1 spatial(1 | site, coords = coords) intercept.")
  }
  invisible(term)
}

validate_zero_one_beta_mu_phylo_interaction_term <- function(term) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo_interaction") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort("Zero-one-beta structured mu currently supports only one unlabelled q1 phylo_interaction intercept.")
  }
  invisible(term)
}

validate_zero_one_beta_atom_phylo_term <- function(term, dpar) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured {.code {dpar}} currently supports only one unlabelled q1 {.code phylo(1 | species, tree = tree)} intercept.",
      "i" = "Structured {.code {dpar}} slopes, labels, non-phylogenetic providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_atom_animal_term <- function(term, dpar) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "animal") || !identical(term$structure, "Ainv") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured {.code {dpar}} currently supports only one unlabelled q1 {.code animal(1 | species, Ainv = Ainv)} intercept.",
      "i" = "Pedigree/A inputs, slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_atom_relmat_term <- function(term, dpar) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "relmat") || !identical(term$structure, "K") ||
      !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured {.code {dpar}} currently supports only one unlabelled q1 {.code relmat(1 | species, K = K)} intercept.",
      "i" = "Q inputs, slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_zero_one_beta_atom_spatial_term <- function(term, dpar) {
  if (is.null(term)) return(invisible(term))
  cli::cli_abort(c(
    "Zero-one-beta structured {.code {dpar}} spatial atoms are deferred, not implemented.",
    "i" = "The {.fn spatial} provider for zero-one-beta zoi/coi q1 atoms is fenced out pending the mesh/SPDE lane.",
    "i" = "Use {.fn phylo}, {.fn animal}, {.fn relmat}, or {.fn phylo_interaction} instead."
  ))
}

validate_zero_one_beta_atom_phylo_interaction_term <- function(term, dpar) {
  if (is.null(term)) return(invisible(term))
  if (!identical(term$type, "phylo_interaction") || !structured_term_is_intercept_only(term) || !is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Zero-one-beta structured {.code {dpar}} currently supports only one unlabelled q1 {.code phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)} intercept.",
      "i" = "Slopes, labels, other providers, and cross-parameter effects need separate recovery evidence."
    ))
  }
  invisible(term)
}

validate_cumulative_logit_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn cumulative_logit} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(score ~ x + (1 | id) + (0 + x | id))}.",
      "i" = "Correlated ordinal slopes, labelled covariance blocks, and cutpoint-varying random effects remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_binomial_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  has_correlated_block <- vapply(
    terms,
    function(term) term$type %in% c("correlated_slope", "correlated_block"),
    logical(1L)
  )
  if (any(has_correlated_block)) {
    term <- if (length(terms) == 1L) terms[[1L]] else NULL
    q <- if (is.null(term)) 0L else length(term$coef_names)
    supported <- !is.null(term) &&
      term$type %in% c("correlated_slope", "correlated_block") &&
      q >= 2L &&
      identical(term$coef_names[[1L]], "(Intercept)") &&
      all(term$coef_names[-1L] != "(Intercept)") &&
      is.null(term$covariance_label) &&
      (identical(term$type, "correlated_block") || q == 2L)
    if (!supported) {
      labels <- vapply(terms, `[[`, character(1L), "label")
      cli::cli_abort(c(
        "Binomial correlated random effects support one unlabelled block of size q >= 2 with an intercept.",
        "x" = "Requested random-effect term{?s}: {.code {labels}}.",
        "i" = "Use {.code (1 + x | id)} or {.code (1 + x + z + ... | id)} with numeric slopes.",
        "i" = "Labelled covariance blocks, additional random-effect terms, and blocks without an intercept remain unsupported."
      ))
    }
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        (!is.null(term$covariance_label) && !identical(term$type, "intercept"))
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Binomial {.code mu} supports independent random intercepts/slopes and one exact complete-data unlabelled correlated intercept-slope block.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(cbind(successes, failures) ~ x + (1 | id) + (0 + x | id))}.",
      "i" = "Labelled scalar intercepts are supported, as is the exact unlabelled q = 2 intercept-slope route; labelled slopes, labelled correlated blocks, and additional correlated blocks remain unsupported. Structured {.fn phylo}, {.fn relmat}, {.fn animal} and {.fn spatial} {.code mu} terms are checked by their own routes."
    ))
  }
  invisible(terms)
}

validate_positive_continuous_mu_random_terms <- function(terms, family_label) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  has_correlated_block <- vapply(
    terms,
    function(term) term$type %in% c("correlated_slope", "correlated_block"),
    logical(1L)
  )
  if (any(has_correlated_block)) {
    # Wave 3 admits exactly one complete-data unlabelled lognormal (1 + x | g)
    # block. Gamma and every other positive-continuous neighbour stay rejected.
    lognormal_wedge <-
      identical(family_label, "{.fn lognormal}") &&
      length(terms) == 1L &&
      identical(terms[[1L]]$type, "correlated_slope") &&
      is.null(terms[[1L]]$covariance_label)
    if (!lognormal_wedge) {
      labels <- vapply(terms, `[[`, character(1L), "label")
      cli::cli_abort(c(
        "Only independent {family_label} {.code mu} random intercepts and slopes are implemented in this slice.",
        "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
        "i" = "Use syntax like {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z)}.",
        "i" = "Ordinary {.fn lognormal} also admits one complete-data unlabelled {.code (1 + x | id)} block; Gamma and labelled covariance blocks remain rejected."
      ))
    }
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {family_label} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z)}.",
      "i" = "Ordinary {.fn lognormal} also admits one complete-data unlabelled {.code (1 + x | id)} block; correlated Gamma slopes, labelled covariance blocks, structured effects, and scale random effects remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_positive_continuous_sigma_random_terms <- function(
  terms,
  family_label,
  mu_terms = list(),
  allow_slopes = FALSE
) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  if (length(mu_terms) > 0L) {
    cli::cli_abort(c(
      "{family_label} {.code sigma} random intercepts cannot be combined with {.code mu} random effects in this first scale gate.",
      "x" = "The formula contains a {.code sigma} random effect plus an ordinary {.code mu} random effect.",
      "i" = "Fit the {family_label} mean random-effect model or the residual-scale random-intercept model separately until joint recovery tests exist."
    ))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% if (isTRUE(allow_slopes)) {
        c("intercept", "slope")
      } else {
        "intercept"
      }) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {family_label} {.code sigma} random {if (isTRUE(allow_slopes)) 'intercepts and slopes' else 'intercepts'} are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(y ~ x, sigma ~ z + (1 | id))}.",
      "i" = if (isTRUE(allow_slopes)) {
        "Labelled covariance blocks and cross-parameter covariance remain outside this slice."
      } else {
        "{family_label} {.code sigma} random slopes, labelled covariance blocks, and cross-parameter covariance remain planned until separate recovery tests exist."
      }
    ))
  }
  invisible(terms)
}

validate_tweedie_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn tweedie} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use {.code bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ z, nu ~ 1)}.",
      "i" = "Correlated tweedie slopes, labelled covariance blocks, and scale/shape random effects remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_tweedie_random_terms <- function(terms, dpar) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  cli::cli_abort(c(
    "{.fn tweedie} random effects are not implemented in this first fixed-effect slice.",
    "x" = "The {.code {dpar}} formula contains unsupported random-effect term{?s}: {.code {labels}}.",
    "i" = "Use fixed-effect formulas such as {.code bf(y ~ x, sigma ~ z, nu ~ 1)}.",
    "i" = "Tweedie random effects need their own likelihood, extractor, diagnostic, and simulation-recovery evidence."
  ))
}

validate_beta_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn beta} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(prop ~ x + (1 | id) + (0 + x | id), sigma ~ z)} for strict {.code (0, 1)} responses.",
      "i" = "The row-specific structured beta gates are the unlabelled {.fn animal} routes, one exact unlabelled q1 {.fn phylo} intercept, and one exact unlabelled q1 {.fn relmat} intercept in {.code mu}, with family {.code sigma} fixed-effect-only for these structured routes; correlated beta slopes, labelled covariance blocks, other structured effects, exact-boundary mass, and mixed bounded-response models remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_positive_continuous_structured_provider_surface <- function(
  entry,
  family_label
) {
  providers <- unique(vapply(entry$structured, `[[`, character(1L), "type"))
  if (length(providers) > 1L) {
    cli::cli_abort(c(
      "A {family_label} model can use only one structured {.code mu} provider at a time.",
      "x" = "The formula contains structured providers: {.val {providers}}.",
      "i" = "Fit one structured provider at a time for this pure-{.code mu} q=1 route."
    ))
  }
  admitted <- if (identical(family_label, "Gamma")) {
    c("phylo", "relmat", "animal", "spatial")
  } else {
    c("phylo", "relmat")
  }
  unsupported <- setdiff(providers, admitted)
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{family_label} structured {.code mu} effects do not admit {.fn {unsupported}} in this route.",
      "i" = "Use an unlabelled intercept with an admitted structured provider, or remove the structured term."
    ))
  }
  invisible(NULL)
}

validate_positive_continuous_sigma_structured_surface <- function(
  entry,
  family_label
) {
  providers <- unique(vapply(entry$structured, `[[`, character(1L), "type"))
  if (length(providers) > 0L) {
    cli::cli_abort(c(
      "{family_label} structured effects are admitted only in {.code mu} in this route.",
      "x" = "The {.code sigma} formula contains structured provider{?s}: {.val {providers}}.",
      "i" = "Keep {.code sigma} fixed-effect and move one unlabelled q=1 {.fn phylo} or {.fn relmat} intercept to {.code mu}."
    ))
  }
  invisible(NULL)
}

select_positive_continuous_mu_structured_term <- function(
  structured_terms,
  family_label
) {
  active <- names(structured_terms)[
    !vapply(structured_terms, is.null, logical(1L))
  ]
  if (length(active) > 1L) {
    cli::cli_abort(c(
      "A {family_label} model can use only one structured {.code mu} provider at a time.",
      "x" = "The formula contains structured providers: {.val {active}}.",
      "i" = "Fit either {.fn phylo} or {.fn relmat}, not both, for this pure-{.code mu} q=1 route."
    ))
  }
  if (length(active) == 0L) {
    return(NULL)
  }
  structured_terms[[active]]
}

validate_positive_continuous_mu_structured_term <- function(
  term,
  family_label,
  preserve_gamma_relmat_slope = FALSE,
  allow_gamma_animal_slope_only = FALSE,
  allow_gamma_phylo_slope = FALSE,
  allow_gamma_spatial_slope = FALSE
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (isTRUE(allow_gamma_spatial_slope) && identical(family_label, "Gamma") &&
      identical(marker, "spatial") && identical(term$structure, "coords") &&
      (structured_term_is_intercept_one_slope(term) ||
        structured_term_is_slope_only(term))) {
    if (!is.null(term$covariance_label)) {
      cli::cli_abort(c(
        "Gamma coordinate-spatial mu effects support only unlabelled independent coefficients.",
        "i" = "Remove the covariance label from {.code spatial(1 + x | id, coords = coords)}."
      ))
    }
    return(invisible(NULL))
  }
  if (isTRUE(allow_gamma_phylo_slope) && identical(family_label, "Gamma") &&
      identical(marker, "phylo") &&
      (structured_term_is_intercept_one_slope(term) ||
        structured_term_is_slope_only(term))) {
    # b32: one labelled intercept plus one slope is admitted (SD formulas
    # are required later, in the Gamma spec builder).
    if (!is.null(term$covariance_label) &&
        !(structured_term_is_intercept_one_slope(term) &&
          identical(term$coef_names[[1L]], "(Intercept)"))) {
      cli::cli_abort(c(
        "Gamma phylogenetic mu effects support only unlabelled independent coefficients.",
        "i" = "Remove the covariance label from {.code phylo(1 + x | id, tree = tree)}."
      ))
    }
    return(invisible(NULL))
  }
  if (
    isTRUE(preserve_gamma_relmat_slope) &&
      identical(family_label, "Gamma") &&
      identical(marker, "relmat")
  ) {
    return(validate_gamma_relmat_mu_structured_term(term))
  }
  if (
    isTRUE(allow_gamma_animal_slope_only) &&
      identical(family_label, "Gamma") &&
      identical(marker, "animal") &&
      (structured_term_is_slope_only(term) ||
        (length(term$coef_names) == 2L &&
          identical(term$coef_names[[1L]], "(Intercept)") &&
          !identical(term$coef_names[[2L]], "(Intercept)")))
  ) {
    labelled_intercept_slope <- !is.null(term$covariance_label) &&
      length(term$coef_names) == 2L &&
      identical(term$coef_names[[1L]], "(Intercept)")
    if (!is.null(term$covariance_label) && !labelled_intercept_slope) {
      cli::cli_abort(c(
        "Gamma animal {.code mu} effects support a covariance label only on one intercept plus one numeric slope.",
        "x" = "Requested labelled structured term: {.code {term$label}}.",
        "i" = "Use {.code animal(1 + x | p | id, A = A)} with one {.code sd()} formula per coefficient, or remove the label for independent coefficients."
      ))
    }
    if (length(term$coef_names) > 1L &&
        (length(term$coef_names) != 2L ||
          !identical(term$coef_names[[1L]], "(Intercept)"))) {
      cli::cli_abort(c(
        "Gamma animal {.code mu} SD regression currently supports an intercept plus one independent numeric slope.",
        "x" = "Requested coefficients are {.val {term$coef_names}}.",
        "i" = "Use one intercept and one numeric slope in {.code animal(1 + x | id, ...)}."
      ))
    }
    return(invisible(NULL))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{family_label} {.fn {marker}} {.code mu} effects support only an unlabelled q=1 intercept.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Remove the covariance label and use an unlabelled {.code 1 | {term$group}} term."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
  object_argument <- if (identical(marker, "phylo")) {
      "tree = tree"
  } else if (identical(marker, "animal")) {
    "pedigree = A"
    } else {
      "K = K"
    }
    cli::cli_abort(c(
      "{family_label} {.fn {marker}} {.code mu} effects are intercept-only in this q=1 route.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code {marker}(1 | {term$group}, {object_argument})}; structured slopes remain deferred."
    ))
  }
  invisible(NULL)
}

validate_positive_continuous_structured_combinations <- function(
  term,
  mu_terms,
  sigma_terms,
  family_label,
  preserve_gamma_relmat = FALSE
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (
    isTRUE(preserve_gamma_relmat) &&
      identical(family_label, "Gamma") &&
      identical(marker, "relmat") &&
      !structured_term_is_slope_only(term)
  ) {
    return(invisible(NULL))
  }
  # One unlabelled ordinary intercept alongside one unlabelled q1 structured
  # intercept (animal, phylo or spatial) is admitted for Gamma, as for relmat.
  if (
    isTRUE(preserve_gamma_relmat) &&
      identical(family_label, "Gamma") &&
      marker %in% c("animal", "phylo", "spatial") &&
      structured_term_is_intercept_only(term) &&
      is.null(term$covariance_label) &&
      length(mu_terms) == 1L &&
      identical(mu_terms[[1L]]$type, "intercept") &&
      is.null(mu_terms[[1L]]$covariance_label) &&
      length(sigma_terms) == 0L
  ) {
    return(invisible(NULL))
  }
  if (length(mu_terms) > 0L) {
    cli::cli_abort(c(
      "A {family_label} ordinary and structured {.code mu} random layer cannot be combined in this route.",
      "i" = "Fit either the ordinary random effect or {.code {marker}(1 | {term$group}, ...)}, not both."
    ))
  }
  if (length(sigma_terms) > 0L) {
    cli::cli_abort(c(
      "A {family_label} structured {.code mu} effect requires a fixed-effect {.code sigma} formula in this pure-{.code mu} route.",
      "i" = "Remove the ordinary {.code sigma} random effect and keep a formula such as {.code sigma ~ z}."
    ))
  }
  invisible(NULL)
}

validate_gamma_relmat_mu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "relmat")) {
    cli::cli_abort(c(
      "{.fn Gamma} structured {.code mu} effects currently admit only the first {.fn relmat} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn spatial}, {.fn animal}, structured slopes, scale routes, q2/q4, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label) &&
      !(structured_term_is_intercept_one_slope(term) &&
        identical(term$coef_names[[1L]], "(Intercept)"))) {
    cli::cli_abort(c(
      "{.fn Gamma} {.fn relmat} {.code mu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code relmat(1 | id, K = K)} or {.code relmat(1 | id, Q = Q)} for the v1.0 recovery gate."
    ))
  }
  if (
    !structured_term_is_intercept_only(term) &&
      !structured_term_is_intercept_one_slope(term) &&
      !structured_term_is_slope_only(term)
  ) {
    cli::cli_abort(c(
      "{.fn Gamma} {.fn relmat} {.code mu} effects currently support only unlabelled intercept-only, one-slope, or slope-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code relmat(1 | id, K = K)} or the {.code 1 + x} one-slope form; multiple or labelled Gamma slopes, q2/q4 covariance, and scale-side routes remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_truncated_nbinom2_relmat_hu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "relmat")) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} structured {.code hu} effects currently admit only the first {.fn relmat} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn spatial}, {.fn animal}, structured slopes, q2/q4, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} {.fn relmat} {.code hu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code hu ~ relmat(1 | id, K = K)} or {.code hu ~ relmat(1 | id, Q = Q)} for the v1.0 local-fit gate."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
    cli::cli_abort(c(
      "{.fn truncated_nbinom2} {.fn relmat} {.code hu} effects currently support only intercept-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Structured hurdle slopes, q2/q4 covariance, and cross-parameter routes remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_beta_animal_mu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "animal")) {
    cli::cli_abort(c(
      "{.fn beta} structured {.code mu} effects currently admit only the first {.fn animal} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn spatial}, {.fn relmat}, structured slopes, q2/q4, and zero-one-inflated beta routes deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn beta} {.fn animal} {.code mu} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code animal(1 | id, pedigree = ped)}, {.code animal(1 | id, A = A)}, or {.code animal(1 | id, Ainv = Ainv)} for the v1.0 recovery gate."
    ))
  }
  if (
    !structured_term_is_intercept_only(term) &&
      !structured_term_is_intercept_one_slope(term)
  ) {
    cli::cli_abort(c(
      "{.fn beta} {.fn animal} {.code mu} effects currently support only unlabelled intercept-only or one-slope structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code animal(1 | id, pedigree = ped)} or the {.code 1 + x} one-slope form; multiple or labelled beta slopes, q2/q4 covariance, and scale-side routes remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_beta_phylo_mu_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn beta} {.fn phylo} {.code mu} effects currently support only unlabelled intercept or intercept-plus-one-slope terms.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code phylo(1 | id, tree = tree)}; labelled covariance and wider beta blocks remain deferred."
    ))
  }
  if (!structured_term_is_intercept_only(term) &&
      !structured_term_is_intercept_one_slope(term)) {
    cli::cli_abort(c(
      "{.fn beta} {.fn phylo} {.code mu} effects currently support only an intercept or an intercept plus one numeric slope.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code phylo(1 | id, tree = tree)} or {.code phylo(1 + x | id, tree = tree)}; slope-only and multiple-slope terms remain deferred."
    ))
  }
  invisible(NULL)
}

validate_binomial_structured_mu_term <- function(
  term,
  re_terms,
  allow_ordinary = FALSE,
  allow_relmat_iid = FALSE,
  allow_animal_iid = FALSE,
  allow_animal_slope = FALSE,
  allow_phylo_slope = FALSE,
  allow_relmat_slope = FALSE,
  allow_relmat_q2_base = FALSE,
  allow_phylo_q2_base = FALSE,
  allow_spatial_q2_base = FALSE,
  allow_animal_q2_base = FALSE,
  allow_labelled_q2 = FALSE,
  allow_spatial_slope = FALSE,
  allow_phylo_interaction = FALSE,
  allow_phylo_interaction_slope = FALSE
) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  example <- if (identical(marker, "relmat")) {
    "relmat(1 | id, K = K)"
  } else if (identical(marker, "animal")) {
    "animal(1 | id, A = A)"
  } else if (identical(marker, "phylo_interaction")) {
    "phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)"
  } else {
    "phylo(1 | id, tree = tree)"
  }
  if (!is.null(term$covariance_label) && !isTRUE(allow_labelled_q2)) {
    cli::cli_abort(c(
      "Binomial {.fn {marker}} {.code mu} effects currently support only an unlabelled q1 intercept.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code {example}}; labelled covariance blocks remain deferred."
    ))
  }
  supported_animal_slope <-
    isTRUE(allow_animal_slope) &&
    identical(marker, "animal") &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  supported_phylo_slope <-
    isTRUE(allow_phylo_slope) &&
    identical(marker, "phylo") &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  supported_relmat_slope <-
    isTRUE(allow_relmat_slope) &&
    identical(marker, "relmat") &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  supported_relmat_q2_base <-
    isTRUE(allow_relmat_q2_base) &&
    identical(marker, "relmat") &&
    structured_term_is_intercept_one_slope(term)
  supported_phylo_q2_base <-
    isTRUE(allow_phylo_q2_base) &&
    identical(marker, "phylo") &&
    structured_term_is_intercept_one_slope(term)
  supported_spatial_q2_base <-
    isTRUE(allow_spatial_q2_base) &&
    identical(marker, "spatial") &&
    structured_term_is_intercept_one_slope(term)
  supported_animal_q2_base <-
    isTRUE(allow_animal_q2_base) &&
    identical(marker, "animal") &&
    structured_term_is_intercept_one_slope(term)
  supported_spatial_slope <-
    isTRUE(allow_spatial_slope) &&
    identical(marker, "spatial") &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  supported_phylo_interaction <-
    isTRUE(allow_phylo_interaction) &&
    identical(marker, "phylo_interaction") &&
    structured_term_is_intercept_only(term)
  supported_phylo_interaction_slope <-
    isTRUE(allow_phylo_interaction_slope) &&
    identical(marker, "phylo_interaction") &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  if (!structured_term_is_intercept_only(term) &&
      !supported_animal_slope && !supported_phylo_slope &&
      !supported_relmat_slope && !supported_spatial_slope &&
      !supported_relmat_q2_base && !supported_animal_q2_base &&
      !supported_phylo_q2_base && !supported_spatial_q2_base &&
      !supported_phylo_interaction && !supported_phylo_interaction_slope) {
    cli::cli_abort(c(
      "Binomial {.fn {marker}} {.code mu} effects currently support only an intercept-only q1 term.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = if (identical(marker, "animal")) {
        "Use {.code {example}}; animal effects also admit one unlabelled slope-only coefficient, with or without its matching direct-SD formula."
      } else if (identical(marker, "relmat")) {
        "Use {.code {example}}; a related-matrix slope requires one matching predictor-dependent SD formula and no additional random effects."
      } else if (identical(marker, "spatial")) {
        "Use {.code {example}}; a coordinate-spatial slope requires one matching predictor-dependent SD formula and no additional random effects."
      } else {
        "Use {.code {example}}; a predictor-dependent phylogenetic slope currently requires one unlabelled slope-only coefficient, one matching phylogenetic SD formula, and no additional random effects."
      }
    ))
  }
  if (length(re_terms) > 0L && !isTRUE(allow_ordinary) &&
      !isTRUE(allow_relmat_iid) &&
      !isTRUE(allow_animal_iid) && !isTRUE(allow_phylo_interaction)) {
    cli::cli_abort(c(
      "A binomial {.fn {marker}} term in this route must be fitted without ordinary random effects.",
      "i" = "Use {.code {example}} on its own, or remove the structured term."
    ))
  }
  invisible(NULL)
}

validate_beta_animal_sigma_structured_term <- function(term) {
  if (is.null(term)) {
    return(invisible(NULL))
  }
  marker <- structured_mu_type(term)
  if (!identical(marker, "animal")) {
    cli::cli_abort(c(
      "{.fn beta} structured {.code sigma} effects currently admit only the first {.fn animal} intercept gate.",
      "x" = "Requested structured effect type: {.val {marker}}.",
      "i" = "Keep {.fn phylo}, {.fn spatial}, {.fn relmat}, structured slopes, q2/q4, zero-one-inflated beta routes, REML, and AI-REML deferred until row-specific recovery evidence exists."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "{.fn beta} {.fn animal} {.code sigma} effects currently support only unlabelled q=1 intercepts.",
      "x" = "Requested labelled structured term: {.code {term$label}}.",
      "i" = "Use {.code sigma ~ animal(1 | id, pedigree = ped)}, {.code sigma ~ animal(1 | id, A = A)}, or {.code sigma ~ animal(1 | id, Ainv = Ainv)} for the v1.0 recovery gate."
    ))
  }
  if (!structured_term_is_intercept_only(term)) {
    cli::cli_abort(c(
      "{.fn beta} {.fn animal} {.code sigma} effects currently support only intercept-only structured terms.",
      "x" = "Requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Structured beta scale slopes, q2/q4 covariance, and multi-endpoint routes remain post-v1.0 design work."
    ))
  }
  invisible(NULL)
}

validate_beta_sigma_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  cli::cli_abort(c(
    "Non-Gaussian {.code sigma} random effects are not implemented for {.fn beta}.",
    "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
    "i" = "Use the row-specific known-covariance gate {.code sigma ~ animal(1 | id, ...)} for the beta scale recovery smoke; ordinary beta scale random effects and other scale routes need separate recovery tests."
  ))
}

validate_beta_binomial_mu_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  unsupported <- vapply(
    terms,
    function(term) {
      !(term$type %in% c("intercept", "slope")) ||
        !is.null(term$covariance_label)
    },
    logical(1L)
  )
  if (any(unsupported)) {
    labels <- vapply(terms[unsupported], `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Only independent {.fn beta_binomial} {.code mu} random intercepts and slopes are implemented in this slice.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}.",
      "i" = "Use syntax like {.code bf(cbind(success, failure) ~ x + (1 | id) + (0 + x | id), sigma ~ z)} for counted successes out of known trials.",
      "i" = "Correlated beta-binomial slopes, labelled covariance blocks, structured effects, scale random effects, zero-one inflation, and mixed bounded-response models remain planned until separate recovery tests exist."
    ))
  }
  invisible(terms)
}

validate_beta_binomial_sigma_random_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(invisible(terms))
  }
  supported <- length(terms) == 1L &&
    terms[[1L]]$type %in% c("intercept", "slope") &&
    length(terms[[1L]]$coef_names) == 1L
  if (!supported) {
    labels <- vapply(terms, `[[`, character(1L), "label")
    cli::cli_abort(c(
      "Beta-binomial currently supports one ordinary {.code sigma} random intercept or independent numeric slope.",
      "x" = "Unsupported random-effect term{?s}: {.code {labels}}."
    ))
  }
  invisible(terms)
}

# Formula markers such as `meta_V()` return NULL. Users often pass them after
# `data =` and `family =`, so R binds the call to `weights`, not `...` (#1900).
drm_abort_misplaced_formula_markers <- function(
  call,
  call_env = parent.frame()
) {
  if (!is.call(call)) {
    return(invisible(NULL))
  }
  marker_names <- character(0)
  arg_names <- names(call)
  if (length(call) < 2L) {
    return(invisible(NULL))
  }
  if (is.null(arg_names)) {
    arg_names <- rep("", length(call))
  }
  for (i in seq(2L, length(call))) {
    nm <- arg_names[[i]]
    expr <- call[[i]]
    if (identical(nm, "formula")) {
      next
    }
    if (identical(nm, "...")) {
      for (dot_expr in as.list(expr)) {
        if (is.call(dot_expr)) {
          fn_name <- drm_call_name(dot_expr)
          if (fn_name %in% c("meta_V", "meta_known_V")) {
            marker_names <- c(marker_names, fn_name)
          }
        }
      }
      next
    }
    if (is.call(expr)) {
      fn_name <- drm_call_name(expr)
      if (fn_name %in% c("meta_V", "meta_known_V")) {
        marker_names <- c(marker_names, fn_name)
      }
    }
  }
  if (length(marker_names) == 0L) {
    return(invisible(NULL))
  }
  marker_names <- unique(marker_names)
  cli::cli_abort(
    c(
      "Formula marker{?s} {.fn {marker_names}} must appear inside {.fn bf}, not in {.fn drmTMB} arguments such as {.arg weights} or {.arg ...}.",
      "i" = "Use syntax such as {.code bf(yi ~ x + meta_V(V = vi), sigma ~ 1)}."
    ),
    class = "drmTMB_formula_marker_dots_error",
    call = call_env
  )
}

# Name the arguments that reached `drmTMB(...)` instead of evaluating them
# (#1486). `subset` and `na.action` are common lm()/glm() habits, so they get a
# concrete next step; misspelt formals (`weigths =`) are visible by name.
drm_abort_unused_dots <- function(
  dot_names,
  n_dots = length(dot_names),
  call = parent.frame()
) {
  if (is.null(dot_names)) {
    dot_names <- rep("", n_dots)
  }
  named <- dot_names[nzchar(dot_names)]
  n_unnamed <- sum(!nzchar(dot_names))
  bullets <- c(
    "{.fn drmTMB} does not use extra arguments in {.arg ...}."
  )
  if (length(named) > 0L) {
    bullets <- c(
      bullets,
      "x" = "Unused argument{?s}: {.arg {named}}."
    )
  }
  if (n_unnamed > 0L) {
    bullets <- c(
      bullets,
      "x" = paste0(
        n_unnamed,
        " unnamed extra argument", if (n_unnamed > 1L) "s" else "",
        "; name every argument after {.arg data}."
      )
    )
  }
  if ("subset" %in% named) {
    bullets <- c(
      bullets,
      "i" = "Subset {.arg data} before fitting, for example {.code data = subset(d, cyl == 4)}."
    )
  }
  if ("na.action" %in% named) {
    bullets <- c(
      bullets,
      "i" = "Use {.arg missing} with {.fn miss_control} to choose how missing values are handled."
    )
  }
  if (length(named) > 0L && !all(named %in% c("subset", "na.action"))) {
    bullets <- c(
      bullets,
      "i" = "Check the spelling against the arguments of {.fn drmTMB}."
    )
  }
  cli::cli_abort(bullets, class = "drmTMB_unused_dots_error", call = call)
}

# Drop unused levels only from factor columns that appear in plain fixed-effect
# terms of some distributional-parameter formula (Dinnage audit Md-E). A column
# is protected -- its levels are left alone -- when it is a response (`lhs` of
# any entry), or appears inside a random bar `(... | g)`, or inside a marker
# call whose argument set is a declared contract (`mi()`, `phylo()`,
# `relmat()`, `spatial()`, `meta_V()`, `precision()`). Protection wins over use
# so a variable serving both roles is never re-levelled.
# A factor or text column that enters the design as itself needs two observed
# levels, or `model.matrix()` stops with its contrasts error (#1731). A column
# used only inside a call such as `interaction()` or `offset()` does not.
# Levels are counted over the rows the fit will use: rows complete in the
# fixed-effect predictors and, when `drop_response` is TRUE, in the responses.
drm_droplevels_fixed_predictors <- function(data, formula, drop_response = TRUE) {
  entries <- formula$entries
  if (is.null(entries)) {
    return(data)
  }
  protected_calls <- c("mi", "phylo", "relmat", "spatial", "meta_V", "precision")
  protect <- character(0)
  use <- character(0)
  direct <- character(0)
  response <- character(0)
  for (entry in entries) {
    if (!is.null(entry$lhs)) {
      protect <- c(protect, all.vars(entry$lhs))
      if (!is.null(entry$response) && !is.na(entry$response)) {
        response <- c(response, all.vars(entry$lhs))
      }
    }
    if (is.null(entry$rhs)) {
      next
    }
    for (term in flatten_plus_terms(entry$rhs)) {
      term_names <- all.names(term)
      if (is_random_bar_call(term) || any(term_names %in% c("|", "||", protected_calls))) {
        protect <- c(protect, all.vars(term))
      } else {
        use <- c(use, all.vars(term))
        direct <- c(direct, drm_direct_term_columns(term))
      }
    }
  }
  cols <- setdiff(intersect(unique(use), names(data)), unique(protect))
  complete_in <- c(cols, if (drop_response) intersect(response, names(data)))
  rows <- rep(TRUE, nrow(data))
  for (name in unique(complete_in)) {
    rows <- rows & stats::complete.cases(data[[name]])
  }
  # With no usable row, the later missing-data checks give the clearer error.
  if (!any(rows)) {
    rows <- !logical(nrow(data))
  }
  for (col in cols) {
    column <- data[[col]]
    if (col %in% direct && (is.factor(column) || is.character(column))) {
      used <- unique(as.character(column[rows & !is.na(column)]))
      if (length(used) < 2L) {
        where <- if (length(unique(as.character(column[!is.na(column)]))) > length(used)) {
          "the rows of {.arg data} that the fit uses"
        } else {
          "{.arg data}"
        }
        detail <- if (length(used) == 0L) {
          paste0("{.field {col}} has no non-missing values in ", where, ".")
        } else {
          paste0("{.field {col}} has only {length(used)} level{?s} present in ", where, ": {.val {used}}.")
        }
        cli::cli_abort(
          c(
            "Fixed-effect factor {.field {col}} must have at least two levels.",
            "x" = detail,
            "i" = "Remove {.field {col}} from the formula, or keep observations from at least two levels."
          ),
          class = "drmTMB_one_level_factor"
        )
      }
    }
    if (is.factor(data[[col]])) {
      dropped <- setdiff(levels(data[[col]]), levels(droplevels(data[[col]])))
      if (length(dropped) > 0L) {
        cli::cli_inform(
          c(
            "Dropped {length(dropped)} unused factor level{?s} from {.field {col}}: {.val {dropped}}.",
            "i" = "Call {.code droplevels()} on the data before fitting to silence this message."
          ),
          class = "drmTMB_dropped_factor_levels"
        )
      }
      data[[col]] <- drm_droplevels_keep_contrasts_factor(data[[col]])
    }
  }
  data
}

# Columns that enter a fixed-effect term as themselves: names reached through
# formula operators only, not through any other call.
drm_direct_term_columns <- function(expr) {
  if (is.name(expr)) {
    return(as.character(expr))
  }
  operators <- c("(", "+", "-", ":", "*", "/", "^", "%in%")
  if (is.call(expr) && is.name(expr[[1L]]) &&
      as.character(expr[[1L]]) %in% operators) {
    return(unlist(lapply(as.list(expr)[-1L], drm_direct_term_columns)))
  }
  character(0)
}

# Shared by the native TMB builders and the Julia bridge pre-check (#1776) so
# both engines refuse an all-singleton grouping variable with one wording.
drm_refuse_all_singleton_groups <- function(group, group_name, implementation) {
  if (all(tabulate(as.integer(factor(group))) == 1L)) {
    cli::cli_abort(c(
      "Random-effect grouping variable {.field {group_name}} has only singleton groups.",
      "x" = "At least one group must have repeated observations in {implementation}."
    ))
  }
  invisible(NULL)
}

is_random_bar_call <- function(expr) {
  expr <- strip_parens(expr)
  is.call(expr) && identical(expr[[1L]], as.name("|"))
}

parse_random_sigma_term <- function(expr, dpar) {
  expr <- strip_parens(expr)
  lhs <- expr[[2L]]
  group <- expr[[3L]]
  covariance_label <- NULL

  if (is_random_bar_call(lhs)) {
    nested <- strip_parens(lhs)
    lhs <- nested[[2L]]
    covariance_label_expr <- nested[[3L]]
    if (!is.symbol(covariance_label_expr)) {
      cli::cli_abort(c(
        "Random-effect covariance-block labels must be simple names.",
        "x" = "Use syntax like {.code {dpar} ~ z + (1 | p | id)}."
      ))
    }
    covariance_label <- as.character(covariance_label_expr)
    validate_random_mu_covariance_label(covariance_label)
  }
  if (!is.symbol(group)) {
    cli::cli_abort(c(
      "Random-effect grouping terms must be simple variables.",
      "x" = "Use syntax like {.code {dpar} ~ z + (1 | id)}."
    ))
  }

  lhs <- strip_parens(lhs)
  if (is_intercept_one(lhs)) {
    group_name <- as.character(group)
    return(list(
      type = "intercept",
      variable = NA_character_,
      variables = NA_character_,
      coef_names = "(Intercept)",
      label = format_random_mu_label("1", group_name, covariance_label),
      group = group_name,
      covariance_label = covariance_label
    ))
  }
  if (!dpar %in% c("sigma", "sigma1", "sigma2")) {
    cli::cli_abort(c(
      "Only bivariate residual-scale random intercepts are implemented for {.code {dpar}}.",
      "x" = "Use matching terms such as {.code {dpar} = ~ z + (1 | p | id)}.",
      "i" = "Residual-scale random slopes in bivariate models remain planned.",
      "i" = "The ordinary all-four q8 diagnostic route requires matching one-slope terms in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}; this error is for a residual-scale-only or mismatched q8-shaped request."
    ))
  }

  coef <- parse_random_mu_lhs(
    lhs,
    dpar = dpar,
    group = as.character(group),
    covariance_label = covariance_label
  )
  # Correlated residual-scale intercept-slope blocks are implemented (2026-07-08):
  #   * univariate, UNLABELLED: `sigma ~ z + (1 + x | id)` (same-dpar sigma
  #     intercept <-> slope correlation; C++ model_type == 1 conditions u_sigma on its
  #     paired intercept exactly as the bivariate loop does), and the multi-slope
  #     `(1 + x1 + x2 | id)` generalisation.
  #   * bivariate, LABELLED: the existing cross-response `sigma1`/`sigma2` allowance.
  sigma_correlated_ok <-
    (identical(dpar, "sigma") &&
      is.null(covariance_label) &&
      coef$type %in% c("correlated_slope", "correlated_block")) ||
    (dpar %in%
      c("sigma1", "sigma2") &&
      !is.null(covariance_label) &&
      coef$type %in% c("correlated_slope", "correlated_block"))
  # Check the LABELLED univariate sigma case first: it is a more specific
  # rejection than the generic shape guard below, and `(1 + x | p | id)` would
  # otherwise be swallowed by it (`coef$type == "correlated_block"`), leaving
  # the user with generic advice instead of the labelled-block explanation.
  if (!is.null(covariance_label) && identical(dpar, "sigma")) {
    cli::cli_abort(c(
      "Labelled residual-scale random-slope covariance blocks are not implemented yet.",
      "x" = "Use an unlabelled independent slope such as {.code sigma ~ z + (0 + x | id)}.",
      "i" = "The first labelled slope covariance slice is bivariate and same-response only, such as {.code mu1} with {.code sigma1}."
    ))
  }
  if (!identical(coef$type, "slope") && !sigma_correlated_ok) {
    cli::cli_abort(c(
      "This residual-scale random-effect shape is not implemented for {.code sigma}.",
      "x" = "Use {.code sigma ~ z + (1 | id)}, {.code sigma ~ z + (0 + x | id)}, or a correlated block {.code sigma ~ z + (1 + x | id)}.",
      "i" = "Labelled univariate residual-scale slope covariance blocks remain planned."
    ))
  }

  c(
    coef,
    list(group = as.character(group), covariance_label = covariance_label)
  )
}

parse_random_mu_term <- function(expr, dpar) {
  expr <- strip_parens(expr)
  lhs <- expr[[2L]]
  group <- expr[[3L]]
  covariance_label <- NULL

  if (is_random_bar_call(lhs)) {
    nested <- strip_parens(lhs)
    lhs <- nested[[2L]]
    covariance_label_expr <- nested[[3L]]
    if (!is.symbol(covariance_label_expr)) {
      cli::cli_abort(c(
        "Random-effect covariance-block labels must be simple names.",
        "x" = "Use syntax like {.code (1 | p | id)} or {.code (1 + x | p | id)}."
      ))
    }
    covariance_label <- as.character(covariance_label_expr)
    validate_random_mu_covariance_label(covariance_label)
  }
  if (!is.symbol(group)) {
    cli::cli_abort(c(
      "Random-effect grouping terms must be simple variables.",
      "x" = "Use syntax like {.code (1 | id)}, {.code (0 + x | id)}, or {.code (1 + x | p | id)}."
    ))
  }

  group_name <- as.character(group)
  coef <- parse_random_mu_lhs(
    lhs,
    dpar = dpar,
    group = group_name,
    covariance_label = covariance_label
  )
  c(coef, list(group = group_name, covariance_label = covariance_label))
}

is_intercept_one <- function(expr) {
  is.numeric(expr) && length(expr) == 1L && identical(as.numeric(expr), 1)
}

is_zero_term <- function(expr) {
  is.numeric(expr) && length(expr) == 1L && identical(as.numeric(expr), 0)
}

parse_random_mu_lhs <- function(lhs, dpar, group, covariance_label = NULL) {
  lhs <- strip_parens(lhs)
  if (is_intercept_one(lhs)) {
    return(list(
      type = "intercept",
      variable = NA_character_,
      variables = NA_character_,
      coef_names = "(Intercept)",
      label = format_random_mu_label("1", group, covariance_label)
    ))
  }

  pieces <- flatten_plus_terms(lhs)
  zero <- vapply(pieces, is_zero_term, logical(1))
  non_zero <- pieces[!zero]
  if (any(zero) && length(non_zero) == 1L && is.symbol(non_zero[[1L]])) {
    variable <- as.character(non_zero[[1L]])
    return(list(
      type = "slope",
      variable = variable,
      variables = variable,
      coef_names = variable,
      label = format_random_mu_label(
        paste0("0 + ", variable),
        group,
        covariance_label
      )
    ))
  }

  one <- vapply(pieces, is_intercept_one, logical(1))
  symbol <- vapply(pieces, is.symbol, logical(1))
  if (
    !any(zero) &&
      sum(one) <= 1L &&
      sum(symbol) >= 1L &&
      length(pieces) == sum(one) + sum(symbol)
  ) {
    variables <- vapply(pieces[symbol], as.character, character(1L))
    lhs_label <- paste(c("1", variables), collapse = " + ")
    return(list(
      type = if (length(variables) == 1L) {
        "correlated_slope"
      } else {
        "correlated_block"
      },
      variable = if (length(variables) == 1L) variables else NA_character_,
      variables = variables,
      coef_names = c("(Intercept)", variables),
      label = format_random_mu_label(
        lhs_label,
        group,
        covariance_label
      )
    ))
  }

  cli::cli_abort(c(
    "Only random intercepts, independent random slopes, and correlated intercept-slope blocks are implemented for {.code {dpar}}.",
    "x" = "Use {.code (1 | id)} for a random intercept or {.code (0 + x | id)} for a random slope.",
    "i" = "Use {.code (1 + x | id)} or {.code (1 + x | p | id)} for a correlated random intercept and one numeric slope.",
    "i" = "Use {.code (1 + x1 + x2 | id)} for an ordinary Gaussian location block with two numeric slopes."
  ))
}

validate_random_mu_covariance_label <- function(label) {
  reserved <- c(
    "mu",
    "mu1",
    "mu2",
    "sigma",
    "sigma1",
    "sigma2",
    "rho",
    "rho12",
    "nu",
    "skew",
    "kurtosis",
    "shape",
    "zi",
    "hu",
    "zoi",
    "coi",
    "phi"
  )
  if (label %in% reserved) {
    cli::cli_abort(c(
      "Random-effect covariance-block labels cannot use reserved distributional parameter names.",
      "x" = "{.code {label}} is reserved for a model parameter.",
      "i" = "Use a neutral label such as {.code p}, {.code q}, or {.code block1}."
    ))
  }
  invisible(label)
}

format_random_mu_label <- function(lhs_label, group, covariance_label = NULL) {
  if (is.null(covariance_label)) {
    return(paste0("(", lhs_label, " | ", group, ")"))
  }
  paste0("(", lhs_label, " | ", covariance_label, " | ", group, ")")
}

format_random_mu_cor_label <- function(
  coef_names,
  group,
  covariance_label = NULL
) {
  group_label <- if (is.null(covariance_label)) {
    group
  } else {
    paste0(covariance_label, " | ", group)
  }
  paste0(
    "cor(",
    coef_names[[1L]],
    ",",
    coef_names[[2L]],
    " | ",
    group_label,
    ")"
  )
}

format_biv_mu_cor_label <- function(
  group,
  covariance_label,
  coef_name = "(Intercept)"
) {
  paste0(
    "cor(mu1:",
    coef_name,
    ",mu2:",
    coef_name,
    " | ",
    covariance_label,
    " | ",
    group,
    ")"
  )
}

format_biv_sigma_cor_label <- function(
  group,
  covariance_label,
  coef_name = "(Intercept)"
) {
  paste0(
    "cor(sigma1:",
    coef_name,
    ",sigma2:",
    coef_name,
    " | ",
    covariance_label,
    " | ",
    group,
    ")"
  )
}

format_mu_sigma_cor_label <- function(group, covariance_label) {
  format_cross_dpar_cor_label("mu", "sigma", group, covariance_label)
}

format_cross_dpar_cor_label <- function(
  from_dpar,
  to_dpar,
  group,
  covariance_label,
  from_coef = "(Intercept)",
  to_coef = "(Intercept)"
) {
  paste0(
    "cor(",
    from_dpar,
    ":",
    from_coef,
    ",",
    to_dpar,
    ":",
    to_coef,
    " | ",
    covariance_label,
    " | ",
    group,
    ")"
  )
}

random_effect_vars <- function(terms) {
  if (length(terms) == 0L) {
    return(character())
  }
  variables <- unlist(lapply(terms, `[[`, "variables"), use.names = FALSE)
  unique(c(
    vapply(terms, `[[`, character(1), "group"),
    variables[!is.na(variables)]
  ))
}

is_qgt2_random_mu_term <- function(term) {
  length(term$coef_names) > 2L
}

remove_qgt2_random_mu_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(terms)
  }
  keep <- !vapply(terms, is_qgt2_random_mu_term, logical(1L))
  terms[keep]
}

extract_gaussian_mu_phylo_term <- function(entry, dpar = entry$dpar) {
  terms <- flatten_plus_terms(entry$rhs)
  is_phylo <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = "phylo"
  )
  if (!any(is_phylo)) {
    return(list(rhs = entry$rhs, term = NULL))
  }
  if (sum(is_phylo) > 1L) {
    cli::cli_abort(c(
      "Only one phylogenetic structured effect is implemented in {.code {dpar}}.",
      "x" = "Use one term such as {.code phylo(1 | species, tree = tree)}."
    ))
  }

  phylo_terms <- Filter(
    function(term) identical(term$type, "phylo"),
    entry$structured
  )
  if (length(phylo_terms) != 1L) {
    cli::cli_abort(
      "Internal formula parser error while extracting {.fn phylo}."
    )
  }
  phylo_term <- phylo_terms[[1L]]
  valid_phylo_coef <- structured_term_is_intercept_only(phylo_term) ||
    structured_term_is_slope_only(phylo_term) ||
    structured_term_is_intercept_plus_slopes(phylo_term)
  if (!valid_phylo_coef) {
    cli::cli_abort(c(
      "Only intercept-only or one-slope phylogenetic {.code {dpar}} effects are implemented.",
      "x" = "Requested structured coefficient{?s}: {.val {phylo_term$coef_names}}.",
      "i" = "Use {.code phylo(1 | species, tree = tree)} or {.code phylo(1 + x | species, tree = tree)}."
    ))
  }

  list(rhs = rebuild_plus_terms(terms[!is_phylo]), term = phylo_term)
}

extract_gaussian_mu_spatial_term <- function(
  entry,
  dpar = entry$dpar,
  allow_mesh = FALSE
) {
  terms <- flatten_plus_terms(entry$rhs)
  is_spatial <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = "spatial"
  )
  if (!any(is_spatial)) {
    return(list(rhs = entry$rhs, term = NULL))
  }
  if (sum(is_spatial) > 1L) {
    cli::cli_abort(c(
      "Only one spatial structured effect is implemented in {.code {dpar}}.",
      "x" = "Use one term such as {.code spatial(1 | site, coords = coords)}."
    ))
  }

  spatial_terms <- Filter(
    function(term) identical(term$type, "spatial"),
    entry$structured
  )
  if (length(spatial_terms) != 1L) {
    cli::cli_abort(
      "Internal formula parser error while extracting {.fn spatial}."
    )
  }
  spatial_term <- spatial_terms[[1L]]
  valid_spatial_coef <- structured_term_is_intercept_only(spatial_term) ||
    structured_term_is_slope_only(spatial_term) ||
    structured_term_is_intercept_plus_slopes(spatial_term)
  if (!valid_spatial_coef) {
    cli::cli_abort(c(
      "Only intercept-only or one-slope spatial {.code {dpar}} effects are implemented.",
      "x" = "Requested structured coefficient{?s}: {.val {spatial_term$coef_names}}.",
      "i" = "Use {.code spatial(1 | site, coords = coords)} or {.code spatial(1 + x | site, coords = coords)}."
    ))
  }
  if (!identical(spatial_term$structure, "coords") && !isTRUE(allow_mesh)) {
    cli::cli_abort(c(
      "Precomputed spatial mesh fitting requires the univariate Gaussian {.code mu} slice.",
      "x" = "Requested {.code spatial(1 | {spatial_term$group}, mesh = {spatial_term$object})}.",
      "i" = "{.code mesh = } is not supported on this route.",
      "i" = "For a user-supplied spatial kernel matrix, use {.code relmat(1 | {spatial_term$group}, K = K)}.",
      "i" = "For coordinate-based spatial fields use {.code spatial(1 | {spatial_term$group}, coords = coords)}."
    ))
  }

  list(rhs = rebuild_plus_terms(terms[!is_spatial]), term = spatial_term)
}

extract_gaussian_mu_known_term <- function(entry, marker, dpar = entry$dpar) {
  terms <- flatten_plus_terms(entry$rhs)
  is_known <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = marker
  )
  if (!any(is_known)) {
    return(list(rhs = entry$rhs, term = NULL))
  }
  if (sum(is_known) > 1L) {
    cli::cli_abort(c(
      "Only one {.fn {marker}} structured effect is implemented in {.code {dpar}}.",
      "x" = "Use one term such as {.code {marker}(1 | id, Q = Q)}."
    ))
  }

  known_terms <- Filter(
    function(term) identical(term$type, marker),
    entry$structured
  )
  if (length(known_terms) != 1L) {
    cli::cli_abort(
      "Internal formula parser error while extracting {.fn {marker}}."
    )
  }
  known_term <- known_terms[[1L]]
  valid_known_coef <- structured_term_is_intercept_only(known_term) ||
    structured_term_is_slope_only(known_term) ||
    structured_term_is_intercept_plus_slopes(known_term)
  if (!valid_known_coef) {
    cli::cli_abort(c(
      "Only intercept-only or one-slope {.fn {marker}} {.code {dpar}} effects are implemented.",
      "x" = "Requested structured coefficient{?s}: {.val {known_term$coef_names}}.",
      "i" = "Use {.code {marker}(1 | {known_term$group}, {known_term$structure} = {known_term$object})} or {.code {marker}(1 + x | {known_term$group}, {known_term$structure} = {known_term$object})}."
    ))
  }

  list(rhs = rebuild_plus_terms(terms[!is_known]), term = known_term)
}

extract_gaussian_mu_phylo_interaction_term <- function(
  entry,
  dpar = entry$dpar,
  allow_slope = FALSE
) {
  marker <- "phylo_interaction"
  terms <- flatten_plus_terms(entry$rhs)
  is_interaction <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = marker
  )
  if (!any(is_interaction)) {
    return(list(rhs = entry$rhs, term = NULL))
  }
  if (sum(is_interaction) > 1L) {
    cli::cli_abort(c(
      "Only one {.fn phylo_interaction} structured effect is implemented in {.code {dpar}}.",
      "x" = "Use one term such as {.code phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)}."
    ))
  }

  interaction_terms <- Filter(
    function(term) identical(term$type, marker),
    entry$structured
  )
  if (length(interaction_terms) != 1L) {
    cli::cli_abort(
      "Internal formula parser error while extracting {.fn phylo_interaction}."
    )
  }
  interaction_term <- interaction_terms[[1L]]
  valid_slope <- isTRUE(allow_slope) &&
    length(interaction_term$coef_names) == 1L &&
    !identical(interaction_term$coef_names, "(Intercept)")
  if (!identical(interaction_term$coef_names, "(Intercept)") &&
      !valid_slope) {
    cli::cli_abort(c(
      "Only intercept-only {.fn phylo_interaction} {.code {dpar}} effects are implemented.",
      "x" = "Requested structured coefficient{?s}: {.val {interaction_term$coef_names}}.",
      "i" = "Use {.code phylo_interaction(1 | {interaction_term$group}, tree1 = {interaction_term$tree1}, tree2 = {interaction_term$tree2})}."
    ))
  }

  list(
    rhs = rebuild_plus_terms(terms[!is_interaction]),
    term = interaction_term
  )
}

combine_univariate_structured_terms <- function(
  mu_term, sigma_term, marker, allow_labelled_mu_q2_sd = FALSE
) {
  if (is.null(mu_term) && is.null(sigma_term)) {
    return(NULL)
  }
  if (!is.null(sigma_term)) {
    validate_univariate_sigma_structured_term(sigma_term, marker)
  }
  labelled_one_slope <- c(
    mu = structured_term_has_labelled_intercept_plus_slopes(mu_term),
    sigma = structured_term_has_labelled_intercept_plus_slopes(sigma_term)
  )
  # A labelled mu intercept + one numeric slope is admitted when the model
  # carries structured sd() formulas (one per coefficient, checked by the
  # Gaussian builder); the correlation rho then links the two unit-scale fields.
  if (isTRUE(allow_labelled_mu_q2_sd) && is.null(sigma_term) &&
      structured_term_is_intercept_one_slope(mu_term)) {
    labelled_one_slope[["mu"]] <- FALSE
  }
  if (any(labelled_one_slope)) {
    marker_title <- structured_marker_title(marker)
    bad <- names(labelled_one_slope)[labelled_one_slope]
    coef_names <- unique(c(mu_term$coef_names, sigma_term$coef_names))
    cli::cli_abort(c(
      "{marker_title} labelled intercept-plus-slope structured covariance is only implemented for the all-four bivariate Gaussian block in this slice.",
      "x" = "{.code {bad}} requested labelled structured coefficient{?s}: {.val {coef_names}}.",
      "i" = "Use unlabelled {.code {marker}(1 + x | group, ...)} for the independent univariate one-slope path, or put matching labelled terms in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2} for the exact bivariate all-four block."
    ))
  }
  if (is.null(mu_term)) {
    q <- length(sigma_term$coef_names)
    sigma_term$dpars <- "sigma"
    sigma_term$q <- q
    sigma_term$covariance_mode <- "scalar"
    sigma_term$block_ids <- rep(1L, q)
    sigma_term$block_labels <- structured_term_default_block(sigma_term, marker)
    sigma_term$endpoint_blocks <- rep(sigma_term$block_labels[[1L]], q)
    sigma_term$endpoint_covariance_labels <- rep(
      structured_term_endpoint_label(sigma_term),
      q
    )
    sigma_term$label <- format_structured_label(
      marker,
      "1",
      sigma_term$group,
      sigma_term$covariance_label
    )
    return(sigma_term)
  }
  if (is.null(sigma_term)) {
    return(mu_term)
  }

  validate_univariate_sigma_structured_match(mu_term, sigma_term, marker)
  matched_one_slope <- structured_term_is_intercept_one_slope(mu_term) &&
    structured_term_is_intercept_one_slope(sigma_term)
  if (matched_one_slope) {
    mu_term$dpars <- c(
      rep("mu", length(mu_term$coef_names)),
      rep("sigma", length(sigma_term$coef_names))
    )
    mu_term$coef_names <- c(mu_term$coef_names, sigma_term$coef_names)
    mu_term$variables <- c(mu_term$variables, sigma_term$variables)
  } else {
    mu_term$dpars <- c("mu", "sigma")
  }
  mu_term$q <- length(mu_term$dpars)
  mu_term$covariance_mode <- "scalar"
  mu_term$block_ids <- rep(1L, mu_term$q)
  mu_term$block_labels <- structured_term_default_block(mu_term, marker)
  mu_term$endpoint_blocks <- rep(mu_term$block_labels[[1L]], mu_term$q)
  endpoint_label <- structured_term_endpoint_label(mu_term)
  mu_term$endpoint_covariance_labels <- rep(endpoint_label, mu_term$q)
  mu_term$label <- format_structured_label(
    marker,
    "1",
    mu_term$group,
    mu_term$covariance_label
  )
  mu_term
}

validate_univariate_sigma_structured_term <- function(term, marker) {
  marker_title <- structured_marker_title(marker)
  valid_open_one_slope <- marker %in%
    c("phylo", "spatial", "animal", "relmat") &&
    structured_term_is_intercept_one_slope(term)
  if (!structured_term_is_intercept_only(term) && !valid_open_one_slope) {
    cli::cli_abort(c(
      "{marker_title} residual-scale structured effects are intercept-only in this slice.",
      "x" = "{.code sigma} requested structured coefficient{?s}: {.val {term$coef_names}}.",
      "i" = "Use {.code sigma ~ {marker}(1 | {term$group}, ...)}; the first provider-specific residual-scale one-slope cells are open for {.fn phylo}, fixed-covariance {.fn spatial}, A-matrix {.fn animal}, and K/Q {.fn relmat}."
    ))
  }
}

validate_univariate_sigma_structured_match <- function(
  mu_term,
  sigma_term,
  marker
) {
  marker_title <- structured_marker_title(marker)
  matched_intercept <- structured_term_is_intercept_only(mu_term) &&
    structured_term_is_intercept_only(sigma_term)
  matched_one_slope <- structured_term_is_intercept_one_slope(mu_term) &&
    structured_term_is_intercept_one_slope(sigma_term) &&
    identical(mu_term$coef_names, sigma_term$coef_names) &&
    identical(mu_term$variables, sigma_term$variables)
  if (!matched_intercept && !matched_one_slope) {
    cli::cli_abort(c(
      "{marker_title} univariate location-scale blocks must use matching intercept-only or one-slope structured terms in this slice.",
      "x" = "{.code mu} requested structured coefficient{?s}: {.val {mu_term$coef_names}}.",
      "x" = "{.code sigma} requested structured coefficient{?s}: {.val {sigma_term$coef_names}}.",
      "i" = "Use matching terms such as {.code {marker}(1 | {mu_term$group}, ...)} or {.code {marker}(1 + x | {mu_term$group}, ...)} in both {.code mu} and {.code sigma}."
    ))
  }
  if (!structured_terms_same_source(mu_term, sigma_term, marker)) {
    cli::cli_abort(c(
      "Matched univariate {tolower(marker_title)} location-scale terms must use the same structured source.",
      "x" = "{.code mu} uses {.code {structured_term_source_label(mu_term, marker)}}.",
      "x" = "{.code sigma} uses {.code {structured_term_source_label(sigma_term, marker)}}.",
      "i" = "Use the same grouping variable and tree, coordinate object, pedigree, covariance, or precision matrix in both formulas."
    ))
  }
  if (!identical(mu_term$covariance_label, sigma_term$covariance_label)) {
    block_mu <- phylo_term_block(mu_term)
    block_sigma <- phylo_term_block(sigma_term)
    cli::cli_abort(c(
      "Matched univariate {tolower(marker_title)} location-scale terms must use the same covariance-block label.",
      "x" = "{.code mu} uses block {.code {block_mu}}.",
      "x" = "{.code sigma} uses block {.code {block_sigma}}.",
      "i" = "Use matching labels such as {.code {marker}(1 | p | {mu_term$group}, ...)} in both formulas, or leave both terms unlabelled."
    ))
  }
}

structured_term_is_intercept_only <- function(term) {
  identical(term$coef_names, "(Intercept)") &&
    identical(term$variables, NA_character_)
}

structured_term_is_intercept_one_slope <- function(term) {
  is.character(term$coef_names) &&
    length(term$coef_names) == 2L &&
    identical(term$coef_names[[1L]], "(Intercept)") &&
    identical(term$coef_names[[2L]], term$variables[[1L]])
}

# Intercept plus one or more slopes (`1 + x`, `1 + x + z`, ...). The two-slope
# form is the q6 bivariate location block; the one-slope form is the admitted
# q4 location block.
structured_term_is_intercept_plus_slopes <- function(term) {
  is.character(term$coef_names) &&
    length(term$coef_names) >= 2L &&
    identical(term$coef_names[[1L]], "(Intercept)") &&
    identical(term$coef_names[-1L], as.character(term$variables))
}

structured_term_is_slope_only <- function(term) {
  is.character(term$coef_names) &&
    length(term$coef_names) == 1L &&
    identical(term$coef_names[[1L]], term$variables[[1L]])
}

structured_term_has_labelled_intercept_one_slope <- function(term) {
  !is.null(term) &&
    !is.null(term$covariance_label) &&
    structured_term_is_intercept_one_slope(term)
}

structured_term_has_labelled_intercept_plus_slopes <- function(term) {
  !is.null(term) &&
    !is.null(term$covariance_label) &&
    structured_term_is_intercept_plus_slopes(term)
}

structured_terms_same_source <- function(term1, term2, marker) {
  same_group <- identical(term1$group, term2$group)
  if (identical(marker, "phylo")) {
    return(same_group && identical(term1$tree, term2$tree))
  }
  same_group &&
    identical(term1$structure, term2$structure) &&
    identical(term1$object, term2$object)
}

structured_term_source_label <- function(term, marker) {
  object <- if (identical(marker, "phylo")) term$tree else term$object
  structure <- if (identical(marker, "phylo")) "tree" else term$structure
  paste0(marker, "(1 | ", term$group, ", ", structure, " = ", object, ")")
}

structured_term_default_block <- function(term, marker) {
  if (is.null(term$covariance_label)) {
    return(marker)
  }
  term$covariance_label
}

structured_term_endpoint_label <- function(term) {
  if (is.null(term$covariance_label)) {
    return(NA_character_)
  }
  term$covariance_label
}

entry_phylo_structured_terms <- function(entry) {
  entry_structured_terms(entry, "phylo")
}

entry_structured_terms <- function(entry, marker) {
  Filter(
    function(term) identical(term$type, marker),
    entry$structured
  )
}

single_entry_phylo_structured_term <- function(entry) {
  single_entry_structured_term(entry, "phylo")
}

single_entry_structured_term <- function(entry, marker) {
  terms <- entry_structured_terms(entry, marker)
  if (length(terms) == 0L) {
    return(NULL)
  }
  if (length(terms) > 1L) {
    cli::cli_abort(c(
      "Only one {.fn {marker}} structured effect is allowed per distributional formula.",
      "x" = "{.code {entry$dpar}} contains {length(terms)} {.fn {marker}} terms.",
      "i" = "The q=4 structured block uses one intercept-only term per endpoint."
    ))
  }
  terms[[1L]]
}

remove_structured_marker_terms <- function(rhs, name) {
  terms <- flatten_plus_terms(rhs)
  is_marker <- vapply(
    terms,
    is_structured_marker_call,
    logical(1),
    name = name
  )
  rebuild_plus_terms(terms[!is_marker])
}

phylo_term_block <- function(term) {
  if (is.null(term) || is.null(term$covariance_label)) {
    return("phylo")
  }
  term$covariance_label
}

phylo_mu_block <- function(phylo_mu) {
  if (
    !is.list(phylo_mu) ||
      is.null(phylo_mu$block) ||
      is.na(phylo_mu$block) ||
      !nzchar(phylo_mu$block)
  ) {
    return("phylo")
  }
  phylo_mu$block
}

phylo_mu_covariance_mode <- function(phylo_mu) {
  mode <- phylo_mu$covariance_mode
  if (is.character(mode) && length(mode) == 1L && nzchar(mode)) {
    return(mode)
  }
  q <- structured_mu_q(phylo_mu)
  if (q > 2L) {
    return("unstructured")
  }
  "scalar"
}

phylo_mu_is_block_diagonal <- function(phylo_mu) {
  identical(phylo_mu_covariance_mode(phylo_mu), "block_diagonal")
}

phylo_mu_block_ids <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  block_ids <- phylo_mu$block_ids
  if (
    is.numeric(block_ids) &&
      length(block_ids) == q &&
      all(is.finite(block_ids)) &&
      all(block_ids >= 1L)
  ) {
    return(as.integer(block_ids))
  }
  rep(1L, q)
}

phylo_mu_endpoint_blocks <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  endpoint_blocks <- phylo_mu$endpoint_blocks
  if (is.character(endpoint_blocks) && length(endpoint_blocks) == q) {
    return(endpoint_blocks)
  }
  block_labels <- phylo_mu$block_labels
  block_ids <- phylo_mu_block_ids(phylo_mu)
  if (length(block_ids) == 0L) {
    return(character())
  }
  if (
    is.character(block_labels) &&
      length(block_labels) >= max(block_ids)
  ) {
    return(block_labels[block_ids])
  }
  rep(phylo_mu_block(phylo_mu), q)
}

phylo_mu_endpoint_covariance_labels <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  labels <- phylo_mu$endpoint_covariance_labels
  if (is.character(labels) && length(labels) == q) {
    return(labels)
  }
  label <- phylo_mu$covariance_label
  if (is.null(label)) {
    return(rep(NA_character_, q))
  }
  rep(label, q)
}

phylo_mu_endpoint_labels <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  covariance_labels <- phylo_mu_endpoint_covariance_labels(phylo_mu)
  vapply(
    seq_len(q),
    function(i) {
      covariance_label <- covariance_labels[[i]]
      if (is.na(covariance_label) || !nzchar(covariance_label)) {
        covariance_label <- NULL
      }
      format_structured_label(
        structured_mu_type(phylo_mu),
        "1",
        phylo_mu$group,
        covariance_label
      )
    },
    character(1L)
  )
}

phylo_mu_n_blocks <- function(phylo_mu) {
  block_ids <- phylo_mu_block_ids(phylo_mu)
  if (length(block_ids) == 0L) {
    return(0L)
  }
  max(block_ids)
}

phylo_mu_theta_count <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  if (q <= 2L) {
    return(0L)
  }
  if (!phylo_mu_is_block_diagonal(phylo_mu)) {
    return(choose(q, 2L))
  }
  block_sizes <- tabulate(phylo_mu_block_ids(phylo_mu))
  sum(vapply(block_sizes, function(size) choose(size, 2L), numeric(1L)))
}

structured_mu_type <- function(phylo_mu) {
  type <- phylo_mu$type
  if (is.character(type) && length(type) == 1L && nzchar(type)) {
    return(type)
  }
  "phylo"
}

validate_gamma_animal_q2_sd_identifiability <- function(
  structured, sd, family_label = "Gamma"
) {
  coef_names <- structured_mu_endpoint_coef_names(structured)
  slope_coef <- which(coef_names != "(Intercept)")
  if (length(slope_coef) != 1L || ncol(structured$value) < slope_coef) {
    return(invisible(NULL))
  }

  loading <- structured$value[, slope_coef]
  if (all(loading == 0)) {
    cli::cli_abort(c(
      "{family_label} {structured_mu_type(structured)} intercept-slope SD regression has an unidentified slope scale.",
      "x" = "The slope loading is identically zero, so its SD formula does not enter the likelihood.",
      "i" = "Use a nonzero numeric slope predictor or remove the structured slope and its SD formula."
    ))
  }

  if (length(unique(loading)) != 1L || length(sd$X_list) != 2L) {
    return(invisible(NULL))
  }

  X0 <- sd$X_list[[1L]]
  X1 <- sd$X_list[[2L]]
  same_constant_sd_design <- ncol(X0) == 1L &&
    ncol(X1) == 1L &&
    nrow(X0) == nrow(X1) &&
    identical(unname(as.vector(X0)), unname(as.vector(X1))) &&
    length(unique(X0[, 1L])) == 1L
  if (same_constant_sd_design) {
    cli::cli_abort(c(
      "{family_label} {structured_mu_type(structured)} intercept-slope SD scales are not separately identifiable.",
      "x" = "With a globally constant slope loading and identical constant SD designs, only the combined variance is identified.",
      "i" = "Vary the slope loading across observations or use a predictor that separates the two SD surfaces."
    ))
  }

  invisible(NULL)
}

structured_mu_random_effect_key <- function(phylo_mu, model_type = NULL) {
  endpoint_dpars <- if (isTRUE(phylo_mu$has)) {
    unique(phylo_mu_endpoint_dpars(phylo_mu))
  } else {
    "mu"
  }
  suffix <- if (
    !is.null(model_type) && model_type %in% c("gaussian", "biv_gaussian")
  ) {
    # Gaussian location-scale keeps the generic `_mu` block regardless of which
    # endpoint the structured term attaches to (the main-era contract). Only
    # non-Gaussian families use endpoint-aware block names (e.g. `_sigma`,
    # `_nu`, `_zi`, `_hu`).
    "mu"
  } else if (length(endpoint_dpars) == 1L) {
    endpoint_dpars
  } else {
    "mu"
  }
  switch(
    structured_mu_type(phylo_mu),
    spatial = paste0("spatial_", suffix),
    animal = paste0("animal_", suffix),
    relmat = paste0("relmat_", suffix),
    phylo_interaction = paste0("phylo_interaction_", suffix),
    paste0("phylo_", suffix)
  )
}

structured_mu_correlation_key <- function(phylo_mu) {
  switch(
    structured_mu_type(phylo_mu),
    spatial = "spatial",
    animal = "animal",
    relmat = "relmat",
    phylo_interaction = "phylo_interaction",
    "phylo"
  )
}

structured_mu_corpair_level <- function(phylo_mu) {
  switch(
    structured_mu_type(phylo_mu),
    phylo = "phylogenetic",
    spatial = "spatial",
    animal = "animal",
    relmat = "relmat",
    phylo_interaction = "phylo_interaction",
    structured_mu_type(phylo_mu)
  )
}

phylo_mu_dpars <- function(phylo_mu) {
  dpars <- phylo_mu$dpars
  if (is.character(dpars) && length(dpars) > 0L) {
    return(dpars)
  }
  if (!is.null(phylo_mu$q) && identical(as.integer(phylo_mu$q), 2L)) {
    return(c("mu1", "mu2"))
  }
  "mu"
}

phylo_mu_endpoint_dpars <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  dpars <- phylo_mu_dpars(phylo_mu)
  if (length(dpars) == q) {
    return(dpars)
  }
  if (length(dpars) == 1L) {
    return(rep(dpars, q))
  }
  dpars[seq_len(q)]
}

phylo_mu_dpar_codes <- function(phylo_mu) {
  if (!isTRUE(phylo_mu$has)) {
    return(0L)
  }
  family <- sub("[0-9]+$", "", phylo_mu_endpoint_dpars(phylo_mu))
  codes <- match(family, c("mu", "sigma", "nu", "zi", "hu", "zoi", "coi")) - 1L
  if (anyNA(codes)) {
    cli::cli_abort(
      "Internal error: structured-effect endpoint has unknown distributional parameter {.val {family[is.na(codes)][[1L]]}}."
    )
  }
  as.integer(codes)
}

phylo_mu_response_codes <- function(phylo_mu) {
  if (!isTRUE(phylo_mu$has)) {
    return(0L)
  }
  suffix <- sub("^(mu|sigma)", "", phylo_mu_endpoint_dpars(phylo_mu))
  response <- suppressWarnings(as.integer(suffix))
  response[is.na(response)] <- 0L
  as.integer(response)
}

phylo_mu_has_cross_dpar <- function(phylo_mu) {
  if (!isTRUE(phylo_mu$has) || structured_mu_q(phylo_mu) != 2L) {
    return(FALSE)
  }
  length(unique(phylo_mu_dpar_codes(phylo_mu))) > 1L
}

# The count q2 profile-status contract applies only to one labelled,
# same-endpoint intercept--slope covariance block.  Keep this predicate close
# to the structured-effect accessors so validation and target construction use
# the same representation-level definition.
phylo_mu_has_labelled_mu_intercept_slope_q2 <- function(phylo_mu) {
  if (!isTRUE(phylo_mu$has) || structured_mu_q(phylo_mu) != 2L) {
    return(FALSE)
  }
  labels <- phylo_mu_endpoint_covariance_labels(phylo_mu)
  coef_names <- structured_mu_endpoint_coef_names(phylo_mu)
  endpoint_dpars <- phylo_mu_endpoint_dpars(phylo_mu)
  length(labels) == 2L &&
    all(!is.na(labels) & nzchar(labels)) &&
    identical(labels[[1L]], labels[[2L]]) &&
    identical(phylo_mu_covariance_mode(phylo_mu), "scalar") &&
    identical(endpoint_dpars, c("mu", "mu")) &&
    length(coef_names) == 2L &&
    identical(coef_names[[1L]], "(Intercept)") &&
    nzchar(coef_names[[2L]])
}

phylo_mu_sd_labels <- function(phylo_mu, model_type) {
  # The paired phylogenetic-temporal OU model exposes scientific component
  # names rather than a formula echo: it is a stable phylogenetic SD, distinct
  # from the within-species temporal SD.
  if (isTRUE(phylo_mu$paired_temporal_ou)) {
    return("sd_phylo_stable")
  }
  if (identical(model_type, "biv_gaussian")) {
    return(paste0(
      phylo_mu_dpars(phylo_mu),
      ":",
      structured_mu_coef_labels(phylo_mu)
    ))
  }
  dpars <- phylo_mu_endpoint_dpars(phylo_mu)
  q <- structured_mu_q(phylo_mu)
  if (length(dpars) == q && length(unique(dpars)) > 1L) {
    return(paste0(
      dpars,
      ":",
      structured_mu_coef_labels(phylo_mu)
    ))
  }
  q <- structured_mu_q(phylo_mu)
  if (q > 1L) {
    return(structured_mu_coef_labels(phylo_mu))
  }
  label <- phylo_mu$label
  if (!is.character(label) || length(label) != 1L || !nzchar(label)) {
    label <- phylo_mu_endpoint_labels(phylo_mu)[[1L]]
  }
  label
}

structured_mu_q <- function(phylo_mu) {
  q <- phylo_mu$q
  if (is.numeric(q) && length(q) == 1L && is.finite(q) && q > 0L) {
    return(as.integer(q))
  }
  coef_names <- phylo_mu$coef_names
  if (is.character(coef_names) && length(coef_names) > 0L) {
    return(length(coef_names))
  }
  1L
}

structured_mu_coef_labels <- function(phylo_mu) {
  coef_names <- structured_mu_endpoint_coef_names(phylo_mu)
  vapply(
    coef_names,
    function(coef_name) {
      lhs <- if (identical(coef_name, "(Intercept)")) {
        "1"
      } else {
        paste0("0 + ", coef_name)
      }
      format_structured_label(
        structured_mu_type(phylo_mu),
        lhs,
        phylo_mu$group,
        phylo_mu$covariance_label
      )
    },
    character(1L),
    USE.NAMES = FALSE
  )
}

structured_mu_endpoint_coef_names <- function(phylo_mu) {
  q <- structured_mu_q(phylo_mu)
  coef_names <- phylo_mu$coef_names
  if (!is.character(coef_names) || length(coef_names) == 0L) {
    coef_names <- "(Intercept)"
  }
  if (length(coef_names) == q) {
    return(coef_names)
  }
  if (length(coef_names) == 1L) {
    return(rep(coef_names, q))
  }
  coef_names[seq_len(q)]
}

phylo_mu_pair_table <- function(phylo_mu) {
  dpars <- phylo_mu_endpoint_dpars(phylo_mu)
  if (length(dpars) < 2L) {
    return(data.frame(
      from_index = integer(),
      to_index = integer(),
      from_dpar = character(),
      to_dpar = character(),
      block = character(),
      parameter = character(),
      stringsAsFactors = FALSE
    ))
  }
  pair_index <- utils::combn(seq_along(dpars), 2L)
  endpoint_blocks <- phylo_mu_endpoint_blocks(phylo_mu)
  if (phylo_mu_is_block_diagonal(phylo_mu)) {
    same_block <- endpoint_blocks[pair_index[1L, ]] ==
      endpoint_blocks[pair_index[2L, ]]
    pair_index <- pair_index[, same_block, drop = FALSE]
  }
  block <- endpoint_blocks[pair_index[1L, ]]
  group <- phylo_mu$group
  coef_names <- structured_mu_endpoint_coef_names(phylo_mu)
  data.frame(
    from_index = pair_index[1L, ],
    to_index = pair_index[2L, ],
    from_dpar = dpars[pair_index[1L, ]],
    to_dpar = dpars[pair_index[2L, ]],
    from_coef = coef_names[pair_index[1L, ]],
    to_coef = coef_names[pair_index[2L, ]],
    block = block,
    parameter = mapply(
      format_cross_dpar_cor_label,
      dpars[pair_index[1L, ]],
      dpars[pair_index[2L, ]],
      group = group,
      covariance_label = block,
      from_coef = coef_names[pair_index[1L, ]],
      to_coef = coef_names[pair_index[2L, ]],
      USE.NAMES = FALSE
    ),
    stringsAsFactors = FALSE
  )
}

detect_biv_phylo_q4_terms <- function(
  mu1_entry,
  mu2_entry,
  sigma1_entry,
  sigma2_entry
) {
  detect_biv_structured_q4_terms(
    mu1_entry,
    mu2_entry,
    sigma1_entry,
    sigma2_entry,
    marker = "phylo"
  )
}

detect_biv_known_q4_terms <- function(
  mu1_entry,
  mu2_entry,
  sigma1_entry,
  sigma2_entry,
  marker
) {
  detect_biv_structured_q4_terms(
    mu1_entry,
    mu2_entry,
    sigma1_entry,
    sigma2_entry,
    marker = marker
  )
}

detect_biv_spatial_q4_terms <- function(
  mu1_entry,
  mu2_entry,
  sigma1_entry,
  sigma2_entry
) {
  detect_biv_structured_q4_terms(
    mu1_entry,
    mu2_entry,
    sigma1_entry,
    sigma2_entry,
    marker = "spatial"
  )
}

detect_biv_structured_q4_terms <- function(
  mu1_entry,
  mu2_entry,
  sigma1_entry,
  sigma2_entry,
  marker
) {
  entries <- list(
    mu1 = mu1_entry,
    mu2 = mu2_entry,
    sigma1 = sigma1_entry,
    sigma2 = sigma2_entry
  )
  terms <- lapply(entries, single_entry_structured_term, marker = marker)
  has_marker <- !vapply(terms, is.null, logical(1L))
  if (!any(has_marker[c("sigma1", "sigma2")])) {
    return(list(has = FALSE, term = NULL))
  }

  marker_title <- structured_marker_title(marker)
  if (!all(has_marker)) {
    scale_only <- all(has_marker[c("sigma1", "sigma2")]) &&
      !any(has_marker[c("mu1", "mu2")])
    if (scale_only) {
      scale_terms <- terms[c("sigma1", "sigma2")]
      labels <- vapply(scale_terms, phylo_term_block, character(1L))
      explicit_labels <- vapply(
        scale_terms,
        function(term) !is.null(term$covariance_label),
        logical(1L)
      )
      groups <- vapply(scale_terms, `[[`, character(1L), "group")
      structures <- vapply(
        scale_terms,
        function(term) {
          if (!is.null(term$structure)) term$structure else "tree"
        },
        character(1L)
      )
      objects <- vapply(
        scale_terms,
        function(term) {
          if (!is.null(term$tree)) term$tree else term$object
        },
        character(1L)
      )
      intercept_only <- vapply(
        scale_terms,
        structured_term_is_intercept_only,
        logical(1L)
      )
      if (!all(intercept_only)) {
        bad <- names(intercept_only)[!intercept_only]
        cli::cli_abort(c(
          "{marker_title} scale-side q=2 blocks need matching intercept-only terms in this slice.",
          "x" = "{.code {bad}} requested unsupported structured coefficient{?s}.",
          "i" = "Use matching {.code {marker}(1 | ps | group, ...)} terms in {.code sigma1} and {.code sigma2}."
        ))
      }
      if (!all(explicit_labels)) {
        unlabeled <- names(explicit_labels)[!explicit_labels]
        cli::cli_abort(c(
          "{marker_title} scale-side q=2 blocks require an explicit covariance-block label.",
          "x" = "{.code {unlabeled}} use{?s} unlabelled {.fn {marker}} syntax.",
          "i" = "Use one shared label, for example {.code {marker}(1 | ps | group, ...)}, across {.code sigma1} and {.code sigma2}."
        ))
      }
      same_source_and_group <- length(unique(groups)) == 1L &&
        length(unique(structures)) == 1L &&
        length(unique(objects)) == 1L
      same_label <- length(unique(labels)) == 1L
      if (!same_source_and_group || !same_label) {
        cli::cli_abort(c(
          "{marker_title} scale-side q=2 terms need a supported block layout.",
          "x" = "Blocks: {.val {labels}}.",
          "x" = "Groups: {.val {groups}}.",
          "x" = "Inputs: {.val {objects}}.",
          "i" = "Use one shared label, such as {.code {marker}(1 | ps | group, ...)}, in both scale endpoints."
        ))
      }

      term <- scale_terms[[1L]]
      term$dpars <- names(scale_terms)
      term$q <- length(term$dpars)
      term$covariance_mode <- "scalar"
      term$block_ids <- rep(1L, term$q)
      term$block_labels <- labels[[1L]]
      term$endpoint_blocks <- rep(labels[[1L]], term$q)
      term$endpoint_covariance_labels <- term$endpoint_blocks
      term$label <- format_structured_label(
        marker,
        "1",
        groups[[1L]],
        labels[[1L]]
      )
      return(list(has = TRUE, term = term))
    }
    present <- names(has_marker)[has_marker]
    missing <- names(has_marker)[!has_marker]
    cli::cli_abort(c(
      "Partial {tolower(marker_title)} location-scale blocks are not implemented.",
      "x" = "{.code {present}} contain{?s} {.fn {marker}}, but {.code {missing}} do{?es} not.",
      "i" = "Use matching labelled intercepts in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
    ))
  }

  labels <- vapply(terms, phylo_term_block, character(1L))
  explicit_labels <- vapply(
    terms,
    function(term) !is.null(term$covariance_label),
    logical(1L)
  )
  groups <- vapply(terms, `[[`, character(1L), "group")
  structures <- vapply(
    terms,
    function(term) {
      if (!is.null(term$structure)) term$structure else "tree"
    },
    character(1L)
  )
  objects <- vapply(
    terms,
    function(term) {
      if (!is.null(term$tree)) term$tree else term$object
    },
    character(1L)
  )
  intercept_only <- vapply(
    terms,
    structured_term_is_intercept_only,
    logical(1L)
  )
  # Accept intercept + one OR MORE matching slopes across all four endpoints:
  # the q8 all-four one-slope block (`1 + x`) and the q12 all-four two-slope
  # block (`1 + x + z`). `all_one_slope` here means "all endpoints carry slopes"
  # (not intercept-only) -- the finalize below expands coef_names generically to
  # q = 4 * n_coef. Intercept-only stays the separate q4 path.
  intercept_one_slope <- vapply(
    terms,
    structured_term_is_intercept_plus_slopes,
    logical(1L)
  )
  all_intercept <- all(intercept_only)
  all_one_slope <- all(intercept_one_slope)

  if (!all_intercept && !all_one_slope) {
    bad <- names(intercept_only)[!intercept_only & !intercept_one_slope]
    cli::cli_abort(c(
      "{marker_title} q=4 location-scale blocks need matching intercept-only or intercept-plus-slope terms in this slice.",
      "x" = "{.code {bad}} requested unsupported structured coefficient{?s}.",
      "i" = "Use matching {.code {marker}(1 | p | group, ...)} terms in all four endpoints, or matching full-block {.code {marker}(1 + x | p | group, ...)} terms in all four endpoints."
    ))
  }
  if (all_one_slope) {
    coef_reference <- terms[[1L]]$coef_names
    variables_reference <- terms[[1L]]$variables
    same_coef <- vapply(
      terms,
      function(term) {
        identical(term$coef_names, coef_reference) &&
          identical(term$variables, variables_reference)
      },
      logical(1L)
    )
    if (!all(same_coef)) {
      bad <- names(same_coef)[!same_coef]
      cli::cli_abort(c(
        "{marker_title} q=4 location-scale slope blocks require the same structured coefficient in all four endpoints.",
        "x" = "{.code {bad}} do{?es} not match {.val {coef_reference}}.",
        "i" = "Use matching terms such as {.code {marker}(1 + x | p | group, ...)} in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
      ))
    }
  }
  if (!all(explicit_labels)) {
    unlabeled <- names(explicit_labels)[!explicit_labels]
    cli::cli_abort(c(
      "{marker_title} q=4 location-scale blocks require an explicit covariance-block label.",
      "x" = "{.code {unlabeled}} use{?s} unlabelled {.fn {marker}} syntax.",
      "i" = "Use one shared label, for example {.code {marker}(1 | p | group, ...)}, across {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
    ))
  }
  same_source_and_group <- length(unique(groups)) == 1L &&
    length(unique(structures)) == 1L &&
    length(unique(objects)) == 1L
  full_q4 <- length(unique(labels)) == 1L
  block_diagonal_q4 <- identical(labels[["mu1"]], labels[["mu2"]]) &&
    identical(labels[["sigma1"]], labels[["sigma2"]]) &&
    !identical(labels[["mu1"]], labels[["sigma1"]])
  if (all_one_slope && !full_q4) {
    cli::cli_abort(c(
      "{marker_title} all-four intercept-plus-slope structured blocks require one shared covariance label in this slice.",
      "x" = "Blocks: {.val {labels}}.",
      "i" = "Use one full block, such as {.code {marker}(1 + x | p | group, ...)}, in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}.",
      "i" = "The block-diagonal intercept-plus-slope layout remains a separate planned q-series cell."
    ))
  }

  if (!same_source_and_group || !(full_q4 || block_diagonal_q4)) {
    cli::cli_abort(c(
      "{marker_title} q=4 location-scale terms need a supported block layout.",
      "x" = "Blocks: {.val {labels}}.",
      "x" = "Groups: {.val {groups}}.",
      "x" = "Inputs: {.val {objects}}.",
      "i" = "Use one full block, such as {.code {marker}(1 | p | group, ...)}, in all four endpoints.",
      "i" = "Or use the block-diagonal fallback with one label for {.code mu1}/{.code mu2} and one label for {.code sigma1}/{.code sigma2}."
    ))
  }

  term <- terms[[1L]]
  if (all_one_slope) {
    endpoint_names <- names(terms)
    coef_names <- terms[[1L]]$coef_names
    term$dpars <- rep(endpoint_names, each = length(coef_names))
    term$coef_names <- rep(coef_names, times = length(endpoint_names))
    term$variables <- ifelse(
      term$coef_names == "(Intercept)",
      NA_character_,
      term$coef_names
    )
  } else {
    term$dpars <- names(terms)
  }
  term$q <- length(term$dpars)
  term$covariance_mode <- if (full_q4) {
    "unstructured"
  } else {
    "block_diagonal"
  }
  term$block_ids <- if (full_q4) {
    rep(1L, term$q)
  } else if (all_one_slope) {
    rep(
      c(mu1 = 1L, mu2 = 1L, sigma1 = 2L, sigma2 = 2L),
      each = length(terms[[1L]]$coef_names)
    )
  } else {
    c(mu1 = 1L, mu2 = 1L, sigma1 = 2L, sigma2 = 2L)
  }
  term$block_labels <- if (full_q4) {
    labels[[1L]]
  } else {
    c(labels[["mu1"]], labels[["sigma1"]])
  }
  term$endpoint_blocks <- if (all_one_slope) {
    rep(labels, each = length(terms[[1L]]$coef_names))
  } else {
    labels
  }
  term$endpoint_covariance_labels <- term$endpoint_blocks
  term$label <- format_structured_label(
    marker,
    if (all_one_slope) {
      paste0("1 + ", paste(terms[[1L]]$variables, collapse = " + "))
    } else {
      "1"
    },
    groups[[1L]],
    labels[[1L]]
  )
  list(has = TRUE, term = term)
}

structured_marker_title <- function(marker) {
  switch(
    marker,
    phylo = "Phylogenetic",
    phylo_interaction = "Bipartite phylogenetic interaction",
    animal = "Animal-model",
    relmat = "relmat",
    spatial = "Spatial",
    marker
  )
}

structured_biv_q2_coef_name <- function(term, marker, dpar) {
  coef_names <- term$coef_names
  if (length(coef_names) == 1L) {
    return(coef_names[[1L]])
  }
  marker_example <- switch(
    marker,
    animal = paste0(marker, "(0 + x | p | id, A = A)"),
    relmat = paste0(marker, "(0 + x | p | id, Q = Q)"),
    spatial = paste0(marker, "(0 + x | p | site, coords = coords)"),
    paste0(marker, "(0 + x | p | species, tree = tree)")
  )
  cli::cli_abort(c(
    "Bivariate {.fn {marker}} q=2 location covariance supports exactly one structured coefficient per endpoint.",
    "x" = "{.code {dpar}} requested structured coefficients {.val {coef_names}}.",
    "i" = "Use intercept-only syntax such as {.code {marker}(1 | p | group, ...)} or slope-only syntax such as {.code {marker_example}}.",
    "i" = "Labelled intercept-plus-slope structured covariance remains a later q4/q8 slope-block gate."
  ))
}

validate_matching_structured_biv_location_coef <- function(
  term1,
  term2,
  marker
) {
  coef1 <- term1$coef_names
  coef2 <- term2$coef_names
  if (length(coef1) == 1L && length(coef2) == 1L) {
    coef1 <- structured_biv_q2_coef_name(term1, marker, "mu1")
    coef2 <- structured_biv_q2_coef_name(term2, marker, "mu2")
    if (!identical(coef1, coef2)) {
      cli::cli_abort(c(
        "Bivariate {.fn {marker}} q=2 location covariance requires the same structured coefficient in {.code mu1} and {.code mu2}.",
        "x" = "{.code mu1} uses {.val {coef1}}, but {.code mu2} uses {.val {coef2}}.",
        "i" = "Use matching slope-only terms such as {.code {marker}(0 + x | p | group, ...)} in both formulas."
      ))
    }
    return(coef1)
  }

  marker_title <- structured_marker_title(marker)
  both_intercept_plus_slopes <-
    structured_term_is_intercept_plus_slopes(term1) &&
    structured_term_is_intercept_plus_slopes(term2)
  if (!both_intercept_plus_slopes) {
    cli::cli_abort(c(
      "Bivariate {.fn {marker}} location covariance supports intercept-only, slope-only, or labelled intercept-plus-slope structured coefficients in this slice.",
      "x" = "{.code mu1} requested structured coefficients {.val {coef1}}.",
      "x" = "{.code mu2} requested structured coefficients {.val {coef2}}.",
      "i" = "Use intercept-only syntax such as {.code {marker}(1 | p | group, ...)}, slope-only syntax such as {.code {marker}(0 + x | p | group, ...)}, or matching labelled intercept-plus-slope syntax such as {.code {marker}(1 + x | p | group, ...)} or {.code {marker}(1 + x + z | p | group, ...)}."
    ))
  }
  if (!identical(coef1, coef2)) {
    cli::cli_abort(c(
      "{marker_title} bivariate location intercept-plus-slope blocks require the same structured coefficients in {.code mu1} and {.code mu2}.",
      "x" = "{.code mu1} uses {.val {coef1}}, but {.code mu2} uses {.val {coef2}}.",
      "i" = "Use matching terms such as {.code {marker}(1 + x | p | group, ...)} in both formulas."
    ))
  }
  if (!identical(term1$variables, term2$variables)) {
    cli::cli_abort(c(
      "{marker_title} bivariate location intercept-plus-slope blocks require the same slope variable in {.code mu1} and {.code mu2}.",
      "x" = "{.code mu1} uses {.val {term1$variables}}, but {.code mu2} uses {.val {term2$variables}}.",
      "i" = "Use matching one-slope terms in both location formulas."
    ))
  }
  if (is.null(term1$covariance_label) || is.null(term2$covariance_label)) {
    cli::cli_abort(c(
      "{marker_title} bivariate location intercept-plus-slope blocks require an explicit covariance-block label.",
      "i" = "Use matching labelled terms such as {.code {marker}(1 + x | p | group, ...)} in {.code mu1} and {.code mu2}."
    ))
  }
  coef1
}

finalize_biv_structured_mu_term <- function(term, marker) {
  coef_names <- term$coef_names
  block_label <- if (is.null(term$covariance_label)) {
    marker
  } else {
    term$covariance_label
  }
  if (length(coef_names) == 1L) {
    term$dpars <- c("mu1", "mu2")
    term$q <- 2L
    term$covariance_mode <- "scalar"
    term$block_ids <- c(1L, 1L)
    term$block_labels <- block_label
    term$endpoint_blocks <- rep(block_label, 2L)
    term$endpoint_covariance_labels <- if (is.null(term$covariance_label)) {
      rep(NA_character_, 2L)
    } else {
      rep(term$covariance_label, 2L)
    }
    return(term)
  }

  term$dpars <- rep(c("mu1", "mu2"), each = length(coef_names))
  term$coef_names <- rep(coef_names, times = 2L)
  term$variables <- ifelse(
    term$coef_names == "(Intercept)",
    NA_character_,
    term$coef_names
  )
  term$q <- length(term$dpars)
  term$covariance_mode <- "unstructured"
  term$block_ids <- rep(1L, term$q)
  term$block_labels <- block_label
  term$endpoint_blocks <- rep(block_label, term$q)
  term$endpoint_covariance_labels <- rep(term$covariance_label, term$q)
  term$label <- format_structured_label(
    marker,
    paste0("1 + ", paste(coef_names[-1L], collapse = " + ")),
    term$group,
    term$covariance_label
  )
  term
}

guard_biv_phylo_mu_terms <- function(mu1_entry, mu2_entry) {
  mu1_phylo <- extract_gaussian_mu_phylo_term(mu1_entry)
  mu2_phylo <- extract_gaussian_mu_phylo_term(mu2_entry)
  has_phylo <- c(
    mu1 = !is.null(mu1_phylo$term),
    mu2 = !is.null(mu2_phylo$term)
  )
  if (!any(has_phylo)) {
    return(list(mu1 = mu1_phylo, mu2 = mu2_phylo, term = NULL))
  }
  if (!all(has_phylo)) {
    missing <- names(has_phylo)[!has_phylo]
    present <- names(has_phylo)[has_phylo]
    cli::cli_abort(c(
      "Bivariate phylogenetic location terms must be matched in {.code mu1} and {.code mu2}.",
      "x" = "{.code {present}} contains {.fn phylo}, but {.code {missing}} does not.",
      "i" = "Use matching terms such as {.code mu1 = y1 ~ x + phylo(1 | species, tree = tree)} and {.code mu2 = y2 ~ x + phylo(1 | species, tree = tree)}."
    ))
  }

  term1 <- mu1_phylo$term
  term2 <- mu2_phylo$term
  validate_matching_structured_biv_location_coef(term1, term2, "phylo")
  if (
    !identical(term1$group, term2$group) ||
      !identical(term1$tree, term2$tree)
  ) {
    cli::cli_abort(c(
      "Matched bivariate phylogenetic location terms must use the same grouping variable and tree.",
      "x" = "{.code mu1} uses {.code phylo(1 | {term1$group}, tree = {term1$tree})}.",
      "x" = "{.code mu2} uses {.code phylo(1 | {term2$group}, tree = {term2$tree})}.",
      "i" = "The first fitted bivariate phylogenetic path will use one shared tree-derived precision for {.code mu1} and {.code mu2}."
    ))
  }
  if (!identical(term1$covariance_label, term2$covariance_label)) {
    block1 <- phylo_term_block(term1)
    block2 <- phylo_term_block(term2)
    cli::cli_abort(c(
      "Matched bivariate phylogenetic location terms must use the same covariance-block label.",
      "x" = "{.code mu1} uses block {.code {block1}}.",
      "x" = "{.code mu2} uses block {.code {block2}}.",
      "i" = "Use matching terms such as {.code phylo(1 | p | {term1$group}, tree = {term1$tree})} in both formulas, or leave both terms unlabelled."
    ))
  }

  term1 <- finalize_biv_structured_mu_term(term1, "phylo")
  list(mu1 = mu1_phylo, mu2 = mu2_phylo, term = term1)
}

guard_biv_spatial_mu_terms <- function(mu1_entry, mu2_entry) {
  mu1_spatial <- extract_gaussian_mu_spatial_term(mu1_entry)
  mu2_spatial <- extract_gaussian_mu_spatial_term(mu2_entry)
  has_spatial <- c(
    mu1 = !is.null(mu1_spatial$term),
    mu2 = !is.null(mu2_spatial$term)
  )
  if (!any(has_spatial)) {
    return(list(mu1 = mu1_spatial, mu2 = mu2_spatial, term = NULL))
  }
  if (!all(has_spatial)) {
    missing <- names(has_spatial)[!has_spatial]
    present <- names(has_spatial)[has_spatial]
    cli::cli_abort(c(
      "Bivariate spatial location terms must be matched in {.code mu1} and {.code mu2}.",
      "x" = "{.code {present}} contains {.fn spatial}, but {.code {missing}} does not.",
      "i" = "Use matching terms such as {.code mu1 = y1 ~ x + spatial(1 | site, coords = coords)} and {.code mu2 = y2 ~ x + spatial(1 | site, coords = coords)}."
    ))
  }

  term1 <- mu1_spatial$term
  term2 <- mu2_spatial$term
  validate_matching_structured_biv_location_coef(term1, term2, "spatial")
  if (
    !identical(term1$group, term2$group) ||
      !identical(term1$object, term2$object) ||
      !identical(term1$structure, term2$structure)
  ) {
    cli::cli_abort(c(
      "Matched bivariate spatial location terms must use the same grouping variable and coordinate object.",
      "x" = "{.code mu1} uses {.code spatial(1 | {term1$group}, coords = {term1$object})}.",
      "x" = "{.code mu2} uses {.code spatial(1 | {term2$group}, coords = {term2$object})}.",
      "i" = "The first fitted bivariate spatial path uses one shared coordinate-derived precision for {.code mu1} and {.code mu2}."
    ))
  }
  if (!identical(term1$covariance_label, term2$covariance_label)) {
    block1 <- phylo_term_block(term1)
    block2 <- phylo_term_block(term2)
    cli::cli_abort(c(
      "Matched bivariate spatial location terms must use the same covariance-block label.",
      "x" = "{.code mu1} uses block {.code {block1}}.",
      "x" = "{.code mu2} uses block {.code {block2}}.",
      "i" = "Use matching terms such as {.code spatial(1 | p | {term1$group}, coords = {term1$object})} in both formulas, or leave both terms unlabelled."
    ))
  }

  term1 <- finalize_biv_structured_mu_term(term1, "spatial")
  list(mu1 = mu1_spatial, mu2 = mu2_spatial, term = term1)
}

guard_biv_known_mu_terms <- function(mu1_entry, mu2_entry, marker) {
  mu1_known <- extract_gaussian_mu_known_term(mu1_entry, marker)
  mu2_known <- extract_gaussian_mu_known_term(mu2_entry, marker)
  example_matrix_arg <- if (identical(marker, "animal")) {
    "Ainv = Ainv"
  } else {
    "Q = Q"
  }
  has_known <- c(
    mu1 = !is.null(mu1_known$term),
    mu2 = !is.null(mu2_known$term)
  )
  if (!any(has_known)) {
    return(list(mu1 = mu1_known, mu2 = mu2_known, term = NULL))
  }
  if (!all(has_known)) {
    missing <- names(has_known)[!has_known]
    present <- names(has_known)[has_known]
    cli::cli_abort(c(
      "Bivariate {.fn {marker}} location terms must be matched in {.code mu1} and {.code mu2}.",
      "x" = "{.code {present}} contains {.fn {marker}}, but {.code {missing}} does not.",
      "i" = "Use matching terms such as {.code mu1 = y1 ~ x + {marker}(1 | p | id, {example_matrix_arg})} and {.code mu2 = y2 ~ x + {marker}(1 | p | id, {example_matrix_arg})}."
    ))
  }

  term1 <- mu1_known$term
  term2 <- mu2_known$term
  validate_matching_structured_biv_location_coef(term1, term2, marker)
  if (
    !identical(term1$group, term2$group) ||
      !identical(term1$object, term2$object) ||
      !identical(term1$structure, term2$structure)
  ) {
    cli::cli_abort(c(
      "Matched bivariate {.fn {marker}} location terms must use the same grouping variable and matrix object.",
      "x" = "{.code mu1} uses {.code {marker}(1 | {term1$group}, {term1$structure} = {term1$object})}.",
      "x" = "{.code mu2} uses {.code {marker}(1 | {term2$group}, {term2$structure} = {term2$object})}.",
      "i" = "The first fitted bivariate {.fn {marker}} path uses one shared known precision for {.code mu1} and {.code mu2}."
    ))
  }
  if (!identical(term1$covariance_label, term2$covariance_label)) {
    block1 <- phylo_term_block(term1)
    block2 <- phylo_term_block(term2)
    cli::cli_abort(c(
      "Matched bivariate {.fn {marker}} location terms must use the same covariance-block label.",
      "x" = "{.code mu1} uses block {.code {block1}}.",
      "x" = "{.code mu2} uses block {.code {block2}}.",
      "i" = "Use matching terms such as {.code {marker}(1 | p | {term1$group}, {term1$structure} = {term1$object})} in both formulas, or leave both terms unlabelled."
    ))
  }

  term1 <- finalize_biv_structured_mu_term(term1, marker)
  list(mu1 = mu1_known, mu2 = mu2_known, term = term1)
}

structured_mu_vars <- function(term) {
  if (is.null(term)) {
    return(character())
  }
  switch(
    term$type,
    spatial = spatial_mu_vars(term),
    animal = known_mu_vars(term),
    relmat = known_mu_vars(term),
    phylo_interaction = phylo_interaction_mu_vars(term),
    phylo_mu_vars(term)
  )
}

phylo_mu_vars <- function(term) {
  if (is.null(term)) {
    return(character())
  }
  term$group
}

spatial_mu_vars <- function(term) {
  if (is.null(term)) {
    return(character())
  }
  variables <- term$variables
  unique(c(term$group, variables[!is.na(variables)]))
}

known_mu_vars <- function(term) {
  if (is.null(term)) {
    return(character())
  }
  variables <- term$variables
  unique(c(term$group, variables[!is.na(variables)]))
}

phylo_interaction_mu_vars <- function(term) {
  if (is.null(term)) {
    return(character())
  }
  variables <- term$variables
  unique(c(term$group1, term$group2, variables[!is.na(variables)]))
}

empty_phylo_mu_structure <- function() {
  list(
    has = FALSE,
    type = "phylo",
    label = character(),
    group = NA_character_,
    block = "phylo",
    covariance_label = NULL,
    covariance_mode = "none",
    block_ids = integer(),
    block_labels = character(),
    endpoint_blocks = character(),
    endpoint_covariance_labels = character(),
    dpars = character(),
    q = 0L,
    coef_names = character(),
    tree = NA_character_,
    n_re = 0L,
    precision = NULL,
    value = matrix(0, nrow = 0L, ncol = 0L),
    observation_node_index = integer(),
    observation_node_index0 = 0L,
    node_labels = character(),
    species_levels = character(),
    group_levels = character()
  )
}

build_structured_mu_structure <- function(term, data, env) {
  if (is.null(term)) {
    return(empty_phylo_mu_structure())
  }
  switch(
    term$type,
    spatial = build_spatial_mu_structure(term, data, env),
    animal = build_known_precision_mu_structure(term, data, env),
    relmat = build_known_precision_mu_structure(term, data, env),
    phylo_interaction = build_phylo_interaction_mu_structure(term, data, env),
    phylo = build_phylo_mu_structure(term, data, env),
    cli::cli_abort(
      "Internal error: unknown structured-effect type {.val {term$type}}."
    )
  )
}

build_phylo_mu_structure <- function(term, data, env) {
  if (is.null(term)) {
    return(empty_phylo_mu_structure())
  }
  value <- structured_mu_design_matrix(term, data, marker = "phylo")
  dpars <- if (is.null(term$dpars)) {
    "mu"
  } else {
    term$dpars
  }
  q <- if (length(dpars) > 1L) {
    length(dpars)
  } else {
    ncol(value)
  }
  value <- expand_structured_endpoint_value(value, q, dpars, marker = "phylo")
  endpoint_covariance_labels <- if (!is.null(term$endpoint_covariance_labels)) {
    unname(as.character(term$endpoint_covariance_labels))
  } else if (is.null(term$covariance_label)) {
    rep(NA_character_, q)
  } else {
    rep(term$covariance_label, q)
  }
  block_ids <- if (!is.null(term$block_ids)) {
    as.integer(term$block_ids)
  } else {
    rep(1L, q)
  }
  block_ids <- match(block_ids, sort(unique(block_ids)))
  block_labels <- if (!is.null(term$block_labels)) {
    unname(as.character(term$block_labels))
  } else if (is.null(term$covariance_label)) {
    "phylo"
  } else {
    term$covariance_label
  }
  endpoint_blocks <- if (!is.null(term$endpoint_blocks)) {
    unname(as.character(term$endpoint_blocks))
  } else {
    block_labels[block_ids]
  }
  covariance_mode <- if (!is.null(term$covariance_mode)) {
    term$covariance_mode
  } else if (q > 2L) {
    "unstructured"
  } else {
    "scalar"
  }

  group <- term$group
  if (!group %in% names(data)) {
    cli::cli_abort(c(
      "Phylogenetic grouping variable {.field {group}} was not found in {.arg data}.",
      "x" = "Use syntax like {.code phylo(1 | species, tree = tree)} where {.field species} is a column in {.arg data}."
    ))
  }
  species <- as.character(data[[group]])
  if (length(unique(species)) < 2L) {
    cli::cli_abort(c(
      "Phylogenetic grouping variable {.field {group}} has fewer than two observed species.",
      "x" = "At least two species are needed to estimate a phylogenetic SD."
    ))
  }

  tree <- evaluate_phylo_tree(term$tree, env)
  precision <- drm_phylo_augmented_precision(tree, species = species)
  observation_node_index <- precision$species_node_index[
    precision$observation_species_index
  ]
  if (anyNA(observation_node_index)) {
    cli::cli_abort(
      "Internal error: failed to align observations with phylogenetic tip nodes."
    )
  }

  list(
    has = TRUE,
    type = "phylo",
    label = term$label,
    group = group,
    block = paste(unique(endpoint_blocks), collapse = "/"),
    covariance_label = term$covariance_label,
    covariance_mode = covariance_mode,
    block_ids = block_ids,
    block_labels = block_labels,
    endpoint_blocks = endpoint_blocks,
    endpoint_covariance_labels = endpoint_covariance_labels,
    dpars = dpars,
    q = q,
    coef_names = colnames(value),
    tree = term$tree,
    n_re = nrow(precision$precision),
    precision = precision,
    value = value,
    observation_node_index = unname(as.integer(observation_node_index)),
    observation_node_index0 = unname(as.integer(observation_node_index - 1L)),
    node_labels = precision$node_labels,
    species_levels = precision$species_levels,
    group_levels = precision$species_levels
  )
}

build_phylo_interaction_mu_structure <- function(term, data, env) {
  if (is.null(term)) {
    return(empty_phylo_mu_structure())
  }
  marker <- "phylo_interaction"
  group1 <- term$group1
  group2 <- term$group2
  missing_groups <- setdiff(c(group1, group2), names(data))
  if (length(missing_groups) > 0L) {
    cli::cli_abort(c(
      "{.fn phylo_interaction} grouping variable{?s} {.field {missing_groups}} {?was/were} not found in {.arg data}.",
      "x" = "Use syntax like {.code phylo_interaction(1 | plant:pollinator, tree1 = plant_tree, tree2 = pollinator_tree)} where both pair variables are columns in {.arg data}."
    ))
  }

  partner1 <- as.character(data[[group1]])
  partner2 <- as.character(data[[group2]])
  if (length(unique(partner1)) < 2L || length(unique(partner2)) < 2L) {
    cli::cli_abort(c(
      "{.fn phylo_interaction} needs at least two observed levels in each partner clade.",
      "x" = "{.field {group1}} has {length(unique(partner1))} observed level{?s}; {.field {group2}} has {length(unique(partner2))} observed level{?s}."
    ))
  }

  tree1 <- evaluate_phylo_tree(term$tree1, env)
  tree2 <- evaluate_phylo_tree(term$tree2, env)
  precision1 <- drm_phylo_augmented_precision(tree1, species = partner1)
  precision2 <- drm_phylo_augmented_precision(tree2, species = partner2)
  node_index1 <- precision1$species_node_index[
    precision1$observation_species_index
  ]
  node_index2 <- precision2$species_node_index[
    precision2$observation_species_index
  ]
  if (anyNA(node_index1) || anyNA(node_index2)) {
    cli::cli_abort(
      "Internal error: failed to align observations with {.fn phylo_interaction} tip nodes."
    )
  }

  n1 <- nrow(precision1$precision)
  n2 <- nrow(precision2$precision)
  precision <- Matrix::kronecker(
    precision2$precision,
    precision1$precision,
    make.dimnames = FALSE
  )
  precision <- Matrix::drop0(Matrix::Matrix(precision, sparse = TRUE))
  observation_node_index <- (node_index2 - 1L) * n1 + node_index1
  node_grid <- expand.grid(
    partner1 = precision1$node_labels,
    partner2 = precision2$node_labels,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  node_labels <- paste0(node_grid$partner1, ":", node_grid$partner2)

  value <- structured_mu_design_matrix(term, data, marker = marker)
  dpars <- if (is.null(term$dpars)) {
    "mu"
  } else {
    term$dpars
  }
  q <- if (length(dpars) > 1L) {
    length(dpars)
  } else {
    ncol(value)
  }
  value <- expand_structured_endpoint_value(value, q, dpars, marker = marker)

  list(
    has = TRUE,
    type = marker,
    label = term$label,
    group = term$group,
    group1 = group1,
    group2 = group2,
    block = "phylo_interaction",
    covariance_label = term$covariance_label,
    covariance_mode = "scalar",
    block_ids = rep(1L, q),
    block_labels = "phylo_interaction",
    endpoint_blocks = rep("phylo_interaction", q),
    endpoint_covariance_labels = rep(NA_character_, q),
    dpars = dpars,
    q = q,
    coef_names = colnames(value),
    tree = NA_character_,
    tree1 = term$tree1,
    tree2 = term$tree2,
    n_re = nrow(precision),
    precision = list(
      precision = precision,
      log_det_precision = n2 *
        precision1$log_det_precision +
        n1 * precision2$log_det_precision
    ),
    value = value,
    observation_node_index = unname(as.integer(observation_node_index)),
    observation_node_index0 = unname(as.integer(observation_node_index - 1L)),
    node_labels = node_labels,
    species_levels = character(),
    group_levels = node_labels,
    partner1_levels = precision1$species_levels,
    partner2_levels = precision2$species_levels,
    partner1_node_labels = precision1$node_labels,
    partner2_node_labels = precision2$node_labels
  )
}

build_spatial_mu_structure <- function(term, data, env) {
  if (is.null(term)) {
    return(empty_phylo_mu_structure())
  }
  if (!identical(term$structure, "coords")) {
    cli::cli_abort(c(
      "Precomputed spatial mesh fitting requires the univariate Gaussian {.code mu} slice.",
      "x" = "Requested {.code spatial(1 | {term$group}, mesh = {term$object})}.",
      "i" = "{.code mesh = } is not supported on this route.",
      "i" = "For a user-supplied spatial kernel matrix, use {.code relmat(1 | {term$group}, K = K)}.",
      "i" = "For coordinate-based spatial fields use {.code spatial(1 | {term$group}, coords = coords)}."
    ))
  }

  group <- term$group
  if (!group %in% names(data)) {
    cli::cli_abort(c(
      "Spatial grouping variable {.field {group}} was not found in {.arg data}.",
      "x" = "Use syntax like {.code spatial(1 | site, coords = coords)} where {.field site} is a column in {.arg data}."
    ))
  }
  site <- as.character(data[[group]])
  if (length(unique(site)) < 2L) {
    cli::cli_abort(c(
      "Spatial grouping variable {.field {group}} has fewer than two observed sites.",
      "x" = "At least two sites are needed to estimate a spatial SD."
    ))
  }

  coords <- evaluate_spatial_coords(term$object, env)
  precision <- drm_spatial_coords_precision(coords, site = site, group = group)
  observation_node_index <- match(site, precision$site_levels)
  if (anyNA(observation_node_index)) {
    cli::cli_abort(
      "Internal error: failed to align observations with spatial coordinate nodes."
    )
  }
  value <- structured_mu_design_matrix(term, data, marker = "spatial")
  dpars <- if (is.null(term$dpars)) {
    "mu"
  } else {
    term$dpars
  }
  q <- if (length(dpars) > 1L) {
    length(dpars)
  } else {
    ncol(value)
  }
  value <- expand_structured_endpoint_value(value, q, dpars, marker = "spatial")
  endpoint_covariance_labels <- if (!is.null(term$endpoint_covariance_labels)) {
    unname(as.character(term$endpoint_covariance_labels))
  } else if (is.null(term$covariance_label)) {
    rep(NA_character_, q)
  } else {
    rep(term$covariance_label, q)
  }
  block_ids <- if (!is.null(term$block_ids)) {
    as.integer(term$block_ids)
  } else {
    rep(1L, q)
  }
  block_ids <- match(block_ids, sort(unique(block_ids)))
  block_labels <- if (!is.null(term$block_labels)) {
    unname(as.character(term$block_labels))
  } else if (is.null(term$covariance_label)) {
    "spatial"
  } else {
    term$covariance_label
  }
  endpoint_blocks <- if (!is.null(term$endpoint_blocks)) {
    unname(as.character(term$endpoint_blocks))
  } else {
    block_labels[block_ids]
  }
  covariance_mode <- if (!is.null(term$covariance_mode)) {
    term$covariance_mode
  } else {
    "scalar"
  }

  list(
    has = TRUE,
    type = "spatial",
    label = term$label,
    group = group,
    block = paste(unique(endpoint_blocks), collapse = "/"),
    covariance_label = term$covariance_label,
    covariance_mode = covariance_mode,
    block_ids = block_ids,
    block_labels = block_labels,
    endpoint_blocks = endpoint_blocks,
    endpoint_covariance_labels = endpoint_covariance_labels,
    dpars = dpars,
    q = q,
    coef_names = colnames(value),
    tree = NA_character_,
    structure = term$structure,
    object = term$object,
    n_re = nrow(precision$precision),
    precision = precision,
    value = value,
    observation_node_index = unname(as.integer(observation_node_index)),
    observation_node_index0 = unname(as.integer(observation_node_index - 1L)),
    node_labels = precision$site_levels,
    species_levels = character(),
    group_levels = precision$site_levels
  )
}

empty_mesh_spatial_mu_structure <- function() {
  list(
    has = FALSE,
    type = "spatial",
    structure = "mesh",
    label = "spatial(1 | site)",
    n_re = 0L,
    node_labels = character(),
    coef_names = character(),
    value = numeric(),
    projection = NULL,
    precision = NULL,
    kappa_fixed = NA_real_,
    mesh = NULL
  )
}

validate_gaussian_mesh_spatial_term <- function(term, sigma_entry, data) {
  labelled <- is.character(term$covariance_label) &&
    length(term$covariance_label) == 1L &&
    !is.na(term$covariance_label) &&
    nzchar(term$covariance_label)
  if (!identical(term$dpar, "mu") ||
      !structured_term_is_intercept_only(term) ||
      labelled) {
    cli::cli_abort(c(
      "The first mesh spatial route is one unlabelled Gaussian {.code mu} intercept.",
      "i" = "Use {.code bf(y ~ spatial(1 | site, mesh = mesh), sigma ~ 1)}."
    ))
  }
  sigma_terms <- flatten_plus_terms(sigma_entry$rhs)
  if (!identical(length(sigma_terms), 1L) || !identical(deparse1(sigma_terms[[1L]]), "1")) {
    cli::cli_abort(
      "The first mesh spatial route requires {.code sigma ~ 1}."
    )
  }
  group <- term$group
  if (length(group) != 1L || !is.character(group) || is.na(group) ||
      !nzchar(group) || !group %in% names(data)) {
    cli::cli_abort(c(
      "Mesh spatial grouping variable {.val {group}} was not found in {.arg data}.",
      "i" = "Use a real column name in {.code spatial(1 | site, mesh = mesh)}; it labels observations and is never treated as a mesh-node index."
    ))
  }
  invisible(term)
}

build_mesh_spatial_mu_structure <- function(term, data, env) {
  if (is.null(term)) return(empty_mesh_spatial_mu_structure())
  if (!identical(term$type, "spatial") || !identical(term$structure, "mesh")) {
    cli::cli_abort("Internal error: expected a mesh spatial term.")
  }
  mesh <- evaluate_spatial_coords(term$object, env)
  .drm_validate_mesh(mesh)
  model_ids <- rownames(data)
  if (is.null(model_ids)) model_ids <- as.character(seq_len(nrow(data)))
  mesh_rows <- match(as.character(model_ids), as.character(mesh$alignment_ids))
  if (anyNA(mesh_rows)) {
    cli::cli_abort(c(
      "Mesh projection rows do not align with the retained model rows.",
      "x" = "Every retained model-row identifier must occur once in {.code mesh$alignment_ids}.",
      "i" = "Construct the mesh from the source data before model-frame omission, retaining its row names."
    ))
  }
  A <- methods::as(mesh$A_st[mesh_rows, , drop = FALSE], "dgCMatrix")
  if (any(Matrix::rowSums(A) <= 0) || any(abs(Matrix::rowSums(A) - 1) > 1e-8)) {
    cli::cli_abort("Every retained observation must lie inside the mesh with projection weights summing to one.")
  }
  kappa <- mesh$kappa
  Q <- kappa^4 * mesh$spde$c0 + 2 * kappa^2 * mesh$spde$g1 + mesh$spde$g2
  Q <- methods::as((Q + Matrix::t(Q)) / 2, "dgCMatrix")
  ch <- tryCatch(Matrix::Cholesky(Q, LDL = FALSE, perm = TRUE), error = function(e) NULL)
  if (is.null(ch)) {
    cli::cli_abort("The fixed-kappa mesh precision is not sparse positive definite.")
  }
  determinant <- as.numeric(Matrix::determinant(Q, logarithm = TRUE)$modulus)
  if (!is.finite(determinant)) {
    cli::cli_abort("The fixed-kappa mesh precision has a non-finite log determinant.")
  }
  sparse_cholesky <- Matrix::expand(ch)
  n_vertex <- ncol(A)
  value <- structured_mu_design_matrix(term, data, marker = "spatial")
  if (ncol(value) != 1L) {
    cli::cli_abort("The first mesh spatial route supports one random-effect coefficient.")
  }
  list(
    has = TRUE,
    type = "spatial",
    structure = "mesh",
    label = term$label,
    group = term$group,
    n_re = n_vertex,
    node_labels = paste0("vertex_", seq_len(n_vertex)),
    coef_names = colnames(value),
    value = unname(value[, 1L]),
    projection = A,
    precision = list(
      precision = Q,
      log_det_precision = determinant,
      cholesky = list(L = sparse_cholesky$L, P = sparse_cholesky$P)
    ),
    kappa_fixed = kappa,
    mesh = mesh,
    observation_ids = as.character(model_ids),
    # Fitted labels of the grouping column, kept so predict(newdata=) can say
    # when it is given a label the fit did not see, also after the data are
    # dropped.
    group_levels = unique(drm_id_labels(data[[term$group]]))
  )
}

# Convert the observed-response scale into the raw SPDE/GMRF scale used by the
# precision matrix.  With metric coordinates, this avoids a generic SD start
# that can be orders of magnitude too large purely because of coordinate units.
mesh_spatial_field_scale_start <- function(mesh, y) {
  A <- mesh$projection
  Q <- mesh$precision$precision
  response_sd <- stats::sd(y)
  fallback <- max(0.25 * response_sd, 1e-12)
  if (!is.finite(fallback) || fallback <= 0) fallback <- 1e-12
  # This is a start-value calibration only.  Solving for every observation can
  # materialise an n_vertex by n_observation dense right-hand side for a large
  # mesh, so use a deterministic, evenly spaced subset instead.
  n_reference <- min(nrow(A), 32L)
  reference_rows <- unique(round(seq.int(1L, nrow(A), length.out = n_reference)))
  A_reference <- A[reference_rows, , drop = FALSE]
  qinv_a <- tryCatch(
    Matrix::solve(Q, Matrix::t(A_reference)),
    error = function(e) NULL
  )
  if (is.null(qinv_a)) return(fallback)
  marginal_sd <- sqrt(pmax(
    Matrix::rowSums(A_reference * Matrix::t(qinv_a)), 0
  ))
  reference_sd <- stats::median(marginal_sd[is.finite(marginal_sd) & marginal_sd > 0])
  if (!is.finite(reference_sd) || reference_sd <= 0) {
    return(fallback)
  }
  max(0.25 * response_sd / reference_sd, 1e-12)
}

add_mesh_spatial_tmb_data <- function(tmb_data, spec) {
  dummy_sparse <- Matrix::sparseMatrix(
    i = integer(), j = integer(), x = numeric(), dims = c(1L, 1L)
  )
  mesh <- if (is.list(spec$structured)) spec$structured$mesh_spatial_mu else NULL
  has_mesh <- is.list(mesh) && isTRUE(mesh$has)
  tmb_data$has_mesh_spatial_mu <- as.integer(has_mesh)
  tmb_data$A_mesh_spatial <- if (has_mesh) mesh$projection else dummy_sparse
  tmb_data$Q_mesh_spatial <- if (has_mesh) mesh$precision$precision else dummy_sparse
  tmb_data$mesh_spatial_value <- if (has_mesh) mesh$value else 0
  tmb_data$log_det_Q_mesh_spatial <- if (has_mesh) mesh$precision$log_det_precision else 0
  tmb_data
}

build_known_precision_mu_structure <- function(term, data, env) {
  if (is.null(term)) {
    return(empty_phylo_mu_structure())
  }
  marker <- term$type
  group <- term$group
  if (!group %in% names(data)) {
    cli::cli_abort(c(
      "{.fn {marker}} grouping variable {.field {group}} was not found in {.arg data}.",
      "x" = "Use syntax like {.code {marker}(1 | id, Q = Q)} where {.field id} is a column in {.arg data}."
    ))
  }
  group_values <- drm_id_labels(data[[group]])
  if (length(unique(group_values)) < 2L) {
    cli::cli_abort(c(
      "{.fn {marker}} grouping variable {.field {group}} has fewer than two observed levels.",
      "x" = "At least two levels are needed to estimate a structured SD."
    ))
  }

  if (identical(marker, "animal") && identical(term$structure, "pedigree")) {
    pedigree <- evaluate_animal_pedigree(term$object, env)
    precision <- drm_pedigree_relatedness_precision(
      pedigree,
      group = group_values,
      object = term$object,
      group_name = group
    )
  } else {
    object <- evaluate_known_relatedness_matrix(term$object, env, marker)
    matrix_type <- if (term$structure %in% c("Ainv", "Q")) {
      "precision"
    } else {
      "covariance"
    }
    precision <- drm_known_relatedness_precision(
      object,
      group = group_values,
      matrix_type = matrix_type,
      marker = marker,
      object = term$object,
      group_name = group
    )
  }
  observation_node_index <- precision$species_node_index[
    precision$observation_species_index
  ]
  if (anyNA(observation_node_index)) {
    cli::cli_abort(
      "Internal error: failed to align observations with {.fn {marker}} relatedness nodes."
    )
  }
  value <- structured_mu_design_matrix(term, data, marker = marker)
  dpars <- if (is.null(term$dpars)) {
    "mu"
  } else {
    term$dpars
  }
  q <- if (length(dpars) > 1L) {
    length(dpars)
  } else {
    ncol(value)
  }
  value <- expand_structured_endpoint_value(value, q, dpars, marker = marker)
  endpoint_covariance_labels <- if (!is.null(term$endpoint_covariance_labels)) {
    unname(as.character(term$endpoint_covariance_labels))
  } else if (is.null(term$covariance_label)) {
    rep(NA_character_, q)
  } else {
    rep(term$covariance_label, q)
  }
  block_ids <- if (!is.null(term$block_ids)) {
    as.integer(term$block_ids)
  } else {
    rep(1L, q)
  }
  block_ids <- match(block_ids, sort(unique(block_ids)))
  block_labels <- if (!is.null(term$block_labels)) {
    unname(as.character(term$block_labels))
  } else if (is.null(term$covariance_label)) {
    marker
  } else {
    term$covariance_label
  }
  endpoint_blocks <- if (!is.null(term$endpoint_blocks)) {
    unname(as.character(term$endpoint_blocks))
  } else {
    block_labels[block_ids]
  }
  covariance_mode <- if (!is.null(term$covariance_mode)) {
    term$covariance_mode
  } else {
    "scalar"
  }

  list(
    has = TRUE,
    type = marker,
    label = term$label,
    group = group,
    block = paste(unique(endpoint_blocks), collapse = "/"),
    covariance_label = term$covariance_label,
    covariance_mode = covariance_mode,
    block_ids = block_ids,
    block_labels = block_labels,
    endpoint_blocks = endpoint_blocks,
    endpoint_covariance_labels = endpoint_covariance_labels,
    dpars = dpars,
    q = q,
    coef_names = colnames(value),
    tree = NA_character_,
    structure = term$structure,
    object = term$object,
    n_re = nrow(precision$precision),
    precision = precision,
    value = value,
    observation_node_index = unname(as.integer(observation_node_index)),
    observation_node_index0 = unname(as.integer(observation_node_index - 1L)),
    node_labels = precision$node_labels,
    species_levels = precision$species_levels,
    group_levels = precision$node_labels
  )
}

expand_structured_endpoint_value <- function(value, q, dpars, marker) {
  if (ncol(value) == q) {
    return(value)
  }
  if (ncol(value) == 1L && length(dpars) == q) {
    out <- matrix(
      value[, 1L],
      nrow = nrow(value),
      ncol = q,
      dimnames = list(row.names(value), rep(colnames(value)[[1L]], q))
    )
    return(out)
  }
  cli::cli_abort(c(
    "Internal error: {.fn {marker}} structured design has incompatible endpoint dimensions.",
    "x" = "Design columns: {ncol(value)}; endpoints: {q}."
  ))
}

structured_mu_design_matrix <- function(term, data, marker) {
  coef_names <- term$coef_names
  if (!is.character(coef_names) || length(coef_names) == 0L) {
    coef_names <- "(Intercept)"
  }
  value <- matrix(1, nrow = nrow(data), ncol = length(coef_names))
  colnames(value) <- coef_names
  variables <- term$variables
  variables <- variables[!is.na(variables)]
  for (variable in variables) {
    if (!variable %in% names(data)) {
      cli::cli_abort(c(
        "{.fn {marker}} slope variable {.field {variable}} was not found in {.arg data}.",
        "x" = "Use syntax like {.code {marker}(1 + {variable} | {term$group}, coords = coords)} where {.field {variable}} is a numeric column in {.arg data}."
      ))
    }
    if (!is.numeric(data[[variable]])) {
      cli::cli_abort(c(
        "{.fn {marker}} slope variable {.field {variable}} must be numeric.",
        "x" = "Structured spatial slopes currently use a numeric design value for each observation."
      ))
    }
    if (any(!is.finite(data[[variable]]))) {
      cli::cli_abort(c(
        "{.fn {marker}} slope variable {.field {variable}} must contain finite values.",
        "x" = "Remove or recode missing, infinite, or non-finite slope values before fitting the structured slope."
      ))
    }
    columns <- which(colnames(value) == variable)
    if (length(columns) == 0L) {
      cli::cli_abort(
        "Internal error: structured slope variable {.field {variable}} was not in the coefficient design."
      )
    }
    value[, columns] <- data[[variable]]
  }
  value
}

evaluate_spatial_coords <- function(name, env) {
  if (!exists(name, envir = env, inherits = TRUE)) {
    cli::cli_abort(c(
      "Could not find spatial coordinate object {.field {name}}.",
      "x" = "{.fn spatial} terms use coordinate objects from the calling environment, for example {.code spatial(1 | site, coords = coords)}."
    ))
  }
  get(name, envir = env, inherits = TRUE)
}

evaluate_known_relatedness_matrix <- function(name, env, marker) {
  if (!exists(name, envir = env, inherits = TRUE)) {
    cli::cli_abort(c(
      "Could not find {.fn {marker}} matrix object {.field {name}}.",
      "x" = "{.fn {marker}} terms use matrix objects from the calling environment, for example {.code {marker}(1 | id, Q = Q)}."
    ))
  }
  get(name, envir = env, inherits = TRUE)
}

evaluate_animal_pedigree <- function(name, env) {
  if (!exists(name, envir = env, inherits = TRUE)) {
    cli::cli_abort(c(
      "Could not find {.fn animal} pedigree object {.field {name}}.",
      "x" = "{.fn animal} pedigree terms use objects from the calling environment, for example {.code animal(1 | id, pedigree = pedigree)}."
    ))
  }
  get(name, envir = env, inherits = TRUE)
}

drm_spatial_coords_precision <- function(
  coords,
  site,
  group = "site",
  jitter = 1e-6
) {
  coords <- standardize_spatial_coords(coords, site = site, group = group)
  distances <- stats::dist(coords)
  positive_distances <- as.numeric(distances)[as.numeric(distances) > 0]
  if (length(positive_distances) == 0L) {
    cli::cli_abort(c(
      "Spatial coordinates for {.field {group}} contain no positive distances.",
      "x" = "At least two sites must have distinct coordinates."
    ))
  }
  range <- stats::median(positive_distances)
  if (!is.finite(range) || range <= 0) {
    range <- max(positive_distances)
  }
  cov <- exp(-as.matrix(distances) / range)
  diag(cov) <- diag(cov) + jitter
  chol_cov <- tryCatch(
    chol(cov),
    error = function(e) NULL
  )
  if (is.null(chol_cov)) {
    diag(cov) <- diag(cov) + sqrt(jitter)
    chol_cov <- tryCatch(
      chol(cov),
      error = function(e) NULL
    )
  }
  if (is.null(chol_cov)) {
    cli::cli_abort(c(
      "Spatial coordinate covariance was not positive definite.",
      "x" = "Check for duplicated or nearly duplicated coordinates."
    ))
  }
  precision <- chol2inv(chol_cov)
  dimnames(precision) <- dimnames(cov)
  list(
    precision = Matrix::Matrix(precision, sparse = TRUE),
    log_det_precision = -2 * sum(log(diag(chol_cov))),
    site_levels = rownames(coords),
    coords = coords,
    range = range
  )
}

standardize_spatial_coords <- function(coords, site, group = "site") {
  if (is.data.frame(coords)) {
    coords <- as.matrix(coords)
  }
  if (!is.matrix(coords) || ncol(coords) < 2L) {
    cli::cli_abort(c(
      "{.arg coords} must be a matrix or data frame with at least two columns.",
      "x" = "Use one row per {.field {group}} level, or one row per observation with constant coordinates within each level."
    ))
  }
  coords <- coords[, seq_len(2L), drop = FALSE]
  coord_df <- as.data.frame(coords)
  if (!all(vapply(coord_df, is.numeric, logical(1)))) {
    cli::cli_abort("{.arg coords} must contain numeric coordinate columns.")
  }
  coords <- as.matrix(coord_df)
  if (anyNA(coords) || any(!is.finite(coords))) {
    cli::cli_abort("{.arg coords} must contain finite numeric values.")
  }

  site_levels <- unique(as.character(site))
  if (nrow(coords) == length(site_levels)) {
    if (!is.null(rownames(coords)) && all(site_levels %in% rownames(coords))) {
      coords <- coords[site_levels, , drop = FALSE]
    } else {
      rownames(coords) <- site_levels
    }
    return(coords)
  }

  if (nrow(coords) != length(site)) {
    cli::cli_abort(c(
      "{.arg coords} must have one row per {.field {group}} level or one row per observation.",
      "x" = "{.field {group}} has {length(site_levels)} observed levels and {length(site)} observations, but {.arg coords} has {nrow(coords)} rows."
    ))
  }

  out <- matrix(NA_real_, nrow = length(site_levels), ncol = ncol(coords))
  dimnames(out) <- list(site_levels, colnames(coords))
  for (level in site_levels) {
    rows <- which(site == level)
    level_coords <- unique(coords[rows, , drop = FALSE])
    if (nrow(level_coords) != 1L) {
      cli::cli_abort(c(
        "{.arg coords} vary within spatial group {.val {level}}.",
        "x" = "The first fitted {.fn spatial} path requires one coordinate pair per {.field {group}} level."
      ))
    }
    out[level, ] <- level_coords[1L, ]
  }
  out
}

evaluate_phylo_tree <- function(name, env) {
  if (!exists(name, envir = env, inherits = TRUE)) {
    cli::cli_abort(c(
      "Could not find phylogeny object {.field {name}}.",
      "x" = "{.fn phylo} terms use objects from the calling environment, for example {.code phylo(1 | species, tree = tree)}."
    ))
  }
  get(name, envir = env, inherits = TRUE)
}

parse_sd_mu_entry <- function(entry, mu_terms) {
  if (is.null(entry)) {
    return(NULL)
  }
  target <- parse_sd_lhs(entry$lhs)
  if (isTRUE(target$explicit)) {
    cli::cli_abort(c(
      "Explicit random-effect scale targets are reserved but not implemented yet.",
      "x" = "{.code {entry$dpar}} names a target distributional parameter, coefficient, or block.",
      "i" = "This implementation supports implicit {.code sd(group)} targets only when there is exactly one unlabelled ordinary {.code mu} random intercept for the group in a family that admits SD regression."
    ))
  }
  target_group <- target$group
  matches <- which(vapply(
    mu_terms,
    function(term) identical(term$group, target_group),
    logical(1)
  ))

  if (length(matches) == 0L) {
    cli::cli_abort(c(
      "No random-effect term matches {.code {entry$dpar}}.",
      "x" = "Add {.code (1 | {target_group})} to the {.code mu} formula or remove the {.code {entry$dpar}} formula."
    ))
  }
  if (length(matches) > 1L) {
    coef_names <- unique(unlist(
      lapply(mu_terms[matches], `[[`, "coef_names"),
      use.names = FALSE
    ))
    cli::cli_abort(c(
      "Ambiguous random-effect scale target {.code {entry$dpar}}.",
      "x" = "Group {.field {target_group}} has multiple {.code mu} random-effect coefficients: {.val {coef_names}}.",
      "i" = "Explicit coefficient-specific {.fn sd} targets are planned for a later phase."
    ))
  }

  target_coef <- sum(vapply(
    mu_terms[seq_len(matches - 1L)],
    function(term) {
      length(term$coef_names)
    },
    integer(1)
  )) +
    1L
  term <- mu_terms[[matches]]
  if (
    !identical(term$type, "intercept") ||
      !identical(term$coef_names, "(Intercept)")
  ) {
    cli::cli_abort(c(
      "Ambiguous random-effect scale target {.code {entry$dpar}}.",
      "x" = "This phase supports only univariate Gaussian {.code mu} random intercepts such as {.code (1 | {target_group})}.",
      "i" = "Random-slope and correlated-block scale models are planned for a later phase."
    ))
  }
  if (!is.null(term$covariance_label)) {
    cli::cli_abort(c(
      "Labelled random-effect scale targets are not implemented yet.",
      "x" = "{.code {entry$dpar}} can target {.code (1 | {target_group})}, but not {.code (1 | {term$covariance_label} | {target_group})}."
    ))
  }

  list(
    dpar = entry$dpar,
    group = target_group,
    target_term = matches,
    target_coef = target_coef,
    label = term$label
  )
}

parse_sd_mu_entries <- function(entries, mu_terms) {
  if (length(entries) == 0L) {
    return(list())
  }
  targets <- lapply(entries, parse_sd_mu_entry, mu_terms = mu_terms)
  dpars <- vapply(targets, `[[`, character(1), "dpar")
  if (anyDuplicated(dpars)) {
    duplicate <- dpars[duplicated(dpars)][[1L]]
    cli::cli_abort(c(
      "Duplicate random-effect scale formula {.code {duplicate}}.",
      "x" = "Each unlabelled {.fn sd} target can have only one scale formula."
    ))
  }
  target_coef <- vapply(targets, `[[`, integer(1), "target_coef")
  if (anyDuplicated(target_coef)) {
    duplicate <- dpars[duplicated(target_coef)][[1L]]
    cli::cli_abort(c(
      "Duplicate random-effect scale target {.code {duplicate}}.",
      "x" = "Each {.code mu} random-effect coefficient can have only one scale formula."
    ))
  }
  targets
}

parse_sd_phylo_entry <- function(
  entry,
  phylo_term,
  allow_multiple_coefficients = FALSE,
  allow_sigma_endpoint = FALSE
) {
  target <- parse_sd_lhs(entry$lhs)
  target_level <- if (identical(target$level, "phylogenetic_interaction")) {
    "phylo_interaction"
  } else if (identical(target$fun, "sd_animal")) {
    "animal"
  } else if (identical(target$fun, "sd_relmat")) {
    "relmat"
  } else if (identical(target$fun, "sd_spatial")) {
    "spatial"
  } else if (identical(target$fun, "sd_phylo")) {
    "phylo"
  } else {
    cli::cli_abort(
      "Internal error: structured random-effect scale target {.code {entry$dpar}} has an unsupported level."
    )
  }
  if (is.null(phylo_term)) {
    cli::cli_abort(c(
      "No structured location random-effect term matches {.code {entry$dpar}}.",
      "x" = "Add a matching {.code {target_level}} term to the {.code mu} formula or remove {.code {entry$dpar}}.",
      "i" = "Structured SD formulas require the same group and dependence level as their location effect."
    ))
  }
  if (!identical(structured_mu_type(phylo_term), target_level)) {
    cli::cli_abort(c(
      "Structured random-effect SD target {.code {entry$dpar}} does not match the structured {.code mu} provider.",
      "x" = "The requested scale level is {.val {target_level}}, but the model uses {.val {structured_mu_type(phylo_term)}}.",
      "i" = "Use {.code sd({target$group}, level = \"{structured_mu_type(phylo_term)}\")} with the matching structured term."
    ))
  }
  selector_supplied <- function(value) {
    !is.null(value) && length(value) == 1L && !is.na(value)
  }
  endpoint_dpars <- phylo_mu_endpoint_dpars(phylo_term)
  sigma_q1_endpoint <- isTRUE(allow_sigma_endpoint) &&
    identical(endpoint_dpars, "sigma") &&
    identical(phylo_term$coef_names, "(Intercept)")
  sd_endpoint <- if (sigma_q1_endpoint) "sigma" else "mu"
  if (selector_supplied(target$target_dpar) &&
      !identical(target$target_dpar, sd_endpoint)) {
    cli::cli_abort(c(
      "Structured random-effect SD regression currently targets the own endpoint of the structured term only.",
      "x" = "The requested endpoint {.val {target$target_dpar}} does not identify the structured effect, which sits in {.code {unique(endpoint_dpars)}}.",
      "i" = "Use {.code dpar = \"{sd_endpoint}\"}; {.arg dpar} may be omitted only for a {.code mu} structured effect."
    ))
  }
  if (sigma_q1_endpoint && !selector_supplied(target$target_dpar)) {
    cli::cli_abort(c(
      "A structured random-effect SD formula on a {.code sigma} structured effect must name its endpoint.",
      "x" = "{.code {entry$dpar}} omits {.arg dpar}, which defaults to {.code mu}.",
      "i" = "Use {.code sd({target$group}, level = \"{target_level}\", dpar = \"sigma\")}."
    ))
  }
  if (!sigma_q1_endpoint && !all(endpoint_dpars == "mu")) {
    cli::cli_abort(c(
      "Structured random-effect SD formulas are not implemented with residual-scale effects.",
      "x" = "{.code {entry$dpar}} was combined with a {.code sigma ~ phylo(...)} endpoint.",
      "i" = "Only a structured intercept in {.code sigma} alone admits an SD formula; fit the constant phylogenetic location-scale block first, or remove the {.fn sd_phylo} formula."
    ))
  }
  if (length(phylo_term$coef_names) != 1L &&
      !isTRUE(allow_multiple_coefficients)) {
    cli::cli_abort(c(
      "Structured random-effect scale formulas currently require one structured coefficient.",
      "x" = "{.code {entry$dpar}} targets {.code {phylo_term$label}}, which has multiple structured coefficients.",
      "i" = "Use one intercept or slope coefficient per structured term; predictor-dependent scales for multi-coefficient structured blocks remain unsupported."
    ))
  }
  selected_coef <- if (selector_supplied(target$target_coef)) {
    target$target_coef
  } else if (length(phylo_term$coef_names) == 1L) {
    phylo_term$coef_names[[1L]]
  } else {
    NA_character_
  }
  if (is.na(selected_coef)) {
    cli::cli_abort(c(
      "Structured random-effect SD formulas must select a coefficient when the term has multiple fields.",
      "x" = "Available coefficients are {.val {phylo_term$coef_names}}.",
      "i" = "Set {.arg coef} to the exact coefficient name, such as {.val (Intercept)} or {.val x}."
    ))
  }
  if (!selected_coef %in% phylo_term$coef_names) {
    cli::cli_abort(c(
      "Structured random-effect SD coefficient selector does not match the available coefficient.",
      "x" = "Requested {.val {selected_coef}}; available coefficients are {.val {phylo_term$coef_names}}.",
      "i" = "Use the available coefficient name or omit {.arg coef}."
    ))
  }
  structured_block <- phylo_term$covariance_label
  if (selector_supplied(target$target_block) &&
      !identical(target$target_block, structured_block)) {
    available_block <- if (is.null(structured_block) || is.na(structured_block)) {
      "unlabelled"
    } else {
      structured_block
    }
    cli::cli_abort(c(
      "Structured random-effect SD block selector does not match the available block.",
      "x" = "Requested {.val {target$target_block}}; available block is {.val {available_block}}.",
      "i" = "Use the available block label or omit {.arg block}."
    ))
  }
  if (!identical(target_level, "phylo_interaction") &&
      !identical(target$group, phylo_term$group)) {
    cli::cli_abort(c(
      "Structured random-effect scale target {.code {entry$dpar}} does not match the grouping variable.",
      "x" = "The scale formula targets {.field {target$group}}, but the structured term uses {.field {phylo_term$group}}.",
      "i" = "Use the same grouping variable in the structured term and its SD formula."
    ))
  }

  list(
    dpar = entry$dpar,
    group = target$group,
    target_dpar = sd_endpoint,
    target_term = 1L,
    target_coef = as.integer(match(selected_coef, phylo_term$coef_names)),
    label = phylo_term$label
  )
}

parse_sd_phylo_entries <- function(
  entries,
  phylo_term,
  allow_multiple_coefficients = FALSE,
  allow_sigma_endpoint = FALSE
) {
  if (length(entries) == 0L) {
    return(list())
  }
  targets <- lapply(
    entries,
    parse_sd_phylo_entry,
    phylo_term = phylo_term,
    allow_multiple_coefficients = allow_multiple_coefficients,
    allow_sigma_endpoint = allow_sigma_endpoint
  )
  dpars <- vapply(targets, `[[`, character(1), "dpar")
  if (anyDuplicated(dpars) && !isTRUE(allow_multiple_coefficients)) {
    duplicate <- dpars[duplicated(dpars)][[1L]]
    cli::cli_abort(c(
      "Duplicate phylogenetic random-effect scale formula {.code {duplicate}}.",
      "x" = "Each {.fn sd_phylo} target can have only one scale formula."
    ))
  }
  if (length(targets) > 1L && !isTRUE(allow_multiple_coefficients)) {
    cli::cli_abort(
      "Only one univariate {.fn sd_phylo} scale formula is implemented."
    )
  }
  targets
}

parse_biv_sd_phylo_entry <- function(entry, phylo_mu) {
  target <- parse_sd_lhs(entry$lhs)
  if (!target$fun %in% c("sd_phylo1", "sd_phylo2")) {
    cli::cli_abort(
      "Internal error: bivariate phylogenetic random-effect scale target {.code {entry$dpar}} is not an {.fn sd_phylo1} or {.fn sd_phylo2} target."
    )
  }
  if (isTRUE(target$explicit)) {
    cli::cli_abort(c(
      "Explicit bivariate phylogenetic random-effect SD targets are not implemented yet.",
      "x" = "{.code {entry$dpar}} names a target distributional parameter, coefficient, or block.",
      "i" = "Use {.code sd_phylo1(species) ~ x_species} for {.code mu1} or {.code sd_phylo2(species) ~ x_species} for {.code mu2}."
    ))
  }
  target_dpar <- if (identical(target$fun, "sd_phylo1")) "mu1" else "mu2"
  if (!isTRUE(phylo_mu$has) || !identical(as.integer(phylo_mu$q), 2L)) {
    cli::cli_abort(c(
      "No bivariate phylogenetic location random-effect term matches {.code {entry$dpar}}.",
      "x" = "Add matching {.code phylo(1 | {target$group}, tree = tree)} terms to {.code mu1} and {.code mu2}, or remove {.code {entry$dpar}}.",
      "i" = "{.fn sd_phylo1} targets {.code mu1} phylogenetic location SDs; {.fn sd_phylo2} targets {.code mu2} phylogenetic location SDs."
    ))
  }
  if (!identical(target$group, phylo_mu$group)) {
    cli::cli_abort(c(
      "Bivariate phylogenetic random-effect scale target {.code {entry$dpar}} does not match the {.fn phylo} grouping variable.",
      "x" = "{.fn {target$fun}} targets group {.field {target$group}}, but {.fn phylo} uses group {.field {phylo_mu$group}}.",
      "i" = "Use the same species column in matching {.fn phylo} terms and {.code {target$fun}(species) ~ x_species}."
    ))
  }

  list(
    dpar = entry$dpar,
    group = target$group,
    target_dpar = target_dpar,
    target_endpoint = match(target_dpar, phylo_mu_dpars(phylo_mu)),
    target_term = match(target_dpar, phylo_mu_dpars(phylo_mu)),
    target_coef = match(target_dpar, phylo_mu_dpars(phylo_mu)),
    label = phylo_mu$label
  )
}

parse_biv_sd_phylo_entries <- function(entries, phylo_mu) {
  if (length(entries) == 0L) {
    return(list())
  }
  targets <- lapply(entries, parse_biv_sd_phylo_entry, phylo_mu = phylo_mu)
  dpars <- vapply(targets, `[[`, character(1), "dpar")
  if (anyDuplicated(dpars)) {
    duplicate <- dpars[duplicated(dpars)][[1L]]
    cli::cli_abort(c(
      "Duplicate bivariate phylogenetic random-effect scale formula {.code {duplicate}}.",
      "x" = "Each {.fn sd_phylo1} or {.fn sd_phylo2} target can have only one scale formula."
    ))
  }
  target_endpoint <- vapply(targets, `[[`, integer(1), "target_endpoint")
  if (anyDuplicated(target_endpoint)) {
    duplicate <- dpars[duplicated(target_endpoint)][[1L]]
    cli::cli_abort(c(
      "Duplicate bivariate phylogenetic random-effect scale target {.code {duplicate}}.",
      "x" = "Each bivariate phylogenetic location endpoint can have only one direct-SD formula."
    ))
  }
  targets
}

parse_biv_sd_mu_entry <- function(entry, re_mu) {
  target <- parse_sd_lhs(entry$lhs)
  if (!target$fun %in% c("sd1", "sd2")) {
    cli::cli_abort(
      "Internal error: bivariate random-effect scale target {.code {entry$dpar}} is not an {.fn sd1} or {.fn sd2} target."
    )
  }

  target_dpar <- if (identical(target$fun, "sd1")) "mu1" else "mu2"
  target_group <- target$group
  matches <- which(
    re_mu$dpars == target_dpar &
      re_mu$group_names == target_group
  )

  if (length(matches) == 0L) {
    cli::cli_abort(c(
      "No bivariate location random-effect term matches {.code {entry$dpar}}.",
      "x" = "Add a labelled random intercept such as {.code (1 | p | {target_group})} to the {.code {target_dpar}} formula or remove the {.code {entry$dpar}} formula.",
      "i" = "{.fn sd1} targets {.code mu1} location random-effect SDs; {.fn sd2} targets {.code mu2} location random-effect SDs."
    ))
  }
  if (length(matches) > 1L) {
    cli::cli_abort(c(
      "Ambiguous bivariate random-effect scale target {.code {entry$dpar}}.",
      "x" = "Group {.field {target_group}} has multiple {.code {target_dpar}} random-effect coefficients.",
      "i" = "Random-slope and coefficient-specific bivariate {.fn sd1} / {.fn sd2} targets are planned for a later phase."
    ))
  }
  if (!identical(re_mu$coef_names[[matches]], "(Intercept)")) {
    cli::cli_abort(c(
      "Ambiguous bivariate random-effect scale target {.code {entry$dpar}}.",
      "x" = "This phase supports only bivariate Gaussian location random intercepts.",
      "i" = "Random-slope bivariate random-effect SD models are planned for a later phase."
    ))
  }

  list(
    dpar = entry$dpar,
    group = target_group,
    target_term = matches,
    target_coef = matches,
    label = re_mu$labels[[matches]]
  )
}

parse_biv_sd_mu_entries <- function(entries, re_mu) {
  if (length(entries) == 0L) {
    return(list())
  }
  targets <- lapply(entries, parse_biv_sd_mu_entry, re_mu = re_mu)
  dpars <- vapply(targets, `[[`, character(1), "dpar")
  if (anyDuplicated(dpars)) {
    duplicate <- dpars[duplicated(dpars)][[1L]]
    cli::cli_abort(c(
      "Duplicate bivariate random-effect scale formula {.code {duplicate}}.",
      "x" = "Each {.fn sd1} or {.fn sd2} target can have only one scale formula."
    ))
  }
  target_coef <- vapply(targets, `[[`, integer(1), "target_coef")
  if (anyDuplicated(target_coef)) {
    duplicate <- dpars[duplicated(target_coef)][[1L]]
    cli::cli_abort(c(
      "Duplicate bivariate random-effect scale target {.code {duplicate}}.",
      "x" = "Each bivariate location random-effect coefficient can have only one scale formula."
    ))
  }
  targets
}

empty_random_mu_structure <- function(n) {
  list(
    n_terms = 0L,
    n_re = 0L,
    index = matrix(1L, nrow = n, ncol = 1L),
    index0 = matrix(0L, nrow = n, ncol = 1L),
    value = matrix(1, nrow = n, ncol = 1L),
    term_id0 = 0L,
    dpar_id0 = 0L,
    re_pos0 = 0L,
    re_cor_id0 = -1L,
    re_pair_index0 = -1L,
    n_cors = 0L,
    cor_labels = character(),
    labels = character(),
    dpars = character(),
    coef_names = character(),
    group_names = character(),
    covariance_labels = character(),
    groups = list(),
    value_names = character(),
    cor_model = empty_corpair_model()
  )
}

empty_random_sigma_structure <- function(n) {
  empty_random_mu_structure(n)
}

# Atom-probability random effects deliberately use the same uncorrelated
# intercept representation as the scoped zero-one-beta sigma q1 route, while
# retaining a separate carrier and parameter name.  They must never inherit
# sigma's cross-parameter covariance machinery.
empty_random_zoi_structure <- function(n) {
  empty_random_mu_structure(n)
}

empty_corpair_model <- function() {
  list(
    n_models = 0L,
    dpars = character(),
    dpar = NA_character_,
    target_cor = integer(),
    X = matrix(0, nrow = 1L, ncol = 1L),
    X_tmb = matrix(0, nrow = 1L, ncol = 1L),
    X_list = list(),
    terms_list = list(),
    model_frame_list = list(),
    group = NA_character_,
    block = NA_character_,
    level = NA_character_,
    from = NA_character_,
    to = NA_character_
  )
}

empty_sd_mu_structure <- function(n_re = 1L) {
  list(
    n_models = 0L,
    dpars = character(),
    dpar = NA_character_,
    group = NA_character_,
    target_term = NA_integer_,
    target_coef = NA_integer_,
    target_label = NA_character_,
    target_identity = list(),
    X = matrix(0, nrow = 1L, ncol = 1L),
    X_list = list(),
    coef_index = list(),
    row_index = list(),
    terms = NULL,
    terms_list = list(),
    model_frame = NULL,
    model_frame_list = list(),
    coef_names = character(),
    coef_names_list = list(),
    group_levels = character(),
    group_levels_list = list(),
    re_sd_row0 = rep.int(-1L, n_re)
  )
}

empty_sd_phylo_structure <- function(n_re = 1L) {
  list(
    n_models = 0L,
    dpars = character(),
    dpar = NA_character_,
    group = NA_character_,
    target_dpar = NA_character_,
    target_endpoint = NA_integer_,
    target_label = NA_character_,
    X = matrix(0, nrow = 1L, ncol = 1L),
    X_list = list(),
    coef_index = list(),
    row_index = list(),
    terms = NULL,
    terms_list = list(),
    model_frame = NULL,
    model_frame_list = list(),
    coef_names = character(),
    coef_names_list = list(),
    group_levels = character(),
    group_levels_list = list(),
    observation_sd_row0 = 0L,
    observation_sd_row0_list = list(),
    observation_sd_row0_by_coef = matrix(-1L, nrow = 1L, ncol = 1L),
    node_sd_row0 = rep.int(-1L, n_re)
  )
}

build_random_mu_structure <- function(terms, data,
                                     binomial_correlated = FALSE) {
  if (length(terms) == 0L) {
    return(empty_random_mu_structure(nrow(data)))
  }

  validate_random_mu_term_overlap(terms)

  coef_info <- expand_random_mu_terms(terms)
  labels <- coef_info$labels
  if (anyDuplicated(vapply(terms, `[[`, character(1), "label"))) {
    cli::cli_abort("Duplicate random-effect terms are not supported.")
  }

  index <- matrix(NA_integer_, nrow = nrow(data), ncol = length(labels))
  value <- matrix(1, nrow = nrow(data), ncol = length(labels))
  term_id0 <- integer()
  dpar_id0 <- integer()
  re_pos0 <- integer()
  re_cor_id0 <- integer()
  re_pair_index0 <- integer()
  groups <- vector("list", length(labels))
  names(groups) <- labels
  value_names <- character()
  coef_names <- character()
  group_names <- character()
  covariance_labels <- character()
  offset <- 0L
  coef_offset <- 0L
  cor_labels <- character()

  for (k in seq_along(terms)) {
    group_name <- terms[[k]]$group
    group <- factor(data[[group_name]])
    levels_k <- levels(group)
    if (length(levels_k) < 2L) {
      cli::cli_abort(c(
        "Random-effect grouping variable {.field {group_name}} has fewer than two levels.",
        "x" = "At least two groups are needed to estimate a random-effect SD."
      ))
    }
    drm_refuse_all_singleton_groups(
      group, group_name, "this initial random-effect implementation"
    )

    variables <- terms[[k]]$variables
    for (variable in variables[!is.na(variables)]) {
      if (!is.numeric(data[[variable]])) {
        cli::cli_abort(c(
          "Random-slope variable {.field {variable}} must be numeric.",
          "x" = "Factor and multi-column random slopes are planned for a later formula-grammar pass."
        ))
      }
    }

    q <- length(terms[[k]]$coef_names)
    group_index <- as.integer(group)
    cor_id0 <- -1L
    if (q == 2L) {
      cor_id0 <- length(cor_labels)
      cor_labels <- c(
        cor_labels,
        format_random_mu_cor_label(
          terms[[k]]$coef_names,
          group_name,
          terms[[k]]$covariance_label
        )
      )
    } else if (isTRUE(binomial_correlated) && q >= 3L) {
      cor_id0 <- length(cor_labels)
      pair_index <- utils::combn(seq_len(q), 2L)
      cor_labels <- c(cor_labels, vapply(seq_len(ncol(pair_index)), function(i) {
        format_random_mu_cor_label(
          terms[[k]]$coef_names[pair_index[, i]],
          group_name,
          terms[[k]]$covariance_label
        )
      }, character(1L)))
    }

    for (p in seq_len(q)) {
      coef_id <- coef_offset + p
      index[, coef_id] <- offset + (p - 1L) * length(levels_k) + group_index
      if (!identical(terms[[k]]$coef_names[[p]], "(Intercept)")) {
        variable <- terms[[k]]$coef_names[[p]]
        value[, coef_id] <- as.numeric(data[[variable]])
      }
      term_id0 <- c(term_id0, rep.int(coef_id - 1L, length(levels_k)))
      dpar_id0 <- c(dpar_id0, rep.int(0L, length(levels_k)))
      re_pos0 <- c(re_pos0, rep.int(p - 1L, length(levels_k)))
      re_cor_id0 <- c(re_cor_id0, rep.int(cor_id0, length(levels_k)))
      if (q == 2L && p == 2L) {
        re_pair_index0 <- c(
          re_pair_index0,
          offset + seq_len(length(levels_k)) - 1L
        )
      } else if (isTRUE(binomial_correlated) && q >= 3L && p > 1L) {
        re_pair_index0 <- c(
          re_pair_index0,
          offset + seq_len(length(levels_k)) - 1L
        )
      } else {
        re_pair_index0 <- c(re_pair_index0, rep.int(-1L, length(levels_k)))
      }
      groups[[coef_id]] <- levels_k
      value_names <- c(value_names, paste0(labels[[coef_id]], ":", levels_k))
      coef_names <- c(coef_names, terms[[k]]$coef_names[[p]])
      group_names <- c(group_names, group_name)
      covariance_labels <- c(
        covariance_labels,
        if (is.null(terms[[k]]$covariance_label)) {
          NA_character_
        } else {
          terms[[k]]$covariance_label
        }
      )
    }
    offset <- offset + q * length(levels_k)
    coef_offset <- coef_offset + q
  }

  list(
    n_terms = length(labels),
    n_re = offset,
    index = index,
    index0 = index - 1L,
    value = value,
    term_id0 = term_id0,
    dpar_id0 = dpar_id0,
    re_pos0 = re_pos0,
    re_cor_id0 = re_cor_id0,
    re_pair_index0 = re_pair_index0,
    n_cors = length(cor_labels),
    cor_labels = cor_labels,
    labels = labels,
    dpars = rep("mu", length(labels)),
    coef_names = coef_names,
    group_names = group_names,
    covariance_labels = covariance_labels,
    groups = groups,
    value_names = value_names
  )
}

build_random_sigma_structure <- function(terms, data) {
  # The generic mu builder already emits the correlation slots (`n_cors`,
  # `cor_labels`, `re_cor_id0`, `re_pair_index0`) for a correlated intercept+slope
  # block. Since 2026-07-08 the univariate C++ likelihood consumes them for sigma
  # (`eta_cor_sigma`), so residual-scale correlations are no longer an internal error.
  re_sigma <- build_random_mu_structure(terms, data)
  re_sigma$dpars <- rep("sigma", re_sigma$n_terms)
  re_sigma
}

build_random_zoi_structure <- function(terms, data) {
  re_zoi <- build_random_mu_structure(terms, data)
  re_zoi$dpars <- rep("zoi", re_zoi$n_terms)
  re_zoi
}

build_random_coi_structure <- function(terms, data) {
  re_coi <- build_random_mu_structure(terms, data)
  re_coi$dpars <- rep("coi", re_coi$n_terms)
  re_coi
}

empty_mu_sigma_random_covariance <- function(n_sigma_re = 1L) {
  list(
    n_cors = 0L,
    cor_labels = character(),
    sigma_cross_cor_id0 = rep.int(-1L, max(1L, n_sigma_re)),
    sigma_cross_mu_index0 = rep.int(-1L, max(1L, n_sigma_re))
  )
}

build_mu_sigma_random_covariance <- function(re_mu, re_sigma) {
  if (re_sigma$n_re == 0L) {
    return(empty_mu_sigma_random_covariance(re_sigma$n_re))
  }

  labelled_sigma <- which(!is.na(re_sigma$covariance_labels))
  if (length(labelled_sigma) == 0L) {
    return(empty_mu_sigma_random_covariance(re_sigma$n_re))
  }

  sigma_keys <- paste(
    re_sigma$covariance_labels[labelled_sigma],
    re_sigma$group_names[labelled_sigma],
    sep = "\r"
  )
  sigma_key_counts <- table(sigma_keys)
  cross_sigma <- labelled_sigma[
    sigma_key_counts[sigma_keys] == 1L
  ]
  if (length(cross_sigma) == 0L) {
    return(empty_mu_sigma_random_covariance(re_sigma$n_re))
  }

  sigma_cross_cor_id0 <- rep.int(-1L, re_sigma$n_re)
  sigma_cross_mu_index0 <- rep.int(-1L, re_sigma$n_re)
  cor_labels <- character(length(cross_sigma))

  for (cor_id in seq_along(cross_sigma)) {
    labelled_sigma <- cross_sigma[[cor_id]]
    block_label <- re_sigma$covariance_labels[[labelled_sigma]]
    group_name <- re_sigma$group_names[[labelled_sigma]]
    matching_mu <- which(
      re_mu$covariance_labels == block_label &
        re_mu$group_names == group_name
    )
    if (length(matching_mu) == 0L) {
      cli::cli_abort(c(
        "Labelled residual-scale random effects require a matching labelled {.code mu} random effect.",
        "x" = "{.code sigma} uses block {.code {block_label}} for group {.field {group_name}}, but {.code mu} does not.",
        "i" = "Use matching labels such as {.code y ~ x + (1 | {block_label} | {group_name})} and {.code sigma ~ z + (1 | {block_label} | {group_name})}."
      ))
    }
    if (length(unique(re_mu$dpars[matching_mu])) > 1L) {
      cli::cli_abort(c(
        "Larger labelled covariance blocks are not implemented yet.",
        "x" = "Block {.code {block_label}} on group {.field {group_name}} would connect {.code {re_mu$dpars[matching_mu]}} with {.code {re_sigma$dpars[[labelled_sigma]]}}.",
        "i" = "Use a same-response pair such as {.code mu1} with {.code sigma1}, or wait for the positive-definite q > 2 block parameterization."
      ))
    }
    if (length(matching_mu) > 1L) {
      cli::cli_abort(c(
        "Larger labelled {.code mu}/{.code sigma} covariance blocks are not implemented yet.",
        "x" = "Block {.code {block_label}} on group {.field {group_name}} matched {.code mu} coefficients: {.val {re_mu$coef_names[matching_mu]}}.",
        "i" = "Use one matching coefficient, such as {.code (1 | p | id)} or {.code (0 + x | p | id)}, in one same-response {.code mu}/{.code sigma} pair."
      ))
    }
    if (
      !identical(
        re_mu$coef_names[[matching_mu]],
        re_sigma$coef_names[[labelled_sigma]]
      )
    ) {
      cli::cli_abort(c(
        "Labelled {.code mu}/{.code sigma} covariance blocks need matching coefficients.",
        "x" = "{.code {re_mu$dpars[[matching_mu]]}} uses {.val {re_mu$coef_names[[matching_mu]]}}, but {.code {re_sigma$dpars[[labelled_sigma]]}} uses {.val {re_sigma$coef_names[[labelled_sigma]]}}.",
        "i" = "Use matching terms such as {.code (0 + x | p | id)} in the same-response {.code mu} and {.code sigma} formulas."
      ))
    }
    if (
      !same_response_mu_sigma_dpars(
        re_mu$dpars[[matching_mu]],
        re_sigma$dpars[[labelled_sigma]]
      )
    ) {
      cli::cli_abort(c(
        "Bivariate cross-parameter covariance blocks are same-response only in this phase.",
        "x" = "Block {.code {block_label}} pairs {.code {re_mu$dpars[[matching_mu]]}} with {.code {re_sigma$dpars[[labelled_sigma]]}}.",
        "i" = "Use matching response terms such as {.code mu1} with {.code sigma1}, or {.code mu2} with {.code sigma2}."
      ))
    }
    if (
      !identical(re_mu$groups[[matching_mu]], re_sigma$groups[[labelled_sigma]])
    ) {
      cli::cli_abort(c(
        "Labelled {.code mu}/{.code sigma} covariance blocks need matching group levels.",
        "x" = "Block {.code {block_label}} on group {.field {group_name}} did not align after row filtering."
      ))
    }

    sigma_rows <- which(re_sigma$term_id0 == labelled_sigma - 1L)
    mu_rows <- which(re_mu$term_id0 == matching_mu - 1L)
    sigma_cross_cor_id0[sigma_rows] <- cor_id - 1L
    sigma_cross_mu_index0[sigma_rows] <- mu_rows - 1L
    cor_labels[[cor_id]] <- format_cross_dpar_cor_label(
      re_mu$dpars[[matching_mu]],
      re_sigma$dpars[[labelled_sigma]],
      group_name,
      block_label,
      from_coef = re_mu$coef_names[[matching_mu]],
      to_coef = re_sigma$coef_names[[labelled_sigma]]
    )
  }

  list(
    n_cors = length(cross_sigma),
    cor_labels = cor_labels,
    sigma_cross_cor_id0 = sigma_cross_cor_id0,
    sigma_cross_mu_index0 = sigma_cross_mu_index0
  )
}

detect_biv_q4_covariance_blocks <- function(
  mu1_terms,
  mu2_terms,
  sigma1_terms,
  sigma2_terms
) {
  terms_by_dpar <- list(
    mu1 = mu1_terms,
    mu2 = mu2_terms,
    sigma1 = sigma1_terms,
    sigma2 = sigma2_terms
  )
  if (!all(lengths(terms_by_dpar) == 1L)) {
    return(list())
  }
  terms <- lapply(terms_by_dpar, function(x) x[[1L]])
  labels <- vapply(
    terms,
    function(term) {
      if (is.null(term$covariance_label)) {
        NA_character_
      } else {
        term$covariance_label
      }
    },
    character(1L)
  )
  groups <- vapply(terms, `[[`, character(1L), "group")
  if (
    anyNA(labels) ||
      length(unique(labels)) != 1L ||
      length(unique(groups)) != 1L
  ) {
    return(list())
  }
  term_types <- vapply(terms, `[[`, character(1L), "type")
  coef_names <- lapply(terms, `[[`, "coef_names")
  shared_coef_names <- Reduce(
    function(x, y) {
      if (identical(x, y)) x else NULL
    },
    coef_names
  )
  if (is.null(shared_coef_names)) {
    cli::cli_abort(c(
      "Full bivariate location-scale covariance blocks require matching coefficients.",
      "x" = "Block {.code {labels[[1L]]}} on group {.field {groups[[1L]]}} uses coefficient sets: {.val {vapply(coef_names, paste, character(1L), collapse = ', ')}}.",
      "i" = "Use the same term, such as {.code (1 + x | p | group)}, in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
    ))
  }
  is_intercept <- vapply(
    terms,
    function(term) {
      identical(term$type, "intercept") &&
        identical(term$coef_names, "(Intercept)")
    },
    logical(1L)
  )
  is_one_slope_endpoint <- all(
    term_types == "correlated_slope",
    lengths(coef_names) == 2L,
    vapply(
      coef_names,
      function(x) identical(x[[1L]], "(Intercept)"),
      logical(1L)
    )
  )
  if (!all(is_intercept) && !is_one_slope_endpoint) {
    cli::cli_abort(c(
      "Full bivariate location-scale covariance blocks allow only intercept-only or one-slope endpoint terms in this phase.",
      "x" = "Block {.code {labels[[1L]]}} on group {.field {groups[[1L]]}} includes random slopes.",
      "i" = "Use {.code (1 | p | group)} across all four endpoints, or one shared q8 term such as {.code (1 + x | p | group)} across {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
    ))
  }

  list(list(
    block_label = labels[[1L]],
    group = groups[[1L]],
    coef_names = shared_coef_names
  ))
}

detect_biv_mu_qgt2_covariance_blocks <- function(mu1_terms, mu2_terms) {
  if (length(mu1_terms) != 1L || length(mu2_terms) != 1L) {
    return(list())
  }

  terms <- list(mu1 = mu1_terms[[1L]], mu2 = mu2_terms[[1L]])
  labels <- vapply(
    terms,
    function(term) {
      if (is.null(term$covariance_label)) {
        NA_character_
      } else {
        term$covariance_label
      }
    },
    character(1L)
  )
  groups <- vapply(terms, `[[`, character(1L), "group")
  if (
    anyNA(labels) ||
      length(unique(labels)) != 1L ||
      length(unique(groups)) != 1L
  ) {
    return(list())
  }

  term_types <- vapply(terms, `[[`, character(1L), "type")
  if (!all(term_types %in% c("correlated_slope", "correlated_block"))) {
    return(list())
  }
  coef_names <- lapply(terms, `[[`, "coef_names")
  if (!identical(coef_names[[1L]], coef_names[[2L]])) {
    cli::cli_abort(c(
      "Bivariate location intercept-slope covariance blocks must use matching coefficients.",
      "x" = "{.code mu1} uses {.val {coef_names[[1L]]}}, but {.code mu2} uses {.val {coef_names[[2L]]}}.",
      "i" = "Use matching terms such as {.code (1 + x | p | id)} in both {.code mu1} and {.code mu2}."
    ))
  }
  list(list(
    block_label = labels[[1L]],
    group = groups[[1L]],
    coef_names = coef_names[[1L]]
  ))
}

reject_biv_sd_mu_q4_mixture <- function(entries, q4_blocks) {
  if (length(entries) == 0L || length(q4_blocks) == 0L) {
    return(invisible(FALSE))
  }

  q4_groups <- vapply(q4_blocks, `[[`, character(1L), "group")
  q4_labels <- vapply(q4_blocks, `[[`, character(1L), "block_label")
  target_groups <- vapply(
    entries,
    function(entry) parse_sd_lhs(entry$lhs)$group,
    character(1L)
  )
  mixed <- which(target_groups %in% q4_groups)
  if (length(mixed) == 0L) {
    return(invisible(FALSE))
  }

  entry <- entries[[mixed[[1L]]]]
  target <- parse_sd_lhs(entry$lhs)
  block_pos <- match(target$group, q4_groups)
  cli::cli_abort(c(
    "Do not combine Family A location-scale covariance blocks with Family B direct SD formulas for the same group.",
    "x" = "{.code {entry$dpar}} targets the {.code {if (identical(target$fun, \"sd1\")) \"mu1\" else \"mu2\"}} location random-effect SD for group {.field {target$group}}, but block {.code {q4_labels[[block_pos]]}} already estimates the joint {.code mu1}/{.code mu2}/{.code sigma1}/{.code sigma2} random-effect covariance for that group.",
    "i" = "Remove {.code {entry$dpar}}, or fit a location-only block if you want direct {.fn sd1} / {.fn sd2} scale regression."
  ))
}

remove_biv_q4_terms <- function(terms, q4_blocks) {
  if (length(terms) == 0L || length(q4_blocks) == 0L) {
    return(terms)
  }
  keep <- vapply(
    terms,
    function(term) {
      !any(vapply(
        q4_blocks,
        function(block) {
          identical(term$covariance_label, block$block_label) &&
            identical(term$group, block$group)
        },
        logical(1L)
      ))
    },
    logical(1L)
  )
  terms[keep]
}

empty_labelled_covariance_block_registry <- function() {
  list(
    n_blocks = 0L,
    n_qgt2_blocks = 0L,
    n_qgt2_re = 0L,
    n_qgt2_sd = 0L,
    n_qgt2_theta = 0L,
    blocks = data.frame(
      block_id0 = integer(),
      level = character(),
      group = character(),
      block_label = character(),
      n_members = integer(),
      n_groups = integer(),
      group_levels = I(list()),
      n_pairs = integer(),
      implemented = logical(),
      stringsAsFactors = FALSE
    ),
    members = data.frame(
      block_id0 = integer(),
      member_id0 = integer(),
      component = character(),
      dpar = character(),
      response_index = integer(),
      coef = character(),
      source_term_id0 = integer(),
      coef_pos0 = integer(),
      group = character(),
      block_label = character(),
      label = character(),
      n_groups = integer(),
      group_levels = I(list()),
      latent_index0 = I(list()),
      design_value = I(list()),
      cor_id0 = I(list()),
      pair_index0 = I(list()),
      stringsAsFactors = FALSE
    ),
    pairs = data.frame(
      block_id0 = integer(),
      pair_id0 = integer(),
      from_member_id0 = integer(),
      to_member_id0 = integer(),
      from_dpar = character(),
      to_dpar = character(),
      from_coef = character(),
      to_coef = character(),
      class = character(),
      parameter = character(),
      tmb_parameter = character(),
      tmb_index = integer(),
      stringsAsFactors = FALSE
    ),
    tmb_data = empty_labelled_covariance_block_tmb_data()
  )
}

build_labelled_covariance_block_registry <- function(
  re_mu,
  re_sigma,
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  q4_blocks = list(),
  mu_qgt2_blocks = list(),
  re_mu_full = re_mu,
  re_sigma_full = re_sigma,
  re_mu_full_terms = list(),
  re_sigma_full_terms = list()
) {
  registry <- empty_labelled_covariance_block_registry()
  registry <- add_q4_covariance_blocks(
    registry,
    re_mu_full,
    re_sigma_full,
    q4_blocks
  )
  registry <- add_biv_mu_qgt2_covariance_blocks(
    registry,
    re_mu_full,
    mu_qgt2_blocks
  )
  registry <- add_large_same_parameter_covariance_blocks(
    registry,
    re_mu_full,
    re_mu_full_terms
  )
  registry <- add_large_same_parameter_covariance_blocks(
    registry,
    re_sigma_full,
    re_sigma_full_terms
  )
  registry <- add_same_parameter_covariance_blocks(
    registry,
    re_mu,
    tmb_parameter = "eta_cor_mu"
  )
  registry <- add_same_parameter_covariance_blocks(
    registry,
    re_sigma,
    tmb_parameter = "eta_cor_sigma"
  )
  registry <- add_mu_sigma_covariance_blocks(
    registry,
    re_mu,
    re_sigma,
    re_mu_sigma
  )
  registry$n_blocks <- nrow(registry$blocks)
  registry <- update_qgt2_covariance_counts(registry)
  registry$tmb_data <- labelled_covariance_block_tmb_data(registry)
  registry
}

add_biv_mu_qgt2_covariance_blocks <- function(
  registry,
  re_mu,
  mu_qgt2_blocks
) {
  if (length(mu_qgt2_blocks) == 0L) {
    return(registry)
  }

  for (block in mu_qgt2_blocks) {
    member_terms <- which(
      re_mu$covariance_labels == block$block_label &
        re_mu$group_names == block$group
    )
    expected_q <- 2L * length(block$coef_names)
    if (length(member_terms) != expected_q) {
      cli::cli_abort(c(
        "Internal error: bivariate location covariance block metadata did not find the expected members.",
        "x" = "Block {.code {block$block_label}} on group {.field {block$group}} expected {expected_q} members but found {length(member_terms)}."
      ))
    }
    member_dpars <- re_mu$dpars[member_terms]
    member_coefs <- re_mu$coef_names[member_terms]
    expected_dpars <- rep(c("mu1", "mu2"), each = length(block$coef_names))
    expected_coefs <- rep(block$coef_names, times = 2L)
    if (
      !identical(member_dpars, expected_dpars) ||
        !identical(member_coefs, expected_coefs)
    ) {
      cli::cli_abort(c(
        "Internal error: bivariate location covariance block members are not in endpoint order.",
        "x" = "Found members: {.val {paste(member_dpars, member_coefs, sep = ':')}}."
      ))
    }
    pair_terms <- utils::combn(member_terms, 2L)
    pair_labels <- vapply(
      seq_len(ncol(pair_terms)),
      function(j) {
        from <- pair_terms[1L, j]
        to <- pair_terms[2L, j]
        format_cross_dpar_cor_label(
          re_mu$dpars[[from]],
          re_mu$dpars[[to]],
          group = block$group,
          covariance_label = block$block_label,
          from_coef = re_mu$coef_names[[from]],
          to_coef = re_mu$coef_names[[to]]
        )
      },
      character(1L)
    )
    n_pairs <- length(pair_labels)
    registry <- append_covariance_registry_block(
      registry,
      re_list = list(re_mu),
      member_terms = list(member_terms),
      parameter = pair_labels,
      tmb_parameter = rep("theta_re_cov", n_pairs),
      tmb_index = covariance_registry_next_theta_index(registry, n_pairs),
      implemented = TRUE
    )
  }

  registry
}

add_q4_covariance_blocks <- function(
  registry,
  re_mu,
  re_sigma,
  q4_blocks
) {
  if (length(q4_blocks) == 0L) {
    return(registry)
  }

  theta_offset <- 0L
  for (block in q4_blocks) {
    mu_terms <- which(
      re_mu$covariance_labels == block$block_label &
        re_mu$group_names == block$group
    )
    sigma_terms <- which(
      re_sigma$covariance_labels == block$block_label &
        re_sigma$group_names == block$group
    )
    coef_names <- block$coef_names
    if (is.null(coef_names)) {
      coef_names <- "(Intercept)"
    }
    expected_n <- 2L * length(coef_names)
    if (length(mu_terms) != expected_n || length(sigma_terms) != expected_n) {
      cli::cli_abort(c(
        "Internal error: endpoint covariance block metadata did not find the expected location and scale members.",
        "x" = "Block {.code {block$block_label}} on group {.field {block$group}} expected {expected_n} location and {expected_n} scale members but found {length(mu_terms)} and {length(sigma_terms)}."
      ))
    }
    member_dpars <- c(re_mu$dpars[mu_terms], re_sigma$dpars[sigma_terms])
    member_coefs <- c(
      re_mu$coef_names[mu_terms],
      re_sigma$coef_names[sigma_terms]
    )
    expected_dpars <- rep(
      c("mu1", "mu2", "sigma1", "sigma2"),
      each = length(coef_names)
    )
    expected_coefs <- rep(coef_names, times = 4L)
    if (
      !identical(member_dpars, expected_dpars) ||
        !identical(member_coefs, expected_coefs)
    ) {
      cli::cli_abort(c(
        "Internal error: endpoint covariance block members are not in endpoint order.",
        "x" = "Found members: {.val {paste(member_dpars, member_coefs, sep = ':')}}."
      ))
    }
    pair_terms <- utils::combn(seq_along(member_dpars), 2L)
    pair_labels <- vapply(
      seq_len(ncol(pair_terms)),
      function(j) {
        from <- pair_terms[1L, j]
        to <- pair_terms[2L, j]
        format_cross_dpar_cor_label(
          member_dpars[[from]],
          member_dpars[[to]],
          group = block$group,
          covariance_label = block$block_label,
          from_coef = member_coefs[[from]],
          to_coef = member_coefs[[to]]
        )
      },
      character(1L)
    )
    registry <- append_covariance_registry_block(
      registry,
      re_list = list(re_mu, re_sigma),
      member_terms = list(mu_terms, sigma_terms),
      parameter = pair_labels,
      tmb_parameter = rep("theta_re_cov", length(pair_labels)),
      tmb_index = theta_offset + seq_along(pair_labels),
      implemented = TRUE
    )
    theta_offset <- theta_offset + length(pair_labels)
  }
  registry
}

add_large_same_parameter_covariance_blocks <- function(
  registry,
  re,
  terms
) {
  if (length(terms) == 0L || re$n_terms == 0L) {
    return(registry)
  }

  term_sizes <- vapply(
    terms,
    function(term) length(term$coef_names),
    integer(1L)
  )
  term_starts <- c(1L, cumsum(term_sizes)[-length(term_sizes)] + 1L)

  for (k in which(term_sizes > 2L)) {
    q <- term_sizes[[k]]
    member_terms <- seq.int(term_starts[[k]], length.out = q)
    pair_coefs <- utils::combn(terms[[k]]$coef_names, 2L)
    pair_labels <- vapply(
      seq_len(ncol(pair_coefs)),
      function(j) {
        format_random_mu_cor_label(
          pair_coefs[, j],
          terms[[k]]$group,
          terms[[k]]$covariance_label
        )
      },
      character(1L)
    )
    n_pairs <- length(pair_labels)
    tmb_index <- covariance_registry_next_theta_index(registry, n_pairs)
    registry <- append_covariance_registry_block(
      registry,
      re_list = list(re),
      member_terms = list(member_terms),
      parameter = pair_labels,
      tmb_parameter = rep("theta_re_cov", n_pairs),
      tmb_index = tmb_index,
      implemented = TRUE
    )
  }

  registry
}

covariance_registry_next_theta_index <- function(registry, n) {
  if (n == 0L) {
    return(integer())
  }
  current <- if (nrow(registry$blocks) == 0L) {
    0L
  } else {
    sum(
      registry$blocks$n_pairs[
        registry$blocks$n_members > 2L &
          registry$blocks$implemented
      ]
    )
  }
  current + seq_len(n)
}

update_qgt2_covariance_counts <- function(registry) {
  if (registry$n_blocks == 0L) {
    registry$n_qgt2_blocks <- 0L
    registry$n_qgt2_re <- 0L
    registry$n_qgt2_sd <- 0L
    registry$n_qgt2_theta <- 0L
    return(registry)
  }
  qgt2 <- registry$blocks$n_members > 2L & registry$blocks$implemented
  registry$n_qgt2_blocks <- sum(qgt2)
  registry$n_qgt2_re <- sum(
    registry$blocks$n_members[qgt2] *
      registry$blocks$n_groups[qgt2]
  )
  registry$n_qgt2_sd <- sum(registry$blocks$n_members[qgt2])
  registry$n_qgt2_theta <- sum(registry$blocks$n_pairs[qgt2])
  registry
}

qgt2_covariance_blocks <- function(registry) {
  if (!is.list(registry) || registry$n_blocks == 0L) {
    return(registry$blocks[0L, , drop = FALSE])
  }
  registry$blocks[
    registry$blocks$n_members > 2L & registry$blocks$implemented,
    ,
    drop = FALSE
  ]
}

qgt2_covariance_members <- function(registry) {
  blocks <- qgt2_covariance_blocks(registry)
  if (nrow(blocks) == 0L) {
    return(registry$members[0L, , drop = FALSE])
  }
  out <- registry$members[
    registry$members$block_id0 %in% blocks$block_id0,
    ,
    drop = FALSE
  ]
  out[order(out$block_id0, out$member_id0), , drop = FALSE]
}

qgt2_covariance_pairs <- function(registry) {
  blocks <- qgt2_covariance_blocks(registry)
  if (nrow(blocks) == 0L) {
    return(registry$pairs[0L, , drop = FALSE])
  }
  out <- registry$pairs[
    registry$pairs$block_id0 %in% blocks$block_id0,
    ,
    drop = FALSE
  ]
  out[order(out$block_id0, out$pair_id0), , drop = FALSE]
}

add_same_parameter_covariance_blocks <- function(
  registry,
  re,
  tmb_parameter
) {
  if (re$n_cors == 0L) {
    return(registry)
  }

  for (cor_id in seq_len(re$n_cors)) {
    right_rows <- which(re$re_cor_id0 == cor_id - 1L)
    left_rows <- re$re_pair_index0[right_rows] + 1L
    left_rows <- left_rows[left_rows > 0L]
    member_terms <- unique(c(
      re$term_id0[left_rows] + 1L,
      re$term_id0[right_rows] + 1L
    ))
    registry <- append_covariance_registry_block(
      registry,
      re_list = list(re),
      member_terms = list(member_terms),
      parameter = re$cor_labels[[cor_id]],
      tmb_parameter = tmb_parameter,
      tmb_index = cor_id
    )
  }
  registry
}

add_mu_sigma_covariance_blocks <- function(
  registry,
  re_mu,
  re_sigma,
  re_mu_sigma
) {
  if (re_mu_sigma$n_cors == 0L) {
    return(registry)
  }

  for (cor_id in seq_len(re_mu_sigma$n_cors)) {
    sigma_rows <- which(re_mu_sigma$sigma_cross_cor_id0 == cor_id - 1L)
    mu_rows <- re_mu_sigma$sigma_cross_mu_index0[sigma_rows] + 1L
    mu_rows <- mu_rows[mu_rows > 0L]
    mu_terms <- unique(re_mu$term_id0[mu_rows] + 1L)
    sigma_terms <- unique(re_sigma$term_id0[sigma_rows] + 1L)
    registry <- append_covariance_registry_block(
      registry,
      re_list = list(re_mu, re_sigma),
      member_terms = list(mu_terms, sigma_terms),
      parameter = re_mu_sigma$cor_labels[[cor_id]],
      tmb_parameter = "eta_cor_mu_sigma",
      tmb_index = cor_id
    )
  }
  registry
}

append_covariance_registry_block <- function(
  registry,
  re_list,
  member_terms,
  parameter,
  tmb_parameter,
  tmb_index,
  implemented = TRUE
) {
  block_id0 <- nrow(registry$blocks)
  member_rows <- do.call(
    rbind,
    Map(
      function(re, terms, component) {
        do.call(
          rbind,
          lapply(
            terms,
            covariance_registry_member_row,
            re = re,
            component = component
          )
        )
      },
      re_list,
      member_terms,
      vapply(re_list, covariance_registry_component, character(1L))
    )
  )
  member_rows$block_id0 <- block_id0
  member_rows$member_id0 <- seq_len(nrow(member_rows)) - 1L

  block_groups <- unique(member_rows$group)
  block_labels <- unique(member_rows$block_label)
  block_label <- block_labels[!is.na(block_labels)]
  if (length(block_label) == 0L) {
    block_label <- NA_character_
  } else {
    block_label <- block_label[[1L]]
  }
  n_groups <- unique(member_rows$n_groups)
  if (length(n_groups) != 1L) {
    n_groups <- NA_integer_
  }
  group_levels <- member_rows$group_levels[[1L]]

  registry$blocks <- rbind(
    registry$blocks,
    data.frame(
      block_id0 = block_id0,
      level = "group",
      group = block_groups[[1L]],
      block_label = block_label,
      n_members = nrow(member_rows),
      n_groups = n_groups[[1L]],
      group_levels = I(list(group_levels)),
      n_pairs = as.integer(choose(nrow(member_rows), 2L)),
      implemented = implemented,
      stringsAsFactors = FALSE
    )
  )

  registry$members <- rbind(
    registry$members,
    member_rows[, names(registry$members), drop = FALSE]
  )

  registry$pairs <- rbind(
    registry$pairs,
    covariance_registry_pair_rows(
      block_id0,
      member_rows,
      parameter,
      tmb_parameter,
      tmb_index
    )
  )
  registry
}

covariance_registry_pair_rows <- function(
  block_id0,
  member_rows,
  parameter,
  tmb_parameter,
  tmb_index
) {
  if (nrow(member_rows) < 2L) {
    return(empty_labelled_covariance_block_registry()$pairs)
  }

  pair_members <- utils::combn(seq_len(nrow(member_rows)), 2L)
  n_pairs <- ncol(pair_members)
  parameter <- recycle_covariance_pair_field(parameter, n_pairs, "parameter")
  tmb_parameter <- recycle_covariance_pair_field(
    tmb_parameter,
    n_pairs,
    "tmb_parameter"
  )
  tmb_index <- recycle_covariance_pair_field(tmb_index, n_pairs, "tmb_index")
  from <- pair_members[1L, ]
  to <- pair_members[2L, ]

  data.frame(
    block_id0 = block_id0,
    pair_id0 = seq_len(n_pairs) - 1L,
    from_member_id0 = member_rows$member_id0[from],
    to_member_id0 = member_rows$member_id0[to],
    from_dpar = member_rows$dpar[from],
    to_dpar = member_rows$dpar[to],
    from_coef = member_rows$coef[from],
    to_coef = member_rows$coef[to],
    class = mapply(
      covariance_block_pair_class,
      member_rows$dpar[from],
      member_rows$coef[from],
      member_rows$dpar[to],
      member_rows$coef[to],
      USE.NAMES = FALSE
    ),
    parameter = parameter,
    tmb_parameter = tmb_parameter,
    tmb_index = tmb_index,
    stringsAsFactors = FALSE
  )
}

recycle_covariance_pair_field <- function(x, n, field) {
  if (length(x) == 1L) {
    return(rep(x, n))
  }
  if (length(x) == n) {
    return(x)
  }
  cli::cli_abort(c(
    "Internal error: covariance-block pair field {.field {field}} has incompatible length.",
    "x" = "Expected length 1 or {n}, but found {length(x)}."
  ))
}

covariance_registry_member_row <- function(term, re, component) {
  term_rows <- which(re$term_id0 == term - 1L)
  coef_index <- unique(re$re_pos0[term_rows] + 1L)
  if (length(coef_index) != 1L) {
    coef_index <- NA_integer_
  }
  n_groups <- length(re$groups[[term]])
  group_index0 <- re$index0[, term] %% n_groups
  data.frame(
    block_id0 = NA_integer_,
    member_id0 = NA_integer_,
    component = component,
    dpar = re$dpars[[term]],
    response_index = covariance_member_response_index(re$dpars[[term]]),
    coef = re$coef_names[[term]],
    source_term_id0 = term - 1L,
    coef_pos0 = coef_index - 1L,
    group = re$group_names[[term]],
    block_label = re$covariance_labels[[term]],
    label = re$labels[[term]],
    n_groups = n_groups,
    group_levels = I(list(re$groups[[term]])),
    latent_index0 = I(list(group_index0)),
    design_value = I(list(re$value[, term])),
    cor_id0 = I(list(re$re_cor_id0[term_rows])),
    pair_index0 = I(list(re$re_pair_index0[term_rows])),
    stringsAsFactors = FALSE
  )
}

covariance_registry_component <- function(re) {
  sub("[0-9]+$", "", re$dpars[[1L]])
}

empty_labelled_covariance_block_tmb_data <- function() {
  list(
    n_re_cov_blocks = 0L,
    re_cov_block_size = 0L,
    re_cov_block_group_count = 0L,
    re_cov_block_member_start = 0L,
    re_cov_block_pair_start = 0L,
    re_cov_member_component = 0L,
    re_cov_member_dpar = 0L,
    re_cov_member_response = -1L,
    re_cov_member_source_term = 0L,
    re_cov_member_coef_pos = 0L,
    re_cov_member_latent_index = matrix(0L, nrow = 1L, ncol = 1L),
    re_cov_member_design_value = matrix(0, nrow = 1L, ncol = 1L),
    re_cov_member_sd_row = matrix(-1L, nrow = 1L, ncol = 1L),
    re_cov_pair_from_member = 0L,
    re_cov_pair_to_member = 0L,
    re_cov_pair_parameter = 0L,
    re_cov_pair_parameter_index = 0L,
    re_cov_probe_theta = numeric(0),
    re_cov_probe_sd = numeric(0),
    re_cov_probe_x = numeric(0),
    re_cov_probe_z = numeric(0),
    re_cov_probe_covariance = matrix(0, nrow = 1L, ncol = 1L)
  )
}

labelled_covariance_block_tmb_data <- function(
  registry,
  allow_unimplemented = FALSE
) {
  if (registry$n_blocks == 0L) {
    return(empty_labelled_covariance_block_tmb_data())
  }

  blocks <- registry$blocks
  members <- registry$members
  pairs <- registry$pairs
  unimplemented_large <- blocks$n_members != 2L & !blocks$implemented
  if (any(unimplemented_large) && !allow_unimplemented) {
    cli::cli_abort(c(
      "Internal error: dormant covariance-block TMB data only supports implemented two-member blocks.",
      "x" = "Found block size{?s}: {.val {unique(blocks$n_members)}}.",
      "i" = "Add a positive-definite q > 2 parameterization before exporting larger blocks to TMB."
    ))
  }
  member_counts <- as.integer(blocks$n_members)
  pair_counts <- as.integer(blocks$n_pairs)
  if (nrow(pairs) != sum(pair_counts)) {
    cli::cli_abort(c(
      "Internal error: covariance-block pair table is incomplete.",
      "x" = "Block metadata advertises {sum(pair_counts)} pair{?s}, but the pair table has {nrow(pairs)} row{?s}."
    ))
  }
  member_start <- as.integer(c(
    0L,
    cumsum(member_counts)[-length(member_counts)]
  ))
  pair_start <- as.integer(c(0L, cumsum(pair_counts)[-length(pair_counts)]))
  member_response <- members$response_index
  member_response[is.na(member_response)] <- 0L
  pair_parameter <- covariance_parameter_code(pairs$tmb_parameter)
  pair_parameter[is.na(pair_parameter)] <- -1L
  pair_parameter_index <- pairs$tmb_index - 1L
  pair_parameter_index[is.na(pair_parameter_index)] <- -1L

  list(
    n_re_cov_blocks = registry$n_blocks,
    re_cov_block_size = member_counts,
    re_cov_block_group_count = blocks$n_groups,
    re_cov_block_member_start = member_start,
    re_cov_block_pair_start = pair_start,
    re_cov_member_component = covariance_component_code(members$component),
    re_cov_member_dpar = covariance_dpar_code(members$dpar),
    re_cov_member_response = member_response - 1L,
    re_cov_member_source_term = members$source_term_id0,
    re_cov_member_coef_pos = members$coef_pos0,
    re_cov_member_latent_index = do.call(cbind, members$latent_index0),
    re_cov_member_design_value = do.call(cbind, members$design_value),
    re_cov_member_sd_row = matrix(-1L, nrow = 1L, ncol = 1L),
    re_cov_pair_from_member = pairs$from_member_id0,
    re_cov_pair_to_member = pairs$to_member_id0,
    re_cov_pair_parameter = as.integer(pair_parameter),
    re_cov_pair_parameter_index = as.integer(pair_parameter_index),
    re_cov_probe_theta = numeric(0),
    re_cov_probe_sd = numeric(0),
    re_cov_probe_x = numeric(0),
    re_cov_probe_z = numeric(0),
    re_cov_probe_covariance = matrix(0, nrow = 1L, ncol = 1L)
  )
}

covariance_component_code <- function(component) {
  unname(match(component, c("mu", "sigma")) - 1L)
}

covariance_dpar_code <- function(dpar) {
  unname(match(dpar, c("mu", "sigma", "mu1", "mu2", "sigma1", "sigma2")) - 1L)
}

covariance_parameter_code <- function(parameter) {
  unname(
    match(
      parameter,
      c("eta_cor_mu", "eta_cor_mu_sigma", "eta_cor_sigma", "theta_re_cov")
    ) -
      1L
  )
}

covariance_member_response_index <- function(dpar) {
  suffix <- sub("^(mu|sigma)", "", dpar)
  if (suffix %in% c("1", "2")) {
    return(as.integer(suffix))
  }
  NA_integer_
}

covariance_block_pair_class <- function(
  from_dpar,
  from_coef,
  to_dpar,
  to_coef
) {
  from_family <- sub("[0-9]+$", "", from_dpar)
  to_family <- sub("[0-9]+$", "", to_dpar)
  from_intercept <- identical(from_coef, "(Intercept)")
  to_intercept <- identical(to_coef, "(Intercept)")
  if (identical(from_family, "mu") && identical(to_family, "mu")) {
    if (from_intercept && to_intercept) {
      return("mean-mean")
    }
    if (!from_intercept && !to_intercept) {
      return("slope-slope")
    }
    return("mean-slope")
  }
  if (identical(from_family, "sigma") && identical(to_family, "sigma")) {
    if (!identical(from_dpar, to_dpar)) {
      return("scale-scale")
    }
    if (from_intercept && to_intercept) {
      return("scale-scale")
    }
    if (!from_intercept && !to_intercept) {
      return("malleability")
    }
    return("scale-slope")
  }
  if (
    (identical(from_family, "mu") && identical(to_family, "sigma")) ||
      (identical(from_family, "sigma") && identical(to_family, "mu"))
  ) {
    if (from_intercept && to_intercept) {
      return("mean-scale")
    }
    if (identical(from_family, "mu") && !from_intercept && to_intercept) {
      return("slope-scale")
    }
    if (identical(from_family, "sigma") && from_intercept && !to_intercept) {
      return("slope-scale")
    }
    return("mean-scale-slope")
  }
  paste0(from_dpar, "-", to_dpar)
}

same_response_mu_sigma_dpars <- function(mu_dpar, sigma_dpar) {
  mu_suffix <- sub("^mu", "", mu_dpar)
  sigma_suffix <- sub("^sigma", "", sigma_dpar)
  identical(mu_suffix, sigma_suffix)
}

validate_biv_random_covariance_surface <- function(
  re_mu,
  re_sigma,
  re_mu_sigma
) {
  mu_cross_terms <- integer()
  if (re_mu_sigma$n_cors > 0L) {
    mu_rows <- unique(
      re_mu_sigma$sigma_cross_mu_index0[
        re_mu_sigma$sigma_cross_mu_index0 >= 0L
      ] +
        1L
    )
    mu_cross_terms <- unique(re_mu$term_id0[mu_rows] + 1L)
  }
  sigma_cross_terms <- unique(which(
    re_mu_sigma$sigma_cross_cor_id0 >= 0L
  ))
  if (length(sigma_cross_terms) > 0L) {
    sigma_cross_terms <- unique(re_sigma$term_id0[sigma_cross_terms] + 1L)
  }

  mu_same_terms <- if (re_mu$n_cors > 0L) seq_len(re_mu$n_terms) else integer()
  sigma_same_terms <- if (re_sigma$n_cors > 0L) {
    seq_len(re_sigma$n_terms)
  } else {
    integer()
  }
  labelled_mu <- which(!is.na(re_mu$covariance_labels))
  labelled_sigma <- which(!is.na(re_sigma$covariance_labels))
  unpaired_mu <- setdiff(labelled_mu, c(mu_same_terms, mu_cross_terms))
  unpaired_sigma <- setdiff(
    labelled_sigma,
    c(sigma_same_terms, sigma_cross_terms)
  )

  if (length(unpaired_mu) > 0L) {
    i <- unpaired_mu[[1L]]
    cli::cli_abort(c(
      "Bivariate labelled {.code mu} random effects must be part of an implemented covariance block.",
      "x" = "{.code {re_mu$dpars[[i]]}} uses block {.code {re_mu$covariance_labels[[i]]}} on group {.field {re_mu$group_names[[i]]}} without a supported partner.",
      "i" = "Use matching {.code mu1}/{.code mu2} terms for a mean-mean block or a same-response {.code mu}/ {.code sigma} pair for a response-specific mean-scale block."
    ))
  }
  if (length(unpaired_sigma) > 0L) {
    i <- unpaired_sigma[[1L]]
    cli::cli_abort(c(
      "Bivariate labelled {.code sigma} random effects must be part of an implemented covariance block.",
      "x" = "{.code {re_sigma$dpars[[i]]}} uses block {.code {re_sigma$covariance_labels[[i]]}} on group {.field {re_sigma$group_names[[i]]}} without a supported partner.",
      "i" = "Use matching {.code sigma1}/{.code sigma2} terms for a scale-scale block or a same-response {.code mu}/ {.code sigma} pair for a response-specific mean-scale block."
    ))
  }
  invisible(TRUE)
}

build_biv_mu_random_structure <- function(mu1_terms, mu2_terms, data) {
  build_biv_parameter_random_structure(
    mu1_terms,
    mu2_terms,
    data,
    dpars = c("mu1", "mu2"),
    pair = "mu1/mu2",
    cor_label = format_biv_mu_cor_label
  )
}

build_biv_sigma_random_structure <- function(
  sigma1_terms,
  sigma2_terms,
  data,
  allow_qgt2 = FALSE
) {
  build_biv_parameter_random_structure(
    sigma1_terms,
    sigma2_terms,
    data,
    dpars = c("sigma1", "sigma2"),
    pair = "sigma1/sigma2",
    cor_label = format_biv_sigma_cor_label,
    allow_qgt2 = allow_qgt2
  )
}

expand_biv_parameter_random_terms <- function(terms, term_dpars) {
  expanded_terms <- list()
  expanded_dpars <- character()
  for (i in seq_along(terms)) {
    term <- terms[[i]]
    coef_names <- term$coef_names
    if (length(coef_names) == 1L) {
      expanded_terms[[length(expanded_terms) + 1L]] <- term
      expanded_dpars <- c(expanded_dpars, term_dpars[[i]])
      next
    }

    for (coef_name in coef_names) {
      member <- term
      member$coef_names <- coef_name
      member$variable <- if (identical(coef_name, "(Intercept)")) {
        NA_character_
      } else {
        coef_name
      }
      member$variables <- member$variable
      member$label <- paste0(term$label, ":", coef_name)
      expanded_terms[[length(expanded_terms) + 1L]] <- member
      expanded_dpars <- c(expanded_dpars, term_dpars[[i]])
    }
  }

  list(terms = expanded_terms, dpars = expanded_dpars)
}

abort_unsupported_corpair_level <- function(entry, level) {
  if (identical(level, "phylogenetic")) {
    cli::cli_abort(c(
      "Predictor-dependent phylogenetic {.fn corpair} regression is implemented only for q=2 location-location blocks.",
      "x" = "{.code {entry$dpar}} targets a tree-coupled latent correlation.",
      "i" = "Use matching {.code mu1}/{.code mu2} {.fn phylo} terms and endpoint syntax {.code from = \"mu1\", to = \"mu2\"}.",
      "i" = "Phylogenetic location-scale and scale-scale correlation regressions are q=4 extensions."
    ))
  }
  if (identical(level, "spatial")) {
    cli::cli_abort(c(
      "Predictor-dependent spatial {.fn corpair} regression is planned but not fitted yet.",
      "x" = "{.code {entry$dpar}} targets a spatial latent correlation.",
      "i" = "The current spatial bivariate path fits only a constant q=2 {.code mu1}/{.code mu2} location covariance reported by {.fn corpairs}.",
      "i" = "A future implementation must choose a positive-definite spatial covariance contract before this formula can be optimized."
    ))
  }
  cli::cli_abort(c(
    "Only ordinary group-level {.fn corpair} regression is implemented in this slice.",
    "x" = "{.code {entry$dpar}} targets level {.val {level}}.",
    "i" = "Use {.code level = \"group\"}; structured latent correlation regressions are later slices."
  ))
}

build_biv_mu_corpair_model <- function(
  entries,
  formulas,
  re_mu,
  phylo_mu,
  data
) {
  if (length(entries) == 0L) {
    return(empty_corpair_model())
  }
  if (length(entries) > 1L) {
    labels <- vapply(entries, `[[`, character(1L), "dpar")
    cli::cli_abort(c(
      "Only one ordinary {.fn corpair} formula is implemented in this slice.",
      "x" = "Unsupported formulas: {.val {labels}}.",
      "i" = "Fit one endpoint pair first; multiple latent correlation regressions need a larger covariance parameterization."
    ))
  }

  entry <- entries[[1L]]
  target <- entry$corpair
  level <- if (is.na(target$level)) "group" else target$level
  if (identical(level, "phylogenetic")) {
    return(build_biv_phylo_corpair_model(
      entry,
      formulas[[1L]],
      phylo_mu,
      data
    ))
  }
  if (!identical(level, "group")) {
    abort_unsupported_corpair_level(entry, level)
  }
  if (is.na(target$from) || is.na(target$to)) {
    cli::cli_abort(c(
      "Fitted {.fn corpair} formulas must use endpoint-specific {.arg from} and {.arg to}.",
      "i" = "Use syntax such as {.code corpair(id, level = \"group\", block = \"p\", from = \"mu1\", to = \"mu2\") ~ x}."
    ))
  }
  if (!setequal(c(target$from, target$to), c("mu1", "mu2"))) {
    cli::cli_abort(c(
      "The first fitted ordinary {.fn corpair} route is location-location only.",
      "x" = "{.code {entry$dpar}} targets {.code {target$from}} and {.code {target$to}}.",
      "i" = "Use {.code from = \"mu1\", to = \"mu2\"}; location-scale and scale-scale correlation regressions come later."
    ))
  }
  if (is.na(target$block)) {
    cli::cli_abort(c(
      "Fitted ordinary {.fn corpair} formulas require a covariance-block label.",
      "i" = "Use the same label as the random effects, for example {.code (1 | p | id)} and {.code corpair(id, level = \"group\", block = \"p\", from = \"mu1\", to = \"mu2\") ~ x}."
    ))
  }
  if (
    re_mu$n_terms != 2L ||
      re_mu$n_cors != 1L ||
      !identical(re_mu$dpars, c("mu1", "mu2")) ||
      any(re_mu$coef_names != "(Intercept)")
  ) {
    cli::cli_abort(c(
      "Fitted ordinary {.fn corpair} requires one matching bivariate location random-intercept block.",
      "i" = "Use matching terms such as {.code mu1 = y1 ~ x + (1 | p | id)} and {.code mu2 = y2 ~ x + (1 | p | id)}."
    ))
  }
  if (!identical(unique(re_mu$group_names), target$group)) {
    cli::cli_abort(c(
      "{.fn corpair} group does not match the fitted bivariate location block.",
      "x" = "{.fn corpair} targets group {.field {target$group}}, but the fitted location block uses {.field {unique(re_mu$group_names)}}."
    ))
  }
  if (!identical(unique(re_mu$covariance_labels), target$block)) {
    cli::cli_abort(c(
      "{.fn corpair} block does not match the fitted bivariate location block.",
      "x" = "{.fn corpair} targets block {.code {target$block}}, but the fitted location block uses {.code {unique(re_mu$covariance_labels)}}."
    ))
  }

  formula <- formulas[[1L]]
  mf <- stats::model.frame(formula, data = data, na.action = stats::na.omit)
  X_full <- stats::model.matrix(stats::terms(mf), mf)
  if (nrow(X_full) != nrow(data)) {
    cli::cli_abort(
      "Internal error: {.fn corpair} model frame did not match filtered model rows."
    )
  }

  group <- factor(data[[target$group]], levels = re_mu$groups[[1L]])
  group_rows <- split(seq_len(nrow(data)), group)
  bad <- vapply(
    seq_len(ncol(X_full)),
    function(j) {
      values <- X_full[, j]
      any(vapply(
        group_rows,
        function(rows) {
          max(abs(values[rows] - values[rows[[1L]]])) >
            sqrt(.Machine$double.eps)
        },
        logical(1L)
      ))
    },
    logical(1L)
  )
  if (any(bad)) {
    cli::cli_abort(c(
      "{.fn corpair} predictors must be constant within each random-effect group.",
      "x" = "Non-constant model-matrix column{?s}: {.val {colnames(X_full)[bad]}}.",
      "i" = "Use group-level predictors, such as species ecology or site habitat summaries, for latent random-effect correlation regression."
    ))
  }

  first_rows <- vapply(group_rows, `[[`, integer(1L), 1L)
  X_group <- X_full[first_rows, , drop = FALSE]
  # Row subsetting drops the coding that predict(newdata=) needs (#1995).
  attr(X_group, "contrasts") <- attr(X_full, "contrasts")
  row.names(X_group) <- names(group_rows)

  stats::setNames(
    list(
      n_models = 1L,
      dpars = entry$dpar,
      dpar = entry$dpar,
      target_cor = 1L,
      X = X_group,
      X_tmb = X_group,
      X_list = stats::setNames(list(X_group), entry$dpar),
      terms_list = stats::setNames(list(stats::terms(mf)), entry$dpar),
      model_frame_list = stats::setNames(
        list(mf[first_rows, , drop = FALSE]),
        entry$dpar
      ),
      group = target$group,
      block = target$block,
      level = level,
      from = target$from,
      to = target$to
    ),
    c(
      "n_models",
      "dpars",
      "dpar",
      "target_cor",
      "X",
      "X_tmb",
      "X_list",
      "terms_list",
      "model_frame_list",
      "group",
      "block",
      "level",
      "from",
      "to"
    )
  )
}

build_biv_phylo_corpair_model <- function(entry, formula, phylo_mu, data) {
  target <- entry$corpair
  level <- if (is.na(target$level)) "group" else target$level
  if (!identical(level, "phylogenetic")) {
    abort_unsupported_corpair_level(entry, level)
  }
  if (is.na(target$from) || is.na(target$to)) {
    cli::cli_abort(c(
      "Fitted phylogenetic {.fn corpair} formulas must use endpoint-specific {.arg from} and {.arg to}.",
      "i" = "Use syntax such as {.code corpair(species, level = \"phylogenetic\", block = \"p\", from = \"mu1\", to = \"mu2\") ~ ecology}."
    ))
  }
  if (!setequal(c(target$from, target$to), c("mu1", "mu2"))) {
    cli::cli_abort(c(
      "The first fitted phylogenetic {.fn corpair} route is location-location only.",
      "x" = "{.code {entry$dpar}} targets {.code {target$from}} and {.code {target$to}}.",
      "i" = "Use {.code from = \"mu1\", to = \"mu2\"}; phylogenetic location-scale and scale-scale correlation regressions are q=4 extensions."
    ))
  }
  if (is.na(target$block)) {
    cli::cli_abort(c(
      "Fitted phylogenetic {.fn corpair} formulas require a covariance-block label.",
      "i" = "Use the same label as the {.fn phylo} terms, for example {.code phylo(1 | p | species, tree = tree)} and {.code corpair(species, level = \"phylogenetic\", block = \"p\", from = \"mu1\", to = \"mu2\") ~ ecology}."
    ))
  }
  if (!isTRUE(phylo_mu$has) || !identical(as.integer(phylo_mu$q), 2L)) {
    cli::cli_abort(c(
      "Fitted phylogenetic {.fn corpair} regression requires matching bivariate phylogenetic location terms.",
      "i" = "Use matching terms such as {.code mu1 = y1 ~ x + phylo(1 | p | species, tree = tree)} and {.code mu2 = y2 ~ x + phylo(1 | p | species, tree = tree)}."
    ))
  }
  if (!identical(target$group, phylo_mu$group)) {
    cli::cli_abort(c(
      "{.fn corpair} group does not match the fitted phylogenetic location block.",
      "x" = "{.fn corpair} targets group {.field {target$group}}, but the fitted phylogenetic block uses {.field {phylo_mu$group}}."
    ))
  }
  if (!identical(target$block, phylo_mu_block(phylo_mu))) {
    cli::cli_abort(c(
      "{.fn corpair} block does not match the fitted phylogenetic location block.",
      "x" = "{.fn corpair} targets block {.code {target$block}}, but the fitted phylogenetic block uses {.code {phylo_mu_block(phylo_mu)}}."
    ))
  }

  mf <- stats::model.frame(formula, data = data, na.action = stats::na.omit)
  X_full <- stats::model.matrix(stats::terms(mf), mf)
  if (nrow(X_full) != nrow(data)) {
    cli::cli_abort(
      "Internal error: {.fn corpair} model frame did not match filtered model rows."
    )
  }

  group <- factor(data[[target$group]], levels = phylo_mu$species_levels)
  group_rows <- split(seq_len(nrow(data)), group)
  bad <- vapply(
    seq_len(ncol(X_full)),
    function(j) {
      values <- X_full[, j]
      any(vapply(
        group_rows,
        function(rows) {
          max(abs(values[rows] - values[rows[[1L]]])) >
            sqrt(.Machine$double.eps)
        },
        logical(1L)
      ))
    },
    logical(1L)
  )
  if (any(bad)) {
    cli::cli_abort(c(
      "{.fn corpair} predictors must be constant within each phylogenetic species.",
      "x" = "Non-constant model-matrix column{?s}: {.val {colnames(X_full)[bad]}}.",
      "i" = "Use species-level predictors, such as ecological or life-history summaries, for phylogenetic latent correlation regression."
    ))
  }

  first_rows <- match(phylo_mu$species_levels, as.character(group))
  if (anyNA(first_rows)) {
    cli::cli_abort(
      "Internal error: failed to align {.fn corpair} rows with phylogenetic species."
    )
  }
  X_group <- X_full[first_rows, , drop = FALSE]
  # Row subsetting drops the coding that predict(newdata=) needs (#1995).
  attr(X_group, "contrasts") <- attr(X_full, "contrasts")
  row.names(X_group) <- phylo_mu$species_levels

  tip_nodes <- match(rownames(X_group), phylo_mu$node_labels)
  if (anyNA(tip_nodes)) {
    cli::cli_abort(
      "Internal error: failed to align {.fn corpair} species rows with phylogenetic tip nodes."
    )
  }
  X_tmb <- matrix(0, nrow = phylo_mu$n_re, ncol = ncol(X_group))
  dimnames(X_tmb) <- list(phylo_mu$node_labels, colnames(X_group))
  X_tmb[tip_nodes, ] <- X_group

  stats::setNames(
    list(
      n_models = 1L,
      dpars = entry$dpar,
      dpar = entry$dpar,
      target_cor = 1L,
      X = X_group,
      X_tmb = X_tmb,
      X_list = stats::setNames(list(X_group), entry$dpar),
      terms_list = stats::setNames(list(stats::terms(mf)), entry$dpar),
      model_frame_list = stats::setNames(
        list(mf[first_rows, , drop = FALSE]),
        entry$dpar
      ),
      group = target$group,
      block = target$block,
      level = level,
      from = target$from,
      to = target$to
    ),
    c(
      "n_models",
      "dpars",
      "dpar",
      "target_cor",
      "X",
      "X_tmb",
      "X_list",
      "terms_list",
      "model_frame_list",
      "group",
      "block",
      "level",
      "from",
      "to"
    )
  )
}

build_biv_parameter_random_structure <- function(
  terms1,
  terms2,
  data,
  dpars,
  pair,
  cor_label,
  allow_qgt2 = FALSE
) {
  n_terms <- stats::setNames(c(length(terms1), length(terms2)), dpars)
  if (sum(n_terms) == 0L) {
    return(empty_random_mu_structure(nrow(data)))
  }
  if (any(n_terms > 1L)) {
    cli::cli_abort(c(
      "Bivariate {.code {pair}} random effects currently allow at most one labelled random-effect term per formula.",
      "x" = "Found {n_terms[[1L]]} term{?s} in {.code {dpars[[1L]]}} and {n_terms[[2L]]} term{?s} in {.code {dpars[[2L]]}}."
    ))
  }

  terms <- list(terms1, terms2)
  present <- which(n_terms == 1L)
  terms <- lapply(present, function(i) terms[[i]][[1L]])
  term_dpars <- unname(dpars[present])
  term_types <- vapply(terms, `[[`, character(1L), "type")
  is_intercept_block <- all(term_types == "intercept")
  is_biv_mu_slope_block <- identical(unname(dpars), c("mu1", "mu2")) &&
    length(terms) == 2L &&
    all(term_types == "slope")
  is_biv_sigma_slope_block <- identical(unname(dpars), c("sigma1", "sigma2")) &&
    length(terms) == 2L &&
    all(term_types == "slope")
  is_biv_sigma_qgt2_block <- identical(unname(dpars), c("sigma1", "sigma2")) &&
    isTRUE(allow_qgt2) &&
    length(terms) == 2L &&
    all(term_types %in% c("correlated_slope", "correlated_block"))
  is_biv_mu_qgt2_block <- identical(unname(dpars), c("mu1", "mu2")) &&
    length(terms) == 2L &&
    all(term_types %in% c("correlated_slope", "correlated_block"))
  is_single_slope_block <- length(terms) == 1L &&
    all(term_types == "slope")
  if (
    !is_intercept_block &&
      !is_biv_mu_slope_block &&
      !is_biv_sigma_slope_block &&
      !is_biv_sigma_qgt2_block &&
      !is_biv_mu_qgt2_block &&
      !is_single_slope_block
  ) {
    cli::cli_abort(c(
      "Broader bivariate random-slope covariance blocks are planned but not implemented for {.code {pair}}.",
      "x" = "This phase fits matching labelled random intercepts such as {.code (1 | p | id)}, matching slope-only {.code mu1}/{.code mu2}, same-response {.code mu}/{.code sigma}, or {.code sigma1}/{.code sigma2} terms such as {.code (0 + x | p | id)}, and matching location intercept-slope blocks such as {.code (1 + x | p | id)}.",
      "i" = "All-four location-scale slope blocks require the same one-slope term, such as {.code (1 + x | p | id)}, in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}."
    ))
  }
  labels <- unname(vapply(
    terms,
    function(term) {
      if (is.null(term$covariance_label)) {
        NA_character_
      } else {
        term$covariance_label
      }
    },
    character(1L)
  ))
  if (anyNA(labels)) {
    cli::cli_abort(c(
      "Bivariate random-effect covariance blocks require covariance-block labels.",
      "i" = "Use syntax like {.code (1 | p | id)} rather than unlabelled {.code (1 | id)}."
    ))
  }
  groups_present <- vapply(terms, `[[`, character(1L), "group")
  same_parameter_cor <- FALSE
  if (length(terms) == 2L) {
    if (!identical(groups_present[[1L]], groups_present[[2L]])) {
      cli::cli_abort(c(
        "Bivariate {.code {pair}} random effects must use the same grouping variable.",
        "x" = "{.code {term_dpars[[1L]]}} uses {.field {groups_present[[1L]]}} but {.code {term_dpars[[2L]]}} uses {.field {groups_present[[2L]]}}."
      ))
    }
    if (
      (isTRUE(is_biv_mu_slope_block) ||
        isTRUE(is_biv_sigma_slope_block) ||
        isTRUE(is_biv_sigma_qgt2_block) ||
        isTRUE(is_biv_mu_qgt2_block)) &&
        !identical(terms[[1L]]$coef_names, terms[[2L]]$coef_names)
    ) {
      cli::cli_abort(c(
        "Bivariate {.code {pair}} random effects must use the same random-slope coefficient set.",
        "x" = "{.code {dpars[[1L]]}} uses coefficient {.val {terms[[1L]]$coef_names}}, but {.code {dpars[[2L]]}} uses {.val {terms[[2L]]$coef_names}}.",
        "i" = "Use matching terms such as {.code (0 + x | p | id)} in both formulas."
      ))
    }
    same_parameter_cor <- identical(labels[[1L]], labels[[2L]])
  }

  if (isTRUE(is_biv_mu_qgt2_block) || isTRUE(is_biv_sigma_qgt2_block)) {
    same_parameter_cor <- FALSE
  }
  expanded_terms <- expand_biv_parameter_random_terms(terms, term_dpars)
  terms <- expanded_terms$terms
  term_dpars <- expanded_terms$dpars
  group_name <- groups_present[[1L]]
  group <- factor(data[[group_name]])
  levels_group <- levels(group)
  if (length(levels_group) < 2L) {
    cli::cli_abort(c(
      "Random-effect grouping variable {.field {group_name}} has fewer than two levels.",
      "x" = "At least two groups are needed to estimate a bivariate group-level covariance."
    ))
  }
  drm_refuse_all_singleton_groups(
    group, group_name, "this bivariate random-effect implementation"
  )

  n_group <- length(levels_group)
  group_index <- as.integer(group)
  n_cols <- length(terms)
  term_dpar_id0 <- match(term_dpars, dpars) - 1L
  index <- matrix(NA_integer_, nrow = nrow(data), ncol = n_cols)
  value <- matrix(1, nrow = nrow(data), ncol = n_cols)
  base_labels <- unname(vapply(terms, `[[`, character(1L), "label"))
  labels_out <- paste0(term_dpars, ":", base_labels)
  groups <- rep(list(levels_group), n_cols)
  names(groups) <- labels_out

  term_id0 <- integer()
  dpar_id0 <- integer()
  re_pos0 <- integer()
  re_cor_id0 <- integer()
  re_pair_index0 <- integer()
  value_names <- character()
  for (j in seq_len(n_cols)) {
    offset <- (j - 1L) * n_group
    index[, j] <- offset + group_index
    if (!identical(terms[[j]]$coef_names, "(Intercept)")) {
      variable <- terms[[j]]$coef_names[[1L]]
      if (!is.numeric(data[[variable]])) {
        cli::cli_abort(c(
          "Bivariate random-slope variable {.field {variable}} must be numeric.",
          "x" = "Factor and multi-column bivariate random slopes are planned for a later formula-grammar pass."
        ))
      }
      value[, j] <- as.numeric(data[[variable]])
    }
    term_id0 <- c(term_id0, rep.int(j - 1L, n_group))
    dpar_id0 <- c(dpar_id0, rep.int(term_dpar_id0[[j]], n_group))
    re_pos0 <- c(re_pos0, rep.int(j - 1L, n_group))
    if (isTRUE(same_parameter_cor) && j == 2L) {
      re_cor_id0 <- c(re_cor_id0, rep.int(0L, n_group))
      re_pair_index0 <- c(re_pair_index0, seq_len(n_group) - 1L)
    } else {
      re_cor_id0 <- c(re_cor_id0, rep.int(-1L, n_group))
      re_pair_index0 <- c(re_pair_index0, rep.int(-1L, n_group))
    }
    value_names <- c(value_names, paste0(labels_out[[j]], ":", levels_group))
  }

  list(
    n_terms = n_cols,
    n_re = n_cols * n_group,
    index = index,
    index0 = index - 1L,
    value = value,
    term_id0 = term_id0,
    dpar_id0 = dpar_id0,
    re_pos0 = re_pos0,
    re_cor_id0 = re_cor_id0,
    re_pair_index0 = re_pair_index0,
    n_cors = if (isTRUE(same_parameter_cor)) 1L else 0L,
    cor_labels = if (isTRUE(same_parameter_cor)) {
      cor_label(group_name, labels[[1L]], terms[[1L]]$coef_names[[1L]])
    } else {
      character()
    },
    labels = labels_out,
    dpars = term_dpars,
    coef_names = unname(vapply(terms, `[[`, character(1L), "coef_names")),
    group_names = rep(group_name, n_cols),
    covariance_labels = unname(vapply(
      terms,
      function(term) {
        if (is.null(term$covariance_label)) {
          NA_character_
        } else {
          term$covariance_label
        }
      },
      character(1L)
    )),
    groups = groups,
    value_names = value_names
  )
}

reject_biv_cross_parameter_label_reuse <- function(
  mu1_terms,
  mu2_terms,
  sigma1_terms,
  sigma2_terms
) {
  terms <- list(
    mu1 = mu1_terms,
    mu2 = mu2_terms,
    sigma1 = sigma1_terms,
    sigma2 = sigma2_terms
  )
  if (!all(lengths(terms) == 1L)) {
    return(invisible(FALSE))
  }

  terms <- lapply(terms, function(term) term[[1L]])
  labels <- vapply(
    terms,
    function(term) {
      if (is.null(term$covariance_label)) {
        NA_character_
      } else {
        term$covariance_label
      }
    },
    character(1L)
  )
  groups <- vapply(terms, function(term) term$group, character(1L))
  if (anyNA(labels) || length(unique(labels)) != 1L) {
    return(invisible(FALSE))
  }
  if (length(unique(groups)) != 1L) {
    return(invisible(FALSE))
  }

  block_label <- labels[[1L]]
  group_name <- groups[[1L]]
  cli::cli_abort(c(
    "Unsupported bivariate covariance-block label reuse.",
    "x" = "Block {.code {block_label}} on group {.field {group_name}} was not recognized as a supported intercept-only covariance block.",
    "i" = "Supported all-four bivariate covariance uses matching {.code (1 | p | {group_name})} terms in {.code mu1}, {.code mu2}, {.code sigma1}, and {.code sigma2}.",
    "i" = "Use distinct labels such as {.code (1 | pm | {group_name})} for {.code mu1}/{.code mu2} and {.code (1 | ps | {group_name})} for {.code sigma1}/{.code sigma2} when you want two q=2 blocks."
  ))
}

build_sd_mu_structure <- function(entries, targets, re_mu, data) {
  if (length(entries) == 0L) {
    return(empty_sd_mu_structure(re_mu$n_re))
  }
  if (re_mu$n_re == 0L) {
    cli::cli_abort(
      "Internal error: {.code sd()} target was validated without a {.code mu} random effect."
    )
  }

  dpars <- vapply(entries, `[[`, character(1), "dpar")
  X_list <- vector("list", length(entries))
  terms_list <- vector("list", length(entries))
  model_frame_list <- vector("list", length(entries))
  coef_index <- vector("list", length(entries))
  row_index <- vector("list", length(entries))
  coef_names_list <- vector("list", length(entries))
  group_levels_list <- vector("list", length(entries))
  names(X_list) <- names(terms_list) <- names(model_frame_list) <- dpars
  names(coef_index) <- names(row_index) <- names(coef_names_list) <- dpars
  names(group_levels_list) <- dpars
  re_sd_row0 <- rep.int(-1L, re_mu$n_re)
  coef_offset <- 0L
  row_offset <- 0L

  for (i in seq_along(entries)) {
    entry <- entries[[i]]
    target <- targets[[i]]
    f_sd <- drm_entry_formula(entry, response = FALSE)
    mf_sd <- stats::model.frame(f_sd, data = data, na.action = stats::na.omit)
    if (nrow(mf_sd) != nrow(data)) {
      drm_abort_sd_mu_model_frame_mismatch(
        dpar = entry$dpar,
        n_data = nrow(data),
        n_sd_frame = nrow(mf_sd)
      )
    }
    group <- factor(
      data[[target$group]],
      levels = re_mu$groups[[target$target_coef]]
    )
    validate_sd_mu_group_constant(mf_sd, group, entry$dpar, target$group)

    group_first <- match(levels(group), as.character(group))
    if (anyNA(group_first)) {
      cli::cli_abort(
        "Internal error: failed to align {.code sd()} scale rows with random-effect groups."
      )
    }
    mf_group <- mf_sd[group_first, , drop = FALSE]
    X <- stats::model.matrix(stats::terms(mf_sd), mf_group)
    rownames(X) <- levels(group)
    check_sd_design_rank(X, entry$dpar, target$group)

    p <- ncol(X)
    r <- nrow(X)
    coef_index[[entry$dpar]] <- seq.int(coef_offset + 1L, length.out = p)
    row_index[[entry$dpar]] <- seq.int(row_offset + 1L, length.out = r)
    coef_offset <- coef_offset + p
    row_offset <- row_offset + r

    target_re <- which(re_mu$term_id0 == target$target_coef - 1L)
    re_sd_row0[target_re] <- row_index[[entry$dpar]][seq_along(target_re)] - 1L

    X_list[[entry$dpar]] <- X
    terms_list[[entry$dpar]] <- stats::terms(mf_sd)
    model_frame_list[[entry$dpar]] <- mf_group
    coef_names_list[[entry$dpar]] <- colnames(X)
    group_levels_list[[entry$dpar]] <- rownames(X)
  }

  X <- block_diagonal_matrices(X_list, dpars)
  target_term <- stats::setNames(
    vapply(targets, `[[`, integer(1), "target_term"),
    dpars
  )
  target_coef <- stats::setNames(
    vapply(targets, `[[`, integer(1), "target_coef"),
    dpars
  )
  group <- stats::setNames(vapply(targets, `[[`, character(1), "group"), dpars)
  target_label <- stats::setNames(
    vapply(targets, `[[`, character(1), "label"),
    dpars
  )
  target_identity <- stats::setNames(
    lapply(targets, function(target) target$identity), dpars
  )

  structure(
    list(
      n_models = length(entries),
      dpars = dpars,
      dpar = if (length(dpars) == 1L) dpars else NA_character_,
      group = group,
      target_term = target_term,
      target_coef = target_coef,
      target_label = target_label,
      target_identity = target_identity,
      X = X,
      X_list = X_list,
      coef_index = coef_index,
      row_index = row_index,
      terms = if (length(dpars) == 1L) terms_list[[1L]] else NULL,
      terms_list = terms_list,
      model_frame = if (length(dpars) == 1L) model_frame_list[[1L]] else NULL,
      model_frame_list = model_frame_list,
      coef_names = if (length(dpars) == 1L) {
        coef_names_list[[1L]]
      } else {
        colnames(X)
      },
      coef_names_list = coef_names_list,
      group_levels = if (length(dpars) == 1L) {
        group_levels_list[[1L]]
      } else {
        rownames(X)
      },
      group_levels_list = group_levels_list,
      re_sd_row0 = re_sd_row0
    ),
    class = "drm_sd_mu_structure"
  )
}

# Per-coefficient SD rows for a q3/q4 correlated block carried by the re_cov
# registry. Rows index the sd() design (X_sd_mu); -1 keeps the constant SD.
drm_attach_re_cov_sd_rows <- function(sd_mu, registry, n_active_re) {
  members <- registry$members
  n_group_max <- max(members$n_groups)
  sd_row <- matrix(-1L, nrow = n_group_max, ncol = nrow(members))
  for (dpar in sd_mu$dpars) {
    coef_axis <- sd_mu$target_coef[[dpar]]
    cols <- which(members$source_term_id0 == coef_axis - 1L)
    if (length(cols) != 1L) {
      cli::cli_abort(
        "Internal error: {.code sd()} target {.code {dpar}} did not match one correlated-block member."
      )
    }
    rows0 <- sd_mu$row_index[[dpar]] - 1L
    if (length(rows0) != members$n_groups[[cols]]) {
      cli::cli_abort(
        "Internal error: {.code sd()} rows do not align with the correlated-block groups."
      )
    }
    sd_row[seq_along(rows0), cols] <- as.integer(rows0)
  }
  sd_mu$re_sd_row0 <- rep.int(-1L, n_active_re)
  sd_mu$re_cov_sd_row0 <- sd_row
  sd_mu$re_cov_modelled_member <- colSums(sd_row >= 0L) > 0L
  sd_mu
}

build_sd_phylo_structure <- function(entries, targets, phylo_mu, data) {
  if (length(entries) == 0L) {
    n_re <- if (isTRUE(phylo_mu$has)) phylo_mu$n_re else 1L
    return(empty_sd_phylo_structure(n_re))
  }
  if (!isTRUE(phylo_mu$has)) {
    cli::cli_abort(
      "Internal error: structured SD target was validated without a structured {.code mu} random effect."
    )
  }

  dpars <- vapply(entries, `[[`, character(1), "dpar")
  target_dpar <- vapply(
    targets,
    function(target) {
      value <- target$target_dpar
      if (is.null(value) || is.na(value)) "mu" else value
    },
    character(1L)
  )
  target_endpoint <- vapply(
    seq_along(targets),
    function(i) {
      target <- targets[[i]]
      value <- target$target_endpoint
      if (is.null(value) || is.na(value)) {
        match(target_dpar[[i]], phylo_mu_dpars(phylo_mu))
      } else {
        as.integer(value)
      }
    },
    integer(1L)
  )

  X_list <- list()
  terms_list <- list()
  model_frame_list <- list()
  coef_names_list <- list()
  group_levels_list <- list()
  row_index <- list()
  coef_index <- list()
  observation_sd_row0_list <- list()
  observation_sd_row0_by_coef <- matrix(
    -1L,
    nrow = nrow(data),
    ncol = max(1L, ncol(phylo_mu$value)),
    dimnames = list(NULL, phylo_mu$coef_names)
  )
  provider_group_levels <- phylo_mu$group_levels
  if (is.null(provider_group_levels) || length(provider_group_levels) == 0L) {
    provider_group_levels <- phylo_mu$species_levels
  }
  node_sd_row0 <- rep.int(
    -1L,
    length(phylo_mu_dpars(phylo_mu)) * phylo_mu$n_re
  )
  col_offset <- 0L
  row_offset <- 0L

  for (i in seq_along(entries)) {
    entry <- entries[[i]]
    target <- targets[[i]]
    dpar <- entry$dpar
    f_sd <- drm_entry_formula(entry, response = FALSE)
    mf_sd <- stats::model.frame(f_sd, data = data, na.action = stats::na.omit)
    if (nrow(mf_sd) != nrow(data)) {
      drm_abort_sd_mu_model_frame_mismatch(
        dpar = entry$dpar,
        n_data = nrow(data),
        n_sd_frame = nrow(mf_sd)
      )
    }
    if (identical(structured_mu_type(phylo_mu), "phylo_interaction")) {
      pair_labels <- paste(
        as.character(data[[phylo_mu$group1]]),
        as.character(data[[phylo_mu$group2]]),
        sep = ":"
      )
      pair_ids <- as.character(data[[target$group]])
      pair_map <- unique(data.frame(pair_ids, pair_labels, stringsAsFactors = FALSE))
      if (anyNA(pair_ids) || anyNA(pair_labels) ||
          anyDuplicated(pair_map$pair_ids) || anyDuplicated(pair_map$pair_labels)) {
        cli::cli_abort(c(
          "A phylogenetic-interaction SD target must identify observed species pairs one-to-one.",
          "x" = "The target column {.field {target$group}} must map each value to exactly one pair and each pair to exactly one target value.",
          "i" = "Create a pair identifier from the two partner columns and use {.code sd(pair_id, level = \"phylogenetic_interaction\")} with predictors constant within each pair."
        ))
      }
      sd_group_values <- pair_labels
    } else {
      sd_group_values <- as.character(data[[target$group]])
    }
    observed_group_levels <- unique(drm_id_labels(sd_group_values))
    sd_group_levels <- provider_group_levels[
      provider_group_levels %in% observed_group_levels
    ]
    group <- factor(sd_group_values, levels = sd_group_levels)
    validate_sd_mu_group_constant(mf_sd, group, entry$dpar, target$group)

    group_first <- match(levels(group), as.character(group))
    if (anyNA(group_first)) {
      cli::cli_abort(
      "Internal error: failed to align structured random-effect SD rows with group levels."
      )
    }
    mf_group <- mf_sd[group_first, , drop = FALSE]
    X_i <- stats::model.matrix(stats::terms(mf_sd), mf_group)
    rownames(X_i) <- levels(group)
    check_sd_design_rank(X_i, dpar, target$group)

    observation_sd_row0 <- match(
      sd_group_values,
      rownames(X_i)
    ) -
      1L
    if (anyNA(observation_sd_row0)) {
      cli::cli_abort(
      "Internal error: failed to align observations with structured random-effect SD rows."
      )
    }

    coefficient_index <- as.integer(target$target_coef)
    if (length(coefficient_index) != 1L || is.na(coefficient_index) ||
        coefficient_index < 1L || coefficient_index > ncol(phylo_mu$value)) {
      cli::cli_abort(
        "Internal error: structured SD target coefficient index is outside the fitted random-effect fields."
      )
    }
    observation_sd_row0_by_coef[, coefficient_index] <-
      row_offset + observation_sd_row0

    tip_nodes <- match(rownames(X_i), phylo_mu$node_labels)
    if (anyNA(tip_nodes)) {
      cli::cli_abort(
      "Internal error: failed to align structured random-effect SD rows with provider nodes."
      )
    }
    endpoint_offset <- (target_endpoint[[i]] - 1L) * phylo_mu$n_re
    node_sd_row0[endpoint_offset + tip_nodes] <-
      row_offset + seq_len(nrow(X_i)) - 1L

    X_list[[dpar]] <- X_i
    terms_list[[dpar]] <- stats::terms(mf_sd)
    model_frame_list[[dpar]] <- mf_group
    coef_names_list[[dpar]] <- colnames(X_i)
    group_levels_list[[dpar]] <- rownames(X_i)
    row_index[[dpar]] <- row_offset + seq_len(nrow(X_i))
    coef_index[[dpar]] <- col_offset + seq_len(ncol(X_i))
    observation_sd_row0_list[[dpar]] <- unname(as.integer(observation_sd_row0))
    row_offset <- row_offset + nrow(X_i)
    col_offset <- col_offset + ncol(X_i)
  }

  X <- if (length(X_list) == 1L) {
    X_list[[1L]]
  } else {
    block_diagonal_matrices(X_list, names = names(X_list))
  }

  structure(
    list(
      n_models = length(entries),
      dpars = dpars,
      dpar = if (length(dpars) == 1L) dpars else NA_character_,
      group = stats::setNames(
        vapply(targets, `[[`, character(1), "group"),
        dpars
      ),
      target_dpar = stats::setNames(target_dpar, dpars),
      target_endpoint = stats::setNames(target_endpoint, dpars),
      target_label = stats::setNames(
        vapply(targets, `[[`, character(1), "label"),
        dpars
      ),
      X = X,
      X_list = X_list,
      coef_index = coef_index,
      row_index = row_index,
      terms = if (length(entries) == 1L) terms_list[[1L]] else NULL,
      terms_list = terms_list,
      model_frame = if (length(entries) == 1L) {
        model_frame_list[[1L]]
      } else {
        NULL
      },
      model_frame_list = model_frame_list,
      coef_names = if (length(entries) == 1L) {
        coef_names_list[[1L]]
      } else {
        colnames(X)
      },
      coef_names_list = coef_names_list,
      group_levels = if (length(entries) == 1L) {
        group_levels_list[[1L]]
      } else {
        rownames(X)
      },
      group_levels_list = group_levels_list,
      observation_sd_row0 = if (length(entries) == 1L) {
        observation_sd_row0_list[[1L]]
      } else {
        unlist(observation_sd_row0_list, use.names = FALSE)
      },
      observation_sd_row0_list = observation_sd_row0_list,
      observation_sd_row0_by_coef = observation_sd_row0_by_coef,
      node_sd_row0 = unname(as.integer(node_sd_row0))
    ),
    class = "drm_sd_phylo_structure"
  )
}

block_diagonal_matrices <- function(mats, names = names(mats)) {
  n_row <- sum(vapply(mats, nrow, integer(1)))
  n_col <- sum(vapply(mats, ncol, integer(1)))
  out <- matrix(0, nrow = n_row, ncol = n_col)
  row_names <- character(n_row)
  col_names <- character(n_col)
  row_offset <- 0L
  col_offset <- 0L
  for (i in seq_along(mats)) {
    mat <- mats[[i]]
    rows <- seq.int(row_offset + 1L, length.out = nrow(mat))
    cols <- seq.int(col_offset + 1L, length.out = ncol(mat))
    out[rows, cols] <- mat
    row_names[rows] <- paste0(names[[i]], ":", rownames(mat))
    col_names[cols] <- paste0(names[[i]], ":", colnames(mat))
    row_offset <- row_offset + nrow(mat)
    col_offset <- col_offset + ncol(mat)
  }
  dimnames(out) <- list(row_names, col_names)
  out
}

check_sd_design_rank <- function(X, dpar, group_name) {
  p <- ncol(X)
  n_groups <- nrow(X)
  if (p == 0L) {
    return(invisible(X))
  }
  if (n_groups < p) {
    cli::cli_abort(c(
      "The group-level SD design for {.code {dpar}} has more columns than groups.",
      "x" = "{.field {group_name}} has {n_groups} group(s) but the SD design has {p} column(s): {.field {colnames(X)}}.",
      "i" = "Drop SD predictors or use more groups so the SD regression has at least as many groups as coefficients."
    ))
  }
  decomposition <- qr(X)
  if (decomposition$rank < p) {
    aliased <- colnames(X)[decomposition$pivot[
      seq.int(decomposition$rank + 1L, p)
    ]]
    cli::cli_abort(c(
      "The group-level SD design for {.code {dpar}} is rank deficient.",
      "x" = "Aliased column(s) across the {n_groups} {.field {group_name}} group(s): {.field {aliased}}.",
      "i" = "Remove collinear or constant-duplicate group-level predictors from the SD formula."
    ))
  }
  invisible(X)
}

validate_sd_mu_group_constant <- function(
  model_frame,
  group,
  dpar,
  group_name
) {
  if (ncol(model_frame) == 0L) {
    return(invisible(model_frame))
  }
  for (variable in names(model_frame)) {
    values <- model_frame[[variable]]
    variable_ok <- vapply(
      split(values, group),
      function(x) {
        length(unique(x)) <= 1L
      },
      logical(1)
    )
    if (!all(variable_ok)) {
      bad_group <- names(variable_ok)[which(!variable_ok)[[1L]]]
      cli::cli_abort(c(
        "{.code {dpar}} formulas are group-level random-effect scale models.",
        "x" = "Predictor {.field {variable}} varies within {.field {group_name}} level {.val {bad_group}}.",
        "i" = "Use predictors that are constant within {.field {group_name}}, or use {.code sigma ~ {variable}} for observation-level residual scale."
      ))
    }
  }
  invisible(model_frame)
}

expand_random_mu_terms <- function(terms) {
  labels <- unlist(
    lapply(terms, function(term) {
      if (length(term$coef_names) == 1L) {
        return(term$label)
      }
      paste0(term$label, ":", term$coef_names)
    }),
    use.names = FALSE
  )
  list(labels = labels)
}

validate_random_mu_term_overlap <- function(terms) {
  keys <- unlist(
    lapply(terms, function(term) {
      coef_names <- term$coef_names
      paste(term$group, coef_names, sep = "::")
    }),
    use.names = FALSE
  )
  if (anyDuplicated(keys)) {
    cli::cli_abort(c(
      "Overlapping random-effect terms are not supported.",
      "x" = "Use either a correlated block such as {.code (1 + x | id)} or separate independent terms such as {.code (1 | id) + (0 + x | id)}, not both for the same group and coefficient."
    ))
  }
  invisible(terms)
}

extract_meta_known_v <- function(rhs) {
  terms <- flatten_plus_terms(rhs)
  is_meta <- vapply(terms, is_meta_known_v_call, logical(1))
  if (sum(is_meta) > 1L) {
    cli::cli_abort("Only one known sampling covariance term is supported.")
  }
  if (!any(is_meta)) {
    return(list(rhs = rhs, V = NULL))
  }

  meta_call <- terms[[which(is_meta)]]
  clean_terms <- terms[!is_meta]
  list(
    rhs = rebuild_plus_terms(clean_terms),
    V = extract_meta_known_v_arg(meta_call)
  )
}

flatten_plus_terms <- function(expr) {
  expr <- strip_parens(expr)
  if (is.call(expr) && identical(expr[[1L]], as.name("+"))) {
    c(flatten_plus_terms(expr[[2L]]), flatten_plus_terms(expr[[3L]]))
  } else {
    list(expr)
  }
}

rebuild_plus_terms <- function(terms) {
  if (length(terms) == 0L) {
    return(quote(1))
  }
  Reduce(function(left, right) call("+", left, right), terms)
}

is_meta_known_v_call <- function(expr) {
  expr <- strip_parens(expr)
  is.call(expr) && drm_call_name(expr) %in% c("meta_known_V", "meta_V")
}

extract_meta_known_v_arg <- function(expr) {
  fn_name <- drm_call_name(expr)
  args <- as.list(expr)[-1L]
  arg_names <- names(args)
  if (is.null(arg_names)) {
    arg_names <- rep("", length(args))
  }
  arg_names[is.na(arg_names)] <- ""

  if (identical(fn_name, "meta_V")) {
    if ("scale" %in% arg_names && "V" %in% arg_names && !"w" %in% arg_names) {
      cli::cli_abort(c(
        "{.arg scale} is not used for additive known sampling covariance.",
        "x" = "Use {.code meta_V(V = V)} without {.arg scale}; that is the exact additive known-`V` route.",
        "i" = "{.code meta_V(w = w, scale = \"proportional\")} remains reserved until a proportional sampling-variance likelihood is implemented."
      ))
    }
    if (any(arg_names %in% c("w", "scale"))) {
      cli::cli_abort(c(
        "{.fn meta_V} proportional sampling-variance arguments are reserved, not implemented.",
        "x" = "Use {.code meta_V(V = V)} without {.arg w} or {.arg scale} for additive known sampling covariance.",
        "i" = "{.code meta_V(w = w, scale = \"proportional\")} needs its own likelihood, diagnostics, and tests; it is not a wrapper around {.arg weights}."
      ))
    }
    valid <- length(args) == 1L && identical(arg_names[[1L]], "V")
  } else {
    valid <- length(args) == 1L && arg_names[[1L]] %in% c("", "V")
  }
  if (!valid) {
    cli::cli_abort(
      "{.fn {fn_name}} requires exactly one argument named {.arg V}."
    )
  }

  args[[1L]]
}

formula_contains_call <- function(expr, name) {
  expr <- strip_parens(expr)
  if (!is.call(expr)) {
    return(FALSE)
  }
  identical(drm_call_name(expr), name) ||
    any(vapply(
      as.list(expr)[-1L],
      function(part) formula_contains_call(part, name),
      logical(1)
    ))
}

strip_parens <- function(expr) {
  while (is.call(expr) && identical(expr[[1L]], as.name("("))) {
    expr <- expr[[2L]]
  }
  expr
}

drm_call_name <- function(expr) {
  expr <- strip_parens(expr)
  if (!is.call(expr)) {
    return(NA_character_)
  }
  fun <- expr[[1L]]
  if (is.symbol(fun)) {
    return(as.character(fun))
  }
  if (
    is.call(fun) &&
      drm_call_name(fun) %in% c("::", ":::") &&
      length(fun) >= 3L &&
      is.symbol(fun[[3L]])
  ) {
    return(as.character(fun[[3L]]))
  }
  NA_character_
}

evaluate_known_v <- function(expr, data, env) {
  if (is.null(expr)) {
    return(new_known_v(rep(0, nrow(data)), type = "none"))
  }
  value <- eval(expr, envir = data, enclos = env)
  if (is.matrix(value)) {
    if (nrow(value) != nrow(data) || ncol(value) != nrow(data)) {
      cli::cli_abort(c(
        "{.fn meta_V} requires a known sampling covariance matrix with one row and one column per observation.",
        "x" = "{.arg V} is {nrow(value)} by {ncol(value)}, but {.arg data} has {nrow(data)} row{?s}."
      ))
    }
    if (!is.numeric(value)) {
      cli::cli_abort("{.arg V} matrix must be numeric.")
    }
    if (is_diagonal_known_v(value)) {
      return(new_known_v(diag(value), type = "diagonal"))
    }
    return(new_known_v(value, type = "matrix"))
  }
  if (!is.numeric(value)) {
    cli::cli_abort(c(
      "{.fn meta_V} requires {.arg V} to evaluate to a numeric vector of known sampling variances.",
      "i" = "Pass one known sampling variance per row, for example {.code meta_V(V = vi)} with {.code length(vi) == nrow(data)}."
    ))
  }
  if (length(value) != nrow(data)) {
    cli::cli_abort(c(
      "{.fn meta_V} requires one known sampling variance per row of {.arg data}.",
      "x" = "{.arg V} has length {length(value)}, but {.arg data} has {nrow(data)} row{?s}."
    ))
  }
  new_known_v(as.numeric(value), type = "diagonal")
}

evaluate_biv_known_v <- function(expr, data, env) {
  n <- nrow(data)
  if (is.null(expr)) {
    return(new_known_v(rep(0, 2L * n), type = "none"))
  }
  value <- eval(expr, envir = data, enclos = env)
  if (!is.matrix(value) || nrow(value) != 2L * n || ncol(value) != 2L * n) {
    cli::cli_abort(c(
      "{.arg V} for bivariate {.fn meta_V} must evaluate to a {.code 2n} by {.code 2n} matrix.",
      "i" = "Use row-paired stacking: {.code y1[1], y2[1], y1[2], y2[2], ...}.",
      "i" = "For common bivariate meta-analysis, build this matrix with {.fn meta_vcov_bivariate}."
    ))
  }
  if (!is.numeric(value)) {
    cli::cli_abort("{.arg V} matrix must be numeric.")
  }
  new_known_v(value, type = "matrix")
}

known_v_complete <- function(V_known) {
  if (identical(V_known$type, "matrix")) {
    rep(TRUE, nrow(V_known$V))
  } else {
    is.finite(V_known$diag) & !is.na(V_known$diag)
  }
}

# Rows a model frame kept from the data it was built on. `na.omit` records the
# dropped positions in `na.action`; `na.pass` keeps every row, including ones
# whose transformed predictors are NaN.
drm_model_frame_kept_rows <- function(model_frame, n) {
  if (is.null(model_frame)) {
    return(seq_len(n))
  }
  dropped <- attr(model_frame, "na.action")
  if (is.null(dropped) || length(dropped) == 0L) {
    if (nrow(model_frame) != n) {
      cli::cli_abort(
        "Internal error: a model frame has {nrow(model_frame)} rows but the modelled data has {n}."
      )
    }
    return(seq_len(n))
  }
  dropped <- as.integer(dropped)
  if (any(dropped < 1L | dropped > n)) {
    cli::cli_abort(
      "Internal error: model-frame row omission is outside the modelled data."
    )
  }
  seq_len(n)[-dropped]
}

drm_collect_model_frames <- function(frames) {
  if (is.null(names(frames)) || any(!nzchar(names(frames)))) {
    cli::cli_abort("Internal error: distributional model frames must be named.")
  }
  out <- list()
  for (nm in names(frames)) {
    item <- frames[[nm]]
    if (is.null(item)) {
      next
    }
    if (is.data.frame(item)) {
      out[[nm]] <- item
      next
    }
    if (!is.list(item)) {
      cli::cli_abort("Internal error: model frame {.val {nm}} is not a data frame.")
    }
    for (i in seq_along(item)) {
      if (is.null(item[[i]]) || !is.data.frame(item[[i]])) {
        next
      }
      label <- names(item)[i]
      if (is.null(label) || !nzchar(label)) {
        label <- as.character(i)
      }
      out[[paste0(nm, "[", label, "]")]] <- item[[i]]
    }
  }
  out
}

drm_abort_sd_mu_model_frame_mismatch <- function(dpar, n_data, n_sd_frame) {
  cli::cli_abort(
    c(
      "{.code sd()} formulas kept different rows than the location-scale model.",
      "x" = "The modelled data has {n_data} rows but the {.code sd()} formula for {.code {dpar}} kept {n_sd_frame} rows.",
      "i" = "A transformed predictor such as {.code log(x)} or {.code sqrt(x)} was non-finite on some rows of one formula only.",
      "i" = "Drop those rows before fitting, or use a transformation that is finite for every modelled row."
    ),
    class = "drmTMB_model_frame_rows"
  )
}

# `complete.cases()` only sees columns named in the formula. `log(x)` or
# `sqrt(x)` can still drop rows inside `model.frame(..., na.action = na.omit)`.
# Those rows have to leave the weights, known sampling covariance, and the
# data used for random effects, or the likelihood uses the first `nobs`
# weights. Formulas that do not keep the same rows abort instead of fitting.
drm_sync_model_frame_rows <- function(
  frames,
  data_model,
  weights_model,
  keep,
  family_label
) {
  frames <- drm_collect_model_frames(frames)
  if (length(frames) == 0L) {
    cli::cli_abort(
      "Internal error: {.val {family_label}} has no model frames to align."
    )
  }
  n <- nrow(data_model)
  rows <- lapply(frames, drm_model_frame_kept_rows, n = n)
  ref <- as.integer(rows[[1L]])
  mismatch <- names(rows)[vapply(rows, function(r) {
    !identical(as.integer(r), ref)
  }, logical(1L))]
  if (length(mismatch) > 0L) {
    counts <- vapply(rows, length, integer(1L))
    detail <- paste(
      sprintf("%s kept %d rows", names(counts), counts),
      collapse = "; "
    )
    cli::cli_abort(
      c(
        "{.val {family_label}} formulas kept different rows.",
        "x" = "Row counts: {detail}.",
        "i" = "A transformed predictor such as {.code log(x)} or {.code sqrt(x)} was non-finite on some rows of one formula only.",
        "i" = "Drop those rows before fitting, or use a transformation that is finite for every modelled row."
      ),
      class = "drmTMB_model_frame_rows"
    )
  }
  if (length(ref) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying model missingness rules."
    )
  }
  changed <- !identical(ref, seq_len(n))
  if (!changed) {
    return(list(
      data_model = data_model,
      weights_model = weights_model,
      keep = keep,
      rows = ref,
      changed = FALSE
    ))
  }
  idx <- which(keep)
  if (length(idx) != n) {
    cli::cli_abort(
      "Internal error: the complete-case index does not match the modelled data."
    )
  }
  new_keep <- rep(FALSE, length(keep))
  new_keep[idx[ref]] <- TRUE
  list(
    data_model = data_model[ref, , drop = FALSE],
    weights_model = weights_model[ref],
    keep = new_keep,
    rows = ref,
    changed = TRUE
  )
}

drm_apply_model_frame_rows <- function(
  frames,
  data_model,
  weights_model,
  keep,
  family_label,
  V_known = NULL,
  biv = FALSE
) {
  aligned <- drm_sync_model_frame_rows(
    frames = frames,
    data_model = data_model,
    weights_model = weights_model,
    keep = keep,
    family_label = family_label
  )
  aligned$V_known <- V_known
  if (!isTRUE(aligned$changed) || is.null(V_known)) {
    return(aligned)
  }
  if (isTRUE(biv)) {
    logical_rows <- rep(FALSE, nrow(data_model))
    logical_rows[aligned$rows] <- TRUE
    aligned$V_known <- subset_biv_known_v(
      V_known,
      logical_rows,
      validate = FALSE
    )
  } else {
    aligned$V_known <- subset_known_v(
      V_known,
      aligned$rows,
      validate = FALSE
    )
  }
  aligned
}

subset_biv_known_v <- function(V_known, keep, validate = TRUE) {
  if (!identical(V_known$type, "matrix")) {
    return(new_known_v(rep(0, 2L * sum(keep)), type = V_known$type))
  }
  pair_keep <- as.vector(rbind(keep, keep))
  out <- V_known$V[pair_keep, pair_keep, drop = FALSE]
  if (isTRUE(validate)) {
    validate_known_v_matrix(out)
  }
  new_known_v(out, type = "matrix")
}

subset_known_v <- function(V_known, keep, validate = TRUE) {
  if (identical(V_known$type, "matrix")) {
    out <- V_known$V[keep, keep, drop = FALSE]
    if (isTRUE(validate)) {
      validate_known_v_matrix(out)
    }
    return(new_known_v(out, type = "matrix"))
  }
  out <- V_known$diag[keep]
  if (isTRUE(validate)) {
    validate_known_v_diag(out)
  }
  new_known_v(out, type = V_known$type)
}

# `weights = NULL` is the formal default and means no weights, so the Julia
# bridge must not treat a supplied NULL as a weights request (#1450).
drm_julia_weights_absent <- function(is_missing, weights_expr, data, env) {
  if (isTRUE(is_missing)) {
    return(TRUE)
  }
  value <- tryCatch(
    eval(weights_expr, envir = data, enclos = env),
    error = function(e) 1
  )
  is.null(value)
}

drm_julia_sd_prior_weights <- function(weights_expr, data, env) {
  value <- evaluate_likelihood_weights_arg(weights_expr, data, env)
  if (is.null(value) || any(!is.finite(value) | value != 1))
    cli::cli_abort("SD priors through Julia require finite unit weights for every row.")
  value
}

evaluate_likelihood_weights_arg <- function(weights_expr, data, env) {
  if (is.null(weights_expr)) {
    return(NULL)
  }
  value <- eval(weights_expr, envir = data, enclos = env)
  if (is.null(value)) {
    return(NULL)
  }
  if (!is.numeric(value) || is.matrix(value) || is.array(value)) {
    cli::cli_abort(c(
      "{.arg weights} must be a numeric vector.",
      "i" = "{.arg weights} are row log-likelihood multipliers, not known sampling variances or covariance matrices."
    ))
  }
  if (length(value) != nrow(data)) {
    cli::cli_abort(c(
      "{.arg weights} must have one value per row of {.arg data}.",
      "x" = "Received {length(value)} weight{?s} for {nrow(data)} data row{?s}."
    ))
  }
  as.numeric(value)
}

subset_likelihood_weights <- function(weights, keep, n_data, n_model) {
  if (is.null(weights)) {
    return(rep(1, n_model))
  }
  if (length(weights) != n_data) {
    cli::cli_abort(
      "Internal error: {.arg weights} length changed before row filtering."
    )
  }
  out <- weights[keep]
  bad <- !is.finite(out) | is.na(out)
  if (any(bad)) {
    cli::cli_abort(c(
      "{.arg weights} must be finite and non-missing for all modelled rows.",
      "x" = "After model-row filtering, {sum(bad)} weight value{?s} {?is/are} missing or non-finite."
    ))
  }
  if (any(out < 0)) {
    cli::cli_abort(c(
      "{.arg weights} must be non-negative.",
      "x" = "After model-row filtering, {sum(out < 0)} weight value{?s} are negative."
    ))
  }
  if (!any(out > 0)) {
    cli::cli_abort(c(
      "{.arg weights} must include at least one positive modelled row.",
      "x" = "All modelled rows have weight zero."
    ))
  }
  out
}

drm_model_offset <- function(model_frame, dpar) {
  out <- stats::model.offset(model_frame)
  n <- nrow(model_frame)
  if (is.null(out)) {
    return(rep(0, n))
  }
  out <- as.numeric(out)
  if (length(out) != n || any(!is.finite(out))) {
    cli::cli_abort(c(
      "Offset terms must evaluate to one finite value per modelled row.",
      "x" = "The {.code {dpar}} formula contains a non-finite offset.",
      "i" = "An offset is read on the family's own link scale: {.code offset(log(exposure))} for log-link exposure models, a known additive shift for identity-link families, and a known log-odds shift for logit-link families.",
      "i" = "The usual cause is a non-positive or missing value inside {.code log()}."
    ))
  }
  out
}

check_weights_known_covariance <- function(spec) {
  if (!identical(spec$V_known_type, "matrix")) {
    return(invisible(spec))
  }
  if (is.null(spec$weights) || all(spec$weights == 1)) {
    return(invisible(spec))
  }
  cli::cli_abort(c(
    "{.arg weights} cannot currently be combined with a full known sampling covariance matrix.",
    "x" = "Full known covariance uses one joint multivariate likelihood block, not independent row contributions.",
    "i" = "Use {.code meta_V(V = V)} without {.arg weights}, or use diagonal known variances when row likelihood weighting is scientifically intended."
  ))
}

new_known_v <- function(value, type) {
  if (identical(type, "matrix")) {
    diag_value <- diag(value)
  } else {
    diag_value <- as.numeric(value)
  }
  structure(
    list(
      V = value,
      diag = diag_value,
      type = type
    ),
    class = "drm_known_v"
  )
}

validate_known_v_diag <- function(value) {
  if (any(!is.finite(value) | is.na(value))) {
    cli::cli_abort("{.arg V} must contain finite known sampling variances.")
  }
  if (any(value < 0)) {
    cli::cli_abort(
      "{.arg V} must contain non-negative known sampling variances."
    )
  }
  invisible(value)
}

warn_zero_known_v <- function(V_known, observed) {
  if (identical(V_known$type, "none")) {
    return(invisible(NULL))
  }
  n_zero <- sum(V_known$diag[observed] == 0)
  if (n_zero > 0L) {
    cli::cli_warn(c(
      "{.fn meta_V}: {n_zero} known sampling variance{?s} {?is/are} zero.",
      "i" = "An observation with zero known sampling variance is fitted as having no sampling error; check that this is intended."
    ), class = "drmTMB_meta_v_zero_sampling_variance_warning")
  }
  invisible(NULL)
}

validate_known_v_matrix <- function(value) {
  if (any(!is.finite(value) | is.na(value))) {
    cli::cli_abort("{.arg V} matrix must contain only finite values.")
  }
  # Scale-relative symmetry and PSD tolerances (issue #710.1): an absolute
  # threshold either spuriously rejects a valid large-scale V or admits a
  # genuinely indefinite small-scale V (e.g. standardized-effect variances near
  # 1e-6 with a negative eigenvalue of magnitude just below sqrt(eps)). Comparing
  # against the matrix magnitude gives a scale-invariant verdict before Omega
  # reaches the dense MVNORM Cholesky.
  tol <- sqrt(.Machine$double.eps)
  value_scale <- max(abs(value))
  # Scale the symmetry tolerance to the matrix magnitude, but never below the
  # absolute floor so an all-zero (or tiny) matrix still admits exact symmetry.
  sym_tol <- max(tol * value_scale, tol)
  if (max(abs(value - t(value))) > sym_tol) {
    cli::cli_abort("{.arg V} matrix must be symmetric.")
  }
  validate_known_v_diag(diag(value))
  ev <- eigen(
    (value + t(value)) / 2,
    symmetric = TRUE,
    only.values = TRUE
  )$values
  ev_scale <- max(abs(ev))
  # Reject a negative eigenvalue that is large relative to the spectral scale. A
  # pure relative bound (tol * max|ev|) catches small-scale indefiniteness
  # (variances near 1e-6 with a genuine negative eigenvalue) that an absolute
  # -sqrt(eps) bound admits, while still absorbing float rounding of a true zero
  # eigenvalue (rounding is O(max|ev| * eps) << tol * max|ev|). An all-zero matrix
  # has ev_scale == 0, giving neg_tol == 0 and min(ev) == 0, which passes.
  neg_tol <- tol * ev_scale
  if (min(ev) < -neg_tol) {
    cli::cli_abort("{.arg V} matrix must be positive semidefinite.")
  }
  invisible(value)
}

is_diagonal_known_v <- function(value) {
  off_diag <- value
  diag(off_diag) <- 0
  if (anyNA(off_diag)) {
    return(FALSE)
  }
  !any(abs(off_diag) > sqrt(.Machine$double.eps))
}

prepare_zero_one_beta_response <- function(y, response) {
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying zero-one beta model missingness rules."
    )
  }
  if (!is.null(dim(y))) {
    cli::cli_abort(c(
      "{.fn zero_one_beta} requires a single continuous bounded response.",
      "x" = "Denominator syntax such as {.code cbind(successes, failures)} belongs to {.fn beta_binomial}."
    ))
  }
  if (!is.numeric(y) && !is.integer(y)) {
    cli::cli_abort(c(
      "Zero-one beta response values must be numeric.",
      "x" = "Response {.val {response}} has class {.val {class(y)}}."
    ))
  }
  if (!all(is.finite(y)) || any(y < 0) || any(y > 1)) {
    cli::cli_abort(c(
      "Zero-one beta models require response values in the closed interval [0, 1].",
      "x" = "The response {.val {response}} contains out-of-range or non-finite values after missing-row filtering."
    ))
  }
  if (!any(y > 0 & y < 1)) {
    cli::cli_abort(c(
      "Zero-one beta models require at least one interior response value.",
      "x" = "The response {.val {response}} contains only exact boundary values after missing-row filtering.",
      "i" = "Interior beta parameters {.code mu} and {.code sigma} need data with {.code 0 < y < 1}."
    ))
  }
  as.numeric(y)
}

prepare_betabinomial_response <- function(y, response) {
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying beta-binomial model missingness rules."
    )
  }
  if (is.null(dim(y)) || ncol(y) != 2L) {
    cli::cli_abort(c(
      "{.fn beta_binomial} requires a two-column count response.",
      "i" = "Use {.code cbind(successes, failures)} on the left-hand side."
    ))
  }
  if (!is.numeric(y) && !is.integer(y)) {
    cli::cli_abort("Beta-binomial response counts must be numeric or integer.")
  }
  tolerance <- sqrt(.Machine$double.eps)
  if (!all(is.finite(y)) || any(y < 0) || any(abs(y - round(y)) > tolerance)) {
    cli::cli_abort(c(
      "Beta-binomial response counts must be finite non-negative integers.",
      "x" = "Response {.val {response}} contains negative, non-integer, or non-finite counts."
    ))
  }
  y_int <- round(y)
  trials <- rowSums(y_int)
  if (any(trials <= 0)) {
    cli::cli_abort(c(
      "Beta-binomial trials must be positive for every modelled row.",
      "x" = "Response {.val {response}} contains at least one row with zero total trials."
    ))
  }
  response_names <- colnames(y_int)
  if (is.null(response_names) || any(!nzchar(response_names))) {
    response_names <- c("successes", "failures")
  }
  list(
    successes = as.numeric(y_int[, 1L]),
    failures = as.numeric(y_int[, 2L]),
    trials = as.numeric(trials),
    success_name = response_names[[1L]],
    failure_name = response_names[[2L]]
  )
}

drm_reject_factor_response <- function(y, response, family) {
  if (is.factor(y)) {
    cli::cli_abort(
      c(
        "{family} response values must be numeric, not a factor.",
        "x" = "Response {.val {response}} has class {.val {class(y)}}.",
        "i" = "Level codes are not the measurements. Convert the column to numeric values yourself so the recorded numbers, not the level indices, are fitted."
      ),
      class = "drmTMB_factor_response"
    )
  }
  invisible(y)
}

prepare_binomial_response <- function(y, response, has_weights = FALSE) {
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain after applying binomial model missingness rules."
    )
  }
  if (!is.null(dim(y))) {
    if (ncol(y) != 2L) {
      cli::cli_abort(c(
        "Binomial count responses require exactly two columns.",
        "i" = "Use {.code cbind(successes, failures)} on the left-hand side."
      ))
    }
    if (!is.numeric(y) && !is.integer(y)) {
      cli::cli_abort("Binomial response counts must be numeric or integer.")
    }
    tolerance <- sqrt(.Machine$double.eps)
    if (
      !all(is.finite(y)) ||
        any(y < 0) ||
        any(abs(y - round(y)) > tolerance)
    ) {
      cli::cli_abort(c(
        "Binomial response counts must be finite non-negative integers.",
        "x" = "Response {.val {response}} contains negative, non-integer, or non-finite counts."
      ))
    }
    y_int <- round(y)
    trials <- rowSums(y_int)
    if (any(trials <= 0)) {
      cli::cli_abort(c(
        "Binomial trials must be positive for every modelled row.",
        "x" = "Response {.val {response}} contains at least one row with zero total trials."
      ))
    }
    response_names <- colnames(y_int)
    if (is.null(response_names) || any(!nzchar(response_names))) {
      response_names <- c("successes", "failures")
    }
    return(list(
      successes = as.numeric(y_int[, 1L]),
      failures = as.numeric(y_int[, 2L]),
      trials = as.numeric(trials),
      success_name = response_names[[1L]],
      failure_name = response_names[[2L]],
      encoding = "cbind(successes, failures)"
    ))
  }

  if (is.factor(y)) {
    cli::cli_abort(c(
      "Binomial response values must be explicit 0/1 data, not a factor.",
      "x" = "Response {.val {response}} has class {.val {class(y)}}.",
      "i" = "Convert the event indicator yourself so the event level is unambiguous."
    ))
  }
  if (!is.numeric(y) && !is.integer(y) && !is.logical(y)) {
    cli::cli_abort(c(
      "Binomial response values must be logical or numeric 0/1 values.",
      "x" = "Response {.val {response}} has class {.val {class(y)}}."
    ))
  }
  y_num <- as.numeric(y)
  tolerance <- sqrt(.Machine$double.eps)
  if (!all(is.finite(y_num))) {
    cli::cli_abort(c(
      "Binomial response values must be finite.",
      "x" = "Response {.val {response}} contains non-finite values after missing-row filtering."
    ))
  }
  is_zero_one <- abs(y_num - 0) <= tolerance | abs(y_num - 1) <= tolerance
  if (!all(is_zero_one)) {
    if (isTRUE(has_weights) && all(y_num >= 0 & y_num <= 1)) {
      cli::cli_abort(c(
        "Proportion responses with {.arg weights} are not denominator syntax in {.pkg drmTMB}.",
        "x" = "The response {.val {response}} contains values between 0 and 1 that are not explicit 0/1 events.",
        "i" = "Use {.code cbind(successes, failures)} for binomial trial denominators; {.arg weights} remain row log-likelihood multipliers."
      ))
    }
    cli::cli_abort(c(
      "Single-column binomial responses must be 0/1 event indicators.",
      "x" = "Response {.val {response}} contains values other than 0 or 1.",
      "i" = "Use {.code cbind(successes, failures)} when each row summarizes multiple trials."
    ))
  }
  successes <- round(y_num)
  list(
    successes = successes,
    failures = 1 - successes,
    trials = rep(1, length(successes)),
    success_name = response,
    failure_name = paste0("1 - ", response),
    encoding = "0/1"
  )
}

prepare_ordinal_response <- function(y, response) {
  if (is.ordered(y)) {
    y_int <- as.integer(y)
    levels <- levels(y)
    if (anyNA(y_int)) {
      cli::cli_abort(
        "Ordinal response {.val {response}} contains missing levels after model-frame filtering."
      )
    }
    return(validate_ordinal_codes(y_int, levels = levels, response = response))
  }
  if (is.factor(y)) {
    cli::cli_abort(c(
      "Ordinal models require an ordered response.",
      "x" = "Response {.val {response}} is an unordered factor.",
      "i" = "Use {.code ordered({response})} or integer category scores 1, 2, ..., K."
    ))
  }
  if (!is.numeric(y) && !is.integer(y)) {
    cli::cli_abort(c(
      "Ordinal models require an ordered factor or integer category scores.",
      "x" = "Response {.val {response}} has class {.val {class(y)}}."
    ))
  }
  tolerance <- sqrt(.Machine$double.eps)
  if (!all(is.finite(y)) || any(y < 1) || any(abs(y - round(y)) > tolerance)) {
    cli::cli_abort(c(
      "Numeric ordinal responses must be finite integer category scores starting at 1.",
      "x" = "Response {.val {response}} contains non-integer, non-finite, or less-than-one values."
    ))
  }
  y_int <- as.integer(round(y))
  validate_ordinal_codes(
    y_int,
    levels = as.character(seq_len(max(y_int))),
    response = response
  )
}

validate_ordinal_codes <- function(y, levels, response) {
  n_categories <- length(levels)
  if (n_categories < 2L) {
    cli::cli_abort(c(
      "{.fn cumulative_logit} needs at least two ordered categories (use {.fn binomial} for a plain binary response).",
      "x" = "Response {.val {response}} has {n_categories} categor{?y/ies} after filtering."
    ))
  }
  expected <- seq_len(n_categories)
  if (!all(y %in% expected)) {
    cli::cli_abort("Internal ordinal response coding is outside 1, ..., K.")
  }
  counts <- tabulate(y, nbins = n_categories)
  if (any(counts == 0L)) {
    empty <- levels[counts == 0L]
    cli::cli_abort(c(
      "Every ordinal category must appear at least once in the fitted data.",
      "x" = "Response {.val {response}} has empty categor{?y/ies}: {.val {empty}}.",
      "i" = "Drop unused ordered-factor levels or combine sparse categories before fitting."
    ))
  }
  list(
    y = y,
    levels = levels,
    n_categories = n_categories,
    response = response
  )
}

# Discrimination submodel for cumulative_logit() (#966):
# Pr(y <= k) = logit^-1(disc * (theta_k - mu)), log(disc) = Z gamma. The disc
# intercept is fixed at log(1) = 0 (dropped from Z): rescaling every cutpoint,
# every location coefficient, and 1 / disc by one constant leaves the
# likelihood unchanged, so only relative discrimination is identified. This is
# the same constraint as ordinal::clm(scale = ~ z), whose zeta equals -gamma.
ordinal_disc_formula <- function(disc_entry) {
  if (is.null(disc_entry)) {
    return(NULL)
  }
  if (!is.na(disc_entry$response)) {
    cli::cli_abort(
      "The {.code disc} formula must be one-sided, for example {.code disc ~ z}."
    )
  }
  drm_reject_phase1_terms(disc_entry$rhs, "disc", allow_offset = FALSE)
  f_disc <- drm_entry_formula(disc_entry, response = FALSE)
  if (identical(attr(stats::terms(f_disc), "intercept"), 0L)) {
    cli::cli_abort(c(
      "The {.code disc} formula cannot remove the intercept.",
      "x" = "The {.code disc} intercept is already fixed at {.code log(disc) = 0}: the latent scale of a cumulative-link model is not identifiable alongside free cutpoints.",
      "i" = "Write {.code disc ~ z}; coefficients are log-discrimination contrasts relative to the reference {.code z = 0} or the first factor level."
    ))
  }
  f_disc
}

ordinal_disc_design <- function(f_disc, data) {
  if (is.null(f_disc)) {
    return(list(has = FALSE))
  }
  mf <- stats::model.frame(f_disc, data = data, na.action = stats::na.pass)
  terms <- stats::terms(mf)
  X <- ordinal_mu_model_matrix(terms, mf)
  if (ncol(X) == 0L) {
    return(list(has = FALSE))
  }
  list(has = TRUE, X = X, terms = terms, model_frame = mf)
}

ordinal_mu_model_matrix <- function(terms, data, contrasts.arg = NULL) {
  X <- stats::model.matrix(terms, data, contrasts.arg = contrasts.arg)
  contrasts <- attr(X, "contrasts")
  if ("(Intercept)" %in% colnames(X)) {
    X <- X[, colnames(X) != "(Intercept)", drop = FALSE]
  }
  # Column subsetting drops the coding that predict(newdata=) needs (#1995).
  attr(X, "contrasts") <- contrasts
  X
}

# DerSimonian-Laird moment start for the residual (between-study) variance in a
# meta-analysis Gaussian fit (issue #710.3). Subtracting median(V) from an
# unweighted residual variance under- or over-shoots badly when the known
# sampling variances V_i are skewed. The variance-weighted DL estimator matches
# the meta model the fit targets and is robust to heterogeneous V. Falls back to
# the caller-supplied moment start when V carries no positive sampling variance
# (i.e. this is an ordinary Gaussian fit, not a meta-analysis) or when the DL
# formula is not well defined.
meta_dl_tau2_start <- function(resid, V, fallback) {
  V <- V[is.finite(V) & V > 0]
  if (length(V) < 2L) {
    return(fallback)
  }
  resid <- resid[is.finite(resid)]
  k <- length(resid)
  if (k < 2L || length(V) != k) {
    return(fallback)
  }
  w <- 1 / V
  sum_w <- sum(w)
  if (!is.finite(sum_w) || sum_w <= 0) {
    return(fallback)
  }
  mu_hat <- sum(w * resid) / sum_w
  Q <- sum(w * (resid - mu_hat)^2)
  denom <- sum_w - sum(w^2) / sum_w
  if (!is.finite(denom) || denom <= 0) {
    return(fallback)
  }
  tau2 <- (Q - (k - 1)) / denom
  if (!is.finite(tau2) || tau2 < 0) {
    return(fallback)
  }
  tau2
}

gaussian_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  V_known = rep(0, length(y)),
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  re_cov_blocks = empty_labelled_covariance_block_registry(),
  observed_y = rep(TRUE, length(y)),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  observed_y <- as.logical(observed_y)
  if (length(observed_y) != length(y)) {
    cli::cli_abort(
      "Internal Gaussian start error: {.code observed_y} length does not match {.code y}."
    )
  }
  if (!any(observed_y)) {
    cli::cli_abort(
      "Internal Gaussian start error: at least one observed response is required."
    )
  }
  y_start <- y[observed_y]
  V_known_start <- V_known[observed_y]
  X_mu_start <- X_mu[observed_y, , drop = FALSE]
  if (inherits(X_mu, "sparseMatrix")) {
    beta_mu <- numeric(ncol(X_mu))
    names(beta_mu) <- colnames(X_mu)
    intercept <- match("(Intercept)", names(beta_mu), nomatch = 0L)
    if (intercept > 0L) {
      beta_mu[[intercept]] <- mean(y_start)
    }
  } else {
    lm_start <- stats::lm.fit(x = X_mu_start, y = y_start)
    beta_mu <- lm_start$coefficients
    beta_mu[is.na(beta_mu)] <- 0
  }

  resid <- y - as.vector(X_mu %*% beta_mu)
  resid[!observed_y] <- 0
  resid_observed <- resid[observed_y]
  resid_var <- stats::var(resid_observed)
  if (!is.finite(resid_var)) {
    resid_var <- 0
  }
  known_v0 <- stats::median(V_known_start, na.rm = TRUE)
  if (!is.finite(known_v0)) {
    known_v0 <- 0
  }
  y_scale <- stats::sd(y_start)
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  sigma_floor <- max(1e-4, 0.05 * y_scale)
  # For a pure meta-analysis (positive known V, no location random effects) use a
  # variance-weighted DerSimonian-Laird moment start for the between-study
  # variance (issue #710.3); otherwise keep the median(V) moment start.
  tau2_fallback <- max(resid_var - known_v0, sigma_floor^2)
  tau2_start <- if (re_mu$n_re == 0L && any(V_known_start > 0)) {
    max(
      meta_dl_tau2_start(resid_observed, V_known_start, tau2_fallback),
      sigma_floor^2
    )
  } else {
    tau2_fallback
  }
  sigma0 <- sqrt(tau2_start)
  if (!is.finite(sigma0) || sigma0 <= 0) {
    sigma0 <- stats::sd(y_start)
  }
  if (!is.finite(sigma0) || sigma0 <= 0) {
    sigma0 <- 1
  }

  beta_sigma <- gaussian_sigma_fixed_start(
    resid = resid,
    X_sigma = X_sigma,
    sigma0 = sigma0,
    sigma_floor = sigma_floor,
    observed_y = observed_y
  )

  mu_re_start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  re_cov_start <- covariance_block_re_start(re_cov_blocks, y_scale)
  beta_sd_sigma <- numeric(ncol(sd_sigma$X))
  if (sd_sigma$n_models > 0L) {
    for (dpar in sd_sigma$dpars) {
      intercept <- match("(Intercept)", sd_sigma$coef_names_list[[dpar]])
      if (!is.na(intercept)) {
        term <- sd_sigma$target_coef[[dpar]]
        beta_sd_sigma[sd_sigma$coef_index[[dpar]][[intercept]]] <-
          sigma_re_start$log_sd_sigma[[term]]
      }
    }
  }
  beta_sd_mu <- c(
    if (sd_mu$n_models > 0L && !is.null(sd_mu$re_cov_sd_row0)) {
      gaussian_sd_mu_re_cov_start(re_cov_start, re_cov_blocks, sd_mu)
    } else if (sd_mu$n_models > 0L) {
      gaussian_sd_mu_start(mu_re_start, sd_mu)
    },
    gaussian_sd_phylo_start(y_scale, sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }

  list(
    beta_mu = beta_mu,
    beta_sigma = beta_sigma,
    beta_sd_mu = beta_sd_mu,
    beta_sd_sigma = beta_sd_sigma,
    u_mu = mu_re_start$u_mu,
    log_sd_mu = mu_re_start$log_sd_mu,
    eta_cor_mu = mu_re_start$eta_cor_mu,
    eta_cor_mu_sigma = rep(0, max(1L, re_mu_sigma$n_cors)),
    eta_cor_sigma = sigma_re_start$eta_cor_sigma,
    u_sigma = sigma_re_start$u_sigma,
    log_sd_sigma = sigma_re_start$log_sd_sigma,
    u_re_cov = re_cov_start$u_re_cov,
    log_sd_re_cov = re_cov_start$log_sd_re_cov,
    theta_re_cov = re_cov_start$theta_re_cov
  )
}

gaussian_sigma_fixed_start <- function(
  resid,
  X_sigma,
  sigma0,
  sigma_floor,
  observed_y
) {
  beta_sigma <- numeric(ncol(X_sigma))
  names(beta_sigma) <- colnames(X_sigma)
  beta_sigma[[1L]] <- log(sigma0)
  if (ncol(X_sigma) <= 1L || sum(observed_y) <= ncol(X_sigma)) {
    return(beta_sigma)
  }

  resid_observed <- resid[observed_y]
  X_observed <- as.matrix(X_sigma[observed_y, , drop = FALSE])
  eta_sigma <- log(pmax(abs(resid_observed), sigma_floor)) +
    0.5 * log(pi / 2)
  candidate <- tryCatch(
    stats::lm.fit(x = X_observed, y = eta_sigma)$coefficients,
    error = function(e) NULL
  )
  if (is.null(candidate) || length(candidate) != ncol(X_sigma)) {
    return(beta_sigma)
  }
  candidate[is.na(candidate)] <- 0
  if (!all(is.finite(candidate))) {
    return(beta_sigma)
  }
  eta_candidate <- as.vector(X_observed %*% candidate)
  if (!all(is.finite(eta_candidate))) {
    return(beta_sigma)
  }
  # Shrink an over-large scale-slope start toward zero rather than discarding all
  # slopes: a legitimately strong scale-heterogeneity model keeps a usable,
  # bounded slope start (direction preserved) instead of a flat intercept-only
  # point. Only the slopes are shrunk; the intercept (baseline log-sigma) is kept.
  slopes <- candidate[-1L]
  eta_slopes <- as.vector(X_observed[, -1L, drop = FALSE] %*% slopes)
  spread <- if (length(eta_slopes) > 0L) diff(range(eta_slopes)) else 0
  max_slope <- if (length(slopes) > 0L) max(abs(slopes)) else 0
  shrink <- 1
  if (is.finite(spread) && spread > 8) {
    shrink <- min(shrink, 8 / spread)
  }
  if (is.finite(max_slope) && max_slope > 5) {
    shrink <- min(shrink, 5 / max_slope)
  }
  candidate[-1L] <- slopes * shrink
  if (!all(is.finite(candidate))) {
    return(beta_sigma)
  }
  names(candidate) <- colnames(X_sigma)
  candidate
}

gaussian_ls_dummy_start <- function(
  phylo_mu = empty_phylo_mu_structure(),
  y = NULL
) {
  phylo_start <- gaussian_phylo_start(y, phylo_mu)
  # eta_cor_mu_sigma / eta_cor_sigma are supplied by gaussian_ls_start(); do not
  # re-declare them here or spec$start carries duplicated names (issue #713.1).
  list(
    beta_nu = 0,
    beta_zi = 0,
    theta_ord = 0,
    beta_mu1 = 0,
    beta_mu2 = 0,
    beta_sigma1 = 0,
    beta_sigma2 = 0,
    beta_rho12 = 0,
    u_phylo = phylo_start$u_phylo,
    log_sd_phylo = phylo_start$log_sd_phylo,
    eta_cor_phylo = 0
  )
}

student_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  X_nu,
  re_mu = empty_random_mu_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  observed_y = rep(TRUE, length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  observed_y <- as.logical(observed_y)
  gaussian_start <- gaussian_ls_start(
    y,
    X_mu,
    X_sigma,
    re_mu = re_mu,
    observed_y = observed_y,
    sd_mu = sd_mu
  )
  eta_mu <- as.vector(X_mu %*% gaussian_start$beta_mu)
  phylo_start <- gaussian_phylo_start(
    (y - eta_mu)[observed_y],
    phylo_mu
  )
  c(
    list(
      beta_mu = gaussian_start$beta_mu,
      beta_sigma = gaussian_start$beta_sigma,
      beta_nu = student_nu_start(
        y,
        X_mu,
        gaussian_start$beta_mu,
        X_nu,
        observed_y = observed_y
      )
    ),
    list(
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = gaussian_start$beta_sd_mu,
      u_mu = gaussian_start$u_mu,
      log_sd_mu = gaussian_start$log_sd_mu,
      eta_cor_mu = gaussian_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

student_nu_start <- function(
  y,
  X_mu,
  beta_mu,
  X_nu,
  observed_y = rep(TRUE, length(y))
) {
  observed_y <- as.logical(observed_y)
  resid <- y[observed_y] -
    as.vector(X_mu[observed_y, , drop = FALSE] %*% beta_mu)
  kurtosis <- mean((resid - mean(resid))^4) / stats::var(resid)^2
  nu0 <- if (is.finite(kurtosis) && kurtosis > 3.1) {
    4 + 6 / (kurtosis - 3)
  } else {
    10
  }
  nu0 <- max(min(nu0, 30), 3)
  beta_nu <- numeric(ncol(X_nu))
  beta_nu[[1L]] <- log(nu0 - 2)
  beta_nu
}

skew_normal_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  X_nu,
  re_mu = empty_random_mu_structure(length(y)),
  observed_y = rep(TRUE, length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  observed_y <- as.logical(observed_y)
  gaussian_start <- gaussian_ls_start(
    y,
    X_mu,
    X_sigma,
    re_mu = re_mu,
    sd_mu = sd_mu,
    observed_y = observed_y
  )
  c(
    list(
      beta_mu = gaussian_start$beta_mu,
      beta_sigma = gaussian_start$beta_sigma,
      beta_nu = skew_normal_nu_start(
        y,
        X_mu,
        gaussian_start$beta_mu,
        X_sigma,
        gaussian_start$beta_sigma,
        X_nu,
        observed_y = observed_y
      )
    ),
    list(
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = gaussian_start$beta_sd_mu,
      u_mu = gaussian_start$u_mu,
      log_sd_mu = gaussian_start$log_sd_mu,
      eta_cor_mu = gaussian_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = 0,
      log_sd_phylo = 0,
      eta_cor_phylo = 0
    )
  )
}

skew_normal_nu_start <- function(
  y,
  X_mu,
  beta_mu,
  X_sigma,
  beta_sigma,
  X_nu,
  observed_y = rep(TRUE, length(y))
) {
  beta_nu <- numeric(ncol(X_nu))
  if (length(beta_nu) == 0L) {
    return(beta_nu)
  }
  observed_y <- as.logical(observed_y)
  mu <- as.vector(X_mu[observed_y, , drop = FALSE] %*% beta_mu)
  sigma <- exp(as.vector(X_sigma[observed_y, , drop = FALSE] %*% beta_sigma))
  standardized <- (y[observed_y] - mu) / sigma
  skewness <- mean((standardized - mean(standardized))^3) /
    stats::sd(standardized)^3
  if (!is.finite(skewness)) {
    skewness <- 0
  }
  start_sign <- if (skewness < 0) -1 else 1
  beta_nu[[1L]] <- start_sign * min(5, max(0.1, 2 * abs(skewness)))
  beta_nu
}

lognormal_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  observed_y = rep(TRUE, length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  observed_y <- as.logical(observed_y)
  log_y <- numeric(length(y))
  log_y[observed_y] <- log(y[observed_y])
  gaussian_start <- gaussian_ls_start(
    log_y,
    X_mu,
    X_sigma,
    re_mu = re_mu,
    re_sigma = re_sigma,
    sd_mu = sd_mu,
    observed_y = observed_y
  )
  eta_mu <- as.vector(X_mu %*% gaussian_start$beta_mu)
  resid <- log_y - eta_mu
  phylo_start <- gaussian_phylo_start(resid[observed_y], phylo_mu)
  beta_sd_sigma <- numeric(ncol(sd_sigma$X))
  if (sd_sigma$n_models > 0L) {
    for (dpar in sd_sigma$dpars) {
      intercept <- match("(Intercept)", sd_sigma$coef_names_list[[dpar]])
      if (!is.na(intercept)) {
        term <- sd_sigma$target_coef[[dpar]]
        beta_sd_sigma[sd_sigma$coef_index[[dpar]][[intercept]]] <-
          gaussian_start$log_sd_sigma[[term]]
      }
    }
  }
  c(
    list(
      beta_mu = gaussian_start$beta_mu,
      beta_sigma = gaussian_start$beta_sigma
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = gaussian_start$beta_sd_mu,
      beta_sd_sigma = beta_sd_sigma,
      u_mu = gaussian_start$u_mu,
      log_sd_mu = gaussian_start$log_sd_mu,
      eta_cor_mu = gaussian_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = gaussian_start$eta_cor_sigma,
      u_sigma = gaussian_start$u_sigma,
      log_sd_sigma = gaussian_start$log_sd_sigma,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

lognormal_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  out <- gaussian_ls_map(
    re_mu = re_mu,
    re_sigma = re_sigma,
    phylo_mu = phylo_mu,
    sd_mu = sd_mu,
    sd_phylo = sd_phylo
  )
  if (sd_sigma$n_models > 0L) {
    log_sd_map <- seq_len(re_sigma$n_terms)
    log_sd_map[unname(sd_sigma$target_coef)] <- NA_integer_
    out$log_sd_sigma <- factor(log_sd_map)
    out$beta_sd_sigma <- factor(seq_len(ncol(sd_sigma$X)))
  }
  out$beta_nu <- factor(NA)
  out
}

gamma_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  lognormal_ls_map(
    re_mu = re_mu,
    phylo_mu = phylo_mu,
    re_sigma = re_sigma,
    sd_mu = sd_mu,
    sd_phylo = sd_phylo,
    sd_sigma = sd_sigma
  )
}

beta_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  re_mu = empty_random_mu_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  observed_y = rep(TRUE, length(y))
) {
  observed_y <- as.logical(observed_y)
  if (length(observed_y) != length(y) || !any(observed_y)) {
    cli::cli_abort(
      "Internal beta start error: {.code observed_y} must identify at least one response."
    )
  }
  y_start <- y[observed_y]
  X_mu_start <- X_mu[observed_y, , drop = FALSE]
  beta_mu <- tryCatch(
    suppressWarnings(
      stats::glm.fit(
        X_mu_start,
        y_start,
        family = stats::quasibinomial(link = "logit")
      )$coefficients
    ),
    error = function(e) rep(0, ncol(X_mu))
  )
  if (length(beta_mu) != ncol(X_mu) || any(!is.finite(beta_mu))) {
    beta_mu <- rep(0, ncol(X_mu))
    beta_mu[[1L]] <- stats::qlogis(
      min(max(mean(y_start), 1e-4), 1 - 1e-4)
    )
  }
  eta_mu <- as.vector(X_mu %*% beta_mu)
  mu <- stats::plogis(eta_mu)
  ratio <- mean(
    (y_start - mu[observed_y])^2 /
      pmax(mu[observed_y] * (1 - mu[observed_y]), .Machine$double.eps)
  )
  if (!is.finite(ratio) || ratio <= 0) {
    ratio <- 0.2
  }
  ratio <- min(max(ratio, 1e-4), 0.95)
  sigma0 <- sqrt(ratio / (1 - ratio))
  beta_sigma <- rep(0, ncol(X_sigma))
  beta_sigma[[1L]] <- log(max(sigma0, 1e-4))
  link_y <- stats::qlogis(pmin(pmax(y, 1e-4), 1 - 1e-4))
  resid <- link_y - eta_mu
  resid[!observed_y] <- 0
  y_scale <- stats::sd(link_y[observed_y])
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  mu_re_start <- beta_mu_re_start(resid, re_mu, y_scale)
  phylo_start <- gaussian_phylo_start(resid, phylo_mu)
  beta_sd_mu <- c(
    if (sd_mu$n_models > 0L) gaussian_sd_mu_start(mu_re_start, sd_mu),
    if (sd_phylo$n_models > 0L) gaussian_sd_phylo_start(y_scale, sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }
  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

beta_mu_re_start <- function(
  resid,
  re_mu,
  y_scale,
  observed_y = rep(TRUE, length(resid))
) {
  start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  if (re_mu$n_re == 0L) {
    return(start)
  }

  u_mu <- numeric(re_mu$n_re)
  for (k in seq_len(re_mu$n_terms)) {
    design_value <- re_mu$value[observed_y, k]
    group_index <- re_mu$index[observed_y, k]
    resid_observed <- resid[observed_y]
    moment <- stats::aggregate(
      cbind(num = design_value * resid_observed, den = design_value^2),
      by = list(group = group_index),
      FUN = sum
    )
    group_est <- ifelse(
      moment$den > sqrt(.Machine$double.eps),
      moment$num / moment$den,
      0
    )
    sd_current <- exp(start$log_sd_mu[[k]])
    if (!is.finite(sd_current) || sd_current <= 0) {
      sd_current <- 1
    }
    u_start <- group_est / sd_current
    u_start[!is.finite(u_start)] <- 0
    u_start <- pmax(pmin(u_start, 2), -2)
    u_mu[as.integer(moment$group)] <- u_start
  }
  start$u_mu <- u_mu
  start
}

beta_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure(),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  out <- gaussian_ls_map(
    re_mu = re_mu,
    re_sigma = re_sigma,
    phylo_mu = phylo_mu,
    sd_phylo = sd_phylo,
    sd_mu = sd_mu,
    sd_sigma = sd_sigma
  )
  out$beta_nu <- factor(NA)
  out
}

beta_binomial_start <- function(
  successes,
  failures,
  X_mu,
  X_sigma,
  re_mu = empty_random_mu_structure(length(successes)),
  re_sigma = empty_random_sigma_structure(length(successes)),
  observed_y = rep(TRUE, length(successes)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure()
) {
  trials <- successes + failures
  successes_start <- successes[observed_y]
  failures_start <- failures[observed_y]
  trials_start <- trials[observed_y]
  X_mu_start <- X_mu[observed_y, , drop = FALSE]
  beta_mu <- tryCatch(
    suppressWarnings(
      stats::glm.fit(
        X_mu_start,
        cbind(successes_start, failures_start),
        family = stats::quasibinomial(link = "logit")
      )$coefficients
    ),
    error = function(e) rep(0, ncol(X_mu))
  )
  if (length(beta_mu) != ncol(X_mu) || any(!is.finite(beta_mu))) {
    prop <- (successes_start + 0.5) / (trials_start + 1)
    beta_mu <- rep(0, ncol(X_mu))
    beta_mu[[1L]] <- stats::qlogis(min(max(mean(prop), 1e-4), 1 - 1e-4))
  }

  beta_sigma <- rep(0, ncol(X_sigma))
  names(beta_mu) <- colnames(X_mu)
  names(beta_sigma) <- colnames(X_sigma)
  beta_sigma[[1L]] <- log(0.35)
  eta_mu <- as.vector(X_mu %*% beta_mu)
  link_y <- stats::qlogis((successes + 0.5) / (trials + 1))
  resid <- link_y - eta_mu
  resid[!observed_y] <- 0
  y_scale <- stats::sd(link_y[observed_y])
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  mu_re_start <- beta_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  beta_sd_mu <- if (sd_mu$n_models > 0L) {
    gaussian_sd_mu_start(mu_re_start, sd_mu)
  } else {
    numeric()
  }
  phylo_start <- gaussian_phylo_start(link_y[observed_y], phylo_mu)
  beta_sd_mu <- c(
    beta_sd_mu,
    gaussian_sd_phylo_start(stats::sd(link_y[observed_y]), sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) beta_sd_mu <- 0

  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  beta_sd_sigma <- numeric(ncol(sd_sigma$X))
  if (sd_sigma$n_models > 0L) {
    for (dpar in sd_sigma$dpars) {
      intercept <- match("(Intercept)", sd_sigma$coef_names_list[[dpar]])
      if (!is.na(intercept)) {
        term <- sd_sigma$target_coef[[dpar]]
        beta_sd_sigma[sd_sigma$coef_index[[dpar]][[intercept]]] <-
          sigma_re_start$log_sd_sigma[[term]]
      }
    }
  }

  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      beta_sd_sigma = beta_sd_sigma,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = sigma_re_start$u_sigma,
      log_sd_sigma = sigma_re_start$log_sd_sigma,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

beta_binomial_map <- function(
  re_mu = empty_random_mu_structure(1L),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure()
) {
  beta_ls_map(
    re_mu = re_mu, re_sigma = re_sigma, sd_mu = sd_mu,
    sd_sigma = sd_sigma, phylo_mu = phylo_mu, sd_phylo = sd_phylo
  )
}

binomial_start <- function(
  successes,
  failures,
  X_mu,
  offset_mu = rep(0, length(successes)),
  re_mu = empty_random_mu_structure(length(successes)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  observed_y = rep(TRUE, length(successes)),
  link = "logit",
  weights = NULL,
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure(),
  phylo_mu2 = empty_phylo_mu_structure(),
  sd_phylo2 = empty_sd_phylo_structure()
) {
  observed_y <- as.logical(observed_y)
  # Starting values must be on the FITTED link's scale. This used to hardcode
  # logit in all three places below (the glm.fit family, the intercept
  # fallback, and the linearised response used for random-effect starts).
  # Logit and probit differ by a factor of ~1.7, so a probit fit started from
  # logit values begins ~70% too far out, and cloglog is asymmetrically wrong;
  # the optimizer usually recovers, but on sparse or extreme-probability data
  # that shows up as slow convergence, pdHess = FALSE, or a boundary stall.
  # (Emmy, Arc D go/no-go review.)
  #
  # stats::make.link() is fine HERE, unlike in the likelihood and the MSPL
  # Jeffreys weight, where its [eps, 1-eps] clamping would corrupt a value. A
  # starting value is a hint, and the proportions below are already clamped to
  # [1e-4, 1-1e-4] anyway.
  link_fun <- stats::make.link(link)$linkfun
  n <- length(successes)
  off_full <- if (length(offset_mu) == n) offset_mu else rep(0, n)
  weights_full <- if (is.null(weights)) {
    rep(1, n)
  } else {
    as.numeric(weights)
  }
  if (length(weights_full) != n) {
    cli::cli_abort(
      "Internal binomial start error: {.arg weights} length does not match the response."
    )
  }
  use_for_fit <- observed_y & is.finite(weights_full) & weights_full > 0
  s_obs <- successes[use_for_fit]
  f_obs <- failures[use_for_fit]
  X_mu_obs <- X_mu[use_for_fit, , drop = FALSE]
  off_obs <- off_full[use_for_fit]
  w_obs <- weights_full[use_for_fit]
  beta_mu <- tryCatch(
    suppressWarnings(
      stats::glm.fit(
        X_mu_obs,
        cbind(s_obs, f_obs),
        family = stats::binomial(link = link),
        offset = off_obs,
        weights = w_obs
      )$coefficients
    ),
    error = function(e) rep(0, ncol(X_mu))
  )
  if (length(beta_mu) != ncol(X_mu) || any(!is.finite(beta_mu))) {
    trials_obs <- s_obs + f_obs
    prop_obs <- (s_obs + 0.5) / (trials_obs + 1)
    beta_mu <- rep(0, ncol(X_mu))
    beta_mu[[1L]] <-
      link_fun(min(max(mean(prop_obs), 1e-4), 1 - 1e-4)) -
      mean(off_obs)
  }
  names(beta_mu) <- colnames(X_mu)
  eta_mu <- as.vector(X_mu %*% beta_mu) + off_full
  trials_all <- successes + failures
  prop_all <- (successes + 0.5) / (trials_all + 1)
  link_y <- link_fun(pmin(pmax(prop_all, 1e-4), 1 - 1e-4))
  resid <- link_y - eta_mu
  resid[!observed_y | !use_for_fit] <- 0
  y_scale <- stats::sd(link_y[use_for_fit])
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  mu_re_start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  phylo_start <- gaussian_phylo_start(resid, phylo_mu)
  phylo2_start <- gaussian_phylo_start(resid, phylo_mu2)
  beta_sd_mu <- c(
    if (sd_mu$n_models > 0L) gaussian_sd_mu_start(mu_re_start, sd_mu),
    gaussian_sd_phylo_start(y_scale, sd_phylo),
    gaussian_sd_phylo_start(y_scale, sd_phylo2)
  )
  if (length(beta_sd_mu) == 0L) beta_sd_mu <- 0
  c(
    list(beta_mu = beta_mu),
    list(
      beta_sigma = 0,
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      u_phylo2 = phylo2_start$u_phylo,
      log_sd_phylo2 = phylo2_start$log_sd_phylo,
      log_sd_phylo = if (sd_phylo$n_models > 0L) {
        rep(0, length(phylo_start$log_sd_phylo))
      } else {
        phylo_start$log_sd_phylo
      },
      eta_cor_phylo = 0
    )
  )
}

binomial_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure()
) {
  out <- gaussian_ls_map(
    re_mu = re_mu,
    sd_mu = sd_mu,
    phylo_mu = phylo_mu,
    sd_phylo = sd_phylo
  )
  out$beta_sigma <- factor(NA)
  out
}

zero_one_beta_start <- function(
  y,
  X_mu,
  X_sigma,
  X_zoi,
  X_coi,
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  re_zoi = empty_random_sigma_structure(length(y)),
  re_coi = empty_random_sigma_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  observed_y = rep(TRUE, length(y))
) {
  observed_y <- as.logical(observed_y)
  y_obs <- y[observed_y]
  X_mu_obs <- X_mu[observed_y, , drop = FALSE]
  X_sigma_obs <- X_sigma[observed_y, , drop = FALSE]
  interior <- y_obs > 0 & y_obs < 1
  if (sum(interior) >= max(2L, ncol(X_mu), ncol(X_sigma))) {
    beta_start <- beta_ls_start(
      y_obs[interior],
      X_mu_obs[interior, , drop = FALSE],
      X_sigma_obs[interior, , drop = FALSE]
    )
    beta_mu <- beta_start$beta_mu
    beta_sigma <- beta_start$beta_sigma
  } else {
    beta_mu <- numeric(ncol(X_mu))
    beta_sigma <- numeric(ncol(X_sigma))
    beta_mu[[1L]] <- stats::qlogis(
      min(max(mean(y_obs[interior]), 1e-4), 1 - 1e-4)
    )
    beta_sigma[[1L]] <- log(0.5)
  }
  names(beta_mu) <- colnames(X_mu)
  names(beta_sigma) <- colnames(X_sigma)

  boundary <- y_obs == 0 | y_obs == 1
  zoi0 <- min(max(mean(boundary), 1e-3), 0.95)
  coi0 <- if (any(boundary)) {
    min(max(mean(y_obs[boundary] == 1), 1e-3), 1 - 1e-3)
  } else {
    0.5
  }
  beta_zoi <- numeric(ncol(X_zoi))
  beta_coi <- numeric(ncol(X_coi))
  names(beta_zoi) <- colnames(X_zoi)
  names(beta_coi) <- colnames(X_coi)
  beta_zoi[[1L]] <- stats::qlogis(zoi0)
  beta_coi[[1L]] <- stats::qlogis(coi0)

  eta_mu <- as.vector(X_mu %*% beta_mu)
  link_y <- stats::qlogis(pmin(pmax(y, 1e-4), 1 - 1e-4))
  resid <- link_y - eta_mu
  resid[!observed_y] <- 0
  y_scale <- stats::sd(link_y[observed_y])
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  mu_re_start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  beta_sd_mu <- if (sd_mu$n_models > 0L) {
    gaussian_sd_mu_start(mu_re_start, sd_mu)
  } else {
    0
  }
  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  zoi_re_start <- gaussian_sigma_re_start(re_zoi)
  coi_re_start <- gaussian_sigma_re_start(re_coi)
  phylo_start <- gaussian_phylo_start(resid[observed_y], phylo_mu)

  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      beta_zoi = beta_zoi,
      beta_coi = beta_coi
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = sigma_re_start$eta_cor_sigma,
      u_sigma = sigma_re_start$u_sigma,
      log_sd_sigma = sigma_re_start$log_sd_sigma,
      u_zoi = zoi_re_start$u_sigma,
      log_sd_zoi = zoi_re_start$log_sd_sigma,
      u_coi = coi_re_start$u_sigma,
      log_sd_coi = coi_re_start$log_sd_sigma,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

zero_one_beta_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  re_sigma = empty_random_sigma_structure(1L),
  re_zoi = empty_random_sigma_structure(1L),
  re_coi = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  out <- beta_ls_map(
    re_mu = re_mu,
    phylo_mu = phylo_mu,
    re_sigma = re_sigma,
    sd_mu = sd_mu
  )
  if (re_zoi$n_re == 0L) {
    out$u_zoi <- factor(NA)
    out$log_sd_zoi <- factor(NA)
  } else {
    out$u_zoi <- factor(seq_len(re_zoi$n_re))
    out$log_sd_zoi <- factor(seq_len(re_zoi$n_terms))
  }
  if (re_coi$n_re == 0L) {
    out$u_coi <- factor(NA)
    out$log_sd_coi <- factor(NA)
  } else {
    out$u_coi <- factor(seq_len(re_coi$n_re))
    out$log_sd_coi <- factor(seq_len(re_coi$n_terms))
  }
  out
}

poisson_start <- function(
  y,
  X_mu,
  offset_mu = rep(0, length(y)),
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure()
) {
  beta_mu <- tryCatch(
    suppressWarnings(
      stats::glm.fit(
        X_mu,
        y,
        family = stats::poisson(),
        offset = offset_mu
      )$coefficients
    ),
    error = function(e) rep(0, ncol(X_mu))
  )
  if (length(beta_mu) != ncol(X_mu) || any(!is.finite(beta_mu))) {
    beta_mu <- rep(0, ncol(X_mu))
    beta_mu[[1L]] <- log(max(mean(y), 1e-4)) - mean(offset_mu)
  }
  mu_re_start <- poisson_mu_re_start(re_mu)
  phylo_start <- gaussian_phylo_start(y, phylo_mu)
  beta_sd_mu <- c(
    if (sd_mu$n_models > 0L) gaussian_sd_mu_start(mu_re_start, sd_mu),
    if (sd_phylo$n_models > 0L) {
      gaussian_sd_phylo_start(stats::sd(y), sd_phylo)
    }
  )
  if (length(beta_sd_mu) == 0L) beta_sd_mu <- 0
  c(
    list(beta_mu = beta_mu),
    list(
      beta_sigma = 0,
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = if (sd_phylo$n_models > 0L) {
        rep(0, length(phylo_start$log_sd_phylo))
      } else {
        phylo_start$log_sd_phylo
      },
      eta_cor_phylo = 0
    )
  )
}

poisson_mu_re_start <- function(re_mu) {
  if (re_mu$n_re == 0L) {
    return(list(u_mu = 0, log_sd_mu = 0, eta_cor_mu = 0))
  }
  list(
    u_mu = rep(0, re_mu$n_re),
    log_sd_mu = rep(log(0.35), re_mu$n_terms),
    eta_cor_mu = rep(0, max(1L, re_mu$n_cors))
  )
}

poisson_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure()
) {
  out <- gaussian_ls_map(re_mu = re_mu, sd_mu = sd_mu,
                         phylo_mu = phylo_mu, sd_phylo = sd_phylo)
  out$beta_sigma <- factor(NA)
  out
}

zi_poisson_start <- function(
  y,
  X_mu,
  X_zi,
  offset_mu = rep(0, length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  poisson <- poisson_start(
    y, X_mu, offset_mu, re_mu = re_mu, sd_mu = sd_mu,
    phylo_mu = phylo_mu
  )
  beta_mu <- poisson$beta_mu
  mu <- exp(offset_mu + as.vector(X_mu %*% beta_mu))
  observed_zero <- mean(y == 0)
  poisson_zero <- mean(exp(-mu))
  zi0 <- if (
    is.finite(observed_zero) && is.finite(poisson_zero) && poisson_zero < 0.99
  ) {
    (observed_zero - poisson_zero) / (1 - poisson_zero)
  } else {
    0.1
  }
  zi0 <- min(max(zi0, 0.02), 0.8)
  beta_zi <- numeric(ncol(X_zi))
  beta_zi[[1L]] <- stats::qlogis(zi0)
  c(
    list(
      beta_mu = beta_mu,
      beta_zi = beta_zi
    ),
    list(
      beta_sigma = 0,
      beta_nu = 0,
      theta_ord = 0,
      beta_sd_mu = poisson$beta_sd_mu,
      u_mu = poisson$u_mu,
      log_sd_mu = poisson$log_sd_mu,
      eta_cor_mu = 0,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = poisson$u_phylo,
      log_sd_phylo = poisson$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

zi_poisson_map <- function(
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  out <- poisson_map(re_mu = re_mu, phylo_mu = phylo_mu, sd_mu = sd_mu)
  out$beta_zi <- NULL
  out
}

nbinom2_start <- function(
  y,
  X_mu,
  X_sigma,
  offset_mu = rep(0, length(y)),
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  poisson <- poisson_start(
    y,
    X_mu,
    offset_mu,
    re_mu = re_mu,
    sd_mu = sd_mu,
    phylo_mu = phylo_mu
  )
  beta_mu <- poisson$beta_mu
  y_scale <- stats::sd(log(y + 0.5))
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  beta_sd_mu <- if (sd_mu$n_models > 0L) {
    poisson$beta_sd_mu
  } else {
    numeric()
  }
  beta_sd_mu <- c(
    beta_sd_mu,
    gaussian_sd_phylo_start(y_scale, sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }
  mu <- exp(offset_mu + as.vector(X_mu %*% beta_mu))
  moment_sigma2 <- stats::var(y) - mean(mu)
  mean_mu2 <- mean(mu^2)
  sigma0 <- if (
    is.finite(moment_sigma2) && is.finite(mean_mu2) && mean_mu2 > 0
  ) {
    sqrt(max(moment_sigma2 / mean_mu2, 1e-4))
  } else {
    0.3
  }
  sigma0 <- min(max(sigma0, 0.05), 2)
  beta_sigma <- numeric(ncol(X_sigma))
  beta_sigma[[1L]] <- log(sigma0)
  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  beta_sd_sigma <- numeric(ncol(sd_sigma$X))
  if (sd_sigma$n_models > 0L) {
    for (dpar in sd_sigma$dpars) {
      intercept <- match("(Intercept)", sd_sigma$coef_names_list[[dpar]])
      if (!is.na(intercept)) {
        term <- sd_sigma$target_coef[[dpar]]
        beta_sd_sigma[sd_sigma$coef_index[[dpar]][[intercept]]] <-
          sigma_re_start$log_sd_sigma[[term]]
      }
    }
  }
  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      beta_sd_sigma = beta_sd_sigma,
      u_mu = poisson$u_mu,
      log_sd_mu = poisson$log_sd_mu,
      eta_cor_mu = poisson$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = sigma_re_start$eta_cor_sigma,
      u_sigma = sigma_re_start$u_sigma,
      log_sd_sigma = sigma_re_start$log_sd_sigma,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = poisson$u_phylo,
      log_sd_phylo = poisson$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

nbinom2_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  out <- gaussian_ls_map(
    re_mu = re_mu,
    re_sigma = re_sigma,
    sd_mu = sd_mu,
    phylo_mu = phylo_mu,
    sd_phylo = sd_phylo,
    sd_sigma = sd_sigma
  )
  if (re_mu$n_re > 0L) {
    out$u_mu <- NULL
    if (sd_mu$n_models == 0L) out$log_sd_mu <- NULL
  }
  if (re_mu$n_cors > 0L) {
    out$eta_cor_mu <- NULL
  }
  if (re_sigma$n_re > 0L && sd_sigma$n_models == 0L) {
    out$u_sigma <- NULL
    out$log_sd_sigma <- NULL
  }
  out
}

# Populate start values for the scoped second structured location field. The map
# is handled globally by `add_covariance_probe_parameter`; here we only supply
# non-trivial starts (an intercept-only q = 1 GMRF field) when it is active.
add_structured_mu2_parameters <- function(spec, phylo_mu2, y) {
  if (!isTRUE(phylo_mu2$has)) {
    return(spec)
  }
  phylo2_start <- gaussian_phylo_start(y, phylo_mu2)
  spec$start$u_phylo2 <- phylo2_start$u_phylo
  spec$start$log_sd_phylo2 <- phylo2_start$log_sd_phylo
  spec
}

truncated_nbinom2_start <- function(
  y,
  X_mu,
  X_sigma,
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  nb <- nbinom2_start(y, X_mu, X_sigma, re_mu = re_mu, sd_mu = sd_mu)
  mu <- exp(as.vector(X_mu %*% nb$beta_mu))
  sigma <- exp(as.vector(X_sigma %*% nb$beta_sigma))
  p0 <- stats::dnbinom(0, size = 1 / sigma^2, mu = mu)
  q <- pmin(pmax(1 - p0, 1e-6), 1)
  nb$beta_mu[[1L]] <- nb$beta_mu[[1L]] + log(mean(q))
  nb
}

truncated_nbinom2_map <- function(
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  nbinom2_map(re_mu = re_mu, sd_mu = sd_mu)
}

hurdle_nbinom2_start <- function(
  y,
  X_mu,
  X_sigma,
  X_hu,
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  nb <- truncated_nbinom2_start(
    y[y > 0],
    X_mu[y > 0, , drop = FALSE],
    X_sigma[y > 0, , drop = FALSE],
    re_mu = re_mu,
    sd_mu = sd_mu
  )
  phylo_start <- gaussian_phylo_start(as.numeric(y == 0), phylo_mu)
  hu0 <- min(max(mean(y == 0), 0.02), 0.8)
  beta_hu <- numeric(ncol(X_hu))
  beta_hu[[1L]] <- stats::qlogis(hu0)
  nb$beta_zi <- beta_hu
  nb$u_phylo <- phylo_start$u_phylo
  nb$log_sd_phylo <- phylo_start$log_sd_phylo
  nb
}

hurdle_nbinom2_map <- function(
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  out <- nbinom2_map(
    re_mu = re_mu,
    phylo_mu = phylo_mu,
    sd_mu = sd_mu
  )
  out$beta_zi <- NULL
  out
}

zi_nbinom2_start <- function(
  y,
  X_mu,
  X_sigma,
  X_zi,
  offset_mu = rep(0, length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  nb <- nbinom2_start(
    y, X_mu, X_sigma, offset_mu,
    re_mu = re_mu,
    re_sigma = re_sigma,
    phylo_mu = phylo_mu,
    sd_mu = sd_mu,
    sd_sigma = sd_sigma
  )
  beta_mu <- nb$beta_mu
  beta_sigma <- nb$beta_sigma
  mu <- exp(offset_mu + as.vector(X_mu %*% beta_mu))
  sigma <- exp(as.vector(X_sigma %*% beta_sigma))
  observed_zero <- mean(y == 0)
  nb_zero <- mean(stats::dnbinom(0, size = 1 / sigma^2, mu = mu))
  zi0 <- if (is.finite(observed_zero) && is.finite(nb_zero) && nb_zero < 0.99) {
    (observed_zero - nb_zero) / (1 - nb_zero)
  } else {
    0.1
  }
  zi0 <- min(max(zi0, 0.02), 0.8)
  beta_zi <- numeric(ncol(X_zi))
  beta_zi[[1L]] <- stats::qlogis(zi0)
  nb$beta_zi <- beta_zi
  nb
}

zi_nbinom2_map <- function(
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(1L),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re)
) {
  out <- nbinom2_map(
    re_mu = re_mu,
    phylo_mu = phylo_mu,
    re_sigma = re_sigma,
    sd_mu = sd_mu,
    sd_sigma = sd_sigma
  )
  out$beta_zi <- NULL
  out
}

gamma_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  re_mu = empty_random_mu_structure(length(y)),
  re_sigma = empty_random_sigma_structure(length(y)),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re),
  observed_y = rep(TRUE, length(y))
) {
  observed_y <- as.logical(observed_y)
  if (length(observed_y) != length(y) || !any(observed_y)) {
    cli::cli_abort(
      "Internal Gamma start error: {.code observed_y} must identify at least one response."
    )
  }
  y_start <- y[observed_y]
  X_mu_start <- X_mu[observed_y, , drop = FALSE]
  beta_mu <- tryCatch(
    stats::lm.fit(X_mu_start, log(y_start))$coefficients,
    error = function(e) rep(0, ncol(X_mu))
  )
  beta_mu[!is.finite(beta_mu)] <- 0
  eta_mu <- as.vector(X_mu %*% beta_mu)
  mu <- exp(eta_mu)
  cv0 <- stats::sd((y_start - mu[observed_y]) / mu[observed_y])
  if (!is.finite(cv0) || cv0 <= 0) {
    cv0 <- 0.5
  }
  y_scale <- stats::sd(log(y_start))
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  log_y <- numeric(length(y))
  log_y[observed_y] <- log(y_start)
  resid <- log_y - eta_mu
  mu_re_start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  beta_sd_mu <- if (sd_mu$n_models > 0L) {
    gaussian_sd_mu_start(mu_re_start, sd_mu)
  } else {
    numeric()
  }
  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  beta_sd_sigma <- numeric(ncol(sd_sigma$X))
  if (sd_sigma$n_models > 0L) {
    for (dpar in sd_sigma$dpars) {
      intercept <- match("(Intercept)", sd_sigma$coef_names_list[[dpar]])
      if (!is.na(intercept)) {
        term <- sd_sigma$target_coef[[dpar]]
        beta_sd_sigma[sd_sigma$coef_index[[dpar]][[intercept]]] <-
          sigma_re_start$log_sd_sigma[[term]]
      }
    }
  }
  phylo_start <- gaussian_phylo_start(resid[observed_y], phylo_mu)
  beta_sd_mu <- c(
    beta_sd_mu,
    gaussian_sd_phylo_start(y_scale, sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }
  beta_sigma <- rep(0, ncol(X_sigma))
  beta_sigma[[1L]] <- log(max(cv0, 1e-3))
  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma
    ),
    list(
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      beta_sd_sigma = beta_sd_sigma,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = sigma_re_start$eta_cor_sigma,
      u_sigma = sigma_re_start$u_sigma,
      log_sd_sigma = sigma_re_start$log_sd_sigma,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

tweedie_ls_start <- function(
  y,
  X_mu,
  X_sigma,
  X_nu,
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure(),
  observed_y = rep(TRUE, length(y))
) {
  observed_y <- as.logical(observed_y)
  if (length(observed_y) != length(y) || !any(observed_y)) {
    cli::cli_abort(
      "Internal Tweedie start error: {.code observed_y} must identify at least one response."
    )
  }
  y_start <- y[observed_y]
  X_mu_start <- X_mu[observed_y, , drop = FALSE]
  y_positive <- y_start[y_start > 0]
  zero_floor <- if (length(y_positive) > 0L) {
    max(min(y_positive) * 0.5, .Machine$double.eps)
  } else {
    0.1
  }
  log_y_start <- log(pmax(y_start, zero_floor))
  beta_mu <- tryCatch(
    stats::lm.fit(X_mu_start, log_y_start)$coefficients,
    error = function(e) rep(0, ncol(X_mu))
  )
  beta_mu[!is.finite(beta_mu)] <- 0
  eta_mu <- as.vector(X_mu %*% beta_mu)
  mu <- exp(eta_mu)
  nu0 <- 1.5
  phi0 <- stats::var(y_start) /
    mean(pmax(mu[observed_y], .Machine$double.eps)^nu0)
  if (!is.finite(phi0) || phi0 <= 0) {
    phi0 <- 0.5
  }
  sigma0 <- sqrt(min(max(phi0, 1e-4), 9))
  beta_sigma <- numeric(ncol(X_sigma))
  beta_sigma[[1L]] <- log(max(sigma0, 1e-4))
  beta_nu <- numeric(ncol(X_nu))
  beta_nu[[1L]] <- stats::qlogis(nu0 - 1)
  y_scale <- stats::sd(log_y_start)
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  log_y <- numeric(length(y))
  log_y[observed_y] <- log_y_start
  resid <- log_y - eta_mu
  mu_re_start <- gaussian_mu_re_start(
    resid,
    re_mu,
    y_scale,
    observed_y = observed_y
  )
  beta_sd_mu <- if (sd_mu$n_models > 0L) {
    gaussian_sd_mu_start(mu_re_start, sd_mu)
  } else {
    numeric()
  }
  phylo_start <- gaussian_phylo_start(resid[observed_y], phylo_mu)
  beta_sd_mu <- c(beta_sd_mu, gaussian_sd_phylo_start(y_scale, sd_phylo))
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }
  c(
    list(
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      beta_nu = beta_nu
    ),
    list(
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

tweedie_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_phylo = empty_sd_phylo_structure()
) {
  out <- gaussian_ls_map(
    re_mu = re_mu,
    sd_mu = sd_mu,
    phylo_mu = phylo_mu,
    sd_phylo = sd_phylo
  )
  out$beta_nu <- NULL
  out
}

cumulative_logit_start <- function(
  y,
  X_mu,
  n_categories,
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(length(y)),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  observed_y = rep(TRUE, length(y))
) {
  beta_mu <- rep(0, ncol(X_mu))
  names(beta_mu) <- colnames(X_mu)

  y_start <- y[observed_y]
  cumulative <- cumsum(tabulate(y_start, nbins = n_categories)) /
    length(y_start)
  cutpoints <- stats::qlogis(cumulative[-n_categories])
  theta_ord <- ordinal_raw_from_cutpoints(cutpoints)
  phylo_start <- gaussian_phylo_start(as.numeric(y_start), phylo_mu)
  mu_re_start <- gaussian_mu_re_start(
    rep(0, length(y)),
    re_mu,
    1,
    observed_y = observed_y
  )

  c(
    list(
      beta_mu = beta_mu,
      theta_ord = theta_ord
    ),
    list(
      beta_sigma = 0,
      beta_nu = 0,
      beta_zi = 0,
      beta_sd_mu = gaussian_sd_mu_start(mu_re_start, sd_mu),
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = 0,
      eta_cor_sigma = 0,
      u_sigma = 0,
      log_sd_sigma = 0,
      beta_mu1 = 0,
      beta_mu2 = 0,
      beta_sigma1 = 0,
      beta_sigma2 = 0,
      beta_rho12 = 0,
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = 0
    )
  )
}

ordinal_raw_from_cutpoints <- function(cutpoints) {
  if (length(cutpoints) == 0L) {
    return(numeric())
  }
  spacings <- diff(cutpoints)
  if (
    any(!is.finite(cutpoints)) ||
      any(!is.finite(spacings)) ||
      any(spacings <= 0)
  ) {
    cli::cli_abort(
      "Internal ordinal cutpoint starts must be finite and strictly increasing."
    )
  }
  c(cutpoints[[1L]], log(spacings))
}

ordinal_cutpoints_from_raw <- function(theta_ord) {
  if (length(theta_ord) == 0L) {
    return(numeric())
  }
  out <- numeric(length(theta_ord))
  out[[1L]] <- theta_ord[[1L]]
  if (length(theta_ord) > 1L) {
    for (j in 2:length(theta_ord)) {
      out[[j]] <- out[[j - 1L]] + exp(theta_ord[[j]])
    }
  }
  out
}

cumulative_logit_map <- function(
  phylo_mu = empty_phylo_mu_structure(),
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  has_disc = FALSE
) {
  out <- list(
    beta_sigma = factor(NA),
    beta_nu = factor(NA),
    beta_zi = factor(NA),
    beta_mu1 = factor(NA),
    beta_mu2 = factor(NA),
    beta_sigma1 = factor(NA),
    beta_sigma2 = factor(NA),
    beta_rho12 = factor(NA),
    eta_cor_mu_sigma = factor(NA),
    eta_cor_sigma = factor(NA),
    u_sigma = factor(NA),
    log_sd_sigma = factor(NA),
    eta_cor_phylo = factor(NA)
  )
  if (has_disc) {
    out$beta_sigma <- NULL
  }
  if (re_mu$n_re == 0L) {
    out$u_mu <- factor(NA)
    out$log_sd_mu <- factor(NA)
  }
  if (re_mu$n_re > 0L && sd_mu$n_models > 0L) {
    log_sd_map <- seq_len(re_mu$n_terms)
    log_sd_map[unname(sd_mu$target_coef)] <- NA_integer_
    out$log_sd_mu <- factor(log_sd_map)
  }
  if (sd_mu$n_models == 0L) {
    out$beta_sd_mu <- factor(NA)
  }
  if (re_mu$n_cors == 0L) {
    out$eta_cor_mu <- factor(NA)
  }
  if (!isTRUE(phylo_mu$has)) {
    out <- c(
      out,
      list(
        u_phylo = factor(NA),
        log_sd_phylo = factor(NA)
      )
    )
  }
  out
}

gaussian_phylo_start <- function(y, phylo_mu) {
  if (!isTRUE(phylo_mu$has)) {
    return(list(u_phylo = 0, log_sd_phylo = 0))
  }
  y_scale <- stats::sd(y)
  if (!is.finite(y_scale) || y_scale <= 0) {
    y_scale <- 1
  }
  q <- structured_mu_q(phylo_mu)
  endpoint_scale <- ifelse(
    sub("[0-9]+$", "", phylo_mu_endpoint_dpars(phylo_mu)) == "sigma",
    0.2,
    0.25 * y_scale
  )
  list(
    u_phylo = rep(0, q * phylo_mu$n_re),
    log_sd_phylo = log(pmax(endpoint_scale, 1e-4))
  )
}

gaussian_sd_phylo_start <- function(y_scale, sd_phylo) {
  if (sd_phylo$n_models == 0L) {
    return(numeric())
  }
  out <- numeric(ncol(sd_phylo$X))
  for (dpar in sd_phylo$dpars) {
    target <- sd_phylo$target_dpar[[dpar]]
    scale <- if (!is.null(names(y_scale)) && target %in% names(y_scale)) {
      y_scale[[target]]
    } else {
      y_scale[[1L]]
    }
    if (!is.finite(scale) || scale <= 0) {
      scale <- 1
    }
    coef_index <- sd_phylo$coef_index[[dpar]]
    intercept <- match(
      "(Intercept)",
      sd_phylo$coef_names_list[[dpar]],
      nomatch = 0L
    )
    if (intercept > 0L) {
      out[[coef_index[[intercept]]]] <- log(max(0.25 * scale, 1e-4))
    }
  }
  names(out) <- colnames(sd_phylo$X)
  out
}

biv_gaussian_phylo_start <- function(phylo_mu, y_scale) {
  if (!isTRUE(phylo_mu$has)) {
    return(list(
      u_phylo = 0,
      log_sd_phylo = 0,
      eta_cor_phylo = 0,
      theta_phylo = 0
    ))
  }
  q <- phylo_mu$q
  y_scale[!is.finite(y_scale) | y_scale <= 0] <- 1
  endpoint_scale <- vapply(
    phylo_mu_endpoint_dpars(phylo_mu),
    function(dpar) {
      family <- sub("[0-9]+$", "", dpar)
      if (identical(family, "sigma")) {
        return(0.2)
      }
      response <- suppressWarnings(as.integer(sub("^mu", "", dpar)))
      if (is.na(response) || response < 1L || response > length(y_scale)) {
        response <- 1L
      }
      y_scale[[response]]
    },
    numeric(1L)
  )
  list(
    u_phylo = rep(0, q * phylo_mu$n_re),
    log_sd_phylo = log(pmax(0.25 * endpoint_scale, 1e-4)),
    eta_cor_phylo = 0,
    theta_phylo = if (q > 2L) {
      rep(0, phylo_mu_theta_count(phylo_mu))
    } else {
      0
    }
  )
}

gaussian_mu_re_start <- function(
  resid,
  re_mu,
  y_scale,
  observed_y = rep(TRUE, length(resid))
) {
  if (re_mu$n_re == 0L) {
    return(list(u_mu = 0, log_sd_mu = 0, eta_cor_mu = 0))
  }

  log_sd_mu <- numeric(re_mu$n_terms)
  observed_y <- as.logical(observed_y)
  for (k in seq_len(re_mu$n_terms)) {
    design_value <- re_mu$value[observed_y, k]
    group <- re_mu$index[observed_y, k]
    resid_observed <- resid[observed_y]
    if (isTRUE(all.equal(design_value, rep(1, length(design_value))))) {
      group_est <- stats::aggregate(
        resid_observed,
        by = list(group = group),
        FUN = mean
      )$x
    } else {
      moment <- stats::aggregate(
        cbind(num = design_value * resid_observed, den = design_value^2),
        by = list(group = group),
        FUN = sum
      )
      group_est <- ifelse(
        moment$den > sqrt(.Machine$double.eps),
        moment$num / moment$den,
        NA_real_
      )
      group_est <- group_est[is.finite(group_est)]
    }
    sd0 <- stats::sd(group_est)
    if (!is.finite(sd0) || sd0 <= 0) {
      sd0 <- 0.25 * y_scale
    }
    if (!is.finite(sd0) || sd0 <= 0) {
      sd0 <- 0.25
    }
    log_sd_mu[[k]] <- log(max(sd0, 1e-4))
  }

  list(
    u_mu = rep(0, re_mu$n_re),
    log_sd_mu = log_sd_mu,
    eta_cor_mu = rep(0, max(1L, re_mu$n_cors))
  )
}

gaussian_sigma_re_start <- function(re_sigma) {
  if (re_sigma$n_re == 0L) {
    return(list(u_sigma = 0, log_sd_sigma = 0, eta_cor_sigma = 0))
  }
  list(
    u_sigma = rep(0, re_sigma$n_re),
    log_sd_sigma = rep(log(0.2), re_sigma$n_terms),
    eta_cor_sigma = rep(0, max(1L, re_sigma$n_cors))
  )
}

gaussian_sd_mu_re_cov_start <- function(re_cov_start, registry, sd_mu) {
  out <- numeric(ncol(sd_mu$X))
  qgt2 <- qgt2_covariance_members(registry)
  for (dpar in sd_mu$dpars) {
    member <- which(qgt2$source_term_id0 == sd_mu$target_coef[[dpar]] - 1L)
    out[[sd_mu$coef_index[[dpar]][[1L]]]] <-
      re_cov_start$log_sd_re_cov[[member]]
  }
  names(out) <- colnames(sd_mu$X)
  out
}

gaussian_sd_mu_start <- function(mu_re_start, sd_mu) {
  if (sd_mu$n_models == 0L) {
    return(0)
  }
  out <- numeric(ncol(sd_mu$X))
  for (dpar in sd_mu$dpars) {
    coef_index <- sd_mu$coef_index[[dpar]]
    out[[coef_index[[1L]]]] <- mu_re_start$log_sd_mu[[sd_mu$target_coef[[
      dpar
    ]]]]
  }
  names(out) <- colnames(sd_mu$X)
  out
}

biv_gaussian_start <- function(
  y1,
  y2,
  X_mu1,
  X_mu2,
  X_sigma1,
  X_sigma2,
  X_rho12,
  V_known_diag = rep(0, 2L * length(y1)),
  re_mu = empty_random_mu_structure(length(y1)),
  re_sigma = empty_random_sigma_structure(length(y1)),
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  re_cov_blocks = empty_labelled_covariance_block_registry(),
  observed_y1 = rep(TRUE, length(y1)),
  observed_y2 = rep(TRUE, length(y2))
) {
  observed_y1 <- as.logical(observed_y1)
  observed_y2 <- as.logical(observed_y2)
  if (length(observed_y1) != length(y1) || length(observed_y2) != length(y2)) {
    cli::cli_abort(
      "Internal bivariate Gaussian start error: response-mask lengths do not match response lengths."
    )
  }
  if (!any(observed_y1) || !any(observed_y2)) {
    cli::cli_abort(
      "Each bivariate Gaussian response needs at least one observed value for starting values."
    )
  }

  fit1 <- stats::lm.fit(
    x = X_mu1[observed_y1, , drop = FALSE],
    y = y1[observed_y1]
  )
  fit2 <- stats::lm.fit(
    x = X_mu2[observed_y2, , drop = FALSE],
    y = y2[observed_y2]
  )
  beta_mu1 <- fit1$coefficients
  beta_mu2 <- fit2$coefficients
  beta_mu1[is.na(beta_mu1)] <- 0
  beta_mu2[is.na(beta_mu2)] <- 0

  resid1 <- y1 - as.vector(X_mu1 %*% beta_mu1)
  resid2 <- y2 - as.vector(X_mu2 %*% beta_mu2)
  resid1[!observed_y1] <- 0
  resid2[!observed_y2] <- 0
  V1 <- V_known_diag[seq.int(1L, by = 2L, length.out = length(y1))]
  V2 <- V_known_diag[seq.int(2L, by = 2L, length.out = length(y1))]
  sigma_floor <- 1e-4
  # Between-study variance start per endpoint: use variance-weighted DL when this
  # is a meta-analysis (positive known V, no location random effects) and fall
  # back to the median(V) moment start otherwise (issue #710.3).
  no_location_re <- re_mu$n_re == 0L
  tau2_1_fallback <- max(
    stats::var(resid1[observed_y1]) -
      stats::median(V1[observed_y1], na.rm = TRUE),
    sigma_floor^2
  )
  tau2_2_fallback <- max(
    stats::var(resid2[observed_y2]) -
      stats::median(V2[observed_y2], na.rm = TRUE),
    sigma_floor^2
  )
  sigma1 <- sqrt(
    if (no_location_re && any(V1[observed_y1] > 0)) {
      max(
        meta_dl_tau2_start(
          resid1[observed_y1],
          V1[observed_y1],
          tau2_1_fallback
        ),
        sigma_floor^2
      )
    } else {
      tau2_1_fallback
    }
  )
  sigma2 <- sqrt(
    if (no_location_re && any(V2[observed_y2] > 0)) {
      max(
        meta_dl_tau2_start(
          resid2[observed_y2],
          V2[observed_y2],
          tau2_2_fallback
        ),
        sigma_floor^2
      )
    } else {
      tau2_2_fallback
    }
  )
  if (!is.finite(sigma1) || sigma1 <= 0) {
    sigma1 <- stats::sd(y1[observed_y1])
  }
  if (!is.finite(sigma2) || sigma2 <= 0) {
    sigma2 <- stats::sd(y2[observed_y2])
  }
  if (!is.finite(sigma1) || sigma1 <= 0) {
    sigma1 <- 1
  }
  if (!is.finite(sigma2) || sigma2 <= 0) {
    sigma2 <- 1
  }

  complete_pairs <- observed_y1 & observed_y2
  rho <- if (sum(complete_pairs) >= 2L) {
    stats::cor(resid1[complete_pairs], resid2[complete_pairs])
  } else {
    0
  }
  if (!is.finite(rho)) {
    rho <- 0
  }
  rho <- max(min(rho, 0.8), -0.8)

  # Named at build time (2026-09-03, N3) so the generic `fixef:rho12:<column>`
  # public start label already reaches `beta_rho12` via
  # `drm_resolve_public_start_target()`'s existing `fixef:` branch -- the same
  # mechanism `beta_mu1`/`beta_mu2`/`beta_sigma1`/`beta_sigma2` already use
  # (their names come from `lm.fit()`/`gaussian_sigma_fixed_start()` instead).
  beta_rho12 <- stats::setNames(numeric(ncol(X_rho12)), colnames(X_rho12))
  beta_sigma1 <- gaussian_sigma_fixed_start(
    resid = resid1,
    X_sigma = X_sigma1,
    sigma0 = sigma1,
    sigma_floor = sigma_floor,
    observed_y = observed_y1
  )
  beta_sigma2 <- gaussian_sigma_fixed_start(
    resid = resid2,
    X_sigma = X_sigma2,
    sigma0 = sigma2,
    sigma_floor = sigma_floor,
    observed_y = observed_y2
  )
  beta_rho12[1L] <- atanh(rho)

  y1_scale <- stats::sd(resid1[observed_y1])
  y2_scale <- stats::sd(resid2[observed_y2])
  if (!is.finite(y1_scale) || y1_scale <= 0) {
    y1_scale <- sigma1
  }
  if (!is.finite(y2_scale) || y2_scale <= 0) {
    y2_scale <- sigma2
  }
  if (!is.finite(y1_scale) || y1_scale <= 0) {
    y1_scale <- 1
  }
  if (!is.finite(y2_scale) || y2_scale <= 0) {
    y2_scale <- 1
  }
  mu_re_start <- biv_gaussian_mu_re_start(re_mu, c(y1_scale, y2_scale))
  beta_sd_mu <- c(
    if (sd_mu$n_models > 0L) {
      gaussian_sd_mu_start(mu_re_start, sd_mu)
    },
    gaussian_sd_phylo_start(c(mu1 = y1_scale, mu2 = y2_scale), sd_phylo)
  )
  if (length(beta_sd_mu) == 0L) {
    beta_sd_mu <- 0
  }
  sigma_re_start <- gaussian_sigma_re_start(re_sigma)
  re_cov_start <- covariance_block_re_start(
    re_cov_blocks,
    c(y1_scale, y2_scale)
  )
  phylo_start <- biv_gaussian_phylo_start(phylo_mu, c(y1_scale, y2_scale))

  c(
    list(
      beta_mu = 0,
      beta_sigma = 0,
      beta_nu = 0,
      beta_zi = 0,
      theta_ord = 0,
      beta_sd_mu = beta_sd_mu,
      u_mu = mu_re_start$u_mu,
      log_sd_mu = mu_re_start$log_sd_mu,
      eta_cor_mu = mu_re_start$eta_cor_mu,
      eta_cor_mu_sigma = rep(0, max(1L, re_mu_sigma$n_cors)),
      eta_cor_sigma = sigma_re_start$eta_cor_sigma,
      u_sigma = sigma_re_start$u_sigma,
      log_sd_sigma = sigma_re_start$log_sd_sigma,
      u_re_cov = re_cov_start$u_re_cov,
      log_sd_re_cov = re_cov_start$log_sd_re_cov,
      theta_re_cov = re_cov_start$theta_re_cov
    ),
    list(
      beta_mu1 = beta_mu1,
      beta_mu2 = beta_mu2,
      beta_sigma1 = beta_sigma1,
      beta_sigma2 = beta_sigma2,
      beta_rho12 = beta_rho12,
      beta_cor_mu = rep(
        0,
        if (re_mu$cor_model$n_models > 0L) ncol(re_mu$cor_model$X) else 1L
      )
    ),
    list(
      u_phylo = phylo_start$u_phylo,
      log_sd_phylo = phylo_start$log_sd_phylo,
      eta_cor_phylo = phylo_start$eta_cor_phylo,
      theta_phylo = phylo_start$theta_phylo
    )
  )
}

biv_gaussian_mu_re_start <- function(re_mu, y_scale) {
  if (re_mu$n_re == 0L) {
    return(list(u_mu = 0, log_sd_mu = 0, eta_cor_mu = 0))
  }
  dpar_index <- match(re_mu$dpars, c("mu1", "mu2"))
  log_sd_mu <- log(pmax(0.25 * y_scale[dpar_index], 1e-4))
  list(
    u_mu = rep(0, re_mu$n_re),
    log_sd_mu = log_sd_mu,
    eta_cor_mu = rep(0, max(1L, re_mu$n_cors))
  )
}

gaussian_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  re_sigma = empty_random_sigma_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  sd_phylo = empty_sd_phylo_structure(),
  sd_sigma = empty_sd_mu_structure(re_sigma$n_re),
  temporal_mu = empty_temporal_mu_structure()
) {
  out <- list(
    beta_mu1 = factor(NA),
    beta_mu2 = factor(NA),
    beta_sigma1 = factor(NA),
    beta_sigma2 = factor(NA),
    beta_rho12 = factor(NA),
    beta_cor_mu = factor(NA),
    beta_nu = factor(NA),
    beta_zi = factor(NA),
    theta_ord = factor(NA)
  )
  if (!isTRUE(phylo_mu$has)) {
    out$u_phylo <- factor(NA)
    out$log_sd_phylo <- factor(NA)
  }
  if (!isTRUE(temporal_mu$has)) {
    out$u_temporal <- factor(NA)
    out$log_sd_temporal <- factor(NA)
    out$theta_temporal <- factor(NA)
  }
  if (isTRUE(temporal_mu$has) && identical(temporal_mu$structure, "homtoep")) {
    # Homogeneous Toeplitz is a direct marginal covariance. Its total SD is
    # beta_sigma; latent states and a second temporal SD would recreate the
    # residual/process non-identifiability that this route avoids.
    out$u_temporal <- factor(rep(NA, temporal_mu$n_re))
    out$log_sd_temporal <- factor(NA)
  }
  if (isTRUE(phylo_mu$has) && sd_phylo$n_models > 0L) {
    out$log_sd_phylo <- factor(rep(NA_integer_, length(
      phylo_mu_endpoint_dpars(phylo_mu)
    )))
  }
  if (
    !phylo_mu_has_cross_dpar(phylo_mu) &&
      !phylo_mu_has_labelled_mu_intercept_slope_q2(phylo_mu)
  ) {
    out$eta_cor_phylo <- factor(NA)
  }
  if (re_mu$n_re == 0L) {
    out$u_mu <- factor(NA)
    out$log_sd_mu <- factor(NA)
  }
  if (re_mu$n_re > 0L && sd_mu$n_models > 0L &&
      is.null(sd_mu$re_cov_sd_row0)) {
    log_sd_map <- seq_len(re_mu$n_terms)
    log_sd_map[unname(sd_mu$target_coef)] <- NA_integer_
    out$log_sd_mu <- factor(log_sd_map)
  }
  if (re_sigma$n_re == 0L) {
    out$u_sigma <- factor(NA)
    out$log_sd_sigma <- factor(NA)
  }
  if (re_mu$n_cors == 0L) {
    out$eta_cor_mu <- factor(NA)
  }
  if (re_mu_sigma$n_cors == 0L) {
    out$eta_cor_mu_sigma <- factor(NA)
  }
  if (re_sigma$n_cors == 0L) {
    out$eta_cor_sigma <- factor(NA)
  }
  if (sd_mu$n_models == 0L && sd_phylo$n_models == 0L) {
    out$beta_sd_mu <- factor(NA)
  }
  if (sd_sigma$n_models > 0L) {
    log_sd_map <- seq_len(re_sigma$n_terms)
    log_sd_map[unname(sd_sigma$target_coef)] <- NA_integer_
    out$log_sd_sigma <- factor(log_sd_map)
    out$beta_sd_sigma <- factor(seq_len(ncol(sd_sigma$X)))
  }
  out
}

student_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  out <- gaussian_ls_map(re_mu = re_mu, phylo_mu = phylo_mu, sd_mu = sd_mu)
  out$beta_nu <- NULL
  out
}

skew_normal_ls_map <- function(
  re_mu = empty_random_mu_structure(1L),
  sd_mu = empty_sd_mu_structure(re_mu$n_re)
) {
  out <- gaussian_ls_map(re_mu = re_mu, sd_mu = sd_mu)
  out$beta_nu <- NULL
  out
}

covariance_block_re_start <- function(registry, y_scale = c(1, 1)) {
  if (
    !is.list(registry) ||
      is.null(registry$n_qgt2_re) ||
      registry$n_qgt2_re == 0L
  ) {
    return(list(
      u_re_cov = 0,
      log_sd_re_cov = 0,
      theta_re_cov = 0
    ))
  }

  member_rows <- qgt2_covariance_members(registry)
  sd0 <- vapply(
    member_rows$dpar,
    function(dpar) {
      if (grepl("^mu", dpar)) {
        response <- covariance_member_response_index(dpar)
        if (is.na(response)) {
          response <- 1L
        }
        return(pmax(0.25 * y_scale[[response]], 1e-4))
      }
      0.2
    },
    numeric(1L)
  )
  list(
    u_re_cov = rep(0, registry$n_qgt2_re),
    log_sd_re_cov = log(sd0),
    theta_re_cov = rep(0, registry$n_qgt2_theta)
  )
}

biv_gaussian_map <- function(
  re_mu = empty_random_mu_structure(1L),
  re_sigma = empty_random_sigma_structure(1L),
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  phylo_mu = empty_phylo_mu_structure(),
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  sd_phylo = empty_sd_phylo_structure()
) {
  out <- list(
    beta_mu = factor(NA),
    beta_sigma = factor(NA),
    beta_nu = factor(NA),
    beta_zi = factor(NA),
    theta_ord = factor(NA)
  )
  if (!isTRUE(phylo_mu$has)) {
    out$u_phylo <- factor(NA)
    out$log_sd_phylo <- factor(NA)
    out$eta_cor_phylo <- factor(NA)
    out$theta_phylo <- factor(NA)
  } else if (corpair_model_is_phylogenetic(re_mu$cor_model)) {
    out$eta_cor_phylo <- factor(NA)
    out$theta_phylo <- factor(NA)
  } else if (phylo_mu$q > 2L) {
    out$eta_cor_phylo <- factor(NA)
  } else if (sd_phylo$n_models > 0L) {
    out$theta_phylo <- factor(NA)
    log_sd_map <- seq_len(length(phylo_mu_dpars(phylo_mu)))
    log_sd_map[unname(sd_phylo$target_endpoint)] <- NA_integer_
    out$log_sd_phylo <- factor(log_sd_map)
  } else {
    out$theta_phylo <- factor(NA)
  }
  if (re_mu$n_re == 0L) {
    out$u_mu <- factor(NA)
    out$log_sd_mu <- factor(NA)
  }
  if (re_mu$n_re > 0L && sd_mu$n_models > 0L) {
    log_sd_map <- seq_len(re_mu$n_terms)
    log_sd_map[unname(sd_mu$target_coef)] <- NA_integer_
    out$log_sd_mu <- factor(log_sd_map)
  }
  if (re_mu$n_cors == 0L) {
    out$eta_cor_mu <- factor(NA)
  }
  if (re_mu$cor_model$n_models == 0L) {
    out$beta_cor_mu <- factor(NA)
  } else {
    out$eta_cor_mu <- factor(NA)
  }
  if (re_mu_sigma$n_cors == 0L) {
    out$eta_cor_mu_sigma <- factor(NA)
  }
  if (re_sigma$n_re == 0L) {
    out$u_sigma <- factor(NA)
    out$log_sd_sigma <- factor(NA)
  }
  if (re_sigma$n_cors == 0L) {
    out$eta_cor_sigma <- factor(NA)
  }
  if (sd_mu$n_models == 0L && sd_phylo$n_models == 0L) {
    out$beta_sd_mu <- factor(NA)
  }
  out
}

add_covariance_block_tmb_data <- function(tmb_data, spec) {
  tmb_data$observed_y <- drm_tmb_observed_y(spec)
  tmb_data$observed_y1 <- drm_tmb_observed_y1(spec)
  tmb_data$observed_y2 <- drm_tmb_observed_y2(spec)
  cov_blocks <- if (is.list(spec$random)) {
    spec$random$covariance_blocks
  } else {
    NULL
  }
  cov_tmb_data <- if (is.list(cov_blocks) && !is.null(cov_blocks$tmb_data)) {
    cov_blocks$tmb_data
  } else {
    empty_labelled_covariance_block_tmb_data()
  }
  if (is.list(spec$random_scale$mu) &&
      is.matrix(spec$random_scale$mu$re_cov_sd_row0)) {
    cov_tmb_data$re_cov_member_sd_row <- spec$random_scale$mu$re_cov_sd_row0
  }
  c(
    tmb_data,
    structured_mu_tmb_data(spec),
    structured_mu2_tmb_data(spec),
    structured_mu2_sd_tmb_data(spec),
    temporal_mu_tmb_data(spec),
    drm_sparse_fixed_tmb_data(spec),
    drm_gaussian_aggregation_tmb_data(spec),
    drm_tmb_missing_predictor_data(spec),
    zero_one_beta_atom_tmb_data(spec),
    cov_tmb_data,
    list(
      has_phylo_mu_q2_covariance = as.integer(
        (
          spec$model_type %in% c("nbinom2", "poisson") ||
            (identical(spec$model_type, "binomial") &&
              spec$random_scale$phylo$n_models > 0L) ||
            (identical(spec$model_type, "gaussian") &&
              spec$random_scale$phylo$n_models > 0L) ||
            (identical(spec$model_type, "gamma") &&
              spec$random_scale$phylo$n_models > 0L)
        ) &&
          phylo_mu_has_labelled_mu_intercept_slope_q2(
            spec$structured$phylo_mu
          )
      ),
      penalize_phylo = 0L,
      phylo_sd_penalty_rate = numeric(0),
      phylo_cor_penalty_sd = numeric(0),
      use_logsigma_clamp = 1L,
      logsigma_clamp = c(-12, 12, 3),
      qgt2_corr_parameterization = drm_qgt2_corr_parameterization()
    )
  )
}

# Predictor-dependent SD design for the scoped second node-indexed field.
# Its coefficient block follows ordinary and primary structured SD columns in
# beta_sd_mu; inert placeholders keep the shared TMB data signature stable.
structured_mu2_sd_tmb_data <- function(spec) {
  sd2 <- if (is.list(spec$random_scale)) spec$random_scale$phylo2 else NULL
  dummy <- matrix(0, nrow = 1L, ncol = 1L)
  active <- is.list(sd2) && isTRUE(sd2$n_models > 0L)
  list(
    X_sd_phylo2 = if (active) sd2$X else dummy,
    has_sd_phylo2_model = as.integer(active),
    phylo_mu2_sd_row = if (active) sd2$observation_sd_row0 else 0L,
    sd_phylo2_beta_offset = if (active) {
      sd_phylo_beta_offset(spec) + ncol(spec$random_scale$phylo$X)
    } else {
      0L
    }
  )
}

# Supplied for every model so the shared TMB signature remains stable.  Only
# the deliberately narrow zero-one-beta atom q1 gates ever set these fields
# live; all other model types receive inert placeholders.
zero_one_beta_atom_tmb_data <- function(spec) {
  if (identical(spec$model_type, "zero_one_beta")) {
    return(list())
  }
  re_zoi <- empty_random_zoi_structure(length(spec$y))
  re_coi <- empty_random_zoi_structure(length(spec$y))
  list(
    n_zoi_re_terms = re_zoi$n_terms,
    zoi_re_index = re_zoi$index0,
    zoi_re_value = re_zoi$value,
    zoi_re_term = re_zoi$term_id0,
    n_coi_re_terms = re_coi$n_terms,
    coi_re_index = re_coi$index0,
    coi_re_value = re_coi$value,
    coi_re_term = re_coi$term_id0
  )
}

# TMB data for the scoped second structured location field. Supplied globally
# (not per model branch) so the shared C++ signature always has the fields; when
# `phylo_mu2` is empty the fields are inert placeholders. The field is always a
# q = 1 intercept-only GMRF with its OWN group precision `Q_phylo2`.
structured_mu2_tmb_data <- function(spec) {
  phylo_mu2 <- if (is.list(spec$structured)) {
    spec$structured$phylo_mu2
  } else {
    NULL
  }
  dummy_sparse <- Matrix::sparseMatrix(
    i = integer(0),
    j = integer(0),
    x = numeric(0),
    dims = c(1L, 1L)
  )
  if (
    !is.list(phylo_mu2) ||
      !isTRUE(phylo_mu2$has) ||
      !is.matrix(phylo_mu2$value) ||
      nrow(phylo_mu2$value) == 0L
  ) {
    return(list(
      has_phylo_mu2 = 0L,
      phylo_mu2_node_index = 0L,
      phylo_mu2_value = matrix(0, nrow = 1L, ncol = 1L),
      Q_phylo2 = dummy_sparse,
      log_det_Q_phylo2 = 0
    ))
  }
  list(
    has_phylo_mu2 = 1L,
    phylo_mu2_node_index = phylo_mu2$observation_node_index0,
    phylo_mu2_value = phylo_mu2$value,
    Q_phylo2 = phylo_mu2$precision$precision,
    log_det_Q_phylo2 = phylo_mu2$precision$log_det_precision
  )
}

drm_qgt2_corr_parameterization <- function(
  value = getOption("drmTMB.internal.qgt2_corr_parameterization", 0L)
) {
  if (
    is.null(value) ||
      identical(value, FALSE) ||
      identical(value, 0L) ||
      identical(value, 0) ||
      identical(value, "0") ||
      identical(value, "unstructured")
  ) {
    return(0L)
  }
  if (
    identical(value, TRUE) ||
      identical(value, 1L) ||
      identical(value, 1) ||
      identical(value, "1") ||
      identical(value, "partial_cholesky")
  ) {
    return(1L)
  }
  cli::cli_abort(c(
    "Invalid internal q>2 correlation parameterization.",
    "i" = "Use {.val unstructured} or {.val partial_cholesky}.",
    "i" = "This is an internal diagnostic option, not a public control surface."
  ))
}

structured_mu_tmb_data <- function(spec) {
  phylo_mu <- if (is.list(spec$structured)) {
    spec$structured$phylo_mu
  } else {
    NULL
  }
  q <- if (is.list(phylo_mu) && isTRUE(phylo_mu$has)) {
    structured_mu_q(phylo_mu)
  } else {
    0L
  }
  phylo_mu_block_id <- if (q > 0L) {
    phylo_mu_block_ids(phylo_mu) - 1L
  } else {
    0L
  }
  phylo_mu_dpar <- if (q > 0L) {
    phylo_mu_dpar_codes(phylo_mu)
  } else {
    0L
  }
  phylo_mu_response <- if (q > 0L) {
    phylo_mu_response_codes(phylo_mu)
  } else {
    0L
  }
  n_phylo_mu_blocks <- if (q > 0L) {
    phylo_mu_n_blocks(phylo_mu)
  } else {
    0L
  }
  if (
    is.list(phylo_mu) &&
      isTRUE(phylo_mu$has) &&
      is.matrix(phylo_mu$value) &&
      nrow(phylo_mu$value) > 0L
  ) {
    return(list(
      phylo_mu_value = phylo_mu$value,
      phylo_mu_block_id = phylo_mu_block_id,
      phylo_mu_dpar = phylo_mu_dpar,
      phylo_mu_response = phylo_mu_response,
      phylo_mu_n_blocks = n_phylo_mu_blocks
    ))
  }
  list(
    phylo_mu_value = matrix(0, nrow = 1L, ncol = 1L),
    phylo_mu_block_id = 0L,
    phylo_mu_dpar = 0L,
    phylo_mu_response = 0L,
    phylo_mu_n_blocks = 0L
  )
}

add_covariance_probe_parameter <- function(spec) {
  has_qgt2_re_cov <- is.list(spec$random) &&
    is.list(spec$random$covariance_blocks) &&
    isTRUE(spec$random$covariance_blocks$n_qgt2_re > 0L)
  has_qgt2_phylo_cov <- is.list(spec$structured) &&
    is.list(spec$structured$phylo_mu) &&
    isTRUE(spec$structured$phylo_mu$has) &&
    isTRUE(spec$structured$phylo_mu$q > 2L) &&
    !identical(
      phylo_mu_covariance_mode(spec$structured$phylo_mu),
      "scalar"
    )
  has_cor_mu_model <- is.list(spec$random) &&
    is.list(spec$random$mu) &&
    is.list(spec$random$mu$cor_model) &&
    isTRUE(spec$random$mu$cor_model$n_models > 0L)
  has_mi <- is.list(spec$missing_predictor) &&
    isTRUE(spec$missing_predictor$enabled)
  has_gaussian_mi <- has_mi &&
    identical(spec$missing_predictor$family, "gaussian")
  has_sigma_mi <- has_mi &&
    spec$missing_predictor$family %in%
      c(
        "gaussian",
        "beta",
        "zero_one_beta",
        "beta_binomial",
        "lognormal",
        "gamma",
        "nbinom2",
        "truncated_nbinom2",
        "tweedie"
      )
  has_zero_one_beta_mi <- has_mi &&
    identical(spec$missing_predictor$family, "zero_one_beta")
  has_mi_group <- has_mi &&
    is.list(spec$missing_predictor$random) &&
    isTRUE(spec$missing_predictor$random$enabled)
  has_mi_struct <- has_mi &&
    is.list(spec$missing_predictor$structured) &&
    isTRUE(spec$missing_predictor$structured$enabled)
  has_temporal_mu <- is.list(spec$structured) &&
    is.list(spec$structured$temporal_mu) &&
    isTRUE(spec$structured$temporal_mu$has)
  if (is.null(spec$start$u_re_cov)) {
    spec$start$u_re_cov <- 0
  }
  if (is.null(spec$start$log_sd_re_cov)) {
    spec$start$log_sd_re_cov <- 0
  }
  if (is.null(spec$start$theta_re_cov)) {
    spec$start$theta_re_cov <- 0
  }
  if (is.null(spec$start$beta_cor_mu)) {
    spec$start$beta_cor_mu <- 0
  }
  if (is.null(spec$start$beta_zoi)) {
    spec$start$beta_zoi <- 0
  }
  if (is.null(spec$start$beta_coi)) {
    spec$start$beta_coi <- 0
  }
  if (is.null(spec$start$u_temporal)) {
    spec$start$u_temporal <- 0
  }
  if (is.null(spec$start$log_sd_temporal)) {
    spec$start$log_sd_temporal <- 0
  }
  if (is.null(spec$start$theta_temporal)) {
    spec$start$theta_temporal <- 0
  }
  if (is.null(spec$map)) {
    spec$map <- list()
  }
  if (is.null(spec$map$beta_cor_mu) && !has_cor_mu_model) {
    spec$map$beta_cor_mu <- factor(NA)
  }
  if (is.null(spec$map$u_temporal) && !has_temporal_mu) {
    spec$map$u_temporal <- factor(NA)
  }
  if (is.null(spec$map$log_sd_temporal) && !has_temporal_mu) {
    spec$map$log_sd_temporal <- factor(NA)
  }
  if (is.null(spec$map$theta_temporal) && !has_temporal_mu) {
    spec$map$theta_temporal <- factor(NA)
  }
  if (
    is.null(spec$map$beta_zoi) &&
      !identical(spec$model_type, "zero_one_beta") &&
      !has_zero_one_beta_mi
  ) {
    spec$map$beta_zoi <- factor(NA)
  }
  if (
    is.null(spec$map$beta_coi) &&
      !identical(spec$model_type, "zero_one_beta") &&
      !has_zero_one_beta_mi
  ) {
    spec$map$beta_coi <- factor(NA)
  }
  if (is.null(spec$map$u_re_cov) && !has_qgt2_re_cov) {
    spec$map$u_re_cov <- factor(NA)
  }
  if (is.null(spec$map$log_sd_re_cov) && !has_qgt2_re_cov) {
    spec$map$log_sd_re_cov <- factor(NA)
  }
  if (is.null(spec$map$theta_re_cov) && !has_qgt2_re_cov) {
    spec$map$theta_re_cov <- factor(NA)
  }
  if (is.null(spec$start$u_re_cov_probe)) {
    spec$start$u_re_cov_probe <- 0
  }
  if (is.null(spec$map$u_re_cov_probe)) {
    spec$map$u_re_cov_probe <- factor(NA)
  }
  if (is.null(spec$start$theta_phylo)) {
    spec$start$theta_phylo <- 0
  }
  if (is.null(spec$map$theta_phylo) && !has_qgt2_phylo_cov) {
    spec$map$theta_phylo <- factor(NA)
  }
  if (is.null(spec$start$beta_mi)) {
    spec$start$beta_mi <- 0
  }
  if (is.null(spec$start$log_sigma_mi)) {
    spec$start$log_sigma_mi <- 0
  }
  if (is.null(spec$start$x_miss)) {
    spec$start$x_miss <- 0
  }
  if (is.null(spec$start$u_mi_group)) {
    spec$start$u_mi_group <- 0
  }
  if (is.null(spec$start$log_sd_mi_group)) {
    spec$start$log_sd_mi_group <- 0
  }
  if (is.null(spec$start$u_mi_struct)) {
    spec$start$u_mi_struct <- 0
  }
  if (is.null(spec$start$log_sd_mi_struct)) {
    spec$start$log_sd_mi_struct <- 0
  }
  if (is.null(spec$map$beta_mi) && !has_mi) {
    spec$map$beta_mi <- factor(NA)
  }
  if (is.null(spec$map$log_sigma_mi) && !has_sigma_mi) {
    spec$map$log_sigma_mi <- factor(NA)
  }
  if (is.null(spec$map$x_miss) && !has_gaussian_mi) {
    spec$map$x_miss <- factor(NA)
  }
  if (is.null(spec$map$u_mi_group) && !has_mi_group) {
    spec$map$u_mi_group <- factor(NA)
  }
  if (is.null(spec$map$log_sd_mi_group) && !has_mi_group) {
    spec$map$log_sd_mi_group <- factor(NA)
  }
  if (is.null(spec$map$u_mi_struct) && !has_mi_struct) {
    spec$map$u_mi_struct <- factor(NA)
  }
  if (is.null(spec$map$log_sd_mi_struct) && !has_mi_struct) {
    spec$map$log_sd_mi_struct <- factor(NA)
  }
  has_mi2 <- is.list(spec$missing_predictor2) &&
    isTRUE(spec$missing_predictor2$enabled)
  if (is.null(spec$start$beta_mi2)) {
    spec$start$beta_mi2 <- 0
  }
  if (is.null(spec$start$log_sigma_mi2)) {
    spec$start$log_sigma_mi2 <- 0
  }
  if (is.null(spec$start$x_miss2)) {
    spec$start$x_miss2 <- 0
  }
  if (is.null(spec$map$beta_mi2) && !has_mi2) {
    spec$map$beta_mi2 <- factor(NA)
  }
  if (is.null(spec$map$log_sigma_mi2) && !has_mi2) {
    spec$map$log_sigma_mi2 <- factor(NA)
  }
  if (is.null(spec$map$x_miss2) && !has_mi2) {
    spec$map$x_miss2 <- factor(NA)
  }
  # Scoped second structured location field. Every model declares its parameters
  # so the shared C++ signature is satisfied; they are mapped off unless the
  # admitted intercept-only two-provider combo populated `phylo_mu2`.
  has_phylo_mu2 <- is.list(spec$structured) &&
    is.list(spec$structured$phylo_mu2) &&
    isTRUE(spec$structured$phylo_mu2$has)
  has_mesh_spatial_mu <- is.list(spec$structured) &&
    is.list(spec$structured$mesh_spatial_mu) &&
    isTRUE(spec$structured$mesh_spatial_mu$has)
  if (has_phylo_mu2 && has_mesh_spatial_mu) {
    cli::cli_abort("Internal error: mesh and second node-indexed fields cannot share {.code u_phylo2}.")
  }
  if (is.null(spec$start$u_phylo2)) {
    spec$start$u_phylo2 <- 0
  }
  if (is.null(spec$start$log_sd_phylo2)) {
    spec$start$log_sd_phylo2 <- 0
  }
  if (is.null(spec$map$u_phylo2) && !has_phylo_mu2 && !has_mesh_spatial_mu) {
    spec$map$u_phylo2 <- factor(NA)
  }
  if (is.null(spec$map$log_sd_phylo2) && !has_phylo_mu2 && !has_mesh_spatial_mu) {
    spec$map$log_sd_phylo2 <- factor(NA)
  }
  spec
}

corpair_model_is_group <- function(model) {
  is.list(model) &&
    isTRUE(model$n_models > 0L) &&
    identical(model$level, "group")
}

corpair_model_is_phylogenetic <- function(model) {
  is.list(model) &&
    isTRUE(model$n_models > 0L) &&
    identical(model$level, "phylogenetic")
}

corpair_model_level_id <- function(model) {
  if (corpair_model_is_group(model)) {
    return(1L)
  }
  if (corpair_model_is_phylogenetic(model)) {
    return(2L)
  }
  0L
}

tmb_data_assemble <- function(defaults, ...) {
  parts <- list(...)
  part_names <- names(parts)
  if (is.null(part_names)) {
    part_names <- rep("", length(parts))
  }
  out <- defaults
  for (i in seq_along(parts)) {
    if (nzchar(part_names[[i]])) {
      out[part_names[[i]]] <- list(parts[[i]])
    } else {
      for (field in names(parts[[i]])) {
        out[field] <- list(parts[[i]][[field]])
      }
    }
  }
  out
}

make_tmb_data_core <- function(spec) {
  dummy_matrix <- matrix(0, nrow = 1, ncol = 1)
  dummy_sparse <- Matrix::sparseMatrix(
    i = integer(0),
    j = integer(0),
    x = numeric(0),
    dims = c(1L, 1L)
  )
  # Every family branch that reads `offset_mu` in the TMB template needs a
  # full-length vector, so the fallback is a zero vector rather than a length-1
  # dummy: a shorter vector size-mismatches inside Eigen at run time.
  offset_mu <- if (!is.null(spec$offset$mu)) {
    spec$offset$mu
  } else {
    rep(0, length(spec$y))
  }
  tmb_trials <- if (!is.null(spec$trials)) {
    spec$trials
  } else {
    rep(1, length(spec$y))
  }
  phylo_mu <- spec$structured$phylo_mu
  # Every field the TMB template reads, at its off/empty value. A family
  # branch below overrides only the fields it actually uses; `y`, `trials`,
  # `weights`, `offset_mu`, `V_known`, `X_mu` and `X_sigma` default to the
  # common observation-level data because they have no meaningful "off" value.
  defaults <- list(
    model_type = 0L, # always set by the branch
    # `link_code` is a global DATA_INTEGER (src/drmTMB.cpp:328), so EVERY
    # builder branch must supply it, even for families with no link choice.
    # The bivariate families once shipped without it and every bivariate fit
    # failed with "Error when reading the variable: 'link_code'".
    link_code = 0L,
    y = spec$y,
    trials = tmb_trials,
    weights = spec$weights,
    offset_mu = offset_mu,
    V_known = spec$V_known_diag,
    V_known_matrix = dummy_matrix,
    V_known_type = 0L,
    y1 = numeric(1),
    y2 = numeric(1),
    X_mu = spec$X$mu,
    X_sigma = spec$X$sigma,
    X_nu = dummy_matrix,
    X_zi = dummy_matrix,
    X_sd_mu = dummy_matrix,
    has_sd_mu_model = 0L,
    X_sd_phylo = dummy_matrix,
    report_group_sd = 0L,
    has_sd_phylo_model = 0L,
    sd_phylo_beta_offset = 0L,
    X_mu1 = dummy_matrix,
    X_mu2 = dummy_matrix,
    X_sigma1 = dummy_matrix,
    X_sigma2 = dummy_matrix,
    X_rho12 = dummy_matrix,
    X_cor_mu = dummy_matrix,
    has_cor_mu_model = 0L,
    n_mu_re_terms = 0L,
    n_mu_re_cors = 0L,
    mu_re_index = matrix(0L, nrow = 1L, ncol = 1L),
    mu_re_value = dummy_matrix,
    mu_re_term = 0L,
    mu_re_dpar = 0L,
    mu_re_pos = 0L,
    mu_re_cor_id = -1L,
    mu_re_pair_index = -1L,
    mu_re_sd_row = -1L,
    n_sigma_re_terms = 0L,
    n_sigma_re_cors = 0L,
    n_mu_sigma_re_cors = 0L,
    sigma_re_index = matrix(0L, nrow = 1L, ncol = 1L),
    sigma_re_value = dummy_matrix,
    sigma_re_term = 0L,
    sigma_re_dpar = 0L,
    sigma_re_cor_id = -1L,
    sigma_re_pair_index = -1L,
    sigma_re_cross_cor = 0L,
    sigma_re_cross_mu = 0L,
    has_phylo_mu = 0L,
    phylo_mu_sd_row = 0L,
    phylo_mu_node_index = 0L,
    Q_phylo = dummy_sparse,
    log_det_Q_phylo = 0
  )
  # Blocks shared by several families. A family that does not list a block
  # keeps the off values from `defaults` for those fields.
  mu_re_block <- list(
    X_sd_mu = spec$random_scale$mu$X,
    n_mu_re_terms = spec$random$mu$n_terms,
    mu_re_index = spec$random$mu$index0,
    mu_re_value = spec$random$mu$value,
    mu_re_term = spec$random$mu$term_id0,
    mu_re_dpar = spec$random$mu$dpar_id0,
    mu_re_pos = spec$random$mu$re_pos0,
    mu_re_cor_id = spec$random$mu$re_cor_id0,
    mu_re_pair_index = spec$random$mu$re_pair_index0,
    mu_re_sd_row = spec$random_scale$mu$re_sd_row0
  )
  sigma_re_block <- list(
    n_sigma_re_terms = spec$random$sigma$n_terms,
    sigma_re_index = spec$random$sigma$index0,
    sigma_re_value = spec$random$sigma$value,
    sigma_re_term = spec$random$sigma$term_id0,
    sigma_re_dpar = spec$random$sigma$dpar_id0,
    sigma_re_cor_id = spec$random$sigma$re_cor_id0,
    sigma_re_pair_index = spec$random$sigma$re_pair_index0
  )
  # #1048: the first binomial structured slice. These fields used to be
  # hard-coded to the empty values in the binomial copy, which silently
  # discarded a parsed phylo() term at the data-assembly step -- the builder
  # had already validated and stored it, so has_phylo_mu = 0L there was the one
  # line that turned a real structure into a no-op. A family that supports
  # phylo() must list this block; one that does not keeps the off values.
  phylo_block <- list(
    has_phylo_mu = as.integer(isTRUE(phylo_mu$has)),
    phylo_mu_node_index = if (isTRUE(phylo_mu$has)) {
      phylo_mu$observation_node_index0
    } else {
      0L
    },
    Q_phylo = if (isTRUE(phylo_mu$has)) {
      phylo_mu$precision$precision
    } else {
      dummy_sparse
    },
    log_det_Q_phylo = if (isTRUE(phylo_mu$has)) {
      phylo_mu$precision$log_det_precision
    } else {
      0
    }
  )
  if (identical(spec$model_type, "gaussian")) {
    gaussian_aggregation <- if (is.list(spec$aggregation)) {
      spec$aggregation$gaussian
    } else {
      NULL
    }
    use_gaussian_aggregation <- is.list(gaussian_aggregation) &&
      isTRUE(gaussian_aggregation$enabled)
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 1L,
      y = if (use_gaussian_aggregation) numeric(1) else spec$y,
      trials = if (use_gaussian_aggregation) numeric(1) else tmb_trials,
      weights = if (use_gaussian_aggregation) numeric(1) else spec$weights,
      V_known_matrix = if (identical(spec$V_known_type, "matrix")) {
        spec$V_known
      } else {
        dummy_matrix
      },
      V_known_type = as.integer(
        match(spec$V_known_type, c("none", "diagonal", "matrix")) - 1L
      ),
      X_mu = if (isTRUE(spec$sparse_fixed$mu) || use_gaussian_aggregation) {
        dummy_matrix
      } else {
        spec$X$mu
      },
      X_sigma = if (use_gaussian_aggregation) dummy_matrix else spec$X$sigma,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = spec$random_scale$phylo$X,
      has_sd_phylo_model = as.integer(
        spec$random_scale$phylo$n_models > 0L
      ),
      sd_phylo_beta_offset = if (spec$random_scale$mu$n_models > 0L) {
        ncol(spec$random_scale$mu$X)
      } else {
        0L
      },
      n_mu_re_cors = spec$random$mu$n_cors,
      n_sigma_re_cors = spec$random$sigma$n_cors,
      n_mu_sigma_re_cors = spec$random$mu_sigma$n_cors,
      sigma_re_cross_cor = spec$random$mu_sigma$sigma_cross_cor_id0,
      sigma_re_cross_mu = spec$random$mu_sigma$sigma_cross_mu_index0,
      phylo_mu_sd_row = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$observation_sd_row0
      } else {
        0L
      }
    ))
  }
  if (identical(spec$model_type, "student")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 3L,
      X_nu = spec$X$nu,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L)
    ))
  }
  if (identical(spec$model_type, "skew_normal")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      model_type = 17L,
      X_nu = spec$X$nu,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L)
    ))
  }
  if (identical(spec$model_type, "lognormal")) {
    re_mu <- spec$random$mu
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 4L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      n_mu_re_cors = re_mu$n_cors,
      n_sigma_re_cors = spec$random$sigma$n_cors,
      n_mu_sigma_re_cors = spec$random$mu_sigma$n_cors,
      sigma_re_cross_cor = spec$random$mu_sigma$sigma_cross_cor_id0,
      sigma_re_cross_mu = spec$random$mu_sigma$sigma_cross_mu_index0
    ))
  }
  if (identical(spec$model_type, "gamma")) {
    sd_phylo <- spec$random_scale$phylo
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 5L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = sd_phylo$X,
      has_sd_phylo_model = as.integer(sd_phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      n_sigma_re_cors = spec$random$sigma$n_cors,
      n_mu_sigma_re_cors = spec$random$mu_sigma$n_cors,
      sigma_re_cross_cor = spec$random$mu_sigma$sigma_cross_cor_id0,
      sigma_re_cross_mu = spec$random$mu_sigma$sigma_cross_mu_index0,
      phylo_mu_sd_row = if (sd_phylo$n_models > 0L) {
        sd_phylo$observation_sd_row0
      } else {
        0L
      }
    ))
  }
  if (identical(spec$model_type, "tweedie")) {
    sd_phylo <- spec$random_scale$phylo
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 16L,
      X_nu = spec$X$nu,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = sd_phylo$X,
      has_sd_phylo_model = as.integer(sd_phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      phylo_mu_sd_row = if (sd_phylo$n_models > 0L) {
        sd_phylo$observation_sd_row0
      } else {
        0L
      }
    ))
  }
  if (identical(spec$model_type, "beta")) {
    sd_phylo <- spec$random_scale$phylo
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 10L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = sd_phylo$X,
      has_sd_phylo_model = as.integer(sd_phylo$n_models > 0L),
      phylo_mu_sd_row = if (sd_phylo$n_models > 0L) {
        sd_phylo$observation_sd_row0
      } else {
        0L
      }
    ))
  }
  if (identical(spec$model_type, "zero_one_beta")) {
    re_sigma <- spec$random$sigma
    re_zoi <- spec$random$zoi
    re_coi <- spec$random$coi
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 15L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_nu = spec$X$coi,
      X_zi = spec$X$zoi,
      X_sd_mu = if (spec$random_scale$mu$n_models > 0L) {
        spec$random_scale$mu$X
      } else {
        dummy_matrix
      },
      n_mu_re_cors = spec$random$mu$n_cors,
      sigma_re_cross_cor = rep.int(-1L, max(1L, re_sigma$n_re)),
      sigma_re_cross_mu = rep.int(-1L, max(1L, re_sigma$n_re)),
      n_zoi_re_terms = re_zoi$n_terms,
      zoi_re_index = re_zoi$index0,
      zoi_re_value = re_zoi$value,
      zoi_re_term = re_zoi$term_id0,
      n_coi_re_terms = re_coi$n_terms,
      coi_re_index = re_coi$index0,
      coi_re_value = re_coi$value,
      coi_re_term = re_coi$term_id0,
      phylo_mu_node_index = if (isTRUE(phylo_mu$has)) phylo_mu$observation_node_index - 1L else 0L
    ))
  }
  if (identical(spec$model_type, "beta_binomial")) {
    re_sigma <- spec$random$sigma
    sd_phylo <- spec$random_scale$phylo
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 14L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = if (sd_phylo$n_models > 0L) {
        sd_phylo$X
      } else {
        dummy_matrix
      },
      has_sd_phylo_model = as.integer(sd_phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      n_sigma_re_cors = re_sigma$n_cors,
      sigma_re_cross_cor = rep.int(-1L, max(1L, re_sigma$n_re)),
      sigma_re_cross_mu = rep.int(-1L, max(1L, re_sigma$n_re)),
      phylo_mu_sd_row = if (sd_phylo$n_models > 0L) {
        sd_phylo$observation_sd_row0
      } else {
        0L
      }
    ))
  }
  if (identical(spec$model_type, "binomial")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 18L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$X
      } else {
        dummy_matrix
      },
      has_sd_phylo_model = as.integer(spec$random_scale$phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      phylo_mu_sd_row = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$observation_sd_row0
      } else {
        0L
      },
      link_code = drm_binomial_link_code(if (is.null(spec$link)) "logit" else spec$link),
      X_sigma = dummy_matrix,
      n_mu_re_cors = spec$random$mu$n_cors
    ))
  }
  if (identical(spec$model_type, "cumulative_logit")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 13L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      # The disc design rides X_sigma (#966); the 1x1 dummy means disc = 1.
      X_sigma = if (is.null(spec$X$disc)) dummy_matrix else spec$X$disc,
      n_mu_re_cors = spec$random$mu$n_cors
    ))
  }
  if (identical(spec$model_type, "poisson")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 6L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$X
      } else {
        dummy_matrix
      },
      has_sd_phylo_model = as.integer(spec$random_scale$phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      phylo_mu_sd_row = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$observation_sd_row0
      } else {
        0L
      },
      X_sigma = dummy_matrix,
      n_mu_re_cors = spec$random$mu$n_cors
    ))
  }
  if (identical(spec$model_type, "zi_poisson")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 8L,
      X_sigma = dummy_matrix,
      X_zi = spec$X$zi,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      n_mu_re_cors = spec$random$mu$n_cors
    ))
  }
  if (identical(spec$model_type, "nbinom2")) {
    re_mu <- spec$random$mu
    re_sigma <- spec$random$sigma
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 7L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = spec$random_scale$phylo$X,
      has_sd_phylo_model = as.integer(spec$random_scale$phylo$n_models > 0L),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      phylo_mu_sd_row = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$observation_sd_row0
      } else {
        0L
      },
      n_mu_re_cors = re_mu$n_cors,
      n_sigma_re_cors = re_sigma$n_cors
    ))
  }
  if (identical(spec$model_type, "truncated_nbinom2")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      model_type = 11L,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L)
    ))
  }
  if (identical(spec$model_type, "hurdle_nbinom2")) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      phylo_block,
      model_type = 12L,
      X_zi = spec$X$hu,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L)
    ))
  }
  if (identical(spec$model_type, "zi_nbinom2")) {
    re_sigma <- spec$random$sigma
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = 9L,
      X_zi = spec$X$zi,
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      n_mu_re_cors = spec$random$mu$n_cors,
      sigma_re_cross_cor = rep.int(-1L, max(1L, re_sigma$n_re)),
      sigma_re_cross_mu = rep.int(-1L, max(1L, re_sigma$n_re))
    ))
  }
  if (
    spec$model_type %in% c("biv_gaussian", "biv_lognormal", "biv_student")
  ) {
    return(tmb_data_assemble(
      defaults,
      mu_re_block,
      sigma_re_block,
      phylo_block,
      model_type = switch(
        spec$model_type,
        biv_gaussian = 2L,
        biv_lognormal = 19L,
        biv_student = 20L
      ),
      y = numeric(1),
      trials = numeric(1),
      V_known_matrix = if (identical(spec$V_known_type, "matrix")) {
        spec$V_known
      } else {
        dummy_matrix
      },
      V_known_type = as.integer(
        match(spec$V_known_type, c("none", "diagonal", "matrix")) - 1L
      ),
      y1 = spec$y1,
      y2 = spec$y2,
      X_mu = dummy_matrix,
      X_sigma = dummy_matrix,
      X_nu = if (identical(spec$model_type, "biv_student")) {
        spec$X$nu
      } else {
        dummy_matrix
      },
      has_sd_mu_model = as.integer(spec$random_scale$mu$n_models > 0L),
      X_sd_phylo = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$X
      } else {
        dummy_matrix
      },
      has_sd_phylo_model = as.integer(
        spec$random_scale$phylo$n_models > 0L
      ),
      sd_phylo_beta_offset = sd_phylo_beta_offset(spec),
      X_mu1 = spec$X$mu1,
      X_mu2 = spec$X$mu2,
      X_sigma1 = spec$X$sigma1,
      X_sigma2 = spec$X$sigma2,
      X_rho12 = spec$X$rho12,
      n_mu_re_cors = spec$random$mu$n_cors,
      X_cor_mu = spec$random$mu$cor_model$X_tmb,
      has_cor_mu_model = corpair_model_level_id(spec$random$mu$cor_model),
      n_sigma_re_cors = spec$random$sigma$n_cors,
      n_mu_sigma_re_cors = spec$random$mu_sigma$n_cors,
      sigma_re_cross_cor = spec$random$mu_sigma$sigma_cross_cor_id0,
      sigma_re_cross_mu = spec$random$mu_sigma$sigma_cross_mu_index0,
      phylo_mu_sd_row = if (spec$random_scale$phylo$n_models > 0L) {
        spec$random_scale$phylo$node_sd_row0
      } else {
        0L
      }
    ))
  }

  model_type <- if (is.null(spec$model_type)) {
    "<NULL>"
  } else {
    as.character(spec$model_type)[[1L]]
  }
  cli::cli_abort(
    "Internal error: unknown {.pkg drmTMB} model type {.val {model_type}}."
  )
}

make_tmb_data <- function(spec) {
  # The TMB template declares mesh fields globally, so every builder-level
  # data contract must carry them. This also protects tracked low-level tools
  # that intentionally call MakeADFun() without passing through drm_fit_spec().
  out <- add_mesh_spatial_tmb_data(make_tmb_data_core(spec), spec)
  out$prior_beta_block <- integer(0)
  out$prior_beta_index <- integer(0)
  out$prior_beta_mean <- numeric(0)
  out$prior_beta_sd <- numeric(0)
  out$prior_beta_normalized <- integer(0)
  out$prior_beta_df <- numeric(0)
  out$prior_sd_index <- integer(0)
  out$prior_sd_dpar <- integer(0)
  out$prior_sd_shape <- numeric(0)
  out$prior_sd_rate <- numeric(0)
  out$prior_sd_lgamma <- numeric(0)
  out$prior_cor_parameter <- integer(0)
  out$prior_cor_index <- integer(0)
  out$prior_cor_eta <- numeric(0)
  out$prior_cor_guard <- numeric(0)
  out$prior_cor_log_normalizer <- numeric(0)
  out$phylo_mu_sd_row_coef <- matrix(-1L, nrow = 1L, ncol = 1L)
  out$has_sd_phylo_coef_model <- 0L
  phylo_mu <- spec$structured$phylo_mu
  sd_phylo <- spec$random_scale$phylo
  if (identical(spec$model_type, "binomial") &&
      identical(spec$link, "logit") &&
      phylo_mu$type %in% c("relmat", "phylo", "spatial") &&
      identical(phylo_mu$q, 2L) &&
      identical(sd_phylo$n_models, 2L) &&
      (nrow(sd_phylo$observation_sd_row0_by_coef) != length(spec$y) ||
       ncol(sd_phylo$observation_sd_row0_by_coef) != 2L ||
       any(sd_phylo$observation_sd_row0_by_coef < 0L))) {
    cli::cli_abort(
      "Binomial structured intercept-slope SD data must map every observation to both selected coefficient scales."
    )
  }
  if (
    ((identical(spec$model_type, "gamma") &&
        phylo_mu$type %in% c("animal", "relmat", "phylo", "spatial")) ||
       (identical(spec$model_type, "gaussian") &&
          phylo_mu$type %in% c("animal", "relmat", "phylo", "spatial") &&
          identical(phylo_mu_endpoint_dpars(phylo_mu), c("mu", "mu"))) ||
       (identical(spec$model_type, "poisson") &&
          phylo_mu$type %in% c("animal", "relmat", "phylo", "spatial")) ||
       (identical(spec$model_type, "nbinom2") &&
          phylo_mu$type %in% c("animal", "relmat", "phylo", "spatial")) ||
       (identical(spec$model_type, "beta") &&
          (identical(phylo_mu$type, "phylo") ||
           (identical(phylo_mu$type, "spatial") &&
            identical(phylo_mu$structure, "coords")) ||
           (phylo_mu$type %in% c("animal", "relmat") &&
            phylo_mu$structure %in% c("A", "Ainv", "pedigree", "K", "Q")))) ||
       (identical(spec$model_type, "binomial") &&
          (((identical(spec$link, "logit") &&
               ((identical(phylo_mu$type, "relmat") &&
                   phylo_mu$structure %in% c("K", "Q")) ||
                  identical(phylo_mu$type, "phylo") ||
                  (identical(phylo_mu$type, "spatial") &&
                     identical(phylo_mu$structure, "coords")))) ||
              (identical(phylo_mu$type, "animal") &&
                 phylo_mu$structure %in% c("A", "Ainv", "pedigree")))) &&
          (is.null(phylo_mu$covariance_label) ||
             phylo_mu_has_labelled_mu_intercept_slope_q2(phylo_mu)))) &&
      is.list(phylo_mu) && isTRUE(phylo_mu$has) &&
      phylo_mu$type %in% c("animal", "relmat", "phylo", "spatial") &&
      identical(phylo_mu$q, 2L) &&
      is.list(sd_phylo) && sd_phylo$n_models == 2L &&
      ncol(sd_phylo$observation_sd_row0_by_coef) == 2L &&
      nrow(sd_phylo$observation_sd_row0_by_coef) == length(spec$y) &&
      all(sd_phylo$observation_sd_row0_by_coef >= 0L)
  ) {
    out$phylo_mu_sd_row_coef <- sd_phylo$observation_sd_row0_by_coef
    out$has_sd_phylo_coef_model <- 1L
  }
  n_sigma_re <- if (is.list(spec$random$sigma)) {
    spec$random$sigma$n_re
  } else {
    0L
  }
  sd_sigma <- spec$random_scale$sigma %||%
    empty_sd_mu_structure(n_sigma_re)
  out$X_sd_sigma <- if (sd_sigma$n_models > 0L) {
    sd_sigma$X
  } else {
    matrix(0, nrow = 1L, ncol = 1L)
  }
  out$has_sd_sigma_model <- as.integer(sd_sigma$n_models > 0L)
  out$sigma_re_sd_row <- if (sd_sigma$n_models > 0L) {
    sd_sigma$re_sd_row0
  } else {
    rep.int(-1L, n_sigma_re)
  }
  out$use_mspl <- 0L
  out$mspl_c_n <- 0
  out$mspl_q <- 0L
  out
}

split_tmb_mu_random_scale_parameters <- function(out, par, spec) {
  sd_mu <- spec$random_scale$mu
  if (sd_mu$n_models > 0L) {
    beta_sd_mu <- unname(par$beta_sd_mu[seq_len(ncol(sd_mu$X))])
    for (dpar in sd_mu$dpars) {
      coef <- beta_sd_mu[sd_mu$coef_index[[dpar]]]
      names(coef) <- sd_mu$coef_names_list[[dpar]]
      out[[dpar]] <- coef
    }
  }
  out
}

split_tmb_sigma_random_scale_parameters <- function(out, par, spec) {
  sd_sigma <- spec$random_scale$sigma
  if (sd_sigma$n_models > 0L) {
    beta_sd_sigma <- unname(par$beta_sd_sigma[seq_len(ncol(sd_sigma$X))])
    for (dpar in sd_sigma$dpars) {
      coef <- beta_sd_sigma[sd_sigma$coef_index[[dpar]]]
      names(coef) <- sd_sigma$coef_names_list[[dpar]]
      out[[dpar]] <- coef
    }
  }
  out
}

split_tmb_parameters <- function(par, spec) {
  if (identical(spec$model_type, "poisson")) {
    beta_mu <- unname(par$beta_mu)
    names(beta_mu) <- colnames(spec$X$mu)
    out <- split_tmb_mu_random_scale_parameters(list(mu = beta_mu), par, spec)
    sd_phylo <- spec$random_scale$phylo
    if (is.list(sd_phylo) && sd_phylo$n_models > 0L) {
      offset <- sd_phylo_beta_offset(spec)
      beta_sd_phylo <- unname(par$beta_sd_mu[
        offset + seq_len(ncol(sd_phylo$X))
      ])
      for (dpar in sd_phylo$dpars) {
        coef <- beta_sd_phylo[sd_phylo$coef_index[[dpar]]]
        names(coef) <- sd_phylo$coef_names_list[[dpar]]
        out[[dpar]] <- coef
      }
    }
    if (
      is.list(spec$missing_predictor) &&
        isTRUE(spec$missing_predictor$enabled)
    ) {
      beta_mi <- unname(par$beta_mi)
      names(beta_mi) <- spec$missing_predictor$coef_names
      out[[paste0("mi_", spec$missing_predictor$variable)]] <- beta_mi
    }
    return(out)
  }
  if (identical(spec$model_type, "binomial")) {
    beta_mu <- unname(par$beta_mu)
    names(beta_mu) <- colnames(spec$X$mu)
    out <- split_tmb_mu_random_scale_parameters(list(mu = beta_mu), par, spec)
    sd_phylo <- spec$random_scale$phylo
    if (sd_phylo$n_models > 0L) {
      offset <- sd_phylo_beta_offset(spec)
      beta_sd_phylo <- unname(par$beta_sd_mu[
        offset + seq_len(ncol(sd_phylo$X))
      ])
      for (dpar in sd_phylo$dpars) {
        coef <- beta_sd_phylo[sd_phylo$coef_index[[dpar]]]
        names(coef) <- sd_phylo$coef_names_list[[dpar]]
        out[[dpar]] <- coef
      }
    }
    sd_phylo2 <- spec$random_scale$phylo2
    if (is.list(sd_phylo2) && sd_phylo2$n_models > 0L) {
      offset <- sd_phylo_beta_offset(spec) +
        ncol(spec$random_scale$phylo$X)
      beta_sd_phylo2 <- unname(par$beta_sd_mu[
        offset + seq_len(ncol(sd_phylo2$X))
      ])
      for (dpar in sd_phylo2$dpars) {
        coef <- beta_sd_phylo2[sd_phylo2$coef_index[[dpar]]]
        names(coef) <- sd_phylo2$coef_names_list[[dpar]]
        out[[dpar]] <- coef
      }
    }
    if (
      is.list(spec$missing_predictor) &&
        isTRUE(spec$missing_predictor$enabled)
    ) {
      beta_mi <- unname(par$beta_mi)
      names(beta_mi) <- spec$missing_predictor$coef_names
      out[[paste0("mi_", spec$missing_predictor$variable)]] <- beta_mi
    }
    return(out)
  }
  if (identical(spec$model_type, "zi_poisson")) {
    beta_mu <- unname(par$beta_mu)
    beta_zi <- unname(par$beta_zi)
    names(beta_mu) <- colnames(spec$X$mu)
    names(beta_zi) <- colnames(spec$X$zi)
    out <- split_tmb_mu_random_scale_parameters(
      list(mu = beta_mu, zi = beta_zi), par, spec
    )
    if (
      is.list(spec$missing_predictor) &&
        isTRUE(spec$missing_predictor$enabled)
    ) {
      beta_mi <- unname(par$beta_mi)
      names(beta_mi) <- spec$missing_predictor$coef_names
      out[[paste0("mi_", spec$missing_predictor$variable)]] <- beta_mi
    }
    return(out)
  }
  if (identical(spec$model_type, "zi_nbinom2")) {
    beta_mu <- unname(par$beta_mu)
    beta_sigma <- unname(par$beta_sigma)
    beta_zi <- unname(par$beta_zi)
    names(beta_mu) <- colnames(spec$X$mu)
    names(beta_sigma) <- colnames(spec$X$sigma)
    names(beta_zi) <- colnames(spec$X$zi)
    out <- list(mu = beta_mu, sigma = beta_sigma, zi = beta_zi)
    out <- split_tmb_mu_random_scale_parameters(out, par, spec)
    return(split_tmb_sigma_random_scale_parameters(out, par, spec))
  }
  if (identical(spec$model_type, "hurdle_nbinom2")) {
    beta_mu <- unname(par$beta_mu)
    beta_sigma <- unname(par$beta_sigma)
    beta_hu <- unname(par$beta_zi)
    names(beta_mu) <- colnames(spec$X$mu)
    names(beta_sigma) <- colnames(spec$X$sigma)
    names(beta_hu) <- colnames(spec$X$hu)
    out <- list(mu = beta_mu, sigma = beta_sigma, hu = beta_hu)
    return(split_tmb_mu_random_scale_parameters(out, par, spec))
  }
  if (identical(spec$model_type, "cumulative_logit")) {
    beta_mu <- unname(par$beta_mu)
    names(beta_mu) <- colnames(spec$X$mu)
    if (is.null(spec$X$disc)) {
      return(split_tmb_mu_random_scale_parameters(list(mu = beta_mu), par, spec))
    }
    beta_disc <- unname(par$beta_sigma)
    names(beta_disc) <- colnames(spec$X$disc)
    return(split_tmb_mu_random_scale_parameters(
      list(mu = beta_mu, disc = beta_disc), par, spec
    ))
  }
  if (identical(spec$model_type, "zero_one_beta")) {
    beta_mu <- unname(par$beta_mu)
    beta_sigma <- unname(par$beta_sigma)
    beta_zoi <- unname(par$beta_zoi)
    beta_coi <- unname(par$beta_coi)
    names(beta_mu) <- colnames(spec$X$mu)
    names(beta_sigma) <- colnames(spec$X$sigma)
    names(beta_zoi) <- colnames(spec$X$zoi)
    names(beta_coi) <- colnames(spec$X$coi)
    out <- list(
      mu = beta_mu,
      sigma = beta_sigma,
      zoi = beta_zoi,
      coi = beta_coi
    )
    return(split_tmb_mu_random_scale_parameters(out, par, spec))
  }

  if (
    identical(spec$model_type, "gaussian") ||
      identical(spec$model_type, "student") ||
      identical(spec$model_type, "skew_normal") ||
      identical(spec$model_type, "lognormal") ||
      identical(spec$model_type, "gamma") ||
      identical(spec$model_type, "tweedie") ||
      identical(spec$model_type, "beta") ||
      identical(spec$model_type, "beta_binomial") ||
      identical(spec$model_type, "nbinom2") ||
      identical(spec$model_type, "truncated_nbinom2")
  ) {
    beta_mu <- unname(par$beta_mu)
    beta_sigma <- unname(par$beta_sigma)
    names(beta_mu) <- colnames(spec$X$mu)
    names(beta_sigma) <- colnames(spec$X$sigma)
    out <- list(mu = beta_mu, sigma = beta_sigma)
    if (
      identical(spec$model_type, "student") ||
        identical(spec$model_type, "skew_normal") ||
        identical(spec$model_type, "tweedie")
    ) {
      beta_nu <- unname(par$beta_nu)
      names(beta_nu) <- colnames(spec$X$nu)
      out$nu <- beta_nu
      if (
        identical(spec$model_type, "student") &&
          is.list(spec$missing_predictor) &&
          isTRUE(spec$missing_predictor$enabled)
      ) {
        beta_mi <- unname(par$beta_mi)
        names(beta_mi) <- spec$missing_predictor$coef_names
        out[[paste0("mi_", spec$missing_predictor$variable)]] <- beta_mi
      }
      if (spec$model_type %in% c("student", "skew_normal", "tweedie")) {
        out <- split_tmb_mu_random_scale_parameters(out, par, spec)
      }
      if (
        identical(spec$model_type, "tweedie") &&
          is.list(spec$random_scale$phylo) &&
          spec$random_scale$phylo$n_models > 0L
      ) {
        sd_phylo <- spec$random_scale$phylo
        offset <- sd_phylo_beta_offset(spec)
        beta_sd_phylo <- unname(par$beta_sd_mu[
          offset + seq_len(ncol(sd_phylo$X))
        ])
        for (dpar in sd_phylo$dpars) {
          coef <- beta_sd_phylo[sd_phylo$coef_index[[dpar]]]
          names(coef) <- sd_phylo$coef_names_list[[dpar]]
          out[[dpar]] <- coef
        }
      }
      return(out)
    }
    if (spec$random_scale$mu$n_models > 0L) {
      beta_sd_mu <- unname(par$beta_sd_mu[seq_len(ncol(
        spec$random_scale$mu$X
      ))])
      for (dpar in spec$random_scale$mu$dpars) {
        coef_index <- spec$random_scale$mu$coef_index[[dpar]]
        beta_sd_mu_dpar <- beta_sd_mu[coef_index]
        names(beta_sd_mu_dpar) <- spec$random_scale$mu$coef_names_list[[dpar]]
        out[[dpar]] <- beta_sd_mu_dpar
      }
    }
    if (
      is.list(spec$random_scale$phylo) &&
        spec$random_scale$phylo$n_models > 0L
    ) {
      offset <- sd_phylo_beta_offset(spec)
      beta_sd_phylo <- unname(par$beta_sd_mu[
        offset + seq_len(ncol(spec$random_scale$phylo$X))
      ])
      for (dpar in spec$random_scale$phylo$dpars) {
        coef_index <- spec$random_scale$phylo$coef_index[[dpar]]
        beta_sd_phylo_dpar <- beta_sd_phylo[coef_index]
        names(beta_sd_phylo_dpar) <-
          spec$random_scale$phylo$coef_names_list[[dpar]]
        out[[dpar]] <- beta_sd_phylo_dpar
      }
    }
    if (
      spec$model_type %in% c("gaussian", "lognormal", "gamma", "nbinom2", "beta_binomial") &&
        is.list(spec$random_scale$sigma) &&
        spec$random_scale$sigma$n_models > 0L
    ) {
      sd_sigma <- spec$random_scale$sigma
      beta_sd_sigma <- unname(par$beta_sd_sigma[
        seq_len(ncol(sd_sigma$X))
      ])
      for (dpar in sd_sigma$dpars) {
        coef <- beta_sd_sigma[sd_sigma$coef_index[[dpar]]]
        names(coef) <- sd_sigma$coef_names_list[[dpar]]
        out[[dpar]] <- coef
      }
    }
    if (
      (identical(spec$model_type, "gaussian") ||
        identical(spec$model_type, "nbinom2") ||
        identical(spec$model_type, "beta") ||
        identical(spec$model_type, "gamma") ||
        identical(spec$model_type, "lognormal") ||
        identical(spec$model_type, "beta_binomial")) &&
        is.list(spec$missing_predictor) &&
        isTRUE(spec$missing_predictor$enabled)
    ) {
      beta_mi <- unname(par$beta_mi)
      names(beta_mi) <- spec$missing_predictor$coef_names
      out[[paste0("mi_", spec$missing_predictor$variable)]] <- beta_mi
      if (
        spec$missing_predictor$family %in%
          c(
            "gaussian",
            "beta",
            "zero_one_beta",
            "beta_binomial",
            "lognormal",
            "gamma",
            "nbinom2",
            "truncated_nbinom2",
            "tweedie"
          )
      ) {
        out[[paste0("sigma_mi_", spec$missing_predictor$variable)]] <-
          stats::setNames(
            exp(unname(par$log_sigma_mi)),
            spec$missing_predictor$variable
          )
      }
      if (
        is.list(spec$missing_predictor2) &&
          isTRUE(spec$missing_predictor2$enabled)
      ) {
        beta_mi2 <- unname(par$beta_mi2)
        names(beta_mi2) <- spec$missing_predictor2$coef_names
        out[[paste0("mi_", spec$missing_predictor2$variable)]] <- beta_mi2
        out[[paste0("sigma_mi_", spec$missing_predictor2$variable)]] <-
          stats::setNames(
            exp(unname(par$log_sigma_mi2)),
            spec$missing_predictor2$variable
          )
      }
      if (identical(spec$missing_predictor$family, "zero_one_beta")) {
        out[[paste0("zoi_mi_", spec$missing_predictor$variable)]] <-
          stats::setNames(
            stats::plogis(unname(par$beta_zoi)),
            spec$missing_predictor$variable
          )
        out[[paste0("coi_mi_", spec$missing_predictor$variable)]] <-
          stats::setNames(
            stats::plogis(unname(par$beta_coi)),
            spec$missing_predictor$variable
          )
      }
      if (
        is.list(spec$missing_predictor$random) &&
          isTRUE(spec$missing_predictor$random$enabled)
      ) {
        out[[paste0("sd_mi_group_", spec$missing_predictor$variable)]] <-
          stats::setNames(
            exp(unname(par$log_sd_mi_group)),
            spec$missing_predictor$random$group
          )
      }
      if (
        is.list(spec$missing_predictor$structured) &&
          isTRUE(spec$missing_predictor$structured$enabled)
      ) {
        out[[paste0(
          "sd_mi_",
          spec$missing_predictor$structured$type,
          "_",
          spec$missing_predictor$variable
        )]] <- stats::setNames(
          exp(unname(par$log_sd_mi_struct)),
          spec$missing_predictor$structured$group
        )
      }
    }
    return(out)
  }

  beta_mu1 <- unname(par$beta_mu1)
  beta_mu2 <- unname(par$beta_mu2)
  beta_sigma1 <- unname(par$beta_sigma1)
  beta_sigma2 <- unname(par$beta_sigma2)
  beta_rho12 <- unname(par$beta_rho12)
  names(beta_mu1) <- colnames(spec$X$mu1)
  names(beta_mu2) <- colnames(spec$X$mu2)
  names(beta_sigma1) <- colnames(spec$X$sigma1)
  names(beta_sigma2) <- colnames(spec$X$sigma2)
  names(beta_rho12) <- colnames(spec$X$rho12)

  out <- list(
    mu1 = beta_mu1,
    mu2 = beta_mu2,
    sigma1 = beta_sigma1,
    sigma2 = beta_sigma2,
    rho12 = beta_rho12
  )
  if (identical(spec$model_type, "biv_student")) {
    beta_nu <- unname(par$beta_nu)
    names(beta_nu) <- colnames(spec$X$nu)
    out <- out[c("mu1", "mu2", "sigma1", "sigma2")]
    out$nu <- beta_nu
    out$rho12 <- beta_rho12
  }
  if (has_modelled_corpair_model(spec)) {
    beta_cor_mu <- unname(par$beta_cor_mu[seq_len(ncol(
      spec$random$mu$cor_model$X
    ))])
    names(beta_cor_mu) <- colnames(spec$random$mu$cor_model$X)
    out[[spec$random$mu$cor_model$dpar]] <- beta_cor_mu
  }
  if (spec$random_scale$mu$n_models > 0L) {
    beta_sd_mu <- unname(par$beta_sd_mu[seq_len(ncol(
      spec$random_scale$mu$X
    ))])
    for (dpar in spec$random_scale$mu$dpars) {
      coef_index <- spec$random_scale$mu$coef_index[[dpar]]
      beta_sd_mu_dpar <- beta_sd_mu[coef_index]
      names(beta_sd_mu_dpar) <- spec$random_scale$mu$coef_names_list[[dpar]]
      out[[dpar]] <- beta_sd_mu_dpar
    }
  }
  if (
    is.list(spec$random_scale$phylo) &&
      spec$random_scale$phylo$n_models > 0L
  ) {
    offset <- sd_phylo_beta_offset(spec)
    beta_sd_phylo <- unname(par$beta_sd_mu[
      offset + seq_len(ncol(spec$random_scale$phylo$X))
    ])
    for (dpar in spec$random_scale$phylo$dpars) {
      coef_index <- spec$random_scale$phylo$coef_index[[dpar]]
      beta_sd_phylo_dpar <- beta_sd_phylo[coef_index]
      names(beta_sd_phylo_dpar) <-
        spec$random_scale$phylo$coef_names_list[[dpar]]
      out[[dpar]] <- beta_sd_phylo_dpar
    }
  }
  out
}

sd_phylo_beta_offset <- function(spec) {
  if (
    is.list(spec$random_scale) &&
      is.list(spec$random_scale$mu) &&
      spec$random_scale$mu$n_models > 0L
  ) {
    return(ncol(spec$random_scale$mu$X))
  }
  0L
}

ordinal_fit_info <- function(par, spec) {
  if (!identical(spec$model_type, "cumulative_logit")) {
    return(NULL)
  }
  cutpoints <- ordinal_cutpoints_from_raw(unname(par$theta_ord))
  names(cutpoints) <- ordinal_cutpoint_names(spec$ordinal$levels)
  list(
    response = spec$ordinal$response,
    levels = spec$ordinal$levels,
    n_categories = spec$ordinal$n_categories,
    cutpoints = cutpoints,
    theta_raw = stats::setNames(unname(par$theta_ord), names(cutpoints))
  )
}

ordinal_cutpoint_names <- function(levels) {
  paste0(levels[-length(levels)], "|", levels[-1L])
}

split_tmb_sdpars <- function(par, spec) {
  if (
    !spec$model_type %in%
      c(
        "gaussian",
        "biv_gaussian",
        "biv_lognormal",
        "student",
        "skew_normal",
        "lognormal",
        "gamma",
        "tweedie",
        "binomial",
        "zero_one_beta",
        "beta",
        "beta_binomial",
        "cumulative_logit",
        "poisson",
        "zi_poisson",
        "nbinom2",
        "zi_nbinom2",
        "truncated_nbinom2",
        "hurdle_nbinom2"
      )
  ) {
    return(list())
  }
  out <- list()
  re_cov_sd <- !is.null(spec$random_scale$mu$re_cov_sd_row0)
  if (re_cov_sd) {
    for (dpar in spec$random_scale$mu$dpars) {
      sd_group <- sd_mu_group_values(
        par,
        spec$random_scale$mu,
        dpar = dpar,
        tmb_data = spec$tmb_data
      )
      names(sd_group) <- paste0(
        dpar,
        ":",
        spec$random_scale$mu$group_levels_list[[dpar]]
      )
      out[[dpar]] <- sd_group
    }
  }
  if (spec$random$mu$n_re > 0L) {
    unmodelled <- seq_len(spec$random$mu$n_terms)
    if (spec$random_scale$mu$n_models > 0L && !re_cov_sd) {
      unmodelled <- setdiff(
        unmodelled,
        unname(spec$random_scale$mu$target_coef)
      )
      for (dpar in spec$random_scale$mu$dpars) {
        sd_group <- sd_mu_group_values(
          par,
          spec$random_scale$mu,
          dpar = dpar,
          tmb_data = spec$tmb_data
        )
        names(sd_group) <- paste0(
          dpar,
          ":",
          spec$random_scale$mu$group_levels_list[[dpar]]
        )
        out[[dpar]] <- sd_group
      }
    }
    if (length(unmodelled) > 0L) {
      sd_mu <- exp(unname(par$log_sd_mu[unmodelled]))
      names(sd_mu) <- spec$random$mu$labels[unmodelled]
      out$mu <- sd_mu
    }
  }
  if (spec$random$sigma$n_re > 0L) {
    unmodelled <- seq_len(spec$random$sigma$n_terms)
    sd_sigma_model <- spec$random_scale$sigma
    if (is.list(sd_sigma_model) && sd_sigma_model$n_models > 0L) {
      unmodelled <- setdiff(unmodelled, unname(sd_sigma_model$target_coef))
      for (dpar in sd_sigma_model$dpars) {
        sd_group <- sd_sigma_group_values(par, spec, dpar = dpar)
        names(sd_group) <- paste0(
          dpar, ":", sd_sigma_model$group_levels_list[[dpar]]
        )
        out[[dpar]] <- sd_group
      }
    }
    if (length(unmodelled) > 0L) {
      sd_sigma <- exp(unname(par$log_sd_sigma[unmodelled]))
      names(sd_sigma) <- spec$random$sigma$labels[unmodelled]
      out$sigma <- sd_sigma
    }
  }
  if (
    is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has) &&
      !identical(spec$structured$temporal_mu$structure, "homtoep")
  ) {
    temporal <- spec$structured$temporal_mu
    out$mu <- c(
      out$mu,
      stats::setNames(
        exp(unname(par$log_sd_temporal[[1L]])),
        temporal_mu_sd_label(temporal)
      )
    )
  }
  if (
    identical(spec$model_type, "zero_one_beta") &&
      is.list(spec$random$zoi) && spec$random$zoi$n_re > 0L
  ) {
    sd_zoi <- exp(unname(par$log_sd_zoi[seq_len(
      spec$random$zoi$n_terms
    )]))
    names(sd_zoi) <- spec$random$zoi$labels
    out$zoi <- sd_zoi
  }
  if (
    identical(spec$model_type, "zero_one_beta") &&
      is.list(spec$random$coi) && spec$random$coi$n_re > 0L
  ) {
    sd_coi <- exp(unname(par$log_sd_coi[seq_len(
      spec$random$coi$n_terms
    )]))
    names(sd_coi) <- spec$random$coi$labels
    out$coi <- sd_coi
  }
  if (is.list(spec$random$covariance_blocks)) {
    qgt2_members <- qgt2_covariance_members(spec$random$covariance_blocks)
    if (nrow(qgt2_members) > 0L) {
      sd_re_cov <- exp(unname(par$log_sd_re_cov[seq_len(nrow(qgt2_members))]))
      for (i in seq_len(nrow(qgt2_members))) {
        if (re_cov_sd && qgt2_members$source_term_id0[[i]] %in%
            (unname(spec$random_scale$mu$target_coef) - 1L)) {
          next
        }
        key <- covariance_registry_member_sd_key(qgt2_members[
          i,
          ,
          drop = FALSE
        ])
        out[[key]] <- c(
          out[[key]],
          stats::setNames(sd_re_cov[[i]], qgt2_members$label[[i]])
        )
      }
    }
  }
  if (isTRUE(spec$structured$phylo_mu$has)) {
    phylo_names <- phylo_mu_sd_labels(
      spec$structured$phylo_mu,
      spec$model_type
    )
    phylo_dpars <- phylo_mu_endpoint_dpars(spec$structured$phylo_mu)
    if (
      is.list(spec$random_scale$phylo) &&
        spec$random_scale$phylo$n_models > 0L
    ) {
      for (dpar in spec$random_scale$phylo$dpars) {
        sd_group <- sd_phylo_group_values(par, spec, dpar = dpar)
        names(sd_group) <- paste0(
          dpar,
          ":",
          spec$random_scale$phylo$group_levels_list[[dpar]]
        )
        out[[dpar]] <- sd_group
      }
      unmodelled <- setdiff(
        seq_along(phylo_names),
        unname(spec$random_scale$phylo$target_endpoint)
      )
      if (length(unmodelled) > 0L) {
        sd_phylo <- stats::setNames(
          exp(unname(par$log_sd_phylo[unmodelled])),
          phylo_names[unmodelled]
        )
        out$mu <- c(out$mu, sd_phylo)
      }
    } else if (identical(spec$model_type, "biv_gaussian")) {
      # Bivariate Gaussian keeps all structured location-scale SDs in the flat
      # `mu` block (endpoint encoded in the names), matching the q4/q8 summary
      # and profile-target contract.
      sd_phylo <- stats::setNames(
        exp(unname(par$log_sd_phylo[seq_along(phylo_names)])),
        phylo_names
      )
      out$mu <- c(out$mu, sd_phylo)
    } else {
      # Univariate Gaussian and non-Gaussian families use per-dpar blocks
      # (`mu`/`sigma`/`nu`/`zi`/`hu`) so scale-side structured SDs are addressable
      # by endpoint.
      sd_phylo <- exp(unname(par$log_sd_phylo[seq_along(phylo_names)]))
      for (dpar in unique(phylo_dpars)) {
        endpoint <- which(phylo_dpars == dpar)
        out[[dpar]] <- c(
          out[[dpar]],
          stats::setNames(sd_phylo[endpoint], phylo_names[endpoint])
        )
      }
    }
  }
  if (isTRUE(spec$structured$phylo_mu2$has)) {
    # Scoped second structured field: a single q = 1 location SD carried on its
    # own internal `log_sd_phylo2` scale and summarised in the flat `mu` block.
    phylo2_names <- phylo_mu_sd_labels(
      spec$structured$phylo_mu2,
      spec$model_type
    )
    sd_phylo2_model <- spec$random_scale$phylo2
    if (is.list(sd_phylo2_model) && sd_phylo2_model$n_models > 0L) {
      for (dpar in sd_phylo2_model$dpars) {
        sd_group <- sd_phylo2_group_values(par, spec, dpar = dpar)
        names(sd_group) <- paste0(
          dpar, ":", sd_phylo2_model$group_levels_list[[dpar]]
        )
        out[[dpar]] <- sd_group
      }
    } else {
      sd_phylo2 <- stats::setNames(
        exp(unname(par$log_sd_phylo2[seq_along(phylo2_names)])),
        phylo2_names
      )
      out$mu <- c(out$mu, sd_phylo2)
    }
  }
  if (isTRUE(spec$structured$mesh_spatial_mu$has)) {
    # This is the fixed-kappa GMRF scale, not a spatially constant marginal
    # SD after projection through A.  Keep it in sdpars for a stable public
    # extractor while the name records the fitted spatial term.
    mesh_label <- spec$structured$mesh_spatial_mu$label
    out$mu <- c(
      out$mu,
      stats::setNames(exp(unname(par$log_sd_phylo2[[1L]])), mesh_label)
    )
  }
  out
}

split_tmb_corpars <- function(par, spec) {
  count_phylo_q2 <- (
    spec$model_type %in% c("nbinom2", "poisson") ||
      (identical(spec$model_type, "binomial") &&
        spec$random_scale$phylo$n_models > 0L) ||
      (identical(spec$model_type, "gaussian") &&
        spec$random_scale$phylo$n_models > 0L) ||
      (identical(spec$model_type, "gamma") &&
        spec$random_scale$phylo$n_models > 0L)
  ) &&
    phylo_mu_has_labelled_mu_intercept_slope_q2(
      spec$structured$phylo_mu
    )
  if (
    !spec$model_type %in% c(
      "gaussian",
      "biv_gaussian",
      "biv_lognormal",
      "binomial",
      "poisson",
      "nbinom2",
      "lognormal"
    ) &&
      !count_phylo_q2
  ) {
    return(list())
  }

  out <- list()
  if (count_phylo_q2) {
    phylo_pairs <- phylo_mu_pair_table(spec$structured$phylo_mu)
    cor_key <- structured_mu_correlation_key(spec$structured$phylo_mu)
    rho_phylo <- 0.999999 * tanh(unname(par$eta_cor_phylo))
    names(rho_phylo) <- phylo_pairs$parameter
    out[[cor_key]] <- rho_phylo
    return(out)
  }
  if (spec$random$mu$n_cors > 0L) {
    if (has_modelled_mu_correlation(spec)) {
      # Report one correlation per group level, not a scalar mean. Averaging
      # back-transformed correlations across groups is incoherent and hides
      # sign/heterogeneity (see issue #698): consumers such as the boundary
      # diagnostic in check.R read this vector and would otherwise see a single
      # collapsed value that masks correlations pegged near +/-1.
      rho_mu <- modelled_corpair_values(par, spec)
      names(rho_mu) <- modelled_mu_correlation_labels(spec, length(rho_mu))
    } else {
      eta_mu <- unname(par$eta_cor_mu[seq_len(spec$random$mu$n_cors)])
      binomial_q <- if (identical(spec$model_type, "binomial")) {
        max(spec$random$mu$re_pos0) + 1L
      } else {
        2L
      }
      binomial_correlated_block <- identical(spec$model_type, "binomial") &&
        binomial_q >= 3L &&
        spec$random$mu$n_cors == binomial_q * (binomial_q - 1L) / 2L
      rho_mu <- if (binomial_correlated_block) {
        lower <- matrix(0, nrow = binomial_q, ncol = binomial_q)
        correlation_index <- 0L
        for (row in seq_len(binomial_q)) {
          row_scale <- 1
          if (row > 1L) {
            for (column in seq_len(row - 1L)) {
              correlation_index <- correlation_index + 1L
              eta <- eta_mu[[correlation_index]]
              lower[row, column] <- row_scale * tanh(eta)
              row_scale <- row_scale * exp(
                log(2) - abs(eta) - log1p(exp(-2 * abs(eta)))
              )
            }
          }
          lower[row, row] <- row_scale
        }
        correlation <- tcrossprod(lower)
        pair_index <- utils::combn(seq_len(binomial_q), 2L)
        correlation[cbind(pair_index[1L, ], pair_index[2L, ])]
      } else if (identical(spec$model_type, "binomial")) {
        tanh(eta_mu)
      } else {
        DRM_RE_CORR_GUARD * tanh(eta_mu)
      }
      names(rho_mu) <- spec$random$mu$cor_labels
    }
    out$mu <- rho_mu
  }

  re_mu_sigma <- spec$random$mu_sigma
  if (is.null(re_mu_sigma)) {
    re_mu_sigma <- empty_mu_sigma_random_covariance(spec$random$sigma$n_re)
  }
  if (re_mu_sigma$n_cors > 0L) {
    rho_mu_sigma <- DRM_RE_CORR_GUARD *
      tanh(unname(par$eta_cor_mu_sigma[seq_len(re_mu_sigma$n_cors)]))
    names(rho_mu_sigma) <- re_mu_sigma$cor_labels
    out$mu_sigma <- rho_mu_sigma
  }
  if (spec$random$sigma$n_cors > 0L) {
    rho_sigma <- DRM_RE_CORR_GUARD *
      tanh(unname(par$eta_cor_sigma[seq_len(spec$random$sigma$n_cors)]))
    names(rho_sigma) <- spec$random$sigma$cor_labels
    out$sigma <- rho_sigma
  }
  if (
    is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has) &&
      identical(spec$structured$temporal_mu$structure, "ar1")
  ) {
    temporal <- spec$structured$temporal_mu
    temporal_parameter <- tanh(unname(par$theta_temporal[[1L]]))
    out$temporal <- stats::setNames(temporal_parameter, temporal$label)
  }
  if (
    is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has) &&
      identical(spec$structured$temporal_mu$structure, "homtoep")
  ) {
    temporal <- spec$structured$temporal_mu
    rho <- temporal_homtoep_correlations(unname(par$theta_temporal))[-1L]
    out$temporal <- stats::setNames(
      rho,
      paste0("cor_lag", seq_along(rho))
    )
  }
  if (is.list(spec$random$covariance_blocks)) {
    rho_re_cov <- covariance_block_correlations_from_par(
      par,
      spec$random$covariance_blocks
    )
    if (length(rho_re_cov) > 0L) {
      out$re_cov <- rho_re_cov
    }
  }
  if (
    identical(spec$model_type, "biv_gaussian") &&
      isTRUE(spec$structured$phylo_mu$has)
  ) {
    phylo_pairs <- phylo_mu_pair_table(spec$structured$phylo_mu)
    cor_key <- structured_mu_correlation_key(spec$structured$phylo_mu)
    if (spec$structured$phylo_mu$q > 2L) {
      theta <- unname(par$theta_phylo[seq_len(nrow(phylo_pairs))])
      if (phylo_mu_is_block_diagonal(spec$structured$phylo_mu)) {
        rho_phylo <- 0.999999 * tanh(theta)
      } else {
        corr <- tmb_unstructured_corr_matrix(theta)
        rho_phylo <- numeric(nrow(phylo_pairs))
        for (i in seq_len(nrow(phylo_pairs))) {
          rho_phylo[[i]] <- corr[
            phylo_pairs$from_index[[i]],
            phylo_pairs$to_index[[i]]
          ]
        }
      }
      names(rho_phylo) <- phylo_pairs$parameter
    } else if (has_modelled_phylo_correlation(spec)) {
      # Report one correlation per phylogenetic level, not a scalar mean.
      # Averaging back-transformed correlations across levels is incoherent and
      # hides sign/heterogeneity (issue #698, phylogenetic sibling of the group
      # mu fix): the boundary diagnostic in check.R reads max|corpars$phylo| and
      # would otherwise see a single collapsed value that masks per-level
      # correlations pegged near +/-1. corpairs() still summarises this as one
      # row via the registry path (label/profile loops iterate the
      # representative index for a modelled phylogenetic correlation).
      rho_phylo <- modelled_corpair_values(par, spec)
      names(rho_phylo) <- modelled_phylo_correlation_labels(
        spec,
        phylo_pairs,
        length(rho_phylo)
      )
    } else {
      rho_phylo <- 0.999999 * tanh(unname(par$eta_cor_phylo))
      names(rho_phylo) <- phylo_pairs$parameter
    }
    out[[cor_key]] <- rho_phylo
  } else if (
    identical(spec$model_type, "gaussian") &&
      isTRUE(spec$structured$phylo_mu$has) &&
      phylo_mu_has_cross_dpar(spec$structured$phylo_mu)
  ) {
    phylo_pairs <- phylo_mu_pair_table(spec$structured$phylo_mu)
    cor_key <- structured_mu_correlation_key(spec$structured$phylo_mu)
    rho_phylo <- 0.999999 * tanh(unname(par$eta_cor_phylo))
    names(rho_phylo) <- phylo_pairs$parameter
    out[[cor_key]] <- rho_phylo
  }

  out
}

# OU has a positive decay rate, rather than a correlation parameter.  Keep it
# out of `corpars` so generic correlation methods cannot silently apply tanh.
split_tmb_decaypars <- function(par, spec) {
  temporal <- spec$structured$temporal_mu
  if (!is.list(temporal) || !isTRUE(temporal$has) ||
      !identical(temporal$structure, "ou")) {
    return(list())
  }
  list(temporal = stats::setNames(
    exp(unname(par$theta_temporal[[1L]])), temporal_mu_decay_label(temporal)
  ))
}

modelled_corpair_values <- function(par, spec) {
  model <- spec$random$mu$cor_model
  if (!has_modelled_corpair_model(spec)) {
    return(numeric())
  }
  eta <- as.vector(model$X %*% unname(par$beta_cor_mu[seq_len(ncol(model$X))]))
  # Group correlations use rho_mu_group (random-effect guard); the modelled
  # phylogenetic correlation keeps rho_node's 0.999999 (#1190).
  guard <- if (corpair_model_is_phylogenetic(model)) 0.999999 else DRM_RE_CORR_GUARD
  guard * tanh(eta)
}

# Per-level labels for a modelled group mu correlation. Each fitted correlation
# corresponds to one random-effect group level (a row of the corpair design), so
# names combine the block-level correlation label with the group level. The
# n_values fallback keeps names aligned even if the design carries no row names.
modelled_mu_correlation_labels <- function(spec, n_values) {
  base <- spec$random$mu$cor_labels
  if (length(base) != 1L) {
    base <- if (length(base) == 0L) "cor:mu" else base[[1L]]
  }
  model <- spec$random$mu$cor_model
  levels <- rownames(model$X)
  if (is.null(levels) || length(levels) != n_values) {
    levels <- as.character(seq_len(n_values))
  }
  paste0(base, "[", levels, "]")
}

# Per-level labels for a modelled phylogenetic correlation. Each fitted
# correlation corresponds to one phylogenetic level (a row of the corpair
# design), so names combine the pair parameter label with the level. The
# n_values fallback keeps names aligned even if the design carries no row names.
modelled_phylo_correlation_labels <- function(spec, phylo_pairs, n_values) {
  base <- phylo_pairs$parameter
  if (length(base) != 1L) {
    base <- if (length(base) == 0L) "cor:phylo" else base[[1L]]
  }
  model <- spec$random$mu$cor_model
  levels <- rownames(model$X)
  if (is.null(levels) || length(levels) != n_values) {
    levels <- as.character(seq_len(n_values))
  }
  paste0(base, "[", levels, "]")
}

has_modelled_corpair_model <- function(spec) {
  is.list(spec$random) &&
    is.list(spec$random$mu) &&
    is.list(spec$random$mu$cor_model) &&
    length(spec$random$mu$cor_model$n_models) == 1L &&
    isTRUE(spec$random$mu$cor_model$n_models > 0L)
}

has_modelled_mu_correlation <- function(spec) {
  has_modelled_corpair_model(spec) &&
    corpair_model_is_group(spec$random$mu$cor_model)
}

has_modelled_phylo_correlation <- function(spec) {
  has_modelled_corpair_model(spec) &&
    corpair_model_is_phylogenetic(spec$random$mu$cor_model)
}

covariance_block_correlations_from_par <- function(par, registry) {
  pairs <- qgt2_covariance_pairs(registry)
  blocks <- qgt2_covariance_blocks(registry)
  if (nrow(pairs) == 0L) {
    return(numeric())
  }

  theta <- unname(par$theta_re_cov[seq_len(registry$n_qgt2_theta)])
  out <- numeric(nrow(pairs))
  names(out) <- pairs$parameter
  theta_offset <- 0L
  for (block_i in seq_len(nrow(blocks))) {
    block <- blocks[block_i, , drop = FALSE]
    q <- block$n_members[[1L]]
    n_theta <- choose(q, 2L)
    theta_block <- theta[seq.int(theta_offset + 1L, length.out = n_theta)]
    corr <- tmb_unstructured_corr_matrix(theta_block)
    block_pairs <- pairs[
      pairs$block_id0 == block$block_id0[[1L]],
      ,
      drop = FALSE
    ]
    for (j in seq_len(nrow(block_pairs))) {
      row <- which(
        pairs$block_id0 == block_pairs$block_id0[[j]] &
          pairs$pair_id0 == block_pairs$pair_id0[[j]]
      )
      from <- block_pairs$from_member_id0[[j]] + 1L
      to <- block_pairs$to_member_id0[[j]] + 1L
      out[[row]] <- corr[from, to]
    }
    theta_offset <- theta_offset + n_theta
  }
  out
}

tmb_unstructured_corr_matrix <- function(theta) {
  q <- (1 + sqrt(1 + 8 * length(theta))) / 2
  if (!isTRUE(all.equal(q, as.integer(q)))) {
    cli::cli_abort(
      "Internal error: unstructured correlation parameter vector has invalid length."
    )
  }
  L <- diag(as.integer(q))
  lower <- which(lower.tri(L), arr.ind = TRUE)
  lower <- lower[order(lower[, "row"], lower[, "col"]), , drop = FALSE]
  L[lower] <- theta
  stats::cov2cor(L %*% t(L))
}

tmb_vecscale_sqrt_cov_scale <- function(theta, sd, z) {
  corr <- tmb_unstructured_corr_matrix(theta)
  as.vector(sd * (t(chol(corr)) %*% z))
}

split_tmb_random_effects <- function(par, spec) {
  if (
    !spec$model_type %in%
      c(
        "gaussian",
        "biv_gaussian",
        "biv_lognormal",
        "student",
        "skew_normal",
        "lognormal",
        "gamma",
        "tweedie",
        "binomial",
        "zero_one_beta",
        "beta",
        "beta_binomial",
        "cumulative_logit",
        "poisson",
        "zi_poisson",
        "nbinom2",
        "zi_nbinom2",
        "truncated_nbinom2",
        "hurdle_nbinom2"
      )
  ) {
    return(list())
  }

  out <- list()
  re_mu_sigma <- spec$random$mu_sigma
  if (is.null(re_mu_sigma)) {
    re_mu_sigma <- empty_mu_sigma_random_covariance(spec$random$sigma$n_re)
  }
  if (spec$random$mu$n_re > 0L) {
    latent <- unname(par$u_mu[seq_len(spec$random$mu$n_re)])
    values <- transform_mu_random_effects(
      latent,
      par,
      spec$random$mu,
      spec$random_scale$mu,
      tmb_data = spec$tmb_data,
      binomial_q2 = identical(spec$model_type, "binomial")
    )
    out$mu <- format_random_effect_values(latent, values, spec$random$mu)
  }
  if (spec$random$sigma$n_re > 0L) {
    latent <- unname(par$u_sigma[seq_len(spec$random$sigma$n_re)])
    values <- if (identical(spec$model_type, "biv_gaussian")) {
      transform_biv_sigma_random_effects(
        latent,
        par,
        spec$random$sigma,
        re_mu_sigma
      )
    } else {
      transform_sigma_random_effects(
        latent,
        par,
        spec$random$sigma,
        re_mu_sigma,
        sd_by_effect_override = sigma_sd_by_random_effect(par, spec)
      )
    }
    out$sigma <- format_random_effect_values(latent, values, spec$random$sigma)
  }
  if (
    is.list(spec$structured$temporal_mu) &&
      isTRUE(spec$structured$temporal_mu$has) &&
      !identical(spec$structured$temporal_mu$structure, "homtoep")
  ) {
    temporal <- spec$structured$temporal_mu
    latent <- unname(par$u_temporal[seq_len(temporal$n_re)])
    names(latent) <- temporal$node_labels
    values <- exp(unname(par$log_sd_temporal[[1L]])) * latent
    names(values) <- names(latent)
    out$temporal <- list(
      values = values,
      latent = latent,
      terms = stats::setNames(list(values), temporal$structure)
    )
  }
  if (
    identical(spec$model_type, "zero_one_beta") &&
      is.list(spec$random$zoi) && spec$random$zoi$n_re > 0L
  ) {
    latent <- unname(par$u_zoi[seq_len(spec$random$zoi$n_re)])
    values <- transform_independent_random_effects(
      latent, par$log_sd_zoi, spec$random$zoi
    )
    out$zoi <- format_random_effect_values(latent, values, spec$random$zoi)
  }
  if (
    identical(spec$model_type, "zero_one_beta") &&
      is.list(spec$random$coi) && spec$random$coi$n_re > 0L
  ) {
    latent <- unname(par$u_coi[seq_len(spec$random$coi$n_re)])
    values <- transform_independent_random_effects(
      latent, par$log_sd_coi, spec$random$coi
    )
    out$coi <- format_random_effect_values(latent, values, spec$random$coi)
  }
  if (is.list(spec$random$covariance_blocks)) {
    qgt2_re <- transform_covariance_block_random_effects(
      par,
      spec$random$covariance_blocks,
      sd_mu = spec$random_scale$mu,
      tmb_data = spec$tmb_data
    )
    if (!is.null(qgt2_re)) {
      out$covariance_blocks <- qgt2_re
    }
  }
  if (isTRUE(spec$structured$phylo_mu$has)) {
    n_phylo <- spec$structured$phylo_mu$n_re
    random_effect_key <- structured_mu_random_effect_key(
      spec$structured$phylo_mu,
      spec$model_type
    )
    if (identical(spec$model_type, "biv_gaussian")) {
      dpars <- phylo_mu_dpars(spec$structured$phylo_mu)
      latent <- unname(par$u_phylo[seq_len(length(dpars) * n_phylo)])
      names(latent) <- as.vector(vapply(
        dpars,
        function(dpar) {
          paste0(dpar, ":", spec$structured$phylo_mu$node_labels)
        },
        character(n_phylo)
      ))
      values <- latent
      if (
        is.list(spec$random_scale$phylo) &&
          spec$random_scale$phylo$n_models > 0L
      ) {
        values <- latent * biv_phylo_node_sd_values(par, spec)
      } else if (
        isTRUE(as.integer(spec$tmb_data$model_type) == 2L) &&
          length(par$log_sd_phylo) == 2L &&
          !isTRUE(as.integer(spec$tmb_data$has_cor_mu_model) == 2L) &&
          isTRUE(as.integer(spec$tmb_data$has_sd_phylo_model) == 0L) &&
          !is.null(par$eta_cor_phylo)
      ) {
        rho_q2 <- 0.999999 * tanh(as.numeric(par$eta_cor_phylo[1L]))
        c_q2 <- sqrt((1 + rho_q2) / 2)
        d_q2 <- sqrt((1 - rho_q2) / 2)
        sd_q2 <- exp(as.numeric(par$log_sd_phylo[seq_len(2L)]))
        z1 <- latent[seq_len(n_phylo)]
        z2 <- latent[n_phylo + seq_len(n_phylo)]
        values <- c(
          sd_q2[1L] * (c_q2 * z1 + d_q2 * z2),
          sd_q2[2L] * (c_q2 * z1 - d_q2 * z2)
        )
        names(values) <- names(latent)
      }
      terms <- lapply(seq_along(dpars), function(i) {
        idx <- (i - 1L) * n_phylo + seq_len(n_phylo)
        values[idx]
      })
      names(terms) <- phylo_mu_sd_labels(
        spec$structured$phylo_mu,
        spec$model_type
      )
      out[[random_effect_key]] <- list(
        values = values,
        latent = latent,
        terms = terms
      )
    } else {
      q <- structured_mu_q(spec$structured$phylo_mu)
      labels <- phylo_mu_sd_labels(
        spec$structured$phylo_mu,
        spec$model_type
      )
      latent <- unname(par$u_phylo[seq_len(q * n_phylo)])
      if (q == 1L) {
        names(latent) <- spec$structured$phylo_mu$node_labels
      } else {
        names(latent) <- as.vector(vapply(
          labels,
          function(label) {
            paste0(label, ":", spec$structured$phylo_mu$node_labels)
          },
          character(n_phylo)
        ))
      }
      values <- latent
      if (
        q == 1L &&
          is.list(spec$random_scale$phylo) &&
          spec$random_scale$phylo$n_models > 0L
      ) {
        sd_node <- rep(NA_real_, n_phylo)
        sd_group <- sd_phylo_group_values(par, spec)
        node_row <- spec$random_scale$phylo$node_sd_row0
        has_sd <- node_row >= 0L
        sd_node[has_sd] <- sd_group[node_row[has_sd] + 1L]
        values <- latent * sd_node
      }
      if (q == 2L && identical(spec$tmb_data$has_sd_phylo_coef_model, 1L)) {
        # Each coefficient has a separate SD surface; the endpoint-only node map
        # is shared by both mu fields and cannot identify their two scales.
        sd_group <- sd_phylo_group_values(par, spec)
        first_observation <- match(
          seq_len(n_phylo),
          spec$structured$phylo_mu$observation_node_index
        )
        for (k in seq_len(q)) {
          node_row <- spec$random_scale$phylo$observation_sd_row0_by_coef[
            first_observation, k
          ]
          sd_node <- rep(NA_real_, n_phylo)
          has_sd <- !is.na(node_row) & node_row >= 0L
          sd_node[has_sd] <- sd_group[node_row[has_sd] + 1L]
          idx <- (k - 1L) * n_phylo + seq_len(n_phylo)
          values[idx] <- latent[idx] * sd_node
        }
      }
      names(values) <- names(latent)
      terms <- lapply(seq_len(q), function(i) {
        idx <- (i - 1L) * n_phylo + seq_len(n_phylo)
        term_values <- values[idx]
        names(term_values) <- spec$structured$phylo_mu$node_labels
        term_values
      })
      names(terms) <- labels
      out[[random_effect_key]] <- list(
        values = values,
        latent = latent,
        terms = terms
      )
    }
  }
  if (isTRUE(spec$structured$phylo_mu2$has)) {
    # Scoped second structured field: always q = 1 intercept-only on `mu` with
    # its own group precision, so the block is the simple scalar-GMRF form.
    phylo_mu2 <- spec$structured$phylo_mu2
    n_phylo2 <- phylo_mu2$n_re
    random_effect_key2 <- structured_mu_random_effect_key(
      phylo_mu2,
      spec$model_type
    )
    labels2 <- phylo_mu_sd_labels(phylo_mu2, spec$model_type)
    latent2 <- unname(par$u_phylo2[seq_len(n_phylo2)])
    names(latent2) <- phylo_mu2$node_labels
    values2 <- latent2
    sd2 <- spec$random_scale$phylo2
    if (is.list(sd2) && sd2$n_models > 0L) {
      node_sd <- rep(NA_real_, n_phylo2)
      sd_group <- sd_phylo2_group_values(par, spec)
      node_row <- sd2$node_sd_row0
      has_sd <- node_row >= 0L
      node_sd[has_sd] <- sd_group[node_row[has_sd] + 1L]
      values2 <- latent2 * node_sd
    }
    terms2 <- list(values2)
    names(terms2) <- labels2
    out[[random_effect_key2]] <- list(
      values = values2,
      latent = latent2,
      terms = terms2
    )
  }
  if (isTRUE(spec$structured$mesh_spatial_mu$has)) {
    mesh <- spec$structured$mesh_spatial_mu
    latent <- unname(par$u_phylo2[seq_len(mesh$n_re)])
    names(latent) <- mesh$node_labels
    projected <- as.numeric(mesh$projection %*% latent)
    names(projected) <- as.character(mesh$observation_ids)
    terms <- list(latent)
    names(terms) <- mesh$label
    out$spatial_mu <- list(
      values = latent,
      latent = latent,
      terms = terms,
      projected = projected,
      kappa_fixed = mesh$kappa_fixed
    )
  }
  out
}

transform_covariance_block_random_effects <- function(
  par, registry, sd_mu = NULL, tmb_data = NULL
) {
  blocks <- qgt2_covariance_blocks(registry)
  members <- qgt2_covariance_members(registry)
  if (nrow(blocks) == 0L) {
    return(NULL)
  }

  theta <- unname(par$theta_re_cov[seq_len(registry$n_qgt2_theta)])
  log_sd <- unname(par$log_sd_re_cov[seq_len(registry$n_qgt2_sd)])
  latent_standard <- unname(par$u_re_cov[seq_len(registry$n_qgt2_re)])
  values <- numeric(registry$n_qgt2_re)
  value_names <- character(registry$n_qgt2_re)
  contribution <- matrix(
    0,
    nrow = nrow(registry$tmb_data$re_cov_member_design_value),
    ncol = nrow(members)
  )
  colnames(contribution) <- members$label
  # Per-group SDs from sd() formulas, by group row of the sd design.
  sd_group_all <- if (!is.null(sd_mu) && !is.null(sd_mu$re_cov_sd_row0)) {
    unname(sd_mu_group_values(par, sd_mu, tmb_data = tmb_data))
  } else {
    NULL
  }
  all_members <- registry$members

  theta_offset <- 0L
  sd_offset <- 0L
  u_offset <- 0L
  member_offset <- 0L
  for (block_i in seq_len(nrow(blocks))) {
    block <- blocks[block_i, , drop = FALSE]
    q <- block$n_members[[1L]]
    n_groups <- block$n_groups[[1L]]
    n_theta <- choose(q, 2L)
    theta_block <- theta[seq.int(theta_offset + 1L, length.out = n_theta)]
    sd_block <- exp(log_sd[seq.int(sd_offset + 1L, length.out = q)])
    member_cols <- seq.int(member_offset + 1L, length.out = q)
    for (g in seq_len(n_groups)) {
      z_index <- seq.int(u_offset + (g - 1L) * q + 1L, length.out = q)
      sd_g <- sd_block
      if (!is.null(sd_group_all)) {
        for (m in seq_len(q)) {
          col_all <- which(
            all_members$block_id0 == members$block_id0[[member_cols[[m]]]] &
              all_members$member_id0 == members$member_id0[[member_cols[[m]]]]
          )
          row_g <- sd_mu$re_cov_sd_row0[g, col_all]
          if (row_g >= 0L) sd_g[[m]] <- sd_group_all[[row_g + 1L]]
        }
      }
      latent <- tmb_vecscale_sqrt_cov_scale(
        theta_block,
        sd_g,
        latent_standard[z_index]
      )
      values[z_index] <- latent
      value_names[z_index] <- paste0(
        members$label[member_cols],
        ":",
        block$group_levels[[1L]][[g]]
      )
      for (m in seq_len(q)) {
        member <- members[member_cols[[m]], , drop = FALSE]
        obs <- registry$tmb_data$re_cov_member_latent_index[, member_cols[[
          m
        ]]] ==
          g - 1L
        contribution[obs, member_cols[[m]]] <-
          registry$tmb_data$re_cov_member_design_value[obs, member_cols[[m]]] *
          latent[[m]]
      }
    }
    theta_offset <- theta_offset + n_theta
    sd_offset <- sd_offset + q
    u_offset <- u_offset + n_groups * q
    member_offset <- member_offset + q
  }
  names(values) <- value_names
  names(latent_standard) <- value_names
  list(
    values = values,
    latent = latent_standard,
    members = members,
    contribution = contribution
  )
}

transform_mu_random_effects <- function(
  latent,
  par,
  re_mu,
  sd_mu = empty_sd_mu_structure(re_mu$n_re),
  tmb_data = NULL,
  binomial_q2 = FALSE
) {
  sd_by_index <- mu_sd_by_random_effect(par, re_mu, sd_mu, tmb_data)
  rho <- if (re_mu$n_cors > 0L) {
    eta <- unname(par$eta_cor_mu[seq_len(re_mu$n_cors)])
    if (isTRUE(binomial_q2)) tanh(eta) else DRM_RE_CORR_GUARD * tanh(eta)
  } else {
    numeric()
  }
  values <- numeric(re_mu$n_re)
  for (idx in seq_len(re_mu$n_re)) {
    term <- re_mu$term_id0[[idx]] + 1L
    cor_id <- re_mu$re_cor_id0[[idx]] + 1L
    is_cor_slope <- cor_id > 0L && re_mu$re_pos0[[idx]] == 1L
    is_binomial_correlated_block <- isTRUE(binomial_q2) && cor_id > 0L &&
      max(re_mu$re_pos0[re_mu$re_cor_id0 == cor_id - 1L]) >= 2L
    if (is_binomial_correlated_block) {
      position <- re_mu$re_pos0[[idx]]
      group_size <- length(re_mu$groups[[term]])
      pair <- if (position == 0L) idx else {
        re_mu$re_pair_index0[[idx]] + 1L
      }
      eta <- unname(par$eta_cor_mu)
      row_value <- 0
      row_scale <- 1
      if (position > 0L) {
        for (column in 0:(position - 1L)) {
          partial_index <- cor_id + position * (position - 1L) / 2L + column
          eta_i <- eta[[partial_index]]
          row_value <- row_value + row_scale * tanh(eta_i) *
            latent[[pair + column * group_size]]
          row_scale <- row_scale * exp(
            log(2) - abs(eta_i) - log1p(exp(-2 * abs(eta_i)))
          )
        }
      }
      values[[idx]] <- sd_by_index[[idx]] *
        (row_value + row_scale * latent[[idx]])
    } else if (is_cor_slope) {
      pair <- re_mu$re_pair_index0[[idx]] + 1L
      rho_i <- rho[[cor_id]]
      if (isTRUE(binomial_q2)) {
        eta_i <- unname(par$eta_cor_mu[[cor_id]])
        logsech_i <- log(2) - abs(eta_i) - log1p(exp(-2 * abs(eta_i)))
        values[[idx]] <-
          sd_by_index[[idx]] * rho_i * latent[[pair]] +
          sd_by_index[[idx]] * exp(logsech_i) * latent[[idx]]
      } else {
        values[[idx]] <- sd_by_index[[idx]] *
          (rho_i * latent[[pair]] + sqrt(1 - rho_i^2) * latent[[idx]])
      }
    } else {
      values[[idx]] <- sd_by_index[[idx]] * latent[[idx]]
    }
  }
  values
}

mu_sd_by_random_effect <- function(par, re_mu, sd_mu, tmb_data = NULL) {
  scalar_sd <- exp(unname(par$log_sd_mu[seq_len(re_mu$n_terms)]))
  out <- scalar_sd[re_mu$term_id0 + 1L]
  if (sd_mu$n_models > 0L) {
    group_sd <- sd_mu_group_values(par, sd_mu, tmb_data = tmb_data)
    target <- which(sd_mu$re_sd_row0 >= 0L)
    out[target] <- group_sd[sd_mu$re_sd_row0[target] + 1L]
  }
  out
}

sd_mu_group_log_values <- function(par, sd_mu, dpar = NULL) {
  eta <- as.vector(sd_mu$X %*% unname(par$beta_sd_mu[seq_len(ncol(sd_mu$X))]))
  names(eta) <- sd_mu$group_levels
  if (!is.null(dpar)) {
    row_index <- sd_mu$row_index[[dpar]]
    eta <- eta[row_index]
    names(eta) <- sd_mu$group_levels_list[[dpar]]
  }
  eta
}

# Raw direct-SD log-scale predictors for profile tracing. This deliberately
# does not apply a clamp or exponentiate: callers classify the objective's
# unmodified linear predictor, not a rendered scale.
drm_direct_sd_logscale_values <- function(par, spec) {
  out <- list()
  if (spec$random_scale$mu$n_models > 0L) {
    out$mu <- sd_mu_group_log_values(par, spec$random_scale$mu)
  }
  if (
    is.list(spec$random_scale$phylo) &&
      spec$random_scale$phylo$n_models > 0L
  ) {
    out$phylo <- sd_phylo_group_log_values(par, spec)
  }
  if (
    is.list(spec$random_scale$phylo2) &&
      spec$random_scale$phylo2$n_models > 0L
  ) {
    out$phylo2 <- sd_phylo2_group_log_values(par, spec)
  }
  if (
    is.list(spec$random_scale$sigma) &&
      spec$random_scale$sigma$n_models > 0L
  ) {
    out$sigma <- sd_sigma_group_log_values(par, spec)
  }
  out
}

drm_softclamp_log_sd <- function(eta, tmb_data = NULL) {
  if (is.null(tmb_data)) {
    return(as.numeric(eta))
  }
  enabled <- tmb_data$use_logsigma_clamp
  band <- tmb_data$logsigma_clamp
  if (
    length(enabled) != 1L || !identical(as.integer(enabled), 1L) ||
      length(band) < 3L || any(!is.finite(band[seq_len(3L)]))
  ) {
    return(as.numeric(eta))
  }
  x <- as.numeric(eta)
  lo <- band[[1L]]
  hi <- band[[2L]]
  margin <- band[[3L]]
  out <- x
  above <- x > hi
  below <- x < lo
  out[above] <- hi + margin * tanh((x[above] - hi) / margin)
  out[below] <- lo - margin * tanh((lo - x[below]) / margin)
  out
}

sd_mu_group_values <- function(par, sd_mu, dpar = NULL, tmb_data = NULL) {
  eta <- sd_mu_group_log_values(par, sd_mu, dpar = dpar)
  out <- drm_exp_sd_logscale_guarded(drm_softclamp_log_sd(eta, tmb_data))
  names(out) <- names(eta)
  out
}

# Band for the Tweedie nu logit link (p = 1 + plogis(eta_nu)). Matches
# drm_softclamp_tweedie_eta_nu() in src/drmTMB.cpp (#1468).
drm_tweedie_eta_nu_softclamp_bounds <- function() {
  c(lo = -35, hi = 35, margin = 1.5)
}

drm_softclamp_tweedie_eta_nu <- function(eta) {
  band <- drm_tweedie_eta_nu_softclamp_bounds()
  x <- as.numeric(eta)
  lo <- band[["lo"]]
  hi <- band[["hi"]]
  margin <- band[["margin"]]
  out <- x
  above <- x > hi
  below <- x < lo
  out[above] <- hi + margin * tanh((x[above] - hi) / margin)
  out[below] <- lo - margin * tanh((lo - x[below]) / margin)
  out
}

drm_tweedie_eta_nu_cap_active <- function(report) {
  if (is.null(report$eta_nu)) {
    return(NULL)
  }
  band <- drm_tweedie_eta_nu_softclamp_bounds()
  values <- as.numeric(report$eta_nu)
  values <- values[is.finite(values)]
  if (!length(values)) {
    return(NULL)
  }
  lo <- band[["lo"]]
  hi <- band[["hi"]]
  hit_hi <- any(values > hi)
  hit_lo <- any(values < lo)
  if (!hit_hi && !hit_lo) {
    return(NULL)
  }
  chosen <- if (hit_hi) which.max(values) else which.min(values)
  list(
    value = values[[chosen]],
    arm = if (hit_hi) "upper" else "lower",
    lo = lo,
    hi = hi
  )
}

sd_sigma_group_log_values <- function(par, spec, dpar = NULL) {
  sd_sigma <- spec$random_scale$sigma
  eta <- as.vector(sd_sigma$X %*% unname(
    par$beta_sd_sigma[seq_len(ncol(sd_sigma$X))]
  ))
  names(eta) <- sd_sigma$group_levels
  if (!is.null(dpar)) {
    row_index <- sd_sigma$row_index[[dpar]]
    eta <- eta[row_index]
    names(eta) <- sd_sigma$group_levels_list[[dpar]]
  }
  eta
}

sd_sigma_group_values <- function(par, spec, dpar = NULL) {
  eta <- sd_sigma_group_log_values(par, spec, dpar = dpar)
  out <- drm_exp_sd_logscale_guarded(
    drm_softclamp_log_sd(eta, spec$tmb_data)
  )
  names(out) <- names(eta)
  out
}

sd_phylo_group_log_values <- function(par, spec, dpar = NULL) {
  sd_phylo <- spec$random_scale$phylo
  offset <- sd_phylo_beta_offset(spec)
  beta <- unname(par$beta_sd_mu[
    offset + seq_len(ncol(sd_phylo$X))
  ])
  eta <- as.vector(sd_phylo$X %*% beta)
  names(eta) <- sd_phylo$group_levels
  if (!is.null(dpar)) {
    row_index <- sd_phylo$row_index[[dpar]]
    eta <- eta[row_index]
    names(eta) <- sd_phylo$group_levels_list[[dpar]]
  }
  eta
}

sd_phylo_group_values <- function(par, spec, dpar = NULL) {
  eta <- sd_phylo_group_log_values(par, spec, dpar = dpar)
  out <- drm_exp_sd_logscale_guarded(
    drm_softclamp_log_sd(eta, spec$tmb_data)
  )
  names(out) <- names(eta)
  out
}

sd_phylo2_group_log_values <- function(par, spec, dpar = NULL) {
  sd2 <- spec$random_scale$phylo2
  offset <- sd_phylo_beta_offset(spec) + ncol(spec$random_scale$phylo$X)
  beta <- unname(par$beta_sd_mu[
    offset + seq_len(ncol(sd2$X))
  ])
  eta <- as.vector(sd2$X %*% beta)
  names(eta) <- sd2$group_levels
  if (!is.null(dpar)) {
    row_index <- sd2$row_index[[dpar]]
    eta <- eta[row_index]
    names(eta) <- sd2$group_levels_list[[dpar]]
  }
  eta
}

sd_phylo2_group_values <- function(par, spec, dpar = NULL) {
  eta <- sd_phylo2_group_log_values(par, spec, dpar = dpar)
  out <- drm_exp_sd_logscale_guarded(
    drm_softclamp_log_sd(eta, spec$tmb_data)
  )
  names(out) <- names(eta)
  out
}

# Keep the R extraction/simulation surfaces numerically aligned with the TMB
# overflow guard. This is not the configurable residual log-sigma clamp.
DRM_SD_LOGSCALE_OVERFLOW_LIMIT <- 700

drm_exp_sd_logscale_guarded <- function(eta) {
  exp(pmin(as.numeric(eta), DRM_SD_LOGSCALE_OVERFLOW_LIMIT))
}

biv_phylo_node_sd_values <- function(par, spec) {
  phylo_mu <- spec$structured$phylo_mu
  sd_phylo <- spec$random_scale$phylo
  dpars <- phylo_mu_dpars(phylo_mu)
  n_phylo <- phylo_mu$n_re
  scalar_sd <- exp(unname(par$log_sd_phylo[seq_along(dpars)]))
  out <- rep(scalar_sd, each = n_phylo)
  sd_group <- sd_phylo_group_values(par, spec)
  node_row <- sd_phylo$node_sd_row0
  direct <- node_row >= 0L
  out[direct] <- sd_group[node_row[direct] + 1L]
  endpoint <- rep(seq_along(dpars), each = n_phylo)
  out[!direct & endpoint %in% unname(sd_phylo$target_endpoint)] <- NA_real_
  out
}

transform_independent_random_effects <- function(latent, log_sd, re) {
  sd_by_term <- exp(unname(log_sd[seq_len(re$n_terms)]))
  values <- numeric(re$n_re)
  for (idx in seq_len(re$n_re)) {
    term <- re$term_id0[[idx]] + 1L
    values[[idx]] <- sd_by_term[[term]] * latent[[idx]]
  }
  values
}

transform_sigma_random_effects <- function(
  latent,
  par,
  re_sigma,
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re),
  sd_by_effect_override = NULL
) {
  sd_by_term <- exp(unname(par$log_sd_sigma[seq_len(re_sigma$n_terms)]))
  sd_by_effect <- sd_by_term[re_sigma$term_id0 + 1L]
  if (!is.null(sd_by_effect_override)) {
    if (length(sd_by_effect_override) != re_sigma$n_re) {
      cli::cli_abort("Internal error: sigma SD overrides do not align with random effects.")
    }
    use_override <- !is.na(sd_by_effect_override)
    sd_by_effect[use_override] <- sd_by_effect_override[use_override]
  }
  rho_mu_sigma <- if (re_mu_sigma$n_cors > 0L) {
    DRM_RE_CORR_GUARD * tanh(unname(par$eta_cor_mu_sigma[seq_len(re_mu_sigma$n_cors)]))
  } else {
    numeric()
  }
  mu_latent <- unname(par$u_mu)

  values <- numeric(re_sigma$n_re)
  for (idx in seq_len(re_sigma$n_re)) {
    u_cond <- latent[[idx]]
    cross_cor_id <- re_mu_sigma$sigma_cross_cor_id0[[idx]] + 1L
    if (cross_cor_id > 0L) {
      rho_i <- rho_mu_sigma[[cross_cor_id]]
      mu_idx <- re_mu_sigma$sigma_cross_mu_index0[[idx]] + 1L
      u_cond <- rho_i * mu_latent[[mu_idx]] + sqrt(1 - rho_i^2) * latent[[idx]]
    }
    values[[idx]] <- sd_by_effect[[idx]] * u_cond
  }
  values
}

sigma_sd_by_random_effect <- function(par, spec) {
  re_sigma <- spec$random$sigma
  sd_model <- spec$random_scale$sigma
  if (!is.list(sd_model) || !isTRUE(sd_model$n_models > 0L)) {
    return(NULL)
  }
  row_map <- sd_model$re_sd_row0
  if (length(row_map) != re_sigma$n_re) {
    cli::cli_abort("Internal error: sigma SD rows do not align with random effects.")
  }
  target <- which(row_map >= 0L)
  if (length(target) == 0L) return(NULL)
  group_sd <- rep(NA_real_, nrow(sd_model$X))
  for (dpar in sd_model$dpars) {
    rows <- sd_model$row_index[[dpar]]
    values <- sd_sigma_group_values(par, spec, dpar = dpar)
    group_sd[rows] <- unname(values)
  }
  group_row <- row_map[target] + 1L
  out <- rep(NA_real_, re_sigma$n_re)
  out[target] <- group_sd[group_row]
  out
}

transform_biv_sigma_random_effects <- function(
  latent,
  par,
  re_sigma,
  re_mu_sigma = empty_mu_sigma_random_covariance(re_sigma$n_re)
) {
  sd_by_term <- exp(unname(par$log_sd_sigma[seq_len(re_sigma$n_terms)]))
  rho_sigma <- if (re_sigma$n_cors > 0L) {
    DRM_RE_CORR_GUARD * tanh(unname(par$eta_cor_sigma[seq_len(re_sigma$n_cors)]))
  } else {
    numeric()
  }
  rho_mu_sigma <- if (re_mu_sigma$n_cors > 0L) {
    DRM_RE_CORR_GUARD * tanh(unname(par$eta_cor_mu_sigma[seq_len(re_mu_sigma$n_cors)]))
  } else {
    numeric()
  }
  mu_latent <- unname(par$u_mu)

  values <- numeric(re_sigma$n_re)
  for (idx in seq_len(re_sigma$n_re)) {
    term <- re_sigma$term_id0[[idx]] + 1L
    u_cond <- latent[[idx]]
    cor_id <- re_sigma$re_cor_id0[[idx]] + 1L
    if (cor_id > 0L) {
      rho_i <- rho_sigma[[cor_id]]
      pair <- re_sigma$re_pair_index0[[idx]] + 1L
      u_cond <- rho_i * latent[[pair]] + sqrt(1 - rho_i^2) * latent[[idx]]
    }
    cross_cor_id <- re_mu_sigma$sigma_cross_cor_id0[[idx]] + 1L
    if (cross_cor_id > 0L) {
      rho_i <- rho_mu_sigma[[cross_cor_id]]
      mu_idx <- re_mu_sigma$sigma_cross_mu_index0[[idx]] + 1L
      u_cond <- rho_i * mu_latent[[mu_idx]] + sqrt(1 - rho_i^2) * u_cond
    }
    values[[idx]] <- sd_by_term[[term]] * u_cond
  }
  values
}

format_random_effect_values <- function(latent, values, re) {
  names(values) <- re$value_names
  by_term <- vector("list", re$n_terms)
  names(by_term) <- re$labels
  start <- 1L
  for (k in seq_len(re$n_terms)) {
    n_group <- length(re$groups[[k]])
    idx <- seq.int(start, length.out = n_group)
    by_term[[k]] <- values[idx]
    names(by_term[[k]]) <- re$groups[[k]]
    start <- start + n_group
  }

  names(latent) <- re$value_names
  list(values = values, latent = latent, terms = by_term)
}
