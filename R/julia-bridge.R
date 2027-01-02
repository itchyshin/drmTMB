# DRM.jl returns bridge coefficient names as "<block>_<coefficient>". Splitting
# at the FIRST underscore is wrong twice over: block names contain underscores
# ("sd_phylo", "resd_mu", "resd_sigma") and so do coefficient names
# ("log_mass_z"). `sd_phylo_log_mass_z` split naively yields dpar "sd" and term
# "phylo_log_mass_z", which then breaks profile/bootstrap targeting. Match the
# LONGEST known block prefix instead.
drm_julia_bridge_blocks <- function() {
  c(
    "sd_phylo", "resd_mu", "resd_sigma", "resd", "resid", "recov", "phylocov",
    "sigma1", "sigma2", "rho12", "mu1", "mu2", "cutpoints", "range",
    "sigma", "sd", "mu", "nu", "zi", "hu", "zoi", "coi"
  )
}

drm_julia_split_coef_name <- function(nm) {
  blocks <- drm_julia_bridge_blocks()
  blocks <- blocks[order(nchar(blocks), decreasing = TRUE)]
  dpar <- character(length(nm))
  term <- character(length(nm))
  for (i in seq_along(nm)) {
    if (grepl("^sdtarget_[[:xdigit:]]+_", nm[[i]])) {
      dpar[[i]] <- sub("^(sdtarget_[[:xdigit:]]+)_.*$", "\\1", nm[[i]])
      term[[i]] <- substring(nm[[i]], nchar(dpar[[i]]) + 2L)
      next
    }
    hit <- blocks[startsWith(nm[i], paste0(blocks, "_"))]
    if (length(hit) > 0L) {
      dpar[i] <- hit[[1L]]
      term[i] <- substring(nm[i], nchar(hit[[1L]]) + 2L)
    } else {
      dpar[i] <- sub("_.*$", "", nm[i])
      term[i] <- sub("^[^_]+_", "", nm[i])
    }
  }
  list(dpar = dpar, term = term)
}

julia_bridge_supported_dpars <- function() {
  c(
    "mu",
    "sigma",
    "nu",
    "zi",
    "hu",
    "zoi",
    "coi",
    "mu1",
    "mu2",
    "sigma1",
    "sigma2",
    "rho12"
  )
}

drm_julia_intentional_gates <- function() {
  data.frame(
    gate_id = c(
      "base_weights",
      "base_impute",
      "base_control",
      "base_missing_predictor_model",
      "base_missing_response_nongaussian",
      "biv_invalid_partial_phylo",
      "biv_rho12_phylo",
      "structured_unsupported_family",
      "structured_sigma_predictor",
      "structured_precision_slot",
      "xfam_missing_route",
      "xfam_rho12_formula",
      "xfam_dispersionless_sigma",
      "structured_marker_slope",
      "fe_only_random_effects",
      "unadmitted_predictor_dpar",
      "ordinary_mean_re_unlabelled",
      "gaussian_ordinary_re_factor_fe"
    ),
    route = c(
      rep("base", 5),
      rep("bivariate_phylo", 2),
      rep("structured", 3),
      rep("cross_family", 3),
      "structured",
      "fe_only",
      "dpar_scope",
      "ordinary_re",
      "ordinary_re"
    ),
    guard = c(
      "weights",
      "impute",
      "control",
      "missing predictor",
      "missing response",
      "invalid partial bivariate phylo",
      "rho12 phylo",
      "structured family",
      "structured sigma",
      "structured matrix slot",
      "cross-family missing",
      "cross-family rho12",
      "cross-family dispersion",
      "structured marker non-intercept slope",
      "fe-only random effect / sd submodel",
      "predictor on an undeclared dpar",
      "ordinary mean (1 | g) without a resd label",
      "Gaussian ordinary (1 | g) with a factor fixed effect"
    ),
    family_type = c(
      "gaussian",
      "gaussian",
      "gaussian",
      "gaussian",
      "poisson",
      "biv_gaussian",
      "biv_gaussian",
      "beta",
      "gaussian",
      "gaussian",
      "gaussian+poisson",
      "gaussian+poisson",
      "gaussian+poisson",
      "gamma",
      paste(drm_julia_fe_only_fence_families(), collapse = "+"),
      paste(drm_julia_narrowed_predictor_dpar_families(), collapse = "+"),
      paste(drm_julia_ordinary_mean_re_unlabelled_families(), collapse = "+"),
      "gaussian"
    ),
    syntax = c(
      "weights = ...",
      "impute supplied without missing = miss_control(predictor = \"model\")",
      "control = drm_control(optimizer = list(iter.max = ...))",
      "missing = miss_control(predictor = \"model\") without a matching impute model",
      "missing = miss_control(response = \"include\") with poisson()",
      "bivariate phylo on only one axis or on three axes",
      "phylo() term in rho12",
      "relmat() with beta_family()",
      "structured relmat() with sigma ~ x",
      "relmat(..., Q = Q)",
      "cross-family response missingness",
      "cross-family rho12 formula",
      "cross-family sigma formula on dispersionless axis",
      "phylo(1 + x | g) / relmat(1 + x | g) / animal(1 + x | g) / spatial(1 + x | g)",
      "(1 | g) / (1 + x | g) / sd(g) ~ ... on a fe = TRUE, non-phylo_only/locscale_phylo/slope_phylo/structured registry family",
      "<dpar> ~ <predictor> on a dpar outside the family's registry predictor_dpars declaration (e.g. tweedie nu ~ z)",
      "(1 | g) on mu for a phylo_only/structured/locscale family that is not gaussian",
      "y ~ x + f + (1 | g) with f a factor, family = gaussian()"
    ),
    r_bridge_status = "intentional_error",
    drmjl_status = c(
      "unsupported payload",
      "joint payload requires predictor=model and an additive mi term",
      "Julia supports only g_tol and algorithm controls",
      "joint payload requires an explicit matching impute model",
      "not audited for non-Gaussian masks",
      "bivariate phylo route admits q2 mu1/mu2 or q4 all four axes only",
      "unsupported q4 PLSM axis",
      "general-covariance route is narrower than R grammar",
      "general-covariance route is narrower than R grammar",
      "covariance matrix route only",
      "cross-family route requires complete axes",
      "latent rho route only",
      "dispersionless axis",
      "univariate routes refuse a non-intercept marker lhs (DRM.jl#621)",
      "The bridge admits exact family-specific ordinary SD routes for selected families; unsupported random-effect and SD formula shapes remain rejected.",
      "DRM.jl accepts a design matrix for the dpar and fits; the NATIVE drmTMB engine refuses the same cell",
      "DRM.jl echo requires a resd label the R payload does not send for ordinary mean (1 | g)",
      "conditional-components entry omits labels=true, so factor names come back as f: b instead of fb"
    ),
    message_pattern = c(
      "weights",
      "predictor.*model",
      "does not support .*control",
      "impute",
      "missing.*route",
      "requires either q2.*mu1/mu2|q4 all-four-axis|Missing phylogenetic axis",
      "Unsupported phylogenetic axis",
      "routes general-covariance structured terms for Gaussian, Poisson, NB2, and Gamma",
      "requires .*sigma ~ 1",
      "only with a covariance matrix supplied as .*K",
      "missing.*routes",
      "rho12.*not wired",
      "cannot fit .*sigma2.*dispersion",
      "cannot fit a random slope",
      # `\\s+` (not a literal space) between the closing backtick and
      # "(fixed-effect)": cli wraps the message at 80 columns for the three
      # longest family names (truncated_nbinom2, zero_one_beta,
      # cumulative_logit) and beta_binomial, replacing that space with a
      # newline -- a literal space here matched only the short-name group
      # (measured FALSE for the four above under Rscript at
      # cli.condition_width = 80; TRUE at = Inf for all seven).
      "only on the .fe.\\s+\\(fixed-effect\\)",
      # `\\s+` for the same reason as the row above: cli wraps at 80 columns and
      # turns the spaces inside this phrase into newlines plus indent.
      "must\\s+be\\s+intercept-only",
      "does not yet send a residual-SD label",
      "does not yet match factor coefficient names"
    ),
    review_due = "before 0.2.0 bridge promotion",
    evidence_url = c(
      rep("https://github.com/itchyshin/drmTMB/issues/544", 10),
      rep("https://github.com/itchyshin/gllvmTMB/issues/488", 3),
      "https://github.com/itchyshin/drmTMB/issues/1146",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/1224",
      "https://github.com/itchyshin/drmTMB/issues/1551",
      "https://github.com/itchyshin/drmTMB/issues/1567"
    ),
    action = "error",
    evidence = c(
      "DRM.jl bridge payload has no weights slot.",
      "The joint Gaussian/Bernoulli predictor payload is admitted only with complete model specification.",
      "The public Julia bridge accepts drm_control(optimizer = list(g_tol = ..., algorithm = ...)); TMB-only controls and iteration caps refuse before JuliaCall.",
      "Modelled predictors require a matching impute entry; unsupported families remain separate gaps.",
      "Observed-response masks are admitted only for Gaussian bridge cells.",
      "DRM.jl bivariate phylo bridge expects either q2 terms on mu1/mu2 or q4 terms on mu1, mu2, sigma1, and sigma2.",
      "DRM.jl q4 PLSM does not take a phylogenetic residual-correlation axis.",
      "DRM.jl general-covariance bridge is limited to Gaussian, Poisson, NB2, and Gamma.",
      "DRM.jl general-covariance bridge currently requires sigma ~ 1.",
      "DRM.jl bridge consumes covariance/relatedness matrices, not precision slots.",
      "Cross-family bridge currently drops missing rows and requires complete axes.",
      "Cross-family dependence is latent rho from the engine, not an R rho12 formula.",
      "Poisson and Binomial cross-family axes have no dispersion sub-model.",
      "Verified live at the pin (430ef64cc, 2026-09-05): bf(y ~ phylo(1 + x | species, tree = tree)), family = Gamma(link = \"log\"), engine = \"julia\" reaches DRM.jl and DRM.jl's own _check_phylo_re_lhs throws \"phylo(1 + x | species) is not implemented on the univariate routes -- only phylo(1 | species) (intercept) is\" (DRM.jl#620/#621). This R-side gate moves that same refusal before Julia boots, defense-in-depth (drmTMB#1146), so it holds even if a future change to the more specific per-route checks reopens the gap. RE-MEASURED 2026-09-05 at DRM.jl 345892520 (origin/main): the DRM.jl half of that sentence is NOW STALE FOR GAUSSIAN. DRM.jl 1a041d089 (its #644) implements the Gaussian two-SD phylogenetic random slope and widens _bridge_render_formula_block (src/bridge.jl); its test/test_phylo_slope_two_sd.jl was re-run in that session and passes 51 of 51 assertions in 21.5 s, including a same-target drmTMB oracle. So for family = gaussian() this gate is drmTMB's OWN fence, not the engine's: drm_julia_marker_slope_pin_supports() is still FALSE and drm_julia_phylo_payload() admits the slope shape only for drm_julia_slope_phylo_families() (nbinom2, poisson, gamma, beta), which route to DRM.jl's CORRELATED _fit_corr_locscale rather than the INDEPENDENT two-SD model #620 added. Lifting it is a route-widening (registry column + a family-aware pin switch + sdpars/corpars translation for the two-SD block), not a one-line flip. Measured refusal, with a positive control that fitted, at DRM.jl@345892520:docs/dev-log/evidence/parity-classc.tsv (cell_id gaussian_phylo_slope_fence).",
      "Measured 2026-09-05 with DRM_JL_PATH unset: student(), lognormal(), truncated_nbinom2(), zero_one_beta(), and beta_binomial() random-effect shapes (a mean-side and a scale-side (1 | g), and truncated_nbinom2's (1 + x | g) slope) all reached drm_julia_setup() on origin/main -- the fe = TRUE registry column admits the family before phylo_only/locscale_phylo/slope_phylo/structured are ever checked, so those columns being FALSE for this cohort did not stop the family tag. relmat()/animal()/spatial() markers are NOT part of this gate: they are already refused upstream by drm_julia_structured_family_tag() (measured: student() + relmat(1 | g, K = K) aborts there, before this fence's call site, since drm_julia_has_structured_term() dispatches before drm_julia_family_tag() runs). On 2026-10-24, a complete-response cumulative-logit numeric-slope SD bridge test passed 16 focused expectations; the exact route and its boundaries are documented in docs/dev-log/after-task/2026-10-24-julia-cumulative-logit-sd-bridge-parity.md."
,
      "Measured 2026-09-05 (drmTMB 2fcbb0fbf, DRM.jl aee371cc9, n = 200, seed 20260905): bf(y ~ x, sigma ~ 1, nu ~ z) with family = tweedie() FIT through engine = \"julia\" at logLik -259.84074955 while engine = \"tmb\" REFUSED it (\"tweedie() currently supports only intercept-only nu ~ 1\"). The same class had already been measured on two bivariate families the same night -- biv_student sigma1 ~ z at -466.43141436 (drmTMB#1217) and biv_lognormal sigma1 ~ x at -71.4056477 (drmTMB#1216), both refused natively -- because the fe-only fence exempted bivariate families by NAME PREFIX. The exemption is now declared per family (predictor_dpars in R/julia-family-registry.R) and enforced for every family at once, before Julia starts. Control: tweedie nu ~ 1 still fits at -260.40627451, and biv_gaussian sigma1 ~ z / rho12 ~ z fit identically on both engines (-581.96907656 / -583.57416739, n = 200 seed 6401).",
      "Measured sweep-oct16 t5/t6 (drmTMB#1551): poisson(), Gamma(), nbinom2(), beta_family(), and binomial() with an ordinary mean (1 | g) pass admission, run the Julia fit, then abort at the resd coef_labels echo. Gaussian (1 | g) keeps the conditional-components route. Option 1 of the issue refuses in R before Julia starts. Sending resd plus marginal = Laplace would widen the experimental Julia engine and is left out.",
      "Measured sweep-oct16 t6 (drmTMB#1567): Gaussian y ~ x + f + (1 | g) with f a factor runs the Julia fit on the conditional-components route, then aborts because DRM.jl returns f: b / f: c while drmTMB expects fb / fc. Numeric-only Gaussian (1 | g) and Gaussian factor FE without a bar still reach setup. Option 1 of the issue refuses in R before Julia starts. Sending labels=true plus a resd label would widen the experimental Julia engine and is left out."
    ),
    issue = "drmTMB#544",
    stringsAsFactors = FALSE
  )
}

# V1.0 PIN AND THE mi() DELTA (D-180 #1, owner decision 2026-08-28). The
# DRM.jl v1.0 twin claim is measured against a PINNED drmTMB reference; later
# drmTMB movement is a tracked delta, never a silent widening of the claim.
# FENCED OUT of the v1.0 twin claim, by decision: the mi() missing-data axis
# added 2026-08-17..28 -- two independent Gaussian mi() terms (#963/#1086) and
# per-family response has_mi for Gamma (#1088), LogNormal (#1092),
# BetaBinomial (#1094), NB2 (#1095), Student (#1096), ZIP (#962/#1097), an
# axis still moving at fence time. DRM.jl's counterpart (#49 FIML) stays
# PARKED; matching this axis is the designated post-1.0 headline once it
# stabilises. This comment is the delta-note of record; the rows below are
# the admitted v1.0 comparison surface.
drm_julia_capability_comparison <- function() {
  data.frame(
    capability_id = c(
      "base_gaussian_location_scale",
      "biv_gaussian_residual",
      "gaussian_phylo_mean",
      "gaussian_response_mask",
      "biv_q4_phylo_reml",
      "phylo_count_large_p",
      "phylo_gamma_beta_binomial",
      "general_covariance_structured",
      "cross_family_latent",
      "engine_control_surface",
      "plain_binomial_nonphylo",
      "location_scale_scale",
      "fe_student",
      "fe_lognormal",
      "fe_gamma",
      "fe_poisson",
      "fe_nbinom2",
      "fe_beta",
      "zi_poisson",
      "zi_nbinom2",
      "hurdle_nbinom2",
      "gaussian_random_intercept_mu",
      "gaussian_random_slope_mu",
      "gaussian_sigma_random_intercept",
      "fe_beta_binomial",
      "fe_cumulative_logit",
      "fe_skew_normal",
      "fe_tweedie",
      "fe_zero_one_beta",
      "fe_truncated_nbinom2",
      "accessor_chibar_boundary",
      "accessor_model_comparison",
      "accessor_variance_ratio",
      "fe_biv_lognormal",
      "fe_biv_student",
      "gaussian_reml_location_scale",
      "gaussian_reml_random_intercept_mu"
    ),
    route = c(
      "base",
      "base",
      "phylo",
      "base",
      "bivariate_phylo",
      "phylo",
      "phylo",
      "structured",
      "cross_family",
      "base",
      "base",
      "phylo",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "base",
      "accessor",
      "accessor",
      "accessor",
      "base",
      "base",
      "reml",
      "reml"
    ),
    syntax = c(
      "bf(y ~ x, sigma ~ z), family = gaussian(), engine = \"julia\"",
      "bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1), family = biv_gaussian(), engine = \"julia\"",
      "bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1), family = gaussian(), engine = \"julia\"",
      "missing = miss_control(response = \"include\") for Gaussian cells",
      "biv_gaussian() q4 phylo on mu1, mu2, sigma1, sigma2 with REML = TRUE",
      "poisson()/nbinom2() with phylo(1 | group, tree = tree)",
      "Gamma()/beta_family()/stats::binomial() with phylo(1 | group, tree = tree)",
      "relmat(1 | group, K = K) for supported one-response families",
      "c(gaussian(), poisson()) cross-family latent-rho route",
      "drm_control(optimizer = list(g_tol = ..., algorithm = ...))",
      "stats::binomial() without phylo() through engine = \"julia\"",
      "bf(y ~ x + phylo(1 | sp, tree = tr), sigma ~ x, sd(sp, level = \"phylogenetic\") ~ x), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1, nu ~ 1), family = student(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1), family = lognormal(), engine = \"julia\"",
      "bf(y ~ x), family = Gamma(link = \"log\"), engine = \"julia\"",
      "bf(y ~ x), family = poisson(), engine = \"julia\"",
      "bf(y ~ x), family = nbinom2(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1), family = beta_family(), engine = \"julia\"",
      "bf(y ~ x, zi ~ x), family = poisson(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1, zi ~ 1), family = nbinom2(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1, hu ~ 1), family = truncated_nbinom2(), engine = \"julia\" -- ONE call on both engines since 2026-09-05; the bridge also still accepts the older nbinom2() + hu spelling, which native refuses",
      "bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), engine = \"julia\"",
      "bf(y ~ x + (1 + x | g), sigma ~ 1), family = gaussian(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ (1 | g)), family = gaussian(), engine = \"julia\"",
      "bf(cbind(successes, failures) ~ x, sigma ~ z), family = beta_binomial(), engine = \"julia\"",
      "bf(score ~ x), family = cumulative_logit(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ z, nu ~ 1), family = skew_normal(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ z, nu ~ 1), family = tweedie(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ z, zoi ~ w, coi ~ v), family = zero_one_beta(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ 1), family = truncated_nbinom2(), engine = \"julia\"",
      "lrt_boundary(full, reduced, q = 1) / chibar_pvalue(stat, q) on two engine = \"julia\" fits",
      "aicc(fit) / anova(fit) / weights(fit) / update(fit) on an engine = \"julia\" fit",
      "heritability(fit) / icc(fit) / repeatability(fit) on an engine = \"julia\" fit",
      "bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1), family = biv_lognormal(), engine = \"julia\"",
      "bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, nu = ~1, rho12 = ~1), family = biv_student(), engine = \"julia\"",
      "bf(y ~ x, sigma ~ z), family = gaussian(), REML = TRUE, engine = \"julia\"",
      "bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(), REML = TRUE, engine = \"julia\""
    ),
    r_bridge_status = c(
      "supported",
      "supported",
      "experimental",
      "supported",
      "experimental",
      "experimental",
      "experimental",
      "experimental",
      "experimental",
      "experimental",
      "supported",
      "experimental",
      "supported",
      "supported",
      "supported",
      "supported",
      "supported",
      "supported",
      "supported",
      "supported",
      "partial",
      "experimental",
      "experimental",
      "experimental",
      "partial",
      "partial",
      "supported",
      "supported",
      "supported",
      "supported",
      "supported",
      "partial",
      "unsupported",
      "partial",
      "partial",
      "experimental",
      "experimental"
    ),
    drmjl_status = c(
      "default DRM.jl Gaussian location-scale path",
      "DRM.jl biv_gaussian residual rho12 path (Hopper Phase 1.5 #5)",
      "DRM.jl first Gaussian phylo-mean path (Hopper Phase 1.5 #5)",
      "Gaussian observed-response mask path",
      "q4 PLSM REML path when installed DRM.jl supports it",
      "large-p sparse phylo path",
      "guarded non-Gaussian phylo path",
      "general-covariance path for Gaussian, Poisson, NB2, and Gamma",
      "latent-rho mixed-family path; API drift is tracked in tests",
      "Julia-native g_tol / algorithm (plus q4_vcov on the bivariate q4 route) on the base bridge; EVERY other drm_control() field refuses before JuliaCall, from a set derived from drm_control() itself",
      "Workflow G FE bridge cell (binomial-trials) via drm_bridge",
      "DRM.jl sd(group)/sd(group, phylogenetic) location-scale-scale routes (DRM.jl #544/#545)",
      "Workflow G FE bridge cell (student, nu dpar) via drm_bridge",
      "Workflow G FE bridge cell (lognormal) via drm_bridge",
      "Workflow G FE bridge cell (gamma, log link) via drm_bridge",
      "Workflow G FE bridge cell (poisson) via drm_bridge",
      "Workflow G FE bridge cell (nbinom2) via drm_bridge",
      "Workflow G FE bridge cell (beta) via drm_bridge",
      "Workflow G FE bridge cell (poisson + zi dpar) via drm_bridge",
      "Workflow G FE bridge cell (nbinom2 + zi dpar) via drm_bridge",
      "Workflow G FE bridge cell (truncated_nbinom2 + hu dpar; DRM.jl's TruncatedNegBinomial2() delegates an `hu` part to its NegBinomial2 hurdle kernel _fit_negbin2_hu) via drm_bridge",
      "Gaussian mean random intercept (Woodbury spine; ML and Patterson-Thompson REML, DRM.jl #439/#624)",
      "Gaussian correlated intercept+slope block on mu (_fit_correlated_ranef_gaussian, log-Cholesky recov_ block); ML only",
      "Gaussian random intercept on log-sigma with fixed-effect mean, integrated by 32-node Gauss-Hermite quadrature (_fit_sigma_ranef_gaussian); ML only",
      "DRM.jl BetaBinomial fixed-effect path (src/betabinomial.jl; trials as per-row bridge context, src/bridge.jl _bridge_trials)",
      "Workflow G FE bridge cell (cumulative_logit, ordinal cutpoints block) via drm_bridge",
      "Workflow G FE bridge cell (skew_normal, mu/sigma/nu) via drm_bridge (DRM.jl PR #641 five-line _bridge_family case)",
      "Workflow G FE bridge cell (tweedie, mu/sigma/nu dpars) via drm_bridge",
      "Workflow G FE bridge cell (zero_one_beta, mu/sigma/zoi/coi dpars) via drm_bridge",
      "Workflow G FE bridge cell (truncated_nbinom2, mu/sigma dpars) via drm_bridge",
      "DRM.jl chibar_pvalue/lrt_boundary (src/chibar.jl)",
      "DRM.jl aicc/lrtest/weights/update (src/comparison.jl)",
      "DRM.jl heritability/icc (src/heritability.jl) operates on fit.theta and its vcov",
      "DRM.jl LogNormal bivariate path (src/bivariate_lognormal.jl; _bridge_family maps the biv_lognormal tag to LogNormal() at src/bridge.jl:634, bivariate-ness carried by the FORMULA as for biv_gaussian; the change-of-variables Jacobian is added by _lognormal_jacobian_shift after the bivariate Gaussian kernel fits the logged data)",
      "DRM.jl bivariate Student-t scatter route (src/bivariate_student.jl); _bridge_family() maps the biv_student tag to Student() and the keyed mu1/mu2 parts select the bivariate formula (src/bridge.jl)",
      "Restricted maximum likelihood on the fixed-effect Gaussian location-scale model (DRM.jl profiles beta_mu out by GLS; #624 census item 1)",
      "Restricted maximum likelihood on a single Gaussian mean random intercept (Woodbury spine, Patterson-Thompson; DRM.jl #439/#624)"
    ),
    claim_status = c(
      "covered",
      "covered",
      "covered",
      "covered",
      "covered",
      "covered",
      "covered",
      "covered",
      "partial",
      "experimental",
      "covered",
      "covered",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "experimental",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "partial",
      "unsupported",
      "partial",
      "partial",
      "experimental",
      "experimental"
    ),
    evidence_url = c(
      rep("https://github.com/itchyshin/drmTMB/issues/544", 8),
      "https://github.com/itchyshin/gllvmTMB/issues/488",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/569",
      "https://github.com/itchyshin/DRM.jl/issues/545",
      rep("https://github.com/itchyshin/drmTMB/issues/544", 9),
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",

      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/DRM.jl/issues/641",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/1116",
      "https://github.com/itchyshin/drmTMB/issues/1117",
      "https://github.com/itchyshin/drmTMB/issues/1115",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/544",
      "https://github.com/itchyshin/drmTMB/issues/1142",
      "https://github.com/itchyshin/drmTMB/issues/1142"
    ),
    claim_boundary = c(
      "Route C Gaussian location-scale. All four design/168 limbs met: implementation; focused tests (test/parity/runparity_bridge.jl gaussian-locscale); public docs (docs/src/r-julia-bridge.md); and interval evidence (parity-se.tsv se_gaussian_location_scale, 1.499e-07 abs / 2.169e-06 rel, with a negative control in the same table). The live TMB parity remains OPT-IN by design -- its gate is CRAN-safety motivated (an unguarded live-Julia test once hung win-builder ~10,448s) -- but it is no longer an unverified assumption: measured 2026-08-24, |d_loglik| = 6.257e-09, max|d_coef| = 5.456e-06. NOT interval COVERAGE. PHASE 1.5 CAP LIFTED 2026-08-25 (owner decision, Shinichi). The evidence recorded above already met the design/168 four-limb bar; the cap was a CRAN-facing governance choice, not an evidence one, and the owner has now made that call. D-164 continues to hold the RELEASE -- no CRAN submission is authorised -- but it never held the ledger. WHAT THIS PROMOTION CLAIMS: implemented, tested, publicly documented, and carrying interval/diagnostic evidence. WHAT IT DOES NOT CLAIM: interval COVERAGE -- the interval_status fence on this row is UNCHANGED and every 'NOT interval coverage' qualifier above still stands. PROMOTED experimental -> partial on the bridge axis 2026-09-02 (docs/dev-log/plan/2026-09-01-bridge-promotion-wave1.md): same-target SE parity 1.498725653859e-07 abs / 2.169e-06 rel (SE_PASS), route runs unopted non-interactively post-#1112. PROMOTED r_bridge_status partial -> supported 2026-09-05 (leaf A8, G3 bridge-side inference qualification, docs/dev-log/evidence/julia-r-parity/p2-g3/g3-qualification-receipt.md): engine=\"julia\" vs engine=\"tmb\" on the committed gaussian-locscale fixture, target fixef:mu:x -- both converged; wald delta 6.698e-09/6.695e-09; profile delta 2.797e-06/5.889e-07 (tol 1e-4, both PASS); bootstrap (R=99, independent RNG streams -- seed is not honoured identically across engines, so this compares distributions not draws) tmb=[-0.753364,-0.538943] julia=[-0.739446,-0.544052], both 0/99 replicates failed, intervals OVERLAP; julia estimator=ML (the #1155 estimator-authority cross-check runs unconditionally inside the bridge at fit time and passed on every cell in this receipt). Bridge-side profile/bootstrap inference (G3) is QUALIFIED for this route on this cell -- one fixture, one target; not a coverage claim. BOOTSTRAP CAVEAT (Fisher review 2026-09-05): the bootstrap comparison is OVERLAP ONLY, not agreement within tolerance -- the Julia interval sits nested inside the TMB interval (R = 99, 0/99 failed on both engines) and no same-seed design exists across engines; the promotion rests on the profile and Wald agreement (<= 7.2e-06).",
      "Route B residual rho12. Same-target live tmb-vs-julia parity, name-matched: coefficients 9.861e-07 (7/7), SE 9.176e-08 abs / 1.835e-06 rel (cross-confirmed independently by tools/parity_se.R on the same draw, with a negative control in the same table), logLik 1.307e-11; comparator build recorded via drmtmb_code_hash. Evidence is ONE fixed-effects draw (n=400, one seed) -- this is result-shape and point/SE parity, NOT interval COVERAGE and NOT a phylo or cross-family claim. PHASE 1.5 CAP LIFTED 2026-08-25 (owner decision, Shinichi). The evidence recorded above already met the design/168 four-limb bar; the cap was a CRAN-facing governance choice, not an evidence one, and the owner has now made that call. D-164 continues to hold the RELEASE -- no CRAN submission is authorised -- but it never held the ledger. WHAT THIS PROMOTION CLAIMS: implemented, tested, publicly documented, and carrying interval/diagnostic evidence. WHAT IT DOES NOT CLAIM: interval COVERAGE -- the interval_status fence on this row is UNCHANGED and every 'NOT interval coverage' qualifier above still stands. PROMOTED experimental -> partial on the bridge axis 2026-09-02 (docs/dev-log/plan/2026-09-01-bridge-promotion-wave1.md): 9.17587137869158e-08 abs / 1.835e-06 rel (SE_PASS). PROMOTED partial -> supported on the bridge axis 2026-09-05 (leaf A8b): bridge-side inference (profile/bootstrap through engine=\"julia\") is now QUALIFIED for this route, which is the exact condition design/192 defines `partial` by. WHAT WAS BROKEN AND IS NOW FIXED: this route had NO profile or bootstrap target on ANY parameter. drm_julia_wald_targets() stamped profile_ready = FALSE on every row of every bivariate fit, so confint(method = \"profile\") was refused R-side before any Julia call; and on the Julia side DRM.jl _bootstrap_fit_formula() refused every BivariateDrmFormula. Fixed in DRM.jl PR #647 (bootstrap; profile needed no engine change) and in drm_julia_wald_targets(), whose bivariate rule is now a SPLIT: a bivariate fit carrying a covariance provider (tree / K / A / coords) is the STRUCTURED route and its fixed-effect rows stay not-ready, while one carrying none is this residual route and is ready on the same precondition every univariate route uses. MEASURED 2026-09-05 on the committed gaussian-bivariate-rho12 fixture (n = 180), both engines, ONE Julia session, threads = FALSE (docs/dev-log/evidence/julia-r-parity/p2-g3/a8b-biv-qualification-receipt.md): profile_targets() lists 7 profile-ready fixed-effect rows where it previously listed none, and ALL SEVEN profile to a finite interval through engine=\"julia\"; same-target agreement vs engine=\"tmb\" on fixef:mu1:x and fixef:rho12:(Intercept) is Wald 3.43e-14 / 3.43e-14 and 2.97e-07 / 4.58e-07 (bar 1e-6) and profile 2.15e-06 / 2.15e-06 and 6.45e-06 / 5.66e-06 (bar 1e-4); bootstrap R = 99 completes with 0/99 failed on BOTH engines. Estimator honesty read from the oracle, not the absence of an abort: fit$estimator == fit$bridge$estim_method == ML. WHAT `supported` DOES NOT CLAIM HERE: interval COVERAGE. One fixture, one seed, one target per block; the bootstrap comparison is DISTRIBUTIONAL OVERLAP ONLY, because the two engines draw from independent RNG streams and no same-seed design exists. Also NOT claimed: meta_V bivariate fits and a partially observed bivariate response (neither is exercised by this fixture), and the STRUCTURED bivariate route, whose fixed-effect rows remain deliberately not-ready and which has its own ledger row.",
      "Route A Gaussian phylo-mean (sigma ~ 1). All four design/168 limbs met, and the row's DEFINING parameter -- the phylogenetic SD -- is now actually compared: drmTMB 0.916577447 (correlation scale) vs DRM.jl raw re_sd x sqrt(tree height), agreeing to 1.50e-08, plus a three-height round-trip (9.37e-08 / 1.44e-08 / 3.31e-08). Its test runs in the DEFAULT suite, not behind DRM_PARITY_TESTS. NOTE the scale convention: drmTMB standardises via ape::vcv(tree, corr=TRUE) and is height-invariant; DRM.jl reports on the RAW branch-length scale -- they agree only after x sqrt(height), and the difference is invisible on a height-1 tree. Fixture reseeded 2026-08-25 (seed 404) because the previous seed-111 cell's phylo SD was UNIDENTIFIABLE (profiled nll flat over 20 orders of magnitude), so its comparison passed inside tolerance while meaning nothing (DRM.jl#483). atol_re_sd re-derived a priori from drmTMB's Wald SE. NOT interval coverage; not loc-scale phylo; not non-Gaussian phylo. INTERVAL COVERAGE NOW MEASURED (2026-08-25, Totoro, DRM.jl#468), and it does NOT promote this row. n=1000 per rung on bf(y ~ x + phylo(1|species), sigma ~ 1), MCSE ~0.007. The MEAN block is nominal at N>=128: mu:x Wald 0.950/0.950 and profile 0.953/0.952 at ntip 32/64 against nominal 0.95. At ntip=16 (N=64) everything under-covers (mu intercept Wald 0.905) -- ordinary small-sample behaviour. The interval_status fence is UNCHANGED: the approved design (pre-run section 2) makes fence removal a separate PR with a Rose audit between, and #493 should be fixed first. Evidence: docs/dev-log/evidence/2026-08-25-coverage-campaign-results.md. PHASE 1.5 CAP LIFTED 2026-08-25 (owner decision, Shinichi). The evidence recorded above already met the design/168 four-limb bar; the cap was a CRAN-facing governance choice, not an evidence one, and the owner has now made that call. D-164 continues to hold the RELEASE -- no CRAN submission is authorised -- but it never held the ledger. WHAT THIS PROMOTION CLAIMS: implemented, tested, publicly documented, and carrying interval/diagnostic evidence. WHAT IT DOES NOT CLAIM: interval COVERAGE -- the interval_status fence on this row is UNCHANGED and every 'NOT interval coverage' qualifier above still stands. RE-MEASURED 2026-08-25 on the COMPLETE grid after DRM.jl#493/#494 were fixed, and the earlier coverage note on this row is superseded. Splitting calibration from solver reliability changes the reading: CONDITIONAL on the solver returning an interval, coverage is within ~2 MCSE of nominal at every rung (mu 0.938/0.956/0.947, sigma 0.936/0.954/0.950, resd 0.944/0.938/0.944 at ntip 16/32/64, n=1000 each). The intervals this route PRODUCES are calibrated. But the solver fails to produce one at a material rate -- 313/1000 on sigma at ntip=16, 132 at 32, 24 at 64, and 44 on resd at ntip=16 (the degenerate-endpoint bug was NOT confined to the sigma axis). Marginal coverage is therefore 0.643/0.828/0.927, LOWER than the pre-fix 0.810/0.914/0.947 because a degenerate arm used to return a bogus finite bound that contained the truth about half the time and is now scored covered=0. Lower and true. THE FAILURE RATE, NOT THE CALIBRATION, IS WHAT WOULD BLOCK A COVERAGE CLAIM HERE. RECEIPT BANKED 2026-09-05 (leaf uncited-random-effects), and it is a SPLIT one. The scoreboard read this capability UNCITED on its bridge axis because no receipt row carried capability_id gaussian_phylo_mean in a table the generator joins. Measured at DRM.jl 345892520 (origin/main) against drmTMB 2fcbb0fbf, comparator build 3bbe615e, 64 tips x 3 obs, seed 404, generating phylo SD 0.7: cell gaussian_phylo_mu_ml in DRM.jl docs/dev-log/evidence/parity-classc.tsv (tools/parity_ranef.R). POINT ESTIMATES PASS -- coefficients agree to 6.216e-09, logLik to 1.001e-09, and the phylogenetic SD is 0.40507 on both engines. SEs DO NOT: 3.491e-03 relative, OVER the 1e-3 bar tools/parity_se.R argues from, and the reason is not a fluke. DRM.jl emitted two warnings during that very fit -- 'sparse-Laplace vcov: finite-difference Hessian is not positive definite at the optimum; reported SEs are not trustworthy' and 'Hessian is numerically singular at the optimum -- using a pseudo-inverse' (src/vcov_guard.jl, rcond 2.78e-08, flagged coordinate = the sparse phylo-mean variance block). So the honest reading of this receipt is: the POINT-ESTIMATE parity of this route is now citable; its bridge-side Wald SEs are NOT, and no SE claim may be built on this row until that Hessian is conditioned. That is a NEW boundary this receipt adds, not one it removes.",
      "PROMOTED partial -> covered 2026-08-27 (Phase 2, owner instruction). The named hole is CLOSED BY MEASUREMENT, not derivation: native drmTMB's own mean-phylo fits under response='include' and response='drop' are BYTE-IDENTICAL (logLik and coefficients exactly equal, same rows used) -- with rows conditionally independent given the latent field, a missing Gaussian response integrates out of its own likelihood factor entirely, so include IS drop + prediction and no missing-response likelihood exists to derive. DRM.jl (PR #517) now fits include on the phylo-MEAN cell as observed rows + FULL tree via the subset-tolerant #482 leaf matching (a fully-masked species stays in the phylo prior with no likelihood term, the sigma-phylo route's long-standing convention). EVIDENCE: include == drop asserted EXACTLY (same bytes after the row filter) in DRM.jl's default suite (test_gaussian_phylo_mean_missing_response.jl, 44 assertions incl. leak guards), to 1e-10 through the LIVE bridge with a fully-masked species (tests/testthat/test-julia-missing.R, this PR), and cross-engine drop parity measured at |d logLik| = 4e-10. BOUNDARY STILL VISIBLE: missing PREDICTORS remain gated (predictor must be 'fail'); non-Gaussian response masks remain gated; and the wrapper deliberately does NOT extend to relmat/animal/spatial mean terms, ordinary random effects, meta_V, or a phylo mean with a non-constant sigma design -- their positional row-to-level matching is not subset-safe (#482's trap) and they refuse loudly. NOT interval coverage. PROMOTED experimental -> partial on the bridge axis 2026-09-02 (docs/dev-log/plan/2026-09-01-bridge-promotion-wave1.md): include==drop equality; cross-engine |Delta logLik| approx 4e-10; live-bridge R test. That 2026-09-02 wave-1 promotion also recorded the then-standing fence, 'partial, NOT covered: bridge-side inference (profile/bootstrap through engine=\"julia\") remains unqualified (G3)'; THAT FENCE IS NOW LIFTED FOR THIS ROW and is quoted here only as history -- see the qualification immediately below. G3 QUALIFIED and PROMOTED partial -> supported 2026-09-05 (docs/dev-log/evidence/julia-r-parity/p2-g3/g3-drmjl-version-boundary-receipt.md). A8 attempted G3 on this row on 2026-09-05 and was blocked by two findings; BOTH were DRM.jl defects, root-caused and fixed as DRM.jl#646 (merged as DRM.jl#648), and this leaf re-measured the route green. MEASURED IN THIS RUN against DRM.jl main 84120ff7403c5b2582a8ce0e3b81ec54f0649022, on the SAME synthetic fixture tests/testthat/test-julia-missing.R already exercises (seed=1, n=60, y[1:6] <- NA, missing = miss_control(response = \"include\")), target fixef:mu:x: both engines converged (is_converged() TRUE on BOTH); wald agrees to 7.856e-08/7.854e-08; profile agrees to 5.129e-06/7.176e-06, inside the a-priori 1e-4 bar; bootstrap (R=99, seed=20260905) completes 0/99 failed on BOTH engines and the two percentile intervals OVERLAP (tmb [0.15791, 0.735191], julia [0.206927, 0.704157] -- independent RNG streams, so overlap and not pointwise equality is the stated bar). VERSION FLOOR, MEASURED: this promotion requires DRM.jl at or after #646. The SAME script run against the older pin 430ef64cc reports julia is_converged() FALSE and 'all 99 bootstrap replicates failed' on this row, while base_gaussian_location_scale and plain_binomial_nonphylo are byte-identical at both commits -- so the pin-vs-main difference is specific to this route and is the red control for this promotion. BOUNDARY THIS PROMOTION MUST CARRY, MEASURED IN THIS RUN (tools/parity-p2-pilot.R --g3-mask-boundary, R=199, seed=20260905, same generative model with the masked count swept): a parametric bootstrap on a masked-response fit draws each replicate response over the FULL design and refits on every row, regardless of how many rows were observed, so the resampled interval is calibrated to the complete-data sample size and is NARROWER than the observed-data Wald interval, by an amount that GROWS with the missing fraction. Ratio of bootstrap CI width to Wald CI width on the same fit, engine=\"julia\" then engine=\"tmb\": 10% masked 0.8209 / 0.8265; 30% masked 0.6652 / 0.6798; 50% masked 0.6544 / 0.6764 -- implied nominal-95 coverage 89.2%/89.5%, 80.8%/81.7%, 80.0%/81.5%. The two engines narrow by the SAME amount at every fraction, so this is a shared, pre-existing property of the replicate draw and NOT a bridge-parity defect; it was not introduced by #646 and is tracked for a cross-engine fix as drmTMB#1188. A user bootstrapping a heavily masked fit on EITHER engine gets an anti-conservative interval. STILL NOT CLAIMED: interval COVERAGE (no coverage simulation was run); non-Gaussian response masks; missing predictors; and any target other than the one profiled fixed-effect coefficient.",
      "Four-axis phylogenetic location-scale REML. All four design/168 limbs met: implementation (src/reml_q4.jl, in the module); focused tests (test_reml_q4_allaxes.jl AND test_parity_biv_q4_phylo_reml.jl, BOTH in the default suite); public documentation (docs/src/capabilities.md (Inference table, \"REML on the q=4 Laplace model\")); and same-target evidence on a fixture where BOTH engines now converge -- max |d_coef| 0.002889, inside a re-derived a-priori atol by ~15x. IMPORTANT, and previously misdiagnosed: native TMB and DRM.jl maximise the SAME restricted likelihood (both marginalise all four fixed-effect axes; drmTMB adds beta_sigma1/2 to tmb_random_names when a sigma variance component exists, R/drmTMB.R:1122-1152). They differ only by the integration constant (n_beta/2)*log(2*pi) = 5.513631; measured 5.515569, residual 0.001938. An earlier fixture note asserted a structural difference -- that was false and is retained in the fixture for traceability. Julia-side convergence on this cell required DRM.jl#484 (automatic warm restart); before it, drm()'s public kwargs could not converge here at all. STILL NOT CLAIMED: same-target BRIDGE parity (the engine='julia' path for this cell is halted by design), interval COVERAGE, and HSquared AI-REML. UPDATE 2026-08-25 (DRM.jl#477): DRM.jl's bivariate REML routes now report the NORMALISED restricted log-likelihood, matching drmTMB/TMB/lme4/glmmTMB and DRM.jl's own univariate REML routes, which had always added the constant. This row's parity tolerance was atol_loglik = 5.5436, of which 5.513631 was exactly that integration constant -- a gate that existed almost entirely to absorb an offset. It is now 0.03, the cross-optimum spread alone, passing 33/33: a 185x tightening of the evidence behind this row, not a new claim on top of it. INTERVAL COVERAGE NOW MEASURED (2026-08-25, Totoro, DRM.jl#468), and it ARGUES AGAINST promotion. n=917 of 1000 reps, MCSE 0.006-0.013, convergence 885/917 = 96.5% (much better than the pre-run feared -- #484's warm restart). A clean structural split: phylocov DIAGONAL entries are at or above nominal (L11 0.947, L22 0.943, L33 0.963, L44 0.985 i.e. conservative) while every OFF-DIAGONAL under-covers -- L21 0.874, L31 0.891, L32 0.846, L41 0.883, L42 0.877, L43 0.810, i.e. 5-11 MCSE below nominal. Consistent with Wald on a nonlinear log-Cholesky reparameterisation; the campaign establishes THAT, not WHY. rho12 is fine (profile 0.965, Wald 0.937). sigma1/sigma2 under-cover (0.895/0.881). CRITICAL LIMIT: the missing 83 reps are NOT a random subsample -- they are exactly the seeds on which the rho12 profile RUNS AWAY (99.9% CPU, zero output, stopped under D-139's overrun rule; DRM.jl#494, 22 seeds listed). Every figure here is conditioned on 'not runaway-prone' and that cannot be checked from inside the dataset. The interval_status fence is UNCHANGED and the off-diagonal numbers are why it should stay. Evidence: docs/dev-log/evidence/2026-08-25-coverage-campaign-results.md. RE-MEASURED 2026-08-25 on the COMPLETE 1000/1000 grid (the earlier 917-rep figure and its selection caveat are RETIRED -- DRM.jl#494 is fixed and all 22 previously-runaway seeds now terminate, so no figure here is conditioned on 'not runaway-prone' any more). Convergence 965/1000. The structural finding is now beyond doubt: phylocov DIAGONAL entries cover 0.974 (n=3936) while OFF-DIAGONALS cover 0.876 (n=5910), MCSE 0.003-0.004, about 25 MCSE apart. BOTH directions are calibration failures -- L43 covers 0.827 (understates uncertainty) and L44 covers 1.000 with MCSE 0.000, i.e. it covered every single time, which is not a 95 percent interval but an uninformatively wide one. rho12 is the sharpest case and the reason marginal numbers alone mislead: 0.756 marginal with 223/1000 interval failures but 0.973 conditional -- its calibration was real AND its reliability was not. These are Wald intervals on a nonlinear log-Cholesky reparameterisation; the campaign establishes THAT the split exists and its size, not WHY. Still NOT a coverage claim, and the phylocov numbers in both directions are why. SHARPENED (DRM.jl#495): the phylocov miscalibration is a SCALE-AXIS GRADIENT, not simply diagonal-vs-off-diagonal. With axes (mu1, mu2, sigma1, sigma2): diagonal MEAN entries cover 0.951 (n=1989, MCSE 0.005) -- CORRECTLY CALIBRATED, and the control proving the machinery can hit nominal on this fit; diagonal SCALE entries cover 0.997 (L44 covered 986/986, MCSE 0.000) -- uninformatively wide; and every covariance under-covers, worst at scale x scale (L43 = 0.827, 10 MCSE low). Two defects in opposite directions, and BOTH are reasons this row must not move. The discriminating test (profile vs Wald on the same fits) is proposed in #495 and needs its own D-139 estimate.",
      "PROMOTED partial -> covered 2026-08-27 (Phase 2, owner instruction). BOTH blockers this row named are fixed at source and re-measured (DRM.jl PR #517, evidence re-banked on one stamped comparator build 19ecb005): (a) THE CONVERGENCE FLAG (#491) now answers a fixed, scale-invariant question -- mean per-observation gradient <= 1e-6 -- with the Optim short-circuit removed; the old flag was anti-correlated with care (g_tol=10 reported converged at rel-gradient 1.18e-03) and the new standing gate reproduces exactly that and asserts it refused. (b) THE LARGE-P SE GAP was the finite-difference NOISE FLOOR, not a convention difference: the outer vcov Hessian used a fixed h=1e-4 on a summed, inner-solved objective whose evaluation noise grows with n; the step is now n-aware (h ~ 2.5e-7*n, clamped [1e-4, 1e-2]), diagnosed by a step-size x inner-start sweep against native TMB on identical data that ruled out solver hysteresis. RE-MEASURED: poisson_phylo_p1000 SE parity 1.178e-03 -> 3.99e-06 relative (295x), p3000 9.01e-04 -> 4.53e-06 (199x); the BEFORE numbers are the Phase 1 bank, preserved in git at DRM.jl commit c664c4b0:docs/dev-log/evidence/parity-classc.tsv (the current TSV holds only the after-fix values -- audit 2026-08-27 flagged the uncited baseline); coefficients 5e-8..1.3e-06, logLik ~1e-09; parity at p = 20, 300, 1000, 3000 all PARITY_PASS. Four limbs: implementation; tests (test_phylo_count_largep_gate.jl, 31 assertions: recovery, the raw-vs-normalised re_sd height round-trip, the converged-is-not-for-sale gate, and the FD-step shape lock); public docs (DRM.jl docs/src/capabilities.md); the SE evidence above. BOUNDARY STILL VISIBLE: p=3000 is two orders of magnitude below DRM.jl's own p=10,000 O(p) single-engine claim and NO native comparator has been attempted near that scale; native TMB scaled O(p^1.27) over the measured range (#486), so this is genuine parity on shared ground, not a DRM.jl-only regime. NOT interval coverage.",
      "PROMOTED experimental -> covered 2026-08-27 (Phase 1 of the promotion arc, owner instruction). All four design/168 limbs: implementation (DRM.jl non-Gaussian sparse-Laplace phylo route, src/sparse_laplace_glmm.jl); focused tests in DRM.jl's DEFAULT suite (test/test_gamma_beta_phylo_laplace.jl, test/test_binomial_phylo_laplace.jl); public docs (DRM.jl docs/src/capabilities.md non-Gaussian phylo table); and native-vs-native parity WITH SEs in DRM.jl docs/dev-log/evidence/parity-phylo-nongaussian.tsv, all THREE members on one stamped comparator build (f3e754a4): coefficients Gamma 6.26e-08 / Binomial 2.18e-08 / Beta 5.02e-07, logLik <= 2.9e-05, mu-block relative SE 1.49e-05 / 2.17e-07 / 1.87e-04 -- inside the 1e-3 SE bar tools/parity_se.R argues from measured headroom. HISTORY THAT MATTERS: the Binomial member was NO_NATIVE_COMPARATOR until drmTMB gained native binomial phylo() on 2026-08-17 (d30841491); re-measured 2026-08-26 it is the TIGHTEST of the three. The comparator moving made this row MORE evidenced invisibly -- caught by the #473 provenance stamping on its first real run -- and it removes the per-member evidence boundary the promotion plan expected to need. BOUNDARY: one fixture (12 tips x 6 obs, one seed); the tree is normalised to unit height because the engines' scale conventions differ by sqrt(height); the Binomial cell's phylo-SD coordinate sits at a variance boundary (DRM.jl vcov_guard flags it and uses a pseudo-inverse -- the mu-block SEs compared are unaffected, and the boundary is why the mu-only comparison is the honest one there); the evidence route is native-engine-vs-native-engine via JuliaCall, NOT the R bridge, which is why r_bridge_status stays experimental. NOT interval COVERAGE -- no interval_status fence moves here.",
      "PROMOTED partial -> covered 2026-08-27 (Phase 1 of the promotion arc, owner instruction). Supplied covariance/relatedness K with sigma ~ 1. All FOUR claimed families measured against native drmTMB and re-banked twice on stamped comparator builds (f3e754a4 on 2026-08-26, re-measured to identical values on 19ecb005 in the 2026-08-27 Phase 2 re-bank, which is the build the current parity-classc.tsv stamps): relative SE Gaussian 3.38e-07, Poisson 2.17e-06, NB2 4.79e-06, Gamma 2.17e-07; coefficients 1.6e-08..1.6e-06. THE EARLIER SE NUMBERS ON THIS ROW (Poisson 4.65e-03, NB2 6.79e-03, Gamma 4.08e-02) WERE SOLVE NOISE, NOT A CONVENTION DIFFERENCE: the promotion plan's SE-divergence diagnostic showed the Julia SE converging toward native as the inner Newton tolerance tightened, and DRM.jl#513 (newton_tol 1e-8 -> 1e-10; vcov-guard rtol recalibrated 1e-12 -> 3e-8 on 1,970 instrumented calls per arm) closed the gap -- Gamma improved 188,216x. Four limbs: implementation; focused tests in DRM.jl's default suite (test/test_relmat_counts.jl, test_relmat_counts_nb2.jl, test_relmat_counts_beta.jl); public docs (DRM.jl docs/src/capabilities.md structured-effects table); and the SE evidence above, with a negative control in parity-se.tsv from the same program. BOUNDARY UNCHANGED AND STILL VISIBLE: ONE seed/fixture per family; beta has NO_NATIVE_COMPARATOR (drmTMB refuses relmat on plain beta_family()) and is an excluded NEIGHBOUR -- the row claims exactly the four families measured; precision Q and sigma predictors remain GATED and unmeasured. NOT interval coverage.",
      "PERMANENT CLAIM_BOUNDARY (owner decision D-179 #3, 2026-08-27): this row stays `partial` by DESIGN, on the engine_control_surface pattern -- an owner-signed boundary, not a pending promotion. WHY IT CANNOT REACH `covered` ON THE PARITY BAR: drmTMB's native TMB engine accepts only c(gaussian(), gaussian()), so no native comparator for a mixed pair can exist; the only evidence route is multi-seed simulation recovery, which is deliberately NOT being spent here (one family pair, one fixture is what exists). RETRACTION OF THE PREVIOUS TEXT'S CLAIM (1): the route IS reachable from R. drmTMB(bf(...), c(gaussian(), poisson()), engine = \"julia\") dispatches through drmTMB_julia_xfam_bridge -> drm_julia_call_xfam -> DRM.fit_mixed_family, exercised by tests/testthat/test-xfam-bridge.R (54 passing assertions incl. a live Gaussian x Poisson round-trip). The earlier \"NOT reachable through the R bridge at all\" verdict inspected DRM.jl's src/bridge.jl -- the wrong LAYER: drmTMB's own marshalling reaches the engine without it. Consequently r_bridge_status = experimental is FAIR, not generous, and stands. WHAT THE ROUTE REFUSES, as excluded NEIGHBOURS (a rho12 formula would be a different model -- the correlation here is a latent scalar): rho12 formulas, random effects, structured markers, meta_V, weights, impute, non-drop missing routes. Smoke evidence: rho_latent 0.5336 on n=300 shared-latent fixture, DRM.jl formula-route == matrix-route equivalence tested (test_cross_family_formula.jl, 18 assertions (a 24 was recorded earlier and corrected by the 2026-08-27 audit)). NOT interval coverage. Revisiting this boundary is an owner decision; simulation-recovery evidence would be the price of `covered`.",
      "PERMANENT CLAIM_BOUNDARY (drmTMB#1108, resolved 2026-09-05; supersedes the next_action that used to read 'Design engine_control explicitly before relaxing the gate'). THE TWO CONTROL SURFACES ARE NOT RECONCILABLE, and this row records that rather than pending work. drm_control() describes an nlminb/TMB program; DRM.jl's drm() is a different program that runs none of it, so for most of the surface there is no counterpart to forward to and no native comparator against which a parity claim could ever be measured. WHAT CROSSES, exhaustively: optimizer$g_tol -> DRM.jl drm(; g_tol =), optimizer$algorithm -> drm(; algorithm =) (auto, gls, lbfgs, em, sparse, sparse_lbfgs), and optimizer$q4_vcov -> drm(; q4_vcov =) on the bivariate q = 4 phylogenetic route only. RENAME, on that q4 route only: optimizer$g_tol is forwarded as DRM.jl q4_g_tol (its outer-gradient tolerance) and optimizer$algorithm is refused, because that route's optimiser has no solver-selection setting. WHAT DOES NOT CROSS, by name and permanently: se, se_report_covariance, se_skip_delta_method, se_group_sd, keep_data, keep_model_frame, keep_tmb_object, sparse_fixed, aggregate_gaussian, logsigma_clamp, logsigma_clamp_margin, optimizer_preset, newton_polish, multi_start, fallback_optimizer, start, and every nlminb name inside optimizer (iter.max, eval.max, rel.tol, trace, ...). WHAT A USER SHOULD DO INSTEAD: use engine = \"tmb\" for any of them -- they are TMB-engine controls and the TMB engine is the engine that honours them. DEFECT FIXED HERE (measured live at DRM.jl pin 430ef64cc, 2026-09-05): seven of those names -- se_report_covariance, se_skip_delta_method, se_group_sd, logsigma_clamp, logsigma_clamp_margin, newton_polish, fallback_optimizer -- were SILENTLY DROPPED, not refused, because the refusal list was hand-written and named 9 of 16 non-optimizer fields. drmTMB(bf(y ~ x, sigma ~ x), engine = \"julia\", control = drm_control(newton_polish = FALSE)) returned a fit byte-identical to the default one (logLik -199.0299845089, same four coefficients): the user got neither the setting nor an error. The list is now DERIVED from drm_control() (drm_julia_unsupported_control_fields()), so a field added to drm_control() refuses without an edit to the bridge, and tests/testthat/test-julia-optimizer-controls.R asserts the classification is TOTAL over names(drm_control()). EVIDENCE THAT THE TWO ADMITTED KNOBS REACH THE ENGINE, same run: g_tol = 1 moved the fit to logLik -199.0364652191 (from -199.0299845089); algorithm = \"em\" reached DRM.jl and threw its own ArgumentError from gaussian_core.jl naming :em. algorithm = \"lbfgs\" / \"gls\" / \"sparse\" returned the same optimum as the default on this fixed-effect fixture -- the option crosses, the route converges to the same point. ROUTE ASYMMETRY, unchanged and deliberate: the structured, bivariate q2 structured, and cross-family routes accept only a DEFAULT control (drm_julia_default_control(), identical() against drm_control()), so even g_tol is refused there. NOT CLAIMED: no performance claim, no interval or coverage claim, no claim that a Julia g_tol is equivalent to any TMB tolerance. claim_status stays experimental PERMANENTLY -- it records a deliberately narrow Julia-native surface with no TMB equivalent, not unfinished work; there is no parity receipt to earn here because there is nothing to compare against.",
      "Live R Workflow G binomial-trials cell (cbind(successes, failures) ~ x) vs DRM.jl: logLik/coefficient agreement 2.48e-13, and SE agreement 1.268e-09 abs / 2.482e-08 rel (parity-se.tsv cell se_binomial_trials, measured 2026-08-24, comparator build recorded via drmtmb_code_hash) -- tighter than any of the three Gaussian SE cells. Evidence is result-shape and point/SE parity on a fixed-effect cell: NOT interval COVERAGE, no phylo, no random effects. PROMOTED experimental -> partial on the bridge axis 2026-09-02 (docs/dev-log/plan/2026-09-01-bridge-promotion-wave1.md): 1.26789215931788e-09 abs / 2.482e-08 rel, comparator hash f3e754a4. PROMOTED r_bridge_status partial -> supported 2026-09-05 (leaf A8, G3 bridge-side inference qualification, docs/dev-log/evidence/julia-r-parity/p2-g3/g3-qualification-receipt.md): engine=\"julia\" vs engine=\"tmb\" on the committed binomial-trials fixture, target fixef:mu:x -- both converged; wald delta 5.184e-09 (both bounds); profile delta 9.353e-08/2.303e-06 (tol 1e-4, both PASS); bootstrap (R=99; drmTMB#1123's fix, already on this branch, confirmed live -- both engines now reconstruct the cbind(successes, failures) response for every replicate) tmb=[0.340906,0.529445] julia=[0.368069,0.551723], both 0/99 replicates failed, intervals OVERLAP; julia estimator=ML (the #1155 estimator-authority cross-check passed on every cell in this receipt). Bridge-side profile/bootstrap inference (G3) is QUALIFIED for this route on this cell -- one fixture, one target; not a coverage claim. BOOTSTRAP CAVEAT (Fisher review 2026-09-05): the bootstrap comparison is OVERLAP ONLY, not agreement within tolerance -- the Julia interval sits nested inside the TMB interval (R = 99, 0/99 failed on both engines) and no same-seed design exists across engines; the promotion rests on the profile and Wald agreement (<= 7.2e-06).",
      "PROMOTED partial -> covered 2026-08-28 (Phase 4 of LSS arc). All four design/168 limbs met: implementation (DRM.jl location-scale-scale engine, src/gaussian_lss.jl); focused tests across plain iid LSS, single-component phylo LSS (sd_phylo), and multi-component LSS (test_lss_group.jl, test_lss_phylo.jl, test_lsss_multi.jl, test_lss_reml.jl, test_lss_missing_response.jl); public docs in DRM.jl; and exact likelihood/coefficient agreement across the entire Mizuno M2-M6q ladder (DRM.jl docs/dev-log/evidence/2026-08-28-lss-mladder-cross-engine.md, Delta logLik = 0.000000 on all cells). Full REML support (DRM.jl#558) and missing response inclusion (DRM.jl#559) wired and verified. CAPACITY BOUNDARY: for one phylogenetic LSS component, DRM.jl selects the sparse O(p) engine automatically above 500 species (or on explicit sparse request). The forced dense fallback and current multi-component route remain capped at 5000 observations; repeated observations can reach that dense limit before 5000 species. NOT interval coverage.",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_student) and parity-se.tsv (cell_id se_student_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.118e-12 (4/4 name-matched), logLik -185.889991 on both engines (diff 1.421e-13), SE 3.945e-07 abs / 5.843e-07 rel over 4 SEs; estimator ML on both. The negative control in the same table (cell negative_control_perturbed_a3, this cell with se_julia[1]*1.10) reads NEGATIVE_CONTROL_OK at rel 9.091e-02. BOUNDARY: fixed effects only, nu ~ 1 only, one fixture (n=150, seed 4242); no random effects, no structured markers, no interval coverage claim, and bridge-side profile/bootstrap inference is unqualified (G3). This row LEDGERS a route that was already admitted (registry fe row) -- no bridge behaviour changed. PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl #767 with drmTMB built from 566a56815. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.51e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.499768, 0.602050] vs julia [0.499710, 0.594623], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_lognormal) and parity-se.tsv (cell_id se_lognormal_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 2.631e-14 (3/3), logLik -173.635565 on both engines (diff 1.705e-12), SE 1.925e-08 abs / 3.333e-07 rel over 3 SEs; estimator ML on both. BOUNDARY: fixed effects, sigma ~ 1, one fixture (n=150, seed 4242); no random effects or structured markers; no interval claim; bridge-side inference unqualified (G3). Ledgers an already-admitted route; no bridge behaviour changed. PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 8.48e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.332158, 0.492271] vs julia [0.359695, 0.503313], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_gamma) and parity-se.tsv (cell_id se_gamma_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.911e-11 (3/3), logLik -172.781769 on both engines (diff 8.527e-13), SE 1.838e-08 abs / 3.316e-07 rel over 3 SEs; estimator ML on both. The fixture is byte-identical to the fe_gamma cell of DRM.jl tools/parity_fixture.R (its 0.7.0 row: coef 3.91e-06), so this is a re-bank of the same cell on the pinned build, not a new draw. BOUNDARY: fixed effects, log link, default sigma ~ 1, one fixture; the phylo() Gamma route is the SEPARATE phylo_gamma_beta_binomial row; no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.46e-05, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.264722, 0.412619] vs julia [0.268803, 0.402331], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_poisson) and parity-se.tsv (cell_id se_poisson_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.029e-12 (2/2), logLik -244.763153 on both engines (diff 1.705e-13), SE 1.782e-08 abs / 3.319e-07 rel over 2 SEs; estimator ML on both. Byte-identical fixture to the fe_poisson cell of DRM.jl tools/parity_fixture.R (re-bank, not a new draw). BOUNDARY: fixed effects, no zi (that is the zi_poisson row), one fixture; the phylo() Poisson route is the SEPARATE phylo_count_large_p row; no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.01e-05, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.217947, 0.423445] vs julia [0.222244, 0.481772], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_nbinom2) and parity-se.tsv (cell_id se_nbinom2_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.704e-11 (3/3), logLik -259.886626 on both engines (diff 9.095e-13), SE 7.255e-09 abs / 4.731e-08 rel over 3 SEs; estimator ML on both. Byte-identical fixture to the fe_nbinom2 cell of DRM.jl tools/parity_fixture.R (re-bank). BOUNDARY: fixed effects, default sigma ~ 1, no zi/hu (separate rows), one fixture; no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 9.03e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.432637, 0.757732] vs julia [0.475133, 0.760541], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_beta) and parity-se.tsv (cell_id se_beta_fe): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.172e-11 (3/3), logLik 90.719135 on both engines (diff 4.405e-13), SE 1.656e-08 abs / 2.978e-07 rel over 3 SEs; estimator ML on both. BOUNDARY: fixed effects, logit mu, sigma ~ 1, one fixture (n=150, seed 4242, phi=10); the phylo() Beta route is the SEPARATE phylo_gamma_beta_binomial row; no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 3.39e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.617673, 0.849955] vs julia [0.611301, 0.826282], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id zi_poisson) and parity-se.tsv (cell_id se_zi_poisson): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.286e-11 (4/4: mu and zi blocks), logLik -176.954999 on both engines (diff 2.842e-14; the -176.9550 quoted in the A3 ledger reproduced), SE 3.527e-08 abs / 1.649e-07 rel over 4 SEs; estimator ML on both. The bridge carries zi as a dpar in its formula vocabulary (julia_bridge_supported_dpars; DRM.jl src/bridge.jl mu/sigma/nu/zi/hu/zoi/coi) rather than as a family, so this route was admitted by the poisson registry row without a ledger row of its own. BOUNDARY: fixed effects on mu and zi, one fixture (n=120, seed 3); no random effects, no structured markers, no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 7.71e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.322304, 0.571557] vs julia [0.338018, 0.576347], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Receipts measured 2026-09-05 on the A3 worktree (drmTMB 0.7.0 at ea3156d73, load_all; drmtmb_code_hash 1a263412 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id zi_nbinom2) and parity-se.tsv (cell_id se_zi_nbinom2): engine='tmb' vs engine='julia' on the committed fixture, coefficients 1.003e-12 (4/4: mu, sigma, zi), logLik -351.976191 on both engines (diff 1.648e-12), SE 6.109e-08 abs / 2.638e-07 rel over 4 SEs; estimator ML on both. Same dpar-vocabulary admission as zi_poisson. BOUNDARY: fixed effects, zi ~ 1, one fixture (n=200, seed 4242); no random effects or structured markers; no interval claim; bridge-side inference unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl pin d2102ab7 with drmTMB built from a152f5d56. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 5.14e-05, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [-0.394556, -0.188850] vs julia [-0.420211, -0.158829], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "SAME CALL ON BOTH ENGINES since 2026-09-05. drmTMB has no hurdle_nbinom2() constructor: the native spelling is family = truncated_nbinom2() plus an hu ~ ... entry (R/drmTMB.R sets model_type = if (has_hu) \"hurdle_nbinom2\"). DRM.jl PR #662 made TruncatedNegBinomial2() accept an hu part by delegating to its NegBinomial2 hurdle kernel, so the cross-spelling asymmetry the A3 receipt recorded is closed and ONE identical call now fits on both engines. Receipts measured 2026-09-05 with drmTMB 0.7.0 (worktree claude/parity-fam-hurdle-nbinom2, devtools::load_all; drmtmb_code_hash bd4159e3) against DRM.jl branch claude/parity-fam-hurdle-nbinom2-drmjl -- NOT the 430ef64cc pin, which refuses this call ('TruncatedNegBinomial2() requires positive integer counts (>= 1) as the response', measured) -- and banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id hurdle_nbinom2) and parity-se.tsv (cell_id se_hurdle_nbinom2). Fixture: the native suite's own hurdle DGP (tests/testthat/test-hurdle-nbinom2.R, n = 1800, seed 20260623, 486 zeros and 1314 positive counts), bf(count ~ x + habitat, sigma ~ z, hu ~ w + habitat) -- covariates on all three dpars, not intercepts only. engine='tmb' vs engine='julia': coefficients 9.429e-12 (8/8: mu, sigma, hu), logLik -2941.45558666655 vs -2941.45558666657 (diff 2.183e-11), SE 1.537e-07 abs / 1.101e-06 rel over 8 SEs with the comparator's negative control reading NEGATIVE_CONTROL_OK (rel 0.0909); estimator ML on both (fit$estimator == bridge estim_method); REML = TRUE still refused R-side. The bridge fit now also reports model_type \"hurdle_nbinom2\" (drm_julia_bridge_model_type()), so predict(fit, dpar = \"hu\") resolves the logit link and agrees with native to 7.3e-13; all three dpars agree to <= 3.5e-11. BOUNDARY, MEASURED NOT ASSUMED: fixed effects only, one fixture, one seed; no random effects, phylo or structured markers; no interval claim; bridge-side inference unqualified (G3). fitted() and residuals() DIVERGE on this route (max abs 1.094 on this fixture): DRM.jl's fitted() returns means[:mu], the untruncated NB2 mean, where native returns the hurdle mean (1 - hu) * mu / (1 - P0). Every dpar the bridge returns is correct -- native fitted() is reproduced from the bridge dpars to 4.0e-11 by hurdle_nbinom2_mean() -- so this is an aggregation gap in DRM.jl's fitted(), shared with every zi/hu fit, and is owned by the zi_nbinom2 leaf (_bridge_fitted_marginal), not fixed here. sigma() also returns a list on the bridge and a numeric natively for these mixture routes, and coef() block ORDER is alphabetical on the bridge (hu, mu, sigma) vs native mu, sigma, hu -- both pre-existing and family-general.",
      "Ordinary (non-phylo) Gaussian random intercept on mu. ML: SUPPORTED (estim_method=ML, ml_loglik=-171.636217965634); same-target tmb-vs-julia parity coef 2.053e-11, logLik 1.336e-12, RE SD 7.177e-11 (0.574803 both engines), SE 2.028e-08 abs / 3.333e-07 rel (SE_PASS, 3 fixed-effect SEs). REML: SUPPORTED (estim_method=REML, ml_loglik=-171.655906399815, reml_loglik=-174.437057568359; the 2.78-unit ML/REML gap is a genuine restriction, not a relabelled ML fit); tmb-vs-julia REML parity coef 2.313e-09, logLik 1.137e-12, RE SD 4.635e-13 (0.5978 both engines), SE 2.036e-08 abs / 3.333e-07 rel (SE_PASS). Both engines fit the same Laplace-exact Gaussian marginal here. Julia's sdpars label is the bare group name (mu.g) where native uses mu.(1 | g); the SE table compares fixed-effect Wald SEs only, as tools/parity_se.R does. Measured 2026-09-05 through drmTMB(engine = \"julia\") at DRM.jl 430ef64ccca5642c5abebd72194e00895314dfc2 with the #625 estim_method oracle (docs/dev-log/evidence/julia-r-parity/ordinary-re-census/: census.tsv, parity-fixtures-ordinary-re.tsv, parity-se-ordinary-re.tsv; comparator build stamped in those TSVs' drmtmb_code_hash column -- the digest deparses this very function, so it cannot be quoted here without moving). One draw per shape (n=150, 15 groups x 10, seed 20260904); result-shape and point/SE parity only, NOT interval coverage. RECEIPT BANKED 2026-09-05 (leaf uncited-random-effects). The numbers this row already quoted lived in DRM.jl's docs/dev-log/evidence/julia-r-parity/ordinary-re-census/, a table no generator joins -- which is why the parity scoreboard read this capability UNCITED on its bridge axis. Re-measured at DRM.jl 345892520 (origin/main, NOT the dead 430ef64cc pin) against drmTMB 2fcbb0fbf, comparator build 3bbe615e, and banked into a table the scoreboard DOES join by capability_id: DRM.jl docs/dev-log/evidence/parity-classc.tsv, written by tools/parity_ranef.R. Cells gaussian_ri_mu_ml (PARITY_PASS: coef 1.318e-11, logLik 1.506e-12, RE SD 0.600437 on both engines, SE_PASS 3.333e-07 relative over 3 fixed-effect SEs) and gaussian_ri_mu_reml (PARITY_PASS: coef 8.295e-11, logLik 7.674e-13, RE SD 0.62399 on both engines, SE_PASS 3.333e-07). The REML cell's ML/REML separation reproduces: the two engines agree with each other, not with their own ML fit. The interval_status fences are unchanged.",
      "Ordinary Gaussian correlated (1 + x | g) on mu. ML: SUPPORTED (estim_method=ML, ml_loglik=-178.282455842465); same-target tmb-vs-julia parity coef 4.122e-11, logLik 2.046e-12, SE 2.140e-08 abs / 3.311e-07 rel (SE_PASS, 3 fixed-effect SEs), and the random-effect block agrees to 9.613e-11 (intercept SD 0.515495, slope SD 0.380979, correlation 0.312629 on both engines). REPORTING GAP: the Julia fit's sdpars and corpars are EMPTY for this shape -- the bridge returns the block as raw log-Cholesky coefficients recov_g:L11, recov_g:L22, recov_g:L21 and drm_julia_structured_parameters() translates a recov_ block only for the phylo mu+sigma pair; the block comparison above was derived from those raw coefficients (parity_ordinary_re.R, inspect_slope.log). REML: UNSUPPORTED -- refused by the ENGINE at the pin with: \"ArgumentError: drm: method = :REML is not implemented for this model on the generic univariate Gaussian route (random slopes, a random effect on sigma, a structured mean marker  --  phylo/relmat/animal/spatial  --  without a matching sd() submodel, and meta_V() all land here). REML IS available for: the fixed-effect Gaussian location-scale model; a single Gaussian mean random intercept `(1 | g)`; every sd() LSS route (`sd(g)`, `sd_phylo` dense and sparse, and the multi-component sd() router); the bivariate structured routes (q=2 and q=4, both native and via drm_bridge); and Poisson `(1 | g)` and Poisson `phylo(1 | species)`. Use method = :ML (the default) for this model.\" GATE DEFECT (report to #1155's follow-up, not fixed here): drm_julia_reml_supported() has no random-slope predicate, so the shipped bridge forwards method = \"REML\" and the user receives DRM.jl's raw ArgumentError plus a JuliaCall trace instead of a drmTMB refusal naming REML = FALSE / engine = \"tmb\". No ML fit was ever labelled REML (the engine throws rather than downgrading). Measured 2026-09-05 through drmTMB(engine = \"julia\") at DRM.jl 430ef64ccca5642c5abebd72194e00895314dfc2 with the #625 estim_method oracle (docs/dev-log/evidence/julia-r-parity/ordinary-re-census/: census.tsv, parity-fixtures-ordinary-re.tsv, parity-se-ordinary-re.tsv; comparator build stamped in those TSVs' drmtmb_code_hash column -- the digest deparses this very function, so it cannot be quoted here without moving). One draw per shape (n=150, 15 groups x 10, seed 20260904); result-shape and point/SE parity only, NOT interval coverage. RECEIPT BANKED 2026-09-05 (leaf uncited-random-effects). The numbers this row already quoted lived in DRM.jl's docs/dev-log/evidence/julia-r-parity/ordinary-re-census/, a table no generator joins -- which is why the parity scoreboard read this capability UNCITED on its bridge axis. Re-measured at DRM.jl 345892520 (origin/main, NOT the dead 430ef64cc pin) against drmTMB 2fcbb0fbf, comparator build 3bbe615e, and banked into a table the scoreboard DOES join by capability_id: DRM.jl docs/dev-log/evidence/parity-classc.tsv, written by tools/parity_ranef.R. Cell gaussian_rs_mu_ml (PARITY_PASS: coef 8.457e-12, logLik 1.421e-13, SE_PASS 3.290e-07 relative over 3 fixed-effect SEs). The sdpars REPORTING GAP named above REPRODUCES at this DRM.jl sha -- the Julia fit's sdpars is empty for this shape, so the receipt row records the random-effect SD as julia=NA rather than filling it in; the fixed-effect comparison is unaffected. That gap is still the open defect, and it is why this row stays partial. The interval_status fences are unchanged.",
      "Ordinary Gaussian random intercept on sigma. ML: SUPPORTED as a FIT (estim_method=ML, ml_loglik=-185.86575807551) but NOT same-target parity at the 1e-4 bar: tmb-vs-julia coef 6.440e-04, logLik 2.850e-02, sigma-RE SD 4.056e-03 (0.349674 tmb vs 0.35373 julia), SE 8.178e-04 abs / 7.461e-03 rel (PARITY_FAIL, SE_FAIL). CAUSE ESTABLISHED, NOT A DEFECT: the two engines integrate the sigma-side random intercept differently -- drmTMB by Laplace, DRM.jl by 32-node Gauss-Hermite quadrature (src/gaussian_ranef.jl). Both are converged (TMB max|outer gradient| 1.51e-12; Julia converged=TRUE and unchanged at g_tol = 1e-10), and an R transcription of DRM.jl's GHQ marginal evaluated at Julia's estimate reproduces Julia's logLik to 0 (-185.86575807551; K=64 moves it by 3.52e-06, so K=32 is converged in K) -- ghq_check.R / ghq-check.tsv. The gap is the approximation on the same model, not a wrong answer. REML: UNSUPPORTED. The shipped bridge refuses before Julia starts with drmTMB's own message: \"`engine = \"julia\"` does not support `method = \"REML\"` with a random intercept on `sigma`.\" With that pre-check disabled the ENGINE refuses with: \"ArgumentError: drm: method = :REML is not implemented for this model on the generic univariate Gaussian route (random slopes, a random effect on sigma, a structured mean marker  --  phylo/relmat/animal/spatial  --  without a matching sd() submodel, and meta_V() all land here). REML IS available for: the fixed-effect Gaussian location-scale model; a single Gaussian mean random intercept `(1 | g)`; every sd() LSS route (`sd(g)`, `sd_phylo` dense and sparse, and the multi-component sd() router); the bivariate structured routes (q=2 and q=4, both native and via drm_bridge); and Poisson `(1 | g)` and Poisson `phylo(1 | species)`. Use method = :ML (the default) for this model.\" Measured 2026-09-05 through drmTMB(engine = \"julia\") at DRM.jl 430ef64ccca5642c5abebd72194e00895314dfc2 with the #625 estim_method oracle (docs/dev-log/evidence/julia-r-parity/ordinary-re-census/: census.tsv, parity-fixtures-ordinary-re.tsv, parity-se-ordinary-re.tsv; comparator build stamped in those TSVs' drmtmb_code_hash column -- the digest deparses this very function, so it cannot be quoted here without moving). One draw per shape (n=150, 15 groups x 10, seed 20260904); result-shape and point/SE parity only, NOT interval coverage. RECEIPT BANKED 2026-09-05 (leaf uncited-random-effects). The numbers this row already quoted lived in DRM.jl's docs/dev-log/evidence/julia-r-parity/ordinary-re-census/, a table no generator joins -- which is why the parity scoreboard read this capability UNCITED on its bridge axis. Re-measured at DRM.jl 345892520 (origin/main, NOT the dead 430ef64cc pin) against drmTMB 2fcbb0fbf, comparator build 3bbe615e, and banked into a table the scoreboard DOES join by capability_id: DRM.jl docs/dev-log/evidence/parity-classc.tsv, written by tools/parity_ranef.R. Cell gaussian_sigma_ri_ml (PARITY_FAIL: coef 4.743e-04, logLik 1.009e-01, sigma-RE SD 0.518257 tmb vs 0.522453 julia, SE_FAIL 1.762e-02 relative). The Laplace-vs-32-node-GHQ diagnosis above REPRODUCES at a different DRM.jl sha, on a different draw, with the same sign and order of magnitude -- so it is the integrator, not a seed. This row is a CITED NEGATIVE control: it is the proof the parity harness can report a failure, and it must not be promoted on parity. The interval_status fences are unchanged.",
      "ADMITTED 2026-09-05 (A4, one registry row: spec(\"beta_binomial\", fe = TRUE)). Receipts measured on the A4 worktree (drmTMB 0.7.0 at c062a2285 == origin/main ea3156d73 content, load_all; drmtmb_code_hash 63d269e3 = the load_all build at measurement time) against the DRM.jl pin 430ef64cc, comparator code taken verbatim from DRM.jl tools/parity_fixture.R and tools/parity_se.R (rows in docs/dev-log/after-task/2026-09-05-a4-beta_binomial.md): engine='tmb' vs engine='julia' on the tests/testthat/test-beta-binomial.R draw (n=1200, seed 20260510, cbind(success, failure) ~ x, sigma ~ z), coefficients 7.772e-15 (4/4 name-matched), logLik -2888.851317 on both engines (diff 2.574e-10), SE 6.177e-09 abs / 1.725e-07 rel over 4 SEs; estimator ML on both (fit$estimator == DRM.jl estim_method). The negative control in the same table (cell 1 with se_julia[1]*1.10) reads NEGATIVE_CONTROL_OK at rel 9.091e-02. Same sigma parameterisation on both engines (phi = 1/sigma^2); trials cross as per-row context, not a dpar. BOUNDARY: fixed effects only, one fixture; phylo() with this family refuses before Julia (registry phylo_only = FALSE on purpose: DRM.jl BetaBinomial phylo is constant-sigma only, no receipt); no (1 | g) claim (A5), no structured markers, no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3).",
      "The family-level registry row remains fixed-effect-only, dpar mu (ordered-factor response, cutpoints kept out of coef()/vcov() in fit$ordinal); the development bridge separately admits one ordinary intercept or one numeric slope with its matching sd() formula. Receipts measured by the cumulative_logit leaf (#1174) on its worktree (drmTMB HEAD 67703f541) against the DRM.jl pin 430ef64cc on the tests/testthat/test-cumulative-logit.R draw (n=900, seed 20260509, bf(score ~ x), 3 ordered levels), banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id cumulative_logit, carried into the G11 evidence PR as fe_cumulative_logit) and parity-se.tsv (cell_id se_cumulative_logit): engine='tmb' vs engine='julia', max|d coef| 2.198e-14 (1/1: mu_x, the intercept is dropped by design), logLik -903.275348750815 vs -903.275348750827 (diff 1.125e-11), cutpoints (fit$ordinal, not coef) max|d| 8.982e-13, theta_raw max|d| 6.242e-13, SE max|d| 3.988e-10 abs / 5.758e-09 rel over 1 SE; estimator ML on both; negative control (se_julia[1]*1.10) read NEGATIVE_CONTROL_OK at rel 9.091e-02. Comparator build drmtmb_code_hash 2300400cb1bef76fedd0084d3cd23674b95c3c7f7d37f2489c2952297e96e1f0. KNOWN GAP, TRACKED NOT FIXED HERE: predict(fit, dpar = \"mu\", type = \"response\"/\"link\") on the Julia object aborts (\"could not align the `stored` design with the fitted `mu` coefficients\") because drm_julia_predict_fixed_eta() rebuilds mu's design with model.matrix(), which restores \"(Intercept)\", while the fitted block has only x -- the native engine's ordinal_mu_model_matrix() projection is not mirrored on the Julia predict path; closed by drmTMB#1195 (merges after this integration PR, not yet in this branch). predict(fit, type = \"quantile\") through the bridge is a separate, family-general gap tracked as drmTMB#1198, not specific to cumulative_logit. fitted() is unaffected (it comes from DRM.jl and matches native). BOUNDARY: one ordinary intercept or one numeric-slope SD-regression bridge exception is admitted only with an exact matching formula; bare random effects without SD regression, phylogenetic, and other structured routes remain refused (a bare (1 | g) on mu fails CLOSED at DRM.jl's echo, coef_labels missing dpar \"resd\"); no interval-coverage claim; predict() is a declared, unclaimed gap (see above); bridge-side profile/bootstrap inference is unqualified (G3).",
      "Fixed-effect route only, dpars mu/sigma/nu (public moment parameterisation mu=mean, sigma=SD, nu=Azzalini slant, identical on both engines). DRM.jl's _bridge_family() case for this tag is DRM.jl PR #641 -- the pin 430ef64cc alone lacks it and aborts at the Julia boundary with \"drm_bridge: unsupported family `skew_normal`\"; measured with #641 applied (the A4 skew_normal leaf's DRM.jl worktree). Receipts measured by the skew_normal leaf (#1176) on the tests/testthat/test-skew-normal-location-scale.R draw (n=500, seed 20260608, nu=1.6, bf(y ~ x, sigma ~ z, nu ~ 1)), banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id skew_normal, carried into the G11 evidence PR as fe_skew_normal) and parity-se.tsv (cell_id se_skew_normal): engine='tmb' vs engine='julia', max|d coef| 1.890e-11 (5/5 name-matched), logLik -532.154369983715 vs -532.154369983717 (diff 2.160e-12), SE max|d| 5.478e-08 abs / 1.045e-06 rel over 5 SEs; estimator ML on both; negative control read NEGATIVE_CONTROL_OK at rel 9.091e-02. Comparator build drmtmb_code_hash cc1f91b5303ac9b49aa351f90dd3c0a30cc29ea576ef291c07fa549da44dda5b. A predictor-dependent nu ~ z shape ALSO parity-passes on the same fixture (native -531.719807046535, Julia -531.719807046538). THE NU-DEFAULTING GAP THIS ROW'S LEAF NAMED IS CLOSED AND MEASURED LIVE: drm_julia_bridge_default_dpar_labels() (G1/G2/G3 above) defaults `nu` for skew_normal exactly as it does for tweedie and student, so bf(y ~ x, sigma ~ z) (nu omitted) fits through engine = \"julia\". The earlier attempt to re-measure that bare-nu shape was blocked only because the skew_normal registry row had not merged then; it has. Live re-measurement 2026-12-31 on drmTMB main 58d51ecda9 against DRModels.jl main 5c09e96f7 (Totoro, R 4.6.1, Julia 1.12.6, 1 core), on the row's draw (n=500, seed 20260608, nu=1.6), bf(y ~ x, sigma ~ z), engine='julia' vs engine='tmb': the Julia fit carries a nu (Intercept) block equal to native (1.579471574 on both), coef max|d| 1.854e-11 (5/5 name-matched), logLik -532.154369983720 on both, SE max|d| 5.478e-08 abs / 1.045e-06 rel, fitted() and residuals() max|d| 2.176e-11, predict() max|d| 2.2e-11 for mu, sigma and nu (stored data and newdata, response and link), and the bare fit equals the explicit nu ~ 1 Julia fit exactly (0 difference in coef and logLik). Pinned by the bare-nu live block in tests/testthat/test-julia-family-skew_normal.R. BOUNDARY: fixed effects only; DRM.jl's SkewNormal() refuses every random effect (measured: \"SkewNormal() supports fixed effects only\", DRM.jl-attributed, post-boot, not an R-side pre-refusal); no phylogenetic or structured route; REML refused on the R side before Julia by the existing non-Gaussian REML rule; no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl #767 with drmTMB built from 566a56815. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.92e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.386063, 0.495429] vs julia [0.372009, 0.499304], overlapping. THIS ROW WAS BLOCKED BY A REAL ENGINE BUG, not by missing evidence: DRM.jl _simulate_once had no SkewNormal branch, so the parametric bootstrap threw (simulate: not yet supported for SkewNormal) on EVERY replicate and surfaced through the bridge as the unhelpful (Error happens in Julia). Fixed in DRM.jl #767, whose simulator reuses the same moment-to-internal mapping the fitter uses so the two cannot drift; verified by simulate-then-refit recovery at N = 1e5 against a deliberate mis-parameterisation control showing about 1000x the needed power, plus a KS test against Distributions.SkewNormal (0.00264 vs 0.00515 critical). NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Fixed-effect route only, dpars mu/sigma/nu (log mu, log sigma, logit12 nu link; the Tweedie power parameter is fixed, not a free dpar). Receipts measured by the tweedie leaf (#1169) on its worktree against the DRM.jl pin 430ef64cc on the tests/testthat/test-tweedie-location-scale.R draw (n=500, seed 20260701, bf(y ~ x, sigma ~ z, nu ~ 1)), banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_tweedie) and parity-se.tsv (cell_id se_tweedie_locscale_power): engine='tmb' vs engine='julia', max|d coef| 2.767e-11, logLik -463.227431798281 on both engines (diff 0), SE max|d| 1.029e-07 abs / 3.273e-06 rel over 5 SEs; estimator ML on both; negative control (se_julia[1]*1.10) read NEGATIVE_CONTROL_OK at rel 9.091e-02. Comparator build drmtmb_code_hash f5ac6e47abc3f8ce76fecc37ecbe5ade1359f704a89b0b2a28c29129aacb28ca. R_BRIDGE_STATUS PROMOTED TO PARTIAL: tools/validate-mission-control.py's R_BRIDGE_STATUSES vocabulary gained \"partial\" via #1172, merged into main and carried into this integration; this row and the other four A4 rows (fe_cumulative_logit, fe_skew_normal, fe_zero_one_beta, fe_truncated_nbinom2) are promoted together, meeting the same wave-1 point+SE parity bar. KNOWN JULIA-AHEAD GAP, NOT FIXED HERE (outside this leaf's two-function OWNS; recorded as G16 in the integration ledger): a formula omitting nu previously aborted at DRM.jl's echo because drm_julia_bridge_default_dpar_labels() defaulted nu for student only; this leaf's default-label fix (G1-G3) closes that gap for tweedie too, so bf(y ~ x, sigma ~ z) (nu omitted) now also fits. A predictor-dependent nu ~ z shape ALSO fits through engine=\"julia\" while native drmTMB refuses it (\"tweedie currently supports only intercept-only nu ~ 1\", no native comparator); the bridge now emits one cli_inform naming that shape as Julia-ahead and unverified (G16) rather than accepting it silently. BOUNDARY: fixed effects only; no phylogenetic, structured, or random-effect route (a bare (1 | g) fails CLOSED at DRM.jl's echo, scope held); no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl #767 with drmTMB built from 566a56815. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.33e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.284941, 0.634064] vs julia [0.284678, 0.596606], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Fixed-effect route only, dpars mu/sigma/zoi/coi (zero-one-inflated beta; zoi = zero-or-one inflation probability, coi = conditional one-vs-zero probability given inflation, identical parameterisation on both engines). Receipts measured by the zero_one_beta leaf (#1171) on its worktree against the DRM.jl pin 430ef64cc on the tests/testthat/test-zero-one-beta.R draw (n=1600, seed 20260620, bf(y ~ x, sigma ~ z, zoi ~ w, coi ~ v)), banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id zero_one_beta, carried into the G11 evidence PR as fe_zero_one_beta) and parity-se.tsv (cell_id se_zero_one_beta): engine='tmb' vs engine='julia', max|d coef| 3.979e-11 (8/8 name-matched), logLik -811.772322246398 vs -811.772322246396 (diff 1.933e-12), df 8/8, max|d fitted| 9.08e-12, SE max|d| 1.763e-08 abs / 9.759e-07 rel over 8 SEs; estimator ML on both; negative control (se_julia[1]*1.10) read NEGATIVE_CONTROL_OK at rel 9.091e-02. Comparator build drmtmb_code_hash 4f1641cf40009fc5d0577f7436a7e6f37a6462afdcc1719bff855bd8ce2279f4. R_BRIDGE_STATUS PROMOTED TO PARTIAL, for the identical validator-vocabulary reason recorded on the fe_tweedie row above (#1172 has landed the vocabulary fix). KNOWN HOLE CLOSED BY THIS SAME PR: the zero_one_beta leaf's own commit named an open hole -- omitting zoi/coi from the formula aborted at DRM.jl's label echo because the R-side defaulter only defaulted sigma; drm_julia_bridge_default_dpar_labels() (G1-G3 above) now defaults zoi and coi for this family too, so bf(prop ~ x, sigma ~ z) (zoi/coi omitted) fits through engine=\"julia\" (measured logLik -425.0937691, replacing tests/testthat/test-julia-family-zero_one_beta.R's stale KNOWN-HOLE test with a fit assertion in this same leaf). BOUNDARY: fixed effects only; DRM.jl refuses every random effect on this family; no phylogenetic or structured route; no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl #767 with drmTMB built from 566a56815. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 3.76e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.696469, 0.869503] vs julia [0.696153, 0.891627], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "Fixed-effect route only, dpars mu/sigma (zero-truncated NegBinomial2, log mu, log sigma). Receipts measured by the truncated_nbinom2 leaf (#1173) on its worktree (drmTMB HEAD 67703f541) against the DRM.jl pin 430ef64cc on the tests/testthat/test-family-dpq-batchC.R draw (n=300, bf(y ~ x, sigma ~ 1)), banked in DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id truncated_nbinom2, carried into the G11 evidence PR as fe_truncated_nbinom2) and parity-se.tsv (cell_id se_truncated_nbinom2): engine='tmb' vs engine='julia', max|d coef| 8.812e-11 (3/3 name-matched), logLik -454.131353120582 vs -454.131353120584 (diff 2.842e-12), SE max|d| 2.938e-08 abs / 2.713e-07 rel over 3 SEs; estimator ML on both (fit$estimator \"ML\" == bridge$estim_method \"ML\"); negative control (se_julia[1]*1.10) read NEGATIVE_CONTROL_OK at rel 9.091e-02. Comparator build drmtmb_code_hash 5a16d04f124993b18cc2d84440e2f26d9a7300584813cad3026574d3941b8e92. R_BRIDGE_STATUS PROMOTED TO PARTIAL, for the identical validator-vocabulary reason recorded on the fe_tweedie row above (#1172 has landed the vocabulary fix). Bare bf(y ~ x) (sigma defaulted) also fits, logLik -454.131353120584. THE SPELLING ASYMMETRY NAMED BY THE hurdle_nbinom2 ROW REMAINS UNRESOLVED: engine=\"tmb\" fits truncated_nbinom2() + hu ~ 1 while engine=\"julia\" fits the same hurdle model only under the spelling nbinom2() + hu ~ 1 (DRM.jl's own hurdle route); truncated_nbinom2() + hu ~ 1 is refused by engine=\"julia\" (echo abort \"unknown dpar 'hu'\") -- no identical call fits both engines for the hurdle shape today. BOUNDARY: fixed effects only; (1 | g) refused (\"currently supports fixed effects only\"); zero responses refused (\"requires positive integer counts\"); REML refused on the R side before Julia is reached; no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3). PROMOTED partial -> supported 2026-09-07 on the #1187 gate ladder, at DRM.jl #767 with drmTMB built from 566a56815. G3 (a non-empty ready set, every member profiling to a finite interval): profile through engine = \"julia\" agrees with engine = \"tmb\" at rel 1.84e-06, inside the 1e-4 bar; Wald agrees in the same run. G4 bootstrap is DISTRIBUTIONAL OVERLAP ONLY, never endpoint equality -- R = 99, seed 20260824, tmb [0.226442, 0.476351] vs julia [0.256823, 0.486553], overlapping. NOT COVERED: fixed-effect route only, one seed, a mean-and-scale-intercept model. Nothing here speaks to random effects, phylo(), spatial structure, or a modelled sigma slope -- none were fitted. NOT interval coverage (D-181 #2).",
      "BRIDGE AXIS receipt, measured 2026-09-05 against DRM.jl aee371cc9 (the programme pin 430ef64cc was NOT used: it predates DRM.jl #646/#648 and two leaves independently measured it unusable). chibar_pvalue() is a pure function of (statistic, q) and needs no fit, so it is engine-independent by construction: max |R - DRM.jl| = 7.633e-17 (q=1) and 8.327e-17 (q=2) over an 11-point grid including both boundary point masses (0.5, 0.75) and a negative statistic. lrt_boundary() IS reachable on two engine=\"julia\" fits -- drm_validate_lrt_boundary_fit() admits drmTMB_julia and every field it reads is on the bridge object. On a Gaussian random-intercept pair (n = 360, G = 30, bf(y ~ x + (1 | g), sigma ~ 1) vs bf(y ~ x, sigma ~ 1)), all four fits converged and the two engines agree first: max|d coef| 3.949e-12, |d logLik| 9.493e-12 (full) and 6.911e-15 / 5.684e-13 (reduced), SEs within 1e-6 on the three shared fixed-effect targets. Then the accessor: statistic 277.6900074326, pvalue 1.1966327035e-62, pvalue_naive 2.3932654071e-62 -- julia vs tmb max 2.012e-11 over all five fields; julia vs DRM.jl OWN lrt_boundary on the same payload 0.000e+00 on the statistic, 1.986e-76 on pvalue, 3.973e-76 on pvalue_naive. Agreement is also asserted on the log scale, because an absolute tolerance is vacuous at p ~ 1e-62. PARTIAL, NOT covered, DELIBERATELY: the bridge route is real and measured at machine precision, but on ONE fixture, one seed, Gaussian (1 | g), ML only. Promoting this row to covered would make the capability GREEN on the parity matrix off a single cell; q = 2 and REML must be measured on this axis first. WHAT THIS DOES NOT CLAIM: not interval coverage. Evidence: docs/dev-log/evidence/julia-r-parity/uncited-accessors/; banked at tests/testthat/test-lrt-boundary.R.",
      "BRIDGE AXIS, measured 2026-09-05 against DRM.jl aee371cc9. PARTIAL because the suite splits four ways and only one part is a clean receipt. COVERED IN PART: aicc() reaches an engine=\"julia\" fit: aicc.drmTMB_julia() runs the REML/MAP information-criterion warning (#1498) and then defers to aicc.default(), which works because logLik.drmTMB_julia() attaches both df and nobs. On the Gaussian random-intercept fixture (n = 360, G = 30) aicc = 856.6308350330, equal to DRM.jl own aicc(fit) to 0.000e+00 and to aicc(tmb_fit) to 1.899e-11; reduced model 1132.2755821396 with the same agreement. INTERNAL: drm_lrtest() runs on two bridge fits and reproduces DRM.jl lrtest(reduced, full) exactly (statistic 277.6900074326, df 1, p 2.393265e-62), but it is deliberately NOT exported and NOT wired into anova(). FENCED: anova() refuses a likelihood-ratio comparison on engine=\"julia\" fits (the native engine's anova.drmTMB() returns an LRT table since #1240); before 2026-09-05 anova(julia_fit) had no method at all and failed with a bare UseMethod error, so anova.drmTMB_julia() gives an explicit refusal instead. DEFECT FIXED: weights(julia_fit) fell through to stats:::weights.default and returned NULL SILENTLY, while weights(tmb_fit) on the same unweighted model returns 360 ones and DRM.jl weights(fit) returns ones(nobs) (measured: length 360, all one). engine=\"julia\" refuses the weights argument at fit time, so a bridge fit is unweighted by construction; weights.drmTMB_julia() now returns the ones. These are PRIOR weights, not Akaike model weights, on both sides. WHAT THIS DOES NOT CLAIM: not interval coverage; no exported LRT verb; no model weights on either engine. One fixture, one seed, Gaussian only. Evidence: docs/dev-log/evidence/julia-r-parity/uncited-accessors/; banked at tests/testthat/test-model-comparison.R.",
      "BRIDGE AXIS: FENCED, with the fence measured rather than assumed (2026-09-05, DRM.jl aee371cc9). drm_variance_ratio() is a delta-method ratio on the WORKING (log-SD) scale: it reads object$opt$par (log_sd_mu, beta_sigma) and the TMB sdreport joint covariance of those working parameters. A drmTMB_julia fit exposes NEITHER -- drm_julia_opt_slot() stores only convergence/iterations/message (measured: fit$opt$par is NULL), and the public fit$vcov is subset to the fixed-effect coefficients, dropping the structured resd_* log-SD row and column (measured: public dimnames are mu_(Intercept), mu_x, sigma_(Intercept); resd_g is gone). Before 2026-09-05 the call produced a bare UseMethod dispatch error naming nothing; heritability.drmTMB_julia(), icc.drmTMB_julia() and repeatability.drmTMB_julia() now abort with class drmTMB_variance_ratio_julia_unsupported, naming what is missing and directing the user to engine=\"tmb\". THIS IS NOT-WIRED, NOT NOT-POSSIBLE, and the measurement says so: one layer down, drm_julia_vcov(fit$bridge$vcov, fit$bridge$coef_names) returns the FULL 4x4 working-scale covariance, which is TMB sdreport cov_fixed renamed -- log-SD diagonal 1.824454e-02 (julia resd_g) vs 1.824453e-02 (tmb log_sd_mu), off-diagonal -7.103509e-05 vs -7.103517e-05. Scale check: resd_g = log(0.934156435182997) = -0.0681114 = TMB log_sd_mu optimum -0.06811137, so both engines are on the same working scale and the agree-on-the-point-differ-in-the-ratio failure does not arise on this fixture. The h2 point formed by hand from the bridge fit sdpars/sigma() is 0.647012871710144 against heritability(tmb_fit)$estimate 0.647012871707612 (diff 2.532e-12). A wiring would still need: a name map from drmTMB component labels to DRM.jl resd_*/recov_* spelling; the structured-SD scale conversion the bridge applies elsewhere (tree height, #693) which this Gaussian (1 | g) fixture does NOT exercise; and the native path guards (random slopes rejected, constant residual scale, Gaussian model_type). Half-wiring it is worse than fencing it. NATIVE axis unchanged and re-checked 2026-09-05: still point-fit-recovery -- heritability(tmb_fit) = 0.647012871707612, se 0.06444, 95% CI [0.5207, 0.7733], a delta-method Wald interval with a small-N sanity check and NO coverage study. Evidence: docs/dev-log/evidence/julia-r-parity/uncited-accessors/; banked at tests/testthat/test-heritability.R.",
      "ADMITTED 2026-09-05 (one registry row, spec(\"biv_lognormal\", fe = TRUE), plus the label defaulter's bivariate branch widened from an exact biv_gaussian match to the biv_ PREFIX -- widened on a MEASUREMENT, not an assumption: with the registry row alone BOTH the full and the short formula abort inside DRM.jl with 'coef_labels supplies names for unknown dpar \"sigma\"; the model has dpars: mu1, mu2, sigma1, sigma2, rho12', because the univariate branch added a scalar sigma label a bivariate model has no block for.) Receipts measured 2026-09-05 on the leaf worktree (drmTMB 0.7.0, load_all; drmtmb_code_hash 1299a15b) against the DRM.jl pin 430ef64cc, comparator code taken verbatim from DRM.jl tools/parity_fixture.R and tools/parity_se.R (rows fe_biv_lognormal in docs/dev-log/evidence/parity-fixtures.tsv and se_biv_lognormal in parity-se.tsv): engine='tmb' vs engine='julia' on the n=600 seed-20260905 draw, coefficients 9.288083e-07 (7/7 name-matched), logLik -1124.208196846248 tmb vs -1124.208196846242 julia (diff 6.139e-12), SE 6.971947e-08 abs / 1.707768e-06 rel over 7 SEs; the negative control in the same table (se_julia[1] * 1.10) reads NEGATIVE_CONTROL_OK at rel 9.090909e-02. THE SCALE CONTRACT, measured on a second draw (n=80, seed 6301) rather than assumed, because a scale mismatch here would still produce plausible-looking numbers: mu1/mu2 are means of LOG y (identity link) and sigma1/sigma2 are SDs of LOG y (log link) on BOTH engines -- the Julia route's exp(sigma1_(Intercept)) = 0.452813735 equals BOTH engines' predict(dpar = \"sigma1\"), and BOTH engines' logLik (-164.673669588) equals the independent raw-scale oracle in tests/testthat/test-biv-lognormal.R to 4e-13, so BOTH carry the change-of-variables Jacobian -sum(log y1) - sum(log y2) = -22.18410807. Two discriminating controls show the check could have failed: biv_gaussian() on the RAW responses through the same route gives -218.285077361 (53.6 away), and biv_gaussian() on the LOGGED responses gives -142.489561522, which equals the biv_lognormal logLik minus that Jacobian exactly (diff 0). BOUNDARY: fixed-effect mu1/mu2 with intercept-only sigma1/sigma2/rho12 ONLY -- native drm_build_biv_lognormal_spec() itself refuses random effects, structured markers, meta_V, offsets, weights and sigma/rho12 predictors, so this row claims exactly that cell. HOLDING that boundary needed a third change, measured: the registry row inherited the biv_ exemption from the A4.G17 fe-only fence (which exists because biv_gaussian legitimately fits those cells), so before the fence bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ x) FIT through engine='julia' at logLik -71.4056477 and the rho12 = ~ x spelling at -70.64289338, while engine='tmb' refused both; drm_julia_refuse_biv_lognormal_unsupported() now refuses a sigma1/sigma2/rho12 predictor and an ordinary random-effect bar on the R side, in drmTMB's own wording, for this family only. One fixture; no phylo route; no interval-coverage claim; bridge-side profile/bootstrap inference is unqualified (G3) and structurally absent for ANY bivariate fit, the same blocker already recorded on biv_gaussian_residual. offset() still surfaces DRM.jl's own UndefVarError rather than a drmTMB refusal -- a bridge-wide gap, not specific to this family, left where it was.",
      "ADMITTED 2026-09-05 (fam-biv-student leaf, ONE registry row: spec(\"biv_student\", fe = TRUE), plus the retirement of the family-specific `engine = \"julia\"` abort in drmTMB() and a `biv_student` branch in drm_julia_bridge_default_dpar_labels() for the shared `nu`). DRM.jl needed NO change: at pin 430ef64cc `_bridge_family(\"biv_student\")` already returns Student() (src/bridge.jl) and the keyed mu1/mu2/sigma1/sigma2/nu/rho12 parts select src/bivariate_student.jl -- probed directly and confirmed ROUTED before any R change (dpars returned: mu1, mu2, nu, rho12, sigma1, sigma2). Receipts measured 2026-09-05 on the fam-biv-student worktree (drmTMB 0.7.0, load_all; drmtmb_code_hash 49985ec0eb413191a86c40a9c74d3a4d0c245c095bf58a91e749c1763aa5c8d6 = the load_all build at measurement time) against pin 430ef64cc, comparator code taken from DRM.jl tools/parity_fixture.R (its fe_cells loop body, parity_numeric at tol 1e-4) and tools/parity_se.R (its rtol_se/atol_se/se_of/compare_cell, lifted without running the script), banked in the pin clone docs/dev-log/evidence/parity-fixtures.tsv (capability_id fe_biv_student) and parity-se.tsv (cell_id se_biv_student): engine='tmb' vs engine='julia' on the test-biv-student.R draw (simulate_biv_student_truth, n = 400, seed 6401, beta1 = c(0.2, 0.45), beta2 = c(-0.3, -0.25), sigma1 = 0.55, sigma2 = 0.85, nu = 7, rho12 = 0.35), coefficients 3.770973e-07 (8/8 name-matched), logLik -928.707976349488 (tmb) vs -928.707976349514 (julia), diff 2.569323e-11, SE 2.045530e-07 abs / 9.013340e-07 rel over 8 SEs; PARITY_PASS and SE_PASS. The negative control in the same table (se_julia[1]*1.10) reads NEGATIVE_CONTROL_OK at rel 9.090897e-02. Same parameterisation on both sides: identity mu1/mu2, log sigma1/sigma2 as SCALES (marginal SD = sigma*sqrt(nu/(nu-2))), one SHARED nu on the logm2 link nu = 2 + exp(eta), guarded-atanh rho12 as the SCATTER correlation. BOUNDARY: fixed-effect mu1/mu2 with intercept-only sigma1/sigma2/nu/rho12 -- exactly the shape native engine=\"tmb\" fits -- one fixture, one seed. NOT a claim about: random effects, phylo()/relmat()/animal()/spatial() (all refused on both engines), REML (refused), weights (refused), interval COVERAGE, or bridge-side profile/bootstrap inference (G3), which is unqualified for every bivariate fit. Zero rho12 is NOT independence at finite nu, on either engine.",
      "Restricted maximum likelihood on the FIXED-EFFECT Gaussian location-scale model. LEDGERED 2026-09-05 (leaf uncited-reml) because the parity scoreboard read this capability UNCITED on the bridge axis with NO ledger row at all, while the route had been reachable through engine = \"julia\" ever since drm_julia_reml_supported() first admitted it. The route was ALREADY admitted; this row adds the evidence, not the admission, and no bridge behaviour changes with it. SAME-TARGET RECEIPT (n = 60, seed 1, bf(y ~ x, sigma ~ z); DRM.jl aee371cc9627c24945859f4caa749e0d5b691782): coefficients agree to 9.46698275328099e-12 over 4/4 name-matched names; REML logLik -72.4399503028797 on BOTH engines (difference 7.105427357601e-14); ML logLik -69.6220714385740 on both. ESTIMATOR HONESTY read off the objects, not inferred from the absence of an abort: fit$estimator == \"REML\", fit$effective_REML == TRUE, and DRM.jl's own fit$bridge$estim_method == \"REML\"; the ML/REML gap is 2.817878864306 on BOTH engines, which an ML fit wearing a REML label could not show. SE BOUNDARY, MEASURED AND NOT SMOOTHED OVER: the two SCALE-block SEs agree to 3.148e-07 / 6.262e-07, but both MEAN-block SEs sit at 3.086e-03 / 3.000e-03 relative -- past the 1e-3 bar, so the SE receipt is SE_FAIL, not SE_PASS. The cause was LOCALISED BY A CONTROL rather than guessed: refitting the same data with sigma ~ 1 makes the mean-block SEs agree EXACTLY (relative 0.000e+00 and 2.169e-16), so the gap is carried by the sigma COVARIATE. Under drmTMB's REML construction beta_mu lives in TMB's random set, so sdreport propagates variance-parameter uncertainty into the mean block, while DRM.jl reports the canonical plug-in REML covariance; both are defensible and they differ by under 0.31% here. NOT CLAIMED: interval coverage, more than one draw, a sigma-side random effect (refused before Julia), random slopes, or any structured marker. Receipts: DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id gaussian_reml_location_scale) and parity-se.tsv (cell_id se_gaussian_reml_location_scale), each with a +10% negative control in the same table; full run in docs/dev-log/evidence/julia-r-parity/reml-uncited/receipt.md.",
      "Restricted maximum likelihood on a Gaussian mean ORDINARY random intercept `(1 | g)`. LEDGERED 2026-09-05 (leaf uncited-reml) for the same reason as the row above: the scoreboard read the capability UNCITED with no ledger row, even though A5 (PR #1170) had already established that the cell FITS. What A5 banked was an engine-direct census, not a SAME-TARGET comparison; this row banks the comparison. RECEIPT (n = 150, 15 groups x 10, seed 11, bf(y ~ x + (1 | g), sigma ~ 1); DRM.jl aee371cc9627c24945859f4caa749e0d5b691782): coefficients agree to 9.36275501572915e-11 over 3/3 name-matched names; REML logLik -127.153393170864 (tmb) vs -127.153393170863 (julia), difference 1.06581410364e-12; SEs agree to 2.036e-08 absolute / 3.333e-07 relative over 3 SEs (SE_PASS at rtol 1e-3), with a +10% negative control in the same table. ESTIMATOR HONESTY: fit$estimator, fit$effective_REML and DRM.jl's estim_method all read REML, and the ML/REML gap is 3.111474508349 (tmb) / 3.111474508348 (julia). NOTE THE CONTRAST WITH THE ROW ABOVE: here the mean-block SEs agree to 1.788e-14 and 1.890e-11, because sigma ~ 1 leaves no variance-parameter uncertainty for TMB to propagate into the mean block -- the same control that explains the other row's SE_FAIL. NOT CLAIMED: interval coverage; a random SLOPE `(1 + x | g)`, which DRM.jl refuses and the bridge still forwards as a raw Julia ArgumentError (a separate, unfixed interface defect recorded on the gaussian_random_slope_mu row); a sigma-side random effect, refused before Julia by drm_julia_check_ordinary_sigma_ranef_route_limits(); and more than one draw. Receipts: DRM.jl docs/dev-log/evidence/parity-fixtures.tsv (capability_id gaussian_reml_random_intercept_mu) and parity-se.tsv (cell_id se_gaussian_reml_random_intercept); full run in docs/dev-log/evidence/julia-r-parity/reml-uncited/receipt.md."
    ),
    next_action = c(
      "Keep coefficient and likelihood parity tests tied to exact bridge payloads. Coefficient/logLik parity re-measured 2026-08-15 against DRM.jl (coef 4.564e-06, logLik 4.584e-09, tol 1e-4); see DRM.jl docs/dev-log/evidence/parity-fixtures.tsv. G3 QUALIFIED 2026-09-05 (leaf A8): keep the profile/bootstrap receipt (docs/dev-log/evidence/julia-r-parity/p2-g3/g3-qualification-receipt.md) re-runnable against future DRM.jl pins.",
      "Keep residual rho12 result-shape and Route B parity tests green, and keep tests/testthat/test-julia-biv-inference.R green: it is the standing guard on the readiness SPLIT (a bivariate fit carrying a covariance provider must stay not-ready) and on the live tmb-vs-julia profile agreement. G3 is CLOSED for this route (promoted to supported 2026-09-05, leaf A8b). What would move it further: interval COVERAGE evidence, and the two neighbours this leaf did not exercise -- meta_V bivariate fits and a partially observed bivariate response. This row does NOT license the structured bivariate route, which has its own row.",
      "Keep first phylo-mean result-shape and Route A parity tests; do not widen to sigma-phylo here.",
      "Keep the include==drop equality tests green on both sides (DRM.jl default suite + tests/testthat/test-julia-missing.R). Non-Gaussian observed-data likelihoods stay gated until audited; missing predictors stay predictor='fail'. G3 QUALIFIED 2026-09-05: promoted partial -> supported after DRM.jl#646 (merged as DRM.jl#648) fixed both of A8's blockers. Hold the DRM.jl version floor: this row's evidence is RED at pin 430ef64cc and green at DRM.jl main 84120ff74, so keep tests/testthat/test-julia-missing.R's #646 guard block green -- it is the drmTMB-side tripwire for a DRM.jl downgrade. Do NOT promote to claim interval COVERAGE: none was simulated. The disclosed bootstrap narrowing on masked fits is shared by BOTH engines and is tracked for a cross-engine fix as drmTMB#1188; closing #1188 should retire the disclosure paragraph, not this promotion.",
      "#575 fixed (exact REML gradient, feat/575-exact-reml-gradient); bridge coef/logLik re-measure GATE-PASS at 1.9e-05 / 1.7e-04 (within recorded tol 0.03/0.0251). NO SE or interval evidence was re-measured; interval_status unchanged and the coverage split still blocks any status move. Bank a same-target SE receipt next, then fit-specific CI/status parity before release language.",
      "Keep the standing gate (test_phylo_count_largep_gate.jl) and the large-p SE cells green against future comparator builds. The p=10,000 single-engine claim stays single-engine unless a native comparator is attempted at that scale (a deliberate non-goal). Interval_status does not move without a coverage campaign.",
      "Keep the three-member parity harness (tools/parity_phylo_nongaussian.R, SE columns included since 2026-08-27) green against future comparator builds; widen beyond one fixture/seed only if a claim needs it. Interval_status does not move without a coverage campaign.",
      "Compare current DRM.jl accepted families with the R gate before widening. DRM.jl-vs-gate comparison now exists and is re-runnable: DRM.jl tools/parity_ledger.py against a pinned drmTMB ref, with docs/dev-log/evidence/2026-08-14-drmtmb-parity-ledger.md. PROMOTION 2026-08-27: keep the four family cells green in DRM.jl tools/parity_classc.R; beta stays an excluded neighbour until drmTMB itself admits relmat on beta_family().",
      "BOUNDARY IS PERMANENT (D-179 #3). Keep tests/testthat/test-xfam-bridge.R and DRM.jl's cross-family tests green; do not spend simulation-recovery compute here unless the owner reopens the boundary. The r_bridge_status re-examination named earlier is CLOSED: the route is reachable from R (drmTMB_julia_xfam_bridge) and `experimental` is fair.",
      "BOUNDARY IS PERMANENT (drmTMB#1108, 2026-09-05). Do NOT design a wider engine_control: the earlier next_action advertised work that cannot be finished, because most of drm_control() has no DRM.jl counterpart to forward to. Keep the totality test in tests/testthat/test-julia-optimizer-controls.R green -- it asserts that every field of drm_control() other than optimizer refuses, so the contract cannot silently fall behind the constructor. Widening the whitelist means adding a DRM.jl drm() kwarg to _BRIDGE_KNOWN_OPTION_KEYS on that side first, then one named entry here.",
      "Keep Workflow G live R gate green; do not claim CRAN-default Julia. Independent coefficient/logLik parity for FE Poisson/NB2/Gamma(log) measured through engine='julia' on 0.7.0 (1.03e-12 / 6.89e-08 / 5.32e-06); see DRM.jl docs/dev-log/evidence/parity-fixtures.tsv. G3 QUALIFIED 2026-09-05 (leaf A8), including the #1123 bootstrap fix: keep the profile/bootstrap receipt (docs/dev-log/evidence/julia-r-parity/p2-g3/g3-qualification-receipt.md) re-runnable against future DRM.jl pins.",
      "Keep location-scale-scale parity tests green across ML, REML, and missing-response routes. The forced dense fallback and current multi-component route remain capped at 5000 observations; use the sparse single-component route for whole-tree scale.",
      "G3 and G4 are met (2026-09-07); keep the fe_student interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY per the #1187 precedent -- do NOT add an endpoint-equality bootstrap gate, which cannot hold when each engine draws its own resamples.",
      "G3 and G4 are met (2026-09-07); keep the fe_lognormal interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the fe_gamma interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the fe_poisson interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the fe_nbinom2 interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the fe_beta interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the zi_poisson interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "G3 and G4 are met (2026-09-07); keep the zi_nbinom2 interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY, per the #1187 precedent -- do not add an endpoint-equality bootstrap gate.",
      "Three follow-ups, none of them blocking this row at partial. (1) fitted()/residuals() on this route return the count-component mean, not the hurdle mean -- the zi_nbinom2 leaf owns the DRM.jl-side _bridge_fitted_marginal fix; re-measure FITTED_MAXDIFF (1.094 today) when it lands. (2) engine = \"julia\" is still MORE PERMISSIVE than native about count modifiers: nbinom2() + hu and poisson() + hu route through the bridge and are refused natively ('nbinom2() models only support mu, sigma, and optional zi. Unsupported parameter: hu', measured 2026-09-05). Fencing that needs tests/testthat/test-parity-matrix.R and tools/write-parity-matrix.R to drop their bridge_family = nbinom2 pin for this route, so it is an integrator change, not a family leaf's. (3) G3: no profile/bootstrap receipt through engine = \"julia\" on this route, so promotion beyond partial is not open.",
      "Wave-1 bar for r_bridge_status experimental -> partial (design/192) needs the unopted non-interactive route check, not run here. Keep the census re-runnable against future DRM.jl pins (census.R); the REML cell is the one ordinary-RE shape DRM.jl #624 admits.",
      "Two defects to fix outside this row, then re-measure: (a) surface the recov_ block through sdpars/corpars in drm_julia_structured_parameters() with native labels; (b) add a random-slope predicate to drm_julia_reml_supported() so the REML refusal is drmTMB's own. Do not widen REML here (DRM.jl #624 scope).",
      "Do not promote on parity: a same-target comparison needs a matching integrator (a Laplace option in DRM.jl's sigma-RE route, or an AGHQ option in drmTMB's). Until then the honest claim is 'fits, different marginal approximation'; keep REML refused on both sides.",
      "Keep the fe_beta_binomial receipt re-runnable (tests/testthat/test-julia-family-beta_binomial.R live test, same draw); do not promote beyond partial without a bridge-side inference (G3) receipt; a phylo() row for this family needs its own DRM.jl receipt first.",
      "predict() response/link for this family is closed by drmTMB#1195 (merges after this integration PR); re-verify the fix landed before promoting beyond partial. type = \"quantile\" through the bridge is the separate cross-family gap drmTMB#1198, not owned by this row. Keep the fe_cumulative_logit receipt re-runnable.",
      "G3 and G4 are met (2026-09-07); keep the fe_skew_normal interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY per the #1187 precedent -- do NOT add an endpoint-equality bootstrap gate, which cannot hold when each engine draws its own resamples. The SkewNormal simulate branch that unblocked this row is DRM.jl #767; keep test/test_skewnormal.jl green or the parametric bootstrap silently regresses to throwing on every replicate.",
      "G3 and G4 are met (2026-09-07); keep the fe_tweedie interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY per the #1187 precedent -- do NOT add an endpoint-equality bootstrap gate, which cannot hold when each engine draws its own resamples.",
      "G3 and G4 are met (2026-09-07); keep the fe_zero_one_beta interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY per the #1187 precedent -- do NOT add an endpoint-equality bootstrap gate, which cannot hold when each engine draws its own resamples.",
      "G3 and G4 are met (2026-09-07); keep the fe_truncated_nbinom2 interval trio green in DRM.jl tools/parity_intervals.R. Bootstrap is scored OVERLAP ONLY per the #1187 precedent -- do NOT add an endpoint-equality bootstrap gate, which cannot hold when each engine draws its own resamples.",
      "Measure q = 2 and a REML pair on the bridge axis; both are native-only today. Those two cells are what stands between this row and covered.",
      "Owner decision: anova() is wired for engine = \"tmb\" (#1240); extend it to engine = \"julia\" fits, or record the julia anova refusal as permanent.",
      "Owner decision: wire heritability/icc/repeatability for the bridge off fit$bridge$vcov (feasibility measured; needs the name map, the tree-height scale conversion and the native guards), or record the fence as permanent. Separately, drmTMB#1231 questions the working-scale estimand on the NATIVE side.",
      "Keep the fe_biv_lognormal receipt re-runnable (tests/testthat/test-julia-family-biv_lognormal.R live test, same draw). Do not promote beyond partial without a bridge-side inference (G3) receipt, which first needs a residual-bivariate profile/bootstrap route on the bridge -- the identical blocker on biv_gaussian_residual, so both rows lift together or not at all. A phylo(), random-effect or predictor-driven sigma1/sigma2/rho12 row for this family needs a NATIVE route first: drm_build_biv_lognormal_spec() refuses all three today, so there is no same-target comparator to measure against.",
      "Keep the fe_biv_student receipt re-runnable (tests/testthat/test-julia-family-biv_student.R live test, same draw); do not promote beyond partial without a bridge-side inference (G3) receipt. Any widening -- random effects, a phylo() axis, or non-intercept sigma1/sigma2/nu/rho12 -- needs the NATIVE route to admit it first, because a shape engine=\"tmb\" refuses has no same-target comparator and so can carry no parity receipt; drm_julia_refuse_biv_student_beyond_native() enforces that today.",
      "Re-measure if drm_julia_reml_supported() widens: this row's fence is the fixed-effect Gaussian shape only. The mean-block SE convention difference is DOCUMENTED, not fixed -- which covariance engine = \"julia\" should report for a REML fit is a design question, and until it is settled no interval or coverage claim may be made on this route.",
      "Give drm_julia_reml_supported() a random-SLOPE predicate so `(1 + x | g)` + REML is refused by drmTMB instead of forwarded to Julia as a raw ArgumentError -- that is the shape a user is most likely to reach for from this row, and it is the same unguarded branch fe_poisson and zi_poisson hit."
    ),
    issue = c(
      rep("drmTMB#544", 10),
      "drmTMB#499",
      "DRM.jl#545",
      rep("drmTMB#544", 9),
      "drmTMB#544",
      "drmTMB#544",

      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#1116",
      "drmTMB#1117",
      "drmTMB#1115",
      "drmTMB#544",
      "drmTMB#544",
      "drmTMB#1142",
      "drmTMB#1142"
    ),
    stringsAsFactors = FALSE
  )
}

# Hopper Phase 1.5 (#5 / DRM.jl twin) admitted cells only  -  not a family expansion list.
drm_julia_phase15_admitted_cells <- function() {
  caps <- drm_julia_capability_comparison()
  caps[
    caps$capability_id %in%
      c(
        "base_gaussian_location_scale",
        "biv_gaussian_residual",
        "gaussian_phylo_mean"
      ),
    ,
    drop = FALSE
  ]
}

drm_julia_setup_state <- new.env(parent = emptyenv())
drm_julia_phylo_payload_cache <- new.env(parent = emptyenv())

# #1708: the engine = "julia" Gaussian path returns before the native TMB
# builder's #1697 finite-value guards, so apply the same checks (same messages,
# same helper) to the observed response and the fixed-effect mu/sigma designs
# before handing off to Julia. NA/NaN responses are not checked here.
drm_julia_abort_if_nonfinite_gaussian <- function(formula, data, env) {
  for (entry in formula$entries) {
    dpar <- entry$dpar
    if (!(dpar %in% c("mu", "sigma"))) next
    if (identical(dpar, "mu") && !is.null(entry$lhs)) {
      y <- tryCatch(eval(entry$lhs, data, env), error = function(e) NULL)
      if (is.numeric(y) && !all(is.finite(y[!is.na(y)]))) {
        cli::cli_abort(
          "Gaussian models require finite observed response values."
        )
      }
    }
    rhs <- drm_strip_structured_terms(entry$rhs)
    f <- stats::as.formula(paste("~", deparse1(rhs)), env = env)
    X <- tryCatch(
      stats::model.matrix(
        f,
        stats::model.frame(f, data = data, na.action = stats::na.omit)
      ),
      error = function(e) NULL
    )
    if (!is.null(X)) drm_abort_if_nonfinite_fit_design(X, dpar = dpar)
  }
  invisible(NULL)
}

# The Julia routes return before the native builders check the response, so give
# the native refusal of a factor or ordered response here (#1481). Without it a
# mixed-family model fitted the level codes, and the other routes stopped inside
# Julia with a MethodError. An ordinal response is the one that may be ordered.
drm_julia_reject_factor_response <- function(y, response, family_type) {
  if (!is.factor(y) || identical(family_type, "cumulative_logit")) {
    return(invisible(NULL))
  }
  switch(
    family_type,
    binomial = prepare_binomial_response(y, response),
    beta_binomial = prepare_betabinomial_response(y, response),
    zero_one_beta = prepare_zero_one_beta_response(y, response),
    drm_reject_factor_response(y, response, switch(
      family_type,
      gaussian = "Gaussian",
      student = "Student-t",
      skew_normal = "skew-normal",
      lognormal = "Lognormal",
      gamma = "Gamma",
      tweedie = "Tweedie",
      beta = "Beta",
      poisson = "Poisson",
      nbinom2 = "NB2",
      truncated_nbinom2 = "Zero-truncated NB2",
      biv_gaussian = "bivariate Gaussian",
      biv_lognormal = "bivariate lognormal",
      biv_student = "bivariate Student-t",
      family_type
    ))
  )
}

drmTMB_julia_bridge <- function(
  formula,
  family,
  data,
  env,
  weights_missing,
  control,
  impute,
  missing,
  REML = FALSE,
  call,
  priors = NULL,
  weights = NULL
) {
  REML <- drm_control_flag(REML, "REML")
  has_sd_prior <- !is.null(priors) && any(vapply(priors, inherits, logical(1), "drm_sd_prior"))
  has_residual_sd_prior <- !is.null(priors) && any(vapply(priors, inherits, logical(1), "drm_residual_sd_prior"))
  has_correlation_prior <- !is.null(priors) && any(vapply(
    priors, inherits, logical(1), "drm_correlation_prior"
  ))
  if (has_sd_prior && has_correlation_prior && !has_residual_sd_prior) {
    cli::cli_abort("Julia prior-table v4 does not support mixing random-effect SD and correlation priors yet.")
  }
  if (has_sd_prior || has_residual_sd_prior) {
    if (isTRUE(REML)) stop("SD priors through Julia require ML", call. = FALSE)
    if (!isTRUE(weights_missing)) drm_julia_validate_sd_unit_weights(weights, nrow(data))
    # Validate the full request before any alternate bridge can discard it.
    drm_resolve_priors_native(formula, family, data, priors)
  }
  drm_julia_refuse_binomial_nonlogit_sd(formula, family)
  # A cross-family pair has no single bridge family type; resolving it here
  # would abort on the mixed-response check before the xfam bridge is reached.
  bridge_family_type <- if (drm_julia_is_cross_family(family)) {
    NULL
  } else {
    drm_julia_bridge_family_type(family)
  }
  drm_julia_refuse_offset_unsupported(formula, family_type = bridge_family_type)
  drm_julia_refuse_marker_slope_unsupported(
    formula, family_type = bridge_family_type
  )
  if (!is.null(bridge_family_type)) {
    for (entry in formula$entries) {
      if (entry$dpar %in% c("mu", "mu1", "mu2") && !is.null(entry$lhs)) {
        drm_julia_reject_factor_response(
          tryCatch(eval(entry$lhs, data, env), error = function(e) NULL),
          entry$response,
          bridge_family_type
        )
      }
    }
  }
  if (drm_julia_joint_requested(formula, impute, missing)) {
    return(drmTMB_julia_joint_bridge(
      formula = formula, family = family, data = data, env = env,
      weights_missing = weights_missing, control = control, impute = impute,
      missing = missing, REML = REML, call = call
    ))
  }
  # #2280: the routes below drop incomplete rows, so an explicit
  # predictor = "fail" must be applied first, as native TMB does. `missing`
  # holds the default control when omitted, hence the look at `call`.
  if (
    "missing" %in% names(as.list(call))[-1L] &&
      drm_missing_explicit_predictor_fail(missing)
  ) {
    drm_validate_complete_predictors(formula, data)
  }
  if (drm_julia_is_cross_family(family)) {
    drm_julia_refuse_reml_unsupported(REML, "cross-family")
    return(drmTMB_julia_xfam_bridge(
      formula = formula,
      family = family,
      data = data,
      env = env,
      weights_missing = weights_missing,
      control = control,
      impute = impute,
      missing = missing,
      REML = REML,
      call = call
    ))
  }
  family_type <- drm_julia_bridge_family_type(family)
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_phylo_interaction_sd_route_admitted(formula)) {
    drm_julia_refuse_reml_unsupported(
      REML, "Binomial phylogenetic-interaction SD"
    )
    return(drmTMB_julia_binomial_phylo_interaction_sd_bridge(
      formula = formula, family = family, data = data, env = env,
      weights_missing = weights_missing, control = control, impute = impute,
      missing = missing, REML = REML, call = call
    ))
  }
  drm_julia_check_ordinary_sigma_ranef_route_limits(
    formula = formula,
    family_type = family_type,
    REML = REML
  )
  if (
    identical(family_type, "biv_gaussian") &&
      drm_julia_has_structured_term(formula)
  ) {
    # Widened 2026-09-05: DRM.jl's q=2 structured route fits `method = :REML`
    # for the providers in `drm_julia_biv_q2_reml_providers()`; every other q2
    # structured shape (animal today, and any layout the provider list does not
    # name) keeps this refusal unchanged.
    if (!drm_julia_biv_q2_reml_supported(formula)) {
      drm_julia_refuse_reml_unsupported(
        REML,
        "bivariate q2 known-covariance structured-effect"
      )
    }
    return(drmTMB_julia_biv_known_structured_bridge(
      formula = formula,
      family = family,
      data = data,
      env = env,
      weights_missing = weights_missing,
      control = control,
      impute = impute,
      missing = missing,
      REML = REML,
      call = call
    ))
  }
  if (drm_julia_has_structured_term(formula)) {
    drm_julia_refuse_reml_unsupported(REML, "structured-effect")
    return(drmTMB_julia_structured_bridge(
      formula = formula,
      family = family,
      data = data,
      env = env,
      weights_missing = weights_missing,
      control = control,
      impute = impute,
      missing = missing,
      REML = REML,
      call = call
    ))
  }
  if (!isTRUE(weights_missing) && !has_sd_prior && !has_residual_sd_prior) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support {.arg weights} yet.",
      i = "Use native {.code engine = \"tmb\"} for weighted fits until the bridge has a weights payload."
    ))
  }
  if (!is.null(impute)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support {.arg impute} yet.",
      i = "Use native {.code engine = \"tmb\"} for imputation workflows until the bridge has an imputation payload."
    ))
  }
  missing_control <- drm_parse_missing_control(missing)
  if (!drm_julia_missing_supported(missing_control, family_type)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support this {.arg missing} route yet.",
      i = "Supported: {.code response = \"drop\"}, or {.code response = \"include\"} for the supported Gaussian, bivariate Lognormal and bivariate Student-t routes."
    ))
  }
  control_overrides <- drm_julia_translate_control(control)

  has_phylo <- drm_julia_has_phylo_term(formula)
  family_tag <- if (
    identical(family_type, "binomial") &&
      family$link %in% c("probit", "cloglog")
  ) {
    paste0("binomial_", family$link)
  } else {
    drm_julia_family_tag(family_type, has_phylo = has_phylo)
  }
  drm_julia_refuse_fe_only_random_effects(
    formula,
    family_type,
    data = data
  )
  drm_julia_refuse_all_singleton_groups(formula, data)
  drm_julia_refuse_ordinary_mean_re_unlabelled(formula, family_type)
  drm_julia_refuse_poisson_multi_sd_targets(formula, family_type)
  drm_julia_refuse_multi_mean_re_sd(formula, family_type)
  drm_julia_refuse_gaussian_ordinary_re_factor_fe(formula, family_type, data)
  drm_julia_refuse_biv_student_beyond_native(formula, family_type)
  drm_julia_refuse_unadmitted_predictor_dpars(formula, family_type)
  drm_julia_refuse_sd_with_sigma_predictor(formula, family_type)
  drm_julia_refuse_cumulative_logit_disc(formula, family_type)
  # REML forwards to DRM.jl's `drm(...; method = :REML)` for univariate
  # Gaussian cells: the fixed-effect location-scale model, Gaussian
  # location-scale models with a phylo term on sigma (with or without a matching
  # mean-side phylo term), and location-scale-scale sd(...) / sd_phylo(...)
  # models (DRM.jl #558). The mean-only phylo Gaussian route (sigma ~ 1) without
  # sd() and the phylo-only families still return ML on the DRM.jl side, so
  # warn and fit ML rather than silently mislead. Bivariate q4 phylo
  # (`biv_gaussian` with phylo on all four axes) IS now supported  -  DRM.jl's
  # `drm(biv; method = :REML)` fits the q4 PLSM by Patterson-Thompson restricted
  # likelihood, and the bridge forwards `method = "REML"` to it via the payload.
  reml_supported <- drm_julia_reml_supported(
    formula = formula,
    family_type = family_type
  )
  # The mean-only phylo Gaussian REML admission (see drm_julia_reml_supported())
  # is DRM.jl's sparse location-only route, whose own REML gate excludes a model
  # carrying missing responses. With the DEFAULT `missing = miss_control()` the
  # bridge drops NA rows below, before marshalling, so nothing missing ever
  # reaches that gate. With an explicit non-default response engine the NA rows
  # ARE passed through and DRM.jl throws its own ArgumentError plus a JuliaCall
  # trace -- so withdraw the admission here and refuse with drmTMB's message
  # instead. Native `engine = "tmb"` refuses this univariate combination too
  # ("`REML` is not implemented with explicit missing-data engines yet").
  if (
    isTRUE(reml_supported) &&
      !identical(missing_control$response, "drop") &&
      isTRUE(drm_julia_reml_phylo_mean_only(formula)) &&
      identical(family_type, "gaussian") &&
      isTRUE(drm_julia_has_phylo_term(formula)) &&
      !isTRUE(drm_julia_has_sigma_phylo_term(formula)) &&
      !isTRUE(drm_julia_has_sd_term(formula))
  ) {
    reml_supported <- FALSE
  }
  if (isTRUE(REML) && !reml_supported) {
    drm_julia_refuse_reml_unsupported(
      REML,
      drm_julia_reml_cell_label(
        formula = formula,
        family_type = family_type
      )
    )
  }
  # #694: when the missing control requests response = "drop" (the drmTMB
  # default), drop NA rows on the R side BEFORE marshalling. DRM.jl's non-Gaussian
  # phylo/count Laplace routes have no internal missing handling, so passing NA
  # rows through returns NaN / non-convergence instead of the dropped-case fit
  # native TMB gives. Dropping here also keeps the fit's stored data, nobs, and
  # phylo row_order / species consistent on the complete-case data.
  # The dropped count is stored on the data and copied onto the fit so
  # check_drm() can report it (#1454). response = "include" does not drop.
  if (identical(missing_control$response, "drop")) {
    data <- drm_julia_drop_missing_rows(data, formula)
  }
  if (identical(missing_control$response, "include") &&
      family_type %in% c("biv_lognormal", "biv_student")) {
    drm_julia_refuse_biv_partial_inputs(formula, data)
  }
  if (identical(family_type, "gaussian")) {
    drm_julia_abort_if_nonfinite_gaussian(formula, data, env)
  }
  bridge_payload <- drm_julia_bridge_payload(
    formula = formula,
    family_type = family_type,
    data = data,
    env = env,
    method = if (isTRUE(REML) && reml_supported) "REML" else "ML",
    control_overrides = control_overrides,
    link = family$link
  )
  # Kept so that profile / bootstrap refits send the same family tag as the fit
  # (`model_type` can differ, e.g. "hurdle_nbinom2" or a binomial link).
  bridge_payload$family_tag <- family_tag
  resolved_priors <- NULL
  sd_groups <- character()
  prior_version <- NULL
  if (!is.null(priors)) {
    resolved_priors <- drm_resolve_priors_native(formula, family, data, priors)
    has_bivariate_rho12_fixed <- has_correlation_prior &&
      any(vapply(priors, function(p) inherits(p, "drm_fixed_prior") &&
        p$dpar %in% c("mu1", "mu2"), logical(1))) &&
      any(vapply(priors, function(p) inherits(p, "drm_correlation_prior") &&
        identical(p$dpar, "rho12"), logical(1)))
    if (has_residual_sd_prior || has_bivariate_rho12_fixed ||
        drm_julia_has_student_t_with_sd_prior(priors)) {
      prior_version <- "v5"
      mu <- formula$entries[[which(vapply(formula$entries, function(e) identical(e$dpar, "mu"), logical(1)))]]
      sd_groups <- vapply(extract_random_mu_terms(mu$rhs, "mu")$terms, `[[`, character(1), "group")
      prior_options <- drm_julia_prior_v5_options(
        priors, resolved_priors, bridge_payload$coef_labels, sd_groups
      )
    } else if (has_correlation_prior) {
      prior_version <- "v4"
      prior_options <- drm_julia_prior_v4_options(priors, resolved_priors)
    } else if (has_sd_prior) {
      mu <- formula$entries[[which(vapply(formula$entries, function(e) identical(e$dpar, "mu"), logical(1)))]]
      terms <- extract_random_mu_terms(mu$rhs, "mu")$terms
      sd_groups <- vapply(terms, `[[`, character(1), "group")
      prior_version <- if (length(sd_groups) == 2L) "v3" else "v2"
      prior_options <- drm_julia_prior_v2_options(priors, resolved_priors)
      if (identical(prior_version, "v3")) {
        prior_options$prior_contract <- "parameter_priors_v3"
        prior_options$priors_v3 <- prior_options$priors_v2
        prior_options$prior_expected_v3 <- prior_options$prior_expected_v2
        prior_options$priors_v2 <- prior_options$prior_expected_v2 <- NULL
      }
    } else {
      prior_options <- drm_fixed_prior_bridge_options(priors, resolved_priors)
      if (any(vapply(priors, function(p) inherits(p, "drm_fixed_prior") &&
          identical(p$kind, "student_t"), logical(1)))) {
        prior_version <- "fixed_v2"
      }
    }
    bridge_payload$options <- utils::modifyList(bridge_payload$options, prior_options)
  }

  conditional_components <- drm_julia_conditional_gaussian_components_spec(
    formula, family_type
  )
  if (!is.null(conditional_components)) {
    drm_julia_validate_conditional_gaussian_components_data(
      conditional_components, data
    )
  }
  measured <- NULL
  if (identical(missing_control$response, "include") &&
      family_type %in% c("biv_lognormal", "biv_student")) {
    response_columns <- vapply(
      Filter(function(entry) entry$dpar %in% c("mu1", "mu2"), formula$entries),
      function(entry) entry$response,
      character(1L)
    )
    if (length(response_columns) != 2L || anyDuplicated(response_columns)) {
      cli::cli_abort("Partial bivariate responses require two distinct response columns.")
    }
    predictors <- unique(unlist(lapply(formula$entries, function(entry) all.vars(entry$rhs))))
    predictor_columns <- intersect(predictors, names(data))
    if (anyNA(data[, predictor_columns, drop = FALSE])) {
      cli::cli_abort("Partial bivariate responses require complete predictor columns.")
    }
    present <- rowSums(!is.na(data[, response_columns, drop = FALSE]))
    measured <- sum(present > 0L)
    if (identical(family_type, "biv_lognormal") && any(present < 2L)) {
      drm_julia_setup()
      supports_partial_pairs <- JuliaCall::julia_eval(
        paste0(
          "isdefined(drmTMB_backend, :_BRIDGE_BIVARIATE_LOGNORMAL_PARTIAL_PAIRS_V1) && ",
          "drmTMB_backend._BRIDGE_BIVARIATE_LOGNORMAL_PARTIAL_PAIRS_V1 === true"
        )
      )
      if (!isTRUE(supports_partial_pairs)) {
        cli::cli_abort(c(
          "The Julia backend does not support Lognormal partial response pairs.",
          i = "Use a compatible DRModels.jl build or filter to complete pairs."
        ))
      }
    }
  }

  result <- if (is.null(conditional_components)) {
    drm_julia_call_bridge(
      formula = bridge_payload$formula,
      family = family_tag,
      data = bridge_payload$data,
      tree = bridge_payload$tree,
      options = bridge_payload$options
    )
  } else {
    drm_julia_call_conditional_gaussian_components(
      formula = bridge_payload$formula,
      family = family_tag,
      data = bridge_payload$data,
      tree = bridge_payload$tree,
      options = bridge_payload$options
    )
  }
  if (!is.null(measured)) {
    returned <- as.numeric(result[["nobs"]])
    if (length(returned) != 1L || !is.finite(returned) || returned != measured) {
      cli::cli_abort(c(
        "The Julia backend did not retain the expected bivariate response rows.",
        i = "Use a DRModels.jl build that supports partial response pairs for this family."
      ))
    }
  }
  result <- drm_julia_restore_row_order(result, bridge_payload$row_order)
  if (identical(prior_version, "v5")) {
    drm_julia_validate_prior_v5_result(result, prior_options$prior_expected_v5)
  } else if (identical(prior_version, "v4")) {
    drm_julia_validate_prior_v4_result(
      result, prior_options$prior_expected_v4
    )
  } else if (has_sd_prior) {
    expected_prior <- prior_options[[paste0("prior_expected_", prior_version)]]
    expected_coordinates <- c(paste0("mu_", bridge_payload$coef_labels$mu),
      paste0("sigma_", bridge_payload$coef_labels$sigma),
      paste0("eta_sd[mu|", sd_groups, "|(Intercept)]"))
    drm_julia_validate_prior_v2_result(result, expected_prior, expected_coordinates, version = prior_version)
  } else if (identical(prior_version, "fixed_v2")) {
    drm_julia_validate_fixed_priors_v2_result(result, resolved_priors)
  } else if (!is.null(priors)) {
    if (!identical(as.character(result[["fixed_prior_contract"]]), "fixed_effect_priors_v1")) {
      cli::cli_abort("The Julia backend did not confirm the fixed-effect prior target; use a DRModels.jl build supporting fixed_effect_priors_v1.")
    }
    expected_method <- if (any(resolved_priors$precision > 0)) "MAP" else "ML"
    if (!identical(toupper(as.character(result[["estim_method"]])), expected_method)) {
      cli::cli_abort("The Julia backend reported an estimator inconsistent with the resolved fixed-effect priors.")
    }
  }
  out <- new_drmTMB_julia(
    result = result,
    call = call,
    formula = formula,
    family = family,
    data = data,
    family_type = family_type,
    structured_sd_scales = bridge_payload$structured_sd_scales,
    bridge_payload = bridge_payload,
    requested_REML = isTRUE(REML),
    effective_REML = isTRUE(REML) && isTRUE(reml_supported)
  )
  if (identical(prior_version, "v5")) {
    out$priors <- priors
    out$resolved_priors <- resolved_priors
    out$resolved_sd_prior <- resolved_priors[resolved_priors$class == "sd_gamma", , drop = FALSE]
    out$resolved_residual_sd_prior <- resolved_priors[resolved_priors$class == "residual_sd", , drop = FALSE]
    out$resolved_correlation_prior <- resolved_priors[resolved_priors$class == "correlation", , drop = FALSE]
    out$fixed_prior_penalty <- as.numeric(result[["fixed_prior_penalty"]])
    out$residual_sd_prior_penalty <- as.numeric(result[["residual_sd_prior_penalty"]])
    out$random_effect_sd_prior_penalty <- as.numeric(result[["random_effect_sd_prior_penalty"]])
    out$correlation_prior_penalty <- as.numeric(result[["correlation_prior_penalty"]])
    out$prior_penalty <- as.numeric(result[["prior_penalty"]])
    out$penalized_objective <- as.numeric(result[["penalized_objective"]])
    out$logLik <- as.numeric(result[["logLik"]])
    out$logLik_unpenalized <- out$logLik
    out$log_prior <- as.numeric(result[["log_prior"]])
    out$objective <- as.numeric(result[["objective"]])
    out$penalised <- isTRUE(result[["penalised"]])
    out$pd_hessian_unpenalised <- result[["pd_hessian_unpenalised"]]
    out$prior_held_params <- result[["prior_held_params"]]
    out$se_type <- as.character(result[["se_type"]])
    out$prior_gradient <- as.numeric(result[["prior_gradient"]])
    out$likelihood_gradient <- as.numeric(result[["data_gradient"]])
    out$penalized_gradient <- as.numeric(result[["penalized_gradient"]])
    if (nrow(out$resolved_residual_sd_prior) > 0L) {
      out$residual_sd_prior_measure <- "natural_sd"
      out$residual_sd_prior_jacobian <- "none"
    }
    out$covariance_interpretation <- "local penalized-objective curvature; not calibrated sampling covariance"
  } else if (identical(prior_version, "v4")) {
    out$priors <- priors
    out$resolved_priors <- resolved_priors
    correlation_at <- which(resolved_priors$class == "correlation")
    out$resolved_correlation_prior <- resolved_priors[
      resolved_priors$class == "correlation", , drop = FALSE
    ]
    resolved_v4_correlation <- Filter(function(row) {
      row$class %in% c("residual_correlation", "random_effect_correlation")
    }, result[["resolved_priors_v4"]])
    if (length(correlation_at) != 1L || length(resolved_v4_correlation) != 1L) {
      cli::cli_abort("Julia v4 did not return exactly one resolved correlation target.")
    }
    returned_correlation <- resolved_v4_correlation[[1L]]
    out$resolved_priors$support_guard <- NA_real_
    out$resolved_priors$log_normalizer <- NA_real_
    out$resolved_priors$support_guard[correlation_at] <- as.double(returned_correlation[["support_guard"]])
    out$resolved_priors$log_normalizer[correlation_at] <- as.double(returned_correlation[["log_normalizer"]])
    out$resolved_correlation_prior <- out$resolved_priors[
      out$resolved_priors$class == "correlation", , drop = FALSE
    ]
    out$correlation_prior_support_guard <- as.double(returned_correlation[["support_guard"]])
    out$correlation_prior_log_normalizer <- as.double(returned_correlation[["log_normalizer"]])
    out$fixed_prior_penalty <- as.numeric(result[["fixed_prior_penalty"]])
    out$correlation_prior_penalty <- as.numeric(result[["correlation_prior_penalty"]])
    out$penalized_objective <- as.numeric(result[["penalized_objective"]])
    out$logLik <- as.numeric(result[["logLik"]])
    out$logLik_unpenalized <- out$logLik
    out$log_prior <- as.numeric(result[["log_prior"]])
    out$objective <- as.numeric(result[["objective"]])
    out$penalised <- isTRUE(result[["penalised"]])
    out$pd_hessian_unpenalised <- result[["pd_hessian_unpenalised"]]
    out$prior_held_params <- result[["prior_held_params"]]
    out$se_type <- as.character(result[["se_type"]])
    out$prior_gradient <- as.numeric(result[["fixed_prior_gradient"]]) +
      as.numeric(result[["correlation_prior_gradient"]])
    out$likelihood_gradient <- as.numeric(result[["data_gradient"]])
    out$penalized_gradient <- as.numeric(result[["penalized_gradient"]])
    out$correlation_prior_measure <- "natural_correlation"
    out$correlation_prior_jacobian <- "none"
    out$covariance_interpretation <- "local_penalized_hessian_curvature; not calibrated sampling covariance"
  } else if (has_sd_prior) {
    out$priors <- priors
    out$resolved_priors <- resolved_priors[resolved_priors$class == "fixed", , drop = FALSE]
    out$resolved_sd_prior <- resolved_priors[resolved_priors$class == "sd_gamma", , drop = FALSE]
    out$fixed_prior_penalty <- as.numeric(result[["fixed_prior_penalty"]])
    out$sd_prior_penalty <- as.numeric(result[["sd_prior_penalty"]])
    if (identical(prior_version, "v3")) {
      out$sd_prior_penalties <- vapply(result[["sd_prior_contributions"]], `[[`, numeric(1), "penalty")
      names(out$sd_prior_penalties) <- vapply(result[["sd_prior_contributions"]], `[[`, character(1), "group")
    }
    out$penalized_objective <- as.numeric(result[["penalized_objective"]])
    out$prior_gradient <- as.numeric(result[["fixed_prior_gradient"]]) + as.numeric(result[["sd_prior_gradient"]])
    out$likelihood_gradient <- as.numeric(result[["data_gradient"]])
    out$penalized_gradient <- as.numeric(result[["penalized_gradient"]])
    out$covariance_interpretation <- "local_penalized_hessian_curvature; not calibrated sampling covariance"
  } else if (!is.null(priors)) {
    out$priors <- priors
    out$resolved_priors <- resolved_priors
    out$fixed_prior_penalty <- as.numeric(result[["fixed_prior_penalty"]])
    out$penalized_objective <- as.numeric(result[["penalized_objective"]])
    out$prior_gradient <- as.numeric(result[["prior_gradient"]])
    out$likelihood_gradient <- as.numeric(result[["likelihood_gradient"]])
    out$penalized_gradient <- as.numeric(result[["penalized_gradient"]])
    out$covariance_interpretation <- if (any(resolved_priors$precision > 0))
      "local_penalized_hessian_curvature; not calibrated sampling covariance" else NULL
  }
  out
}

# Student-t coefficient rows use the v2 fixed-only handshake when they stand
# alone. When combined with a random-intercept SD prior, route them through
# the compositional v5 handshake so the fixed and SD targets are checked and
# penalized together.
drm_julia_has_student_t_with_sd_prior <- function(priors) {
  is_fixed_t <- vapply(priors, function(p) inherits(p, "drm_fixed_prior") &&
    identical(p$kind, "student_t"), logical(1))
  is_sd <- vapply(priors, inherits, logical(1), "drm_sd_prior")
  any(is_fixed_t) && any(is_sd)
}

# Build the v5 compositional prior-table handshake. Packed target indices are
# independently reconstructed from the bridge coefficient labels and random-
# intercept term order, then echoed and checked by the Julia resolver.
drm_julia_prior_v5_options <- function(priors, resolved, coef_labels, sd_groups = character()) {
  fail <- function(message) stop(message, call. = FALSE)
  if (!is.list(priors) || !length(priors) || !is.data.frame(resolved) ||
      !nrow(resolved) || !is.list(coef_labels)) fail("Invalid v5 prior preview")
  residual_at <- which(vapply(priors, inherits, logical(1), "drm_residual_sd_prior"))
  if (length(residual_at) > 1L) fail("Julia prior-table v5 supports at most one residual-SD prior")
  correlation_at <- which(vapply(priors, inherits, logical(1), "drm_correlation_prior"))
  if (length(correlation_at) > 1L) fail("Julia prior-table v5 supports at most one random-effect correlation prior")
  rho12_mixed <- length(correlation_at) == 1L &&
    identical(priors[[correlation_at]]$dpar, "rho12")
  has_sd_prior <- any(vapply(priors, inherits, logical(1), "drm_sd_prior"))
  has_student_t_prior <- any(vapply(priors, function(p) inherits(p, "drm_fixed_prior") &&
    identical(p$kind, "student_t"), logical(1)))
  if (!length(residual_at) && !length(correlation_at) &&
      !(has_sd_prior && has_student_t_prior))
    fail("Julia prior-table v5 requires a residual-SD, supported correlation, or mixed Student-t/random-effect-SD prior")
  if (length(correlation_at) && !rho12_mixed && !identical(priors[[correlation_at]]$dpar, "mu"))
    fail("Julia prior-table v5 supports only q=2 random-effect or bivariate residual correlation priors")
  if (any(!vapply(priors, function(p) inherits(p, c("drm_fixed_prior", "drm_sd_prior",
      "drm_residual_sd_prior", "drm_correlation_prior")), logical(1))))
    fail("Julia prior-table v5 received an unsupported prior class")
  if (any(vapply(priors, function(p) inherits(p, "drm_fixed_prior") &&
      identical(p$coef, "all"), logical(1))))
    fail("Julia prior-table v5 currently requires exact fixed-effect coefficient targets")
  if (length(sd_groups) && anyDuplicated(sd_groups)) fail("Julia prior-table v5 requires distinct random-intercept groups")
  if (rho12_mixed) {
    fixed_dpars <- unique(vapply(priors[vapply(priors, inherits, logical(1), "drm_fixed_prior")],
      `[[`, character(1), "dpar"))
    if (!all(fixed_dpars %in% c("mu1", "mu2")) ||
        !all(c("mu1", "mu2") %in% names(coef_labels)))
      fail("Julia v5 rho12 composition supports fixed mu1/mu2 targets only")
    if (length(residual_at) || any(vapply(priors, inherits, logical(1), "drm_sd_prior")))
      fail("Julia v5 rho12 composition supports fixed mu1/mu2 plus one rho12 prior only")
  } else if (!all(c("mu", "sigma") %in% names(coef_labels))) {
    fail("Julia v5 bridge coefficient labels are incomplete")
  }

  fixed_count <- if (rho12_mixed) length(coef_labels$mu1) + length(coef_labels$mu2) else
    length(coef_labels$mu) + length(coef_labels$sigma)
  fixed_identity <- function(dpar, coefficient) {
    dpar_position <- match(dpar, names(coef_labels))
    if (length(dpar_position) != 1L || is.na(dpar_position))
      fail("Fixed prior preview distributional parameter is absent from bridge labels")
    labels <- coef_labels[[dpar]]
    column <- match(coefficient, labels)
    if (length(column) != 1L || is.na(column))
      fail("Fixed prior preview target is absent from bridge coefficient labels")
    offset <- sum(vapply(coef_labels[seq_len(dpar_position - 1L)],
      length, integer(1)))
    list(index = as.integer(offset + column), matrix_column = as.integer(column))
  }
  residual_rows <- which(resolved$class == "residual_sd" & resolved$dpar == "sigma" &
    resolved$coefficient == "(Intercept)" & resolved$scale == "natural_sd")
  if (length(residual_at) && (length(residual_rows) != 1L ||
      !isTRUE(all.equal(resolved$shape[[residual_rows]], priors[[residual_at]]$shape)) ||
      !isTRUE(all.equal(resolved$rate[[residual_rows]], priors[[residual_at]]$rate))))
    fail("Residual-SD prior preview target is missing, ambiguous, or mismatched")
  specs <- vector("list", length(priors))
  records <- list()
  corr_options <- NULL
  if (length(correlation_at)) {
    corr_dpar <- priors[[correlation_at]]$dpar
    corr_row <- resolved[resolved$class == "correlation" & resolved$dpar == corr_dpar, , drop = FALSE]
    fixed_rows <- resolved[resolved$class == "fixed", , drop = FALSE]
    if (!nrow(corr_row)) fail("Correlation preview target is missing")
    if (rho12_mixed) {
      if (nrow(corr_row) != 1L || corr_row$coefficient[[1L]] != "(Intercept)" ||
          !is.finite(priors[[correlation_at]]$eta) || priors[[correlation_at]]$eta <= 1)
        fail("Julia v5 rho12 prior must identify one intercept-only bivariate residual correlation")
      eta <- as.double(priors[[correlation_at]]$eta)
      guard <- 0.999999
      specs[[correlation_at]] <- list(kind = "lkj_residual_correlation", dpar = "rho12",
        coef = "(Intercept)", eta = eta, measure = "natural_correlation")
      records[[length(records) + 1L]] <- list(spec_index = as.integer(correlation_at),
        kind = "lkj_residual_correlation", class = "residual_correlation", dpar = "rho12",
        block = "bivariate_residual", coef = "(Intercept)", scale = "natural_correlation",
        eta = eta, support_guard = guard,
        log_normalizer = lbeta(0.5, eta) + log(pbeta(guard^2, 0.5, eta)))
      for (i in setdiff(seq_along(priors), correlation_at)) {
        p <- priors[[i]]
        if (!inherits(p, "drm_fixed_prior") || !p$dpar %in% c("mu1", "mu2") ||
            identical(p$coef, "all") || !p$kind %in% c("normal", "student_t"))
          fail("Julia v5 rho12 composition admits exact Normal/Student-t mu1/mu2 priors only")
        rows <- resolved[resolved$class == "fixed" & resolved$dpar == p$dpar &
          resolved$coefficient == p$coef, , drop = FALSE]
        if (nrow(rows) != 1L) fail("Bivariate fixed-prior target is missing or ambiguous")
        identity <- fixed_identity(p$dpar, p$coef)
        if (identical(p$kind, "normal")) {
          spec <- list(kind = "fixed_normal", dpar = p$dpar, coef = p$coef,
            mean = as.double(p$mean), sd = as.double(p$sd))
          extra <- list(mean = as.double(p$mean), sd = as.double(p$sd))
        } else {
          spec <- list(kind = "fixed_student_t", dpar = p$dpar, coef = p$coef,
            location = as.double(p$mean), scale = as.double(p$sd), df = as.double(p$df))
          extra <- list(location = as.double(p$mean), scale = as.double(p$sd), df = as.double(p$df))
        }
        specs[[i]] <- spec
        records[[length(records) + 1L]] <- c(list(spec_index = as.integer(i),
          kind = spec$kind, class = "fixed", dpar = p$dpar, coef = p$coef),
          extra, identity)
      }
    } else {
    local_at <- c(correlation_at, setdiff(which(vapply(priors, inherits, logical(1), "drm_fixed_prior")), correlation_at))
    local_priors <- priors[local_at]
    # v4 supplies the already-reviewed q2 target and normalized density; its
    # local spec positions are remapped below to the original v5 row numbers.
    corr_options <- drm_julia_prior_v4_options(local_priors,
      rbind(fixed_rows, corr_row))
    if (!identical(corr_options$priors_v4[[1L]]$kind, "lkj_random_effect_correlation"))
      fail("Julia v5 correlation target is not an ordinary q=2 random-effect correlation")
    for (j in seq_along(local_at)) specs[[local_at[[j]]]] <- corr_options$priors_v4[[j]]
    for (row in corr_options$prior_expected_v4) {
      local_index <- row$spec_index
      original_index <- local_at[[local_index]]
      row$spec_index <- as.integer(original_index)
      if (identical(row$class, "fixed")) {
        identity <- fixed_identity(row$dpar, row$coef)
        row$index <- identity$index
        row$matrix_column <- identity$matrix_column
      }
      if (identical(row$class, "random_effect_correlation")) {
        row$guard <- row$support_guard
        row$index <- as.integer(fixed_count + 1L)
      }
      records[[length(records) + 1L]] <- row
    }
    }
  }

  for (i in seq_along(priors)) {
    p <- priors[[i]]
    if (inherits(p, "drm_residual_sd_prior")) {
      specs[[i]] <- list(kind = "residual_sd_gamma", dpar = "sigma", coef = "(Intercept)",
        shape = as.double(p$shape), rate = as.double(p$rate), measure = "natural_sd")
      records[[length(records) + 1L]] <- list(spec_index = as.integer(i),
        kind = "residual_sd_gamma", class = "residual_sd", dpar = "sigma",
        coef = "(Intercept)", block = "gaussian_residual", measure = "natural_sd",
        shape = as.double(p$shape), rate = as.double(p$rate),
        log_normalizer = -p$shape * log(p$rate) + lgamma(p$shape),
        index = as.integer(length(coef_labels$mu) + 1L))
    } else if (inherits(p, "drm_sd_prior")) {
      if (!identical(p$dpar, "mu") || !identical(p$coef, "(Intercept)"))
        fail("Julia prior-table v5 supports only mean random-intercept SD targets")
      at <- which(resolved$class == "sd_gamma" & resolved$dpar == "mu" & resolved$group == p$group)
      if (length(at) != 1L || resolved$shape[[at]] != p$shape || resolved$rate[[at]] != p$rate)
        fail("Random-effect SD preview target is missing, ambiguous, or mismatched")
      group_position <- match(p$group, sd_groups)
      if (is.na(group_position)) fail("Random-effect SD group is absent from the formula")
      specs[[i]] <- list(kind = "ranef_sd_gamma", dpar = "mu", group = p$group,
        coef = "(Intercept)", block_kind = "iid_random_intercept",
        shape = as.double(p$shape), rate = as.double(p$rate), measure = "natural_sd")
      records[[length(records) + 1L]] <- list(spec_index = as.integer(i),
        kind = "ranef_sd_gamma", class = "ranef_sd", dpar = "mu", group = p$group,
        coef = "(Intercept)", block_kind = "iid_random_intercept",
        shape = as.double(p$shape), rate = as.double(p$rate), measure = "natural_sd",
        index = as.integer(fixed_count + group_position))
    } else if (inherits(p, "drm_fixed_prior") && !length(correlation_at)) {
      if (identical(p$coef, "all"))
        fail("Julia prior-table v5 currently requires exact fixed-effect coefficient targets")
      rows <- resolved[resolved$class == "fixed" & resolved$dpar == p$dpar, , drop = FALSE]
      if (identical(p$coef, "all")) {
        rows <- rows[!is.na(rows$reason) & startsWith(rows$reason,
          paste0("all; intercept ", p$intercept)), , drop = FALSE]
      } else rows <- rows[rows$coefficient == p$coef, , drop = FALSE]
      if (!nrow(rows)) fail("Fixed prior preview target is missing")
      if (identical(p$kind, "normal")) {
        spec <- list(kind = "fixed_normal", dpar = p$dpar, coef = p$coef,
          mean = as.double(p$mean), sd = as.double(p$sd))
        expected_extra <- list(mean = as.double(p$mean), sd = as.double(p$sd))
      } else if (identical(p$kind, "student_t")) {
        spec <- list(kind = "fixed_student_t", dpar = p$dpar, coef = p$coef,
          location = as.double(p$mean), scale = as.double(p$sd), df = as.double(p$df))
        expected_extra <- list(location = as.double(p$mean), scale = as.double(p$sd), df = as.double(p$df))
      } else {
        spec <- list(kind = "fixed_ridge", dpar = p$dpar, coef = p$coef,
          lambda = as.double(p$precision))
        expected_extra <- list(lambda = as.double(p$precision))
      }
      if (identical(p$coef, "all")) spec$intercept <- p$intercept
      specs[[i]] <- spec
      for (coef in rows$coefficient) records[[length(records) + 1L]] <- c(
        list(spec_index = as.integer(i), kind = spec$kind, class = "fixed",
          dpar = p$dpar, coef = as.character(coef)), expected_extra,
        fixed_identity(p$dpar, as.character(coef)))
    } else if (inherits(p, "drm_fixed_prior")) {
      # With q2 correlation, v4 has already produced the fixed rows in exactly
      # the same supported Normal/Student-t/ridge wire format.
      next
    } else if (!inherits(p, "drm_correlation_prior")) {
      fail("Unsupported v5 prior class")
    }
  }
  records <- records[order(vapply(records, `[[`, integer(1), "spec_index"))]
  list(prior_contract = "parameter_priors_v5", priors_v5 = specs,
    prior_expected_v5 = records)
}

# Verify Julia's semantic v5 echo and additive objective/gradient decomposition.
drm_julia_validate_prior_v5_result <- function(result, expected) {
  fail <- function(message) stop(paste("Invalid Julia v5 prior result:", message), call. = FALSE)
  required <- c("prior_contract", "resolved_priors_v5", "data_nll", "data_logLik",
    "fixed_prior_penalty", "residual_sd_prior_penalty", "random_effect_sd_prior_penalty",
    "correlation_prior_penalty", "penalized_objective", "data_gradient",
    "fixed_prior_gradient", "residual_sd_prior_gradient", "random_effect_sd_prior_gradient",
    "correlation_prior_gradient", "prior_penalty", "prior_gradient", "penalized_gradient",
    "penalised", "objective", "logLik", "log_prior", "pd_hessian_unpenalised",
    "prior_held_params", "se_type", "estim_method", "infocrit_basis")
  if (!is.list(result) || !all(required %in% names(result)) ||
      any(vapply(result[required], is.null, logical(1)))) fail("missing result fields")
  if (!identical(result[["prior_contract"]], "parameter_priors_v5") ||
      !identical(result[["estim_method"]], "MAP") ||
      !identical(result[["infocrit_basis"]], "unavailable")) fail("contract or estimator")
  actual <- result[["resolved_priors_v5"]]
  if (!is.list(expected) || !is.list(actual) || length(actual) != length(expected))
    fail("resolved prior record count")
  for (i in seq_along(expected)) {
    lhs <- actual[[i]]; rhs <- expected[[i]]
    if (!is.list(lhs) || is.null(names(lhs)) || anyDuplicated(names(lhs))) fail("invalid resolved prior record")
    kind <- rhs[["kind"]]
    extra <- switch(kind, fixed_normal = character(),
      fixed_student_t = character(), fixed_ridge = character(),
      ranef_sd_gamma = character(), residual_sd_gamma = character(),
      lkj_random_effect_correlation = character(),
      lkj_residual_correlation = c("guard", "index"),
      fail("unsupported resolved prior kind"))
    if (!setequal(names(lhs), c(names(rhs), intersect(extra, names(lhs)))))
      fail("invalid resolved prior record fields")
    equal <- all(vapply(names(rhs), function(key) {
      a <- lhs[[key]]; b <- rhs[[key]]
      if (is.numeric(a) && is.numeric(b)) length(a) == length(b) && all(is.finite(a)) &&
        isTRUE(all.equal(as.double(a), as.double(b), tolerance = 1e-12)) else identical(a, b)
    }, logical(1)))
    if (!equal) fail("resolved prior records differ")
  }
  components <- c("fixed_prior_penalty", "residual_sd_prior_penalty",
    "random_effect_sd_prior_penalty", "correlation_prior_penalty")
  scalars <- c("data_nll", "data_logLik", components, "prior_penalty",
    "penalized_objective", "objective", "logLik", "log_prior")
  if (any(!vapply(result[scalars], function(x) is.numeric(x) && length(x) == 1L && is.finite(x), logical(1))))
    fail("objective components")
  prior_sum <- sum(vapply(result[components], as.double, numeric(1)))
  close <- function(a, b) abs(a - b) <= 1e-8 * max(1, abs(a), abs(b))
  if (!close(result[["prior_penalty"]], prior_sum) ||
      !close(result[["penalized_objective"]], result[["data_nll"]] + prior_sum) ||
      !close(result[["data_logLik"]], -result[["data_nll"]]) ||
      !close(result[["logLik"]], -result[["data_nll"]]) ||
      !close(result[["log_prior"]], -prior_sum) ||
      !close(result[["objective"]], -result[["penalized_objective"]])) fail("objective decomposition")
  n <- length(result[["data_gradient"]])
  gradients <- c("data_gradient", "fixed_prior_gradient", "residual_sd_prior_gradient",
    "random_effect_sd_prior_gradient", "correlation_prior_gradient", "prior_gradient", "penalized_gradient")
  if (!n || any(!vapply(result[gradients], function(x) is.numeric(x) && length(x) == n && all(is.finite(x)), logical(1))))
    fail("gradient components")
  if (max(abs(result[["prior_gradient"]] - result[["fixed_prior_gradient"]] -
      result[["residual_sd_prior_gradient"]] - result[["random_effect_sd_prior_gradient"]] -
      result[["correlation_prior_gradient"]])) > 1e-8 ||
      max(abs(result[["penalized_gradient"]] - result[["data_gradient"]] - result[["prior_gradient"]])) > 1e-6)
    fail("gradient decomposition")
  if (!identical(result[["penalised"]], TRUE) || !identical(result[["se_type"]], "penalised") ||
      !(is.logical(result[["pd_hessian_unpenalised"]]) && length(result[["pd_hessian_unpenalised"]]) == 1L) ||
      !is.list(result[["prior_held_params"]])) fail("prior convergence metadata")
  invisible(TRUE)
}

# Build the v4 semantic handshake for one normalized LKJ correlation prior,
# optionally combined with supported fixed coefficient rows on ordinary Gaussian q2
# random-slope block. Julia derives its packed coordinate; R transmits only the
# target identity, support guard, and normalized natural-correlation density.
drm_julia_prior_v4_options <- function(priors, resolved) {
  fail <- function(message) stop(message, call. = FALSE)
  if (!is.list(priors) || !length(priors) || !is.data.frame(resolved) ||
      !nrow(resolved) || !"class" %in% names(resolved)) {
    fail("Invalid v4 prior preview")
  }
  correlation <- which(vapply(priors, inherits, logical(1), "drm_correlation_prior"))
  if (length(correlation) != 1L) {
    fail("Julia prior-table v4 requires exactly one correlation prior")
  }
  if (any(vapply(priors, inherits, logical(1), "drm_sd_prior")) ||
      any(!resolved$class %in% c("fixed", "correlation"))) {
    fail("Julia prior-table v4 does not support mixed SD and correlation priors")
  }
  if (any(!vapply(priors, function(p) {
    inherits(p, "drm_correlation_prior") || inherits(p, "drm_fixed_prior")
  }, logical(1)))) {
    fail("Julia prior-table v4 supports one LKJ correlation prior and fixed Normal/ridge rows only")
  }
  p <- priors[[correlation]]
  eta <- as.double(p$eta)
  if (length(eta) != 1L || !is.finite(eta) || eta <= 1) {
    fail("Julia prior-table v4 requires finite LKJ eta > 1")
  }
  if (identical(p$dpar, "rho12")) {
    if (length(priors) != 1L) {
      fail("rho12 correlation priors cannot be mixed with fixed-effect priors in v4")
    }
    guard <- 0.999999
    kind <- "lkj_residual_correlation"
    target <- list(dpar = "rho12", coef = "(Intercept)")
    block <- "bivariate_residual"
    target_class <- "residual_correlation"
    match <- which(resolved$class == "correlation" &
      resolved$dpar == "rho12" & resolved$block == block &
      resolved$coefficient == "(Intercept)")
  } else if (identical(p$dpar, "mu")) {
    guard <- 0.99999999
    kind <- "lkj_random_effect_correlation"
    target <- list(dpar = "mu", group = p$group,
      from_coef = p$from_coef, to_coef = p$to_coef)
    block <- "gaussian_q2"
    target_class <- "random_effect_correlation"
    match <- which(resolved$class == "correlation" &
      resolved$dpar == "mu" & resolved$group == p$group &
      resolved$from_coef == p$from_coef & resolved$to_coef == p$to_coef)
  } else {
    fail("Julia prior-table v4 supports rho12 or ordinary Gaussian q2 correlation targets")
  }
  if (length(match) != 1L) {
    fail("Correlation prior target is missing, ambiguous, or does not match its resolved preview")
  }
  if (sum(resolved$class == "correlation") != 1L) {
    fail("Julia prior-table v4 requires exactly one resolved correlation target")
  }
  used <- logical(nrow(resolved))
  used[match] <- TRUE
  log_normalizer <- lbeta(0.5, eta) + log(pbeta(guard^2, 0.5, eta))
  if (!is.finite(log_normalizer)) fail("Could not compute v4 correlation-prior normalizer")
  specs <- records <- list()
  for (i in seq_along(priors)) {
    current <- priors[[i]]
    if (i == correlation) {
      spec <- c(list(kind = kind), target,
        list(eta = eta, measure = "natural_correlation"))
      record <- c(list(spec_index = as.integer(i), kind = kind,
        class = target_class), target,
        list(block = block, scale = "natural_correlation", eta = eta,
          support_guard = guard, log_normalizer = log_normalizer))
      specs[[length(specs) + 1L]] <- spec
      records[[length(records) + 1L]] <- record
    } else {
      fixed_rows <- resolved[!used & resolved$class == "fixed", , drop = FALSE]
      fixed_mask <- fixed_rows$dpar == current$dpar
      if (identical(current$coef, "all")) {
        fixed_mask <- fixed_mask & !is.na(fixed_rows$reason) &
          startsWith(fixed_rows$reason, paste0("all; intercept ", current$intercept))
      } else {
        fixed_mask <- fixed_mask & fixed_rows$coefficient == current$coef
      }
      fixed_rows <- fixed_rows[fixed_mask, , drop = FALSE]
      if (identical(current$kind, "student_t")) {
        fixed_spec <- list(kind = "fixed_student_t", dpar = current$dpar,
          coef = current$coef, location = as.double(current$mean),
          scale = as.double(current$sd), df = as.double(current$df))
        if (identical(current$coef, "all")) fixed_spec$intercept <- current$intercept
        fixed_records <- lapply(fixed_rows$coefficient, function(coef) {
          list(spec_index = as.integer(i), kind = "fixed_student_t", class = "fixed",
            dpar = current$dpar, coef = as.character(coef),
            location = as.double(current$mean), scale = as.double(current$sd),
            df = as.double(current$df))
        })
      } else {
        fixed_opts <- drm_julia_prior_v2_options(list(current), fixed_rows)
        fixed_spec <- fixed_opts$priors_v2[[1L]]
        fixed_records <- fixed_opts$prior_expected_v2
      }
      for (j in seq_along(fixed_records)) {
        fixed_records[[j]]$spec_index <- as.integer(i)
        target <- which(!used & resolved$class == "fixed" &
          resolved$dpar == fixed_records[[j]]$dpar &
          resolved$coefficient == fixed_records[[j]]$coef)
        if (length(target) != 1L) {
          fail("Fixed prior preview target is missing, duplicated, or ambiguous")
        }
        used[target] <- TRUE
      }
      specs[[length(specs) + 1L]] <- fixed_spec
      records <- c(records, fixed_records)
    }
  }
  if (sum(vapply(records, function(r) identical(r$class, "random_effect_correlation") ||
      identical(r$class, "residual_correlation"), logical(1))) != 1L) {
    fail("v4 prior table did not resolve to exactly one correlation target")
  }
  if (!all(used)) fail("Unmatched v4 prior preview target")
  list(prior_contract = "parameter_priors_v4", priors_v4 = specs,
    prior_expected_v4 = records)
}

# Verify Julia's semantic v4 echo and additive objective decomposition. An
# implementation-specific packed coordinate may be returned, but R neither
# predicts nor requires its value.
drm_julia_validate_fixed_priors_v2_result <- function(result, expected) {
  fail <- function(message) {
    stop(paste("Invalid Julia fixed-effect-priors v2 result:", message), call. = FALSE)
  }
  required <- c("fixed_prior_contract", "resolved_priors", "fixed_prior_penalty",
    "penalized_objective", "loglik", "coef", "coef_names", "estim_method",
    "likelihood_gradient", "prior_gradient", "penalized_gradient")
  if (!is.list(result) || !all(required %in% names(result)) ||
      any(vapply(result[required], is.null, logical(1)))) fail("missing result fields")
  if (!identical(result[["fixed_prior_contract"]], "fixed_effect_priors_v2") ||
      !identical(toupper(as.character(result[["estim_method"]])), "MAP")) {
    fail("contract or estimator")
  }
  actual <- result[["resolved_priors"]]
  if (!is.data.frame(expected) || !nrow(expected) || !is.list(actual) ||
      length(actual) != nrow(expected)) fail("resolved prior record count")
  for (i in seq_len(nrow(expected))) {
    row <- expected[i, , drop = FALSE]
    record <- actual[[i]]
    kind <- as.character(row$kind[[1L]])
    fields <- switch(kind,
      normal = c("dpar", "coef", "index", "matrix_column", "mean", "sd", "precision", "kind", "reason"),
      student_t = c("dpar", "coef", "index", "matrix_column", "location", "scale", "df", "kind", "reason"),
      ridge = c("dpar", "coef", "index", "matrix_column", "mean", "sd", "precision", "kind", "reason"),
      fail("unsupported returned prior kind"))
    if (!is.list(record) || is.null(names(record)) || anyDuplicated(names(record)) ||
        length(record) != length(fields) || !setequal(names(record), fields)) {
      fail("invalid prior record")
    }
    if (!identical(as.character(record$dpar), as.character(row$dpar[[1L]])) ||
        !identical(as.character(record$coef), as.character(row$coefficient[[1L]])) ||
        !identical(as.character(record$kind), kind) ||
        !identical(as.integer(record$matrix_column), as.integer(row$matrix_column[[1L]]))) {
      fail("prior target")
    }
    if (length(record$index) != 1L || !is.numeric(record$index) ||
        !is.finite(record$index) || record$index < 1 || record$index != floor(record$index)) {
      fail("prior index")
    }
    numerical <- switch(kind,
      normal = c(mean = row$mean[[1L]], sd = row$sd[[1L]], precision = row$precision[[1L]]),
      student_t = c(location = row$mean[[1L]], scale = row$sd[[1L]], df = row$df[[1L]]),
      ridge = c(mean = row$mean[[1L]], sd = row$sd[[1L]], precision = row$precision[[1L]])
    )
    for (key in names(numerical)) {
      value <- record[[key]]
      same_infinity <- is.numeric(value) && length(value) == 1L &&
        identical(as.double(value), as.double(numerical[[key]]))
      same_finite <- is.numeric(value) && length(value) == 1L && is.finite(value) &&
        is.finite(numerical[[key]]) &&
        abs(value - numerical[[key]]) <= 1e-12 * max(1, abs(value), abs(numerical[[key]]))
      if (!same_infinity && !same_finite) fail("prior record parameters")
    }
  }
  coefficients <- result[["coef"]]
  if ((!is.numeric(coefficients) && !is.list(coefficients)) ||
      is.null(names(coefficients)) || anyDuplicated(names(coefficients))) {
    fail("coefficient values")
  }
  coef_names <- result[["coef_names"]]
  if (!is.character(coef_names) || anyNA(coef_names) || anyDuplicated(coef_names)) {
    fail("coefficient names")
  }
  penalty <- 0
  for (i in seq_len(nrow(expected))) {
    row <- expected[i, , drop = FALSE]
    key <- paste0(row$dpar[[1L]], "_", row$coefficient[[1L]])
    index <- match(key, coef_names)
    if (length(index) != 1L || is.na(index) ||
        as.integer(actual[[i]]$index) != as.integer(index)) fail("prior index identity")
    beta <- coefficients[[key]]
    if (is.null(beta) || length(beta) != 1L || !is.finite(beta)) fail("coefficient target")
    kind <- as.character(row$kind[[1L]])
    contribution <- switch(kind,
      normal = -stats::dnorm(beta, mean = row$mean[[1L]], sd = row$sd[[1L]], log = TRUE),
      student_t = log(row$sd[[1L]]) - stats::dt(
        (beta - row$mean[[1L]]) / row$sd[[1L]], df = row$df[[1L]], log = TRUE
      ),
      ridge = 0.5 * row$precision[[1L]] * beta^2,
      fail("unsupported returned prior kind"))
    if (!is.finite(contribution)) fail("prior penalty")
    penalty <- penalty + contribution
  }
  close <- function(a, b) is.numeric(a) && length(a) == 1L && is.finite(a) &&
    abs(a - b) <= 1e-9 * max(1, abs(a), abs(b))
  if (!close(result[["fixed_prior_penalty"]], penalty)) fail("fixed prior penalty")
  if (!is.numeric(result[["penalized_objective"]]) || length(result[["penalized_objective"]]) != 1L ||
      !is.finite(result[["penalized_objective"]]) || !is.numeric(result[["loglik"]]) ||
      length(result[["loglik"]]) != 1L || !is.finite(result[["loglik"]]) ||
      !close(result[["penalized_objective"]], -result[["loglik"]] + penalty)) {
    fail("objective decomposition")
  }
  gradients <- result[c("likelihood_gradient", "prior_gradient", "penalized_gradient")]
  if (any(!vapply(gradients, is.numeric, logical(1))) ||
      length(unique(vapply(gradients, length, integer(1)))) != 1L ||
      any(!vapply(gradients, function(x) all(is.finite(x)), logical(1)))) {
    fail("gradient components")
  }
  expected_gradient <- result[["likelihood_gradient"]] + result[["prior_gradient"]]
  if (any(abs(result[["penalized_gradient"]] - expected_gradient) >
      1e-8 * pmax(1, abs(result[["penalized_gradient"]]), abs(expected_gradient)))) {
    fail("gradient decomposition")
  }
  invisible(TRUE)
}

drm_julia_validate_prior_v4_result <- function(result, expected) {
  fail <- function(message) stop(paste("Invalid Julia v4 prior result:", message), call. = FALSE)
  required <- c("prior_contract", "resolved_priors_v4", "working_coordinates",
    "working_values", "data_nll", "data_logLik", "fixed_prior_penalty", "correlation_prior_penalty",
    "penalized_objective", "data_gradient", "fixed_prior_gradient",
    "correlation_prior_gradient", "penalized_gradient", "logLik", "log_prior",
    "penalised", "objective", "pd_hessian_unpenalised", "prior_held_params",
    "se_type", "estim_method", "infocrit_basis")
  if (!is.list(result) || !all(required %in% names(result)) ||
      any(vapply(result[required], is.null, logical(1)))) fail("missing result fields")
  if (!identical(result[["prior_contract"]], "parameter_priors_v4") ||
      !identical(result[["estim_method"]], "MAP") ||
      !identical(result[["infocrit_basis"]], "unavailable")) fail("contract or estimator")
  actual <- result[["resolved_priors_v4"]]
  if (!is.list(expected) || !is.list(actual) || length(expected) != length(actual)) {
    fail("resolved prior record count")
  }
  semantic_keys <- lapply(expected, names)
  normalize <- function(record, keys) {
    if (!is.list(record) || is.null(names(record)) || anyDuplicated(names(record))) {
      fail("invalid resolved prior record")
    }
    extras <- switch(record$kind,
      lkj_residual_correlation = c("guard", "index"),
      lkj_random_effect_correlation = c("guard", "index"),
      fixed_normal = c("index", "matrix_column"),
      fixed_student_t = c("index", "matrix_column"),
      fixed_ridge = c("index", "matrix_column"),
      fail("unsupported returned prior kind"))
    if (!all(keys %in% names(record)) ||
        !setequal(names(record), c(keys, intersect(extras, names(record))))) {
      fail("invalid resolved prior record")
    }
    record[keys]
  }
  for (i in seq_along(expected)) {
    lhs <- normalize(actual[[i]], semantic_keys[[i]])
    rhs <- expected[[i]][semantic_keys[[i]]]
    equal <- all(vapply(semantic_keys[[i]], function(key) {
      a <- lhs[[key]]; b <- rhs[[key]]
      if (is.numeric(a) && is.numeric(b)) {
        length(a) == length(b) && all(is.finite(a)) &&
          isTRUE(all.equal(as.double(a), as.double(b), tolerance = 1e-12))
      } else identical(a, b)
    }, logical(1)))
    if (!equal) fail("resolved prior records differ")
  }
  scalar <- c("data_nll", "fixed_prior_penalty", "correlation_prior_penalty",
    "data_logLik", "penalized_objective", "logLik", "log_prior", "objective")
  if (any(!vapply(result[scalar], function(x) is.numeric(x) && length(x) == 1L && is.finite(x), logical(1)))) {
    fail("objective components")
  }
  expected_nll <- result[["data_nll"]] + result[["fixed_prior_penalty"]] +
    result[["correlation_prior_penalty"]]
  if (abs(result[["penalized_objective"]] - expected_nll) > 1e-8 * max(1, abs(expected_nll)) ||
      abs(result[["data_logLik"]] + result[["data_nll"]]) > 1e-8 * max(1, abs(result[["data_nll"]])) ||
      abs(result[["logLik"]] + result[["data_nll"]]) > 1e-8 * max(1, abs(result[["data_nll"]])) ||
      abs(result[["log_prior"]] + result[["fixed_prior_penalty"]] + result[["correlation_prior_penalty"]]) > 1e-8 * max(1, abs(result[["log_prior"]])) ||
      abs(result[["objective"]] + result[["penalized_objective"]]) > 1e-8 * max(1, abs(result[["objective"]]))) {
    fail("objective decomposition")
  }
  pd_ok <- is.logical(result[["pd_hessian_unpenalised"]]) &&
    length(result[["pd_hessian_unpenalised"]]) == 1L
  if (!identical(result[["penalised"]], TRUE) || !identical(result[["se_type"]], "penalised") ||
      !pd_ok ||
      !is.list(result[["prior_held_params"]]) || any(vapply(result[["prior_held_params"]], function(x) {
        !is.list(x) || !setequal(names(x), c("name", "kind"))
      }, logical(1)))) fail("prior-aware convergence fields")
  gradients <- c("data_gradient", "fixed_prior_gradient", "correlation_prior_gradient", "penalized_gradient")
  if (any(!vapply(result[gradients], is.numeric, logical(1))) ||
      length(unique(vapply(result[gradients], length, integer(1)))) != 1L ||
      length(result[["working_coordinates"]]) != length(result[["working_values"]]) ||
      length(result[["data_gradient"]]) != length(result[["working_coordinates"]])) fail("gradient components")
  expected_gradient <- result[["data_gradient"]] + result[["fixed_prior_gradient"]] +
    result[["correlation_prior_gradient"]]
  if (max(abs(result[["penalized_gradient"]] - expected_gradient)) > 1e-6) fail("gradient decomposition")
  invisible(TRUE)
}

## The conditional payload is admitted only for Gaussian mean components whose
## design and fitted modes can be checked against the training rows.  This is a
## deliberately small ordinary-RE adapter: scalar intercept/slope components,
## one correlated intercept+slope component, or distinct-group scalar components.
drm_julia_conditional_gaussian_components_spec <- function(formula, family_type,
                                                           allow_same_group = FALSE) {
  if (!identical(family_type, "gaussian")) {
    return(NULL)
  }
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(NULL)
  }
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  mu_pos <- which(dpars == "mu")
  # A plain `sd(g) ~ x` entry scales the ordinary random effect of group g; it
  # is admitted here (and checked against a lone `(1 | g)` below) so the exported
  # conditional modes are used for fitted()/residuals()/predict() (#1757).
  sd_groups <- lapply(entries, drm_julia_plain_sd_group)
  is_sd <- !vapply(sd_groups, is.null, logical(1L))
  if (length(mu_pos) != 1L || any(!(dpars %in% c("mu", "sigma") | is_sd))) {
    return(NULL)
  }
  if (any(vapply(entries, function(entry) {
    length(entry$structured) > 0L ||
      formula_contains_call(entry$rhs, "offset") ||
      formula_contains_call(entry$rhs, "meta_V") ||
      formula_contains_call(entry$rhs, "meta_known_V")
  }, logical(1L)))) {
    return(NULL)
  }
  random <- lapply(entries, function(entry) {
    terms <- flatten_plus_terms(entry$rhs)
    terms[vapply(terms, is_random_bar_call, logical(1L))]
  })
  if (sum(lengths(random)) == 0L || any(lengths(random[-mu_pos]) > 0L)) {
    return(NULL)
  }
  components <- lapply(random[[mu_pos]], function(bar) {
    bar <- strip_parens(bar)
    lhs <- strip_parens(bar[[2L]])
    group <- strip_parens(bar[[3L]])
    if (!is.name(group)) {
      return(NULL)
    }
    terms <- flatten_plus_terms(lhs)
    numbers <- vapply(terms, function(term) is.numeric(term) && length(term) == 1L, logical(1L))
    names <- vapply(terms, is.name, logical(1L))
    if (length(terms) == 1L && isTRUE(numbers[[1L]]) && identical(terms[[1L]], 1)) {
      return(list(kind = "scalar", group = as.character(group), loading_source = "(Intercept)"))
    }
    if (length(terms) == 2L && sum(numbers) == 1L && sum(names) == 1L) {
      constant <- terms[[which(numbers)]]
      variable <- as.character(terms[[which(names)]])
      if (identical(constant, 0)) {
        return(list(kind = "scalar", group = as.character(group), loading_source = variable))
      }
      if (identical(constant, 1)) {
        return(list(kind = "correlated", group = as.character(group), loading_source = variable))
      }
    }
    NULL
  })
  if (any(vapply(components, is.null, logical(1L)))) {
    return(NULL)
  }
  groups <- vapply(components, `[[`, character(1L), "group")
  kinds <- vapply(components, `[[`, character(1L), "kind")
  if ((!allow_same_group && anyDuplicated(groups)) || sum(kinds == "correlated") > 1L ||
      (any(kinds == "correlated") && length(components) != 1L)) {
    return(NULL)
  }
  # DRM.jl keeps conditional modes for the single `(1 | g)` route only; its
  # multi-component `sd()` route has none, so asking for them would stop a fit
  # that otherwise runs.
  if (any(is_sd) && (length(components) != 1L ||
      !identical(components[[1L]]$loading_source, "(Intercept)") ||
      !all(unlist(sd_groups[is_sd]) %in% groups))) {
    return(NULL)
  }
  list(dpar = "mu", components = unname(components))
}

## Group name of a plain `sd(g) ~ x` random-effect scale entry (no `level`,
## `dpar`, `coef` or `block` selectors), or NULL for any other entry.
drm_julia_plain_sd_group <- function(entry) {
  lhs <- entry$lhs
  if (is.null(lhs) || !is_random_scale_lhs(lhs)) {
    return(NULL)
  }
  parsed <- parse_sd_lhs(lhs)
  if (!identical(parsed$fun, "sd") || isTRUE(parsed$explicit) ||
      !is.na(parsed$level)) {
    return(NULL)
  }
  parsed$group
}

# Validate only the source columns that this adapter will serialize. This runs
# before Julia setup, so an unsupported slope payload cannot fit and then fail
# while the bridge tries to recover conditional modes.
drm_julia_validate_conditional_gaussian_components_data <- function(spec, data) {
  if (!is.data.frame(data)) {
    cli::cli_abort("The Julia conditional Gaussian adapter requires a data frame.")
  }
  for (component in spec$components) {
    group <- component$group
    if (!group %in% names(data) || anyNA(data[[group]])) {
      cli::cli_abort("The Julia conditional Gaussian adapter requires a present, non-missing grouping column for every admitted component.")
    }
    source <- component$loading_source
    if (!identical(source, "(Intercept)")) {
      if (!source %in% names(data) || !is.numeric(data[[source]]) ||
          anyNA(data[[source]]) || any(!is.finite(data[[source]]))) {
        cli::cli_abort("The Julia conditional Gaussian adapter requires a finite numeric random-slope loading before Julia is called.")
      }
    }
  }
  invisible(TRUE)
}

## Compatibility shim for the v1 `(1 | g)` payload and its established pure
## tests. New bridge calls use the versioned components specification above.
drm_julia_conditional_gaussian_ri_spec <- function(formula, family_type) {
  spec <- drm_julia_conditional_gaussian_components_spec(formula, family_type)
  if (is.null(spec) || length(spec$components) != 1L ||
      !identical(spec$components[[1L]]$kind, "scalar") ||
      !identical(spec$components[[1L]]$loading_source, "(Intercept)")) {
    return(NULL)
  }
  list(group = spec$components[[1L]]$group, dpar = spec$dpar)
}

# `identical()` is type-strict, so a setting equal to its default but stored as
# an integer (`3L` for `3`) or as an empty list (`start = list()` for `NULL`)
# would read as "changed" (drmTMB#1471). Normalise both before comparing.
drm_julia_same_setting <- function(a, b) {
  norm <- function(x) {
    if (is.list(x) && length(x) == 0L) return(NULL)
    if (is.integer(x)) storage.mode(x) <- "double"
    x
  }
  identical(norm(a), norm(b))
}

# All-or-nothing control gate, still used by the cross-family and general-
# covariance structured bridges, whose option payloads have no optimizer
# passthrough yet. The main univariate / bivariate bridge uses
# `drm_julia_translate_control()` instead.
drm_julia_default_control <- function(control) {
  if (inherits(control, "drm_control")) {
    return(length(drm_julia_nondefault_control_fields(control)) == 0L)
  }
  is.null(control) || (is.list(control) && length(control) == 0L)
}

# Which `drm_control()` settings did the caller actually change? Derived from
# `drm_control()` itself -- never a hand-written list -- so a field added to the
# constructor is reported without an edit here. `optimizer` sub-settings are
# reported as `optimizer$<name>` because that is how a user wrote them.
#
# The all-or-nothing routes below (structured, bivariate q2 structured,
# cross-family, and the joint missing-predictor adapter) accept only a default
# `control`. They were already fail-CLOSED -- nothing was silently dropped --
# but their refusal named no field, so a caller who set several settings had to
# bisect to learn which one the route would not take. This names them.
drm_julia_nondefault_control_fields <- function(control) {
  if (!inherits(control, "drm_control")) {
    if (is.null(control) || !is.list(control) || length(control) == 0L) {
      return(character())
    }
    # A bare list is optimizer-only, the same reading `drm_parse_control()` uses.
    control <- drm_control(optimizer = control)
  }
  default <- drm_control()
  changed <- character()
  for (field in setdiff(names(default), "optimizer")) {
    if (!drm_julia_same_setting(control[[field]], default[[field]])) {
      changed <- c(changed, field)
    }
  }
  # A field `drm_control()` does not have can only come from editing the object.
  changed <- c(changed, setdiff(names(control), names(default)))
  optimizer <- control$optimizer
  if (!is.null(optimizer) &&
      (!is.list(optimizer) || length(names(optimizer)) != length(optimizer))) {
    changed <- c(changed, "optimizer")
  }
  if (!is.list(optimizer)) {
    optimizer <- list()
  }
  default_optimizer <- default$optimizer
  if (!is.list(default_optimizer)) {
    default_optimizer <- list()
  }
  for (name in names(optimizer)) {
    if (!name %in% names(default_optimizer) ||
        !drm_julia_same_setting(optimizer[[name]], default_optimizer[[name]])) {
      changed <- c(changed, paste0("optimizer$", name))
    }
  }
  changed
}

# Shared refusal for the all-or-nothing routes, so every one of them names the
# offending settings in the same words.
drm_julia_abort_nondefault_control <- function(route, advice, control) {
  changed <- drm_julia_nondefault_control_fields(control)
  bullets <- c(
    "{.code engine = \"julia\"} {route} currently accept only default {.arg control}."
  )
  if (length(changed) > 0L) {
    bullets <- c(
      bullets,
      "x" = "Non-default {.arg control} setting{?s}: {.val {changed}}."
    )
  }
  bullets <- c(bullets, "i" = advice)
  cli::cli_abort(bullets)
}

# Optimizer-solver names DRM.jl's `drm()` accepts on the bridge path. The Julia
# bridge turns `options$algorithm` into a `Symbol` and `drm()` validates it
# (src/gaussian_core.jl). Keeping the list here lets the R side reject an
# unknown solver with a clear message before crossing the bridge.
drm_julia_supported_algorithms <- function() {
  c("auto", "gls", "lbfgs", "em", "sparse", "sparse_lbfgs")
}

# Every `drm_control()` field that does NOT cross to DRM.jl, derived from
# `drm_control()` itself so the set can never fall behind the constructor.
# `optimizer` is excluded because its named entries are classified one by one
# by `drm_julia_translate_control()`.
drm_julia_unsupported_control_fields <- function() {
  setdiff(names(drm_control()), "optimizer")
}

# THE ENGINE-CONTROL CONTRACT for `engine = "julia"` (drmTMB#1108). The two
# control surfaces are NOT reconcilable and are not being reconciled: TMB's
# `drm_control()` describes an nlminb/TMB program (iteration budgets, storage
# of the TMB object, delta-method SE shaping, log-sigma clamps, Newton polish,
# multi-start, an optim fallback), and DRM.jl's `drm()` is a different program
# that has none of those. The contract is therefore a WHITELIST of what
# crosses, plus a promise that everything else refuses.
#
# WHAT CROSSES, and nothing else:
#   * `optimizer$g_tol`     -> DRM.jl `drm(...; g_tol =)`   (gradient tolerance)
#   * `optimizer$algorithm` -> DRM.jl `drm(...; algorithm =)` (solver symbol)
#   * `optimizer$q4_vcov`   -> DRM.jl `drm(...; q4_vcov =)`, bivariate q4 only
# On the bivariate q = 4 phylogenetic route `g_tol` is RENAMED to DRM.jl's
# `q4_g_tol` (the outer-gradient tolerance of that route's own optimiser) and
# `algorithm` is refused, both in `drm_julia_bridge_options()`.
#
# WHAT REFUSES: every other field of `drm_control()`. The field list is DERIVED
# from `drm_control()` itself (`drm_julia_unsupported_control_fields()`), not
# hand-written, so a field added to `drm_control()` tomorrow refuses tomorrow
# without an edit here. That derivation is the fix for a measured fail-OPEN
# defect: the hand-written list this replaced named 9 of the then-16
# non-optimizer fields, so `se_report_covariance`, `se_skip_delta_method`,
# `se_group_sd`, `logsigma_clamp`, `logsigma_clamp_margin`, `newton_polish`
# and `fallback_optimizer` were SILENTLY DROPPED -- the user got neither the
# setting nor an error. Measured live at DRM.jl pin 430ef64cc (2026-09-05),
# `drmTMB(bf(y ~ x, sigma ~ x), data, engine = "julia", control = ...)`:
# each of those seven returned a fit byte-identical to the default one
# (logLik -199.0299845089, same four coefficients), while `g_tol = 1` moved it
# to -199.0364652191. The same fail-closed shape is what DRM.jl's own
# `_bridge_fit` does with `_BRIDGE_KNOWN_OPTION_KEYS` (`setdiff`, then throw).
#
# Unknown names INSIDE `optimizer` (`iter.max`, `eval.max`, `rel.tol`, ...)
# refuse too: DRM.jl's `drm()` exposes no iteration-cap kwarg on the bridge
# path, so honouring one would mislead.
#
# Returns a (possibly empty) named list with `g_tol`, `algorithm`, `q4_vcov`.
drm_julia_translate_control <- function(control) {
  if (is.null(control)) {
    return(list())
  }
  if (!inherits(control, "drm_control")) {
    if (!is.list(control)) {
      cli::cli_abort(
        "{.code engine = \"julia\"} expects {.arg control} to be a list or a {.cls drm_control} object."
      )
    }
    if (length(control) == 0L) {
      return(list())
    }
    # Bare optimizer list (e.g. `control = list(g_tol = 1e-6)`); reuse the
    # drm_control() constructor so the same optimizer-list parsing applies.
    control <- drm_control(optimizer = control)
  }

  default <- drm_control()
  unsupported <- character()
  for (field in drm_julia_unsupported_control_fields()) {
    if (!drm_julia_same_setting(control[[field]], default[[field]])) {
      unsupported <- c(unsupported, field)
    }
  }

  optimizer <- control$optimizer
  if (is.null(optimizer)) {
    optimizer <- list()
  }
  overrides <- list()
  for (name in names(optimizer)) {
    value <- optimizer[[name]]
    if (identical(name, "g_tol")) {
      overrides$g_tol <- drm_julia_validate_g_tol(value)
    } else if (identical(name, "algorithm")) {
      overrides$algorithm <- drm_julia_validate_algorithm(value)
    } else if (identical(name, "q4_vcov")) {
      # D-213 #2: the ONLY route that reads this key is the bivariate q = 4
      # phylogenetic branch of `drm_julia_bridge_options()`, where it is
      # OPT-IN (owner steer, 2026-09-03: DRM.jl's own default is `false`, and
      # drmTMB no longer overrides it -- REML-fit SEs answer a different
      # question than TMB's, and the cost grows with fit size; see that
      # branch's comment). A non-q4 route simply carries an unused `q4_vcov`
      # entry in `control_overrides` -- harmless, since
      # `drm_julia_merge_options()` only ever reaches DRM.jl via the q4
      # branch's own `q4_finish()`.
      if (!isTRUE(value) && !isFALSE(value)) {
        cli::cli_abort(
          "{.code engine = \"julia\"} requires {.code optimizer$q4_vcov} to be {.code TRUE} or {.code FALSE}."
        )
      }
      overrides$q4_vcov <- value
    } else {
      unsupported <- c(unsupported, name)
    }
  }

  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support {.arg control} setting{?s} {.val {unsupported}}.",
      i = "Tune the Julia optimizer with {.code drm_control(optimizer = list(g_tol = ..., algorithm = ...))}; supported solvers are {.val {drm_julia_supported_algorithms()}}. The bivariate q = 4 phylogenetic route also accepts {.code q4_vcov = TRUE/FALSE}.",
      i = "Every other {.fn drm_control} setting is TMB-only: it describes an nlminb/TMB program that {.pkg DRM.jl} does not run, so it is refused here rather than silently dropped. Use the native {.code engine = \"tmb\"} path for it."
    ))
  }
  overrides
}

drm_julia_validate_g_tol <- function(value) {
  if (
    !is.numeric(value) ||
      length(value) != 1L ||
      !is.finite(value) ||
      value <= 0
  ) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires {.code optimizer$g_tol} to be a single positive number."
    )
  }
  as.numeric(value)
}

drm_julia_validate_algorithm <- function(value) {
  supported <- drm_julia_supported_algorithms()
  if (
    !is.character(value) ||
      length(value) != 1L ||
      is.na(value) ||
      !(value %in% supported)
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} {.code optimizer$algorithm} must be one of {.val {supported}}.",
      x = "Got {.val {value}}."
    ))
  }
  value
}

# The Julia bridge requires observed predictors. All families allow complete
# pairs through the drop policy. Gaussian routes and the unweighted fixed-effect
# bivariate Lognormal and Student-t routes also allow measured partial responses.
drm_julia_missing_supported <- function(missing_control, family_type) {
  identical(missing_control$predictor, "fail") &&
    (identical(missing_control$response, "drop") ||
      (identical(missing_control$response, "include") &&
        # response="include" works for univariate Gaussian AND the bivariate q=4
        # phylo engine (per-cell observed mask threaded through the exact gradient).
        family_type %in% c("gaussian", "biv_gaussian", "biv_lognormal", "biv_student")))
}

# Bridge-local family classifier. drmTMB's native `drm_family_type()` is the
# source of truth for every family the TMB engine fits, but it has no branch for
# a plain base-R `binomial()` (native binomial support is via `beta_binomial()`).
# DRM.jl fits the logit Binomial route, plus probit/cloglog for the exact
# ordinary intercept, independent numeric-slope, or matched intercept-plus-
# slope SD routes. The same three links admit the phylogenetic intercept and
# slope-only SD routes gated below. Link-specific tags keep these models
# distinct at the Julia boundary.
#
# DO NOT go back to relying on `drm_family_type()` to reject a non-logit
# binomial. It used to do so, and this function leaned on that: the previous
# comment here read "other links fall through to `drm_family_type()`, which
# rejects them with the standard message". That held only while drmTMB was
# logit-only, which made a NATIVE-engine admissibility check double as this
# bridge's safety net by accident.
#
# Non-logit fixed-effect routes stay refused. Structured admission is limited
# to the exact Binomial SD routes supported by DRM.jl.
drm_julia_bridge_family_type <- function(family) {
  if (inherits(family, "family") && identical(family$family, "binomial")) {
    if (family$link %in% c("logit", "probit", "cloglog")) {
      return("binomial")
    }
    cli::cli_abort(c(
      "The {.pkg DRM.jl} bridge does not support binomial link {.val {family$link}}.",
      "x" = "Received binomial link {.val {family$link}}.",
      "i" = "Use {.code logit}, {.code probit}, or {.code cloglog} with {.code engine = \"tmb\"} or the admitted Julia route."
    ))
  }
  drm_family_type(family)
}

drm_julia_binomial_sd_link_route_admitted <- function(
  formula,
  data = NULL,
  link = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) < 1L ||
      length(mu_idx) != 1L || anyDuplicated(dpars) ||
      !setequal(dpars[!startsWith(dpars, "sd")], "mu")) {
    return(FALSE)
  }
  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  mu_structured <- entries[[mu_idx]]$structured
  sd_structured <- unlist(lapply(entries[sd_idx], `[[`, "structured"),
                          recursive = FALSE)
  if (length(sd_structured) > 0L) return(FALSE)
  phylo <- length(mu_structured) > 0L
  has_correlated_block <- FALSE
  if (phylo) {
    if ((!is.null(link) && !link %in% c("logit", "probit", "cloglog")) ||
        length(mu_structured) != 1L || length(sd_idx) != 1L ||
        !identical(mu_structured[[1L]]$type, "phylo") ||
        any(vapply(mu_terms, is_random_bar_call, logical(1L)))) {
      return(FALSE)
    }
    phylo_term <- mu_structured[[1L]]
    if (identical(phylo_term$coef_names, "(Intercept)")) {
      random <- list(list(type = "intercept", group = phylo_term$group))
    } else if (
      length(phylo_term$coef_names) == 1L &&
        length(phylo_term$variables) == 1L &&
        identical(phylo_term$coef_names, phylo_term$variables)
    ) {
      random <- list(list(
        type = "slope",
        variable = phylo_term$variables[[1L]],
        group = phylo_term$group
      ))
    } else {
      return(FALSE)
    }
  } else {
    if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                   logical(1L)))) {
      return(FALSE)
    }
    bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
    parsed_random <- lapply(bar_idx, function(i) {
      bar <- strip_parens(mu_terms[[i]])
      if (length(bar) != 3L || !is.symbol(bar[[3L]])) return(NULL)
      group <- as.character(bar[[3L]])
      parsed <- tryCatch(
        parse_random_mu_lhs(bar[[2L]], "mu", group),
        error = function(e) NULL
      )
      if (is.null(parsed) || !parsed$type %in% c(
        "intercept", "slope", "correlated_slope", "correlated_block"
      )) {
        return(NULL)
      }
      parsed$group <- group
      parsed
    })
    if (any(vapply(parsed_random, is.null, logical(1L)))) return(FALSE)
    has_correlated_q2 <- length(parsed_random) == 1L &&
      identical(parsed_random[[1L]]$type, "correlated_slope") &&
      is.null(parsed_random[[1L]]$covariance_label) &&
      length(parsed_random[[1L]]$coef_names) == 2L &&
      identical(parsed_random[[1L]]$coef_names[[1L]], "(Intercept)") &&
      length(parsed_random[[1L]]$variables) == 1L
    has_correlated_block <- length(parsed_random) == 1L &&
      identical(parsed_random[[1L]]$type, "correlated_block") &&
      is.null(parsed_random[[1L]]$covariance_label) &&
      length(parsed_random[[1L]]$coef_names) >= 3L &&
      identical(parsed_random[[1L]]$coef_names[[1L]], "(Intercept)") &&
      length(parsed_random[[1L]]$variables) ==
        length(parsed_random[[1L]]$coef_names) - 1L
    if (has_correlated_q2 || has_correlated_block) {
      q <- if (has_correlated_q2) 2L else
        length(parsed_random[[1L]]$coef_names)
      if (length(sd_idx) != q) return(FALSE)
      correlated <- parsed_random[[1L]]
      random <- c(
        list(list(type = "intercept", group = correlated$group)),
        lapply(correlated$variables, function(variable) {
          list(type = "slope", variable = variable, group = correlated$group)
        })
      )
    } else {
      if (length(parsed_random) != length(sd_idx) ||
          any(!vapply(parsed_random, function(term) {
            term$type %in% c("intercept", "slope")
          }, logical(1L)))) {
        return(FALSE)
      }
      random <- parsed_random
    }
  }
  if (any(vapply(random, is.null, logical(1L)))) {
    return(FALSE)
  }
  if ((length(random) %in% 2L:3L || has_correlated_block) &&
      (sum(vapply(random, function(term) identical(term$type, "intercept"),
                  logical(1L))) != 1L ||
        sum(vapply(random, function(term) identical(term$type, "slope"),
                   logical(1L))) != length(random) - 1L ||
        length(unique(vapply(random, `[[`, character(1L), "group"))) != 1L)) {
    return(FALSE)
  }

  targets <- lapply(sd_idx, function(i) {
    tryCatch(parse_sd_lhs(entries[[i]]$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L)))) return(FALSE)
  if (length(random) > 1L && any(vapply(targets, function(target) {
    is.na(target$target_coef)
  }, logical(1L)))) {
    return(FALSE)
  }

  matches <- lapply(random, function(term) {
    expected_coef <- if (identical(term$type, "intercept")) {
      "(Intercept)"
    } else {
      term$variable
    }
    which(vapply(targets, function(target) {
      identical(target$fun, if (phylo) "sd_phylo" else "sd") &&
        identical(target$group, term$group) &&
        (is.na(target$target_dpar) ||
          identical(target$target_dpar, "mu")) &&
        is.na(target$target_block) &&
        (if (phylo) identical(target$level, "phylogenetic") else
          is.na(target$level)) &&
        (is.na(target$target_coef) ||
          identical(target$target_coef, expected_coef))
    }, logical(1L)))
  })
  if (any(lengths(matches) != 1L)) return(FALSE)
  matched_idx <- vapply(matches, `[[`, integer(1L), 1L)
  if (length(unique(matched_idx)) != length(targets)) return(FALSE)

  for (term in random) {
    if (identical(term$type, "slope") && !is.null(data) &&
        (!is.data.frame(data) || !term$variable %in% names(data) ||
          !is.numeric(data[[term$variable]]))) {
      return(FALSE)
    }
  }
  !any(vapply(sd_idx, function(i) {
    any(vapply(flatten_plus_terms(entries[[i]]$rhs),
               is_random_bar_call, logical(1L)))
  }, logical(1L)))
}

drm_julia_binomial_phylo_ordinary_sd_route_admitted <- function(
  formula,
  link = NULL
) {
  if (!is.null(link) && !link %in% c("probit", "cloglog")) return(FALSE)
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  mu_idx <- which(dpars == "mu")
  sd_idx <- which(startsWith(dpars, "sd"))
  if (length(mu_idx) != 1L || length(sd_idx) != 2L ||
      anyDuplicated(dpars) ||
      !setequal(dpars[!startsWith(dpars, "sd")], "mu")) {
    return(FALSE)
  }
  structured_sd <- unlist(lapply(entries[sd_idx], `[[`, "structured"),
                          recursive = FALSE)
  if (length(structured_sd) > 0L) return(FALSE)

  mu <- entries[[mu_idx]]
  if (length(mu$structured) != 1L ||
      !identical(mu$structured[[1L]]$type, "phylo") ||
      !identical(mu$structured[[1L]]$coef_names, "(Intercept)")) {
    return(FALSE)
  }
  terms <- flatten_plus_terms(mu$rhs)
  bar_idx <- which(vapply(terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) return(FALSE)
  bar <- strip_parens(terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) return(FALSE)
  group <- as.character(bar[[3L]])
  ordinary <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(ordinary) || !identical(ordinary$type, "intercept")) {
    return(FALSE)
  }

  targets <- lapply(sd_idx, function(i) {
    tryCatch(parse_sd_lhs(entries[[i]]$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L)))) return(FALSE)
  phylo_group <- mu$structured[[1L]]$group
  target_is_plain <- function(target) {
    is.na(target$target_coef) && is.na(target$target_block) &&
      (is.na(target$target_dpar) || identical(target$target_dpar, "mu"))
  }
  ordinary_target <- which(vapply(targets, function(target) {
    identical(target$fun, "sd") && identical(target$group, group) &&
      is.na(target$level) && target_is_plain(target)
  }, logical(1L)))
  phylo_target <- which(vapply(targets, function(target) {
    identical(target$fun, "sd_phylo") &&
      identical(target$group, phylo_group) &&
      identical(target$level, "phylogenetic") && target_is_plain(target)
  }, logical(1L)))
  if (length(ordinary_target) != 1L || length(phylo_target) != 1L ||
      identical(ordinary_target, phylo_target)) {
    return(FALSE)
  }
  !any(vapply(sd_idx, function(i) {
    any(vapply(flatten_plus_terms(entries[[i]]$rhs),
               is_random_bar_call, logical(1L)))
  }, logical(1L)))
}

drm_julia_binomial_phylo_sd_slope_route_admitted <- function(
  formula,
  data = NULL,
  link = NULL
) {
  structured <- unlist(
    lapply(formula$entries, `[[`, "structured"),
    recursive = FALSE
  )
  phylo_slopes <- Filter(function(term) {
    identical(term$type, "phylo") && identical(term$dpar, "mu") &&
      length(term$coef_names) == 1L &&
      length(term$variables) == 1L &&
      identical(term$coef_names, term$variables)
  }, structured)
  length(phylo_slopes) == 1L &&
    drm_julia_binomial_sd_link_route_admitted(
      formula, data = data, link = link
    )
}

drm_julia_binomial_correlated_q3_sd_route <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  if (sum(startsWith(dpars, "sd")) != 3L) return(FALSE)
  mu_idx <- which(dpars == "mu")
  if (length(mu_idx) != 1L) return(FALSE)
  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) return(FALSE)
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) return(FALSE)
  parsed <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", as.character(bar[[3L]])),
    error = function(e) NULL
  )
  !is.null(parsed) && identical(parsed$type, "correlated_block") &&
    length(parsed$coef_names) == 3L
}

drm_julia_refuse_binomial_nonlogit_sd <- function(formula, family) {
  if (!inherits(family, "family") || !identical(family$family, "binomial")) {
    return(invisible(NULL))
  }
  if (identical(family$link, "logit")) return(invisible(NULL))
  if (!family$link %in% c("probit", "cloglog")) {
    return(invisible(NULL))
  }
  if (family$link %in% c("probit", "cloglog")) {
    ordinary_or_phylo <- drm_julia_binomial_sd_link_route_admitted(
      formula, link = family$link
    )
    phylo_ordinary <- drm_julia_binomial_phylo_ordinary_sd_route_admitted(
      formula, link = family$link
    )
    structured_route_admitted <- any(vapply(
      list(
        drm_julia_binomial_animal_sd_intercept_route_admitted,
        drm_julia_binomial_animal_iid_sd_route_admitted,
        drm_julia_binomial_animal_sd_slope_route_admitted,
        drm_julia_binomial_animal_q2_sd_route_admitted,
        drm_julia_binomial_relmat_sd_route_admitted,
        drm_julia_binomial_relmat_iid_sd_route_admitted,
        drm_julia_binomial_spatial_sd_route_admitted,
        drm_julia_binomial_phylo_interaction_sd_route_admitted
      ),
      function(admit) admit(formula),
      logical(1L)
    )) || phylo_ordinary
    if (structured_route_admitted) {
      structured_terms <- drm_julia_collect_structured_terms(formula)
      structured_slots_admitted <- all(vapply(
        structured_terms,
        function(term) {
          if (identical(term$type, "animal")) {
            if (term$structure %in% c("A", "pedigree")) return(TRUE)
            return(
              identical(term$structure, "Ainv") &&
                (drm_julia_binomial_animal_q2_sd_route_admitted(formula) ||
                 drm_julia_binomial_animal_sd_slope_route_admitted(formula) ||
                 (identical(term$coef_names, "(Intercept)") &&
                  drm_julia_binomial_animal_sd_intercept_route_admitted(formula)))
            )
          }
          if (identical(term$type, "spatial")) {
            return(identical(term$structure, "coords") &&
              drm_julia_binomial_spatial_sd_route_admitted(formula))
          }
          if (identical(term$type, "phylo")) {
            return(phylo_ordinary)
          }
          identical(term$type, "relmat") && identical(term$structure, "K")
        },
        logical(1L)
      ))
      structured_route_admitted <- structured_slots_admitted
    }
    if (ordinary_or_phylo || structured_route_admitted) {
      return(invisible(NULL))
    }
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} admits non-logit Binomial links for its documented ordinary, animal, animal-plus-IID, related-matrix, fixed-coordinate spatial, phylogenetic, and mixed phylogenetic-plus-IID SD routes.",
    "x" = "The requested formula does not match that route.",
    "i" = "Use {.code engine = \"tmb\"} for other probit or cloglog random-effect models."
  ))
}

# The NATIVE model_type for a bridge fit, which is not always the family tag.
#
# drmTMB has no `hurdle_nbinom2()` constructor. Its hurdle NB2 is spelled
# `family = truncated_nbinom2()` PLUS an `hu ~ ...` entry, and R/drmTMB.R sets
# `model_type = if (has_hu) "hurdle_nbinom2" else "truncated_nbinom2"` on the
# native fit. `family_type` is `truncated_nbinom2` for both, so storing it
# unchanged would label a bridge hurdle fit as the plain zero-truncated model.
# That is not cosmetic: `drm_dpar_link()` (R/methods.R) is keyed on model_type
# and the `truncated_nbinom2` row has no `hu` entry, so `predict(fit, dpar =
# "hu")` aborts on a bridge fit while it works natively -- and `summary()` would
# print "truncated negative binomial 2" for a model that is not one.
#
# Only the hurdle case differs today; every other family's model_type IS its
# family_type, so the fall-through returns `family_type` unchanged.
drm_julia_bridge_model_type <- function(family_type, formula) {
  if (
    identical(family_type, "truncated_nbinom2") &&
      drm_julia_formula_has_dpar(formula, "hu")
  ) {
    return("hurdle_nbinom2")
  }
  family_type
}

# TRUE when the parsed formula carries an entry for `dpar` (e.g. "hu", "zi").
# Reads `entry$dpar`, the same field `drm_julia_dpar_has_ordinary_bar()` reads.
drm_julia_formula_has_dpar <- function(formula, dpar) {
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(FALSE)
  }
  any(vapply(
    entries,
    function(entry) identical(entry$dpar, dpar),
    logical(1L)
  ))
}

# Families that route through the Julia engine ONLY with a phylo(1 | group)
# random intercept. DRM.jl's sparse all-node Laplace is the large-p
# phylogenetic speed edge for these; a plain GLM without a phylo term stays on
# the native TMB path. Each tag string must match a `_bridge_family` case in
# DRM.jl's src/bridge.jl AND a family whose `drm(...)` method accepts `tree =`.
#   poisson / nbinom2 -> count phylo Laplace (verified large-p lane)
#   gamma / beta      -> non-Gaussian location-scale phylo Laplace (sigma ~ 1)
#   binomial          -> mean-only phylo Laplace
# beta_binomial is deliberately excluded: DRM.jl's BetaBinomial `drm()` has no
# `tree` kwarg, so a beta-binomial phylo fit has no Julia route yet.
drm_julia_phylo_only_families <- function() {
  drm_julia_registry_families("phylo_only")
}

# Families that support the coupled location-scale phylo route (cluster 4):
# a phylo(1|g) on the mean AND sigma, routed as a 2x2 group-level covariance
# via DRM.jl's coupled `(1|tag|phylo(g))` syntax. NB2 and Gamma both support
# this; Beta uses logit-scale sigma, which also works with _fit_locscale.
# Gaussian routes the both-phylo SHAPE (phylo on mean AND sigma) to DRM.jl's
# Gaussian location-scale phylo Laplace engine (separate-block) -- the capability
# the native TMB engine lacks (Ayumi #2).
drm_julia_locscale_phylo_families <- function() {
  drm_julia_registry_families("locscale_phylo")
}

# Families that support the structured slope phylo route (cluster 3):
# phylo(1+x|g) on the mean, routed to DRM.jl's _fit_corr_locscale via the
# `_parse_structured_slope` path. NB2, Gamma, Beta, and Poisson support this.
drm_julia_slope_phylo_families <- function() {
  drm_julia_registry_families("slope_phylo")
}

# Map drmTMB family_type -> DRM.jl bridge family tag, gating which families the
# Julia engine may route. Workflow G fixed-effect cohort families (Gaussian,
# bivariate Gaussian, Student-t, lognormal, Poisson, NB2, Gamma, Beta, Binomial)
# route unconditionally once live coefficient-scale parity exists (#499). The
# phylo-only helpers above still document the large-p phylogenetic speed edge
# for those same tags when a phylo() term is present. Everything else stays
# native TMB until a separate bridge admission lands.
drm_julia_family_tag <- function(family_type, has_phylo = FALSE) {
  # The fixed-effect admission list now lives in R/julia-family-registry.R
  # (A0.5); adding a family is one registry row, not an edit here.
  wfg_fe <- drm_julia_registry_families("fe")
  if (family_type %in% wfg_fe) {
    return(family_type)
  }
  phylo_only <- drm_julia_phylo_only_families()
  if (isTRUE(has_phylo) && family_type %in% phylo_only) {
    return(family_type)
  }
  if (family_type %in% phylo_only) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} routes {.val {family_type}} models only with a {.fn phylo} random intercept.",
      i = "DRM.jl's sparse all-node engine is the large-p phylogenetic speed edge; use {.code engine = \"tmb\"} for non-phylogenetic {.val {family_type}} models."
    ))
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} currently supports Workflow G fixed-effect families (Gaussian, bivariate Gaussian, Student-t, lognormal, Poisson, NB2, Gamma, Beta, Binomial) and large-p phylogenetic Poisson, NB2, Gamma, Beta, or Binomial models.",
    i = "Use {.code engine = \"tmb\"} for other non-Gaussian drmTMB fits until the R bridge has coefficient-scale parity tests."
  ))
}

# TRUE when any formula entry carries a phylo() structured term.
drm_julia_has_phylo_term <- function(formula) {
  phylo_terms <- unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) identical(term$type, "phylo"),
        entry$structured
      )
    }),
    recursive = FALSE
  )
  length(phylo_terms) > 0L
}

# TRUE when any formula entry carries a phylo() term on the `sigma` axis. This
# marks the Gaussian sigma-phylo location-scale cells, with or without a
# matching mean-side phylo term, that DRM.jl now fits by restricted maximum
# likelihood (`drm(...; method = :REML)`) -- the sigma-phylo capability the
# native TMB engine lacks (Ayumi #2). Mean-only phylo Gaussian (sigma ~ 1) and
# the phylo-only families have no `sigma` phylo term, so REML stays gated for
# them.
drm_julia_has_sigma_phylo_term <- function(formula) {
  sigma_phylo_terms <- unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) {
          identical(term$type, "phylo") &&
            identical(term$dpar, "sigma")
        },
        entry$structured
      )
    }),
    recursive = FALSE
  )
  length(sigma_phylo_terms) > 0L
}

drm_julia_biv_phylo_dpars <- function(formula) {
  phylo_terms <- unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) identical(term$type, "phylo"),
        entry$structured
      )
    }),
    recursive = FALSE
  )
  if (length(phylo_terms) == 0L) {
    return(character())
  }
  vapply(phylo_terms, `[[`, character(1L), "dpar")
}

drm_julia_biv_phylo_dimension <- function(formula) {
  dpars <- drm_julia_biv_phylo_dpars(formula)
  if (setequal(dpars, c("mu1", "mu2"))) {
    return("q2")
  }
  if (setequal(dpars, c("mu1", "mu2", "sigma1", "sigma2"))) {
    return("q4")
  }
  NA_character_
}

drm_julia_has_sd_term <- function(formula) {
  dpars <- vapply(formula$entries, `[[`, character(1L), "dpar")
  any(grepl("^sd(_phylo)?\\([^()]+\\)$", dpars))
}

# TRUE when a formula's `dpar` entry (e.g. "mu", "sigma") carries an ORDINARY
# lme4-style random bar (`(1 | g)`, `(1 + x | g)`, ...) directly in its rhs --
# matched via `is_random_bar_call()` on the flattened `+`-separated terms, the
# SAME extraction `drm_julia_conditional_gaussian_components_spec()` uses.
# This deliberately does NOT match `phylo()` / `relmat()` / `spatial()` /
# `animal()` structured markers (those are calls, not `|`-calls, so
# `is_random_bar_call()` is FALSE for them) -- the two route-limit precondition
# checks below are scoped to the ordinary sparse-Laplace GLMM route only, the
# ONE construct verified live against DRM.jl (night question 14); the
# already-supported phylo-coupled mu+sigma route is a different code path and
# is left untouched.
drm_julia_dpar_has_ordinary_bar <- function(formula, dpar) {
  any(vapply(formula$entries, function(entry) {
    if (!identical(entry$dpar, dpar)) {
      return(FALSE)
    }
    terms <- flatten_plus_terms(entry$rhs)
    any(vapply(terms, is_random_bar_call, logical(1L)))
  }, logical(1L)))
}

# A4.G17 scope fence: admitting a family with `fe = TRUE` in
# R/julia-family-registry.R (the Workflow G fixed-effect cohort) widens the
# bridge's REACHABLE surface to any random-effect or structured term that the
# registry's OTHER columns (phylo_only / locscale_phylo / slope_phylo /
# structured) do not separately admit -- `drm_julia_family_tag()` returns the
# tag for any `fe = TRUE` family before it ever checks those columns, so an
# ordinary `(1 | g)` bar (incl. random slopes) or an `sd()`/`sd_phylo()` scale
# submodel on such a family passes every gate upstream of this one and
# dispatches to DRM.jl with no receipt (measured 2026-09-05: `student()
# y ~ x + (1 | g)`, `beta_binomial()`, `lognormal()`, `zero_one_beta()`, and
# `truncated_nbinom2()` random-effect shapes all reach `drm_julia_setup()`
# on origin/main). This fence runs AFTER `drm_julia_family_tag()` -- a
# tag-level refusal was measured to break `biv_gaussian()`'s downstream q2/q4
# phylo gates -- and EXEMPTS every family whose registry row sets
# `fe_fence_exempt` (only `biv_gaussian` today) and every family
# with any of the four admitting columns set, so it only ever fires for the
# fixed-effect-only cohort, computed by `drm_julia_fe_only_fence_families()`
# below (student, lognormal, truncated_nbinom2, zero_one_beta, tweedie,
# beta_binomial, cumulative_logit as of 2026-09-05; registry-driven, so a
# later fe-only admission is covered without editing this function).
#
# `phylo()` terms and `relmat()`/`animal()`/`spatial()` markers are NOT
# checked here -- both are already refused, upstream of this fence, by
# EXISTING gates that this fence must not shadow (their pinned messages are
# tested by name in tests/testthat/test-julia-family-beta_binomial.R and
# siblings):
#   * `relmat()`/`animal()`/`spatial()`: `drm_julia_has_structured_term()`
#     dispatches to `drmTMB_julia_structured_bridge()` -> its own
#     `drm_julia_structured_family_tag()` gate BEFORE `drm_julia_family_tag()`
#     ever runs, so a structured marker on an fe-only family never reaches
#     this function (measured 2026-09-05: `student() + relmat(1 | g, K = K)`
#     aborts with "routes `relmat()` / `animal()` / `spatial()` structured
#     terms only for univariate Gaussian, Poisson, NB2, or Gamma fits").
#   * `phylo()`: `drm_julia_bridge_payload()` unconditionally calls
#     `drm_julia_phylo_payload()`, whose family allowlist already aborts for
#     any fe-only family with a `phylo()` term (measured 2026-09-05:
#     `student() y ~ x + phylo(1 | sp, tree = tr)` aborts with "can marshal
#     `phylo()` only for univariate Gaussian, Poisson, NB2, Gamma, Beta,
#     Binomial, or bivariate Gaussian (q=4) fits" -- this fence runs before
#     that check but does not intercept `phylo()`, so the existing message
#     still fires).
#
# The cohort itself is computed once, here, by
# `drm_julia_fe_only_fence_families()`, so this fence and the
# `fe_only_random_effects` row's `family_type` field in
# `drm_julia_intentional_gates()` cannot drift apart, and a later fe-only
# registry admission (e.g. skew_normal) needs no edit to either.
drm_julia_fe_only_fence_families <- function() {
  reg <- drm_julia_family_registry()
  fams <- vapply(reg, function(row) {
    if (!isTRUE(row$fe)) {
      return(NA_character_)
    }
    if (
      isTRUE(row$phylo_only) || isTRUE(row$locscale_phylo) ||
        isTRUE(row$slope_phylo) || isTRUE(row$structured)
    ) {
      return(NA_character_)
    }
    # #1224: this used to be `startsWith(row$family, "biv_")`. The exemption
    # is real -- `biv_gaussian` fits predictor-driven sigma/rho cells that this
    # fence has no business narrowing -- but keying it on a NAME PREFIX handed
    # the same exemption to every later `biv_*` row, unearned and silently.
    # It is now a declared per-family property (`fe_fence_exempt` in
    # R/julia-family-registry.R). Output is unchanged on this branch's base:
    # `biv_gaussian` is the only row that sets it.
    if (isTRUE(row$fe_fence_exempt)) {
      return(NA_character_)
    }
    row$family
  }, character(1L))
  fams[!is.na(fams)]
}

# Intercept-only in the SAME sense the native spec builders mean it:
# `stats::terms()` reports an intercept, no term labels, and no offset. A
# literal `~ 1` and a redundantly parenthesised `~ (1)` are both intercept-only,
# while `~ 0 + z` is not -- which the naive `drm_julia_is_intercept_rhs()`
# (an `identical(rhs, quote(1))` test) gets wrong in both directions. Shared by
# the dpar-scope fence and the biv_student constant-dpar check, which both match
# `drm_build_biv_student_spec()` (measured: `sigma1 = ~ (1)` fits identically on
# both engines, logLik -466.44449865).
drm_julia_rhs_is_intercept_only <- function(rhs) {
  tt <- tryCatch(
    stats::terms(stats::as.formula(call("~", rhs), env = baseenv())),
    error = function(e) NULL
  )
  if (is.null(tt)) {
    return(drm_julia_is_intercept_rhs(rhs))
  }
  identical(attr(tt, "intercept"), 1L) &&
    length(attr(tt, "term.labels")) == 0L &&
    length(attr(tt, "offset")) == 0L
}

# #1224 -- THE DPAR-SCOPE FENCE. Admitting a family to the Julia route widens
# what the bridge will ATTEMPT to every dpar DRM.jl happens to accept a design
# matrix for. For several families that is WIDER than the native engine, and
# the failure is silent: the bridge fits, converges, and returns plausible
# numbers for a shape `engine = "tmb"` refuses outright. Three instances were
# measured within one night, and none of them was found by reasoning -- each
# was found by someone happening to fit the neighbours:
#
#   * `biv_student` (#1217, 2026-09-05): `sigma1 = ~ z` fit at logLik
#     -466.43141436, `rho12 = ~ z` at -466.39654038, `nu = ~ z` at
#     -466.44065444; `engine = "tmb"` refused all three.
#   * `biv_lognormal` (#1216, 2026-09-05): `sigma1 = ~ x` fit at -71.4056477,
#     `rho12 = ~ x` at -70.64289338; `engine = "tmb"` refused both.
#   * `tweedie` (measured 2026-09-05 on this branch's base, drmTMB 2fcbb0fbf,
#     DRM.jl aee371cc9, n = 200, seed 20260905): `nu ~ z` fit at
#     -259.84074955 while `engine = "tmb"` refused it with "`tweedie()`
#     currently supports only intercept-only `nu ~ 1`". No `biv_` prefix
#     anywhere -- so the defect was never about bivariate-ness.
#
# The first two were closed by one hand-written refusal function each. This
# fence replaces that pattern: the boundary is DECLARED once, in the family's
# registry row (`predictor_dpars`), and enforced here for every family at once,
# BEFORE Julia starts. A family declaring `"*"` keeps the unfenced behaviour it
# already had; anything else must be intercept-only outside the declared set.
#
# The fence deliberately checks only PREDICTORS. Random-effect bars and
# `sd()` submodels are the neighbouring `drm_julia_refuse_fe_only_random_effects()`
# fence's job, `phylo()` / `relmat()` / `animal()` / `spatial()` markers are
# refused upstream with their own pinned messages, and shadowing either would
# move wording that sibling test files pin by name.
# The families whose `predictor_dpars` declaration actually NARROWS something --
# i.e. the declaration names fewer dpars than the family has. `biv_gaussian`
# enumerates all five of its dpars, so it declares a boundary without moving
# one and is deliberately absent here; `tweedie` (mu, sigma out of mu/sigma/nu)
# is present. Used by the `unadmitted_predictor_dpar` gate-registry row so the
# gate and the fence cannot drift apart, exactly as
# `drm_julia_fe_only_fence_families()` does for its neighbour.
drm_julia_narrowed_predictor_dpar_families <- function() {
  reg <- drm_julia_family_registry()
  fams <- vapply(reg, function(row) {
    if (identical(row$predictor_dpars, "*")) {
      return(NA_character_)
    }
    fam_obj <- drm_julia_registry_family_object(row$family)
    if (is.null(fam_obj) || is.null(fam_obj$dpars)) {
      return(NA_character_)
    }
    if (length(setdiff(fam_obj$dpars, row$predictor_dpars)) == 0L) {
      return(NA_character_)
    }
    row$family
  }, character(1L))
  fams[!is.na(fams)]
}

# Partial response pairs reach Julia as the raw data columns, so the bridge can
# keep them only when each response is a plain column with finite or missing
# values and at least one row has both responses. Each case below is refused in
# R, before Julia starts, in the words native `engine = "tmb"` uses where it has
# an equivalent.
drm_julia_refuse_biv_partial_inputs <- function(formula, data) {
  entries <- formula$entries
  has_mvbind <- vapply(
    entries,
    function(entry) identical(entry$dpar, "mu") && is_mvbind_lhs(entry$lhs),
    logical(1L)
  )
  if (any(has_mvbind)) {
    cli::cli_abort(c(
      "{.fn mvbind} is not supported with {.code engine = \"julia\"} when partial response pairs are kept.",
      "i" = "Write the two location formulas out, for example {.code bf(mu1 = y1 ~ x, mu2 = y2 ~ x)}."
    ))
  }
  responses <- vapply(
    Filter(function(entry) entry$dpar %in% c("mu1", "mu2"), entries),
    function(entry) as.character(entry$response),
    character(1L)
  )
  not_columns <- setdiff(responses, names(data))
  if (length(not_columns) > 0L) {
    cli::cli_abort(c(
      "With {.code engine = \"julia\"} and partial response pairs, each response must be a column of {.arg data}; {.code {not_columns[[1L]]}} is not a column.",
      "i" = "Add the transformed response to {.arg data} first, for example {.code data$log_y1 <- log(y1 + z)}, and use that column as the response."
    ))
  }
  responses <- unique(responses)
  infinite <- responses[vapply(
    responses,
    function(column) any(is.infinite(data[[column]])),
    logical(1L)
  )]
  if (length(infinite) > 0L) {
    cli::cli_abort(c(
      "Responses must be finite or missing; {.code {infinite[[1L]]}} has infinite values.",
      "i" = "{.code NA} and {.code NaN} both count as a missing response."
    ))
  }
  if (length(responses) == 2L &&
      !any(rowSums(!is.na(data[, responses, drop = FALSE])) == 2L)) {
    cli::cli_abort(
      "At least one complete response pair is required to estimate {.code rho12}."
    )
  }
  invisible(NULL)
}

drm_julia_refuse_unadmitted_predictor_dpars <- function(formula, family_type) {
  admitted <- drm_julia_family_predictor_dpars(family_type)
  if (is.null(admitted) || identical(admitted, "*")) {
    return(invisible(NULL))
  }
  # Scoped to dpars the family ACTUALLY HAS. Two reasons, both concrete:
  # (i) `mvbind(y1, y2) ~ x` shorthand arrives as a single entry whose dpar is
  # `"mu"`, which is not one of `biv_gaussian`'s dpars and must not be mistaken
  # for an unadmitted one; (ii) a formula naming a dpar the family does not have
  # at all (`zi ~ z` on a Tweedie, say) is a DIFFERENT defect with a different
  # owner -- the family's own unsupported-parameter gate -- and this fence must
  # not shadow its wording.
  family_dpars <- drm_julia_registry_family_object(family_type)$dpars
  offending <- Filter(function(entry) {
    dpar <- entry$dpar
    if (startsWith(dpar, "sd(") || startsWith(dpar, "sd_phylo(")) {
      return(FALSE)
    }
    if (!is.null(family_dpars) && !(dpar %in% family_dpars)) {
      return(FALSE)
    }
    !(dpar %in% admitted) && !drm_julia_rhs_is_intercept_only(entry$rhs)
  }, formula$entries)
  if (length(offending) == 0L) {
    return(invisible(NULL))
  }
  offending_dpars <- unique(vapply(offending, `[[`, character(1L), "dpar"))
  cli::cli_abort(c(
    "{.code engine = \"julia\"} admits a predictor on {.val {admitted}} for {.val {family_type}}; every other distributional parameter must be intercept-only.",
    x = "Non-intercept formula on {.val {offending_dpars}}.",
    i = "Native {.code engine = \"tmb\"} refuses the same cell, so {.code engine = \"julia\"} does not open it: a shape the native engine will not fit has no same-target comparator and can carry no parity receipt."
  ))
}

# `sd()` regression plus a `sigma` predictor (#2012). Native `engine = "tmb"`
# fits `bf(y ~ x + (1 | g), sigma ~ z, sd(g) ~ x_g)` for beta, Gamma and
# NB2, but DRM.jl requires `sigma ~ 1` whenever an independent random-effect
# `sd()` formula is present and raised a raw Julia ArgumentError. Probed on the
# Mac: beta, Gamma and NB2 raise it; Gaussian fits and is not fenced.
# An `sd(g, dpar = "sigma")` target belongs to the sigma-side SD routes, where
# `sigma` carries the random effect itself, so it is not fenced either.
drm_julia_refuse_sd_with_sigma_predictor <- function(formula, family_type) {
  if (!(family_type %in% c("beta", "gamma", "nbinom2"))) {
    return(invisible(NULL))
  }
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  has_mean_sd <- any(vapply(
    entries[startsWith(dpars, "sd(")],
    function(entry) {
      target <- tryCatch(parse_sd_lhs(entry$lhs), error = function(e) NULL)
      !identical(target$target_dpar, "sigma")
    },
    logical(1L)
  ))
  sigma_idx <- which(dpars == "sigma")
  if (!has_mean_sd || length(sigma_idx) == 0L) {
    return(invisible(NULL))
  }
  sigma_fixed <- rebuild_plus_terms(Filter(
    Negate(is_random_bar_call),
    flatten_plus_terms(entries[[sigma_idx[[1L]]]]$rhs)
  ))
  if (drm_julia_rhs_is_intercept_only(sigma_fixed)) {
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "{.code engine = \"julia\"} does not support an {.fn sd} formula together with a {.field sigma} predictor for a {.val {family_type}} model.",
      x = "DRM.jl requires {.code sigma ~ 1} when an independent random-effect {.fn sd} formula is present.",
      i = "Use native {.code engine = \"tmb\"}, which fits this model, or drop the {.field sigma} predictor."
    ),
    class = "drmTMB_julia_sd_sigma_predictor_unsupported"
  )
}

# `biv_lognormal` scope fence (2026-09-05, added with the family's registry
# row). Admitting a family with `fe = TRUE` widens what the bridge will
# ATTEMPT, and for this family that overshoots the native engine. Measured at
# DRM.jl pin 430ef64cc with the registry row in place and this fence absent:
# `bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ x)` FIT through
# `engine = "julia"` (logLik -71.4056477) and so did
# `bf(..., rho12 = ~ x)` (logLik -70.64289338), while native
# `engine = "tmb"` refuses BOTH with "currently allows fixed-effect
# `mu1`/`mu2` only, with intercept-only `sigma1`, `sigma2`, and `rho12`"
# (`drm_build_biv_lognormal_spec()`, R/drmTMB.R). Two engines disagreeing
# about which models exist is worse than either restriction alone, and there
# is no native comparator for those cells, so nothing could measure them.
#
# The ordinary random-effect bar is fenced here for a different reason: DRM.jl
# DOES refuse it, but only after the engine boots and with a message about
# "bivariate q=4 structured fits" that is about a route this fit is not on.
# Refusing on the R side keeps drmTMB's own wording.
#
# The `biv_` fe-only fence exemption (`drm_julia_fe_only_fence_families()`)
# exists because `biv_gaussian` legitimately supports these cells; this fence
# is deliberately NOT registry-driven for that reason -- it names the one
# family whose NATIVE spec builder is narrower than the bridge's reach.
drm_julia_refuse_biv_lognormal_unsupported <- function(formula, family_type) {
  if (!identical(family_type, "biv_lognormal")) {
    return(invisible(NULL))
  }
  scale_dpars <- c("sigma1", "sigma2", "rho12")
  predictor <- Find(
    function(entry) {
      entry$dpar %in% scale_dpars && !drm_julia_is_intercept_rhs(entry$rhs)
    },
    formula$entries
  )
  dpars <- unique(vapply(formula$entries, `[[`, character(1L), "dpar"))
  barred <- Find(
    function(dpar) drm_julia_dpar_has_ordinary_bar(formula, dpar),
    dpars
  )
  offense <- if (!is.null(predictor)) {
    sprintf("a predictor in the `%s` formula", predictor$dpar)
  } else if (!is.null(barred)) {
    sprintf("a random-effect bar term in the `%s` formula", barred)
  } else {
    NULL
  }
  if (is.null(offense)) {
    return(invisible(NULL))
  }
  cli::cli_abort(c(
    "{.fn biv_lognormal} currently allows fixed-effect {.code mu1}/{.code mu2} only, with intercept-only {.code sigma1}, {.code sigma2}, and {.code rho12}.",
    x = "Found {offense}.",
    i = "Native {.code engine = \"tmb\"} refuses the same cell, so {.code engine = \"julia\"} does not open it: there would be no same-target comparison behind the fit."
  ))
}

drm_julia_student_scalar_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L) {
    return(FALSE)
  }
  if (any(!dpars %in% c("mu", "sigma", "nu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (anyDuplicated(dpars[dpars %in% c("sigma", "nu")])) {
    return(FALSE)
  }
  fixed_shape_idx <- which(dpars %in% c("sigma", "nu"))
  if (any(!vapply(
    entries[fixed_shape_idx],
    function(entry) identical(entry$rhs, 1),
    logical(1L)
  ))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  target_coef <- target$target_coef
  if (random$type == "slope") {
    return(identical(target_coef, random$coef_names[[1L]]))
  }
  is.na(target_coef) || identical(target_coef, "(Intercept)")
}

# NB2's sigma-side SD route admits fixed-effect-only mu and one ordinary
# intercept or independent numeric slope on sigma, paired with its matching
# `sd(group, dpar = "sigma")` target. Keep this bridge label exception exact:
# DRM.jl exposes the SD coefficients in its canonical `sd` block.
drm_julia_negbin2_sigma_sd_route_admitted <- function(formula, data = NULL) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  zi_idx <- which(dpars == "zi")
  # The SD endpoint is named sd_<target> in the parsed formula; validate its
  # prefix separately while keeping the optional zi axis explicit.
  expected <- c("mu", "sigma", if (length(zi_idx) == 1L) "zi")
  actual <- dpars[!startsWith(dpars, "sd")]
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || length(zi_idx) > 1L ||
      anyDuplicated(dpars) || !setequal(actual, expected)) {
    return(FALSE)
  }
  if (length(zi_idx) == 1L &&
      !drm_julia_rhs_is_intercept_only(entries[[zi_idx]]$rhs)) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }
  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  if (any(vapply(mu_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }
  sigma_terms <- flatten_plus_terms(entries[[sigma_idx]]$rhs)
  bar_idx <- which(vapply(sigma_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(sigma_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "sigma", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }
  target <- tryCatch(parse_sd_lhs(entries[[sd_idx]]$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !identical(target$target_dpar, "sigma") ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  if (random$type == "intercept") {
    if (!(is.na(target$target_coef) ||
          identical(target$target_coef, "(Intercept)"))) {
      return(FALSE)
    }
  } else {
    if (!identical(target$target_coef, random$coef_names[[1L]])) {
      return(FALSE)
    }
    if (!is.null(data) && (!is.data.frame(data) ||
        !random$variable %in% names(data) ||
        !is.numeric(data[[random$variable]]))) {
      return(FALSE)
    }
  }
  !any(vapply(flatten_plus_terms(entries[[sd_idx]]$rhs),
              is_random_bar_call, logical(1L)))
}

# SkewNormal's Julia registry row remains fixed-effect-only by default. Admit
# only the scalar ordinary mu intercept/slope route that has matching native
# and Julia likelihood implementations; shape parameters stay fixed.
drm_julia_skew_normal_scalar_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  if (any(!dpars %in% c("mu", "sigma", "nu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  for (pname in c("sigma", "nu")) {
    p_idx <- which(dpars == pname)
    if (length(p_idx) == 1L &&
        !drm_julia_rhs_is_intercept_only(entries[[p_idx]]$rhs)) {
      return(FALSE)
    }
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }

  if (random$type == "slope") {
    variable <- random$variable
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && variable %in% names(data) &&
        is.numeric(data[[variable]])
    )
    return(
      numeric_slope &&
        identical(target$target_coef, random$coef_names[[1L]])
    )
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

drm_julia_zero_one_beta_scalar_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L) {
    return(FALSE)
  }
  if (any(!dpars %in% c("mu", "sigma", "zoi", "coi", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  shape_dpars <- c("sigma", "zoi", "coi")
  if (anyDuplicated(dpars[dpars %in% shape_dpars])) {
    return(FALSE)
  }
  shape_idx <- which(dpars %in% shape_dpars)
  if (any(!vapply(
    entries[shape_idx],
    function(entry) identical(entry$rhs, 1),
    logical(1L)
  ))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  if (random$type == "slope") {
    return(identical(target$target_coef, random$coef_names[[1L]]))
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

drm_julia_tweedie_scalar_sd_route_admitted <- function(formula, data = NULL) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  if (any(!dpars %in% c("mu", "sigma", "nu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  nu_idx <- which(dpars == "nu")
  if (length(nu_idx) == 1L &&
      !drm_julia_rhs_is_intercept_only(entries[[nu_idx]]$rhs)) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }
  for (pname in c("sigma", "nu")) {
    p_idx <- which(dpars == pname)
    if (length(p_idx) == 1L) {
      p_terms <- flatten_plus_terms(entries[[p_idx]]$rhs)
      if (any(vapply(p_terms, is_random_bar_call, logical(1L)))) {
        return(FALSE)
      }
    }
  }

  if (random$type == "slope") {
    variable <- random$variable
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && variable %in% names(data) &&
        is.numeric(data[[variable]])
    )
    return(
      numeric_slope &&
        identical(target$target_coef, random$coef_names[[1L]])
    )
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# LogNormal's Julia location-SD fitter has a narrower contract than the native
# route: one ordinary mean intercept or independent numeric slope, one matching
# sd() target, and a fixed scalar sigma. Keep all other LogNormal random shapes
# behind the registry's fixed-effect fence.
drm_julia_lognormal_scalar_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  sd_dpar <- dpars[[sd_idx]]
  if (any(!dpars %in% c("mu", "sigma", sd_dpar))) {
    return(FALSE)
  }
  sigma_idx <- which(dpars == "sigma")
  if (length(sigma_idx) == 1L &&
      !drm_julia_rhs_is_intercept_only(entries[[sigma_idx]]$rhs)) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }

  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }

  if (random$type == "slope") {
    variable <- random$variable
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && variable %in% names(data) &&
        is.numeric(data[[variable]])
    )
    return(
      numeric_slope &&
        identical(target$target_coef, random$coef_names[[1L]])
    )
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# BetaBinomial's Julia SD fitter is narrower than its ordinary random-effect
# fitter: it admits either one ordinary mean intercept or independent numeric
# slope with fixed overdispersion, or one ordinary sigma intercept with a fixed-
# effect-only mean. Keep every other random shape behind the family registry's
# fixed-effect fence.
drm_julia_beta_binomial_scalar_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  sd_dpar <- dpars[[sd_idx]]
  if (any(!dpars %in% c("mu", "sigma", sd_dpar)) ||
      !drm_julia_rhs_is_intercept_only(entries[[sigma_idx]]$rhs)) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope") ||
      length(random$coef_names) != 1L) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }

  if (random$type == "slope") {
    variable <- random$variable
    numeric_slope <- !is.null(data) && is.data.frame(data) &&
      variable %in% names(data) && is.numeric(data[[variable]])
    return(
      numeric_slope &&
        identical(target$target_coef, random$coef_names[[1L]])
    )
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# The direct Julia BetaBinomial sigma-SD route is a separate model from its
# mean-side SD route: mu is fixed, sigma has one matching ordinary random
# intercept or independent numeric slope, and the SD formula targets that
# coefficient's log-sigma scale.
drm_julia_beta_binomial_sigma_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  sd_dpar <- dpars[[sd_idx]]
  if (any(!dpars %in% c("mu", "sigma", sd_dpar)) ||
      any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  if (any(vapply(mu_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }
  sigma_terms <- flatten_plus_terms(entries[[sigma_idx]]$rhs)
  bar_idx <- which(vapply(sigma_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(sigma_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "sigma", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope") ||
      length(random$coef_names) != 1L) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target)) {
    return(FALSE)
  }
  target_coef_matches <- if (identical(random$type, "slope")) {
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && random$variable %in% names(data) &&
        is.numeric(data[[random$variable]])
    )
    numeric_slope &&
      identical(target$target_coef, random$coef_names[[1L]])
  } else {
    is.na(target$target_coef) ||
      identical(target$target_coef, "(Intercept)")
  }
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !identical(target$target_dpar, "sigma") ||
      !target_coef_matches || !is.na(target$target_block) ||
      !is.na(target$level)) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  !any(vapply(sd_terms, is_random_bar_call, logical(1L)))
}

# Cumulative-logit's bridge admits one ordinary location intercept or numeric
# slope with its matching predictor-dependent SD. Keep additional dpars,
# structured effects, and unmatched SD targets behind the fixed-effect fence.
drm_julia_cumulative_logit_slope_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      anyDuplicated(dpars) || !all(dpars %in% c("mu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !identical(random$type, "slope") ||
      length(random$coef_names) != 1L) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level) ||
      !identical(target$target_coef, random$coef_names[[1L]])) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) {
    return(FALSE)
  }
  variable <- random$variable
  !is.null(data) && is.data.frame(data) && variable %in% names(data) &&
    is.numeric(data[[variable]])
}

drm_julia_cumulative_logit_intercept_sd_route_admitted <- function(
  formula
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      anyDuplicated(dpars) || !all(dpars %in% c("mu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !identical(random$type, "intercept")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level) ||
      !(is.na(target$target_coef) ||
        identical(target$target_coef, "(Intercept)"))) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  !any(vapply(sd_terms, is_random_bar_call, logical(1L)))
}

# The truncated-NB2 fitter also handles Hurdle NB2 when `hu` is supplied.
# Its direct fitter admits one ordinary mean intercept or numeric slope with
# one matching SD model, fixed `sigma`, and fixed-effect-only `hu`.
drm_julia_hurdle_nbinom2_scalar_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  hu_idx <- which(dpars == "hu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || length(hu_idx) != 1L ||
      anyDuplicated(dpars) ||
      any(!dpars %in% c("mu", "sigma", "hu", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L))) ||
      !drm_julia_rhs_is_intercept_only(entries[[sigma_idx]]$rhs)) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) {
    return(FALSE)
  }
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) {
    return(FALSE)
  }
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  hu_terms <- flatten_plus_terms(entries[[hu_idx]]$rhs)
  sigma_terms <- flatten_plus_terms(entries[[sigma_idx]]$rhs)
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(c(hu_terms, sigma_terms, sd_terms), is_random_bar_call,
                 logical(1L)))) {
    return(FALSE)
  }
  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }

  if (random$type == "slope") {
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && random$variable %in% names(data) &&
        is.numeric(data[[random$variable]])
    )
    return(numeric_slope &&
      identical(target$target_coef, random$coef_names[[1L]]))
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# Zero-truncated NB2 without `hu`: admit the ordinary scalar `mu` SD shapes
# already supported by both engine fitters. Keep the bridge exception limited
# to one intercept or one numeric slope, fixed dispersion, and one matching SD
# target. The separate Hurdle route below additionally requires `hu`.
drm_julia_truncated_nbinom2_scalar_sd_route_admitted <- function(
  formula,
  data = NULL
) {
  entries <- formula$entries
  if (any(vapply(
    entries,
    function(entry) formula_contains_call(entry$rhs, "offset"),
    logical(1L)
  ))) {
    return(FALSE)
  }
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || anyDuplicated(dpars) ||
      any(!dpars %in% c("mu", "sigma", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L))) ||
      !drm_julia_rhs_is_intercept_only(entries[[sigma_idx]]$rhs)) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) return(FALSE)
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) return(FALSE)
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) return(FALSE)
  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  if (random$type == "slope") {
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && random$variable %in% names(data) &&
        is.numeric(data[[random$variable]])
    )
    return(numeric_slope &&
      identical(target$target_coef, random$coef_names[[1L]]))
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# Gaussian scalar direct-SD fits return one canonical `sd` block in DRM.jl.
# Keep that label mapping limited to matching ordinary `mu` targets with fixed
# residual scale so unrelated Gaussian formula shapes retain their own keys.
drm_julia_gaussian_scalar_sd_route_admitted <- function(formula, data = NULL) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      anyDuplicated(dpars) ||
      any(!dpars %in% c("mu", "sigma", dpars[[sd_idx]]))) {
    return(FALSE)
  }
  if (length(sigma_idx) > 1L ||
      (length(sigma_idx) == 1L &&
        !drm_julia_rhs_is_intercept_only(entries[[sigma_idx]]$rhs)) ||
      any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }

  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  bar_idx <- which(vapply(mu_terms, is_random_bar_call, logical(1L)))
  if (length(bar_idx) != 1L) return(FALSE)
  bar <- strip_parens(mu_terms[[bar_idx]])
  if (length(bar) != 3L || !is.symbol(bar[[3L]])) return(FALSE)
  group <- as.character(bar[[3L]])
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "mu", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }

  target <- tryCatch(
    parse_sd_lhs(entries[[sd_idx]]$lhs),
    error = function(e) NULL
  )
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block) || !is.na(target$level)) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  if (any(vapply(sd_terms, is_random_bar_call, logical(1L)))) return(FALSE)

  if (random$type == "slope") {
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && random$variable %in% names(data) &&
        is.numeric(data[[random$variable]])
    )
    return(numeric_slope &&
      identical(target$target_coef, random$coef_names[[1L]]))
  }
  is.na(target$target_coef) || identical(target$target_coef, "(Intercept)")
}

# Gamma sigma SD regression uses its `sd()` block for the dispersion of one
# sigma-side random coefficient. It must not also advertise the ordinary
# `resd` block used when sigma has a constant random-effect SD.
drm_julia_gamma_sigma_sd_route_admitted <- function(formula, data = NULL) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(startsWith(dpars, "sd"))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || length(entries) != 3L ||
      anyDuplicated(dpars)) {
    return(FALSE)
  }
  if (any(vapply(entries, function(entry) length(entry$structured) > 0L,
                 logical(1L)))) {
    return(FALSE)
  }
  mu_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  if (any(vapply(mu_terms, is_random_bar_call, logical(1L)))) return(FALSE)
  sigma_terms <- flatten_plus_terms(entries[[sigma_idx]]$rhs)
  bars <- Filter(is_random_bar_call, sigma_terms)
  if (length(bars) != 1L) return(FALSE)
  bar <- strip_parens(bars[[1L]])
  if (length(bar) != 3L || !is.symbol(strip_parens(bar[[3L]]))) {
    return(FALSE)
  }
  group <- as.character(strip_parens(bar[[3L]]))
  random <- tryCatch(
    parse_random_mu_lhs(bar[[2L]], "sigma", group),
    error = function(e) NULL
  )
  if (is.null(random) || !random$type %in% c("intercept", "slope")) {
    return(FALSE)
  }
  target <- tryCatch(parse_sd_lhs(entries[[sd_idx]]$lhs),
                     error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd") ||
      !identical(target$group, group) ||
      !identical(target$target_dpar, "sigma") ||
      !is.na(target$target_block) ||
      !is.na(target$level)) {
    return(FALSE)
  }
  if (random$type == "slope") {
    numeric_slope <- is.null(data) || (
      is.data.frame(data) && random$variable %in% names(data) &&
        is.numeric(data[[random$variable]])
    )
    return(numeric_slope &&
      identical(target$target_coef, random$coef_names[[1L]]))
  }
  if (!(is.na(target$target_coef) ||
        identical(target$target_coef, "(Intercept)"))) {
    return(FALSE)
  }
  sd_terms <- flatten_plus_terms(entries[[sd_idx]]$rhs)
  !any(vapply(sd_terms, is_random_bar_call, logical(1L)))
}

drm_julia_refuse_fe_only_random_effects <- function(
  formula,
  family_type,
  data = NULL
) {
  if (!(family_type %in% drm_julia_fe_only_fence_families())) {
    return(invisible(NULL))
  }
  # Student-t now has one matching native and Julia SD-regression route for an
  # ordinary scalar mu intercept or independent slope. Keep the exception
  # exact here: random sigma/nu, correlated blocks, structured effects, and
  # unmatched or multiple SD targets remain behind this generic FE fence.
  if (
    identical(family_type, "student") &&
      drm_julia_student_scalar_sd_route_admitted(formula)
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "skew_normal") &&
      drm_julia_skew_normal_scalar_sd_route_admitted(formula, data = data)
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "zero_one_beta") &&
      drm_julia_zero_one_beta_scalar_sd_route_admitted(formula)
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "tweedie") &&
      drm_julia_tweedie_scalar_sd_route_admitted(formula, data = data)
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "lognormal") &&
      drm_julia_lognormal_scalar_sd_route_admitted(formula, data = data)
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "beta_binomial") &&
      (drm_julia_beta_binomial_scalar_sd_route_admitted(formula, data = data) ||
        drm_julia_beta_binomial_sigma_sd_route_admitted(formula, data = data))
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "cumulative_logit") &&
      (drm_julia_cumulative_logit_slope_sd_route_admitted(formula, data = data) ||
        drm_julia_cumulative_logit_intercept_sd_route_admitted(formula))
  ) {
    return(invisible(NULL))
  }
  if (
    identical(family_type, "truncated_nbinom2") &&
      (drm_julia_truncated_nbinom2_scalar_sd_route_admitted(
        formula, data = data
      ) || drm_julia_hurdle_nbinom2_scalar_sd_route_admitted(
        formula, data = data
      ))
  ) {
    return(invisible(NULL))
  }

  dpars <- unique(vapply(formula$entries, `[[`, character(1L), "dpar"))
  offending_dpar <- Find(
    function(dpar) drm_julia_dpar_has_ordinary_bar(formula, dpar),
    dpars
  )
  offense <- if (!is.null(offending_dpar)) {
    sprintf("a random-effect bar term in the `%s` formula", offending_dpar)
  } else if (drm_julia_has_sd_term(formula)) {
    "an `sd()`/`sd_phylo()` scale-submodel entry"
  } else {
    NULL
  }
  if (is.null(offense)) {
    return(invisible(NULL))
  }

  cli::cli_abort(c(
    "{.code engine = \"julia\"} admits {.val {family_type}} only on the {.code fe} (fixed-effect) route of the Julia family registry, with no random-effect or scale-submodel support yet.",
    x = "Found {offense}.",
    i = "Use native {.code engine = \"tmb\"} for {.val {family_type}} random-effect models."
  ))
}

# #1551: families that escape the fe-only fence (phylo_only / locscale_phylo /
# slope_phylo / structured) still run an ordinary mean `(1 | g)` through
# Julia and then abort at the `resd` coef_labels echo. Gaussian keeps the
# working conditional-components route. This fence refuses the broken
# ordinary-mean bar before Julia starts. Structured phylo/relmat/animal/
# spatial markers are not checked here; they keep their existing routes.
drm_julia_ordinary_mean_re_unlabelled_families <- function() {
  admitted <- unique(c(
    drm_julia_registry_families("phylo_only"),
    drm_julia_registry_families("locscale_phylo"),
    drm_julia_registry_families("slope_phylo"),
    drm_julia_registry_families("structured")
  ))
  setdiff(admitted, c("gaussian", "biv_gaussian"))
}

# TRUE when every ordinary mean bar group has an ordinary `sd(<group>)` entry
# (generic `sd`, no structured `level`, `dpar` unset or "mu"). A bar whose
# group is not a plain name, or has no such entry, returns FALSE, so the fence
# stays closed for it. Outside Binomial, correlated bars also return FALSE.
drm_julia_ordinary_mean_bars_have_sd <- function(formula, family_type) {
  bar_groups <- character()
  for (entry in formula$entries) {
    if (!identical(entry$dpar, "mu")) next
    for (term in Filter(is_random_bar_call, flatten_plus_terms(entry$rhs))) {
      group <- strip_parens(strip_parens(term)[[3L]])
      if (!is.name(group)) return(FALSE)
      bar_groups <- c(bar_groups, as.character(group))
    }
  }
  if (length(bar_groups) == 0L) {
    return(FALSE)
  }
  # Only Binomial has Julia receipts for ordinary correlated blocks with
  # sd(); for the other families a correlated bar stays fenced.
  if (!identical(family_type, "binomial")) {
    for (entry in formula$entries) {
      if (!identical(entry$dpar, "mu")) next
      types <- vapply(
        extract_random_mu_terms(entry$rhs, "mu")$terms,
        function(term) term$type, character(1L)
      )
      if (any(!(types %in% c("intercept", "slope")))) return(FALSE)
    }
  }
  sd_groups <- character()
  for (entry in formula$entries) {
    if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) next
    target <- parse_sd_lhs(entry$lhs)
    if (identical(target$fun, "sd") && is.na(target$level) &&
        (is.na(target$target_dpar) || identical(target$target_dpar, "mu"))) {
      sd_groups <- c(sd_groups, target$group)
    }
  }
  all(bar_groups %in% sd_groups)
}

# #1776: native engine = "tmb" refuses a random-effect grouping variable whose
# groups are all singletons (the SD and sigma split is unidentified); the Julia
# route used to fit it and report convergence. Same helper, same wording.
drm_julia_refuse_all_singleton_groups <- function(formula, data) {
  if (!is.data.frame(data)) {
    return(invisible(NULL))
  }
  for (entry in formula$entries) {
    if (is.null(entry$rhs)) {
      next
    }
    for (term in flatten_plus_terms(entry$rhs)) {
      if (!is_random_bar_call(term)) {
        next
      }
      grp <- strip_parens(term)[[3L]]
      if (!is.symbol(grp) || !(as.character(grp) %in% names(data))) {
        next
      }
      drm_refuse_all_singleton_groups(
        data[[as.character(grp)]], as.character(grp),
        "this initial random-effect implementation"
      )
    }
  }
  invisible(NULL)
}

drm_julia_refuse_ordinary_mean_re_unlabelled <- function(formula, family_type) {
  if (!(family_type %in% drm_julia_ordinary_mean_re_unlabelled_families())) {
    return(invisible(NULL))
  }
  if (!drm_julia_dpar_has_ordinary_bar(formula, "mu")) {
    return(invisible(NULL))
  }
  # The #1551 fence targets a BARE ordinary mean bar. A bar whose group has a
  # matching ordinary `sd(<group>)` formula is an admitted SD-regression
  # route: its payload is not the bare bar, and the downstream route gates
  # still decide the exact shape.
  if (drm_julia_ordinary_mean_bars_have_sd(formula, family_type)) {
    return(invisible(NULL))
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} does not yet send a residual-SD label for an ordinary mean {.code (1 | g)} term on {.val {family_type}}.",
    x = "Found a random-effect bar term in the {.code mu} formula.",
    i = "Use native {.code engine = \"tmb\"} for this model. Structured {.fn phylo} / {.fn relmat} / {.fn animal} / {.fn spatial} terms keep their existing routes."
  ))
}

# #1758: Poisson passes the #1551 fence above when every ordinary mean bar
# group has an ordinary `sd(<group>)` entry, and R then sends one
# `sdtarget_<hex>` label block per SD target. The Poisson Julia fitters return
# a single `:sd` block (independent slope) or a `:resd` block (crossed
# intercepts), so two or more targets end in a raw `coef_labels ... unknown
# dpar "sdtarget_<hex>"` Julia error after the fit. One target keeps the
# existing route (the one-hashed-key adapter in julia-coefficient-labels.R).
# This fence refuses two or more ordinary SD targets before Julia starts; it
# changes no fitted route. Remove it once DRModels.jl returns one coefficient
# block per SD target for Poisson.
drm_julia_ordinary_sd_target_labels <- function(formula) {
  labels <- character()
  for (entry in formula$entries) {
    if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) next
    target <- parse_sd_lhs(entry$lhs)
    if (identical(target$fun, "sd") && is.na(target$level) &&
        (is.na(target$target_dpar) || identical(target$target_dpar, "mu"))) {
      labels <- c(labels, deparse1(entry$lhs))
    }
  }
  unique(labels)
}

drm_julia_refuse_poisson_multi_sd_targets <- function(formula, family_type) {
  if (!identical(family_type, "poisson")) {
    return(invisible(NULL))
  }
  labels <- drm_julia_ordinary_sd_target_labels(formula)
  if (length(labels) < 2L) {
    return(invisible(NULL))
  }
  cli::cli_abort(class = "drmTMB_julia_multi_re_sd_unsupported", c(
    "{.code engine = \"julia\"} does not yet fit {.val poisson} with more than one ordinary {.fn sd} target.",
    x = "Found {length(labels)} ordinary {.fn sd} targets: {.code {labels}}.",
    i = "Use native {.code engine = \"tmb\"} for this model. A single {.code sd(<group>) ~ ...} target keeps the existing Julia route."
  ))
}

# #1758: with an ordinary sd() formula and two or more ordinary mean terms
# (crossed groups, or an intercept and an independent slope), the Gaussian and
# Poisson fits in DRM.jl return one SD block while R sends one label block per
# sd() formula, so the label echo stops with a raw Julia error.
drm_julia_refuse_multi_mean_re_sd <- function(formula, family_type) {
  if (!(family_type %in% c("gaussian", "poisson"))) {
    return(invisible(NULL))
  }
  has_sd <- any(vapply(formula$entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs) &&
      identical(parse_sd_lhs(entry$lhs)$fun, "sd") &&
      is.na(parse_sd_lhs(entry$lhs)$level)
  }, logical(1L)))
  if (!has_sd) {
    return(invisible(NULL))
  }
  n_bars <- sum(vapply(formula$entries, function(entry) {
    if (!identical(entry$dpar, "mu") || is.null(entry$rhs)) {
      return(0L)
    }
    sum(vapply(flatten_plus_terms(entry$rhs), is_random_bar_call, logical(1L)))
  }, integer(1L)))
  if (n_bars < 2L) {
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "{.code engine = \"julia\"} cannot fit an {.fn sd} formula together with two or more ordinary random-effect terms in {.code mu} for {.val {family_type}}.",
      i = "Use {.code engine = \"tmb\"} for this model."
    ),
    class = "drmTMB_julia_multi_re_sd_unsupported"
  )
}

# #1567: Gaussian ordinary (1 | g) uses the conditional-components entry,
# which calls DRM.jl without labels = true. A factor fixed effect then
# comes back as "f: b" while drmTMB expects "fb", and the label check
# aborts after the Julia fit. Numeric-only Gaussian (1 | g) still works.
# This fence refuses the broken factor cell before Julia starts.
drm_julia_mu_has_factor_fe <- function(formula, data) {
  vars <- character()
  for (entry in formula$entries) {
    if (!identical(entry$dpar, "mu") || is.null(entry$rhs)) {
      next
    }
    for (term in flatten_plus_terms(entry$rhs)) {
      if (is_random_bar_call(term)) {
        next
      }
      vars <- c(vars, all.vars(term))
    }
  }
  vars <- unique(intersect(vars, names(data)))
  if (length(vars) == 0L) {
    return(FALSE)
  }
  any(vapply(vars, function(nm) {
    x <- data[[nm]]
    is.factor(x) || is.character(x) || is.logical(x)
  }, logical(1L)))
}

drm_julia_refuse_gaussian_ordinary_re_factor_fe <- function(formula, family_type, data) {
  if (!identical(family_type, "gaussian")) {
    return(invisible(NULL))
  }
  if (!drm_julia_dpar_has_ordinary_bar(formula, "mu")) {
    return(invisible(NULL))
  }
  if (!is.data.frame(data) || !drm_julia_mu_has_factor_fe(formula, data)) {
    return(invisible(NULL))
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} does not yet match factor coefficient names for a Gaussian ordinary mean {.code (1 | g)}.",
    x = "Found a factor, character, or logical predictor in the {.code mu} formula.",
    i = "Use native {.code engine = \"tmb\"} for this model. Numeric-only Gaussian {.code (1 | g)} keeps the existing route."
  ))
}

# biv_student scope fence (2026-09-05). `biv_student` is admitted to the Julia
# family registry on the `fe` (fixed-effect) route ONLY, but the A4.G17 fence
# above deliberately EXEMPTS every `biv_*` tag by prefix, so nothing upstream of
# here narrows this family to the shape native `engine = "tmb"` actually fits.
# Measured on this branch before the fence existed, all through
# `drmTMB(..., family = biv_student(), engine = "julia")`:
#   * `sigma1 = ~ z`, `rho12 = ~ z`, `nu = ~ z` and `sigma1 = ~ 0 + z` each FIT
#     through the bridge while native `engine = "tmb"` REFUSES them
#     ("currently allows fixed-effect `mu1`/`mu2` only, with intercept-only
#     `sigma1`, `sigma2`, shared `nu`, and `rho12`"). A shape the native engine
#     refuses has no same-target comparator, so it can carry no parity receipt --
#     admitting it silently is precisely the widening A4.G17 exists to stop.
#   * an ordinary `(1 | g)` bar reached DRM.jl and came back as a raw Julia
#     stack trace through `_split_bivariate_q4_rhs` ("bivariate q=4 structured
#     fits support only `phylo`/`relmat`/`animal`/`spatial(1 | group)` markers,
#     not ordinary random effects") -- a refusal, but an opaque one that names
#     the wrong route.
# Both are refused here, before Julia is started, with the NATIVE wording so the
# two engines answer the same question the same way.
#
# `phylo()` and `relmat()`/`animal()`/`spatial()` are NOT checked here: both are
# already refused upstream with their own pinned messages (measured 2026-09-05:
# "can marshal `phylo()` only for univariate Gaussian, ... or bivariate Gaussian
# (q=4) fits" and "routes `relmat()` / `animal()` / `spatial()` structured terms
# only for univariate Gaussian, Poisson, NB2, or Gamma fits"), and shadowing
# those would move messages this file's siblings pin by name.
drm_julia_biv_student_constant_dpars <- function() {
  c("sigma1", "sigma2", "nu", "rho12")
}

drm_julia_refuse_biv_student_beyond_native <- function(formula, family_type) {
  if (!identical(family_type, "biv_student")) {
    return(invisible(NULL))
  }
  dpars <- vapply(formula$entries, `[[`, character(1L), "dpar")
  offending_bar <- Find(
    function(dpar) drm_julia_dpar_has_ordinary_bar(formula, dpar),
    unique(dpars)
  )
  if (!is.null(offending_bar)) {
    cli::cli_abort(c(
      "{.fn biv_student} currently allows fixed-effect formulas only; random and structured effects are deferred.",
      x = "Found a random-effect bar term in the {.code {offending_bar}} formula.",
      i = "Native {.code engine = \"tmb\"} refuses the same shape, so no same-target parity receipt can cover it; use {.code engine = \"tmb\"} once the native route admits random effects."
    ))
  }
  constant <- drm_julia_biv_student_constant_dpars()
  offending <- Filter(function(dpar) {
    idx <- which(dpars == dpar)
    length(idx) == 1L &&
      !drm_julia_rhs_is_intercept_only(formula$entries[[idx]]$rhs)
  }, constant)
  if (length(offending) > 0L) {
    cli::cli_abort(c(
      "{.fn biv_student} currently allows fixed-effect {.code mu1}/{.code mu2} only, with intercept-only {.code sigma1}, {.code sigma2}, shared {.code nu}, and {.code rho12}.",
      x = "Non-intercept formula on {.val {offending}}.",
      i = "Random or structured effects, {.fn meta_V}, offsets, and sigma/nu/rho predictors are deferred on {.code engine = \"julia\"} exactly as they are on {.code engine = \"tmb\"}."
    ))
  }
  invisible(NULL)
}

# Night question 14: DRM.jl refuses two ordinary-GLMM constructs only AFTER
# the engine boots, with its own `ArgumentError`/`error()` forwarded through
# callr -- verified live at DRM.jl 77513aa0 (`src/gaussian_core.jl:611-698`)
# fitting both formulas below through `drmTMB(..., engine = "julia")`
# directly:
#   (i)  `method = "REML"` with a `sigma`-side random intercept, e.g.
#        `bf(y ~ x, sigma ~ (1 | g))`:
#        "ArgumentError: drm: method = :REML is currently implemented only
#        for the fixed-effect Gaussian location-scale model and for a single
#        Gaussian mean random intercept `(1 | g)` (no random slopes, no
#        random effect on sigma, no structured / phylo / meta terms). Use
#        method = :ML (the default) for those models."
#   (ii) a random intercept on `sigma` alongside one on `mu`, e.g.
#        `bf(y ~ x + (1 | g), sigma ~ (1 | g))` or `sigma ~ (1 | h)`,
#        REGARDLESS of method:
#        "a random effect on `sigma` must be the only random structure (the
#        mean must be fixed effects)"
# DRM.jl's own gaussian_core.jl checks (i) before (ii) (the `method ===
# :REML` branch runs before the `!isempty(sigma_re)` branch), so the R-side
# precondition below mirrors that order: REML wins when both would apply.
# Refusing here -- before Julia is even started (`env -u DRM_JL_PATH`
# proves this in the unit tests) -- turns an opaque Julia stack trace into a
# drmTMB condition naming the limitation and the alternative.
drm_julia_check_ordinary_sigma_ranef_route_limits <- function(
  formula,
  family_type,
  REML
) {
  if (!identical(family_type, "gaussian")) {
    return(invisible(NULL))
  }
  if (!drm_julia_dpar_has_ordinary_bar(formula, "sigma")) {
    return(invisible(NULL))
  }
  if (isTRUE(REML)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support {.code method = \"REML\"} with a random intercept on {.code sigma}.",
      i = "DRM.jl's REML route is implemented only for the fixed-effect Gaussian location-scale model, or a single mean random intercept with NO random effect on sigma. Use {.code REML = FALSE} for this bridge cell, or native {.code engine = \"tmb\"} for a sigma-side REML random effect."
    ))
  }
  if (drm_julia_dpar_has_ordinary_bar(formula, "mu")) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} does not support a random intercept on {.code sigma} together with a random effect on {.code mu}.",
      i = "DRM.jl requires a sigma random effect to be the only random structure in the model (the mean side must stay fixed effects). Drop the mu random effect, or use native {.code engine = \"tmb\"} for this combination."
    ))
  }
  invisible(NULL)
}

# Which cells the DRM.jl bridge can genuinely fit by REML.
#
# WIDENED 2026-09-04 for Poisson, on MEASUREMENT rather than on report (#1152).
# DRM.jl #624 rewrote its univariate refusal to ENUMERATE what it restricts, and
# that list named two Poisson cells this gate refused. A docstring is the
# engine's claim about itself, so each was verified with DRM.jl #625's oracle --
# request REML, read back `estim_method` from the fit -- at pin e0a65f96b:
#
#   poisson_random_intercept  estim_method=REML  ml=-123.1282  reml=-128.6623
#   poisson_phylo_intercept   estim_method=REML  ml= -74.6002  reml= -79.3865
#
# Both report :REML and carry a reml_loglik several units from the ML value, so
# the restriction is real rather than a relabelled ML fit. Before this, both
# raised (since #1149 refuses instead of silently downgrading) even though the
# engine could fit them.
#
# WIDENED AGAIN 2026-09-05 for the bivariate structured q=2 cell that #624 also
# names. This gate used to carry a "NOT widened" note for that cell: drmTMB
# refused the shape earlier for an unrelated reason ("currently supports one
# `phylo()` term"), so the REML question never arose and the engine's word was
# the only evidence available. The shape now routes, and each admitted provider
# carries a live same-target receipt against `engine = "tmb"` REML, so the note
# is replaced by the measurement it asked for. See
# `drm_julia_biv_q2_reml_providers()` below for the measured set and for why
# `animal` stays out.

# TRUE when `dpar` is present exactly once and its right-hand side is a bare
# intercept with no structured marker -- the `sigma1 = ~1, sigma2 = ~1,
# rho12 = ~1` shape the residual-only bivariate REML receipt covers.
drm_julia_biv_intercept_only_dpar <- function(formula, dpar) {
  entries <- Filter(function(e) identical(e$dpar, dpar), formula$entries)
  if (length(entries) != 1L) {
    return(FALSE)
  }
  entry <- entries[[1L]]
  if (length(entry$structured) > 0L) {
    return(FALSE)
  }
  rhs <- entry$rhs
  is.numeric(rhs) && length(rhs) == 1L && identical(as.numeric(rhs), 1)
}

# WIDENED 2026-09-05 for the residual-only bivariate Gaussian cell (drmTMB #1142
# / DRM.jl #624), on MEASUREMENT: DRM.jl now fits
#   bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1)
# by `method = :REML`, integrating beta_mu1/beta_mu2 out of the Gaussian
# likelihood under the row-wise 2x2 residual covariance -- the SAME set native
# TMB marginalises for this cell (`drm_apply_estimator_spec()`:
# `tmb_random_names = c("beta_mu1", "beta_mu2")`), on the SAME normalised
# Patterson-Thompson convention. Verified same-target against
# `engine = "tmb", REML = TRUE` on the committed fixture, not taken on the
# engine's word: see
# docs/dev-log/evidence/julia-r-parity/reml/reml-biv-residual-receipt.md.
#
# The predicate is deliberately NO WIDER than that receipt. It requires all five
# bivariate dpars, no structured marker anywhere (a phylo/relmat/animal/spatial
# marker routes to the q=2 / q=4 engines instead, and q=2 stays refused), no
# `meta_V()` (that route marginalises nothing and DRM.jl refuses REML on it
# permanently), no ordinary random bar, and intercept-only `sigma1`, `sigma2`
# and `rho12`. DRM.jl's closed form does extend to covariate-carrying
# sigma/rho designs, but nothing here has measured that, so those keep refusing.
drm_julia_biv_residual_reml_supported <- function(formula) {
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(FALSE)
  }
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  if (!setequal(dpars, c("mu1", "mu2", "sigma1", "sigma2", "rho12"))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(e) length(e$structured) > 0L, logical(1L)))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(e) {
    formula_contains_call(e$rhs, "meta_V") ||
      formula_contains_call(e$rhs, "meta_known_V") ||
      formula_contains_call(e$rhs, "offset")
  }, logical(1L)))) {
    return(FALSE)
  }
  if (any(vapply(entries, function(e) {
    any(vapply(flatten_plus_terms(e$rhs), is_random_bar_call, logical(1L)))
  }, logical(1L)))) {
    return(FALSE)
  }
  all(vapply(
    c("sigma1", "sigma2", "rho12"),
    function(d) drm_julia_biv_intercept_only_dpar(formula, d),
    logical(1L)
  ))
}

# Which cells the DRM.jl bridge can genuinely fit by REML.
#
# WIDENED 2026-09-04 for Poisson, on MEASUREMENT rather than on report (#1152).
# DRM.jl #624 rewrote its univariate refusal to ENUMERATE what it restricts, and
# that list named two Poisson cells this gate refused. A docstring is the
# engine's claim about itself, so each was verified with DRM.jl #625's oracle --
# request REML, read back `estim_method` from the fit -- at pin e0a65f96b:
#
#   poisson_random_intercept  estim_method=REML  ml=-123.1282  reml=-128.6623
#   poisson_phylo_intercept   estim_method=REML  ml= -74.6002  reml= -79.3865
#
# Both report :REML and carry a reml_loglik several units from the ML value, so
# the restriction is real rather than a relabelled ML fit. Before this, both
# raised (since #1149 refuses instead of silently downgrading) even though the
# engine could fit them.
#
# NOT widened: the bivariate structured q=2 cell that #624 also names. It was
# NOT verified -- drmTMB refuses that shape earlier, and for an unrelated
# reason ("currently supports one `phylo()` term"), so the REML question never
# arises. Widening it here would be widening on the engine's word alone, which
# is the thing this comment exists to avoid.
#
# WIDENED 2026-09-05 for the MEAN-ONLY phylogenetic Gaussian cell
# `bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1)` -- DRM.jl #624 item
# (c), the cell whose refusal this gate used to mirror. DRM.jl now fits it by
# `drm(...; method = :REML)` on the sparse location-only spine, restricting the
# SAME set native TMB restricts (`beta_mu` plus the phylo field) with the SAME
# Patterson-Thompson constant. Verified with #625's estim_method oracle rather
# than on the engine's word: the fit reports estim_method = REML and a
# reml_loglik several units from its ml_loglik, and the receipt in
# docs/dev-log/evidence/julia-r-parity/reml/reml-phylo-mean-receipt.md matches
# native `engine = "tmb"` REML on the same draw.
#
# The admission is scoped to EXACTLY the shape DRM.jl's sparse route serves,
# because everything adjacent to it still refuses inside the engine and would
# surface as a raw Julia stack trace rather than a drmTMB refusal:
#   * `sigma` must be intercept-only -- a `sigma ~ x` predictor sends DRM.jl to
#     its DENSE structured fitter, which has no REML objective;
#   * no ordinary `(1 | g)` bar on `mu` or `sigma` alongside the phylo term;
#   * no sd() submodel and no sigma-side phylo (those are the older branches
#     above, which stay exactly as they were).
drm_julia_reml_phylo_mean_only <- function(formula) {
  structured <- unlist(
    lapply(formula$entries, function(entry) entry$structured),
    recursive = FALSE
  )
  if (length(structured) != 1L) {
    return(FALSE)
  }
  if (!identical(structured[[1L]]$type, "phylo") ||
    !identical(structured[[1L]]$dpar, "mu")) {
    return(FALSE)
  }
  sigma_entry <- Filter(
    function(entry) identical(entry$dpar, "sigma"),
    formula$entries
  )
  if (length(sigma_entry) != 1L) {
    return(FALSE)
  }
  sigma_terms <- flatten_plus_terms(sigma_entry[[1L]]$rhs)
  sigma_intercept_only <- length(sigma_terms) == 1L &&
    identical(deparse(sigma_terms[[1L]]), "1")
  sigma_intercept_only &&
    !drm_julia_dpar_has_ordinary_bar(formula, "mu") &&
    !drm_julia_dpar_has_ordinary_bar(formula, "sigma")
}

drm_julia_reml_supported <- function(formula, family_type) {
  has_phylo <- drm_julia_has_phylo_term(formula)
  sigma_phylo <- drm_julia_has_sigma_phylo_term(formula)
  has_sd <- drm_julia_has_sd_term(formula)
  # Scoped by the terms this file can actually detect: no sigma-side phylo, no
  # sd() submodel. There is no random-slope predicate here, so this admits a
  # Poisson random SLOPE too, which was NOT among the two shapes measured. That
  # residual width is deliberate and safe ONLY because of the engine-authority
  # cross-check below: if DRM.jl restricts nothing on such a cell, the fit now
  # ABORTS rather than being labelled REML. Narrow this the moment a slope
  # predicate exists.
  poisson_reml <- identical(family_type, "poisson") &&
    !isTRUE(sigma_phylo) &&
    !isTRUE(has_sd)
  phylo_mean_only_reml <- identical(family_type, "gaussian") &&
    isTRUE(has_phylo) &&
    !isTRUE(sigma_phylo) &&
    !isTRUE(has_sd) &&
    isTRUE(drm_julia_reml_phylo_mean_only(formula))
  (identical(family_type, "gaussian") &&
    (!isTRUE(has_phylo) || isTRUE(sigma_phylo) || isTRUE(has_sd))) ||
    isTRUE(phylo_mean_only_reml) ||
    isTRUE(poisson_reml) ||
    (identical(family_type, "biv_gaussian") &&
      (identical(drm_julia_biv_phylo_dimension(formula), "q4") ||
        drm_julia_biv_q2_reml_supported(formula) ||
        isTRUE(drm_julia_biv_residual_reml_supported(formula))))
}

# Bivariate q = 2 structured MEAN markers (matching intercept markers on `mu1`
# and `mu2` only, intercept-only sigma1/sigma2/rho12) that DRM.jl fits by
# Patterson-Thompson restricted likelihood: `src/reml_q2.jl`, dispatched from
# `src/gaussian_bivariate.jl` `_fit_bivariate_q2_structured()`
# (`method === :REML` -> `fit_coevolution_q2_reml`). DRM.jl's own q=2 marker
# allow-list is `(:phylo, :relmat, :animal)` (`_bivariate_q4_marker()`), and
# drmTMB's bridge rewrites a q2 `spatial()` marker to `relmat` + `K` before the
# call (`drm_julia_biv_known_structured_payload()`), so `spatial` reaches that
# same engine route.
#
# WIDENED 2026-09-05 on MEASUREMENT, not on the engine's word. Each provider
# below was fitted live through `engine = "julia"` with `REML = TRUE` at DRM.jl
# pin 430ef64cc and compared against `engine = "tmb"` `REML = TRUE` on the same
# fixture; the receipt is
# docs/dev-log/evidence/julia-r-parity/reml/biv-q2-bridge-receipt.md.
#
# `animal` is DELIBERATELY EXCLUDED even though DRM.jl fits it. Native
# `engine = "tmb"` still REFUSES bivariate animal q2 REML
# (`drm_validate_reml_spec_biv()` -> `drm_reml_admits_biv_exact_q2_intercept()`
# admits only the phylo, spatial and supplied-K relmat providers), measured in
# this run: "The relatedness exception ... supplied precision `Q`, animal,
# slopes, q4+, and scale-side bivariate relmat REML routes remain deferred."
# With no native REML fit there is no same-target comparator, so admitting
# animal here would widen on the engine's word alone -- the exact thing the
# Poisson comment above exists to prevent. drmTMB PR #1200 adds the native
# route; widen this list in the leaf that MEASURES that receipt, not before.
drm_julia_biv_q2_reml_providers <- function() {
  c("phylo", "relmat", "spatial")
}

# TRUE when `formula` is a bivariate q = 2 structured mean-marker shape whose
# provider is in `drm_julia_biv_q2_reml_providers()`. Covers BOTH bridge routes
# into DRM.jl's q=2 cell: the phylo route (which reaches the main
# `drmTMB_julia_bridge()` payload, because `drm_julia_has_structured_term()`
# excludes `phylo`) and the known-covariance route (relmat / animal / spatial,
# which reaches `drmTMB_julia_biv_known_structured_bridge()`). Shape checks
# beyond the marker layout are left to the two payload builders and to DRM.jl,
# which already refuse a non-intercept marker, a mismatched mu1/mu2 fixed-effect
# design, or a predictor-dependent sigma1/sigma2/rho12.
drm_julia_biv_q2_reml_supported <- function(formula) {
  providers <- drm_julia_biv_q2_reml_providers()
  if (identical(drm_julia_biv_phylo_dimension(formula), "q2")) {
    return("phylo" %in% providers)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 2L) {
    return(FALSE)
  }
  dpars <- vapply(terms, `[[`, character(1L), "dpar")
  if (!setequal(dpars, c("mu1", "mu2"))) {
    return(FALSE)
  }
  type <- unique(vapply(terms, `[[`, character(1L), "type"))
  length(type) == 1L && type %in% providers
}

drm_julia_reml_cell_label <- function(formula, family_type) {
  if (!family_type %in% c("gaussian", "biv_gaussian")) {
    return(paste0("non-Gaussian (", family_type, ")"))
  }
  if (identical(family_type, "biv_gaussian")) {
    return("bivariate Gaussian")
  }
  if (drm_julia_has_phylo_term(formula) && !drm_julia_has_sd_term(formula)) {
    return("mean-only phylogenetic Gaussian")
  }
  "Gaussian"
}

# A7 (2026-09-05, DRM.jl #467 / #609): the level SET and level ORDER behind a
# coded column must survive the bridge, not only its contrast scheme. Two
# shapes reach Julia as a design R never built, and the contrast comparison
# above sees neither, because both engines agree on the coding RULE and
# disagree only about the levels it is applied to. Both were measured through
# drmTMB on 2026-09-05 against the pinned DRM.jl 430ef64cc, with the
# marshalled columns probed directly from the live Julia session:
#
# (1) A FACTOR level that no row uses. `model.matrix()` gives every declared
#     level a column, including an all-zero one. The factor crosses as a
#     `CategoricalVector` whose pool KEEPS that level (probed: pool
#     `["a", "b", "c", "zz"]`), but DRM.jl's schema codes only the levels it
#     OBSERVES, so it builds one column fewer. Measured: `y ~ gempty` with
#     `levels = c("a", "b", "c", "zz")` gave DRM.jl
#     `["(Intercept)", "gempty: b", "gempty: c"]` against R's four names and
#     aborted inside Julia with a raw count error ("the R side must send
#     exactly one name per column") naming neither the column nor the fix.
#
# (2) A CHARACTER column whose level order is not code-point order. R builds
#     levels with `sort()` under the session collation (`LC_COLLATE`), so
#     `c("a", "B", "c")` gives levels a, B, c and codes against "a". A
#     character column crosses as a plain `Vector{String}` -- no pool, no
#     order -- and DRM.jl sorts it by code point, giving levels B, a, c and
#     coding against "B". Same column COUNT, different baseline. Measured on
#     the pin: identical coefficient names, `max|coef diff| = 0.1785`, and no
#     error at all. `factor(<character column>)` is the same hazard: the
#     bridge materialises the ORIGINAL values and sorts those.
#     A FACTOR COLUMN is immune -- its level order crosses intact in the
#     `CategoricalVector` pool (probed for `levels = c("c", "b", "a")`) --
#     which is why the advice below is to declare the factor in R.
#
# DRM.jl's own `_bridge_check_coef_labels_fidelity` refuses (2) on DRM.jl
# main, and that stays the second line of defence for a disagreement the R
# data cannot show. It is not in every build drmTMB is asked to drive (it is
# absent from the pin above), and a refusal that exists only downstream still
# lets an older engine report the wrong parameter under the right name. This
# guard refuses both shapes here, before Julia starts, naming the column, the
# two level orders, and the fix.
#
# `data` is the same row-ordered, column-subset frame the payload marshals,
# so the source column read here is the one that reaches Julia.
drm_julia_predicted_julia_levels <- function(src) {
  # The level order DRM.jl will build for a column, by marshalled type.
  # Logical columns stay CONTINUOUS in Julia (the same 0/1 column, rendered
  # `<col>TRUE`) and are deliberately not compared here.
  if (is.logical(src)) {
    return(NULL)
  }
  values <- src[!is.na(src)]
  if (is.factor(src)) {
    # Crosses as a `CategoricalVector`: pool order, observed levels only.
    return(levels(droplevels(values)))
  }
  if (is.character(src)) {
    # Crosses as a plain `Vector{String}`, which Julia sorts by code point.
    # R's radix method sorts character vectors in the C locale, i.e. the same
    # byte order (verified against the marshalled column on 2026-09-05).
    return(sort(unique(values), method = "radix"))
  }
  if (is.numeric(src)) {
    # `factor(<numeric>)`: the bridge materialises the ORIGINAL values, so
    # Julia sorts them numerically -- exactly R's own `factor()` order.
    return(as.character(sort(unique(values))))
  }
  NULL
}

drm_julia_check_factor_level_fidelity <- function(mf, coded, dpar, data) {
  for (nm in names(mf)[coded]) {
    col <- mf[[nm]]
    if (is.logical(col)) next
    # The source column DRM.jl will read: the model-frame column name is
    # either a bare column or a `factor(<column>)` call the bridge
    # materialises from the ORIGINAL values.
    inner <- sub("^factor\\((.*)\\)$", "\\1", nm)
    src <- if (nm %in% names(data)) {
      data[[nm]]
    } else if (!identical(inner, nm) && inner %in% names(data)) {
      data[[inner]]
    } else {
      NULL
    }
    if (is.null(src)) next
    r_levels <- levels(if (is.factor(col)) col else factor(col))
    # An unused level is checked against the MODEL FRAME, not `data`: R codes
    # every declared level, so a level left empty by the rows `model.frame()`
    # kept still gets an all-zero column here while DRM.jl -- reading the full
    # marshalled column -- builds a non-zero one under the same name.
    if (is.factor(col)) {
      unused <- r_levels[tabulate(as.integer(col), nbins = length(r_levels)) == 0L]
      if (length(unused) > 0L) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} cannot reproduce R's design for the {.code {dpar}} formula: {.val {nm}} declares {length(unused)} factor level{?s} that no row uses.",
          "*" = "unused level{?s}: {.val {unused}}",
          x = "R's {.fn model.matrix} gives an unused level an all-zero column; DRM.jl codes only the levels it observes, so the two engines would build different designs.",
          i = "Drop the unused levels before fitting ({.code data <- droplevels(data)}), or use {.code engine = \"tmb\"}."
        ))
      }
    }
    julia_levels <- drm_julia_predicted_julia_levels(src)
    if (is.null(julia_levels)) next
    if (identical(r_levels, julia_levels)) next
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cannot reproduce R's design for the {.code {dpar}} formula: {.val {nm}} would be coded against a different baseline level.",
      "*" = "R orders its levels {.val {r_levels}} and codes against {.val {r_levels[[1L]]}}.",
      "*" = "DRM.jl orders them {.val {julia_levels}} and codes against {.val {julia_levels[[1L]]}}.",
      x = "The two engines would then fit different designs, and could report different coefficients under identical names.",
      i = "Declare the level order in R before fitting -- store the column as {.code factor(x, levels = c(...))} in {.arg data} -- because a factor column's level order crosses the bridge intact; or use {.code engine = \"tmb\"}."
    ))
  }
  invisible(NULL)
}

# Base-R public coefficient-name labels drmTMB sends alongside the payload,
# one character vector per dpar, in `model.matrix()` column order (design 258
# S7's `coef_labels` field). The right-hand side is reduced to its
# FIXED-EFFECT-ONLY part with `drm_strip_structured_terms()` (R#4145) --
# the SAME reduction `drm_julia_predict_design()` (R#4108) already applies at
# predict time, so the producer and predict() build the design from one
# definition, not two. `drm_strip_structured_terms()` drops structured
# markers (`phylo()`, `spatial()`, `relmat()`, `animal()`), lme4-style random
# bars (`(1 | g)`, `(1 + x | g)`, matched via `is_random_bar_call()` on the
# CALL, not the dpar name -- a bare `1 | g` is not itself a `phylo`/`sd`
# marker and was previously fed straight to `model.matrix()`, which
# misparses `|` as the logical-OR operator and fabricates a column such as
# `"1 | gTRUE"`; Rose S9 attack A2b), and known-covariance `meta_V()`/
# `meta_known_V()` markers -- leaving only the population-level fixed-effect
# terms `model.matrix()` would show a native TMB fit. A dpar the bridge
# supports (`julia_bridge_supported_dpars()`) is labelled EVEN WHEN its
# formula carries a structured term (a phylo mean block gets its fixed
# columns labelled, not exempted -- Rose S9 attack A2): the check this feeds
# must see every fixed-effect dpar the engine returns (design 258 S7.3). A
# dpar the bridge does not support (e.g. an `sd(group)`/`sd_phylo(group)`
# location-scale-scale grouping formula, whose dpar NAME itself has that
# shape) is still excluded up front, and a dpar is omitted from the result
# only when building its (already-reduced) model matrix errors. `data` is the
# SAME row-ordered, column-subset data the rest of the payload marshals, so
# factor levels/contrasts match what DRM.jl receives.
drm_julia_bridge_payload_coef_labels <- function(formula, data, env, family_type = NULL) {
  # N1 repair (2026-09-03, Rose adversarial pass, attack 2b): symmetric to
  # `drm_julia_bridge_default_dpar_labels()` ADDING a default `sigma` label
  # for families DRM.jl fits one for, a user-WRITTEN `sigma` formula on a
  # `drm_julia_dispersionless_families()` family (poisson, binomial -- no free
  # dispersion parameter) must be refused, not silently sent: DRM.jl has no
  # `sigma` block to attach the label to, so sending one aborts at the echo
  # with a confusing DRM.jl-attributed message
  # (`coef_labels supplies names for unknown dpar "sigma"; the model has
  # dpars: mu`) instead of naming the actual problem. The native TMB engine
  # already refuses this formula outright for the SAME reason
  # (`drmTMB(bf(y ~ x, sigma ~ 1), poisson())` -> "Poisson models only
  # support `mu` and optional `zi`. Unsupported parameter: \"sigma\".",
  # verified live) -- refusing here, not silently dropping the formula, keeps
  # `engine = "julia"` consistent with that refusal rather than fitting a
  # different model than the one the user wrote (the "silently ignored"
  # failure mode this codebase's doctrine forbids).
  if (!is.null(family_type) && family_type %in% drm_julia_dispersionless_families()) {
    dpars_present <- vapply(formula$entries, `[[`, character(1L), "dpar")
    if ("sigma" %in% dpars_present) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} does not support a {.code sigma} formula for a {.val {family_type}} model.",
        i = "{.val {family_type}} has no dispersion parameter to fit -- drop the {.code sigma} formula; the native {.code engine = \"tmb\"} path refuses the same formula for the same reason."
      ))
    }
  }
  labels <- list()
  sd_entries <- Filter(function(candidate) {
    !is.null(candidate$lhs) && is_random_scale_lhs(candidate$lhs)
  }, formula$entries)
  disambiguate_sd_targets <- length(sd_entries) > 1L
  for (entry in formula$entries) {
    dpar <- entry$dpar
    # A location-scale-scale `sd(group)`/`sd_phylo(group)` dpar (design 258's
    # own `julia_bridge_supported_dpars()` deliberately omits these: the
    # group name varies per call, so they cannot be enumerated as a fixed
    # string list) is DRM.jl's own separate `sd_phylo` block -- confirmed
    # empirically fitting the lss-tip-identity fixture before this addition
    # ("coef_labels is missing an entry for dpar "sd_phylo""), and
    # confirmed by inspecting `entry$dpar` directly: it is the literal
    # string `"sd_phylo(<group>)"` (or `"sd(<group>)"`), so the canonical
    # DRM.jl block key is simply everything before the first `(` --
    # matching the SAME `"sd_phylo"` prefix `drm_julia_bridge_blocks()`
    # already treats as one canonical block elsewhere in this file. Its
    # RHS (e.g. `~z`) is an ordinary formula RHS, so the SAME
    # strip-structured-terms + `model.matrix()` reduction below applies
    # unchanged once the dpar/key split is done.
    sd_target <- if (!is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)) {
      parse_sd_lhs(entry$lhs)
    } else {
      NULL
    }
    is_sd_dpar <- !is.null(sd_target)
    if (!(dpar %in% julia_bridge_supported_dpars()) && !is_sd_dpar) next
    label_key <- if (is_sd_dpar) {
      if (family_type %in% c("beta", "cumulative_logit") ||
          (identical(family_type, "binomial") &&
            drm_julia_binomial_phylo_ordinary_sd_route_admitted(
              formula
            )) ||
          (identical(family_type, "binomial") &&
            drm_julia_binomial_phylo_interaction_sd_route_admitted(
              formula, data = data
            )) ||
          (identical(family_type, "binomial") &&
            drm_julia_binomial_relmat_sd_route_admitted(formula)) ||
          (identical(family_type, "poisson") &&
            drm_julia_poisson_relmat_sd_slope_route_admitted(formula)) ||
          (identical(family_type, "gaussian") &&
            drm_julia_gaussian_structured_sd_slope_route_admitted(formula)) ||
          (identical(family_type, "gamma") &&
            drm_julia_gamma_structured_sd_slope_route_admitted(formula)) ||
          (identical(family_type, "nbinom2") &&
            drm_julia_nbinom2_structured_sd_slope_route_admitted(formula)) ||
          (identical(family_type, "gamma") &&
            drm_julia_gamma_sigma_sd_route_admitted(formula, data = data)) ||
          (identical(family_type, "nbinom2") &&
            drm_julia_negbin2_sigma_sd_route_admitted(formula, data = data)) ||
          (identical(family_type, "beta_binomial") &&
            drm_julia_beta_binomial_sigma_sd_route_admitted(
              formula, data = data
            )) ||
          (identical(family_type, "student") &&
            drm_julia_student_scalar_sd_route_admitted(formula)) ||
          (identical(family_type, "gaussian") &&
            drm_julia_gaussian_scalar_sd_route_admitted(
              formula, data = data
            )) ||
          (identical(family_type, "skew_normal") &&
            drm_julia_skew_normal_scalar_sd_route_admitted(
              formula, data = data
            )) ||
          (identical(family_type, "truncated_nbinom2") &&
            (drm_julia_truncated_nbinom2_scalar_sd_route_admitted(
              formula, data = data
            ) || drm_julia_hurdle_nbinom2_scalar_sd_route_admitted(
              formula, data = data
            )))) {
        # These single-target SD fitters expose a canonical `sd` block, even
        # when the R formula explicitly selects an intercept or slope.
        if (identical(family_type, "binomial") &&
            drm_julia_binomial_phylo_ordinary_sd_route_admitted(
              formula
            )) {
          if (identical(sd_target$level, "phylogenetic")) {
            "sd_phylo"
          } else {
            "sd"
          }
        } else {
          "sd"
        }
      } else if (disambiguate_sd_targets) {
        drm_julia_sd_target_block(sd_target, disambiguate = TRUE)
      } else if (
        identical(sd_target$fun, "sd") && is.na(sd_target$level) &&
          all(is.na(c(
            sd_target$target_dpar, sd_target$target_coef,
            sd_target$target_block
          )))
      ) {
        ordinary_sd_entries <- Filter(function(candidate) {
          !is.null(candidate$lhs) && is_random_scale_lhs(candidate$lhs) &&
            identical(parse_sd_lhs(candidate$lhs)$fun, "sd") &&
            is.na(parse_sd_lhs(candidate$lhs)$level)
        }, formula$entries)
        # DRM.jl exposes one unselected ordinary SD formula through its stable
        # `sd` block. Explicit target selectors, including a single selected
        # coefficient, use the hashed internal target key sent by the Julia
        # fitter; otherwise its coefficient-label echo rejects the payload.
        if (length(ordinary_sd_entries) == 1L) "sd" else
          drm_julia_sd_target_block(sd_target)
      } else if (sd_target$fun %in% c("sd", "sd_phylo") &&
               identical(sd_target$level, "phylogenetic")) {
      # Julia's phylogenetic route keeps the public block name `sd_phylo`;
      # DRM.jl's bridge aliases that single target to its internal `sd` block.
      "sd_phylo"
      } else {
      # Other structured q1 SD routes (animal, relmat, spatial) are fitted in
      # DRM.jl's `sd` block. Selected coefficients retain their descriptor key.
      drm_julia_sd_target_block(sd_target)
      }
    } else {
      dpar
    }
    rhs <- drm_strip_structured_terms(entry$rhs)
    f <- stats::as.formula(paste("~", deparse1(rhs)), env = env)
    mf <- tryCatch(stats::model.frame(f, data = data), error = function(e) NULL)
    if (is.null(mf)) next
    # A6 (2026-09-05, design 258): the names built below are only as good as
    # the DESIGN they label. DRM.jl codes every factor with treatment
    # contrasts against its first level, so when R would code a factor
    # differently -- an ordered factor (contr.poly), an explicit `contrasts`
    # attribute (e.g. contr.sum), or a non-default options("contrasts") --
    # both engines return coefficients under IDENTICAL names for DIFFERENT
    # parameters, and nothing downstream can tell (measured at DRM.jl
    # 430ef64cc: ordered factor max|coef diff| = 1.180, contr.sum 1.757,
    # names identical, no error). Compare R's actual design against the
    # treatment-coded design of the same model frame and refuse up front,
    # naming the columns, before Julia starts. DRM.jl's own coef_labels
    # fidelity check (`_bridge_check_coef_labels_fidelity`) is the second
    # line of defence, for a disagreement the R data cannot show -- e.g. a
    # character column whose locale-collated R level order is not Julia's
    # codepoint order.
    coded <- vapply(
      mf,
      function(col) is.factor(col) || is.character(col) || is.logical(col),
      logical(1L)
    )
    if (any(coded)) {
      tt <- stats::terms(mf)
      treat <- stats::setNames(
        as.list(rep("contr.treatment", sum(coded))),
        names(mf)[coded]
      )
      X_actual <- tryCatch(stats::model.matrix(tt, mf), error = function(e) NULL)
      X_treat <- tryCatch(
        suppressWarnings(stats::model.matrix(tt, mf, contrasts.arg = treat)),
        error = function(e) NULL
      )
      if (
        !is.null(X_actual) && !is.null(X_treat) &&
          !isTRUE(all.equal(X_actual, X_treat, check.attributes = FALSE))
      ) {
        why <- vapply(names(mf)[coded], function(nm) {
          col <- mf[[nm]]
          if (is.ordered(col)) {
            "an ordered factor (R codes it with contr.poly)"
          } else if (!is.null(attr(col, "contrasts"))) {
            "a factor with an explicit `contrasts` attribute"
          } else {
            NA_character_
          }
        }, character(1L))
        if (all(is.na(why))) {
          why[] <- sprintf(
            "coded with options(\"contrasts\") = \"%s\"",
            as.character(getOption("contrasts"))[[1L]]
          )
        }
        why <- why[!is.na(why)]
        detail <- paste0(names(why), ": ", why)
        names(detail) <- rep_len("*", length(detail))
        cli::cli_abort(c(
          "{.code engine = \"julia\"} fits every factor with treatment contrasts ({.fn contr.treatment}: dummy columns against the first level), but R would code the {.code {dpar}} formula's design differently:",
          detail,
          x = "The two engines would then return different coefficients under identical names.",
          i = "Refit with plain treatment-coded factors ({.code factor(x, levels = ...)} with {.code ordered = FALSE}, no {.code contrasts} attribute, default {.code options(\"contrasts\")}), or use {.code engine = \"tmb\"}."
        ))
      }
      drm_julia_check_factor_level_fidelity(mf, coded, dpar, data)
    }
    cols <- tryCatch(
      colnames(stats::model.matrix(stats::terms(mf), mf)),
      error = function(e) NULL
    )
    if (!is.null(cols)) {
      # `as.list()`, not the bare character vector: JuliaCall auto-unboxes a
      # length-1 R atomic vector to a Julia SCALAR (a bare `String`, not a
      # 1-element `Vector{String}`) crossing this boundary. DRM.jl's
      # coef_labels echo-check iterates/measures `length()` on whatever it
      # receives, so a scalar String silently iterates by CHARACTER --
      # "(Intercept)" (11 chars) was read back as 11 names, not 1 --
      # surfacing as "the R side must send exactly one name per column" for
      # every intercept-only (or any single-coefficient) dpar. Verified
      # empirically (JuliaCall::julia_call probe) before this fix; multi-
      # column dpars were unaffected (a length>1 R vector already crosses as
      # a proper Julia array). `as.list()` forces every dpar's labels to
      # cross as an array regardless of length; the R-side reader
      # (`drm_julia_bridge_check_coef_labels()`, `R/julia-coefficient-labels.R`)
      # already calls `as.character()` on this field, so both a plain
      # character vector and a list of single strings round-trip identically
      # there -- this is a marshalling-only fix, not a schema change.
      labels[[label_key]] <- cols
    }
  }
  # The bivariate q=4 phylogenetic REML/ML route (all four axes -- mu1, mu2,
  # sigma1, sigma2 -- sharing one `phylo()` term) reports a FIFTH block,
  # `phylocov`, that has no `formula$entries` counterpart at all: it is the
  # 4x4 among-axis covariance's 10 log-Cholesky entries (`Sigma_a:Lij`,
  # lower-triangular, column-major -- the SAME naming/ordering convention
  # `drm_julia_phylocov_matrix()` already reads back from DRM.jl elsewhere in
  # this file). DRM.jl's coef_labels echo-check (added between DRM.jl main @
  # e4647333 and @ 77513aa0) validates EVERY block it fits, not only the
  # formula-driven ones, so a q4 fit with no `phylocov` entry here now aborts
  # ("coef_labels is missing an entry for dpar "phylocov"") -- confirmed
  # empirically fitting the committed `biv-q4-phylo-reml` fixture before this
  # addition. `julia_bridge_supported_dpars()` deliberately has no `phylocov`
  # entry (it is not a user-facing distributional parameter formula could
  # ever name), so this block is built by name here rather than through the
  # per-entry loop above.
  # N9 (2026-09-03): the SAME `phylocov` block also appears on the q=2
  # bivariate phylo route (mu1/mu2 sharing one `phylo()` term, no sigma-side
  # phylo axis) -- confirmed empirically fitting `DRM.drm_bridge` directly on
  # the `gaussian_q2_mu1_mu2_phylo_residual_correlation` target
  # (`tests/testthat/test-julia-tmb-parity.R`'s `drm_parity_fit_q2_phylo`):
  # `coef_names` ends in "phylocov_Sigma_a:L11/L21/L22", the SAME
  # lower-triangular q=2 convention `drm_julia_phylocov_block_labels(2L)`
  # already generates for the known-structured (relmat/animal/spatial) q2
  # route above -- this is the SAME block, a different route reaching it (a
  # direct `phylo()` marker on mu1/mu2, not `drm_julia_collect_structured_terms()`).
  if (identical(drm_julia_biv_phylo_dimension(formula), "q4")) {
    labels[["phylocov"]] <- drm_julia_phylocov_block_labels(4L)
  } else if (identical(drm_julia_biv_phylo_dimension(formula), "q2")) {
    labels[["phylocov"]] <- drm_julia_phylocov_block_labels(2L)
  }
  # Two more routes report a block with no `formula$entries` counterpart,
  # discovered EMPIRICALLY the same way as `phylocov` above (N1, 2026-09-03,
  # DRM.jl 77513aa0): `drm_julia_collect_structured_terms()` (R#4971) finds
  # the relmat()/animal()/spatial() markers these two routes require --
  # orthogonal to the phylo case just above, which uses a different marker
  # type and never reaches here.
  structured_terms <- drm_julia_collect_structured_terms(formula)
  sd_entries <- Filter(function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, formula$entries)
  sd_matches_structured_term <- function(term) {
    any(vapply(sd_entries, function(entry) {
      target <- parse_sd_lhs(entry$lhs)
      coefficient_matches <- if (is.na(target$target_coef)) {
        length(term$coef_names) == 1L
      } else {
        target$target_coef %in% term$coef_names
      }
      block_matches <- is.na(target$target_block) ||
        identical(target$target_block, term$covariance_label)
      !is.na(target$level) && identical(target$level, term$type) &&
        identical(target$group, term$group) && coefficient_matches &&
        block_matches &&
        (is.na(target$target_dpar) || identical(target$target_dpar, term$dpar))
    }, logical(1L)))
  }
  if (length(structured_terms) == 1L && identical(structured_terms[[1L]]$dpar, "mu") &&
      !drm_julia_binomial_animal_sd_slope_route_admitted(formula) &&
      !drm_julia_binomial_relmat_sd_route_admitted(formula) &&
      !drm_julia_binomial_relmat_iid_sd_route_admitted(formula) &&
      !(identical(family_type, "poisson") &&
          drm_julia_poisson_relmat_sd_slope_route_admitted(formula)) &&
      !(identical(family_type, "gamma") &&
          drm_julia_gamma_structured_sd_slope_route_admitted(formula)) &&
      !(identical(family_type, "nbinom2") &&
          drm_julia_nbinom2_structured_sd_slope_route_admitted(formula)) &&
      !sd_matches_structured_term(structured_terms[[1L]])) {
    # `drm_julia_structured_payload()` (R#5290): the univariate general-
    # covariance sparse-Laplace route names its single random-effect SD
    # coefficient "resd_<group>" -- verified by fitting
    # `DRM.drm_bridge(formula = "y ~ x + relmat(1 | g)", ...)` directly: the
    # returned `coef_names` end in `"resd_g"`, and the echo aborts
    # `coef_labels is missing an entry for dpar "resd"` when only mu/sigma are
    # supplied. This name is DRM.jl's own synthetic label, not a base-R
    # spelling -- there is nothing to translate, only to echo back unchanged,
    # so it is excluded from the base-R-name comparison in
    # `drm_julia_bridge_check_coef_labels()` by the existing "resd_" variance-
    # component prefix.
    labels[["resd"]] <- structured_terms[[1L]]$group
  } else if (
    length(structured_terms) == 2L &&
      setequal(
        vapply(structured_terms, `[[`, character(1L), "dpar"),
        c("mu1", "mu2")
      )
  ) {
    # `drm_julia_biv_known_structured_payload()` (R#5054): the bivariate q=2
    # known-structured route shares one relmat()/animal()/spatial() term
    # between mu1 and mu2, and DRM.jl reports its 2x2 among-axis covariance as
    # a `phylocov` block -- SAME convention as the q4 phylogenetic case above
    # (verified fitting `DRM.drm_bridge` on a `biv_gaussian` fit with matching
    # `relmat(1 | g)` terms on mu1/mu2: `coef_names` ends in
    # "phylocov_Sigma_a:L11/L21/L22", and the echo demands exactly those three
    # names under dpar "phylocov").
    labels[["phylocov"]] <- drm_julia_phylocov_block_labels(2L)
  }
  # N1 repair (2026-09-03, Rose adversarial pass, "the WORST" refutation): a
  # UNIVARIATE `phylo(1 | group)` random intercept -- the base bridge's
  # flagship phylogenetic route -- reports a `resd_<group>` block with no
  # `formula$entries` counterpart, the SAME synthetic-name convention as the
  # relmat/animal/spatial `resd` block above, but `phylo` is deliberately
  # excluded from `drm_julia_collect_structured_terms()`
  # (`drm_julia_structured_marker_types()` gates ROUTING, not this block
  # detection) so it was never reached. Verified empirically fitting
  # `DRM.drm_bridge` directly on `y ~ x + phylo(1 | species, tree = tr)`
  # (gaussian, sigma left default OR `sigma ~ x`): `coef_names` ends in
  # `"resd_species"` either way. This broke EVERY univariate phylo fit on
  # ALREADY-MERGED main (not only this arc's new routes) whenever
  # `options$coef_labels` was supplied.
  #
  # This is SKIPPED for bivariate q2/q4 phylo formulas
  # (`drm_julia_biv_phylo_dimension()` non-NA): those routes report the
  # random-effect covariance through the `phylocov` block instead, and
  # sending an unwanted `resd` label would itself abort the echo ("supplies
  # names for unknown dpar") -- the SAME class of neighbour hole as the
  # dispersionless-family `sigma` fix above, just in the other direction.
  #
  # It is also SKIPPED for a phylo group that ALSO carries a coupled
  # `sd(group)`/`sd_phylo(group)` location-scale-scale dpar (the LSS route):
  # verified empirically that DRM.jl reports the group's random-effect
  # covariance through the `sd_phylo`/`sd` block INSTEAD in that shape --
  # no separate `resd` block appears (the committed `lss-tip-identity`
  # fixture, which pairs a mean-side `phylo(1 | species)` term with
  # `sd_phylo(species) ~ z`, already passed the echo before this repair).
  #
  # Restricted to a bare random-effect phylo term on `mu` -- originally only
  # a random-INTERCEPT (`term$coef_names == "(Intercept)"`), matching the
  # SAME restriction `drm_julia_structured_payload()` already applies to
  # relmat/animal/spatial terms. N9 (2026-09-03) widens this to a correlated
  # random-SLOPE phylo term too (`phylo(1 + x | g)`): confirmed empirically
  # fitting `DRM.drm_bridge` directly on `y ~ phylo(1 + x | species, tree =
  # tree)` (the Gamma cluster in `tests/testthat/test-julia-slope-nongaussian.R`)
  # that DRM.jl's sparse-Laplace GLMM route reports EXACTLY ONE `resd_<group>`
  # coefficient regardless of how many random-effect columns the term has
  # (`coef_names` ends in `"resd_species"`, "1 fixed-effect columns" per the
  # echo's own count) -- there is no separate intercept/slope SD split to
  # label, so the SAME single-group-name rule below already covers it once
  # the `coef_names == "(Intercept)"` restriction is dropped.
  #
  # A `sigma`-side (or other non-`mu`) phylo random-INTERCEPT term (the
  # "sigma-phylo REML" cluster, `drm_julia_locscale_phylo_families()`) is a
  # DIFFERENT shape, confirmed empirically fitting `DRM.drm_bridge` directly
  # on `sigma ~ phylo(1 | species, tree = tree)`: `coef_names` ends in
  # `"resd_sigma_species:sd_sigma"`, i.e. a dpar-QUALIFIED block key
  # (`"resd_<dpar>"`) with a COMPOUND term name (`"<group>:sd_<dpar>"`, not
  # the bare group). Restricted to a random-INTERCEPT term
  # (`term$coef_names == "(Intercept)"`) -- a non-`mu` random-SLOPE phylo term
  # is a separate shape again, not measured here, and left alone rather than
  # guessed at.
  #
  # A THIRD shape when the SAME group carries a bare-intercept phylo() term
  # on BOTH mu and the other dpar (DRM.jl's "phylo_locscale" mode,
  # `drm_julia_phylo_payload()`'s `locscale_mode`). For Gaussian the bridge
  # asks for the coupled route (`phylo_coupled = TRUE` in
  # `drm_julia_bridge_options()`) under ML and REML, which reports ONE 2x2
  # residual-correlation block, `coef_names` ending in `"recov_species:L11"`,
  # `"...L22"`, `"...L21"` -- a diag-then-offdiag order, NOT `phylocov`'s
  # lower-triangular column-major order -- under dpar key `"recov"`. Other
  # families report TWO dpar-qualified blocks, `"resd_mu"` (compound term
  # `"<group>:sd_mu"`) and `"resd_<dpar>"` (compound term
  # `"<group>:sd_<dpar>"`): the bare `mu` group is qualified here too, unlike
  # the mu-only (no coupled sigma term) case above.
  if (is.na(drm_julia_biv_phylo_dimension(formula))) {
    phylo_terms <- Filter(
      function(term) identical(term$type, "phylo"),
      unlist(
        lapply(formula$entries, function(entry) entry$structured),
        recursive = FALSE
      )
    )
    entry_dpars <- vapply(formula$entries, `[[`, character(1L), "dpar")
    is_lss_dpar <- grepl("^sd(_phylo)?\\([^()]+\\)$", entry_dpars)
    lss_groups <- sub("^sd(_phylo)?\\(([^()]+)\\)$", "\\2", entry_dpars[is_lss_dpar])
    mu_phylo_terms <- Filter(function(term) identical(term$dpar, "mu"), phylo_terms)
    mu_ri_groups <- unique(vapply(
      Filter(function(term) identical(term$coef_names, "(Intercept)"), mu_phylo_terms),
      `[[`, character(1L), "group"
    ))
    mu_slope_groups <- unique(vapply(
      Filter(function(term) !identical(term$coef_names, "(Intercept)"), mu_phylo_terms),
      `[[`, character(1L), "group"
    ))

    other_phylo_terms <- Filter(
      function(term) {
        !identical(term$dpar, "mu") && identical(term$coef_names, "(Intercept)")
      },
      phylo_terms
    )
    coupled_groups <- character()
    for (term in other_phylo_terms) {
      if (term$group %in% mu_ri_groups) {
        coupled_groups <- c(coupled_groups, term$group)
        if (identical(family_type, "gaussian")) {
          labels[["recov"]] <- drm_julia_recov_block_labels(term$group)
        } else {
          labels[["resd_mu"]] <- paste0(term$group, ":sd_mu")
          labels[[paste0("resd_", term$dpar)]] <- paste0(term$group, ":sd_", term$dpar)
        }
      } else if (!(term$group %in% lss_groups)) {
        labels[[paste0("resd_", term$dpar)]] <- paste0(term$group, ":sd_", term$dpar)
      }
    }

    excluded_groups <- union(lss_groups, coupled_groups)
    for (group in setdiff(union(mu_ri_groups, mu_slope_groups), excluded_groups)) {
      labels[["resd"]] <- group
    }
  }
  # N10 (2026-09-03): a NON-`mu` dpar carrying a bare, ORDINARY (non-phylo,
  # non-structured) random-intercept term `(1 | g)` -- e.g. `sigma ~ (1 | g)`
  # -- reaches DRM.jl's ordinary sparse-Laplace GLMM route directly:
  # `drm_julia_formula_entry()` only strips the phylo tree and rewrites
  # `meta_V()`, it does NOT strip lme4-style bars, so the unstripped term
  # crosses the bridge as literal `"sigma ~ (1 | g)"` text and DRM.jl parses
  # it itself. Confirmed empirically fitting `drmTMB_drm_bridge` directly
  # against DRM.jl 77513aa0 on `("y ~ x", "sigma ~ (1 | g)")`: `coef_names`
  # ends in `"resd_g_logsigma"` -- a BARE `"resd"` block key (unlike the
  # phylo sigma-side case's dpar-qualified `"resd_sigma"`, S7.8 above), whose
  # ONE label is a single compound term, UNDERSCORE-joined (not
  # `drm_julia_recov_block_labels()`'s colon convention):
  # `"<group>_<DRM.jl's own internal dpar name>"`, where DRM.jl's internal
  # name for `sigma` is `"logsigma"` (its log-link working scale). Verified
  # supplying `resd = list("g_logsigma")` reproduces `"resd_g_logsigma"`
  # exactly and the fit proceeds (`coef_label_contract ==
  # "bridge_formula_labels_v1"`, no echo error).
  #
  # Two neighbouring shapes were probed live and found to be DRM.jl-side
  # REFUSALS, not labelling gaps, so they are explicitly left uncovered: a
  # formula with an ordinary random term on BOTH `mu` and a non-`mu` dpar
  # (same group, or two different groups) aborts DRM.jl's own solver with "a
  # random effect on `sigma` must be the only random structure (the mean
  # must be fixed effects)" regardless of what `coef_labels` supplies --
  # confirmed fitting `("y ~ x + (1 | g)", "sigma ~ (1 | g)")` and
  # `("y ~ x + (1 | g)", "sigma ~ (1 | h)")` directly, both refused before
  # any coef_labels check is even reached. Nothing added here changes that
  # refusal; it is a DRM.jl-side limitation, not addressed by this repair.
  #
  # Restricted to `sigma` (the only non-`mu` univariate dpar measured here --
  # `mu1`/`mu2`/`sigma1`/`sigma2`/`rho12` are bivariate names, a different
  # code path not reached by this check) and to one ordinary random intercept
  # or independent numeric slope. Correlated blocks and random effects on
  # another non-`mu` dpar such as `nu` remain outside the measured route.
  sd_dispersion_route <- (
    identical(family_type, "beta_binomial") &&
      drm_julia_beta_binomial_sigma_sd_route_admitted(formula, data = data)
  ) || (
    identical(family_type, "gamma") &&
      drm_julia_gamma_sigma_sd_route_admitted(formula, data = data)
  ) || (
    identical(family_type, "nbinom2") &&
      drm_julia_negbin2_sigma_sd_route_admitted(formula, data = data)
  )
  ordinary_resd <- if (sd_dispersion_route) {
    list()
  } else {
    drm_julia_ordinary_nonmu_resd_map(formula)
  }
  if (length(ordinary_resd) > 0L) {
    labels[["resd"]] <- names(ordinary_resd)[[1L]]
  }
  # #1756: Gaussian `(1 | g) + (0 + x | g)` (same group, independent slope)
  # reaches DRM.jl's multi-component route, which reports two SD coordinates,
  # `resd_g` and `resd_g:x`. Echo them so the label check does not abort.
  same_group_ind <- drm_julia_gaussian_same_group_ind_resd_labels(formula, family_type)
  if (!is.null(same_group_ind)) labels[["resd"]] <- same_group_ind
  ordinary_binomial_recov <- drm_julia_ordinary_binomial_recov_label(
    formula = formula,
    family_type = family_type
  )
  if (!is.null(ordinary_binomial_recov)) {
    labels[["recov"]] <- ordinary_binomial_recov
  }
  if (!is.null(family_type)) {
    labels <- drm_julia_bridge_default_dpar_labels(labels, formula, family_type)
  }
  if (identical(family_type, "cumulative_logit")) labels <- drm_julia_cumulative_logit_coef_labels(labels, formula, data)
  labels
}

# N10 follow-up (2026-09-03): the SAME ordinary (non-phylo, non-structured)
# random-INTERCEPT detection `drm_julia_bridge_payload_coef_labels()` uses to
# label a non-mu dpar's bare `resd` block (design 258 S7.8 addendum) is also
# needed by `drm_julia_structured_parameters()` to FILE the fitted SD under
# the right dpar: `entry$structured` has no record for this shape at all
# (the SAME "not even recorded" gap S7.1 already notes for a mu-side bar),
# so without this a bare `resd_<group>_<internal-name>` coefficient always
# fell back to that function's `dpar <- "mu"` default, even though the
# random effect is on `sigma`. Shared here so both call sites agree on
# exactly one detection. Returns a named list keyed by the Julia SUFFIX
# (`"<group>_<internal-name>"`, e.g. `"g_logsigma"` -- everything after the
# bare `"resd_"` prefix), each value `list(dpar, label)`; `label` matches
# `format_random_mu_label()`'s own `"(1 | <group>)"` spelling
# (`R/drmTMB.R`), the SAME name the native TMB engine's `sdpars$sigma` uses
# for this construct, so a Julia fit's `sdpars` names the same random-effect
# term identically to a TMB fit of the same formula.
# #1756: SD labels DRM.jl uses for a Gaussian mu `(1 | g) + (0 + x | g)`:
# the intercept component is `g`, the slope component `g:x`. NULL otherwise.
drm_julia_gaussian_same_group_ind_resd_labels <- function(formula, family_type) {
  spec <- drm_julia_conditional_gaussian_components_spec(
    formula, family_type, allow_same_group = TRUE
  )
  if (is.null(spec) || length(spec$components) < 2L) return(NULL)
  comps <- spec$components
  groups <- vapply(comps, `[[`, character(1L), "group")
  if (!anyDuplicated(groups)) return(NULL)
  # DRM.jl qualifies only slope components on a repeated group.
  vapply(comps, function(cmp) {
    if (identical(cmp$loading_source, "(Intercept)") || sum(groups == cmp$group) == 1L) {
      cmp$group
    } else paste0(cmp$group, ":", cmp$loading_source)
  }, character(1L))
}

drm_julia_ordinary_nonmu_resd_map <- function(formula) {
  ordinary_nonmu_dpar_names <- c(sigma = "logsigma")
  map <- list()
  for (entry in formula$entries) {
    if (!entry$dpar %in% names(ordinary_nonmu_dpar_names)) next
    bars <- Filter(is_random_bar_call, flatten_plus_terms(entry$rhs))
    if (length(bars) != 1L) next
    bar <- strip_parens(bars[[1L]])
    lhs <- strip_parens(bar[[2L]])
    group <- strip_parens(bar[[3L]])
    if (!identical(lhs, 1) || !is.name(group)) next
    group <- as.character(group)
    suffix <- paste0(group, "_", ordinary_nonmu_dpar_names[[entry$dpar]])
    map[[suffix]] <- list(dpar = entry$dpar, label = paste0("(1 | ", group, ")"))
  }
  map
}

# DRM.jl reports ordinary Binomial correlation coordinates in `recov`. Supply
# the exact coefficient suffixes expected by the bridge echo for the
# intercept-plus-slopes block's row-major partial-correlation coordinates.
drm_julia_ordinary_binomial_recov_label <- function(formula, family_type) {
  if (!identical(family_type, "binomial")) return(NULL)
  mu_entries <- Filter(
    function(entry) identical(entry$dpar, "mu"),
    formula$entries
  )
  if (length(mu_entries) != 1L) return(NULL)
  random_terms <- extract_random_mu_terms(mu_entries[[1L]]$rhs, "mu")$terms
  structured_terms <- mu_entries[[1L]]$structured
  if (length(random_terms) == 0L && length(structured_terms) == 1L) {
    term <- structured_terms[[1L]]
    # The labelled Binomial animal q2 form `animal(1 + x | p | id)` estimates
    # the correlation between its intercept and slope. DRM.jl reports this as
    # `recov_<group>` with the same label convention as an ordinary correlated
    # (1 + x | g) block. The unlabelled form has independent fields and no
    # `recov` block, so it gets no label (DRModels.jl#1401).
    if (identical(term$type, "animal") &&
        !is.null(term$covariance_label) &&
        length(term$coef_names) == 2L &&
        identical(term$coef_names[[1L]], "(Intercept)") &&
        length(term$variables) == 1L &&
        identical(term$coef_names[[2L]], term$variables[[1L]])) {
      return(paste0(term$group, ":atanh_rho"))
    }
    return(NULL)
  }
  if (length(random_terms) != 1L) return(NULL)
  term <- random_terms[[1L]]
  if (!is.null(term$covariance_label)) {
    return(NULL)
  }
  if (identical(term$type, "correlated_slope") &&
      length(term$variables) == 1L) {
    return(paste0(term$group, ":atanh_rho"))
  }
  if (identical(term$type, "correlated_block") &&
      length(term$coef_names) >= 3L &&
      length(term$variables) == length(term$coef_names) - 1L &&
      identical(term$coef_names[[1L]], "(Intercept)")) {
    q <- length(term$coef_names)
    suffixes <- character()
    for (i in seq.int(2L, q)) {
      for (j in seq_len(i - 1L)) {
        conditioning <- if (j == 1L) {
          ""
        } else {
          paste0("_given_", paste(seq_len(j - 1L), collapse = "_"))
        }
        suffixes <- c(suffixes, paste0(
          "atanh_partial_rho_", i, j, conditioning
        ))
      }
    }
    return(paste0(term$group, ":", suffixes))
  }
  NULL
}

# DRM.jl fits certain dispersion/shape dpars even when the R formula never
# names them -- a bare `bf(mu = y ~ x)` Gaussian fit still has a `sigma`
# block, defaulting to an intercept-only design, the SAME `~1` default
# `default_dpar_entry()` (R/drmTMB.R) inserts for the native TMB engine's own
# family spec builders (`default_dpar_entry("sigma", quote(1))`, etc.) without
# ever touching `formula$entries` itself. DRM.jl's coef_labels echo (S7.5)
# demands an entry for EVERY block it fits, not only the ones a formula
# names, so an unlabelled default aborts "coef_labels is missing an entry for
# dpar ...". Discovered EMPIRICALLY (N1, 2026-09-03) fitting a bare
# `y ~ x` through `DRM.drm_bridge` directly at DRM.jl 77513aa0 for every
# family this bridge admits (`drm_julia_family_tag()`): gaussian, lognormal,
# beta, nbinom2, gamma all report a "sigma_(Intercept)" coefficient; student
# ALSO reports "nu_(Intercept)"; biv_gaussian reports
# "sigma1_(Intercept)"/"sigma2_(Intercept)"/"rho12_(Intercept)"; poisson and
# binomial report neither (no free dispersion parameter to fit) -- this pairs
# with `drm_julia_dispersionless_families()` below, the SAME two-family list
# `drm_julia_xfam_sigma()` already uses elsewhere in this file. This default
# is always the intercept-only design (`model.matrix(~1, data)`), so a single
# literal `"(Intercept)"` label is correct without building a formula.
drm_julia_bridge_default_dpar_labels <- function(labels, formula, family_type) {
  present <- vapply(formula$entries, `[[`, character(1L), "dpar")
  add_default <- function(dpar) {
    if (!(dpar %in% present) && is.null(labels[[dpar]])) {
      labels[[dpar]] <<- "(Intercept)"
    }
  }
  # A4-INTEGRATION (2026-09-05, G1/G2/G3): every dpar a family declares
  # NATIVELY beyond mu/sigma also needs a default label -- not only student's
  # `nu` (the only case this function handled before). Read the extra dpars
  # off the family's OWN constructor (`fam$dpars`, R/family.R) rather than
  # hand-listing them here, so a short formula form native TMB accepts (e.g.
  # bare `bf(y ~ x)`) also fits through `engine = "julia"` for tweedie/
  # skew_normal (`nu`) and zero_one_beta (`zoi`, `coi`) -- previously these
  # aborted at DRM.jl's echo with `coef_labels is missing an entry for dpar
  # "nu"` (or "zoi"/"coi") because only `sigma` was defaulted.
  extra_native_dpars <- function(ft) {
    # These family types come from a base-R `family()` object (R/drmTMB.R
    # `drm_family_type()`), not one of this package's own `drm_family`
    # constructors, so there is no same-named function to introspect and
    # nothing beyond mu/sigma to add.
    base_r_mapped <- c("gaussian", "gamma", "poisson", "binomial")
    if (ft %in% base_r_mapped) return(character(0L))
    ctor <- tryCatch(get(ft, mode = "function"), error = function(e) NULL)
    if (is.null(ctor)) return(character(0L))
    fam <- tryCatch(ctor(), error = function(e) NULL)
    if (!inherits(fam, "drm_family") || is.null(fam$dpars)) return(character(0L))
    setdiff(fam$dpars, c("mu", "sigma"))
  }
  # BIVARIATE families, ONE rule (2026-09-06). biv_gaussian, biv_lognormal and
  # biv_student each had a near-identical branch here; #1216 and #1217 added the
  # last two independently, and the integration dropped biv_student's, which put a
  # spurious scalar `sigma` label on every biv_student payload. Collapsed into one
  # rule so a fourth bivariate family cannot repeat it.
  #
  # Dispatch is on the family's OWN declared dpars, never on the `biv_` NAME
  # PREFIX: R/julia-family-registry.R records that prefix inference is exactly how
  # a bivariate family once inherited a scope exemption it had not earned, and that
  # mistake is not worth repeating in a different file.
  #
  # mu1/mu2 are excluded because they come from the formula; everything else the
  # family declares needs a default label or DRM.jl's echo aborts. That reproduces
  # all three previous branches exactly: {sigma1,sigma2,rho12} for the two Gaussian
  # -shaped ones, and those plus the shared `nu` for biv_student.
  bivariate_dpars <- function(ft) {
    ctor <- tryCatch(get(ft, mode = "function"), error = function(e) NULL)
    if (is.null(ctor)) return(character(0L))
    fam <- tryCatch(ctor(), error = function(e) NULL)
    if (!inherits(fam, "drm_family") || is.null(fam$dpars)) return(character(0L))
    if (!all(c("mu1", "mu2") %in% fam$dpars)) return(character(0L))
    setdiff(fam$dpars, c("mu1", "mu2"))
  }
  biv <- bivariate_dpars(family_type)
  if (length(biv)) {
    for (dpar in biv) add_default(dpar)
  } else if (!(family_type %in% drm_julia_dispersionless_families())) {
    add_default("sigma")
    for (dpar in extra_native_dpars(family_type)) add_default(dpar)
  }
  # G16 (Rose, #1169 adversarial pass): a dpar formula shape that native
  # drmTMB REFUSES but `engine = "julia"` fits (measured: tweedie's `nu` is
  # native-restricted to intercept-only, R/drmTMB.R "currently supports only
  # intercept-only nu ~ 1", while DRM.jl fits `nu ~ z`, logLik -462.2769307,
  # no native comparator) must not pass silently. Refusing outright was
  # rejected on usability (never take a working capability away); silence was
  # rejected on honesty. ONE informational message, fired only for this
  # measured shape: an explicit, non-intercept-only `nu` formula on tweedie.
  if (identical(family_type, "tweedie")) {
    nu_entry <- Find(function(e) identical(e$dpar, "nu"), formula$entries)
    if (!is.null(nu_entry) && !identical(deparse(nu_entry$rhs), "1")) {
      cli::cli_inform(c(
        "i" = paste0(
          "engine = \"julia\" fitted nu ~ ", deparse(nu_entry$rhs),
          "; the TMB engine refuses this shape (tweedie currently supports ",
          "only intercept-only nu ~ 1), so it has no cross-engine receipt."
        )
      ))
    }
  }
  labels
}

# Families with no free dispersion/shape parameter for
# `drm_julia_bridge_default_dpar_labels()` to default -- the SAME list
# `drm_julia_xfam_sigma()` already uses for the cross-family route.
drm_julia_dispersionless_families <- function() {
  drm_julia_registry_families("dispersionless")
}

# Lower-triangular, column-major `Sigma_a:L<row><col>` labels for a q x q
# among-axis covariance's log-Cholesky entries -- the naming/ordering
# convention `drm_julia_phylocov_matrix()` reads back from DRM.jl, shared by
# the q4 phylogenetic route and the q2 known-structured route above.
drm_julia_phylocov_block_labels <- function(q) {
  names <- character()
  for (col in seq_len(q)) {
    for (rw in col:q) {
      names <- c(names, sprintf("Sigma_a:L%d%d", rw, col))
    }
  }
  names
}

# `<group>:L11`/`<group>:L22`/`<group>:L21` labels for the coupled mu+sigma
# phylo location-scale route's 2x2 mu/sigma-axis residual-correlation block
# (dpar key "recov", ML and REML) -- diag-then-offdiag order,
# confirmed empirically against DRM.jl 77513aa0 (N9, 2026-09-03) and
# deliberately NOT `drm_julia_phylocov_block_labels()`'s lower-triangular
# column-major order (that convention orders `Sigma_a:L11/L21/L22`; this one
# is `recov_<group>:L11/L22/L21`). Only q=2 is reachable through this route
# (exactly one mu axis and one sigma axis share the group), so this helper
# does not generalise to q like `drm_julia_phylocov_block_labels()` does.
drm_julia_recov_block_labels <- function(group) {
  c(paste0(group, ":L11"), paste0(group, ":L22"), paste0(group, ":L21"))
}

# Objective-At-A-Point, DRM.jl bridge counterpart (#575 follow-up; A4/A5,
# 2026-09-02). `objective_at()` (R/objective-at.R) evaluates the NATIVE TMB
# objective at a supplied point on the public start-label vocabulary; that
# vocabulary does not yet reach biv_gaussian's `rho12` fixed effect or the
# q4 phylo covariance block (log_sd_phylo/theta_phylo), so this is a SEPARATE,
# narrower diagnostic reached by qualified internal name, not an extension of
# objective_at() and not a public verb. It rebuilds DRM.jl's q4 REML problem
# from a Julia-engine q4-phylo REML fit's OWN stored bridge payload (the same
# formula/data/tree/options that produced the fit -- `fit$bridge_payload`, see
# `drmTMB_julia_bridge()`) and evaluates DRM.jl's `reml_objective_at` at a
# supplied point, exactly mirroring the by-hand manoeuvre in
# `docs/dev-log/evidence/julia-r-parity/ayumi-target/2026-09-01-matched-q4/
# warmstart_575.jl`.
#
# Read-only diagnostic: it selects nothing, fits nothing, and does not mutate
# `fit`. `beta` is only an inner-Newton warm start for the profiled-out
# beta_mu1/beta_mu2/beta_sigma1/beta_sigma2 (DRM.jl's `fit_q4_reml`/
# `reml_objective_at` re-profile them at the supplied point regardless of the
# warm start supplied); `rho12` and `Lambda` are the actual evaluation point
# (`phi` in DRM.jl's phi = (beta_rho, lc) parameterisation).
drm_julia_reml_objective_at <- function(fit, beta, Lambda, rho12 = NULL) {
  if (!inherits(fit, "drmTMB_julia")) {
    cli::cli_abort(c(
      "{.fn drm_julia_reml_objective_at} requires a {.code engine = \"julia\"} fit.",
      i = "This diagnostic evaluates DRM.jl's own REML objective and has no meaning for a {.code engine = \"tmb\"} fit; use {.fn objective_at} for native TMB fits."
    ))
  }
  if (
    !identical(fit$model$model_type, "biv_gaussian") ||
      !identical(drm_julia_biv_phylo_dimension(fit$formula), "q4") ||
      !isTRUE(fit$effective_REML)
  ) {
    cli::cli_abort(c(
      "{.fn drm_julia_reml_objective_at} only supports a bivariate q=4 phylogenetic REML bridge fit.",
      i = "{.arg fit} must come from {.code drmTMB(bf(mu1 = ..., mu2 = ..., sigma1 = ..., sigma2 = ..., rho12 = ...), biv_gaussian(), ..., engine = \"julia\", REML = TRUE)} with a shared {.fn phylo} term on all four axes."
    ))
  }
  if (
    !is.matrix(Lambda) ||
      !is.numeric(Lambda) ||
      nrow(Lambda) != 4L ||
      ncol(Lambda) != 4L ||
      !isSymmetric(unname(Lambda), tol = 1e-6)
  ) {
    cli::cli_abort(
      "{.arg Lambda} must be a 4x4 symmetric numeric matrix (the phylo q4 among-axis covariance, axis order mu1, mu2, sigma1, sigma2)."
    )
  }
  required_beta <- c("beta_mu1", "beta_mu2", "beta_sigma1", "beta_sigma2")
  if (!is.list(beta) || !all(required_beta %in% names(beta))) {
    cli::cli_abort(
      "{.arg beta} must be a named list with elements {.val {required_beta}} (inner-Newton warm starts on the TMB coefficient scale)."
    )
  }
  if (is.null(rho12)) {
    rho12 <- unname(fit$coef_vector[["rho12_(Intercept)"]])
    if (is.na(rho12)) {
      cli::cli_abort(
        "{.arg rho12} was not supplied and {.arg fit} has no {.val rho12_(Intercept)} coefficient to default to."
      )
    }
  }
  if (!is.numeric(rho12) || length(rho12) != 1L || !is.finite(rho12)) {
    cli::cli_abort("{.arg rho12} must be a single finite number.")
  }

  payload <- fit$bridge_payload
  if (is.null(payload)) {
    cli::cli_abort(
      "{.arg fit} has no stored bridge payload; refit with a current {.pkg drmTMB} build."
    )
  }
  has_phylo <- drm_julia_has_phylo_term(fit$formula)
  family_tag <- drm_julia_family_tag(fit$model$model_type, has_phylo = has_phylo)

  drm_julia_setup()
  # Calls DRM.jl's SUPPORTED, exported `drm_bridge_objective_at` (DRM.jl#590,
  # `src/bridge.jl`, landed e4647333, verified at DRM.jl main @ 77513aa0)
  # directly -- no R-registered Julia glue, no qualified private-name access.
  # `beta`/`Lambda`/`rho12` are the outer evaluation point (DRM.jl's
  # Lambda/rho12 -> phi via `pack_phi`, Julia-side); `formula`/`family`/
  # `data`/`tree`/`options` are exactly the payload `drm_bridge` itself takes.
  result <- JuliaCall::julia_call(
    "drmTMB_backend.drm_bridge_objective_at",
    payload$formula,
    family_tag,
    as.list(payload$data),
    payload$tree,
    if (length(payload$options) == 0L) NULL else payload$options,
    Lambda = unname(Lambda),
    rho12 = as.numeric(rho12),
    beta = list(
      mu1 = as.numeric(beta$beta_mu1),
      mu2 = as.numeric(beta$beta_mu2),
      sigma1 = as.numeric(beta$beta_sigma1),
      sigma2 = as.numeric(beta$beta_sigma2)
    )
  )
  if (!identical(result[["contract"]], "bridge_objective_at_v1")) {
    cli::cli_abort(c(
      "{.code drm_bridge_objective_at} returned an unrecognised contract tag.",
      i = "Expected {.val bridge_objective_at_v1}; got {.val {result[['contract']]}}. The DRM.jl-side return shape may have changed incompatibly."
    ))
  }
  list(
    reml_loglik = as.numeric(result[["reml_loglik"]]),
    raw_reml_ll = as.numeric(result[["raw_reml_ll"]]),
    converged = isTRUE(result[["converged_inner"]])
  )
}

# Families whose DRM.jl `drm()` method accepts `marginal = :Laplace` on an
# ordinary mean `(1 | g)` with an `sd(g)` formula (DRM.jl ordinary_laplace.jl,
# binomial_sd_regression.jl, tweedie.jl, student.jl). Routes with no Julia
# Laplace option (beta_binomial, cumulative_logit, hurdle/zero-inflated and
# the other families) are not listed and keep their current behaviour.
drm_julia_ordinary_laplace_families <- function() {
  c("poisson", "nbinom2", "gamma", "beta", "binomial", "student", "tweedie")
}

# TRUE when the bridge should send `marginal = "Laplace"`: ML, one of the
# families above, exactly one ordinary mean intercept bar `(1 | g)` whose group
# has the one ordinary `sd(g, ...)` entry, only fixed-effect `sigma` / `nu`
# entries besides, and no offset. Every other shape returns FALSE, so DRM.jl
# keeps its default integrator there rather than refusing the call. DRM.jl's
# binomial Laplace route is logit-only, so other links return FALSE (#2299).
drm_julia_ordinary_laplace_admitted <- function(formula, family_type, method,
                                                link = NULL) {
  if (identical(family_type, "binomial") &&
      isTRUE(link %in% c("probit", "cloglog"))) {
    return(FALSE)
  }
  if (!identical(method, "ML") ||
      !(family_type %in% drm_julia_ordinary_laplace_families())) {
    return(FALSE)
  }
  sd_groups <- character()
  for (entry in formula$entries) {
    if (any(all.names(entry$rhs) == "offset")) {
      return(FALSE)
    }
    if (identical(entry$dpar, "mu")) {
      next
    }
    if (!is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)) {
      target <- parse_sd_lhs(entry$lhs)
      ordinary <- identical(target$fun, "sd") && is.na(target$level) &&
        (is.na(target$target_dpar) || identical(target$target_dpar, "mu"))
      if (!ordinary) {
        return(FALSE)
      }
      sd_groups <- c(sd_groups, target$group)
      next
    }
    if (!(entry$dpar %in% c("sigma", "nu")) ||
        any(vapply(flatten_plus_terms(entry$rhs), is_random_bar_call, logical(1L)))) {
      return(FALSE)
    }
  }
  mu <- Filter(function(entry) identical(entry$dpar, "mu"), formula$entries)
  if (length(mu) != 1L || length(sd_groups) != 1L) {
    return(FALSE)
  }
  terms <- extract_random_mu_terms(mu[[1L]]$rhs, "mu")$terms
  length(terms) == 1L &&
    identical(terms[[1L]]$type, "intercept") &&
    identical(terms[[1L]]$group, sd_groups)
}

drm_julia_bridge_sigma <- function(sigma) {
  if (is.list(sigma) && identical(names(sigma), "trials")) {
    return(list())
  }
  sigma
}

drm_julia_bridge_payload <- function(
  formula,
  family_type,
  data,
  env,
  method = "ML",
  control_overrides = list(),
  link = NULL
) {
  phylo_payload <- drm_julia_phylo_payload(
    formula = formula,
    family_type = family_type,
    data = data,
    env = env
  )
  formula_spec <- drm_julia_formula_spec(formula, phylo_payload = phylo_payload)
  data_out <- drm_julia_bridge_data(
    data = data,
    formula = formula,
    phylo_payload = phylo_payload
  )
  if (!is.null(phylo_payload)) {
    data_out <- data_out[phylo_payload$row_order, , drop = FALSE]
    data_out[[phylo_payload$group]] <- as.character(
      data_out[[phylo_payload$group]]
    )
  }
  coef_labels <- drm_julia_bridge_payload_coef_labels(
    formula = formula,
    data = data_out,
    env = env,
    family_type = family_type
  )
  if (identical(family_type, "cumulative_logit")) data_out <- drm_julia_cumulative_logit_bridge_data(data_out, formula)
  options <- drm_julia_bridge_options(
    phylo_payload,
    method = method,
    control_overrides = control_overrides
  )
  # SHINICHI-1846-1117 (P6a option 3): on an ordinary mean `(1 | g)` with its
  # `sd(g)` formula, native drmTMB integrates the group effect by the Laplace
  # approximation while DRM.jl defaults to adaptive quadrature, so the two
  # engines report slightly different logLik and estimates on the same model.
  # Ask DRM.jl for its drmTMB-convention Laplace route here so that switching
  # `engine` gives drmTMB's answer. DRM.jl's own default is unchanged, and a
  # `marginal` already present in `options` is kept.
  if (
    is.null(phylo_payload) &&
      is.null(options$marginal) &&
      drm_julia_ordinary_laplace_admitted(formula, family_type, method, link)
  ) {
    options$marginal <- "Laplace"
  }
  # Design 258 section 7.1: the Julia call carries only formula/family/data/
  # tree/options, so `coef_labels` travels INSIDE `options` (the bridge's
  # free-form channel) as options$coef_labels -- a list keyed by dpar of
  # base-R model.matrix() column names. DRM.jl echoes them verbatim under
  # bridge_formula_labels_v1. The top-level `coef_labels` element below is
  # the R-side copy used for the fail-closed comparison after the call.
  if (length(coef_labels) > 0L) {
    # Wire form only: each dpar's character vector crosses as a LIST of single
    # strings so that JuliaCall never unboxes a length-1 vector to a Julia
    # scalar String (which DRM.jl's echo-check would iterate by character).
    # The R-side copy (`coef_labels` below) stays a plain character vector per
    # dpar -- that is the contract form the fail-closed comparison reads.
    options$coef_labels <- lapply(coef_labels, as.list)
  }
  list(
    formula = formula_spec,
    data = data_out,
    coef_labels = coef_labels,
    tree = if (is.null(phylo_payload)) NULL else phylo_payload$newick,
    options = options,
    row_order = if (is.null(phylo_payload)) NULL else phylo_payload$row_order,
    structured_sd_scales = if (is.null(phylo_payload)) {
      NULL
    } else {
      phylo_payload$structured_sd_scales
    },
    bivariate = if (is.null(phylo_payload)) {
      FALSE
    } else {
      isTRUE(phylo_payload$bivariate)
    },
    bivariate_dimension = if (is.null(phylo_payload)) {
      NA_character_
    } else {
      phylo_payload$bivariate_dimension
    }
  )
}

# Modelled columns the bridge needs from `data`: every mean response plus every
# fixed-effect / structured predictor variable (phylo trees stripped first so a
# tree object symbol is not looked for in `data`).  In bivariate formulae,
# `sigma1`, `sigma2`, and `rho12` can appear on the left hand side as parameter
# aliases; they are not response columns. Used both to column-subset the
# marshalled data and to define the complete-case set for response = "drop".
drm_julia_needed_columns <- function(formula, phylo_payload = NULL) {
  needed <- unique(unlist(
    lapply(formula$entries, function(entry) {
      response_cols <- character()
      if (!is.na(entry$response) && entry$dpar %in% c("mu", "mu1", "mu2")) {
        response_cols <- drm_julia_expand_response_columns(entry$response)
      }
      c(
        response_cols,
        all.vars(
          drm_julia_collapse_phylo_block(drm_julia_strip_phylo_tree(entry$rhs))
        )
      )
    }),
    use.names = FALSE
  ))
  if (!is.null(phylo_payload)) {
    needed <- unique(c(needed, phylo_payload$group))
  }
  needed
}

# Expand response labels that encode cbind(successes, failures) into the two
# underlying data columns the Julia bridge must marshal.
drm_julia_expand_response_columns <- function(response) {
  response <- as.character(response)
  if (grepl("^cbind\\(", response)) {
    inside <- sub("^cbind\\((.*)\\)$", "\\1", response)
    parts <- trimws(strsplit(inside, ",", fixed = TRUE)[[1L]])
    if (length(parts) >= 2L) {
      return(parts[seq_len(2L)])
    }
  }
  response
}

# Drop rows with any NA in a modelled column when the caller requested
# response = "drop" (#694). Mirrors native TMB's complete.cases(data[, vars])
# so the Julia bridge fits the same complete-case data native drm() would, rather
# than passing NA rows into DRM.jl's non-Gaussian phylo Laplace (which has no
# missing handling and returns NaN / non-convergence).
drm_julia_drop_missing_rows <- function(data, formula, phylo_payload = NULL) {
  needed <- drm_julia_needed_columns(formula, phylo_payload = phylo_payload)
  present <- intersect(needed, names(data))
  n_input <- nrow(data)
  if (length(present) == 0L) {
    attr(data, "drm_julia_n_dropped") <- 0L
    attr(data, "drm_julia_n_input") <- n_input
    return(data)
  }
  keep <- stats::complete.cases(data[, present, drop = FALSE])
  n_dropped <- sum(!keep)
  if (n_dropped == 0L) {
    attr(data, "drm_julia_n_dropped") <- 0L
    attr(data, "drm_julia_n_input") <- n_input
    return(data)
  }
  out <- data[keep, , drop = FALSE]
  attr(out, "drm_julia_n_dropped") <- as.integer(n_dropped)
  attr(out, "drm_julia_n_input") <- as.integer(n_input)
  out
}

# Rows the structured bridge may drop under response = "drop" (#1454).
# A grouping level that disappears would leave the user-supplied covariance
# aligned to levels the reduced data no longer contains, so that case errors
# instead of subsetting the matrix.
drm_julia_drop_structured_missing <- function(data, formula) {
  terms <- drm_julia_collect_structured_terms(formula)
  group <- if (length(terms) == 1L) terms[[1L]]$group else NA_character_
  levels_before <- NULL
  if (!is.na(group) && group %in% names(data)) {
    levels_before <- unique(as.character(data[[group]]))
    levels_before <- levels_before[!is.na(levels_before)]
  }
  dropped <- drm_julia_drop_missing_rows(data, formula)
  if (!is.null(levels_before) && group %in% names(dropped)) {
    levels_after <- unique(as.character(dropped[[group]]))
    levels_after <- levels_after[!is.na(levels_after)]
    lost <- setdiff(levels_before, levels_after)
    if (length(lost) > 0L) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} structured models cannot drop every row of a grouping level.",
        x = "{.field {group}} would lose {length(lost)} level{?s}, including {.val {lost[[1L]]}}.",
        i = "The covariance is aligned to the levels in {.arg data}. Remove that level from the data and from the covariance, or use {.code engine = \"tmb\"}."
      ))
    }
  }
  dropped
}

# q2 structured payloads require complete modelled columns (#1454). The bridge
# already rejects include/impute controls; this checks the data themselves.
drm_julia_require_complete_rows <- function(data, formula, route) {
  needed <- drm_julia_needed_columns(formula)
  present <- intersect(needed, names(data))
  if (length(present) == 0L) {
    return(invisible(NULL))
  }
  keep <- stats::complete.cases(data[, present, drop = FALSE])
  if (all(keep)) {
    return(invisible(NULL))
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} {route} require complete responses and predictors.",
    x = "{sum(!keep)} row{?s} have a missing response or predictor.",
    i = "Drop those rows before calling {.fn drmTMB}, or use native {.code engine = \"tmb\"} for missing-data routes."
  ))
}

drm_julia_missing_rows_slot <- function(data) {
  n_dropped <- attr(data, "drm_julia_n_dropped", exact = TRUE)
  if (is.null(n_dropped)) {
    return(NULL)
  }
  n_input <- attr(data, "drm_julia_n_input", exact = TRUE)
  list(
    n_dropped = as.integer(n_dropped),
    n_input = as.integer(if (is.null(n_input)) NA_integer_ else n_input)
  )
}

drm_julia_bridge_data <- function(data, formula, phylo_payload = NULL) {
  needed <- drm_julia_needed_columns(formula, phylo_payload = phylo_payload)
  missing <- setdiff(needed, names(data))
  if (length(missing) > 0L) {
    cli::cli_abort(
      "{.code engine = \"julia\"} could not find model variable{?s} {.val {missing}} in {.arg data}."
    )
  }
  data[, needed, drop = FALSE]
}

drm_julia_bridge_options <- function(
  phylo_payload,
  method = "ML",
  control_overrides = list()
) {
  # `method = "REML"` reaches DRM.jl's `drm(...; method = :REML)` via
  # bridge.jl's `options[:method]` hook (src/bridge.jl:118-120). It is forwarded
  # on the non-phylo Gaussian path and on the Gaussian sigma-phylo location-scale
  # path and on the bivariate q4 phylogenetic route (the caller gates both);
  # the default "ML" leaves the non-REML payload byte-identical to the
  # parity-tested baseline.
  reml <- identical(method, "REML")
  finish <- function(base) drm_julia_merge_options(base, control_overrides)
  if (is.null(phylo_payload)) {
    if (reml) {
      return(finish(list(method = "REML")))
    }
    return(finish(list()))
  }
  if (isTRUE(phylo_payload$bivariate)) {
    if (identical(phylo_payload$bivariate_dimension, "q2")) {
      # The q=2 phylogenetic route reaches DRM.jl's
      # `_fit_bivariate_q2_structured()`, which dispatches
      # `fit_coevolution_q2_reml` on `method = :REML`. Forward it; `"ML"` leaves
      # the payload byte-identical to the parity-tested baseline.
      if (reml) {
        return(finish(list(g_tol = 1e-4, method = "REML")))
      }
      return(finish(list(g_tol = 1e-4)))
    }
    # The q = 4 route has its own outer optimiser. Its `drm()` method accepts
    # `q4_g_tol`, while a generic `g_tol` keyword is otherwise ignored. It
    # does not expose the generic solver-selection keyword at all. Translate
    # the former and refuse the latter rather than giving a user a control
    # setting that appears to work but has no effect (or fails in Julia).
    q4_overrides <- control_overrides
    if ("algorithm" %in% names(q4_overrides)) {
      cli::cli_abort(c(
        "The {.code engine = \"julia\"} q = 4 phylogenetic route does not support {.code optimizer$algorithm}.",
        i = "Its dedicated optimiser has no solver-selection setting. You may tune {.code optimizer$g_tol}, which controls its q4 outer-gradient tolerance."
      ))
    }
    if ("g_tol" %in% names(q4_overrides)) {
      q4_overrides$q4_g_tol <- q4_overrides$g_tol
      q4_overrides$g_tol <- NULL
    }
    q4_finish <- function(base) drm_julia_merge_options(base, q4_overrides)
    # The q=4 PLSM route uses DRM.jl's own optimizer defaults (no g_tol
    # override): the direct-fit parity check matched the bridge to 0 with
    # defaults. REML still has to be forwarded explicitly.
    #
    # D-213 #2: DRM.jl's own bridge defaults `q4_vcov = false` for this route
    # (src/bridge.jl, `_bridge_fit`) because its finite-difference Wald
    # covariance is a SEPARATE, auxiliary computation over the q4 fitted
    # point -- expensive at large q4 phylogenetic fits per its own comment,
    # and can fail after a usable fit has already been found. drmTMB matches
    # that default rather than overriding it: `q4_vcov` stays OPT-IN, via
    # `drm_control(optimizer = list(q4_vcov = TRUE))`. Left unset, `vcov()`
    # on this route is all-NaN -- DRM.jl's own behaviour, unchanged, unless
    # the user asks for the finite-difference pass.
    #
    # OWNER STEER (2026-09-03, this worktree): a first cut of this arc sent
    # `q4_vcov = TRUE` by default. Two measured facts changed that decision:
    #
    # (1) SEs answer a DIFFERENT QUESTION on a REML fit, not just a noisier
    # one. DRM.jl's `q4_vcov` Hessian (`_q4_fd_vcov` in
    # `src/gaussian_bivariate.jl`, read not edited) differentiates the
    # ORDINARY (ML) marginal likelihood's score at the fitted point,
    # REGARDLESS of whether that point came from an ML or a REML fit. On a
    # REML fit -- the committed q4 parity fixture, and the only q4 route with
    # a documented capability row -- this is a Hessian of a DIFFERENT
    # objective than the one TMB's `sdreport()` differentiates (the
    # REML-restricted likelihood), so the two engines' REML SEs are not
    # expected to be comparable at all, only in the same ballpark: measured
    # max relative delta ~10.5% on the committed 16-tip fixture (see the live
    # test below). DRM.jl issue #611's "agrees with an independent Hessian
    # below 1e-5" is a Julia-internal check (finite-difference vs analytic,
    # both inside DRM.jl, both on the SAME ML-marginal objective) -- it does
    # not transfer to a claim that Julia's REML-fit `q4_vcov` SEs match
    # drmTMB's TMB REML SEs, and measurement confirms it does not.
    #
    # (2) The cost is real and grows with fit size, not fixed. MEASURED
    # (`docs/dev-log/evidence/julia-r-parity/q4-vcov-cost/q4_vcov_cost.R`,
    # one warm Julia session): the committed 16-tip/128-row REML fixture went
    # 0.967s -> 1.110s (+14.8%); a bigger simulated 60-tip/180-row ML fit went
    # 0.954s -> 3.786s (+296.9%) -- the finite-difference pass roughly
    # quadrupled the fit's own wall time once the tree went from 16 to 60
    # tips, matching DRM.jl's own comment that it is expensive at LARGE q4
    # phylogenetic fits.
    #
    # A default that silently pays an unbounded, size-dependent wall-time
    # cost for SEs that answer a different question than expected on a REML
    # fit is not a safe default. A user who wants Wald SEs on this route asks
    # for them explicitly, and in doing so accepts BOTH: the wall-time cost
    # (2) and that the REML-fit SEs are not the REML-restricted SEs TMB
    # reports (1).
    if (reml) {
      return(q4_finish(list(method = "REML")))
    }
    return(q4_finish(list()))
  }

  # The sparse all-node Gaussian mean-only route needs a tighter tolerance to
  # meet the R-vs-Julia parity gate on the Route A fixture. The non-Gaussian
  # univariate phylo routes used to retain a 1e-4 smoke-range tolerance "until
  # their own parity fixtures justify a route-specific change" -- they now do
  # (2026-08-27): SE parity is banked at 1e-7..5e-6 relative on those routes,
  # and DRM.jl's converged flag (#491) now answers a fixed relative criterion
  # instead of "did the optimiser meet the tolerance you asked for", so a
  # bridge that asks for 1e-4 gets fits truthfully reported as NOT at that
  # standard. 1e-8 matches DRM.jl's own drm() default; the estimates barely
  # move (that was #491's finding), the flag stops lying, and the live
  # phylo-count / nongaussian / Workflow G tests assert converged again.
  # #527 hardening: every real payload constructor sets family_type; a payload
  # without one reaching this ladder is a construction bug, and letting it
  # fall silently onto the non-Gaussian 1e-8 arm is how the sigma-phylo unit
  # test got bitten during the 2026-08-27 arc. Fail loudly instead.
  if (is.null(phylo_payload$family_type)) {
    cli::cli_abort(c(
      "drm_julia_bridge_options: phylo payload has no {.field family_type}.",
      i = "Internal invariant: every payload constructor sets it; this is a construction bug, not a user error."
    ))
  }
  g_tol <- if (
    identical(phylo_payload$family_type, "gaussian") &&
      identical(phylo_payload$locscale_mode, "mean_only")
  ) {
    # The sparse all-node Gaussian mean-only route: 1e-8, parity-gate
    # motivated (Route A fixture). This branch was accidentally dropped in the
    # first rewrite of this ladder and test-julia-bridge.R:119 caught it on CI
    # -- it stays FIRST so no later arm can shadow it.
    1e-8
  } else if (
    identical(phylo_payload$family_type, "gaussian") &&
      identical(phylo_payload$locscale_mode, "phylo_locscale") &&
      !reml
  ) {
    1e-6
  } else if (!identical(phylo_payload$family_type, "gaussian")) {
    # The non-Gaussian sparse-Laplace routes: their optimiser reaches 1e-8
    # (measured relative gradients 1e-7..1e-8) and their converged flag (#491)
    # honestly reports a 1e-4 request as not-at-standard.
    1e-8
  } else {
    # Gaussian sigma-phylo / locscale-REML routes keep their verified 1e-4:
    # their fitter has its OWN convergence criterion (not the #491 flag), its
    # optimiser stalls short of 1e-8 on the restricted objective, and the
    # first cut of this change swallowed these routes into 1e-8 and flipped a
    # previously-green REML fit to non-converged. Scope regained, behaviour
    # restored, and the route's own unit tests pin exactly this mapping.
    1e-4
  }
  base <- list(g_tol = g_tol)
  if (reml) {
    base$method <- "REML"
  }
  # Gaussian `phylo()` on both `mu` and `sigma`: native drmTMB fits the
  # mean-scale correlation under ML and REML, so ask DRM.jl for its coupled
  # block under both estimators (drmTMB#2311).
  if (
    identical(phylo_payload$family_type, "gaussian") &&
      identical(phylo_payload$locscale_mode, "phylo_locscale")
  ) {
    base$phylo_coupled <- TRUE
  }
  finish(base)
}

# Merge user optimizer overrides into a route's base options. User values win
# over the route default (e.g. a tuned g_tol replaces the sparse-phylo 1e-4
# default); an empty override list returns `base` unchanged.
drm_julia_merge_options <- function(base, overrides) {
  if (length(overrides) == 0L) {
    return(base)
  }
  for (name in names(overrides)) {
    base[[name]] <- overrides[[name]]
  }
  base
}

# Emit a single warning (and fall back to ML) when REML is requested for a
# Julia-engine cell that DRM.jl does not yet fit by restricted maximum
# likelihood. The Julia bridge remains a Gaussian-only REML claim: unsupported cells fall back to
# ML instead of implying that a nearby TMB or Julia path is a full REML fallback.
# REFUSAL, not a warning (owner instruction, 2026-09-03: "fix the silent ML
# fallback -- make it refuse"). This used to warn and then fit by maximum
# likelihood. That put the same script on two estimators across two engines,
# separated only by a warning, and it did so on exactly the quantities REML
# exists to protect: variance components, and every ratio built from them
# (heritability, repeatability, ICC). A warning is the wrong instrument for a
# change of estimator -- warnings are routinely not read, and nothing
# downstream in the fit object announces that the number in front of you
# answers a different question than the one you asked.
#
# The trade is deliberate and it is asymmetric. Refusing a cell that WOULD
# have worked costs a visible error next to a route that does work. Allowing a
# cell that silently downgrades hands over the wrong estimator invisibly. The
# first is recoverable by the user in one line; the second is not recoverable
# at all, because nothing tells them to try.
#
# The `engine = "tmb"` hint stays CAREFULLY bounded. TMB does not offer a
# general REML fit for every cell this bridge refuses -- outside Gaussian it
# needs an ordinary `mu` random effect (#1742) -- and promising otherwise would
# replace a silent wrong answer with a confident wrong pointer.
drm_julia_refuse_reml_unsupported <- function(REML, cell) {
  if (!isTRUE(REML)) {
    return(invisible(FALSE))
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} cannot fit {cell} models by {.code REML = TRUE}.",
    x = "Refusing rather than fitting by maximum likelihood instead: ML and REML differ precisely on the variance components REML exists to correct, so a silent downgrade would move heritability, repeatability and ICC without saying so.",
    i = "The DRM.jl bridge supports REML only for documented Gaussian cells. Ask for maximum likelihood explicitly with {.code REML = FALSE}, or simplify to a documented Gaussian REML cell.",
    i = "Native {.code engine = \"tmb\"} fits Gaussian cells by REML, and approximately for one-response families with an ordinary {.code mu} random effect. It does not offer a general REML fit for every cell this bridge refuses."
  ))
}

# Capability gate for drmTMB#1146 (DRM.jl#620/#621): refuse a structured
# marker (phylo/relmat/animal/spatial) written with a NON-INTERCEPT left side
# of the bar -- `phylo(1 + x | g)`, `phylo(0 + x | g)`, and the same shapes on
# relmat/animal/spatial -- BEFORE any Julia interaction.
#
# WHY THIS EXISTS ALONGSIDE THE MORE SPECIFIC CHECKS BELOW. relmat/animal/
# spatial slopes are already refused unconditionally inside
# `drm_julia_structured_payload()`, and a Gaussian phylo slope is already
# refused inside the cluster-3 admission check further down (Gaussian is not
# in `drm_julia_slope_phylo_families()`). The one gap those checks leave open:
# families DRM.jl's structured-slope route WAS meant to admit (Poisson, NB2,
# Gamma, Beta phylo -- `drm_julia_slope_phylo_families()`) pass those checks
# and only get refused after Julia boots, by DRM.jl's own `_check_phylo_re_lhs`
# (DRM.jl#621). Verified live at the pin (430ef64cc, 2026-09-05):
# `bf(y ~ phylo(1 + x | species, tree = tree))`, `family = Gamma(link =
# "log")`, `engine = "julia"` reaches the JuliaCall subprocess and DRM.jl
# throws `ArgumentError: drm: \`phylo(1 + x | species)\` is not implemented on
# the univariate routes -- only \`phylo(1 | species)\` (intercept) is;
# drmTMB fits a two-SD phylogenetic random slope on Gaussian only, tracked as
# a follow-up.` -- correct, but paid for by booting Julia every time, and not
# guaranteed to survive an unrelated DRM.jl refactor. This guard makes the
# same refusal a pure-R, pre-Julia check, so it runs (and is tested) with no
# Julia install.
#
# CAPABILITY-GATED, not a permanent ban, and NO LONGER TRUE OF EVERY CELL.
# `drm_julia_marker_slope_pin_supports()` is the single switch and is still
# FALSE, but the reason has changed and the guard's message must not keep
# claiming otherwise. MEASURED 2026-09-05 at DRM.jl 345892520 (origin/main):
# DRM.jl 1a041d089 (its #644, closing #620) FITS the Gaussian two-SD
# phylogenetic random slope -- `test/test_phylo_slope_two_sd.jl` passes 51 of
# 51 assertions in 21.5 s there, including a same-target native-drmTMB oracle,
# and the same commit widened `_bridge_render_formula_block` (src/bridge.jl).
# For `family = gaussian()` this guard is therefore drmTMB's OWN fence, not the
# engine's. The Gamma animal slope-only direct-SD route is another family-
# specific exception, admitted below; the remaining routes are still refused.
#
# WHAT LIFTING IT WOULD TAKE (it is not a one-line flip, which is why this leaf
# wrote the boundary instead of widening the route): (a) make this switch
# family- and marker-aware rather than a bare constant; (b) admit gaussian to
# the slope shape in `drm_julia_phylo_payload()`, which today allows it only
# for `drm_julia_slope_phylo_families()` (nbinom2, poisson, gamma, beta) --
# and those route to DRM.jl's CORRELATED `_fit_corr_locscale`, a different
# model from the INDEPENDENT two-SD one #620 added; (c) translate the two-SD
# block back into `sdpars` with native labels. Tracked on the
# `structured_marker_slope` gate row above.
drm_julia_marker_slope_pin_supports <- function() {
  FALSE
}

# Structured-marker types whose slope form this guard polices. Excludes
# "phylo_interaction" -- its parser already forces an intercept-only pair
# effect (`parse_phylo_interaction_bar_term()`), so a non-intercept lhs can
# never reach here for that marker.
drm_julia_marker_slope_guarded_types <- function() {
  c("phylo", "relmat", "animal", "spatial")
}

drm_julia_collect_marker_slope_terms <- function(formula) {
  marker_types <- drm_julia_marker_slope_guarded_types()
  unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) {
          term$type %in% marker_types &&
            !identical(term$coef_names, "(Intercept)")
        },
        entry$structured
      )
    }),
    recursive = FALSE
  )
}

# R's `offset()` needs a fixed (non-estimated) coefficient, which the formula
# translation to DRM.jl cannot express; DRM.jl rejects it from Julia with an
# error that does not name the drmTMB alternative (#1572). Refuse in R, before
# Julia starts, for every dpar and every bridge route.
drm_julia_refuse_offset_unsupported <- function(formula, family_type = NULL) {
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(invisible(FALSE))
  }
  hit <- vapply(
    entries,
    function(entry) formula_contains_call(entry$rhs, "offset"),
    logical(1L)
  )
  if (!any(hit)) {
    return(invisible(FALSE))
  }
  dpars <- vapply(entries[hit], `[[`, character(1L), "dpar")
  # No family is exempt: the DRM.jl bridge translator refuses `offset(...)` on
  # every route, including Poisson SD regression, so an R-side exemption only
  # moved the refusal into Julia with a less helpful message.
  cli::cli_abort(
    c(
      "{.code engine = \"julia\"} does not support {.fn offset} in the {.field {dpars}} formula{?s}.",
      x = "{.fn offset} fixes a coefficient at 1, and the R to Julia bridge cannot pass a fixed (non-estimated) coefficient to DRM.jl.",
      i = "Use native {.code engine = \"tmb\"}, which supports {.fn offset} on the location formula and shifts the log-link intercept by exactly the offset."
    ),
    class = "drmTMB_julia_offset_unsupported"
  )
}

drm_julia_refuse_marker_slope_unsupported <- function(formula, family_type = NULL) {
  if (isTRUE(drm_julia_marker_slope_pin_supports())) {
    return(invisible(FALSE))
  }
  # Exact family-specific animal-slope SD routes, plus the Binomial
  # phylogenetic slope-only route, are handled by the structured payload below.
  # Their family and target checks remain separate admission gates.
  if (drm_julia_binomial_animal_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_animal_q2_sd_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_phylo_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_relmat_sd_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_relmat_iid_sd_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_spatial_sd_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "binomial") &&
      drm_julia_binomial_animal_iid_sd_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (drm_julia_gamma_animal_sd_slope_route_admitted(formula, family_type)) {
    return(invisible(FALSE))
  }
  if (drm_julia_poisson_animal_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "nbinom2") &&
      drm_julia_nbinom2_animal_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "poisson") &&
      drm_julia_poisson_relmat_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "gaussian") &&
      drm_julia_gaussian_structured_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "gamma") &&
      drm_julia_gamma_structured_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  if (identical(family_type, "nbinom2") &&
      drm_julia_nbinom2_structured_sd_slope_route_admitted(formula)) {
    return(invisible(FALSE))
  }
  terms <- drm_julia_collect_marker_slope_terms(formula)
  if (length(terms) == 0L) {
    return(invisible(FALSE))
  }
  term <- terms[[1L]]
  slope_vars <- term$variables[!is.na(term$variables)]
  cli::cli_abort(c(
    "{.code engine = \"julia\"} cannot fit a random slope inside a {.fn {term$type}} marker.",
    x = "{.code {term$label}} asks for slope{?s} {.val {slope_vars}} on the {.field {term$dpar}} {.fn {term$type}} covariance structure, which this bridge does not marshal (DRM.jl#620/#621).",
    i = "Some family-specific animal-slope SD routes are admitted separately; other structured random-slope routes remain unsupported by this bridge.",
    i = "Use native {.code engine = \"tmb\"} for structured random slopes.",
    i = "Use a family-specific admission only when its exact marker, coefficient, and SD target are supported."
  ))
}

drm_julia_gamma_animal_sd_slope_route_admitted <- function(formula, family_type) {
  if (!identical(family_type, "gamma")) return(FALSE)
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  if (!length(sd_idx) %in% 1:2 || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || length(entries) != length(sd_idx) + 2L) {
    return(FALSE)
  }
  sd_entries <- entries[sd_idx]
  targets <- lapply(sd_entries, function(entry) {
    tryCatch(parse_sd_lhs(entry$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L))) ||
      any(!vapply(targets, function(target) {
        identical(target$fun, "sd_animal") &&
          identical(target$level, "animal") &&
          (is.na(target$target_dpar) || identical(target$target_dpar, "mu")) &&
          is.na(target$target_block)
      }, logical(1L)))) {
    return(FALSE)
  }
  if (!identical(entries[[sigma_idx]]$rhs, 1) ||
      !setequal(dpars, c("mu", "sigma", vapply(sd_entries, `[[`, character(1L), "dpar")))) {
    return(FALSE)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "animal") || !identical(term$dpar, "mu") ||
      !all(vapply(targets, function(target) identical(term$group, target$group), logical(1L))) ||
      length(term$coef_names) != length(targets)) {
    return(FALSE)
  }
  if (length(targets) == 1L) {
    target_coef <- targets[[1L]]$target_coef
    target_coef_matches <- is.na(target_coef) ||
      identical(target_coef, term$coef_names[[1L]])
    return(
      !identical(term$coef_names, "(Intercept)") && target_coef_matches &&
        length(entries[[mu_idx]]$structured) == 1L &&
        length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
    )
  }
  target_coefs <- vapply(targets, `[[`, character(1L), "target_coef")
  length(term$coef_names) == 2L &&
    "(Intercept)" %in% term$coef_names &&
    all(!is.na(target_coefs)) &&
    !anyDuplicated(target_coefs) &&
    setequal(target_coefs, term$coef_names) &&
    length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

drm_julia_binomial_animal_sd_slope_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L) return(FALSE)
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_animal") ||
      !identical(target$level, "animal") || !is.na(target$target_dpar) ||
      !is.na(target$target_coef) || !is.na(target$target_block)) return(FALSE)
  if (length(entries) != 2L || !setequal(dpars, c("mu", sd_entry$dpar))) {
    return(FALSE)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "animal") || !identical(term$dpar, "mu") ||
      !identical(term$group, target$group) || length(term$coef_names) != 1L ||
      identical(term$coef_names, "(Intercept)")) return(FALSE)
  length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

drm_julia_binomial_animal_q2_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 2L || length(mu_idx) != 1L ||
      length(entries) != 3L ||
      !setequal(dpars[!startsWith(dpars, "sd")], "mu")) {
    return(FALSE)
  }

  targets <- lapply(sd_idx, function(i) {
    tryCatch(parse_sd_lhs(entries[[i]]$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L))) ||
      any(!vapply(targets, function(target) {
        identical(target$fun, "sd_animal") &&
          identical(target$level, "animal") &&
          (is.na(target$target_dpar) || identical(target$target_dpar, "mu")) &&
          !is.na(target$target_coef) && is.na(target$target_block)
      }, logical(1L)))) {
    return(FALSE)
  }
  groups <- vapply(targets, `[[`, character(1L), "group")
  target_coefs <- vapply(targets, `[[`, character(1L), "target_coef")
  if (length(unique(groups)) != 1L || anyDuplicated(target_coefs) ||
      sum(target_coefs == "(Intercept)") != 1L ||
      length(setdiff(target_coefs, "(Intercept)")) != 1L) {
    return(FALSE)
  }

  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  identical(term$type, "animal") && identical(term$dpar, "mu") &&
    identical(term$group, groups[[1L]]) &&
    length(term$coef_names) == 2L &&
    identical(term$coef_names[[1L]], "(Intercept)") &&
    length(term$variables) == 1L &&
    identical(term$coef_names[[2L]], term$variables[[1L]]) &&
    setequal(target_coefs, term$coef_names) &&
    length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

drm_julia_binomial_animal_sd_intercept_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(entries) != 2L) {
    return(FALSE)
  }
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_animal") ||
      !identical(target$level, "animal") || !is.na(target$target_dpar) ||
      !is.na(target$target_coef) || !is.na(target$target_block) ||
      !setequal(dpars, c("mu", sd_entry$dpar))) {
    return(FALSE)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "animal") || !identical(term$dpar, "mu") ||
      !identical(term$group, target$group) ||
      !identical(term$coef_names, "(Intercept)")) {
    return(FALSE)
  }
  length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

drm_julia_binomial_animal_iid_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  mu_idx <- which(dpars == "mu")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  sigma_idx <- which(dpars == "sigma")
  if (length(mu_idx) != 1L || length(sd_idx) != 2L ||
      length(sigma_idx) > 1L ||
      length(entries) != length(mu_idx) + length(sd_idx) + length(sigma_idx)) {
    return(FALSE)
  }
  if (length(sigma_idx) == 1L &&
      !drm_julia_is_intercept_rhs(entries[[sigma_idx]]$rhs)) {
    return(FALSE)
  }

  targets <- lapply(sd_idx, function(i) {
    tryCatch(parse_sd_lhs(entries[[i]]$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L)))) return(FALSE)
  animal_idx <- which(vapply(targets, function(target) {
    identical(target$fun, "sd_animal") && identical(target$level, "animal")
  }, logical(1L)))
  iid_idx <- which(vapply(targets, function(target) {
    identical(target$fun, "sd") && is.na(target$level)
  }, logical(1L)))
  if (length(animal_idx) != 1L || length(iid_idx) != 1L) return(FALSE)
  animal_target <- targets[[animal_idx]]
  iid_target <- targets[[iid_idx]]
  for (target in list(animal_target, iid_target)) {
    if (!is.na(target$target_dpar) || !is.na(target$target_coef) ||
        !is.na(target$target_block)) return(FALSE)
  }
  if (identical(animal_target$group, iid_target$group)) return(FALSE)

  structured <- drm_julia_collect_structured_terms(formula)
  if (length(structured) != 1L) return(FALSE)
  animal_term <- structured[[1L]]
  if (!identical(animal_term$type, "animal") ||
      !identical(animal_term$dpar, "mu") ||
      !identical(animal_term$group, animal_target$group) ||
      !(identical(animal_term$coef_names, "(Intercept)") ||
        (length(animal_term$coef_names) == 1L &&
          length(animal_term$variables) == 1L &&
          identical(animal_term$coef_names, animal_term$variables)))) return(FALSE)
  if (length(entries[[mu_idx]]$structured) != 1L) return(FALSE)

  ordinary <- extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms
  length(ordinary) == 1L &&
    identical(ordinary[[1L]]$type, "intercept") &&
    identical(ordinary[[1L]]$group, iid_target$group) &&
    identical(ordinary[[1L]]$coef_names, "(Intercept)")
}

# This is a shape-only exception for the early marker-slope guard. The
# structured payload rechecks that the family is Poisson before admitting it.
drm_julia_poisson_animal_sd_slope_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(entries) != 2L) {
    return(FALSE)
  }
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_animal") ||
      !identical(target$level, "animal") ||
      !(is.na(target$target_dpar) || identical(target$target_dpar, "mu")) ||
      !is.na(target$target_block)) {
    return(FALSE)
  }
  if (!setequal(dpars, c("mu", sd_entry$dpar))) return(FALSE)
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "animal") || !identical(term$dpar, "mu") ||
      !identical(term$group, target$group) || length(term$coef_names) != 1L ||
      identical(term$coef_names, "(Intercept)")) {
    return(FALSE)
  }
  target_coef_matches <- is.na(target$target_coef) ||
    identical(target$target_coef, term$coef_names[[1L]])
  target_coef_matches &&
    length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

# DRM.jl's Binomial general-covariance route admits one q=1 relmat intercept
# or slope-only member paired with an explicit direct-SD regression. Keep this
# admission narrower than the family-level structured route: the engine does
# not implement arbitrary Binomial relmat/animal/spatial combinations.
drm_julia_binomial_relmat_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L || length(entries) != 2L) {
    return(FALSE)
  }
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_relmat") ||
      !identical(target$level, "relmat") || !is.na(target$target_dpar) ||
      !is.na(target$target_block)) {
    return(FALSE)
  }
  if (!setequal(dpars, c("mu", sd_entry$dpar))) return(FALSE)
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "relmat") || !identical(term$dpar, "mu") ||
      !identical(term$group, target$group)) return(FALSE)
  intercept <- identical(term$coef_names, "(Intercept)")
  slope_only <- length(term$coef_names) == 1L &&
    length(term$variables) == 1L &&
    identical(term$coef_names, term$variables) &&
    (is.na(target$target_coef) ||
       identical(target$target_coef, term$coef_names[[1L]]))
  intercept <- intercept && is.na(target$target_coef)
  if (!intercept && !slope_only) return(FALSE)
  length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

# DRM.jl 61a6dcdbd admits the NB2 animal slope-only SD route (raw A, Poisson
# animal-slope shape plus a fixed `sigma ~ 1`, explicit or implicit). Only the
# `A` matrix form is admitted from R; `Ainv` and `pedigree` forms are refused
# for NB2 by the structured payload.
drm_julia_nbinom2_animal_sd_slope_route_admitted <- function(formula) {
  entries <- formula$entries
  keep <- !vapply(entries, function(entry) {
    identical(entry$dpar, "sigma") && drm_julia_is_intercept_rhs(entry$rhs)
  }, logical(1L))
  formula$entries <- entries[keep]
  drm_julia_poisson_animal_sd_slope_route_admitted(formula)
}

# DRM.jl's R-bridge Poisson general-covariance route admits one q=1 relmat
# slope-only member paired with an explicit direct-SD regression (DRM.jl
# f0566fb5b widened its `binomial_relmat_sd_slope_only` payload to Poisson).
# Same shape as the Binomial relmat SD admission, restricted to slope-only;
# the structured payload rechecks the family is Poisson. The Poisson relmat
# intercept route is not widened here.
drm_julia_poisson_relmat_sd_slope_route_admitted <- function(formula) {
  if (!drm_julia_binomial_relmat_sd_route_admitted(formula)) return(FALSE)
  terms <- drm_julia_collect_structured_terms(formula)
  length(terms) == 1L &&
    length(terms[[1L]]$coef_names) == 1L &&
    !identical(terms[[1L]]$coef_names, "(Intercept)")
}

# DRM.jl 40da69c72 admits Gaussian structured slope-only SD regression for one
# animal(0 + x | g, A), relmat(0 + x | g, K) or coordinate spatial(0 + x | g)
# term with its matching `sd(g, <level>) ~ z` formula, exact dense ML, fixed
# `sigma ~ 1` (explicit or implicit). Shape-only gates; the payload checks the
# family is Gaussian. A and K enter raw in DRM.jl for Gaussian, as in native.
drm_julia_gaussian_animal_sd_slope_route_admitted <- function(formula) {
  drm_julia_nbinom2_animal_sd_slope_route_admitted(formula)
}

drm_julia_gaussian_relmat_sd_slope_route_admitted <- function(formula) {
  drm_julia_poisson_relmat_sd_slope_route_admitted(formula)
}

drm_julia_gaussian_spatial_sd_slope_route_admitted <- function(formula) {
  if (!drm_julia_binomial_spatial_sd_route_admitted(formula)) return(FALSE)
  terms <- drm_julia_collect_structured_terms(formula)
  length(terms) == 1L &&
    length(terms[[1L]]$coef_names) == 1L &&
    !identical(terms[[1L]]$coef_names, "(Intercept)")
}

drm_julia_gaussian_structured_sd_slope_route_admitted <- function(formula) {
  drm_julia_gaussian_animal_sd_slope_route_admitted(formula) ||
    drm_julia_gaussian_relmat_sd_slope_route_admitted(formula) ||
    drm_julia_gaussian_spatial_sd_slope_route_admitted(formula)
}

# DRM.jl 53b992349 / 2ffbbcb5a (batch 25) admit Gamma relmat(0 + x | g, K) and
# coordinate spatial(0 + x | g) slope-only SD regression, and NB2
# relmat(0 + x | g, K), each with its matching `sd(g, <level>) ~ z`. K enters raw
# in DRM.jl for these (as in native); coordinate spatial reaches Julia as the
# native fixed kernel re-expressed as a relmat K by the payload. Shape-only
# gates; the payload checks the family. Gamma/NB2 phylogenetic slope-only SD is
# NOT admitted: the Julia route uses the raw tree covariance while native uses
# the correlation matrix, and Gamma phylogenetic SD is not marshalled here.
drm_julia_nbinom2_relmat_sd_slope_route_admitted <- function(formula) {
  drm_julia_poisson_relmat_sd_slope_route_admitted(formula)
}

# DRM.jl 87a371a66 (batch 26) admits NB2 coordinate spatial(0 + x | g)
# slope-only SD regression with `sd(g, spatial) ~ z`. As for Gamma, the bridge
# sends the native fixed kernel as a relmat K (raw), so the Julia side is the
# already-admitted NB2 relmat slope route. Shape-only gates; the payload checks
# the family. The NB2 spatial intercept has its own gate
# (`drm_julia_spatial_sd_intercept_route_admitted`, batch 32).
drm_julia_nbinom2_spatial_sd_slope_route_admitted <- function(formula) {
  drm_julia_gaussian_spatial_sd_slope_route_admitted(formula)
}

drm_julia_nbinom2_structured_sd_slope_route_admitted <- function(formula) {
  drm_julia_nbinom2_relmat_sd_slope_route_admitted(formula) ||
    drm_julia_nbinom2_spatial_sd_slope_route_admitted(formula)
}

drm_julia_gamma_relmat_sd_slope_route_admitted <- function(formula) {
  drm_julia_poisson_relmat_sd_slope_route_admitted(formula)
}

drm_julia_gamma_spatial_sd_slope_route_admitted <- function(formula) {
  drm_julia_gaussian_spatial_sd_slope_route_admitted(formula)
}

drm_julia_gamma_structured_sd_slope_route_admitted <- function(formula) {
  drm_julia_gamma_relmat_sd_slope_route_admitted(formula) ||
    drm_julia_gamma_spatial_sd_slope_route_admitted(formula)
}

drm_julia_binomial_relmat_iid_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  mu_idx <- which(dpars == "mu")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  sigma_idx <- which(dpars == "sigma")
  if (length(mu_idx) != 1L || length(sd_idx) != 2L ||
      length(sigma_idx) > 1L ||
      length(entries) != length(mu_idx) + length(sd_idx) + length(sigma_idx)) {
    return(FALSE)
  }
  if (length(sigma_idx) == 1L &&
      !drm_julia_is_intercept_rhs(entries[[sigma_idx]]$rhs)) return(FALSE)
  targets <- lapply(sd_idx, function(i) {
    tryCatch(parse_sd_lhs(entries[[i]]$lhs), error = function(e) NULL)
  })
  if (any(vapply(targets, is.null, logical(1L)))) return(FALSE)
  rel_idx <- which(vapply(targets, function(target) {
    identical(target$fun, "sd_relmat") && identical(target$level, "relmat")
  }, logical(1L)))
  iid_idx <- which(vapply(targets, function(target) {
    identical(target$fun, "sd") && is.na(target$level)
  }, logical(1L)))
  if (length(rel_idx) != 1L || length(iid_idx) != 1L) return(FALSE)
  rel_target <- targets[[rel_idx]]
  iid_target <- targets[[iid_idx]]
  for (target in list(rel_target, iid_target)) {
    if (!is.na(target$target_dpar) || !is.na(target$target_coef) ||
        !is.na(target$target_block)) return(FALSE)
  }
  if (identical(rel_target$group, iid_target$group)) return(FALSE)
  structured <- drm_julia_collect_structured_terms(formula)
  if (length(structured) != 1L) return(FALSE)
  term <- structured[[1L]]
  if (!identical(term$type, "relmat") || !identical(term$dpar, "mu") ||
      !identical(term$group, rel_target$group) ||
      !identical(term$coef_names, "(Intercept)") ||
      length(entries[[mu_idx]]$structured) != 1L) return(FALSE)
  ordinary <- extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms
  length(ordinary) == 1L &&
    identical(ordinary[[1L]]$type, "intercept") &&
    identical(ordinary[[1L]]$group, iid_target$group) &&
    identical(ordinary[[1L]]$coef_names, "(Intercept)")
}

# The bridge represents a fixed-range spatial covariance as K so the R and
# Julia fits use the same native drmTMB covariance. Admit only one Binomial
# spatial intercept or slope-only term paired with its matching SD regression.
drm_julia_binomial_spatial_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L || length(entries) != 2L) {
    return(FALSE)
  }
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_spatial") ||
      !identical(target$level, "spatial") || !is.na(target$target_dpar) ||
      !is.na(target$target_coef) || !is.na(target$target_block) ||
      !setequal(dpars, c("mu", sd_entry$dpar))) {
    return(FALSE)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  if (!identical(term$type, "spatial") || !identical(term$dpar, "mu") ||
      !identical(term$group, target$group) ||
      !identical(term$structure, "coords")) {
    return(FALSE)
  }
  intercept <- identical(term$coef_names, "(Intercept)")
  slope_only <- length(term$coef_names) == 1L &&
    length(term$variables) == 1L &&
    identical(term$coef_names, term$variables)
  (intercept || slope_only) &&
    length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

# Batch 32: coordinate `spatial(1 | g, coords = coords)` intercept with its
# matching `sd(g, level = "spatial") ~ z`, re-expressed as a raw relmat K (the
# native fixed kernel) for Gaussian, Poisson, NB2 and Gamma. Same shape as the
# Binomial spatial gate restricted to the intercept; the payload rechecks the
# family. The Julia routes behind it are the relmat intercept SD fitters, so no
# spatial-specific Julia code is involved.
drm_julia_spatial_sd_intercept_route_admitted <- function(formula) {
  if (!drm_julia_binomial_spatial_sd_route_admitted(formula)) return(FALSE)
  terms <- drm_julia_collect_structured_terms(formula)
  length(terms) == 1L && identical(terms[[1L]]$coef_names, "(Intercept)")
}

# Re-express one Binomial phylogenetic-interaction intercept or slope as a
# related-matrix route for DRM.jl. The supplied K is the observed pair
# submatrix of the Kronecker product of the two native tip covariances.
drm_julia_binomial_phylo_interaction_sd_route_admitted <- function(
  formula, data = NULL
) {
  entries <- formula$entries
  if (!is.list(entries) || length(entries) != 2L) return(FALSE)
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  mu_idx <- which(dpars == "mu")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  if (length(mu_idx) != 1L || length(sd_idx) != 1L) return(FALSE)
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_phylo") ||
      !identical(target$level, "phylogenetic_interaction") ||
      !is.na(target$target_dpar) || !is.na(target$target_block) ||
      !setequal(dpars, c("mu", sd_entry$dpar))) return(FALSE)
  structured <- unlist(lapply(entries, `[[`, "structured"), recursive = FALSE)
  if (length(structured) != 1L) return(FALSE)
  term <- structured[[1L]]
  if (!identical(term$type, "phylo_interaction") ||
      !identical(term$dpar, "mu") ||
      !(identical(term$coef_names, "(Intercept)") &&
        is.na(target$target_coef)) &&
      !(length(term$coef_names) == 1L &&
        !identical(term$coef_names, "(Intercept)") &&
        identical(target$target_coef, term$coef_names[[1L]]))) return(FALSE)
  mu_entry <- entries[[mu_idx]]
  marker_terms <- Filter(function(x) {
    is_structured_marker_call(x, name = "phylo_interaction")
  }, flatten_plus_terms(mu_entry$rhs))
  if (length(marker_terms) != 1L ||
      length(mu_entry$structured) != 1L ||
      length(extract_random_mu_terms(mu_entry$rhs, "mu")$terms) != 0L) {
    return(FALSE)
  }
  if (!is.null(data)) {
    required <- c(term$group1, term$group2, target$group)
    if (!is.data.frame(data) || anyNA(match(required, names(data))) ||
        anyNA(data[[term$group1]]) || anyNA(data[[term$group2]]) ||
        anyNA(data[[target$group]])) return(FALSE)
    pair <- as.character(data[[target$group]])
    first <- as.character(data[[term$group1]])
    second <- as.character(data[[term$group2]])
    pair_key <- paste0(nchar(first), ":", first, "|",
                       nchar(second), ":", second)
    pair_map <- unique(data.frame(pair, pair_key, stringsAsFactors = FALSE))
    if (anyDuplicated(pair_map$pair) || anyDuplicated(pair_map$pair_key)) {
      return(FALSE)
    }
    sd_frame <- tryCatch(stats::model.frame(
      stats::reformulate(deparse1(sd_entry$rhs)), data = data,
      na.action = stats::na.pass
    ), error = function(e) NULL)
    if (is.null(sd_frame)) return(FALSE)
    sd_design <- tryCatch(stats::model.matrix(
      stats::terms(sd_frame), sd_frame
    ), error = function(e) NULL)
    if (is.null(sd_design) || anyNA(sd_design) || any(!is.finite(sd_design))) {
      return(FALSE)
    }
    for (group in unique(pair)) {
      rows <- which(pair == group)
      if (length(rows) > 1L && any(sd_design[rows, , drop = FALSE] !=
          matrix(sd_design[rows[[1L]], ], nrow = length(rows),
                 ncol = ncol(sd_design), byrow = TRUE))) return(FALSE)
    }
  }
  TRUE
}

drm_julia_binomial_phylo_interaction_sd_formula <- function(formula) {
  if (!drm_julia_binomial_phylo_interaction_sd_route_admitted(formula)) {
    cli::cli_abort(
      "The formula is outside the admitted Binomial phylogenetic-interaction SD route."
    )
  }
  out <- formula
  entries <- out$entries
  mu_idx <- which(vapply(entries, function(entry) identical(entry$dpar, "mu"),
                         logical(1L)))
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  term <- entries[[mu_idx]]$structured[[1L]]
  target <- parse_sd_lhs(entries[[sd_idx]]$lhs)
  slope <- if (identical(term$coef_names, "(Intercept)")) {
    NULL
  } else {
    term$coef_names[[1L]]
  }
  re_lhs <- if (is.null(slope)) {
    1
  } else {
    call("+", 0, as.name(slope))
  }
  replacement <- call("relmat", call("|", re_lhs, as.name(target$group)))
  rhs_terms <- flatten_plus_terms(entries[[mu_idx]]$rhs)
  rhs_terms <- lapply(rhs_terms, function(x) {
    if (is_structured_marker_call(x, name = "phylo_interaction")) {
      replacement
    } else {
      x
    }
  })
  entries[[mu_idx]]$rhs <- rebuild_plus_terms(rhs_terms)
  term$type <- "relmat"
  term$group <- target$group
  term$structure <- "K"
  term$object <- "K"
  term$label <- if (is.null(slope)) {
    paste0("relmat(1 | ", target$group, ")")
  } else {
    paste0("relmat(0 + ", slope, " | ", target$group, ")")
  }
  term$variables <- if (is.null(slope)) NA_character_ else slope
  term$coef_names <- if (is.null(slope)) "(Intercept)" else slope
  term$covariance_label <- NULL
  entries[[mu_idx]]$structured <- list(term)
  entries[[sd_idx]]$lhs <- if (is.null(slope)) {
    call("sd", as.name(target$group), level = "relmat")
  } else {
    call("sd", as.name(target$group), level = "relmat",
         coef = slope)
  }
  entries[[sd_idx]]$dpar <- paste0("sd_relmat(", target$group, ")")
  out$entries <- entries
  out
}

drm_julia_binomial_phylo_interaction_sd_payload <- function(
  formula, data, env
) {
  if (!drm_julia_binomial_phylo_interaction_sd_route_admitted(formula, data)) {
    cli::cli_abort(
      "Binomial phylogenetic-interaction SD bridge requires one-to-one observed pair IDs and pair-constant SD predictors."
    )
  }
  converted_formula <- drm_julia_binomial_phylo_interaction_sd_formula(formula)
  entries <- formula$entries
  term <- unlist(lapply(entries, `[[`, "structured"), recursive = FALSE)[[1L]]
  target <- parse_sd_lhs(Filter(function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, entries)[[1L]]$lhs)
  tree1 <- evaluate_phylo_tree(term$tree1, env)
  tree2 <- evaluate_phylo_tree(term$tree2, env)
  cov1 <- drm_phylo_tip_covariance(tree1)
  cov2 <- drm_phylo_tip_covariance(tree2)
  pair_rows <- data[!duplicated(as.character(data[[target$group]])), , drop = FALSE]
  pair_levels <- as.character(pair_rows[[target$group]])
  i1 <- match(as.character(pair_rows[[term$group1]]), rownames(cov1))
  i2 <- match(as.character(pair_rows[[term$group2]]), rownames(cov2))
  if (anyNA(i1) || anyNA(i2)) {
    cli::cli_abort(
      "Observed phylogenetic-interaction partners must occur in their corresponding trees."
    )
  }
  K <- cov1[i1, i1, drop = FALSE] * cov2[i2, i2, drop = FALSE]
  dimnames(K) <- list(pair_levels, pair_levels)
  payload_env <- new.env(parent = env)
  assign("K", K, envir = payload_env)
  payload <- drm_julia_structured_payload(
    converted_formula, "binomial", data, payload_env
  )
  converted_sd_idx <- which(vapply(converted_formula$entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  julia_sd_name <- drm_julia_formula_lhs(
    converted_formula$entries[[converted_sd_idx]]
  )
  sd_idx <- match(julia_sd_name, names(payload$formula))
  if (is.na(sd_idx)) {
    cli::cli_abort(
      "Could not locate the pair-level SD formula while preparing the Julia covariance route."
    )
  }
  payload$formula[[sd_idx]] <- sub(
    "sd_relmat", "sd", payload$formula[[sd_idx]], fixed = TRUE
  )
  payload$structured_sd_scales <- stats::setNames(1, term$label)
  payload
}

drmTMB_julia_binomial_phylo_interaction_sd_bridge <- function(
  formula, family, data, env, weights_missing, control, impute, missing,
  REML = FALSE, call
) {
  if (!isTRUE(weights_missing) || !is.null(impute)) {
    cli::cli_abort(c(
      "The Julia Binomial phylogenetic-interaction SD route does not support weights or imputation.",
      i = "Use native {.code engine = \"tmb\"} for weighted or imputed fits."
    ))
  }
  missing_control <- drm_parse_missing_control(missing)
  if (!drm_julia_missing_supported(missing_control, "binomial")) {
    cli::cli_abort("The Julia Binomial phylogenetic-interaction SD route requires response dropping and complete predictors.")
  }
  if (!drm_julia_default_control(control)) {
    drm_julia_abort_nondefault_control(
      route = "Binomial phylogenetic-interaction SD",
      advice = "Use default optimizer controls for this Julia route."
    )
  }
  if (identical(missing_control$response, "drop")) {
    data <- drm_julia_drop_structured_missing(data, formula)
  }
  payload <- drm_julia_binomial_phylo_interaction_sd_payload(
    formula, data, env
  )
  family_tag <- drm_julia_structured_family_tag(
    "binomial", formula, link = family$link
  )
  payload$family_tag <- family_tag
  result <- drm_julia_call_structured(
    formula = payload$formula, family = family_tag, data = payload$data,
    matrix = payload$matrix, kwarg = payload$kwarg,
    options = payload$options
  )
  new_drmTMB_julia(
    result = result, call = call, formula = formula, family = family,
    data = data, family_type = "binomial",
    structured_sd_scales = payload$structured_sd_scales,
    bridge_payload = payload, requested_REML = isTRUE(REML),
    effective_REML = FALSE
  )
}

# DRM.jl's Tweedie relmat SD route admits one mean random intercept with its
# matching predictor-dependent SD, fixed sigma and fixed power. Keep this
# separate from the ordinary Tweedie route and the general structured-family
# set so other Tweedie structured shapes remain refused.
drm_julia_tweedie_relmat_sd_route_admitted <- function(formula) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")
  sd_idx <- which(vapply(entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L)))
  mu_idx <- which(dpars == "mu")
  sigma_idx <- which(dpars == "sigma")
  nu_idx <- which(dpars == "nu")
  if (length(sd_idx) != 1L || length(mu_idx) != 1L ||
      length(sigma_idx) != 1L || length(nu_idx) != 1L ||
      length(entries) != 4L || anyDuplicated(dpars)) {
    return(FALSE)
  }
  sd_entry <- entries[[sd_idx]]
  target <- tryCatch(parse_sd_lhs(sd_entry$lhs), error = function(e) NULL)
  if (is.null(target) || !identical(target$fun, "sd_relmat") ||
      !identical(target$level, "relmat") || !is.na(target$target_dpar) ||
      !is.na(target$target_coef) || !is.na(target$target_block)) {
    return(FALSE)
  }
  if (!setequal(dpars, c("mu", "sigma", "nu", sd_entry$dpar)) ||
      !drm_julia_is_intercept_rhs(entries[[sigma_idx]]$rhs) ||
      !drm_julia_is_intercept_rhs(entries[[nu_idx]]$rhs)) {
    return(FALSE)
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) return(FALSE)
  term <- terms[[1L]]
  identical(term$type, "relmat") && identical(term$dpar, "mu") &&
    identical(term$group, target$group) &&
    identical(term$coef_names, "(Intercept)") &&
    length(entries[[mu_idx]]$structured) == 1L &&
    length(extract_random_mu_terms(entries[[mu_idx]]$rhs, "mu")$terms) == 0L
}

drm_julia_formula_spec <- function(formula, phylo_payload = NULL) {
  dpars <- vapply(formula$entries, `[[`, character(1L), "dpar")
  # Location-scale-scale parts are identified from their parsed LHS. Their
  # canonical dpar labels may contain quoted selectors, so string-shape
  # matching loses valid target identity (and rejects nested Julia markers).
  is_lss <- vapply(formula$entries, function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, logical(1L))
  bad <- setdiff(dpars[!is_lss], julia_bridge_supported_dpars())
  if (length(bad) > 0L) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cannot marshal formula parameter{?s}: {.val {bad}}.",
      i = "Use the native {.code engine = \"tmb\"} path for random-effect scale formulas, corpair formulas, or unsupported syntax."
    ))
  }

  out <- stats::setNames(
    vector("list", length(formula$entries)),
    dpars
  )
  coupled_phylo_tag <- phylo_payload$coupled_phylo_tag %||% NULL
  for (i in seq_along(formula$entries)) {
    entry <- formula$entries[[i]]
    if (!is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)) {
      target <- parse_sd_lhs(entry$lhs)
      if (identical(target$fun, "sd_animal") &&
          identical(target$level, "animal")) {
        # The Julia bridge treats this as a marker-keyed LSS entry, not a
        # regression dpar named `sd_animal(id)`.
        # Preserve coefficient selectors so independent animal intercept and
        # slope SD formulas remain distinct when the Julia formula is marshalled.
        names(out)[[i]] <- drm_julia_formula_lhs(entry)
      } else if (identical(target$fun, "sd_relmat") &&
                 identical(target$level, "relmat")) {
        names(out)[[i]] <- drm_julia_formula_lhs(entry)
      }
    }
    out[[i]] <- drm_julia_formula_entry(
      entry,
      coupled_phylo_tag = coupled_phylo_tag
    )
  }
  # A selector-bearing ordinary SD target cannot be marshalled as a keyed
  # formula part: DRM.jl's bridge recognises LSS keys such as `sd(id)`, while
  # `sd(id, coef(x)) = ...` is parsed as a Julia function definition. Send the
  # univariate mu + ordinary iid SD route as positional formula parts instead;
  # DRM.jl identifies each SD target from its formula LHS, including `coef()`.
  # This also permits several coefficient-specific SD formulas for one group.
  ordinary_sd_selector_route <- length(dpars[!is_lss]) == 1L &&
    identical(dpars[!is_lss], "mu") &&
    all(vapply(which(is_lss), function(i) {
      target <- tryCatch(parse_sd_lhs(formula$entries[[i]]$lhs),
                         error = function(e) NULL)
      !is.null(target) && identical(target$fun, "sd") &&
        is.na(target$level) && identical(target$target_dpar, "mu") &&
        !is.na(target$target_coef) && is.na(target$target_block)
    }, logical(1L))) &&
    length(which(is_lss)) > 0L
  if (ordinary_sd_selector_route) {
    return(unname(vapply(out, identity, character(1L))))
  }
  out
}

drm_julia_formula_entry <- function(entry, coupled_phylo_tag = NULL,
                                    keep_block_label = FALSE) {
  rhs <- drm_julia_strip_phylo_tree(entry$rhs)
  if (!is.null(coupled_phylo_tag)) {
    rhs <- drm_julia_rewrite_coupled_phylo(rhs, coupled_phylo_tag)
  } else if (!keep_block_label) {
    rhs <- drm_julia_collapse_phylo_block(rhs)
  }
  rhs <- deparse1(
    drm_julia_rewrite_meta_V(
      rhs
    )
  )
  if (!is.na(entry$response)) {
    return(paste(entry$response, "~", rhs))
  }
  paste(drm_julia_formula_lhs(entry), "~", rhs)
}

# R's public selector is string-valued, whereas StatsModels' Julia formula
# grammar needs a syntactic marker. `coef(intercept)` names the intercept and
# `coef(x)` names a simple slope term; the Julia parser treats this FunctionTerm
# as metadata and never evaluates it as a coefficient extractor.
drm_julia_formula_lhs <- function(entry) {
  if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) {
    return(entry$dpar)
  }
  target <- parse_sd_lhs(entry$lhs)
  if (identical(target$fun, "sd_animal") &&
      identical(target$level, "animal")) {
    if (!is.na(target$target_coef)) {
      member <- if (identical(target$target_coef, "(Intercept)")) {
        "intercept"
      } else {
        target$target_coef
      }
      if (!grepl("^[A-Za-z.][A-Za-z0-9._]*$", member)) {
        cli::cli_abort(c(
          "The Julia bridge can only marshal simple random-effect coefficient selectors.",
          "x" = "The selected term {.val {target$target_coef}} cannot be represented as {.code coef(term)} in a Julia formula."
        ))
      }
      return(paste0("sd(", target$group, ", animal, coef(", member, "))"))
    }
    return(paste0("sd(", target$group, ", animal)"))
  }
  if (identical(target$fun, "sd_relmat") &&
      identical(target$level, "relmat")) {
    if (is.na(target$target_coef)) {
      return(paste0("sd(", target$group, ", relmat)"))
    }
    member <- target$target_coef
    if (!grepl("^[A-Za-z.][A-Za-z0-9._]*$", member)) {
      cli::cli_abort(c(
        "The Julia bridge can only marshal simple random-effect coefficient selectors.",
        "x" = "The selected term {.val {member}} cannot be represented as {.code coef(term)} in a Julia formula."
      ))
    }
    return(paste0("sd(", target$group, ", relmat, coef(", member, "))"))
  }
  if (!identical(target$fun, "sd") || !is.na(target$level)) {
    return(entry$dpar)
  }
  if (!is.na(target$target_block)) {
    cli::cli_abort("The Julia bridge does not yet marshal labelled SD blocks.")
  }
  if (identical(target$target_dpar, "sigma")) {
    if (is.na(target$target_coef) ||
        identical(target$target_coef, "(Intercept)")) {
      return(paste0("sd(", target$group, ", sigma)"))
    }
    member <- target$target_coef
    if (!grepl("^[A-Za-z.][A-Za-z0-9._]*$", member)) {
      cli::cli_abort(c(
        "The Julia bridge can only marshal simple random-effect coefficient selectors.",
        "x" = "The selected term {.val {target$target_coef}} cannot be represented as {.code coef(term)} in a Julia formula."
      ))
    }
    # The family-specific admission checks decide which sigma targets are
    # supported. Preserve a selected coefficient here so Gamma sigma slopes
    # reach Julia as `sd(group, sigma, coef(term))`.
    return(paste0("sd(", target$group, ", sigma, coef(", member, "))"))
  }
  if (is.na(target$target_coef)) {
    return(paste0("sd(", target$group, ")"))
  }
  member <- target$target_coef
  if (identical(member, "(Intercept)")) {
    member <- "intercept"
  }
  if (!grepl("^[A-Za-z.][A-Za-z0-9._]*$", member)) {
    cli::cli_abort(c(
      "The Julia bridge can only marshal simple random-effect coefficient selectors.",
      "x" = "The selected term {.val {target$target_coef}} cannot be represented as {.code coef(term)} in a Julia formula."
    ))
  }
  paste0("sd(", target$group, ", coef(", member, "))")
}

# Keep target-specific Julia parameter blocks stable across formula order and
# suitable for bridge coefficient names. This is the hex encoding of the same
# `(group, level, dpar, member, block)` tuple stored in DRM.jl's SD descriptor.
drm_julia_sd_target_block <- function(target, disambiguate = FALSE) {
  if (
    all(is.na(c(
      target$target_dpar, target$target_coef, target$target_block
    ))) &&
      !isTRUE(disambiguate)
  ) {
    return("sd")
  }
  member <- if (is.na(target$target_coef)) {
    "none"
  } else if (identical(target$target_coef, "(Intercept)")) {
    "intercept"
  } else {
    target$target_coef
  }
  level <- if (is.na(target$level)) "iid" else target$level
  dpar <- if (is.na(target$target_dpar)) "mu" else target$target_dpar
  block <- if (is.na(target$target_block)) "none" else target$target_block
  identity <- enc2utf8(paste(target$group, level, dpar, member, block, sep = "|"))
  bytes <- as.integer(charToRaw(identity))
  paste0("sdtarget_", paste(sprintf("%02x", bytes), collapse = ""))
}

# Structured selectors are metadata on the parsed target, while `target$dpar`
# intentionally retains its legacy base name. Give multi-coefficient structured
# fits the same selector-qualified public key used by native fits.
drm_julia_sd_public_dpar <- function(target) {
  if (any(!is.na(c(target$target_dpar, target$target_coef,
                   target$target_block)))) {
    return(format_sd_lhs_dpar(
      target$fun, target$group, target$target_dpar,
      target$target_coef, target$target_block
    ))
  }
  target$dpar
}

# Resolve the formula's stable target identity to the block name this fitted
# Julia object actually exposes. A sole ordinary SD target uses `sd`; multiple
# targets retain their descriptor-derived keys.
drm_julia_sd_fit_block <- function(object, target) {
  if (identical(target$fun, "sd") && is.na(target$level) &&
      drm_julia_binomial_phylo_ordinary_sd_route_admitted(
        object$formula
      )) {
    return("sd")
  }
  if (identical(target$fun, "sd_phylo") &&
      identical(target$level, "phylogenetic_interaction") &&
      is.list(object$coefficients) && "sd" %in% names(object$coefficients)) {
    return("sd")
  }
  if (
    target$fun %in% c("sd", "sd_phylo") &&
      identical(target$level, "phylogenetic")
  ) {
    return("sd_phylo")
  }
  if (identical(target$fun, "sd_animal") &&
      identical(target$level, "animal") &&
      is.list(object$coefficients) && "sd" %in% names(object$coefficients)) {
    return("sd")
  }
  if (identical(target$fun, "sd_relmat") && identical(target$level, "relmat") &&
      is.list(object$coefficients) && "sd" %in% names(object$coefficients)) {
    return("sd")
  }
  if (identical(target$fun, "sd_spatial") && identical(target$level, "spatial") &&
      is.list(object$coefficients) && "sd" %in% names(object$coefficients)) {
    return("sd")
  }
  entries <- object$formula$entries
  sd_targets <- Filter(function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
  }, entries)
  key <- drm_julia_sd_target_block(
    target,
    disambiguate = length(sd_targets) > 1L
  )
  if (!identical(target$fun, "sd") || !is.na(target$level)) return(key)
  has_sd <- if (is.list(object$coefficients)) {
    "sd" %in% names(object$coefficients)
  } else if (is.atomic(object$coefficients) && !is.null(names(object$coefficients))) {
    any(drm_julia_split_coef_name(names(object$coefficients))$dpar == "sd")
  } else {
    FALSE
  }
  if (has_sd && length(sd_targets) == 1L) "sd" else key
}

# DRM.jl's StatsModels parser accepts positional `meta_V(v)` (Workflow G
# fixture spelling) but rejects R's named-kwarg deparse `meta_V(V = v)` and
# namespaced `drmTMB::meta_V(...)`.
drm_julia_rewrite_meta_V <- function(expr) {
  if (!is.call(expr)) {
    return(expr)
  }
  parts <- as.list(expr)
  head <- parts[[1L]]
  is_meta <- FALSE
  if (is.name(head) && identical(as.character(head), "meta_V")) {
    is_meta <- TRUE
  } else if (
    is.call(head) &&
      identical(head[[1L]], as.name("::")) &&
      length(head) >= 3L &&
      identical(as.character(head[[3L]]), "meta_V")
  ) {
    is_meta <- TRUE
  }
  if (is_meta) {
    nm <- names(parts)
    if (!is.null(nm) && any(nm == "V", na.rm = TRUE)) {
      v_idx <- which(nm == "V")[[1L]]
      return(call("meta_V", parts[[v_idx]]))
    }
    if (length(parts) >= 2L) {
      return(call("meta_V", parts[[2L]]))
    }
  }
  parts[-1L] <- lapply(parts[-1L], drm_julia_rewrite_meta_V)
  as.call(parts)
}

drm_julia_call_bridge <- function(
  formula,
  family,
  data,
  tree = NULL,
  options = list()
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }

  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_drm_bridge",
    formula,
    family,
    as.list(data),
    tree,
    if (length(options) == 0L) NULL else options
  )
}

drm_julia_call_conditional_gaussian_components <- function(
  formula,
  family,
  data,
  tree = NULL,
  options = list()
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }

  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_drm_bridge_conditional_gaussian_components",
    formula,
    family,
    as.list(data),
    tree,
    if (length(options) == 0L) NULL else options
  )
}

## Historical private callers retain the old R helper name; setup defines the
## corresponding Julia alias alongside the v2 components entry point.
drm_julia_call_conditional_gaussian_ri <- drm_julia_call_conditional_gaussian_components

drm_julia_call_q2_phylo_point_export <- function(
  Y,
  X,
  species,
  tree,
  options = list()
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} q2 phylo diagnostics require the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }
  Y <- drm_julia_as_matrix(Y)
  X <- drm_julia_as_matrix(X)
  if (ncol(Y) != 2L) {
    cli::cli_abort(
      "{.fn drm_julia_call_q2_phylo_point_export} requires {.arg Y} to have exactly two columns."
    )
  }
  if (nrow(X) != nrow(Y)) {
    cli::cli_abort(
      "{.fn drm_julia_call_q2_phylo_point_export} requires {.arg X} and {.arg Y} to have the same number of rows."
    )
  }
  species <- as.character(species)
  if (length(species) != nrow(Y)) {
    cli::cli_abort(
      "{.fn drm_julia_call_q2_phylo_point_export} requires {.arg species} to have one value per row of {.arg Y}."
    )
  }
  info <- validate_phylo_tree(tree, species = species)
  tree_payload <- drm_julia_phylo_tree_payload(tree, info = info)
  species_index <- match(species, tree_payload$tip_order)
  if (anyNA(species_index)) {
    cli::cli_abort(
      "{.fn drm_julia_call_q2_phylo_point_export} could not map every species to the phylogenetic tree tips."
    )
  }

  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_drm_bridge_q2_phylo",
    Y,
    X,
    as.integer(species_index),
    tree_payload$newick,
    if (length(options) == 0L) NULL else options
  )
}

# Family tag for a bridge refit. Fits saved before `family_tag` was stored fall
# back to `model_type`, with the labels the bridge changes mapped back.
drm_julia_replay_family_tag <- function(object) {
  tag <- object$bridge_payload$family_tag
  if (!is.null(tag)) {
    return(tag)
  }
  model_type <- object$model$model_type
  if (identical(model_type, "hurdle_nbinom2")) {
    return("truncated_nbinom2")
  }
  if (identical(model_type, "binomial") &&
      isTRUE(object$family$link %in% c("probit", "cloglog"))) {
    return(paste0("binomial_", object$family$link))
  }
  model_type
}

drm_julia_call_inference <- function(
  object,
  target,
  method,
  level,
  R,
  seed,
  threads
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} inference requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }
  payload <- object$bridge_payload
  if (is.null(payload) || is.null(payload$tree)) {
    cli::cli_abort(c(
      "Julia-engine profile and bootstrap intervals require a stored bridge payload.",
      i = "Refit the Gaussian phylogenetic model with {.code engine = \"julia\"} before calling {.fn confint}."
    ))
  }

  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_drm_bridge_inference",
    payload$formula,
    drm_julia_replay_family_tag(object),
    as.list(payload$data),
    payload$tree,
    if (length(payload$options) == 0L) NULL else payload$options,
    method,
    level,
    as.integer(R),
    seed,
    threads,
    if (identical(object$model$model_type, "biv_gaussian")) {
      NULL
    } else {
      paste0("sd:", target$tmb_parameter[[1L]])
    }
  )
}

# Ordinary fixed-effect profile / bootstrap intervals (#460). A different
# Julia entry point (`drmTMB_drm_bridge_fixef_inference`, registered in
# drm_julia_setup()) than the phylogenetic SD target's
# `drmTMB_drm_bridge_inference` -- that one is scoped to the SD row and its
# picker explicitly refuses fixed-effect rows. `target` is the single
# `target_class == "fixed-effect"` row selected in confint.drmTMB_julia().
# Unlike the SD target, the structured provider is optional here: refitting
# from `payload$formula` / `payload$data` uses `payload$tree` for `phylo()`, or
# one retained `payload$matrix` as K / A / coords for the general-covariance
# structured route.
#
# A8b: the residual-only bivariate Gaussian route reaches this function
# UNCHANGED. `object$model$model_type` is "biv_gaussian", which the Julia shim
# hands to `DRM._bridge_family` (-> `Gaussian()`) and `DRM._bridge_formula`
# (-> a `BivariateDrmFormula`); `payload$tree` / `$matrix` are NULL, so no
# provider is forwarded; and `target$dpar` is one of mu1/mu2/sigma1/sigma2/
# rho12, which `DRM.profile_result` / `DRM.bootstrap_result` select by block
# name exactly as they do for a univariate `mu`. Nothing here is bivariate-aware
# and nothing needs to be -- the readiness split lives in
# `drm_julia_wald_targets()`.
drm_julia_call_fixef_inference <- function(
  object,
  target,
  method,
  level,
  R,
  seed,
  threads
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} inference requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }
  payload <- object$bridge_payload
  if (is.null(payload)) {
    cli::cli_abort(c(
      "Julia-engine profile and bootstrap intervals require a stored bridge payload.",
      i = "Refit the model with {.code engine = \"julia\"} before calling {.fn confint}."
    ))
  }
  target$term[[1L]] <- drm_julia_public_inference_term(
    object, target$dpar[[1L]], target$term[[1L]]
  )
  K <- if (identical(payload$kwarg, "K")) payload$matrix else NULL
  A <- if (identical(payload$kwarg, "A")) payload$matrix else NULL
  coords <- if (identical(payload$kwarg, "coords")) payload$matrix else NULL
  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_drm_bridge_fixef_inference",
    payload$formula,
    drm_julia_replay_family_tag(object),
    as.list(payload$data),
    payload$tree,
    K,
    A,
    coords,
    if (length(payload$options) == 0L) NULL else payload$options,
    method,
    level,
    as.integer(R),
    seed,
    threads,
    target$dpar[[1L]],
    target$term[[1L]]
  )
}

drm_julia_phylo_payload <- function(formula, family_type, data, env) {
  phylo_terms <- unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) identical(term$type, "phylo"),
        entry$structured
      )
    }),
    recursive = FALSE
  )
  if (length(phylo_terms) == 0L) {
    return(NULL)
  }
  bivariate <- FALSE
  bivariate_dimension <- NA_character_
  locscale_mode <- NA_character_
  coupled_phylo_tag <- NULL
  # Univariate Gaussian keeps the verified sparse all-node route. Poisson, NB2,
  # Gamma, Beta, and Binomial add the non-Gaussian phylo (count / location-scale /
  # mean-only) routes; bivariate Gaussian (q=4 PLSM) admits intercept phylo on
  # mu1/mu2/sigma1/sigma2 sharing ONE tree + grouping factor. All marshal the same
  # tree + group payload. The phylo-only set is shared with `drm_julia_family_tag`.
  phylo_families <- c("gaussian", drm_julia_phylo_only_families())
  if (family_type %in% phylo_families) {
    mu_phylo_terms <- Filter(
      function(term) {
        identical(term$type, "phylo") && identical(term$dpar, "mu")
      },
      phylo_terms
    )
    sigma_phylo_terms <- Filter(
      function(term) {
        identical(term$type, "phylo") && identical(term$dpar, "sigma")
      },
      phylo_terms
    )

    # Cluster 4: location-scale phylo. Gaussian admits the sigma-only REML path
    # (`sigma ~ phylo(1 | g)`) and the balanced mu+sigma path. The latter routes
    # to DRM.jl's coupled `(1|tag|phylo(g))` engine for the location-scale family
    # set. These branches are validated BEFORE the intercept-only guard below so
    # the check on sigma phylo terms is bypassed for these sub-paths.
    if (
      length(mu_phylo_terms) == 0L &&
        length(sigma_phylo_terms) == 1L &&
        identical(family_type, "gaussian")
    ) {
      sigma_term <- sigma_phylo_terms[[1L]]
      if (!identical(sigma_term$coef_names, "(Intercept)")) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} sigma-only phylo REML supports only an intercept phylo term on sigma.",
          i = "Use {.code sigma ~ phylo(1 | group, tree = tree)}."
        ))
      }
      rep_term <- sigma_term
      labels <- sigma_term$label
      locscale_mode <- "sigma_only"
    } else if (
      length(mu_phylo_terms) == 1L &&
        length(sigma_phylo_terms) == 1L &&
        family_type %in% drm_julia_locscale_phylo_families()
    ) {
      mu_term <- mu_phylo_terms[[1L]]
      sigma_term <- sigma_phylo_terms[[1L]]
      if (
        !identical(mu_term$coef_names, "(Intercept)") ||
          !identical(sigma_term$coef_names, "(Intercept)")
      ) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} location-scale phylo (cluster 4) supports only intercept phylo terms on mu and sigma.",
          i = "Use {.code phylo(1 | group, tree = tree)} on both {.code mu} and {.code sigma}."
        ))
      }
      if (
        !identical(mu_term$group, sigma_term$group) ||
          !identical(mu_term$tree, sigma_term$tree)
      ) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} location-scale phylo (cluster 4) requires the mu and sigma {.fn phylo} terms to share the same group and tree.",
          i = "Use the same {.fn phylo} call in both {.code mu} and {.code sigma} formulas."
        ))
      }
      if (!identical(mu_term$covariance_label, sigma_term$covariance_label)) {
        cli::cli_abort(c(
          "Julia-engine location-scale phylo requires matching covariance labels on {.code mu} and {.code sigma}.",
          i = "Use one shared label, or omit the label from both {.fn phylo} terms."
        ))
      }
      rep_term <- mu_term
      labels <- c(mu_term$label, sigma_term$label)
      locscale_mode <- "phylo_locscale"
      if (!identical(family_type, "gaussian")) {
        coupled_phylo_tag <- mu_term$covariance_label %||%
          "drmTMB_phylo_locscale"
      }
    } else {
      # Standard intercept-only phylo on mu, plus the Binomial slope-only
      # direct-SD route admitted below.
      if (length(phylo_terms) != 1L) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} currently supports one {.fn phylo} term.",
          i = "Use native {.code engine = \"tmb\"} for multiple phylogenetic terms."
        ))
      }
      term <- phylo_terms[[1L]]

      # Cluster 3: structured slope phylo(1+x|g) on mu for NB2/Gamma/Beta/Poisson.
      # Allow multi-entry coef_names (intercept + slope) for the slope families.
      slope_families <- drm_julia_slope_phylo_families()
      is_slope <- identical(term$dpar, "mu") &&
        length(term$coef_names) == 2L &&
        identical(term$coef_names[[1L]], "(Intercept)") &&
        family_type %in% slope_families
      binomial_slope_only <- identical(family_type, "binomial") &&
        drm_julia_binomial_phylo_sd_slope_route_admitted(
          formula, data = data
        )
      if (
        !identical(term$dpar, "mu") ||
          (!identical(term$coef_names, "(Intercept)") && !is_slope &&
            !binomial_slope_only)
      ) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} currently supports {.code phylo(1 | group, tree = tree)} on Binomial models only with a matching phylogenetic {.fn sd} formula, and {.code phylo(1+x | group, tree = tree)} on the documented count and continuous-family routes.",
          i = "For a Binomial random slope, use one numeric slope-only {.code phylo(0 + x | group, tree = tree)} term with a matching {.code sd(group, level = \"phylogenetic\") ~ ...} formula. Use native {.code engine = \"tmb\"} for other phylogenetic slope shapes."
        ))
      }
      if (!is_slope && !binomial_slope_only) {
        sigma_entries <- Filter(
          function(entry) identical(entry$dpar, "sigma"),
          formula$entries
        )
        # A predictor-dependent residual scale alongside a phylogenetic mean
        # effect used to be fenced here because DRM.jl's route for it was
        # NUMERICALLY BROKEN (DRM.jl #548: it returned logLik +1.1e105 with
        # converged = TRUE where the true value was -70.38). That is fixed --
        # DRM.jl now assembles the marginal densely and reproduces this engine
        # to 7 significant figures on the shared fixture -- so the fence is
        # lifted for `sigma ~ x`. A single phylogenetic LSS component selects
        # the sparse O(p) whole-tree engine above 500 species; only the forced
        # dense fallback and current multi-component route retain a 5000-row cap.
        has_lss <- any(grepl(
          "^sd(_phylo)?\\([^()]+\\)$",
          vapply(formula$entries, `[[`, character(1L), "dpar")
        ))
        if (
          !has_lss &&
            length(sigma_entries) > 0L &&
            !all(vapply(
              sigma_entries,
              function(entry) drm_julia_is_intercept_rhs(entry$rhs),
              logical(1L)
            ))
        ) {
          locscale_mode <- "phylo_hetero_sigma"
        }
        locscale_mode <- "mean_only"
      } else {
        locscale_mode <- "phylo_slope"
      }
      rep_term <- term
      labels <- term$label
    }
  } else if (identical(family_type, "biv_gaussian")) {
    allowed <- c("mu1", "mu2", "sigma1", "sigma2")
    dpars <- vapply(phylo_terms, `[[`, character(1L), "dpar")
    if (!all(dpars %in% allowed)) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} routes bivariate {.fn phylo} only on {.val {allowed}}.",
        x = "Unsupported phylogenetic axis: {.val {setdiff(dpars, allowed)}}.",
        i = "Use native {.code engine = \"tmb\"} for phylogenetic {.code rho12} or other axes."
      ))
    }
    bivariate_dimension <- if (setequal(dpars, c("mu1", "mu2"))) {
      "q2"
    } else if (setequal(dpars, allowed)) {
      "q4"
    } else {
      NA_character_
    }
    if (is.na(bivariate_dimension)) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} requires either q2 {.code mu1/mu2} or q4 all-four-axis bivariate {.fn phylo} cells.",
        x = "Phylogenetic axes supplied: {.val {dpars}}.",
        i = "Use native {.code engine = \"tmb\"} for one-axis or three-axis partial bivariate phylogenetic structure."
      ))
    }
    if (
      !all(vapply(
        phylo_terms,
        function(t) identical(t$coef_names, "(Intercept)"),
        logical(1L)
      ))
    ) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} currently supports only intercept {.code phylo(1 | group, tree = tree)} terms in bivariate q2/q4 routes.",
        i = "Use native {.code engine = \"tmb\"} for phylogenetic slopes in the location-scale model."
      ))
    }
    groups <- vapply(phylo_terms, `[[`, character(1L), "group")
    trees <- vapply(phylo_terms, `[[`, character(1L), "tree")
    tolerances <- vapply(
      phylo_terms,
      function(t) if (is.null(t$tolerance)) sqrt(.Machine$double.eps) else t$tolerance,
      double(1L)
    )
    if (
      length(unique(groups)) != 1L ||
        length(unique(trees)) != 1L ||
        length(unique(tolerances)) != 1L
    ) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} requires all bivariate {.fn phylo} terms to share one tree, grouping factor, and tolerance.",
        i = "Use native {.code engine = \"tmb\"} for heterogeneous phylogenetic structure across axes."
      ))
    }
    rep_term <- phylo_terms[[1L]]
    labels <- vapply(phylo_terms, `[[`, character(1L), "label")
    bivariate <- TRUE
  } else {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} can marshal {.fn phylo} only for univariate Gaussian, Poisson, NB2, Gamma, Beta, Binomial, or bivariate Gaussian (q=4) fits.",
      i = "Use native {.code engine = \"tmb\"} for other phylogenetic fits until the bridge has parity tests."
    ))
  }

  if (!rep_term$group %in% names(data)) {
    cli::cli_abort(
      "Phylogenetic grouping variable {.field {rep_term$group}} was not found in {.arg data}."
    )
  }

  tree <- get(rep_term$tree, envir = env, inherits = TRUE)
  tolerance <- if (is.null(rep_term$tolerance)) {
    sqrt(.Machine$double.eps)
  } else {
    rep_term$tolerance
  }
  species <- as.character(data[[rep_term$group]])
  cache <- drm_julia_phylo_payload_cache
  if (
    !is.null(cache$full_tree) &&
      identical(cache$full_tree, tree) &&
      identical(cache$full_group, rep_term$group) &&
      identical(cache$full_label, labels) &&
      identical(cache$full_bivariate_dimension, bivariate_dimension) &&
      identical(cache$full_family_type, family_type) &&
      identical(cache$full_locscale_mode, locscale_mode) &&
      identical(cache$full_coupled_phylo_tag, coupled_phylo_tag) &&
      identical(cache$full_species, species) &&
      identical(cache$full_tolerance, tolerance)
  ) {
    return(cache$full_payload)
  }

  info <- validate_phylo_tree(tree, species = species, tolerance = tolerance)
  tree_payload <- drm_julia_phylo_tree_payload(tree, info = info)
  row_order <- order(
    match(species, tree_payload$tip_order),
    seq_len(nrow(data))
  )

  payload <- list(
    newick = tree_payload$newick,
    group = rep_term$group,
    row_order = row_order,
    bivariate = bivariate,
    bivariate_dimension = bivariate_dimension,
    family_type = family_type,
    locscale_mode = locscale_mode,
    coupled_phylo_tag = coupled_phylo_tag,
    structured_sd_scales = stats::setNames(
      rep(tree_payload$sd_scale, length(labels)),
      labels
    )
  )
  cache$full_tree <- tree
  cache$full_group <- rep_term$group
  cache$full_label <- labels
  cache$full_bivariate_dimension <- bivariate_dimension
  cache$full_family_type <- family_type
  cache$full_locscale_mode <- locscale_mode
  cache$full_coupled_phylo_tag <- coupled_phylo_tag
  cache$full_species <- species
  cache$full_tolerance <- tolerance
  cache$full_payload <- payload
  payload
}

drm_julia_phylo_tree_payload <- function(tree, info = NULL) {
  cache <- drm_julia_phylo_payload_cache
  if (!is.null(cache$tree) && identical(cache$tree, tree)) {
    return(cache$payload)
  }
  if (is.null(info)) {
    info <- validate_phylo_tree(tree)
  }
  payload <- drm_julia_phylo_newick(tree, info = info)
  payload$sd_scale <- drm_julia_phylo_sd_scale(tree, info = info)
  cache$tree <- tree
  cache$payload <- payload
  payload
}

drm_julia_phylo_sd_scale <- function(tree, info = NULL) {
  if (is.null(info)) {
    info <- validate_phylo_tree(tree)
  }
  edge <- matrix(as.integer(tree$edge), ncol = 2L)
  edge_length <- as.numeric(tree$edge.length)
  children <- split(seq_len(nrow(edge)), edge[, 1L])
  depths <- rep(NA_real_, max(edge))
  depths[[info$root]] <- 0

  walk <- function(node) {
    child_edges <- children[[as.character(node)]]
    if (is.null(child_edges)) {
      return(invisible(NULL))
    }
    for (edge_index in child_edges) {
      child <- edge[[edge_index, 2L]]
      depths[[child]] <<- depths[[node]] + edge_length[[edge_index]]
      walk(child)
    }
    invisible(NULL)
  }

  walk(info$root)
  depths <- depths[seq_len(info$n_tip)]
  sqrt(mean(depths))
}

drm_julia_is_intercept_rhs <- function(rhs) {
  identical(rhs, 1) || identical(rhs, quote(1))
}

# Structured markers that carry an auxiliary object (tree / matrix / coords) as a
# named kwarg that DRM.jl receives separately, NOT in the formula. Each marker's
# entry lists the kwarg names to strip before deparsing the formula for the Julia
# bridge: `phylo(1 | g, tree = t)` -> `phylo(1 | g)`,
# `relmat(1 | g, K = K)` -> `relmat(1 | g)`, etc. Stripping also removes the
# object symbol from `all.vars`, so the bridge does not look for the matrix in
# `data`.
drm_julia_structured_marker_kwargs <- function() {
  list(
    phylo = "tree",
    relmat = c("K", "Q"),
    animal = c("A", "Ainv", "pedigree"),
    spatial = c("coords", "mesh")
  )
}

# Back-compat name kept for the phylo route; now strips the auxiliary-object
# kwarg from any structured marker (phylo / relmat / animal / spatial).
drm_julia_strip_phylo_tree <- function(expr) {
  drm_julia_strip_structured_kwargs(expr)
}

drm_julia_strip_structured_kwargs <- function(expr) {
  if (!is.call(expr)) {
    return(expr)
  }
  call <- as.list(expr)
  marker_kwargs <- drm_julia_structured_marker_kwargs()
  head <- call[[1L]]
  marker <- if (is.name(head)) as.character(head) else NULL
  if (!is.null(marker) && marker %in% names(marker_kwargs)) {
    drop <- marker_kwargs[[marker]]
    names_call <- names(call)
    if (is.null(names_call)) {
      keep <- rep(TRUE, length(call))
    } else {
      keep <- !(names_call %in% drop)
      keep[is.na(keep)] <- TRUE
    }
    call <- call[keep]
  } else {
    call[-1L] <- lapply(call[-1L], drm_julia_strip_structured_kwargs)
  }
  as.call(call)
}

# Collapse drmTMB's labelled covariance-block grammar `re | label | group` to
# DRM.jl's `re | group` inside structured-marker calls. DRM.jl implies the q2 or
# q4 Sigma_a from the axes sharing one structured marker + grouping factor, so
# the block label is dropped on the way across the bridge. The original R
# formula is still retained on the fitted object for extractor labels.
drm_julia_collapse_phylo_block <- function(expr) {
  if (!is.call(expr)) {
    return(expr)
  }
  parts <- as.list(expr)
  marker <- if (is.name(parts[[1L]])) as.character(parts[[1L]]) else NULL
  if (!is.null(marker) && marker %in% names(drm_julia_structured_marker_kwargs())) {
    nm <- names(parts)
    for (i in seq_along(parts)) {
      if (i == 1L) {
        next
      }
      if (!is.null(nm) && !is.na(nm[[i]]) && nzchar(nm[[i]])) {
        next
      }
      bar <- parts[[i]]
      if (
        is.call(bar) &&
          identical(bar[[1L]], as.name("|")) &&
          length(bar) == 3L &&
          is.call(bar[[2L]]) &&
          identical(bar[[2L]][[1L]], as.name("|")) &&
          length(bar[[2L]]) == 3L
      ) {
        parts[[i]] <- call("|", bar[[2L]][[2L]], bar[[3L]])
      }
      break
    }
    return(as.call(parts))
  }
  parts[-1L] <- lapply(parts[-1L], drm_julia_collapse_phylo_block)
  as.call(parts)
}

# DRM.jl's non-Gaussian location-scale route requires an explicit shared
# `(1 | tag | phylo(group))` term on both axes. A shared R covariance label is
# preserved; the already-admitted unlabelled paired case gets one internal tag.
drm_julia_rewrite_coupled_phylo <- function(expr, coupled_phylo_tag) {
  if (!is.call(expr)) {
    return(expr)
  }
  parts <- as.list(expr)
  marker <- if (is.name(parts[[1L]])) as.character(parts[[1L]]) else NULL
  if (identical(marker, "phylo")) {
    for (i in seq_along(parts)[-1L]) {
      bar <- parts[[i]]
      if (!is.call(bar) || !identical(bar[[1L]], as.name("|")) || length(bar) != 3L) {
        next
      }
      re <- if (
        is.call(bar[[2L]]) &&
          identical(bar[[2L]][[1L]], as.name("|")) &&
          length(bar[[2L]]) == 3L
      ) {
        bar[[2L]][[2L]]
      } else {
        bar[[2L]]
      }
      return(call(
        "|",
        call("|", re, as.name(coupled_phylo_tag)),
        call("phylo", bar[[3L]])
      ))
    }
  }
  parts[-1L] <- lapply(
    parts[-1L],
    drm_julia_rewrite_coupled_phylo,
    coupled_phylo_tag = coupled_phylo_tag
  )
  as.call(parts)
}

drm_julia_newick_label <- function(label) {
  if (!is.character(label) || length(label) != 1L || is.na(label) || !nzchar(label)) {
    cli::cli_abort("Phylogenetic Newick labels must be one non-missing, nonempty character string.")
  }
  if (grepl("^[A-Za-z0-9_.-]+$", label)) {
    return(label)
  }
  paste0("'", gsub("'", "''", label, fixed = TRUE), "'")
}

drm_julia_phylo_newick <- function(tree, info = NULL) {
  if (is.null(info)) {
    info <- validate_phylo_tree(tree)
  }
  if (any(tree$edge.length <= 0)) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires positive phylogenetic branch lengths."
    )
  }
  edge <- matrix(as.integer(tree$edge), ncol = 2L)
  children <- split(seq_len(nrow(edge)), edge[, 1L])
  child_counts <- lengths(children)
  if (any(child_counts < 2L)) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires at least two children per internal node; unary nodes are not supported."
    )
  }
  edge_length_by_child <- stats::setNames(
    tree$edge.length,
    as.character(edge[, 2L])
  )
  tip_order <- character()
  node_newick <- function(node) {
    if (node <= info$n_tip) {
      tip_label <- tree$tip.label[[node]]
      tip_order <<- c(tip_order, tip_label)
      label <- drm_julia_newick_label(tip_label)
    } else {
      child_edges <- children[[as.character(node)]]
      child_nodes <- edge[child_edges, 2L]
      label <- paste0(
        "(",
        paste(vapply(child_nodes, node_newick, character(1L)), collapse = ","),
        ")"
      )
    }
    if (identical(node, info$root)) {
      return(label)
    }
    paste0(
      label,
      ":",
      format(
        edge_length_by_child[[as.character(node)]],
        scientific = FALSE,
        digits = 17L,
        trim = TRUE
      )
    )
  }

  newick <- paste0(node_newick(info$root), ";")
  list(newick = newick, tip_order = tip_order)
}

drm_julia_restore_row_order <- function(result, row_order) {
  if (is.null(row_order)) {
    return(result)
  }
  result <- as.list(result)
  restore <- order(row_order)
  for (field in c("fitted", "residuals", "sigma")) {
    result[[field]] <- drm_julia_restore_value_order(result[[field]], restore)
  }
  result
}

drm_julia_restore_value_order <- function(x, restore) {
  if (is.null(x)) {
    return(NULL)
  }
  if (is.matrix(x) && nrow(x) == length(restore)) {
    return(x[restore, , drop = FALSE])
  }
  if (is.atomic(x) && length(x) == length(restore)) {
    return(x[restore])
  }
  if (is.list(x)) {
    return(lapply(x, drm_julia_restore_value_order, restore = restore))
  }
  x
}

drm_julia_cran_lane_blocked <- function(
  is_interactive = interactive(),
  environ = Sys.getenv()
) {
  # A non-interactive R process is not necessarily a package check: ordinary
  # `Rscript` is a supported way to use engine = "julia".  R's
  # tools:::.check_packages() sets this exact marker while checking the package,
  # including its test subprocesses.  Do not infer a check lane from arbitrary
  # `_R_CHECK_*` switches: users and check runners may set those independently.
  env_value <- function(name) {
    value <- unname(environ[name])
    if (length(value) != 1L || is.na(value)) "" else as.character(value[[1L]])
  }
  !identical(env_value("DRMTMB_JULIA_TESTS"), "true") &&
    !isTRUE(as.logical(env_value("NOT_CRAN"))) &&
    !isTRUE(is_interactive) &&
    nzchar(env_value("_R_CHECK_PACKAGE_NAME_"))
}

# Once-per-session notice that the Julia route is experimental (#1328, Dinnage
# audit Md-K). `engine = "julia"` stays exported, but its status is fenced:
# experimental, with no widening of the bridge surface.
drm_julia_experimental_notice <- function() {
  if (isTRUE(drm_julia_setup_state$experimental_noticed)) {
    return(invisible(NULL))
  }
  drm_julia_setup_state$experimental_noticed <- TRUE
  cli::cli_inform(c(
    i = "{.code engine = \"julia\"} is experimental: it fits only the families and routes listed in {.code vignette(\"julia-engine\", package = \"drmTMB\")}, and it is not a drop-in replacement for the default {.code engine = \"tmb\"}.",
    i = "This notice is shown once per R session."
  ))
  invisible(NULL)
}

# One-time hint when parallel refits were requested but Julia was started
# single-threaded (JULIA_NUM_THREADS must be set BEFORE the first julia call,
# so the only remedy is a restart -- worth saying once, not per call).
drm_julia_threads_hint <- function(threads_requested, julia_threads) {
  jt <- suppressWarnings(as.integer(julia_threads[1L]))
  if (!isTRUE(threads_requested) || length(jt) == 0L || is.na(jt) || jt > 1L) {
    return(invisible(NULL))
  }
  if (isTRUE(drm_julia_setup_state$threads_hinted)) {
    return(invisible(NULL))
  }
  drm_julia_setup_state$threads_hinted <- TRUE
  cli::cli_inform(c(
    i = "{.code threads = TRUE} was requested, but Julia is running single-threaded, so refits run serially.",
    i = "For parallel profile/bootstrap: set {.code Sys.setenv(JULIA_NUM_THREADS = \"8\")} (or your core count) BEFORE the first {.code engine = \"julia\"} call in a fresh R session."
  ))
  invisible(NULL)
}

# The MIRROR of the hint above, and the one users actually needed. Setting
# JULIA_NUM_THREADS is necessary for parallel refits but NOT sufficient: the
# `threads` argument defaults to FALSE, so a user who sets the environment
# variable and expects parallelism gets serial refits and, before this, no
# indication whatever.
#
# That is not hypothetical. Our own setup guide labelled JULIA_NUM_THREADS "the
# multicore switch", which it is not, so a reader who followed it literally paid
# the memory cost of a threaded Julia and got none of the speed. Silence was the
# worst possible response: the user cannot tell a serial refit from a parallel
# one except by the clock.
drm_julia_serial_hint <- function(threads_requested, julia_threads) {
  jt <- suppressWarnings(as.integer(julia_threads[1L]))
  if (isTRUE(threads_requested) || length(jt) == 0L || is.na(jt) || jt <= 1L) {
    return(invisible(NULL))
  }
  if (isTRUE(drm_julia_setup_state$serial_hinted)) {
    return(invisible(NULL))
  }
  drm_julia_setup_state$serial_hinted <- TRUE
  cli::cli_inform(c(
    i = "Julia has {jt} threads available, but refits are running SERIALLY because {.code threads} defaults to {.code FALSE}.",
    i = "{.envvar JULIA_NUM_THREADS} alone does not parallelise refits -- pass {.code threads = TRUE} as well, e.g. {.code confint(fit, method = \"profile\", threads = TRUE)}."
  ))
  invisible(NULL)
}

drm_julia_validate_sd_unit_weights <- function(weights, n) {
  if (!is.numeric(weights) || length(weights) != n || any(!is.finite(weights)) || any(weights != 1))
    stop("SD priors through Julia require finite unit weights for every observation", call. = FALSE)
  invisible(NULL)
}

# Preserve user specification order when mapping expanded targets to v2 records.
drm_julia_prior_v2_options <- function(priors, resolved) {
  if (!is.list(priors) || !is.data.frame(resolved) || !nrow(resolved)) stop("Invalid v2 prior preview", call. = FALSE)
  specs <- records <- list()
  used <- logical(nrow(resolved))
  for (i in seq_along(priors)) {
    p <- priors[[i]]
    if (inherits(p, "drm_sd_prior")) {
      spec <- list(kind="ranef_sd_gamma", dpar=p$dpar, group=p$group, coef=p$coef,
        block_kind="iid_random_intercept", shape=as.double(p$shape), rate=as.double(p$rate), measure="natural_sd")
      at <- which(resolved$class == "sd_gamma" & resolved$dpar == p$dpar & resolved$group == p$group & !used)
      if (length(at) != 1L) stop("SD prior preview target is not unique", call. = FALSE)
      record <- c(list(spec_index=as.integer(i), kind=spec$kind, class="ranef_sd"), spec[c("dpar", "group", "coef", "block_kind", "shape", "rate", "measure")])
      records <- c(records, list(record)); used[at] <- TRUE
    } else if (inherits(p, "drm_fixed_prior")) {
      kind <- if (identical(p$kind, "normal")) "fixed_normal" else if (identical(p$kind, "ridge")) "fixed_ridge" else stop("Unknown fixed prior kind", call. = FALSE)
      spec <- list(kind=kind, dpar=p$dpar, coef=p$coef)
      if (identical(p$coef, "all")) spec$intercept <- p$intercept
      if (kind == "fixed_normal") { spec$mean <- as.double(p$mean); spec$sd <- as.double(p$sd) }
      else spec$lambda <- as.double(p$precision)
      mask <- resolved$class == "fixed" & resolved$dpar == p$dpar & !used
      mask[is.na(mask)] <- FALSE
      if (identical(p$coef, "all")) mask <- mask & !is.na(resolved$reason) & startsWith(resolved$reason, "all;")
      else mask <- mask & resolved$coefficient == p$coef
      at <- which(mask)
      if (!length(at) || (!identical(p$coef, "all") && length(at) != 1L)) stop("Fixed prior preview target is not unique", call. = FALSE)
      for (j in at) {
        record <- list(spec_index=as.integer(i), kind=kind, class="fixed", dpar=p$dpar, coef=resolved$coefficient[[j]])
        if (kind == "fixed_normal") { record$mean <- spec$mean; record$sd <- spec$sd }
        else record$lambda <- spec$lambda
        records <- c(records, list(record))
      }
      used[at] <- TRUE
    } else stop("Unknown v2 prior class", call. = FALSE)
    specs <- c(specs, list(spec))
  }
  if (!all(used)) stop("Unmatched v2 prior preview targets", call. = FALSE)
  list(prior_contract="parameter_priors_v2", priors_v2=specs, prior_expected_v2=records)
}

# Validate the v2 handshake before accepting any backend result.
drm_julia_validate_prior_v2_result <- function(result, expected, expected_coordinates = NULL, version = "v2") {
  fail <- function(what) stop(paste("Invalid Julia", version, "prior result:", what), call. = FALSE)
  if (!is.list(result) || is.null(names(result)) || anyDuplicated(names(result))) fail("duplicate or missing result fields")
  required <- c("prior_contract", "resolved_priors_v2", "working_coordinates", "working_values", "coefficients",
    "data_nll", "data_logLik", "loglik", "fixed_prior_penalty", "sd_prior_penalty", "penalized_objective",
    "data_gradient", "fixed_prior_gradient", "sd_prior_gradient", "penalized_gradient",
    "estim_method", "infocrit_basis")
  if (identical(version, "v3")) required <- c(setdiff(required, "resolved_priors_v2"), "resolved_priors_v3", "sd_prior_contributions")
  if (!all(required %in% names(result)) || any(vapply(result[required], is.null, logical(1)))) fail("missing result fields")
  if (!identical(result[["prior_contract"]], paste0("parameter_priors_", version))) fail("contract")
  if (!identical(result[["estim_method"]], "MAP") || !identical(result[["infocrit_basis"]], "unavailable")) fail("estimator status")
  normalize_record <- function(x) {
    if (!is.list(x) || is.null(names(x)) || anyDuplicated(names(x)) || !is.character(x$kind) || length(x$kind) != 1L) fail("invalid prior record")
    common <- c("spec_index", "kind", "class", "dpar", "coef")
    extra <- switch(x$kind, fixed_normal = c("mean", "sd"), fixed_ridge = "lambda",
      ranef_sd_gamma = c("group", "block_kind", "shape", "rate", "measure"), fail("prior kind"))
    keys <- c(common, extra)
    if (length(names(x)) != length(keys) || !setequal(names(x), keys)) fail("prior record fields")
    x <- x[keys]
    numeric_keys <- intersect(c("spec_index", "mean", "sd", "lambda", "shape", "rate"), keys)
    for (k in numeric_keys) {
      if (!is.numeric(x[[k]]) || length(x[[k]]) != 1L || !is.finite(x[[k]])) fail("prior record number")
      x[[k]] <- as.double(x[[k]])
    }
    for (k in setdiff(keys, numeric_keys)) {
      if (!is.character(x[[k]]) || length(x[[k]]) != 1L || is.na(x[[k]]) || !nzchar(x[[k]])) fail("prior record string")
    }
    x
  }
  actual <- result[[paste0("resolved_priors_", version)]]
  if (!is.list(expected) || !is.list(actual) || length(expected) == 0L || length(actual) != length(expected)) fail("prior record count")
  expected <- lapply(expected, normalize_record)
  if (!identical(lapply(actual, normalize_record), expected)) fail("prior records differ")
  sd_records <- Filter(function(x) identical(x$kind, "ranef_sd_gamma"), expected)
  if ((identical(version, "v2") && length(sd_records) != 1L) ||
      (identical(version, "v3") && !length(sd_records) %in% 1:2)) fail("SD prior record count")
  groups <- vapply(sd_records, `[[`, character(1), "group")
  if (anyDuplicated(groups)) fail("SD prior targets duplicated")
  for (record in sd_records) {
    if (!identical(record$class, "ranef_sd") || !identical(record$dpar, "mu") ||
        !identical(record$coef, "(Intercept)") || !identical(record$block_kind, "iid_random_intercept") ||
        !identical(record$measure, "natural_sd") || record$shape <= 1 || record$rate <= 0 ||
        record$spec_index < 1 || record$spec_index != floor(record$spec_index)) fail("SD prior target or parameters")
  }
  coords <- result[["working_coordinates"]]
  if (!is.character(coords) || !length(coords) || anyNA(coords) || any(!nzchar(coords)) || anyDuplicated(coords)) fail("working coordinates")
  if (!is.null(expected_coordinates) && !identical(coords, expected_coordinates)) fail("working coordinate identities")
  vec <- function(x, n, name) {
    if (!is.numeric(x) || length(x) != n || any(!is.finite(x))) fail(name)
    as.double(x)
  }
  n <- length(coords)
  working <- vec(result[["working_values"]], n, "working values")
  reported <- vec(result[["coefficients"]], n, "reported coefficients")
  if (!identical(working, reported)) fail("working values differ from reported coefficients")
  scalars <- c("data_nll", "data_logLik", "loglik", "fixed_prior_penalty", "sd_prior_penalty", "penalized_objective")
  for (k in scalars) vec(result[[k]], 1L, k)
  gradients <- c("data_gradient", "fixed_prior_gradient", "sd_prior_gradient", "penalized_gradient")
  for (k in gradients) vec(result[[k]], n, k)
  close <- function(a, b) all(abs(a - b) <= 1e-10 * pmax(1, abs(a), abs(b)))
  sd_gradient <- numeric(n)
  sd_penalty <- 0
  sd_indices <- integer()
  contributions <- result[["sd_prior_contributions"]]
  if (identical(version, "v3") && (!is.list(contributions) || length(contributions) != length(sd_records))) fail("SD contribution count")
  for (i in seq_along(sd_records)) {
    record <- sd_records[[i]]
    sd_coordinate <- paste0("eta_sd[mu|", record$group, "|(Intercept)]")
    sd_index <- which(coords == sd_coordinate)
    if (length(sd_index) != 1L || sd_index %in% sd_indices) fail("SD prior coordinate identity")
    sd_indices <- c(sd_indices, sd_index)
    eta <- working[[sd_index]]
    if (identical(version, "v3") && abs(eta) >= 30) fail("SD prior coordinate reached optimizer clamp")
    tau <- exp(eta)
    variance <- tau^2
    if (!is.finite(tau) || tau <= 0 || !is.finite(variance) || variance <= 0) fail("SD prior coordinate outside numeric range")
    penalty <- record$rate * tau - (record$shape - 1) * eta - record$shape * log(record$rate) + lgamma(record$shape)
    sd_gradient[[sd_index]] <- record$rate * tau - (record$shape - 1)
    if (!is.finite(penalty) || !is.finite(sd_gradient[[sd_index]])) fail("SD prior coordinate outside numeric range")
    if (identical(version, "v3")) {
      contribution <- contributions[[i]]
      keys <- c("dpar", "group", "coef", "penalty")
      if (!is.list(contribution) || is.null(names(contribution)) || anyDuplicated(names(contribution)) ||
          length(contribution) != length(keys) || !setequal(names(contribution), keys)) fail("SD contribution fields")
      if (!identical(contribution$dpar, record$dpar) || !identical(contribution$group, record$group) ||
          !identical(contribution$coef, record$coef)) fail("SD contribution identity")
      vec(contribution$penalty, 1L, "SD contribution penalty")
      if (!close(contribution$penalty, penalty)) fail("SD contribution penalty")
    }
    sd_penalty <- sd_penalty + penalty
  }
  if (!close(result[["sd_prior_penalty"]], sd_penalty)) fail("SD prior penalty")
  if (!close(result[["sd_prior_gradient"]], sd_gradient)) fail("SD prior gradient")
  fixed_penalty <- 0
  fixed_gradient <- numeric(n)
  fixed_indices <- integer()
  fixed_records <- Filter(function(x) x$kind %in% c("fixed_normal", "fixed_ridge"), expected)
  for (record in fixed_records) {
    if (!identical(record$class, "fixed") || !record$dpar %in% c("mu", "sigma") ||
        record$spec_index < 1 || record$spec_index != floor(record$spec_index))
      fail("fixed prior target or parameters")
    index <- which(coords == paste0(record$dpar, "_", record$coef))
    if (length(index) != 1L || index %in% sd_indices) fail("fixed prior coordinate identity")
    if (index %in% fixed_indices) fail("fixed prior target duplicated")
    fixed_indices <- c(fixed_indices, index)
    beta <- working[[index]]
    if (identical(record$kind, "fixed_normal")) {
      precision <- 1 / record$sd^2
      if (record$sd <= 0 || !is.finite(precision) || precision <= 0) fail("fixed prior parameters")
      z <- (beta - record$mean) / record$sd
      contribution <- 0.5 * z^2 + log(record$sd) + 0.5 * log(2 * pi)
      derivative <- (beta - record$mean) * precision
    } else {
      if (record$lambda < 0) fail("fixed prior parameters")
      derivative <- record$lambda * beta
      contribution <- 0.5 * beta * derivative
    }
    if (!is.finite(contribution) || !is.finite(derivative)) fail("fixed prior coordinate outside numeric range")
    fixed_penalty <- fixed_penalty + contribution
    fixed_gradient[[index]] <- derivative
  }
  if (!is.finite(fixed_penalty)) fail("fixed prior penalty outside numeric range")
  if (!close(result[["fixed_prior_penalty"]], fixed_penalty)) fail("fixed prior penalty")
  if (!close(result[["fixed_prior_gradient"]], fixed_gradient)) fail("fixed prior gradient")
  if (!close(result[["data_logLik"]], -result[["data_nll"]]) || !close(result[["loglik"]], result[["data_logLik"]])) fail("data likelihood")
  if (!close(result[["penalized_objective"]], result[["data_nll"]] + result[["fixed_prior_penalty"]] + result[["sd_prior_penalty"]])) fail("objective decomposition")
  if (!close(result[["penalized_gradient"]], result[["data_gradient"]] + result[["fixed_prior_gradient"]] + result[["sd_prior_gradient"]])) fail("gradient decomposition")
  invisible(TRUE)
}

drm_julia_conditional_gaussian_components_source <- function() {
  paste(
    sep = "\n",
    "begin",
    "function drmTMB_drm_bridge_conditional_gaussian_components(formula, family, data, tree, options)",
    "    dat = drmTMB_backend._bridge_data(data)",
    "    opts = drmTMB_backend._bridge_options(options)",
    "    versioned = any(k -> haskey(opts, k), (:prior_contract, :priors_v2, :prior_expected_v2, :priors_v3, :prior_expected_v3, :priors_v4, :prior_expected_v4, :priors_v5, :prior_expected_v5))",
    "    versioned && !isdefined(drmTMB_backend, :_bridge_prior_safe_options) && throw(ArgumentError(get(opts, :prior_contract, nothing) == \"parameter_priors_v3\" ? \"conditional bridge: backend lacks parameter_priors_v3\" : \"conditional bridge: backend lacks parameter_priors_v2\"))",
    "    versioned && (opts = drmTMB_backend._bridge_prior_safe_options(options))",
    "    prior_mode = versioned ? drmTMB_backend._bridge_prior_contract(opts) : nothing",
    "    versioned && !(prior_mode in (:v2, :v3, :v4, :v5)) && throw(ArgumentError(\"conditional bridge: invalid versioned prior request\"))",
    "    is_v2 = prior_mode === :v2",
    "    is_v3 = prior_mode === :v3",
    "    is_v4 = prior_mode === :v4",
    "    is_v5 = prior_mode === :v5",
    "    prior_requested = versioned || haskey(opts, :priors) || haskey(opts, :prior_expected)",
    "    # An sd(g) submodel needs base-R coefficient names, as on the ordinary bridge entry.",
    "    use_labels = prior_requested || any(k -> startswith(String(k), \"sd\"), keys(get(opts, :coef_labels, Dict())))",
    "    bridge_labels = nothing",
    "    if use_labels",
    "        bundle, dat, bridge_labels = drmTMB_backend._bridge_formula(formula, family, dat; labels = true)",
    "    else",
    "        bundle, dat = drmTMB_backend._bridge_formula(formula, family, dat)",
    "    end",
    "    fam = drmTMB_backend._bridge_family(family)",
    "    fam isa drmTMB_backend.Gaussian || throw(ArgumentError(\"conditional bridge requires Gaussian family\"))",
    "    v2_records = nothing",
    "    v3_records = nothing",
    "    v4_records = nothing",
    "    v5_records = nothing",
    "    if is_v2",
    "        v2_records = drmTMB_backend._bridge_enable_priors_v2!(opts, bundle, fam, dat, bridge_labels)",
    "    elseif is_v3",
    "        v3_records = drmTMB_backend._bridge_enable_priors_v3!(opts, bundle, fam, dat, bridge_labels)",
    "    elseif is_v4",
    "        isdefined(drmTMB_backend, :_bridge_enable_priors_v4!) || throw(ArgumentError(\"conditional bridge: backend lacks parameter_priors_v4\"))",
    "        v4_records = drmTMB_backend._bridge_enable_priors_v4!(opts, bundle, fam, dat, bridge_labels)",
    "    elseif is_v5",
    "        isdefined(drmTMB_backend, :_bridge_enable_priors_v5!) || throw(ArgumentError(\"conditional bridge: backend lacks parameter_priors_v5\"))",
    "        v5_records = drmTMB_backend._bridge_enable_priors_v5!(opts, bundle, fam, dat, bridge_labels)",
    "    elseif haskey(opts, :priors)",
    "        haskey(opts, :prior_expected) || throw(ArgumentError(\"conditional bridge: priors require prior_expected\"))",
    "        opts[:priors] = drmTMB_backend._bridge_prepare_fixed_priors(bundle, fam, bridge_labels, opts[:priors], opts[:prior_expected])",
    "    elseif haskey(opts, :prior_expected)",
    "        throw(ArgumentError(\"conditional bridge: prior_expected requires priors\"))",
    "    end",
    "    tree_obj = tree === nothing ? nothing : drmTMB_backend._bridge_tree(tree)",
    "    fit = drmTMB_backend._bridge_fit(bundle, fam, dat; tree = tree_obj, K = nothing, A = nothing, coords = nothing, options = opts)",
    "    forms = Dict(bundle.forms)",
    "    haskey(forms, :mu) || throw(ArgumentError(\"conditional bridge requires a mean formula\"))",
    "    _, re, metav, structured = drmTMB_backend._split_ranef(forms[:mu])",
    "    metav === nothing || throw(ArgumentError(\"conditional bridge does not admit known-variance mean routes\"))",
    "    structured === nothing || throw(ArgumentError(\"conditional bridge does not admit structured mean routes\"))",
    "    isempty(re) && throw(ArgumentError(\"conditional bridge requires an ordinary mean random effect\"))",
    "    effects = drmTMB_backend.ranef(fit)",
    "    length(effects) == length(re) || throw(ArgumentError(\"conditional bridge random-effect payload count mismatch\"))",
    "    components = Any[]",
    "    groups = Symbol[]",
    "    correlated = 0",
    "    n = length(getproperty(dat, bundle.response))",
    "    for (lhs, grp) in re",
    "        grp isa Symbol || throw(ArgumentError(\"conditional bridge requires symbolic grouping variables\"))",
    "        grp in groups && throw(ArgumentError(\"conditional bridge does not admit repeated grouping variables\"))",
    "        push!(groups, grp)",
    "        kind, var = drmTMB_backend._re_kind(lhs)",
    "        kind in (:intercept, :slope, :corr) || throw(ArgumentError(\"conditional bridge found an unsupported random-effect shape\"))",
    "        kind === :corr && (correlated += 1)",
    "        labels = collect(getproperty(dat, grp))",
    "        gidx, G = drmTMB_backend._group_index(labels)",
    "        level_values = Vector{Any}(undef, G)",
    "        for i in eachindex(labels)",
    "            x = labels[i]",
    "            level_values[gidx[i]] = x isa Real ? x : string(x)",
    "        end",
    "        length(unique(level_values)) == G || throw(ArgumentError(\"conditional bridge group labels are not uniquely serializable\"))",
    "        haskey(effects, grp) || throw(ArgumentError(\"conditional bridge is missing a random-effect mode block\"))",
    "        mode = effects[grp]",
    "        if kind === :corr",
    "            mode isa AbstractMatrix && size(mode) == (G, 2) || throw(ArgumentError(\"conditional bridge correlated mode shape mismatch\"))",
    "            x = Float64.(getproperty(dat, var))",
    "            length(x) == n && all(isfinite, x) || throw(ArgumentError(\"conditional bridge slope loading is invalid\"))",
    "            all(isfinite, mode) || throw(ArgumentError(\"conditional bridge returned non-finite modes\"))",
    "            push!(components, Dict(\"kind\" => \"correlated\", \"group\" => String(grp), \"levels\" => level_values, \"gidx\" => gidx, \"loading_source\" => String(var), \"loading\" => x, \"modes\" => Matrix{Float64}(mode)))",
    "        else",
    "            mode isa AbstractVector && length(mode) == G || throw(ArgumentError(\"conditional bridge scalar mode shape mismatch\"))",
    "            loading = kind === :intercept ? ones(Float64, n) : Float64.(getproperty(dat, var))",
    "            length(loading) == n && all(isfinite, loading) || throw(ArgumentError(\"conditional bridge slope loading is invalid\"))",
    "            all(isfinite, mode) || throw(ArgumentError(\"conditional bridge returned non-finite modes\"))",
    "            source = kind === :intercept ? \"(Intercept)\" : String(var)",
    "            push!(components, Dict(\"kind\" => \"scalar\", \"group\" => String(grp), \"levels\" => level_values, \"gidx\" => gidx, \"loading_source\" => source, \"loading\" => loading, \"modes\" => collect(Float64.(mode))))",
    "        end",
    "    end",
    "    correlated <= 1 || throw(ArgumentError(\"conditional bridge does not admit multiple correlated components\"))",
    "    correlated == 0 || length(components) == 1 || throw(ArgumentError(\"conditional bridge does not mix correlated and scalar components\"))",
    "    sigma_clamp_active = false",
    "    if length(components) > 1 && haskey(forms, :sigma)",
    "        _, Xsigma, _ = drmTMB_backend._design(bundle.response, forms[:sigma], dat)",
    "        sigma_block = findfirst(p -> first(p) === :sigma, fit.blocks)",
    "        sigma_block === nothing && throw(ArgumentError(\"conditional bridge is missing the sigma coefficient block\"))",
    "        eta_sigma = Xsigma * fit.theta[last(fit.blocks[sigma_block])]",
    "        sigma_clamp_active = any(abs.(eta_sigma) .>= 30.0)",
    "    end",
    "    out = is_v5 ? drmTMB_backend._bridge_flatten(fit; family = String(family), labels = bridge_labels, prior_contract_version = :v5) : use_labels ? drmTMB_backend._bridge_flatten(fit; family = String(family), labels = bridge_labels) : drmTMB_backend._bridge_flatten(fit; family = String(family))",
    "    is_v2 && drmTMB_backend._bridge_attach_priors_v2!(out, fit, v2_records, bridge_labels)",
    "    is_v3 && drmTMB_backend._bridge_attach_priors_v3!(out, fit, v3_records, bridge_labels)",
    "    is_v4 && drmTMB_backend._bridge_attach_priors_v4!(out, fit, v4_records, bridge_labels)",
    "    is_v5 && drmTMB_backend._bridge_attach_priors_v5!(out, fit, v5_records, bridge_labels)",
    "    out[\"conditional_re\"] = Dict(\"kind\" => \"gaussian_mu_ordinary_components_v2\", \"components\" => components, \"sigma_clamp_active\" => sigma_clamp_active)",
    "    return out",
    "end",
    "drmTMB_drm_bridge_conditional_gaussian_ri(formula, family, data, tree, options) = drmTMB_drm_bridge_conditional_gaussian_components(formula, family, data, tree, options)",
    "end"
  )
}

## Stable private source accessor for callers that registered the original v1
## entry point; the generated Julia source also defines that entry point as an alias.
drm_julia_conditional_gaussian_ri_source <- drm_julia_conditional_gaussian_components_source

# All Julia calls, including generated helpers, resolve through this one alias.
# Select the identity declared by this checkout, never a later LOAD_PATH entry.
# Check both resolution and the loaded module: Julia caches modules by PkgId.
# Import/dependency failures deliberately propagate without a fallback import.
drm_julia_load_module <- function(path, evaluate = JuliaCall::julia_eval) {
  evaluate(paste(
    "let root = realpath(", drm_julia_quote(path), ")",
    "    project_file = joinpath(root, \"Project.toml\")",
    "    realpath(Base.active_project()) == realpath(project_file) || error(\"The selected Julia checkout is not active\")",
    "    project = Pkg.TOML.parsefile(project_file)",
    "    name = get(project, \"name\", \"\")",
    "    name in (\"DRModels\", \"DRM\") || error(\"Selected checkout must declare DRModels or DRM\")",
    "    id = Base.PkgId(Base.UUID(project[\"uuid\"]), name)",
    "    expected = realpath(joinpath(root, \"src\", name * \".jl\"))",
    "    resolved = Base.locate_package(id)",
    "    (resolved !== nothing && realpath(resolved) == expected) || error(\"Julia resolved the backend outside the selected checkout\")",
    "    backend = Base.require(id)",
    "    loaded = pathof(backend)",
    "    (loaded !== nothing && realpath(loaded) == expected) || error(\"Julia already loaded this backend from a different checkout; restart R\")",
    "    global drmTMB_backend = backend",
    "    name",
    "end", sep = "\n"
  ))
}

drm_julia_manifest_runtime <- function(path, evaluate = JuliaCall::julia_eval) {
  result <- evaluate(paste(
    "let project_file = joinpath(realpath(", drm_julia_quote(path), "), \"Project.toml\")",
    "    manifest_file = Base.project_file_manifest_path(project_file)",
    "    if manifest_file === nothing",
    "        (\"\", \"\", string(VERSION))",
    "    else",
    "        manifest = Base.parsed_toml(manifest_file)",
    "        (manifest_file, string(get(manifest, \"manifest_format\", \"\")), string(VERSION))",
    "    end",
    "end", sep = "\n"
  ))
  result <- unname(unlist(result, use.names = FALSE))
  if (length(result) != 3L) {
    cli::cli_abort("Could not inspect the selected Julia checkout's manifest before loading it.")
  }
  stats::setNames(as.character(result), c("manifest", "manifest_format", "runtime"))
}

drm_julia_check_manifest_runtime <- function(path, evaluate = JuliaCall::julia_eval) {
  info <- drm_julia_manifest_runtime(path, evaluate = evaluate)
  runtime <- sub("[-+].*$", "", info[["runtime"]])
  if (
    identical(info[["manifest_format"]], "2.1") &&
      utils::compareVersion(runtime, "1.13.0") < 0L
  ) {
    cli::cli_abort(c(
      "Cannot load the selected DRModels.jl / DRM.jl checkout with this Julia runtime.",
      x = "Its manifest {.file {info[[\"manifest\"]]}} uses format 2.1, which requires Julia 1.13 or later; this R session uses Julia {info[[\"runtime\"]]}.",
      i = "Use a compatible Julia runtime, or prepare this checkout's dependencies with the Julia version used by R, then restart R."
    ))
  }
  invisible(info)
}

# Setup-time Julia command, run without echoing its value (#1157).
# `JuliaCall::julia_command()` prints the value of a command that does not end
# in `;`, so every helper definition below used to print a line such as
# `drmTMB_drm_bridge (generic function with 1 method)` on the first
# `engine = "julia"` call. A first-time user cannot tell that wall of internals
# from a failure, so the friendly "Starting Julia" notice should be the only
# output of a healthy boot. Errors still propagate: `;` suppresses only the
# display of a successful value.
drm_julia_quiet_command <- function(code) {
  code <- sub("[[:space:]]+$", "", paste(code, collapse = "\n"))
  if (!endsWith(code, ";")) {
    code <- paste0(code, ";")
  }
  code
}

drm_julia_setup_command <- function(code) {
  JuliaCall::julia_command(drm_julia_quiet_command(code))
}

# Locate the directory that contains the `julia` binary. JuliaCall's
# JULIA_HOME is this directory (typically <prefix>/bin), not the prefix.
drm_julia_bindir <- function() {
  home <- Sys.getenv("JULIA_HOME", unset = "")
  if (nzchar(home)) {
    if (file.exists(file.path(home, "julia"))) {
      return(normalizePath(home, winslash = "/", mustWork = FALSE))
    }
    nested <- file.path(home, "bin")
    if (file.exists(file.path(nested, "julia"))) {
      return(normalizePath(nested, winslash = "/", mustWork = FALSE))
    }
  }
  julia <- Sys.which("julia")
  if (nzchar(julia)) {
    return(dirname(normalizePath(julia, winslash = "/", mustWork = FALSE)))
  }
  ""
}

# Official Julia Linux tarballs ship libunwind under <prefix>/lib/julia.
# Prefer the SONAME symlink (libunwind.so.8) so LD_PRELOAD stays stable.
drm_julia_libunwind_path <- function(bindir = drm_julia_bindir()) {
  if (!nzchar(bindir)) {
    return("")
  }
  hits <- Sys.glob(file.path(dirname(bindir), "lib", "julia", "libunwind.so*"))
  hits <- hits[file.exists(hits)]
  if (!length(hits)) {
    return("")
  }
  hits <- normalizePath(hits, winslash = "/", mustWork = FALSE)
  soname <- hits[grepl("libunwind\\.so\\.[0-9]+$", hits)]
  if (length(soname)) {
    return(soname[[1L]])
  }
  hits[[1L]]
}

# JuliaCall 0.17.6 (CRAN; sweep-oct16/t5 and t7) does not yet carry
# JuliaCall#238. On Ubuntu the apt R wrapper puts /usr/lib/x86_64-linux-gnu
# on LD_LIBRARY_PATH, official Julia then loads system libunwind 1.6.2, and
# the child `install_dependency.jl` process SIGSEGVs (exit 139). Master
# JuliaCall preloads Julia's bundled libunwind and LD_PRELOADs it for
# children; do the same here before julia_setup() so 0.17.6 hosts do not
# crash. JULIA_PROJECT needs no change here: drm_julia_setup() starts JuliaCall
# in a disposable project and then restores the user's value. Do not override
# JULIA_NUM_THREADS when the user already set it
# (needed before the first Julia call for later threaded refits).
drm_julia_prepare_host <- function() {
  if (!nzchar(Sys.getenv("JULIA_NUM_THREADS", unset = ""))) {
    Sys.setenv(JULIA_NUM_THREADS = "1")
  }
  bindir <- drm_julia_bindir()
  libunwind <- drm_julia_libunwind_path(bindir)
  preloaded <- FALSE
  if (nzchar(libunwind)) {
    existing <- Sys.getenv("LD_PRELOAD", unset = "")
    parts <- unlist(strsplit(existing, "[[:space:]]+", perl = TRUE), use.names = FALSE)
    if (!libunwind %in% parts) {
      Sys.setenv(LD_PRELOAD = paste(c(libunwind, parts[nzchar(parts)]), collapse = " "))
    }
    preloaded <- isTRUE(tryCatch(
      {
        dyn.load(libunwind, local = FALSE, now = TRUE)
        TRUE
      },
      error = function(e) FALSE
    ))
  }
  invisible(list(
    bindir = bindir,
    libunwind = libunwind,
    preloaded = preloaded
  ))
}

# Turn the catchable JuliaCall wrapper around a 139 / install_dependency
# crash into a named next-step error. An in-process SIGSEGV still cannot be
# caught; drm_julia_prepare_host() is what prevents that one.
drm_julia_setup_failed <- function(e) {
  msg <- conditionMessage(e)
  host_crash <- grepl(
    "status 139|install_dependency\\.jl|Segmentation fault|segfault",
    msg,
    ignore.case = TRUE
  )
  if (!isTRUE(host_crash)) {
    stop(e)
  }
  cli::cli_abort(
    c(
      "JuliaCall failed to start Julia in this R session (often a host library crash, exit 139).",
      x = "{msg}",
      i = "On Ubuntu, the apt R wrapper puts system libunwind on {.envvar LD_LIBRARY_PATH}; official Julia then segfaults in {.file install_dependency.jl} (JuliaCall#238).",
      i = "drmTMB preloads Julia's bundled libunwind before setup. If this still fails, start R with {.code LD_PRELOAD} pointing at Julia's {.file lib/julia/libunwind.so.8}, or use a conda-forge Julia that shares libraries with R."
    ),
    class = "drmTMB_julia_host_setup_error",
    parent = e
  )
}

# Julia boot log filter (#1157). On some Julia / LogExpFunctions combinations the
# first `using` of the backend logs `Error during loading of extension
# LogExpFunctionsInverseFunctionsExt of LogExpFunctions` with an
# `UndefVarError` stack trace, twice. The session recovers, the extension is not
# needed, and fits are correct, but a first-time user cannot tell the red
# ERROR from a crash. This wraps Julia's global logger for the duration of
# `drm_julia_setup()` and drops exactly that recovered extension-load log
# (message prefix AND an `UndefVarError` cause). Every other message, including
# any other extension failure, is passed to the original logger untouched, and
# `restore()` puts the original logger back.
drm_julia_boot_log_source <- function() {
  paste(
    sep = "\n",
    "module DrmTMBBootLog",
    "import Logging",
    "struct Filter{L<:Logging.AbstractLogger} <: Logging.AbstractLogger",
    "    inner::L",
    "end",
    "function harmless(message, kwargs)",
    "    startswith(string(message), \"Error during loading of extension LogExpFunctionsInverseFunctionsExt of LogExpFunctions\") || return false",
    "    ex = get(kwargs, :exception, nothing)",
    "    ex isa Tuple && !isempty(ex) && (ex = first(ex))",
    "    ex isa LoadError && (ex = ex.error)",
    "    ex isa UndefVarError",
    "end",
    "Logging.min_enabled_level(l::Filter) = Logging.min_enabled_level(l.inner)",
    "Logging.shouldlog(l::Filter, args...) = Logging.shouldlog(l.inner, args...)",
    "Logging.catch_exceptions(l::Filter) = Logging.catch_exceptions(l.inner)",
    "function Logging.handle_message(l::Filter, level, message, _module, group, id, file, line; kwargs...)",
    "    harmless(message, kwargs) && return nothing",
    "    Logging.handle_message(l.inner, level, message, _module, group, id, file, line; kwargs...)",
    "end",
    "const saved = Ref{Any}(nothing)",
    "function install()",
    "    saved[] === nothing || return nothing",
    "    saved[] = Logging.global_logger()",
    "    Logging.global_logger(Filter(saved[]))",
    "    nothing",
    "end",
    "function restore()",
    "    saved[] === nothing || Logging.global_logger(saved[])",
    "    saved[] = nothing",
    "    nothing",
    "end",
    "end"
  )
}

drm_julia_setup <- function(path = drm_julia_path()) {
  # Hard stop on the CRAN / win-builder lane. Suggests JuliaCall + host Julia is
  # not enough to justify entering julia_setup(): Ligges R-release hung for
  # ~10448s after #1061 because CRAN-lane expect_error(engine = "julia") still
  # reached this function (Workflow G admits fixed-effect binomial). Opt in with
  # DRMTMB_JULIA_TESTS=true; repository CI sets NOT_CRAN=true.
  if (drm_julia_cran_lane_blocked()) {
    cli::cli_abort(c(
      "Live Julia setup is disabled on the CRAN check lane.",
      i = "Set {.envvar NOT_CRAN=true} for the full suite, or {.envvar DRMTMB_JULIA_TESTS=true} to opt in."
    ))
  }
  # Friendly setup errors (2026-08-28, the Ayumi walk-around): before this,
  # a missing path surfaced as Julia's raw 'Package DRM not found -- run
  # Pkg.add("DRM")', which is actively WRONG advice (DRM.jl is unregistered),
  # and a mistyped path surfaced as a bare normalizePath() error.
  if (!nzchar(path)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} needs a local DRModels.jl (or legacy DRM.jl) checkout, and none was found.",
      i = "One-time: {.code git clone https://github.com/itchyshin/DRModels.jl} then {.code julia --project=DRModels.jl -e 'using Pkg; Pkg.instantiate()'}.",
      i = "Before the first Julia call, set {.envvar DRMODELS_JL_PATH} or {.code options(drmTMB.DRModels.jl.path = ...)}. Legacy {.envvar DRM_JL_PATH} and {.code options(drmTMB.DRM.jl.path = ...)} also work."
    ))
  }
  if (!dir.exists(path)) {
    cli::cli_abort(c(
      "The DRModels.jl / DRM.jl path {.path {path}} does not exist.",
      i = "Check {.envvar DRMODELS_JL_PATH} / {.code options(drmTMB.DRModels.jl.path)} (or the legacy DRM settings); point at the cloned directory."
    ))
  }
  if (!file.exists(file.path(path, "Project.toml"))) {
    cli::cli_abort(c(
      "{.path {path}} exists but does not look like a DRModels.jl / DRM.jl checkout (no {.file Project.toml}).",
      i = "Point {.envvar DRMODELS_JL_PATH} (or legacy {.envvar DRM_JL_PATH}) at the repository root, containing {.file Project.toml} and {.file src/}."
    ))
  }
  normalized_path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  if (
    isTRUE(drm_julia_setup_state$ready) &&
      identical(drm_julia_setup_state$path, normalized_path)
  ) {
    return(invisible(TRUE))
  }
  cli::cli_inform(c(
    i = "Starting Julia (first call in a session takes ~30-60 s; later calls are fast)..."
  ))
  drm_julia_prepare_host()
  # JuliaCall installs RCall and Suppressor into the active Julia project.
  # Start it in a disposable project so setup never edits the user's DRM.jl
  # Project.toml / Manifest.toml. Activating the selected checkout afterwards
  # lets its manifest determine package versions before DRM.jl is imported.
  previous_project <- Sys.getenv("JULIA_PROJECT", unset = NA_character_)
  bootstrap_project <- drm_julia_setup_state$bootstrap_project
  if (!isTRUE(drm_julia_setup_state$julia_call_initialized)) {
    bootstrap_project <- tempfile("drmTMB-juliacall-")
    if (!dir.create(bootstrap_project)) {
      cli::cli_abort("Could not create a temporary JuliaCall bootstrap project.")
    }
    writeLines("[deps]", file.path(bootstrap_project, "Project.toml"))
    Sys.setenv(JULIA_PROJECT = bootstrap_project)
    on.exit({
      if (is.na(previous_project)) {
        Sys.unsetenv("JULIA_PROJECT")
      } else {
        Sys.setenv(JULIA_PROJECT = previous_project)
      }
    }, add = TRUE)
    tryCatch(
      JuliaCall::julia_setup(installJulia = FALSE, install = TRUE),
      error = drm_julia_setup_failed
    )
    drm_julia_setup_state$bootstrap_project <- normalizePath(
      bootstrap_project, winslash = "/", mustWork = TRUE
    )
    expected_active_project <- file.path(
      drm_julia_setup_state$bootstrap_project, "Project.toml"
    )
  } else {
    tryCatch(
      JuliaCall::julia_setup(installJulia = FALSE, install = FALSE),
      error = drm_julia_setup_failed
    )
    expected_active_project <- file.path(
      drm_julia_setup_state$active_project, "Project.toml"
    )
  }
  active_project <- JuliaCall::julia_eval("string(Base.active_project())")
  if (!identical(
    normalizePath(active_project, winslash = "/", mustWork = FALSE),
    normalizePath(expected_active_project, winslash = "/", mustWork = FALSE)
  )) {
    cli::cli_abort(c(
      "JuliaCall is already running with a different active project.",
      i = "Restart R, then call {.code drmTMB(..., engine = \"julia\")} before initializing JuliaCall in another project."
    ))
  }
  drm_julia_setup_state$julia_call_initialized <- TRUE
  drm_julia_setup_state$ready <- FALSE
  drm_julia_check_manifest_runtime(normalized_path)
  drm_julia_setup_command(paste0(
    "import Pkg; Pkg.activate(", drm_julia_quote(normalized_path), ")"
  ))
  drm_julia_setup_state$active_project <- normalized_path
  # Defined once per session: a `module` cannot sit inside a guarding `if`, and
  # redefining it would print a "replacing module" warning.
  if (!isTRUE(drm_julia_setup_state$boot_log_defined)) {
    drm_julia_setup_command(drm_julia_boot_log_source())
    drm_julia_setup_state$boot_log_defined <- TRUE
  }
  drm_julia_setup_command("DrmTMBBootLog.install()")
  on.exit(
    try(drm_julia_setup_command("DrmTMBBootLog.restore()"), silent = TRUE),
    add = TRUE
  )
  drm_julia_setup_state$module <- drm_julia_load_module(normalized_path)
  # Random is Julia's own stdlib (not a DRM.jl addition); the fixed-effect
  # inference wrapper below seeds `bootstrap_result()`'s RNG with it.
  drm_julia_setup_command("using Random")
  drm_julia_setup_command(
    paste(
      "drmTMB_drm_bridge(formula, family, data, tree, options) =",
      "drmTMB_backend.drm_bridge(formula = formula, family = family, data = data, tree = tree, options = options)"
    )
  )
  # The bounded ordinary Gaussian stored-prediction route reuses DRM.jl's
  # existing fit and `ranef()` machinery. Its versioned typed payload is built
  # separately so pure R tests can guard level maps and component shapes.
  drm_julia_setup_command(drm_julia_conditional_gaussian_components_source())
  drm_julia_setup_command(
    paste(
      "drmTMB_drm_bridge_q2_phylo(Y, X, species, tree, options) =",
      "drmTMB_backend.drm_bridge_q2_phylo(Y = Y, X = X, species = species, tree = tree, options = options)"
    )
  )
  drm_julia_setup_command(
    paste(
      "drmTMB_drm_bridge_inference(formula, family, data, tree, options, method, level, B, seed, threads, parm) =",
      "drmTMB_backend.drm_bridge_inference(formula = formula, family = family, data = data, tree = tree, options = options, method = method, level = level, B = B, seed = seed, threads = threads, parm = parm)"
    )
  )
  # Ordinary fixed-effect profile / bootstrap intervals (#460). DRM.jl has no
  # dedicated bridge entry point for this -- `drm_bridge_inference` is scoped
  # to the phylogenetic SD row and its picker explicitly refuses fixed-effect
  # rows (`_bridge_pick_sd_row`) -- so this refits via the SAME private
  # marshalling helpers `drm_bridge_inference` itself uses internally
  # (`DRM._bridge_data` / `_bridge_formula` / `_bridge_family` / `_bridge_fit`,
  # reached by qualified name since Julia does not restrict access to
  # underscore-prefixed functions) and then calls the exported
  # `DRM.profile_result` / `DRM.bootstrap_result` on the requested coefficient
  # block, picking out the one (dpar, coef) row asked for. No DRM.jl source
  # changes; every number is produced by DRM.jl's own existing, tested
  # profile_result / bootstrap_result.
  drm_julia_setup_command(
    paste(
      sep = "\n",
      "function drmTMB_drm_bridge_fixef_inference(formula, family, data, tree, K, A, coords, options, method, level, B, seed, threads, dpar, coefname)",
      "    dat = drmTMB_backend._bridge_data(data)",
      "    opts = drmTMB_backend._bridge_options(options)",
      "    if any(k -> haskey(opts, k), (:priors, :prior_expected, :prior_contract, :priors_v2, :prior_expected_v2, :priors_v3, :prior_expected_v3))",
      "        bundle, dat, labels = drmTMB_backend._bridge_formula(formula, family, dat; labels = true)",
      "        fam = drmTMB_backend._bridge_family(family)",
      '        any(k -> haskey(opts, k), (:prior_contract, :priors_v2, :prior_expected_v2, :priors_v3, :prior_expected_v3)) && throw(ArgumentError("drm_bridge: SD-prior inference is unsupported"))',
      "        if haskey(opts, :priors)",
      '            haskey(opts, :prior_expected) || throw(ArgumentError("drm_bridge: priors require prior_expected"))',
      "            opts[:priors] = drmTMB_backend._bridge_prepare_fixed_priors(bundle, fam, labels, opts[:priors], opts[:prior_expected])",
      "        elseif haskey(opts, :prior_expected)",
      '            throw(ArgumentError("drm_bridge: prior_expected requires priors"))',
      "        end",
      "    else",
      "        bundle, dat = drmTMB_backend._bridge_formula(formula, family, dat)",
      "        fam = drmTMB_backend._bridge_family(family)",
      "    end",
      "    tree_obj = tree === nothing ? nothing : drmTMB_backend._bridge_tree(tree)",
      "    fit = drmTMB_backend._bridge_fit(bundle, fam, dat; tree = tree_obj, K = K, A = A, coords = coords, options = opts)",
      "    blockparm = Symbol(dpar)",
      "    function drmTMB_pick_fixef_row(rows)",
      "        hit = filter(r -> r.param === blockparm && r.coef == coefname, rows)",
      "        isempty(hit) && throw(ArgumentError(\"drmTMB_drm_bridge_fixef_inference: no row for $(dpar):$(coefname)\"))",
      "        first(hit)",
      "    end",
      "    if method == \"profile\"",
      "        result = drmTMB_backend.profile_result(fit; level = level, threads = threads, parm = blockparm => String(coefname))",
      "        row = drmTMB_pick_fixef_row(result.ci)",
      "        outcome = if isdefined(drmTMB_backend, :_bridge_profile_outcome)",
      "            drmTMB_backend._bridge_profile_outcome(result, row)",
      "        else",
      "            (status = result.failed > 0 ? \"profile_failed\" : \"profile\",",
      "             message = result.failed > 0 ? \"profile solve failed; per-row diagnostics unavailable\" : \"profile_result completed\")",
      "        end",
      "        return drmTMB_backend._bridge_inference_flatten(row; method = \"profile\", status = outcome.status,",
      "            attempted = result.attempted, used = result.used, failed = result.failed,",
      "            elapsed = result.elapsed, threaded = result.threaded, worker_threads = result.worker_threads,",
      "            julia_threads = result.julia_threads, blas_threads = result.blas_threads,",
      "            message = outcome.message)",
      "    elseif method == \"bootstrap\"",
      "        rng = seed === nothing ? Random.default_rng() : Random.MersenneTwister(Int(seed))",
      "        result = if fit isa drmTMB_backend.DrmFit{<:drmTMB_backend.Gaussian}",
      "            drmTMB_backend.bootstrap_result(fit; data = dat, B = Int(B), level = level, rng = rng,",
      "                tree = tree_obj, K = K, A = A, coords = coords, threads = threads, failures = :skip, check_converged = true,",
      "                algorithm = Symbol(get(opts, :algorithm, :auto)), g_tol = Float64(get(opts, :g_tol, 1e-8)))",
      "        else",
      "            drmTMB_backend.bootstrap_result(fit; data = dat, B = Int(B), level = level, rng = rng,",
      "                tree = tree_obj, K = K, A = A, coords = coords, threads = threads, failures = :skip, check_converged = true)",
      "        end",
      "        row = drmTMB_pick_fixef_row(result.summary)",
      "        # Same retained-refit floor as bootstrap_retained_refit_floor() and",
      "        # drmTMB_backend._mf_boot_status (#1051): max(10, attempted \u00f7 2).",
      "        boot_floor = max(10, result.attempted \u00f7 2)",
      "        boot_status = result.used >= boot_floor ? \"bootstrap\" : \"bootstrap_unavailable\"",
      "        boot_message = result.used >= boot_floor ?",
      "            \"$(result.used)/$(result.attempted) successful refits\" :",
      "            \"$(result.used)/$(result.attempted) successful bootstrap refits; need at least $(boot_floor) (max(10, attempted \u00f7 2))\"",
      "        # Native confint() returns missing endpoints below the floor.",
      "        # bootstrap_result's percentile row stays finite whenever any",
      "        # refits were kept, so replace those endpoints before flatten.",
      "        # NaN is the Float64 missing value; the R row builder maps",
      "        # bootstrap_unavailable to NA_real_.",
      "        if boot_status == \"bootstrap_unavailable\"",
      "            row = merge(row, (lower = NaN, upper = NaN))",
      "        end",
      "        return drmTMB_backend._bridge_inference_flatten(row; method = \"bootstrap\",",
      "            status = boot_status,",
      "            attempted = result.attempted, used = result.used, failed = result.failed,",
      "            elapsed = result.elapsed, threaded = result.threaded, worker_threads = result.worker_threads,",
      "            julia_threads = result.julia_threads, blas_threads = result.blas_threads,",
      "            message = boot_message)",
      "    end",
      "    throw(ArgumentError(\"drmTMB_drm_bridge_fixef_inference: unsupported method `$method`\"))",
      "end"
    )
  )
  # General-covariance structured route: the user-supplied K / A / Ainv / coords matrix
  # crosses as a Julia array (or `nothing`) and is forwarded to DRM.drm_bridge.
  # Gaussian spatial coords are converted to native drmTMB's fixed-range K target
  # before crossing, then reconstructed under the user's spatial() label.
  # Row-name labels (`K_labels` / `A_labels` + `structured_group`, #1512) are
  # forwarded only when present, so a DRM.jl without those keywords still works
  # for unlabelled matrices.
  drm_julia_setup_command(
    paste(
      "function drmTMB_drm_bridge_structured(formula, family, data, K, A, coords, options, Ainv = nothing, K_labels = nothing, A_labels = nothing, structured_group = nothing)",
      "    extra = Pair{Symbol,Any}[]",
      "    Ainv === nothing || push!(extra, :Ainv => Ainv)",
      "    K_labels === nothing || push!(extra, :K_labels => K_labels)",
      "    A_labels === nothing || push!(extra, :A_labels => A_labels)",
      "    structured_group === nothing || push!(extra, :structured_group => structured_group)",
      "    return drmTMB_backend.drm_bridge(; formula = formula, family = family, data = data, K = K, A = A, coords = coords, options = options, extra...)",
      "end",
      sep = "\n"
    )
  )
  # DRM.jl's `drm_bridge_objective_at` (DRM.jl#590, `src/bridge.jl`, exported,
  # landed e4647333, verified at DRM.jl main @ 77513aa0) is the SUPPORTED
  # entry point for the objective-at diagnostic -- called directly by
  # `drm_julia_reml_objective_at()` above, no R-registered Julia glue and no
  # qualified private-name access. It replaces the five-private-name shim
  # this file used to define here (the underscore-prefixed formula/data/
  # marker/design/species-index internals DRM.jl's own bridge marshalling
  # uses); asserted return contract `"bridge_objective_at_v1"`.
  drm_julia_setup_command(drm_julia_xfam_helper_source())
  drm_julia_setup_state$ready <- TRUE
  drm_julia_setup_state$path <- normalized_path
  invisible(TRUE)
}

drm_julia_path <- function() {
  candidates <- list(
    getOption("drmTMB.DRModels.jl.path", ""),
    Sys.getenv("DRMODELS_JL_PATH", ""),
    getOption("drmTMB.DRM.jl.path", ""),
    Sys.getenv("DRM_JL_PATH", "")
  )
  for (path in candidates) {
    if (is.character(path) && length(path) == 1L && !is.na(path) && nzchar(path)) {
      return(path)
    }
  }
  for (name in c("DRModels.jl", "DRM.jl")) {
    sibling <- normalizePath(file.path(getwd(), "..", name), winslash = "/", mustWork = FALSE)
    if (dir.exists(sibling)) return(sibling)
  }
  ""
}

drm_julia_quote <- function(x) {
  paste0("\"", gsub("\\\\", "/", gsub("\"", "\\\\\"", x)), "\"")
}

new_drmTMB_julia <- function(
  result,
  call,
  formula,
  family,
  data,
  family_type,
  structured_sd_scales = NULL,
  bridge_payload = NULL,
  requested_REML = NULL,
  effective_REML = NULL
) {
  result <- as.list(result)
  drm_julia_warn_fit_failed(result)
  public_coef_labels <- drm_julia_bridge_coef_labels(result)
  coef_names <- as.character(result[["coef_names"]])
  if (!is.null(public_coef_labels)) {
    coef_names <- public_coef_labels$public
  }
  # D-202: base-R spelling wins even over a validated engine map -- checked on
  # BOTH paths (a validated map is necessary but not sufficient; design 258
  # S7.3, Rose S9 attacks A3/A3c/A5).
  drm_julia_bridge_check_coef_labels(
    coef_names = coef_names,
    bridge_payload = bridge_payload
  )
  coefficients <- stats::setNames(
    as.numeric(unlist(result[["coefficients"]], use.names = FALSE)),
    coef_names
  )
  structured_parameters <- drm_julia_structured_parameters(
    coefficients = coefficients,
    formula = formula,
    sd_scales = structured_sd_scales
  )
  sd_regression_offsets <- drm_julia_sd_regression_offsets(
    formula = formula,
    structured_sd_scales = structured_sd_scales,
    family_type = family_type
  )
  if (length(sd_regression_offsets) > 0L) {
    coefficient_names <- names(coefficients)
    coefficient_axes <- drm_julia_split_coef_name(coefficient_names)
    for (block in names(sd_regression_offsets)) {
      intercept <- which(
        coefficient_axes$dpar == block &
          coefficient_axes$term == "(Intercept)"
      )
      if (length(intercept) == 1L) {
        coefficients[[intercept]] <-
          coefficients[[intercept]] + sd_regression_offsets[[block]]
      }
    }
  }
  sdpars <- structured_parameters$sdpars
  ordinary_sdpars <- drm_julia_sdpars(
    coefficients = coefficients,
    formula = formula,
    data = data,
    sd_regression_offsets = sd_regression_offsets
  )
  for (target in names(ordinary_sdpars)) {
    sdpars[[target]] <- ordinary_sdpars[[target]]
  }
  # Structured (non-fixed-effect) coefficients that must NOT appear in the
  # fixed-effect coefficient table / Wald CIs: `resd_`/`recov_` SD & residual
  # correlation working parameters, and the q2/q4 bivariate among-axis
  # `phylocov_Sigma_a:Lij` log-Cholesky entries. The latter are unbounded
  # Cholesky factors, not linear-predictor coefficients, so reporting z/p/Wald
  # intervals for them is meaningless (#692). They are kept in a dedicated
  # `phylocov` slot below so drm_julia_phylocov_matrix() can still reconstruct
  # Sigma_a.
  structured_coef <- startsWith(names(coefficients), "resd_") |
    startsWith(names(coefficients), "recov_") |
    startsWith(names(coefficients), "phylocov_")
  fixed <- !structured_coef
  fixed_coefficients <- coefficients[fixed]
  # Dedicated phylocov slot: the among-axis log-Cholesky entries with the
  # `phylocov_` prefix stripped (so keys are "Sigma_a:L11", ...), read straight
  # off the full coefficient vector. NULL when the fit has no phylocov block.
  phylocov_coef <- coefficients[startsWith(names(coefficients), "phylocov_")]
  phylocov_slot <- if (length(phylocov_coef) > 0L) {
    stats::setNames(
      as.numeric(phylocov_coef),
      sub("^phylocov_", "", names(phylocov_coef))
    )
  } else {
    NULL
  }
  coefficient_blocks <- split(
    fixed_coefficients,
    drm_julia_split_coef_name(names(fixed_coefficients))$dpar
  )
  coefficient_blocks <- lapply(coefficient_blocks, function(x) {
    stats::setNames(x, drm_julia_split_coef_name(names(x))$term)
  })
  V_full <- drm_julia_vcov(result[["vcov"]], coef_names)
  V <- V_full[fixed, fixed, drop = FALSE]
  finite_vcov <- length(V) > 0L && all(is.finite(V))
  finite_diag <- if (length(V) > 0L) {
    is.finite(diag(V))
  } else {
    logical()
  }
  partial_vcov <- any(finite_diag) && !finite_vcov
  finite_vcov_dpars <- unique(drm_julia_split_coef_name(names(finite_diag)[finite_diag])$dpar)
  uncertainty_status <- if (finite_vcov) {
    "ok"
  } else if (partial_vcov) {
    "partial"
  } else {
    "unavailable"
  }
  payload_method <- if (
    is.list(bridge_payload) &&
      is.list(bridge_payload$options) &&
      identical(bridge_payload$options$method, "REML")
  ) {
    "REML"
  } else {
    "ML"
  }
  if (is.null(effective_REML)) {
    effective_REML <- identical(payload_method, "REML")
  }
  if (is.null(requested_REML)) {
    requested_REML <- isTRUE(effective_REML)
  }
  # THE ENGINE IS THE AUTHORITY ON WHICH ESTIMATOR ACTUALLY RAN (#1152).
  # Until now `estimator` was set purely from drmTMB's own gate: if the gate
  # believed a cell supported REML, the fit was LABELLED "REML" whether or not
  # DRM.jl had actually restricted it. Nothing checked. A gate that was too wide
  # would therefore hand back ML wearing a REML label, silently -- the one
  # failure direction a user cannot recover from, because nothing tells them.
  #
  # DRM.jl #625 makes the fit report `estim_method` unconditionally, so the
  # claim is now checkable. If the engine says it fitted ML while we asked for
  # and believed REML, that is a gate defect: fail closed rather than mislabel.
  engine_method <- result[["estim_method"]] %||% NULL
  if (!is.null(engine_method) && nzchar(as.character(engine_method)[1L])) {
    engine_reml <- identical(toupper(as.character(engine_method)[1L]), "REML")
    if (isTRUE(effective_REML) && !engine_reml) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} was asked for {.code REML = TRUE} and drmTMB believed this cell supported it, but DRM.jl reports it fitted by {.val {as.character(engine_method)[1L]}}.",
        x = "Refusing to label an {.val ML} fit as {.val REML}. This is a drmTMB gate defect, not a problem with your model.",
        i = "Use {.code REML = FALSE} to ask for maximum likelihood explicitly, or {.code engine = \"tmb\"}.",
        i = "Please report this formula: it means {.fn drm_julia_reml_supported} admits a cell DRM.jl does not restrict."
      ))
    }
    # engine restricted where we expected ML: trust the engine's own report
    effective_REML <- engine_reml
  }
  estimator <- if (identical(toupper(as.character(engine_method)), "MAP")) "MAP" else
    if (isTRUE(effective_REML)) "REML" else "ML"
  out <- list(
    call = call,
    formula = formula,
    family = family,
    data = data,
    engine = "julia",
    estimator = estimator,
    REML = isTRUE(effective_REML),
    requested_REML = isTRUE(requested_REML),
    effective_REML = isTRUE(effective_REML),
    model = list(
      model_type = drm_julia_bridge_model_type(family_type, formula),
      dpars = names(coefficient_blocks),
      data = data
    ),
    bridge = result,
    bridge_public_coef_labels = public_coef_labels,
    bridge_payload = bridge_payload,
    coefficients = coefficient_blocks,
    coef_vector = fixed_coefficients,
    phylocov = phylocov_slot,
    sdpars = sdpars,
    sd_regression_offsets = sd_regression_offsets,
    structured_sd_scales = structured_sd_scales,
    corpars = structured_parameters$corpars,
    vcov = V,
    logLik = as.numeric(result[["loglik"]]),
    fit_failed = drm_julia_fit_failed(result),
    aic = as.numeric(result[["aic"]]),
    bic = as.numeric(result[["bic"]]),
    df = as.integer(result[["df"]]),
    nobs = as.integer(result[["nobs"]]),
    missing_rows = drm_julia_missing_rows_slot(data),
    fitted = drm_julia_plain(result[["fitted"]]),
    conditional_re = drm_julia_conditional_re_plain(result[["conditional_re"]]),
    conditional_structured = drm_julia_conditional_structured_plain(
      result[["conditional_structured"]]
    ),
    residuals = drm_julia_plain(result[["residuals"]]),
    # DRM.jl's Binomial `marginal = :Laplace` route stores the trial counts in
    # `scales` under `trials`; they are not a sigma, so keep `sigma()` empty as
    # on the default Binomial route.
    sigma = drm_julia_bridge_sigma(drm_julia_plain(result[["sigma"]])),
    corpairs = drm_julia_plain(result[["corpairs"]]),
    opt = drm_julia_opt_slot(result),
    # #1108 / DRM.jl #632: the bridge attaches "gradient" (index-aligned with
    # "gradient_names") ONLY for routes whose fit carries `fit.nllgrad`
    # (verified 2026-09-05 against DRM.jl 430ef64c: the bivariate structured
    # q2/q4 route and the sparse LSS ML route do; the base Gaussian/GLMM
    # route and the non-Gaussian phylo Laplace route do not) -- omitted,
    # never zeros/NaN, on a route without one. `gradient_names` is
    # index-aligned with `result[["coef_names"]]` by DRM.jl's own construction, so
    # naming the vector with the (possibly public-relabelled) `coef_names`
    # computed above keeps the gradient's component labels consistent with
    # `coef(fit)` rather than the raw Julia spelling. `route` records which
    # family/structure this fit went through. Both are kept in one
    # self-contained slot so check_drm.drmTMB_julia() (R/julia-diagnostics.R)
    # never has to reach into the rest of this list's shape.
    diagnostics = list(
      route = family_type,
      gradient = if (!is.null(result[["gradient"]])) {
        if (!identical(
          as.character(result[["gradient_names"]]),
          as.character(result[["coef_names"]])
        )) {
          cli::cli_abort(paste0(
            "DRM.jl bridge returned `gradient_names` that do not match ",
            "`coef_names`; refusing to mislabel gradient entries."
          ))
        }
        gradient_values <- as.numeric(unlist(result[["gradient"]], use.names = FALSE))
        if (length(gradient_values) != length(coef_names)) {
          cli::cli_abort(paste0(
            "DRM.jl bridge returned a `gradient` vector whose length does ",
            "not match `coef_names`; refusing to mislabel gradient entries."
          ))
        }
        stats::setNames(gradient_values, coef_names)
      } else {
        NULL
      },
      converged = isTRUE(result[["converged"]])
    ),
    uncertainty = list(
      status = uncertainty_status,
      se = finite_vcov,
      finite_dpars = finite_vcov_dpars,
      message = if (finite_vcov) {
        "DRM.jl bridge returned fixed-effect covariance."
      } else if (partial_vcov) {
        paste(
          "DRM.jl bridge returned a partial covariance matrix for",
          paste(finite_vcov_dpars, collapse = ", "),
          "coefficients; other fixed-effect or variance-component covariance",
          "entries are unavailable for this route."
        )
      } else {
        "DRM.jl bridge did not return finite fixed-effect covariance for this route."
      }
    )
  )
  if (identical(family_type, "cumulative_logit")) out <- drm_julia_cumulative_logit_ordinal_slot(out)
  class(out) <- "drmTMB_julia"
  out <- drm_julia_reconstruct_trials(out, newdata = NULL)
  out
}

drm_julia_reconstruction_status <- function(object) {
  if (!inherits(object, "drmTMB_julia")) {
    cli::cli_abort(
      "{.fn drm_julia_reconstruction_status} requires a {.cls drmTMB_julia} object."
    )
  }
  scalar_chr <- function(x, default = NA_character_) {
    if (is.null(x) || length(x) == 0L) {
      return(default)
    }
    as.character(x[[1L]])
  }
  profile_targets <- tryCatch(
    drm_julia_profile_targets(object),
    error = function(cnd) empty_profile_targets()
  )
  corpairs <- object$corpairs
  has_corpairs <- is.data.frame(corpairs) && nrow(corpairs) > 0L
  if (!has_corpairs && is.list(corpairs)) {
    has_corpairs <- length(corpairs) > 0L
  }
  out <- data.frame(
    model_type = scalar_chr(object$model$model_type),
    estimator = scalar_chr(object$estimator),
    requested_estimator = if (isTRUE(object$requested_REML)) {
      "REML"
    } else {
      "ML"
    },
    effective_estimator = if (isTRUE(object$effective_REML)) {
      "REML"
    } else {
      "ML"
    },
    payload_status = if (is.list(object$bridge_payload)) {
      "present"
    } else {
      "missing"
    },
    coefficient_status = if (length(object$coef_vector) > 0L) {
      "present"
    } else {
      "missing"
    },
    vcov_status = scalar_chr(object$uncertainty$status, "unavailable"),
    profile_target_status = if (nrow(profile_targets) > 0L) {
      "present"
    } else {
      "absent"
    },
    corpairs_status = if (has_corpairs) "present" else "absent",
    bridge_status = "diagnostic_only",
    inference_promotion = "none",
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
  class(out) <- c("drmTMB_julia_reconstruction_status", class(out))
  out
}

drm_julia_profile_targets <- function(object) {
  # Bivariate biv_gaussian q=4 path: four axes mu1/mu2/sigma1/sigma2, each with
  # a phylo SD stored in sdpars[[dpar]]. A biv_gaussian fit IS the bivariate case;
  # drm_julia_profile_targets_biv returns empty targets if no phylo SD is present
  # (e.g. a residual-only bivariate fit), so the gate is just model_type.
  is_biv <- identical(object$model$model_type, "biv_gaussian")
  if (is_biv) {
    return(drm_julia_profile_targets_biv(object))
  }

  rows <- list()
  profile_ready <- !is.null(object$bridge_payload) && !is.null(object$bridge_payload$tree)
  for (dpar in c("mu", "sigma")) {
    values <- object$sdpars[[dpar]]
    if (is.null(values) || length(values) == 0L) next
    prefixed <- startsWith(names(values), paste0(dpar, ":"))
    terms <- sub(paste0("^", dpar, ":"), "", names(values))
    for (i in which(startsWith(terms, "phylo("))) {
      term <- terms[[i]]
      scale <- drm_julia_structured_sd_scale(object, term)
      rows[[length(rows) + 1L]] <- new_profile_target_row(
        parm = paste0("sd:", dpar, ":", term), target_class = "random-effect-sd",
        dpar = dpar, term = term,
        # Legacy mean-only fits use the unprefixed `resd` block. The
        # asymmetric sigma-phylo location-scale frontend also stores its label
        # unprefixed, but its Julia block is explicitly `resd_sigma`.
        tmb_parameter = if (prefixed[[i]] || identical(dpar, "sigma")) {
          paste0("resd_", dpar)
        } else {
          "resd"
        },
        index = i, estimate = unname(values[[i]]),
        link_estimate = log(unname(values[[i]]) / scale), scale = "response",
        transformation = "exp", target_type = "direct", profile_ready = profile_ready,
        profile_note = if (profile_ready) "ready" else "julia_bridge_payload_required"
      )
    }
  }
  length(rows) == 0L && return(empty_profile_targets())
  out <- do.call(rbind, rows); row.names(out) <- NULL; validate_profile_targets(out)
}

# Julia stores the ordinary Bernoulli q = 2 working correlation as the
# `:recov` coefficient `<group>:atanh_rho`. Keep it out of `coef()` and the
# fixed-effect vcov table, but expose it as a response-scale inference target.
# The existing coefficient inference bridge can select this coordinate by its
# block and exact name; this admission stays limited to the unlabelled ordinary
# Binomial intercept-slope route.
drm_julia_binomial_q2_correlation_targets <- function(object) {
  payload <- object$bridge_payload
  formula <- object$formula
  if (
    is.null(payload) || is.null(formula) ||
      !identical(object$model$model_type, "binomial")
  ) {
    return(empty_profile_targets())
  }
  recov_name <- drm_julia_ordinary_binomial_recov_label(
    formula,
    "binomial"
  )
  values <- object$corpars$mu
  if (
    is.null(recov_name) || length(recov_name) != 1L ||
      is.null(values) || length(values) != 1L ||
      is.null(names(values)) || length(names(values)) != 1L
  ) {
    return(empty_profile_targets())
  }
  rho_name <- names(values)[[1L]]
  rho <- unname(values[[1L]])
  link_estimate <- if (
    !is.finite(rho) || abs(rho) >= DRM_RE_CORR_GUARD
  ) {
    NA_real_
  } else {
    atanh(rho / DRM_RE_CORR_GUARD)
  }
  new_profile_target_row(
    parm = paste0("cor:mu:", rho_name),
    target_class = "random-effect-correlation",
    dpar = "recov",
    term = recov_name,
    tmb_parameter = "eta_cor_mu",
    index = 1L,
    estimate = rho,
    link_estimate = link_estimate,
    scale = "response",
    transformation = "tanh",
    target_type = "direct",
    profile_ready = is.finite(link_estimate),
    profile_note = if (is.finite(link_estimate)) {
      "ready"
    } else {
      "correlation_at_transform_boundary"
    }
  )
}

# Bivariate profile targets: one row per axis (mu1, mu2, sigma1, sigma2).
# Each axis has its phylo SD in sdpars[[dpar]], keyed by the axis's phylo term
# label. The Julia `param` names are "sd_<dpar>" (e.g. "sd_mu1") and are used
# later in drm_julia_inference_confint_row to join rows to the Julia result.
drm_julia_profile_targets_biv <- function(object) {
  biv_dpars <- c("mu1", "mu2", "sigma1", "sigma2")
  bp <- object$bridge_payload
  # No phylo tree -> no among-axis SDs to profile (e.g. a residual-only bivariate fit);
  # fall back so confint() reports the supported-targets message.
  #
  # A8b: this stays empty for the residual-only route ON PURPOSE, and that is
  # NOT the reason that route had no interval target. A residual bivariate fit
  # has no random-effect SD, so there is genuinely no SD row to list here. Its
  # fixed-effect and `rho12` targets are supplied by `drm_julia_wald_targets()`,
  # which `drm_julia_profile_target_union()` and `confint.drmTMB_julia()` both
  # rbind() with this function's rows. Adding them here as well would duplicate
  # every one of them and make `drm_julia_validate_inference_targets()`'s
  # one-row match reject a valid `parm` (R/profile.R records the same trap).
  if (is.null(bp) || is.null(bp$tree)) {
    return(empty_profile_targets())
  }
  # The bivariate q4 julia fit does NOT populate sdpars (the among-axis Sigma_a
  # lives in the phylocov block). Reconstruct the fitted axis SDs from that
  # stored covariance so profile_targets() remains a truthful target inventory;
  # DRM.jl's drm_bridge_inference later re-derives the interval bounds from the
  # formula + data + tree.
  Sigma_a <- drm_julia_phylocov_matrix(object)
  if (is.null(Sigma_a)) {
    return(empty_profile_targets())
  }
  # Raw-Q-scale axis SDs from the log-Cholesky Sigma_a. DRM.jl builds the
  # phylogenetic precision Q from raw branch lengths (no unit-height
  # normalization), so these SDs are on the raw-Q scale where tip variance is
  # proportional to root-to-tip depth. To match native drmTMB's unit-height SD
  # convention -- and the univariate bridge, which multiplies its returned
  # log-SD by sd_scale = sqrt(mean(depths)) -- multiply each axis SD by the
  # shared tree's sd_scale (#693). All four axes share one tree, so one scale.
  axis_sd <- sqrt(diag(Sigma_a))
  if (
    length(axis_sd) != length(biv_dpars) ||
      any(!is.finite(axis_sd)) ||
      any(axis_sd <= 0)
  ) {
    return(empty_profile_targets())
  }
  names(axis_sd) <- biv_dpars

  # Term label for the four axis rows. The phylo term shares ONE group across the
  # four axes; its rendered label ("phylo(1 | <group>)") is carried on the fit's
  # structured_sd_scales names, which the bridge populates on BOTH the live fit and
  # the synthetic fixtures  -  so use that as the primary source. Fall back to the
  # parsed formula's phylo group, then bp$group, then a literal. This labels the
  # confint() parm rows with the real grouping variable instead of "group".
  scales <- object$structured_sd_scales
  if (is.null(scales)) {
    scales <- bp$structured_sd_scales
  }
  # The shared per-axis sd_scale (sqrt(mean(depths))). structured_sd_scales
  # carries one entry per axis label, all equal for a single tree; take the first
  # finite positive value, defaulting to 1 (unit-height / absent scale).
  sd_scale <- 1
  if (!is.null(scales) && length(scales)) {
    finite_scale <- unname(scales[is.finite(scales) & scales > 0])
    if (length(finite_scale)) {
      sd_scale <- finite_scale[[1L]]
    }
  }
  # Report the axis SDs on the native (unit-height) scale.
  axis_sd <- axis_sd * sd_scale
  scale_label <- if (
    !is.null(scales) && length(scales) && !is.null(names(scales))
  ) {
    names(scales)[[1]]
  } else {
    NULL
  }
  term <- if (!is.null(scale_label) && nzchar(scale_label)) {
    scale_label
  } else {
    phylo_terms <- unlist(
      lapply(bp$formula$entries, function(entry) {
        Filter(function(term) identical(term$type, "phylo"), entry$structured)
      }),
      recursive = FALSE
    )
    group <- if (length(phylo_terms) && !is.null(phylo_terms[[1]]$group)) {
      phylo_terms[[1]]$group
    } else if (!is.null(bp$group)) {
      bp$group
    } else {
      "group"
    }
    paste0("phylo(1 | ", group, ")")
  }
  rows <- vector("list", length(biv_dpars))
  for (i in seq_along(biv_dpars)) {
    dpar <- biv_dpars[[i]]
    rows[[i]] <- new_profile_target_row(
      parm = paste0("sd:", dpar, ":", term),
      target_class = "random-effect-sd",
      dpar = dpar,
      term = term,
      tmb_parameter = paste0("resd_", dpar),
      index = i,
      estimate = unname(axis_sd[[dpar]]),
      # Mirror the univariate transform: link_estimate = log(estimate / scale)
      # recovers the raw-Q-scale log-SD (see drm_julia_profile_targets_row,
      # line ~1639). drm_julia_inference_confint_multi later re-derives the
      # per-axis scale from estimate / exp(link_estimate).
      link_estimate = log(unname(axis_sd[[dpar]]) / sd_scale),
      scale = "response",
      transformation = "exp",
      target_type = "direct",
      profile_ready = TRUE,
      profile_note = "ready"
    )
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  validate_profile_targets(out)
}

drm_julia_structured_sd_scale <- function(object, term) {
  scales <- object$structured_sd_scales
  if (is.null(scales) && !is.null(object$bridge_payload)) {
    scales <- object$bridge_payload$structured_sd_scales
  }
  if (!is.null(scales) && term %in% names(scales)) {
    return(unname(scales[[term]]))
  }
  1
}

drm_julia_structured_parameters <- function(
  coefficients,
  formula,
  sd_scales = NULL
) {
  empty_sdpars <- list(mu = numeric(), sigma = numeric())
  empty_corpars <- list()
  structured <- coefficients[startsWith(names(coefficients), "resd_")]
  recov <- coefficients[startsWith(names(coefficients), "recov_")]
  if (length(structured) == 0L && length(recov) == 0L) {
    return(list(sdpars = empty_sdpars, corpars = empty_corpars))
  }

  # Structured terms that yield a `resd_<group>` SD block on the Julia side:
  # the phylo route plus the general-covariance relmat / animal / spatial route.
  # Keying the SD by each term's formula label (e.g. "relmat(1 | id)") matches
  # the native drmTMB extractor naming.
  structured_types <- c("phylo", drm_julia_structured_marker_types())
  terms <- unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) term$type %in% structured_types,
        entry$structured
      )
    }),
    recursive = FALSE
  )
  labels <- sub("^resd_", "", names(structured))
  dpars <- rep("mu", length(structured))
  if (length(terms) == length(structured)) {
    labels <- vapply(terms, `[[`, character(1L), "label")
    dpars <- vapply(terms, `[[`, character(1L), "dpar")
  } else {
    # N10 follow-up (2026-09-03): a bare `resd_<group>_<internal-name>` block
    # with no `entry$structured` counterpart at all (an ORDINARY, non-phylo
    # random intercept on a non-`mu` dpar, e.g. `sigma ~ (1 | g)`) falls into
    # this branch, not the `terms`-matched one above -- `drm_julia_ordinary_nonmu_resd_map()`
    # (a helper shared with `drm_julia_bridge_payload_coef_labels()`) reattributes
    # it from the hard-coded "mu" default to the dpar it actually belongs to,
    # with the SAME "(1 | <group>)" label the native TMB engine's `sdpars`
    # uses for this construct. Anything the map does not recognise (every
    # OTHER bare-`resd` shape this file already handles some other way, or an
    # unmeasured shape) keeps the pre-existing "mu" default unchanged.
    ordinary_resd <- drm_julia_ordinary_nonmu_resd_map(formula)
    for (i in seq_along(labels)) {
      hit <- ordinary_resd[[labels[[i]]]]
      if (!is.null(hit)) {
        dpars[[i]] <- hit$dpar
        labels[[i]] <- hit$label
      }
    }
  }

  sdpars <- empty_sdpars
  for (i in seq_along(structured)) {
    dpar <- dpars[[i]]
    if (is.null(sdpars[[dpar]])) {
      sdpars[[dpar]] <- numeric()
    }
    scale <- if (!is.null(sd_scales) && labels[[i]] %in% names(sd_scales)) {
      unname(sd_scales[[labels[[i]]]])
    } else {
      1
    }
    sdpars[[dpar]][[labels[[i]]]] <- exp(unname(structured[[i]])) * scale
  }

  corpars <- empty_corpars
  # Ordinary Bernoulli q = 2 uses one atanh-correlation coefficient. Expose
  # its response-scale value with the same name and open-bound clamp as TMB.
  # Keep the three-coefficient structured phylogenetic route below unchanged.
  ordinary_binomial_recov <- drm_julia_ordinary_binomial_recov_label(
    formula,
    "binomial"
  )
  if (
    length(recov) == 1L &&
      !is.null(ordinary_binomial_recov) &&
      identical(names(recov), paste0("recov_", ordinary_binomial_recov))
  ) {
    mu_entry <- Filter(
      function(entry) identical(entry$dpar, "mu"),
      formula$entries
    )[[1L]]
    if (length(mu_entry$structured) == 1L &&
        identical(mu_entry$structured[[1L]]$type, "animal")) {
      structured_term <- mu_entry$structured[[1L]]
      term <- list(
        variable = structured_term$variables[[1L]],
        group = structured_term$group
      )
    } else {
      random_terms <- extract_random_mu_terms(mu_entry$rhs, "mu")$terms
      term <- random_terms[[1L]]
    }
    correlation <- 0.99999999 * tanh(as.numeric(recov[[1L]]))
    correlation_name <- paste0(
      "cor((Intercept),",
      term$variable,
      " | ",
      term$group,
      ")"
    )
    corpars$mu <- stats::setNames(correlation, correlation_name)
  }

  if (
    length(recov) == 3L &&
      length(ordinary_binomial_recov) == 3L &&
      identical(names(recov), paste0("recov_", ordinary_binomial_recov))
  ) {
    mu_entry <- Filter(
      function(entry) identical(entry$dpar, "mu"),
      formula$entries
    )[[1L]]
    term <- extract_random_mu_terms(mu_entry$rhs, "mu")$terms[[1L]]
    partial <- tanh(as.numeric(recov))
    p21 <- partial[[1L]]
    p31 <- partial[[2L]]
    p32_given_1 <- partial[[3L]]
    rho23 <- p21 * p31 + sqrt(1 - p21^2) * sqrt(1 - p31^2) * p32_given_1
    correlations <- c(p21, p31, rho23)
    correlation_names <- c(
      paste0("cor((Intercept),", term$variables[[1L]], " | ", term$group, ")"),
      paste0("cor((Intercept),", term$variables[[2L]], " | ", term$group, ")"),
      paste0("cor(", term$variables[[1L]], ",", term$variables[[2L]],
             " | ", term$group, ")")
    )
    corpars$mu <- stats::setNames(correlations, correlation_names)
  }

  if (!is.null(ordinary_binomial_recov) &&
      !drm_julia_binomial_animal_q2_sd_route_admitted(formula)) {
    mu_entry <- Filter(
      function(entry) identical(entry$dpar, "mu"),
      formula$entries
    )[[1L]]
    term <- extract_random_mu_terms(mu_entry$rhs, "mu")$terms[[1L]]
    q <- length(term$coef_names)
    n_cor <- q * (q - 1L) / 2L
    if (q >= 4L && length(recov) == n_cor &&
        length(ordinary_binomial_recov) == n_cor &&
        identical(names(recov), paste0("recov_", ordinary_binomial_recov))) {
      eta <- as.numeric(recov)
      partial <- tanh(eta)
      L <- matrix(0, nrow = q, ncol = q)
      L[1L, 1L] <- 1
      position <- 0L
      stable_sech <- function(value) {
        2 * exp(-abs(value)) / (1 + exp(-2 * abs(value)))
      }
      for (i in seq.int(2L, q)) {
        row_scale <- 1
        for (j in seq_len(i - 1L)) {
          position <- position + 1L
          L[i, j] <- row_scale * partial[[position]]
          row_scale <- row_scale * stable_sech(eta[[position]])
        }
        L[i, i] <- row_scale
      }
      marginal <- tcrossprod(L)
      diag(marginal) <- 1
      pairs <- utils::combn(seq_len(q), 2L)
      correlations <- vapply(seq_len(ncol(pairs)), function(i) {
        marginal[pairs[1L, i], pairs[2L, i]]
      }, numeric(1L))
      correlation_names <- paste0(
        "cor(", term$coef_names[pairs[1L, ]], ",",
        term$coef_names[pairs[2L, ]], " | ", term$group, ")"
      )
      corpars$mu <- stats::setNames(correlations, correlation_names)
    }
  }

  if (length(recov) == 3L) {
    recov_labels <- sub("^recov_", "", names(recov))
    recov <- stats::setNames(as.numeric(unname(recov)), recov_labels)
    recov_value <- function(suffix) {
      hit <- grep(paste0(":", suffix, "$"), names(recov))
      if (length(hit) != 1L) {
        return(NA_real_)
      }
      unname(recov[[hit]])
    }
    log_l11 <- recov_value("L11")
    log_l22 <- recov_value("L22")
    l21 <- recov_value("L21")
    phylo_terms <- Filter(
      function(term) identical(term$type, "phylo"),
      terms
    )
    mu_terms <- Filter(
      function(term) identical(term$dpar, "mu"),
      phylo_terms
    )
    sigma_terms <- Filter(
      function(term) identical(term$dpar, "sigma"),
      phylo_terms
    )
    if (
      length(mu_terms) == 1L &&
        length(sigma_terms) == 1L &&
        all(is.finite(c(log_l11, log_l22, l21)))
    ) {
      scale_for <- function(label) {
        if (!is.null(sd_scales) && length(sd_scales) > 0L) {
          hits <- which(names(sd_scales) == label)
          if (length(hits) > 0L) {
            return(unname(sd_scales[[hits[[1L]]]]))
          }
        }
        1
      }
      l11 <- exp(log_l11)
      l22 <- exp(log_l22)
      sd_mu <- l11 * scale_for(mu_terms[[1L]]$label)
      sd_sigma <- sqrt(l21^2 + l22^2) * scale_for(sigma_terms[[1L]]$label)
      rho <- l21 / sqrt(l21^2 + l22^2)
      mu_label <- paste0("mu:", mu_terms[[1L]]$label)
      sigma_label <- paste0("sigma:", sigma_terms[[1L]]$label)
      sdpars$mu[[mu_label]] <- sd_mu
      sdpars$sigma[[sigma_label]] <- sd_sigma
      cor_name <- paste0(
        "cor(mu:(Intercept),sigma:(Intercept) | phylo | ",
        mu_terms[[1L]]$group,
        ")"
      )
      corpars$phylo <- stats::setNames(rho, cor_name)
    }
  }

  list(sdpars = sdpars, corpars = corpars)
}

# Translate modeled random-effect SD coefficients into the same group-level
# response-scale values exposed by native-TMB `sdpars`. Constant structured
# scales continue through the provider-specific route above.
drm_julia_sd_regression_offsets <- function(
  formula,
  structured_sd_scales = NULL,
  family_type = NULL
) {
  out <- numeric()
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(out)
  }
  # DRM.jl's Gaussian phylogenetic SD-regression route already returns the SD
  # coefficients on the correlation scale native drmTMB uses, so shifting the
  # intercept by log(sqrt(tree height)) would count the tree scale twice
  # (measured 2026-11-02 on a height-2 tree: bridge minus native was 0.3466 for
  # Gaussian and 0 for Gamma, Binomial and Poisson). The non-Gaussian routes
  # report the raw branch-length scale and keep the shift.
  if (identical(family_type, "gaussian")) {
    return(out)
  }
  terms <- unlist(lapply(formula$entries, function(entry) {
    Filter(function(term) identical(term$type, "phylo"), entry$structured)
  }), recursive = FALSE)
  for (entry in entries) {
    if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) {
      next
    }
    target <- parse_sd_lhs(entry$lhs)
    is_phylogenetic_sd <- target$fun %in% c("sd", "sd_phylo") &&
      identical(target$level, "phylogenetic")
    if (!is_phylogenetic_sd) {
      next
    }
    matching_terms <- Filter(function(term) {
      identical(term$type, "phylo") && identical(term$group, target$group)
    }, terms)
    if (length(matching_terms) != 1L) {
      cli::cli_abort(c(
        "The Julia bridge could not resolve one phylogenetic covariance scale for {.val {target$dpar}}.",
        "x" = "Found {length(matching_terms)} phylogenetic terms for grouping variable {.field {target$group}}."
      ))
    }
    scale <- drm_julia_structured_sd_scale(
      list(structured_sd_scales = structured_sd_scales),
      matching_terms[[1L]]$label
    )
    if (length(scale) != 1L || !is.numeric(scale) ||
        !is.finite(scale) || scale <= 0) {
      cli::cli_abort(
        "The Julia bridge requires a finite positive scale for phylogenetic target {.val {target$dpar}}."
      )
    }
    block <- "sd_phylo"
    offset <- log(scale)
    if (block %in% names(out) &&
        !isTRUE(all.equal(unname(out[[block]]), offset))) {
      cli::cli_abort(c(
        "Julia phylogenetic SD targets sharing coefficient block {.val {block}} require the same tree scale.",
        "x" = "The bridge cannot map different covariance scales onto one fixed-effect coefficient block."
      ))
    }
    out[[block]] <- offset
  }
  out
}

drm_julia_sd_regression_offset <- function(object, block) {
  offsets <- object$sd_regression_offsets
  if (is.null(offsets) || !block %in% names(offsets)) {
    return(0)
  }
  unname(offsets[[block]])
}

drm_julia_sdpars <- function(
  coefficients,
  formula,
  data,
  sd_regression_offsets = numeric()
) {
  out <- list()
  entries <- formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(out)
  }
  for (entry in entries) {
    if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) {
      next
    }
    target <- parse_sd_lhs(entry$lhs)
    is_ordinary_sd <- identical(target$fun, "sd") && is.na(target$level)
    is_phylogenetic_sd <- target$fun %in% c("sd", "sd_phylo") &&
      identical(target$level, "phylogenetic")
    is_animal_sd <- identical(target$fun, "sd_animal") &&
      identical(target$level, "animal")
    is_relmat_sd <- identical(target$fun, "sd_relmat") &&
      identical(target$level, "relmat")
    if (!is_ordinary_sd && !is_phylogenetic_sd && !is_animal_sd &&
        !is_relmat_sd) {
      next
    }
    target_dpar <- drm_julia_sd_public_dpar(target)
    values <- drm_julia_predict_sd(
      list(
        formula = formula,
        data = data,
        coefficients = coefficients,
        sd_regression_offsets = sd_regression_offsets
      ),
      target_dpar,
      type = "response"
    )
    out[[target_dpar]] <- values
  }
  out
}


# Population-level SD prediction for ordinary or phylogenetic random-effect
# scale regression. Predictors must be constant within each grouping level;
# taking the first row is safe only after this equality check.
drm_julia_predict_sd <- function(
  object,
  dpar,
  newdata = NULL,
  type = c("response", "link")
) {
  type <- match.arg(type)
  entries <- object$formula$entries
  matches <- Filter(function(entry) {
    !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs) &&
      identical(drm_julia_sd_public_dpar(parse_sd_lhs(entry$lhs)), dpar)
  }, entries)
  if (length(matches) != 1L) {
    cli::cli_abort(
      "{.fn predict} could not resolve exactly one random-effect SD target {.val {dpar}}."
    )
  }
  entry <- matches[[1L]]
  target <- parse_sd_lhs(entry$lhs)
  is_ordinary_sd <- identical(target$fun, "sd") && is.na(target$level)
  is_phylogenetic_sd <- target$fun %in% c("sd", "sd_phylo") &&
    identical(target$level, "phylogenetic")
  is_phylogenetic_interaction_sd <- identical(target$fun, "sd_phylo") &&
    identical(target$level, "phylogenetic_interaction")
  is_animal_sd <- identical(target$fun, "sd_animal") &&
    identical(target$level, "animal")
  is_relmat_sd <- identical(target$fun, "sd_relmat") &&
    identical(target$level, "relmat")
  is_spatial_sd <- identical(target$fun, "sd_spatial") &&
    identical(target$level, "spatial")
  if (!is_ordinary_sd && !is_phylogenetic_sd &&
      !is_phylogenetic_interaction_sd && !is_animal_sd &&
      !is_relmat_sd && !is_spatial_sd) {
    cli::cli_abort(
      "{.fn predict} on the Julia bridge currently supports ordinary, phylogenetic, phylogenetic-interaction, animal, relmat, and admitted fixed-coordinate spatial random-effect SD targets."
    )
  }
  dat <- if (is.null(newdata)) object$data else newdata
  if (!is.data.frame(dat)) {
    cli::cli_abort("{.arg newdata} must be a data frame.")
  }
  group <- target$group
  group_value <- if (group %in% names(dat)) {
    as.character(dat[[group]])
  } else if (!is.null(newdata)) {
    # The SD depends only on its predictors, so rows of `newdata` without the
    # grouping column are separate groups, as in the native engine.
    as.character(seq_len(nrow(dat)))
  } else {
    cli::cli_abort(
      "{.fn predict} requires grouping column {.field {group}} for {.val {dpar}}."
    )
  }
  if (anyNA(group_value)) {
    cli::cli_abort(
      "{.fn predict} requires non-missing grouping values for {.val {dpar}}."
    )
  }
  train <- object$data
  if (!is.data.frame(train)) {
    cli::cli_abort(
      "{.fn predict} needs the original {.arg data} to rebuild the SD design."
    )
  }
  fixed_formula <- stats::reformulate(deparse1(entry$rhs))
  train_frame <- stats::model.frame(fixed_formula, data = train)
  train_terms <- stats::terms(train_frame)
  # model.frame() would take an absent predictor from the user's workspace.
  absent <- setdiff(all.vars(train_terms), names(dat))
  if (!is.null(newdata) && length(absent) > 0L) {
    cli::cli_abort(c(
      "New prediction data is missing required predictor{?s} for {.val {dpar}}.",
      i = "Missing predictor{?s}: {.var {absent}}."
    ))
  }
  xlev <- stats::.getXlevels(train_terms, train_frame)
  new_frame <- stats::model.frame(
    train_terms,
    data = dat,
    na.action = stats::na.pass,
    xlev = xlev
  )
  X <- stats::model.matrix(
    train_terms,
    new_frame,
    xlev = xlev,
    contrasts.arg = drm_julia_treatment_contrasts(new_frame)
  )
  if (anyNA(X) || any(!is.finite(X))) {
    cli::cli_abort(
      "{.fn predict} requires finite, non-missing SD predictors."
    )
  }
  block <- drm_julia_sd_fit_block(object, target)
  beta <- if (is.list(object$coefficients)) {
    object$coefficients[[block]]
  } else {
    parsed <- drm_julia_split_coef_name(names(object$coefficients))
    selected <- which(parsed$dpar == block)
    stats::setNames(object$coefficients[selected], parsed$term[selected])
  }
  if (is.null(beta) || length(beta) == 0L) {
    cli::cli_abort(
      "The Julia bridge fit has no coefficient block for {.val {dpar}}."
    )
  }
  common <- intersect(colnames(X), names(beta))
  if (length(common) != ncol(X) || length(common) != length(beta)) {
    cli::cli_abort(
      "The SD design columns do not match the fitted {.val {dpar}} coefficients."
    )
  }
  groups <- unique(group_value)
  first <- match(groups, group_value)
  X_group <- X[first, common, drop = FALSE]
  for (i in seq_along(groups)) {
    rows <- which(group_value == groups[[i]])
    if (length(rows) > 1L && any(X[rows, common, drop = FALSE] !=
                                 matrix(X_group[i, ], nrow = length(rows),
                                        ncol = ncol(X_group), byrow = TRUE))) {
      cli::cli_abort(c(
        "SD predictors must be constant within each random-effect group.",
        "x" = "The supplied {.arg data} give different SD-design rows for group {.val {groups[[i]]}}.",
        "i" = "Supply one group-level predictor value per {.val {group}}."
      ))
    }
  }
  eta_group <- as.numeric(X_group[, common, drop = FALSE] %*% beta[common])
  offset <- drm_julia_sd_regression_offset(object, block)
  if (length(offset) != 1L || !is.finite(offset) ||
      "(Intercept)" %in% names(beta)) {
    offset <- 0
  }
  eta_group <- eta_group + offset
  if (is.null(newdata)) {
    eta <- stats::setNames(eta_group, paste0(dpar, ":", groups))
  } else {
    eta <- eta_group[match(group_value, groups)]
    row_labels <- row.names(dat)
    if (is.null(row_labels) || length(row_labels) != length(eta)) {
      row_labels <- as.character(seq_along(eta))
    }
    names(eta) <- row_labels
  }
  if (identical(type, "link")) eta else stats::setNames(exp(eta), names(eta))
}

drm_julia_vcov <- function(x, coef_names) {
  if (is.matrix(x)) {
    out <- matrix(as.numeric(x), nrow = nrow(x), ncol = ncol(x))
  } else if (is.list(x) && length(x) == length(coef_names)) {
    rows <- lapply(x, function(row) as.numeric(unlist(row, use.names = FALSE)))
    out <- do.call(rbind, rows)
  } else {
    out <- matrix(
      as.numeric(unlist(x, use.names = FALSE)),
      nrow = length(coef_names),
      ncol = length(coef_names)
    )
  }
  dimnames(out) <- list(coef_names, coef_names)
  out
}

# Build the `opt` slot for a Julia-engine fit from what the DRM.jl bridge
# actually reports. It used to be `list(convergence = <0/1>)` -- a bare integer
# with no message and no iteration count, so `summary()` and any user asking
# "why is convergence 1?" had nothing to read (DRM.jl #646, drmTMB A8c).
#
# DRM.jl sends a `converged` Bool (the raw optimiser flag AND a non-degenerate
# optimum AND no geometry-screen hit, DRModels.jl #1129; a `:boundary` fit
# still sends true) and an `iterations` Int whose -1 means "this
# route does not record it" -- NOT zero. There is no Optim.jl message string on
# the wire, so `message` is composed here from the two facts that did cross, and
# says so; it is never presented as a verbatim optimiser message.
# `fit_failed` / `fit_failed_message` are sent by newer DRModels.jl bridges
# (DRModels.jl #1270) when the fit failed; loglik is then NaN. An older Julia
# package sends neither key, and NULL means "not failed".
drm_julia_fit_failed <- function(result) {
  isTRUE(result[["fit_failed"]])
}

drm_julia_warn_fit_failed <- function(result) {
  if (!drm_julia_fit_failed(result)) {
    return(invisible(FALSE))
  }
  detail <- as.character(result[["fit_failed_message"]] %||% "")
  detail <- detail[!is.na(detail)]
  detail <- if (length(detail) >= 1L) detail[[1L]] else ""
  cli::cli_warn(c(
    "The Julia fit failed, so {.fn logLik} is {.code NaN} and the estimates should not be used.",
    "i" = if (nzchar(detail)) {
      "Julia reported: {detail}"
    },
    ">" = paste(
      "Refit with {.code engine = \"tmb\"}, or check the data scaling",
      "(for example centre and scale continuous predictors) and try again."
    )
  ))
  invisible(TRUE)
}

drm_julia_opt_slot <- function(result) {
  fit_failed <- drm_julia_fit_failed(result)
  converged <- isTRUE(result[["converged"]]) && !fit_failed
  iterations <- suppressWarnings(as.integer(result[["iterations"]] %||% NA_integer_))
  if (length(iterations) != 1L || is.na(iterations) || iterations < 0L) {
    iterations <- NA_integer_
  }
  message <- if (fit_failed) {
    "DRM.jl reported a failed fit; the log-likelihood is NaN and this fit should not be used."
  } else if (converged) {
    "DRM.jl reported a converged, non-degenerate optimum."
  } else {
    paste(
      "DRM.jl reported no convergence, or an optimum it judged degenerate.",
      "Check the fitted scale parameters and the log-likelihood before using",
      "this fit."
    )
  }
  message <- if (is.na(iterations)) {
    paste(message, "Optimiser iterations were not recorded by this route.")
  } else {
    paste0(message, " Optimiser iterations: ", iterations, ".")
  }
  list(
    convergence = if (converged) 0L else 1L,
    iterations = iterations,
    message = message,
    fit_failed = fit_failed
  )
}

# The named vectors of a two-response fit (fitted, residuals and sigma) arrive
# as a Julia Dict, and the order of a Dict's keys depends on the Julia version
# (measured: fitted mu1, mu2 on 1.13.5 but mu2, mu1 on 1.10.14; sigma sigma1,
# rho12, sigma2 on 1.10.14 and nu, sigma1, rho12, sigma2 on 1.13.5 for the
# Student-t family). Put the names in one fixed order, the order the model's
# parameters are documented in, so every accessor built on this decoding gives
# the same answer. This applies only when a response-numbered name (mu1, mu2,
# sigma1 or sigma2) is present, which marks a two-response result. Any other
# list, such as the sigma, nu and zi of a one-response fit, keeps the order it
# arrived in. Inside a two-response result, names outside the fixed set keep
# their arrival order after the listed ones.
drm_julia_canonical_name_order <- function(x) {
  canonical <- c("mu1", "mu2", "sigma1", "sigma2", "nu", "rho12")
  if (!any(names(x) %in% c("mu1", "mu2", "sigma1", "sigma2"))) {
    return(x)
  }
  rank <- match(names(x), canonical, nomatch = length(canonical) + 1L)
  x[order(rank, seq_along(x))]
}

drm_julia_plain <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  if (is.matrix(x)) {
    return(x)
  }
  if (is.list(x)) {
    if (length(x) == 0L) {
      return(list())
    }
    if (!is.null(names(x)) && all(nzchar(names(x)))) {
      return(lapply(drm_julia_canonical_name_order(x), function(value) {
        as.numeric(unlist(value, use.names = FALSE))
      }))
    }
    return(as.numeric(unlist(x, use.names = FALSE)))
  }
  if (is.numeric(x) || is.logical(x)) {
    return(x)
  }
  x
}

# Unlike dpar vectors, the conditional-RE payload deliberately mixes character
# labels and numeric vectors. `drm_julia_plain()` is therefore unsuitable: its
# named-list branch correctly flattens ordinary dpars but would coerce labels to
# NA. Decode this small versioned transport record explicitly.
drm_julia_conditional_component_plain <- function(x) {
  x <- as.list(x)
  kind <- as.character(x$kind)[[1L]]
  modes <- x$modes
  if (identical(kind, "correlated")) {
    modes <- as.matrix(modes)
    storage.mode(modes) <- "double"
  } else {
    modes <- as.numeric(unlist(modes, use.names = FALSE))
  }
  list(
    kind = kind,
    group = as.character(x$group)[[1L]],
    levels = as.character(unlist(x$levels, use.names = FALSE)),
    gidx = as.numeric(unlist(x$gidx, use.names = FALSE)),
    loading_source = as.character(x$loading_source)[[1L]],
    loading = as.numeric(unlist(x$loading, use.names = FALSE)),
    modes = modes
  )
}

drm_julia_conditional_re_plain <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  x <- as.list(x)
  if (!is.list(x)) {
    return(x)
  }
  kind <- as.character(x$kind)[[1L]]
  if (identical(kind, "gaussian_mu_ordinary_components_v2")) {
    return(list(
      kind = kind,
      components = lapply(as.list(x$components), drm_julia_conditional_component_plain),
      sigma_clamp_active = isTRUE(as.logical(x$sigma_clamp_active)[[1L]])
    ))
  }
  list(
    kind = kind,
    group = as.character(x$group)[[1L]],
    levels = as.character(unlist(x$levels, use.names = FALSE)),
    gidx = as.numeric(unlist(x$gidx, use.names = FALSE)),
    blup = as.numeric(unlist(x$blup, use.names = FALSE))
  )
}

# Structured-field conditional payload (b34). DRModels.jl exports, for a
# structured relmat() / animal() / spatial() mean field on the routes listed in
# NEWS.md, the per-row link-scale contribution of the field at its conditional
# (inner Laplace) mode, `eta_re` in data row order, and the mode vector of each
# field component in first-seen group order (the row order of the K / A matrix
# the bridge sends). Absent for every other route.
drm_julia_conditional_structured_plain <- function(x) {
  if (is.null(x)) {
    return(NULL)
  }
  x <- as.list(x)
  kind <- as.character(x$kind)[[1L]]
  if (identical(kind, "structured_eta_re_v1_failed")) {
    return(list(kind = kind))
  }
  list(
    kind = kind,
    eta_re = as.numeric(unlist(x$eta_re, use.names = FALSE)),
    modes = lapply(as.list(x$modes), function(m) {
      as.numeric(unlist(m, use.names = FALSE))
    })
  )
}

#' @export
print.drmTMB_julia <- function(x, ...) {
  cli::cli_text("<drmTMB Julia-engine fit>")
  if (drm_has_fixed_priors(x)) {
    cli::cli_text("  covariance: local penalized-Hessian curvature; confidence intervals are not implemented")
  }
  cli::cli_text("  observations: {x$nobs}")
  if (!is.null(x$estimator)) {
    cli::cli_text("  estimator: {x$estimator}{drm_reml_status_detail(x)}")
  }
  cli::cli_text("  logLik: {format(x$logLik, digits = 4)}")
  if (isTRUE(x$fit_failed)) {
    cli::cli_text("  FAILED FIT: the Julia fit failed; logLik is NaN. Refit with engine = \"tmb\".")
  }
  cli::cli_text("  convergence_status: {convergence_status(x)}")
  cli::cli_text("  convergence: {x$opt$convergence}")
  invisible(x)
}

#' @export
coef.drmTMB_julia <- function(object, dpar = NULL, ...) {
  if (is.null(dpar)) {
    return(object$coefficients)
  }
  aliases <- drm_julia_lss_dpar_aliases(object)
  if (length(dpar) == 1L && dpar %in% names(aliases)) {
    dpar <- unname(aliases[[dpar]])
  }
  dpar <- drm_resolve_fitted_dpar_name(dpar, names(object$coefficients))
  object$coefficients[[dpar]]
}

#' @exportS3Method nlme::fixef
fixef.drmTMB_julia <- function(object, ...) {
  coef.drmTMB_julia(object, ...)
}

#' @export
vcov.drmTMB_julia <- function(object, ..., dpar = NULL) {
  if (is.null(dpar)) {
    return(object$vcov)
  }
  aliases <- drm_julia_lss_dpar_aliases(object)
  if (length(dpar) == 1L && dpar %in% names(aliases)) {
    dpar <- unname(aliases[[dpar]])
  }
  dpar <- drm_resolve_fitted_dpar_name(dpar, names(object$coefficients))
  # Julia covariance rows are named "<block>_<coefficient>".
  keep <- drm_julia_split_coef_name(rownames(object$vcov))$dpar == dpar
  if (!any(keep)) {
    cli::cli_abort("No covariance rows are available for {.code dpar = {.val {dpar}}}.")
  }
  object$vcov[keep, keep, drop = FALSE]
}

#' Confidence intervals for an `engine = "julia"` fit
#'
#' `engine = "julia"` is a current, actively-admitted fitting route (see
#' `R/julia-family-registry.R` and `vignettes/julia-engine.Rmd` for which
#' families and routes it covers). This method computes intervals for an
#' existing `drmTMB_julia` object.
#'
#' For a `drmTMB_julia` fit, `confint()` exposes two interval families:
#'
#' * `method = "wald"` (the default) builds symmetric Wald intervals for the
#'   fixed-effect coefficients (mu, sigma, ...) on the linear-predictor (link)
#'   scale, response-scale distributional-scale aliases (`sigma`, `sigma1`,
#'   `sigma2`), and ordinary random-effect SD (and correlated random-slope SD
#'   and correlation) rows on the response scale, using the working-scale
#'   covariance DRM.jl marshals back through the bridge (`vcov(object)` and
#'   `object$bridge$vcov`). This mirrors the native drmTMB Wald path on the
#'   same log-SD and guarded-atanh working scales.
#' * `method = "profile"` / `method = "bootstrap"` re-enter DRM.jl's inference
#'   primitive. Two target families are supported:
#'   - the phylogenetic SD targets, transformed back to the positive response
#'     scale: the univariate Gaussian `sd:mu:phylo(1 | species)` and
#'     `sd:sigma:phylo(1 | species)` targets, and
#'     the four bivariate q = 4 targets `sd:mu1:*`, `sd:mu2:*`, `sd:sigma1:*`,
#'     and `sd:sigma2:*`;
#'   - ordinary fixed-effect coefficients (`fixef:<dpar>:<coef>`, e.g.
#'     `"fixef:mu:x"`), reported on the same link scale as the Wald rows. Not
#'     available for the bivariate q = 4 route (`biv_gaussian`), whose fixed
#'     effects are not individually profiled here.
#'
#' Ordered cutpoints of a [cumulative_logit()] fit are the documented
#' exception. [profile_targets()] lists them (`"ordinal:cutpoint:<label>"`)
#' so they are discoverable, and the fitted values are on the object in
#' `fit$ordinal$cutpoints`, but no interval method routes them: DRM.jl's
#' bridge inference accepts only fixed-effect and SD targets, so `confint()`
#' refuses a cutpoint target for every `method` and points at
#' `engine = "tmb"`, whose constrained cutpoint profile does solve them.
#'
#' @param object A `drmTMB_julia` fit, or a legacy `drmTMB_julia_xfam` fit
#'   for the restricted cross-family interval method.
#' @param parm Optional target selection. For `"wald"`, compact coefficient
#'   labels (`"mu:x"`) or full names (`"fixef:mu:x"`); for `"profile"` /
#'   `"bootstrap"`, either a fixed-effect target such as `"fixef:mu:x"` (or
#'   the compact `"mu:x"` alias) or a supported SD target name such as
#'   `"sd:mu:phylo(1 | species)"` / `"sd:sigma:phylo(1 | species)"` or,
#'   for q = 4 bivariate fits,
#'   `"sd:sigma1:phylo(1 | species)"`.
#' @param level Confidence level.
#' @param method `"wald"` (default), `"profile"`, or `"bootstrap"`.
#' @param R Bootstrap replicate count (used only when `method = "bootstrap"`).
#' @param seed Optional bootstrap seed.
#' @param threads Logical; request Julia-side threaded refits for the
#'   profile / bootstrap path. `threads = TRUE` uses the threads Julia already
#'   has; it cannot start more. Set `JULIA_NUM_THREADS` (for example
#'   `Sys.setenv(JULIA_NUM_THREADS = "8")`) before the first
#'   `engine = "julia"` call in a fresh R session. If Julia is running
#'   single-threaded, refits run serially and a one-time message says so.
#'   Setting `JULIA_NUM_THREADS` alone does not parallelise refits either,
#'   because `threads` defaults to `FALSE`. Avoid combining many Julia threads
#'   with many BLAS threads.
#' @param ... Unused.
#'
#' @return A confidence-interval data frame with the shared `parm`, `level`,
#'   `lower`, `upper`, `scale`, `transformation`, `tmb_parameter`, `index`,
#'   `method`, and `conf.status` columns.
#' @export
confint.drmTMB_julia <- function(
  object,
  parm = NULL,
  level = 0.95,
  method = c("wald", "profile", "bootstrap"),
  R = 199L,
  seed = NULL,
  threads = FALSE,
  ...
) {
  drm_abort_fixed_prior_inference(object, "confint")
  # biv_student defers ALL interval claims natively (R/profile.R
  # `confint.drmTMB` aborts for this model type, and R/family.R documents
  # "interval inference are deferred"). Measured 2026-09-05 on this branch
  # before this guard existed: `confint()` on a live `engine = "julia"`
  # biv_student fit returned a 10-row Wald table while `engine = "tmb"` on the
  # SAME fit refused. Admitting the family to the bridge must not smuggle in an
  # interval surface the package deliberately withholds -- the SE parity receipt
  # (rtol 1e-3) says the two engines agree on standard errors, which is NOT an
  # interval-coverage claim and cannot stand in for one. Refuse, with the native
  # wording, so both engines answer the question the same way.
  if (identical(object$model$model_type, "biv_student")) {
    cli::cli_abort(
      "{.fn confint} is not implemented for model type {.val {object$model$model_type}}; interval and profile claims are deferred."
    )
  }
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "Additional arguments in {.arg ...} are not used by Julia-engine confidence intervals yet."
    )
  }
  method <- validate_interval_method(
    method,
    c("wald", "profile", "bootstrap"),
    "confint()"
  )
  validate_profile_level(level)

  # #1144: an ordered-cutpoint target of a `cumulative_logit()` bridge fit.
  # Refused HERE, before the method branch, so "wald", "profile" and
  # "bootstrap" all give the same answer -- and so the answer names the
  # cutpoint and the engine that has it, instead of the "Unknown
  # confidence-interval target" typo diagnosis every method used to give for
  # a target that is plainly on the fit
  # (R/julia-family-cumulative_logit.R).
  if (drm_julia_is_ordinal_parm(object, parm)) {
    drm_julia_ordinal_interval_refusal(object, parm, method)
  }

  if (identical(method, "wald") && !is.null(parm)) {
    correlation_targets <- drm_julia_binomial_q2_correlation_targets(object)
    correlation_match <- tryCatch(
      profile_match_confint_targets(
        correlation_targets,
        parm,
        fixed_only = FALSE
      ),
      error = function(cnd) empty_profile_targets()
    )
    if (nrow(correlation_match) > 0L) {
      cli::cli_abort(c(
        "Wald intervals for Julia Bernoulli random-effect correlations are not available.",
        i = "The correlation coordinate is excluded from the fixed-effect {.fn vcov} table; use {.code method = \"profile\"} or {.code method = \"bootstrap\"}."
      ))
    }
  }

  if (identical(method, "wald")) {
    return(drm_julia_wald_confint(object, parm = parm, level = level))
  }

  # drmTMB#2311: DRModels.jl cannot bootstrap the coupled mean-scale phylo
  # block. Its refits drop `phylo_coupled`, so every replicate fails, and it
  # cannot build a marginal simulator, so it would reuse the fitted random
  # effects. Refuse before Julia starts.
  if (
    identical(method, "bootstrap") &&
      isTRUE(object$bridge_payload$options$phylo_coupled)
  ) {
    cli::cli_abort(c(
      "{.code method = \"bootstrap\"} is not available for {.code engine = \"julia\"} fits with {.fn phylo} on both {.code mu} and {.code sigma}.",
      i = "DRModels.jl cannot yet simulate or refit this coupled model.",
      i = "For fixed effects, use {.code method = \"wald\"} or {.code method = \"profile\"}."
    ))
  }

  threads <- drm_julia_validate_threads(threads)
  seed <- drm_julia_validate_seed(seed)
  if (identical(method, "bootstrap")) {
    R <- validate_bootstrap_replicates(R)
  } else {
    R <- 1L
  }

  full_targets <- rbind(
    drm_julia_profile_targets(object),
    drm_julia_wald_targets(object),
    drm_julia_binomial_q2_correlation_targets(object)
  )
  # rbind()ing the SD inventory with the fixed-effect inventory means a
  # no-parm call now sees every row at once; profile_match_confint_targets()
  # returns them all unfiltered when parm is NULL, and
  # drm_julia_validate_inference_targets() correctly rejects that mixed set --
  # but its message is written for a WRONG target, not a MISSING one, so
  # catch the missing-parm case here with a message that says so plainly and
  # points at a real, fit-specific target.
  if (is.null(parm)) {
    cli::cli_abort(c(
      "Julia-engine {.code method = \"{method}\"} confidence intervals require an explicit {.arg parm} naming exactly one target.",
      i = drm_julia_inference_parm_hint(full_targets)
    ))
  }
  # #1156: accept the canonical native target name for a location-scale-scale
  # dpar, then answer accurately for a name `profile_targets()` lists but this
  # method cannot dispatch, before the generic matcher calls it unknown.
  parm <- drm_julia_canonicalise_parm(object, parm, full_targets)
  drm_julia_listed_not_dispatchable(object, parm, full_targets)
  targets <- profile_match_confint_targets(full_targets, parm, fixed_only = FALSE)
  drm_julia_validate_inference_targets(targets)

  # drmTMB#2311: the coupled fit reports one `recov` block and no `resd_*`
  # row, so DRModels.jl has no phylo SD to profile.
  if (
    isTRUE(object$bridge_payload$options$phylo_coupled) &&
      identical(targets$target_class[[1L]], "random-effect-sd")
  ) {
    native <- paste0(
      "sd:", targets$dpar[[1L]], ":", targets$dpar[[1L]], ":", targets$term[[1L]]
    )
    cli::cli_abort(c(
      "A {.fn phylo} SD interval is not available for {.code engine = \"julia\"} fits with {.fn phylo} on both {.code mu} and {.code sigma}.",
      i = "Refit with {.code engine = \"tmb\"} and use {.code method = \"profile\"} with {.code parm = \"{native}\"}."
    ))
  }

  # Ordinary fixed-effect target (#460): a different Julia entry point than the
  # phylogenetic SD row, so it is dispatched separately here rather than inside
  # drm_julia_call_inference() / drm_julia_inference_confint_row(), which stay
  # exactly as they were for the SD target (no change to already-verified
  # numerics).
  if (targets$target_class[[1L]] %in% c(
    "fixed-effect",
    "random-effect-correlation"
  )) {
    target <- targets[1L, , drop = FALSE]
    if (identical(method, "bootstrap")) {
      bootstrap_inform_small_r(R)
    }
    result <- drm_julia_call_fixef_inference(
      object = object,
      target = target,
      method = method,
      level = level,
      R = R,
      seed = seed,
      threads = threads
    )
    drm_julia_threads_hint(threads, result[["julia_threads"]])
    drm_julia_serial_hint(threads, result[["julia_threads"]])
    return(drm_julia_fixef_inference_confint_row(
      target = target,
      result = result,
      level = level,
      method = method,
      link_offset = if (
        identical(target$target_class[[1L]], "fixed-effect") &&
          identical(target$term[[1L]], "(Intercept)")
      ) {
        drm_julia_sd_regression_offset(object, target$dpar[[1L]])
      } else {
        0
      }
    ))
  }

  result <- drm_julia_call_inference(
    object = object,
    target = targets[1L, , drop = FALSE],
    method = method,
    level = level,
    R = R,
    seed = seed,
    threads = threads
  )
  # Multi-row (bivariate) path: DRM.jl returns result[["multi"]] == TRUE with
  # equal-length vectors for param/estimate/lower/upper/etc. Map each Julia
  # param name ("sd_mu1", ...) to the matching target row by dpar, then build
  # one confint row per axis and rbind them.
  if (isTRUE(as.logical(result[["multi"]]))) {
    return(drm_julia_inference_confint_multi(
      targets = targets,
      result = result,
      level = level,
      method = method
    ))
  }
  # Univariate path: single target row, scalar lower/upper.
  drm_julia_threads_hint(threads, result[["julia_threads"]])
  drm_julia_serial_hint(threads, result[["julia_threads"]])
  drm_julia_inference_confint_row(
    target = targets[1L, , drop = FALSE],
    result = result,
    level = level,
    method = method
  )
}

# Wald confidence intervals for a Julia-engine fit. The DRM.jl bridge already
# marshals the working-scale coefficient vector (`object$bridge$coefficients`)
# and full covariance (`object$bridge$vcov`), with the fixed-effect block also
# exposed in `object$coef_vector` and `object$vcov`. This builds the same
# confint table the native Wald path returns: link-scale fixed effects,
# response-scale distributional-scale aliases, and ordinary random-effect SD
# (and correlated random-slope SD/correlation) rows constructed on the same
# log-SD / guarded-atanh working scale and back-transformed identically to
# native `drm_wald_confint()`.
drm_julia_wald_confint <- function(object, parm = NULL, level = 0.95) {
  validate_profile_level(level)
  re_info <- drm_julia_wald_re_targets_with_var(object)
  targets <- rbind(
    drm_julia_wald_targets(object),
    drm_julia_wald_scale_targets(object),
    re_info$targets
  )
  # #1156: same canonical-name acceptance as the profile/bootstrap path.
  parm <- drm_julia_canonicalise_parm(object, parm, targets)
  targets <- profile_match_confint_targets(targets, parm, fixed_only = FALSE)
  if (nrow(targets) == 0L) {
    return(empty_confint_table(method = "wald"))
  }
  warn_skew_normal_slant_wald(object, targets)

  V <- object$vcov
  z <- stats::qnorm((1 + level) / 2)
  variances <- rep(NA_real_, nrow(targets))
  if (is.matrix(V) && length(V) > 0L) {
    pos <- match(targets$tmb_parameter, rownames(V))
    in_cov <- !is.na(pos)
    variances[in_cov] <- V[cbind(pos[in_cov], pos[in_cov])]
  }
  if (length(re_info$variances) > 0L) {
    re_pos <- match(targets$parm, names(re_info$variances))
    in_re <- !is.na(re_pos)
    variances[in_re] <- unname(re_info$variances[re_pos[in_re]])
  }
  se <- profile_wald_standard_errors(variances)
  interval_ready <- is.finite(targets$link_estimate) & is.finite(se)
  lower <- rep(NA_real_, nrow(targets))
  upper <- rep(NA_real_, nrow(targets))
  if (any(interval_ready)) {
    # profile_transform_interval() is the identity for linear_predictor rows,
    # exp() for distributional-scale and random-effect-sd rows, and
    # guard * tanh() for random-effect-correlation rows (matching native
    # drm_wald_confint()).
    link_lower <- targets$link_estimate[interval_ready] - z * se[interval_ready]
    link_upper <- targets$link_estimate[interval_ready] + z * se[interval_ready]
    transformed <- mapply(
      function(lo, hi, row) {
        profile_transform_interval(c(lo, hi), targets[row, , drop = FALSE])
      },
      link_lower,
      link_upper,
      which(interval_ready),
      SIMPLIFY = FALSE
    )
    lower[interval_ready] <- vapply(transformed, `[[`, numeric(1L), 1L)
    upper[interval_ready] <- vapply(transformed, `[[`, numeric(1L), 2L)
  }

  out <- data.frame(
    parm = targets$parm,
    level = level,
    lower = lower,
    upper = upper,
    scale = targets$scale,
    transformation = targets$transformation,
    tmb_parameter = targets$tmb_parameter,
    index = targets$index,
    method = "wald",
    profile.engine = NA_character_,
    conf.status = ifelse(interval_ready, "wald", "wald_unavailable"),
    profile.boundary = NA,
    profile.message = NA_character_,
    stringsAsFactors = FALSE
  )

  # Mirror native drm_wald_confint() boundary flagging for random-effect SD
  # and correlation rows (residual/distributional scale is regular and never
  # flagged).
  is_ordinary_sd <- !is.na(targets$target_class) &
    targets$target_class == "random-effect-sd" &
    !is.na(targets$target_type) &
    targets$target_type == "direct" &
    !is.na(targets$term) &
    grepl("^\\(1 \\| [^|()]+\\)$", targets$term)
  at_boundary <- interval_ready &
    (wald_boundary_targets(
      targets,
      sd_boundary = 1e-4,
      rho_boundary = 0.98
    ) |
      (is_ordinary_sd & is.finite(se) & se > wald_near_boundary_log_se))
  if (any(at_boundary)) {
    out$conf.status[at_boundary] <- "wald_at_boundary"
    n_boundary <- sum(at_boundary)
    cli::cli_warn(
      c(
        "{cli::qty(n_boundary)}Wald interval{?s} for {.val {targets$parm[at_boundary]}} {?is/are} at or near a variance-component or correlation boundary.",
        "i" = "{cli::qty(n_boundary)}Wald coverage is unreliable on the boundary; use {.code confint(method = \"profile\")} for {?this/these} target{?s}."
      ),
      class = "drmTMB_wald_boundary_warning"
    )
  }

  nonfinite_wald <- interval_ready &
    out$conf.status == "wald" &
    (!is.finite(out$lower) | !is.finite(out$upper))
  if (any(nonfinite_wald)) {
    out$conf.status[nonfinite_wald] <- "wald_nonfinite"
    fit_status <- convergence_status(object)
    bad_parms <- out$parm[nonfinite_wald]
    if (length(bad_parms) == 1L) {
      cli::cli_warn(
        c(
          "Wald interval for {.val {bad_parms[[1L]]}} has a non-finite limit on a fit with {.fn convergence_status} {.val {fit_status}}.",
          "!" = "This is not a reliable Wald interval; read {.field conf.status} on the returned table.",
          "i" = "Inspect {.fn check_drm} and consider {.code method = \"profile\"} when the target is supported."
        ),
        class = "drmTMB_wald_nonfinite_warning"
      )
    } else {
      cli::cli_warn(
        c(
          "Wald intervals for {.val {bad_parms}} have non-finite limits on a fit with {.fn convergence_status} {.val {fit_status}}.",
          "!" = "These are not reliable Wald intervals; read {.field conf.status} on the returned table.",
          "i" = "Inspect {.fn check_drm} and consider {.code method = \"profile\"} when the targets are supported."
        ),
        class = "drmTMB_wald_nonfinite_warning"
      )
    }
  }

  row.names(out) <- NULL
  out
}

# Fixed-effect Wald targets for a Julia-engine fit. One row per fixed-effect
# coefficient, keyed by the bridge covariance name (`"<dpar>_<term>"`) so the
# variance can be read straight off `object$vcov`. `scale` / `transformation`
# match the native fixed-effect rows (link scale, identity transform).
#
# These rows also double as the profile / bootstrap inference targets (#460):
# `profile_ready` is TRUE whenever the fit carries a bridge payload (formula +
# data to refit from) -- the same precondition the phylogenetic SD target
# uses.
#
# The bivariate rule is a SPLIT, not a blanket refusal (A8b). A bivariate fit
# that carries a covariance provider -- a phylo tree, or a K / A / coords
# matrix -- is the STRUCTURED (q = 4 / q = 2) route, whose inference target is
# the four among-axis SDs, not individual fixed-effect coefficients; its
# fixed-effect rows stay not-ready. A bivariate fit with NO provider is the
# RESIDUAL-ONLY route (`bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1,
# sigma2 = ~ 1, rho12 = ~ 1)`); DRM.jl builds it with `_fit_bivariate_residual`,
# which attaches a plain re-optimisable objective and leaves `fit.ranef`
# unset, so `profile_result` reaches its generic ForwardDiff path and
# `bootstrap_result` is a plain refit-and-recoef problem -- exactly the
# univariate contract. Its fixed-effect rows (including `rho12`) are therefore
# ready on the same precondition every univariate route uses.
#
# The provider test is read off the payload rather than off `bridge_payload$tree`
# alone: the relmat / animal / spatial bivariate routes carry their covariance in
# `payload$matrix` (under `payload$kwarg`), not in `payload$tree`, so a tree-only
# test would wrongly admit them.
drm_julia_wald_targets <- function(object) {
  blocks <- object$coefficients
  if (is.null(blocks) || length(blocks) == 0L) {
    return(empty_profile_targets())
  }
  payload <- object$bridge_payload
  is_biv <- identical(object$model$model_type, "biv_gaussian")
  has_covariance_provider <- !is.null(payload) &&
    (!is.null(payload$tree) ||
      !is.null(payload$matrix) ||
      !is.null(payload$kwarg))
  is_biv_structured <- is_biv && has_covariance_provider
  fixef_profile_ready <- !is.null(payload) && !is_biv_structured
  fixef_profile_note <- if (fixef_profile_ready) {
    "ready"
  } else if (is_biv_structured) {
    "missing_tmb_parameter"
  } else {
    "julia_bridge_payload_required"
  }
  rows <- list()
  sd_aliases <- drm_julia_lss_dpar_aliases(object)
  for (dpar in names(blocks)) {
    beta <- blocks[[dpar]]
    if (length(beta) == 0L) {
      next
    }
    terms <- names(beta)
    public_dpar <- dpar
    if (grepl("^sdtarget_[[:xdigit:]]+$", dpar)) {
      alias_index <- match(dpar, unname(sd_aliases))
      if (!is.na(alias_index)) public_dpar <- names(sd_aliases)[[alias_index]]
    }
    for (i in seq_along(beta)) {
      rows[[length(rows) + 1L]] <- new_profile_target_row(
        # Keep private block identity in `dpar`/`tmb_parameter` for dispatch,
        # while exposing the parsed target selector in the public parm name.
        parm = paste0("fixef:", public_dpar, ":", terms[[i]]),
        target_class = "fixed-effect",
        dpar = dpar,
        term = terms[[i]],
        tmb_parameter = paste0(dpar, "_", terms[[i]]),
        index = i,
        estimate = unname(beta[[i]]),
        link_estimate = unname(beta[[i]]),
        scale = "link",
        transformation = "linear_predictor",
        target_type = "direct",
        profile_ready = fixef_profile_ready,
        profile_note = fixef_profile_note
      )
    }
  }
  if (length(rows) == 0L) {
    return(empty_profile_targets())
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  validate_profile_targets(out)
}

# Response-scale distributional-scale alias rows for the Wald table (#460
# item 3). Native drmTMB's confint() reports an extra `parm = "sigma"` /
# `"sigma1"` / `"sigma2"` response-scale row for any log-link dpar that has a
# single `(Intercept)` coefficient -- alongside the link-scale
# `fixef:sigma:(Intercept)` row -- the same underlying coefficient/covariance
# entry, reported on two scales (mirrors the `scale_dpars` block in
# `drm_profile_targets()`, R/profile.R). The Julia bridge's fixed-effect
# targets never included this alias, so the two engines' confint() tables
# differed in row count even for the shared Wald default on a Gaussian
# mean-only fit. Wald-only: not wired into the profile / bootstrap inventory,
# since it is a display alias of the fixef row rather than a distinct DRM.jl
# inference target.
drm_julia_wald_scale_targets <- function(object) {
  blocks <- object$coefficients
  scale_dpars <- intersect(names(blocks), c("sigma", "sigma1", "sigma2"))
  rows <- list()
  for (dpar in scale_dpars) {
    beta <- blocks[[dpar]]
    if (
      length(beta) == 1L &&
        identical(names(beta), "(Intercept)") &&
        identical(drm_dpar_link(object, dpar), "log")
    ) {
      rows[[length(rows) + 1L]] <- new_profile_target_row(
        parm = dpar,
        target_class = "distributional-scale",
        dpar = dpar,
        term = "(constant)",
        tmb_parameter = paste0(dpar, "_(Intercept)"),
        index = 1L,
        estimate = exp(unname(beta[[1L]])),
        link_estimate = unname(beta[[1L]]),
        scale = "response",
        transformation = "exp",
        target_type = "direct",
        profile_ready = FALSE,
        profile_note = "missing_tmb_parameter"
      )
    }
  }
  if (length(rows) == 0L) {
    return(empty_profile_targets())
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  validate_profile_targets(out)
}

# Reconstruct the full working-scale coefficient vector and covariance matrix
# from `object$bridge` (including `resd_*` and `recov_*` coordinates dropped
# from the public fixed-effect `object$vcov`).
drm_julia_full_bridge_params <- function(object) {
  bridge <- object$bridge
  if (!is.list(bridge) || is.null(bridge[["coef_names"]])) {
    return(NULL)
  }
  coef_names <- as.character(bridge[["coef_names"]])
  if (!is.null(object$bridge_public_coef_labels)) {
    coef_names <- object$bridge_public_coef_labels$public
  }
  if (length(coef_names) == 0L || anyNA(coef_names)) {
    return(NULL)
  }
  coef_vals <- as.numeric(unlist(bridge[["coefficients"]], use.names = FALSE))
  if (length(coef_vals) != length(coef_names)) {
    return(NULL)
  }
  coefficients <- stats::setNames(coef_vals, coef_names)
  V_full <- NULL
  if (!is.null(bridge[["vcov"]])) {
    V_full <- tryCatch(
      drm_julia_vcov(bridge[["vcov"]], coef_names),
      error = function(e) NULL
    )
    if (
      !is.matrix(V_full) ||
        nrow(V_full) != length(coef_names) ||
        ncol(V_full) != length(coef_names)
    ) {
      V_full <- NULL
    }
  }
  list(coefficients = coefficients, vcov = V_full)
}

# Ordinary random-effect SD (and correlated random-slope SD/correlation) Wald
# targets for a Julia-engine fit, together with their working-scale variances
# computed from the full bridge covariance matrix.
#
# Matches native `drm_profile_targets()` / `drm_wald_confint()` names, scales,
# and transformations:
# - ordinary `(1 | g)` / `(0 + x | g)` on `mu` (and ordinary `(1 | g)` on
#   `sigma`): working parameter is `log(sd)` (`resd_*`), back-transformed with
#   `exp()`;
# - ordinary Gaussian correlated `(1 + x | g)` on `mu`: DRM.jl parameterizes
#   the 2x2 block as log-Cholesky `recov_<g>:L11`, `recov_<g>:L22`,
#   `recov_<g>:L21` with `L = [[exp(L11), 0], [L21, exp(L22)]]`, so
#   `log(sd_intercept) = L11`, `log(sd_slope) = 0.5 * log(L21^2 + exp(2*L22))`,
#   and `rho = L21 / sqrt(L21^2 + exp(2*L22))`. The delta method maps the
#   `(L22, L21)` covariance block onto native's `(log_sd_mu[2], eta_cor_mu)`
#   working scale (`exp()` and `DRM_RE_CORR_GUARD * tanh()`), agreeing with
#   native `confint.drmTMB(method = "wald")` at the optimum.
#
# Structured terms (`phylo`, `relmat`, `animal`, `spatial`) and Bernoulli
# `recov_<g>:atanh_rho` blocks are deliberately left out here so their existing
# Wald contracts and tests stay untouched.
drm_julia_wald_re_targets_with_var <- function(object) {
  empty <- list(targets = empty_profile_targets(), variances = numeric())
  entries <- object$formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(empty)
  }
  full <- drm_julia_full_bridge_params(object)
  if (is.null(full)) {
    return(empty)
  }
  coefs <- full$coefficients
  V_full <- full$vcov
  rows <- list()
  vars <- numeric()

  add_target <- function(row, var_link) {
    rows[[length(rows) + 1L]] <<- row
    vars[[length(vars) + 1L]] <<- as.numeric(var_link)
  }

  diag_var <- function(key) {
    if (is.null(V_full) || !(key %in% rownames(V_full))) {
      return(NA_real_)
    }
    as.numeric(V_full[key, key])
  }

  mu_sd_index <- 0L
  for (entry in entries) {
    if (!identical(entry$dpar, "mu") || length(entry$structured) > 0L) {
      next
    }
    re_terms <- extract_random_mu_terms(entry$rhs, "mu")$terms
    if (length(re_terms) == 0L) {
      next
    }

    if (
      length(re_terms) == 1L &&
        identical(re_terms[[1L]]$type, "correlated_slope") &&
        is.null(re_terms[[1L]]$covariance_label) &&
        length(re_terms[[1L]]$variables) == 1L &&
        identical(
          re_terms[[1L]]$coef_names,
          c("(Intercept)", re_terms[[1L]]$variables[[1L]])
        )
    ) {
      term <- re_terms[[1L]]
      k11 <- paste0("recov_", term$group, ":L11")
      k22 <- paste0("recov_", term$group, ":L22")
      k21 <- paste0("recov_", term$group, ":L21")
      if (all(c(k11, k22, k21) %in% names(coefs))) {
        L11 <- unname(coefs[[k11]])
        L22 <- unname(coefs[[k22]])
        L21 <- unname(coefs[[k21]])
        e2v <- exp(2 * L22)
        s2 <- L21^2 + e2v
        s <- sqrt(s2)

        V22 <- if (!is.null(V_full) && all(c(k22, k21) %in% rownames(V_full))) {
          V_full[c(k22, k21), c(k22, k21), drop = FALSE]
        } else {
          NULL
        }
        v22_finite <- is.matrix(V22) && all(is.finite(V22))

        # 1. Intercept SD: log(sd_intercept) = L11
        int_term <- paste0(term$label, ":(Intercept)")
        add_target(
          new_profile_target_row(
            parm = paste0("sd:mu:", int_term),
            target_class = "random-effect-sd",
            dpar = "mu",
            term = int_term,
            tmb_parameter = k11,
            index = 1L,
            estimate = exp(L11),
            link_estimate = L11,
            scale = "response",
            transformation = "exp",
            target_type = "direct",
            profile_ready = FALSE,
            profile_note = "missing_tmb_parameter"
          ),
          diag_var(k11)
        )

        # 2. Slope SD: log(sd_slope) = 0.5 * log(L21^2 + exp(2 * L22))
        slp_term <- paste0(term$label, ":", term$variables[[1L]])
        slp_link <- if (is.finite(s2) && s2 > 0) 0.5 * log(s2) else NA_real_
        slp_var <- if (v22_finite && is.finite(s2) && s2 > 0) {
          grad_sd <- c(e2v / s2, L21 / s2)
          as.numeric(t(grad_sd) %*% V22 %*% grad_sd)
        } else {
          NA_real_
        }
        add_target(
          new_profile_target_row(
            parm = paste0("sd:mu:", slp_term),
            target_class = "random-effect-sd",
            dpar = "mu",
            term = slp_term,
            tmb_parameter = paste0("recov_", term$group),
            index = 2L,
            estimate = if (is.finite(s)) s else NA_real_,
            link_estimate = slp_link,
            scale = "response",
            transformation = "exp",
            target_type = "direct",
            profile_ready = FALSE,
            profile_note = "missing_tmb_parameter"
          ),
          slp_var
        )

        # 3. Correlation: rho = L21 / sqrt(L21^2 + exp(2 * L22)), working scale
        #    eta = atanh(rho / DRM_RE_CORR_GUARD) matching native eta_cor_mu.
        cor_label <- format_random_mu_cor_label(
          term$coef_names,
          term$group,
          term$covariance_label
        )
        rho <- if (is.finite(s) && s > 0) L21 / s else NA_real_
        guard <- DRM_RE_CORR_GUARD
        cor_link <- if (is.finite(rho)) {
          guarded_correlation_link(rho, guard = guard)
        } else {
          NA_real_
        }
        # Cancellation-free form of d(atanh(rho / guard)) / d(L22, L21):
        # guard^2 - rho^2 = ((guard - 1) * (guard + 1) * s^2 + e2v) / s^2.
        denom <- if (is.finite(s2) && s2 > 0) {
          s2 * (guard - 1) * (guard + 1) + e2v
        } else {
          NA_real_
        }
        cor_var <- if (
          v22_finite &&
            is.finite(rho) &&
            is.finite(s) &&
            s > 0 &&
            is.finite(denom) &&
            denom > 0
        ) {
          factor <- (guard * e2v) / (s * denom)
          grad_eta <- c(-L21 * factor, factor)
          as.numeric(t(grad_eta) %*% V22 %*% grad_eta)
        } else {
          NA_real_
        }
        add_target(
          new_profile_target_row(
            parm = paste0("cor:mu:", cor_label),
            target_class = "random-effect-correlation",
            dpar = "mu",
            term = cor_label,
            tmb_parameter = paste0("recov_", term$group),
            index = 1L,
            estimate = rho,
            link_estimate = cor_link,
            scale = "response",
            transformation = "tanh",
            target_type = "direct",
            profile_ready = FALSE,
            profile_note = "missing_tmb_parameter"
          ),
          cor_var
        )
      }
      next
    }

    groups <- vapply(re_terms, `[[`, character(1L), "group")
    for (term in re_terms) {
      if (
        !(term$type %in% c("intercept", "slope")) ||
          !is.null(term$covariance_label)
      ) {
        next
      }
      key <- if (identical(term$type, "intercept")) {
        paste0("resd_", term$group)
      } else {
        cand <- paste0("resd_", term$group, ":", term$variable)
        if (cand %in% names(coefs)) {
          cand
        } else if (sum(groups == term$group) == 1L) {
          paste0("resd_", term$group)
        } else {
          NA_character_
        }
      }
      if (is.na(key) || !(key %in% names(coefs))) {
        next
      }
      mu_sd_index <- mu_sd_index + 1L
      link_est <- unname(coefs[[key]])
      add_target(
        new_profile_target_row(
          parm = paste0("sd:mu:", term$label),
          target_class = "random-effect-sd",
          dpar = "mu",
          term = term$label,
          tmb_parameter = key,
          index = mu_sd_index,
          estimate = exp(link_est),
          link_estimate = link_est,
          scale = "response",
          transformation = "exp",
          target_type = "direct",
          profile_ready = FALSE,
          profile_note = "missing_tmb_parameter"
        ),
        diag_var(key)
      )
    }
  }

  ordinary_nonmu <- drm_julia_ordinary_nonmu_resd_map(object$formula)
  if (length(ordinary_nonmu) > 0L) {
    nonmu_idx <- 0L
    for (suffix in names(ordinary_nonmu)) {
      key <- paste0("resd_", suffix)
      if (!(key %in% names(coefs))) {
        next
      }
      hit <- ordinary_nonmu[[suffix]]
      nonmu_idx <- nonmu_idx + 1L
      link_est <- unname(coefs[[key]])
      add_target(
        new_profile_target_row(
          parm = paste0("sd:", hit$dpar, ":", hit$label),
          target_class = "random-effect-sd",
          dpar = hit$dpar,
          term = hit$label,
          tmb_parameter = key,
          index = nonmu_idx,
          estimate = exp(link_est),
          link_estimate = link_est,
          scale = "response",
          transformation = "exp",
          target_type = "direct",
          profile_ready = FALSE,
          profile_note = "missing_tmb_parameter"
        ),
        diag_var(key)
      )
    }
  }

  if (length(rows) == 0L) {
    return(empty)
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out <- validate_profile_targets(out)
  list(targets = out, variances = stats::setNames(vars, out$parm))
}

drm_julia_wald_re_targets <- function(object) {
  drm_julia_wald_re_targets_with_var(object)$targets
}

# Cross-engine target names for a location-scale-scale (LSS) dpar (#1156).
#
# An `sd(group, level = ...)` / `sd_phylo(group)` submodel is ONE dpar
# carrying TWO spellings. The native engine names the coefficient block after
# the formula dpar itself -- `sd_phylo(species)` -- so its targets read
# `fixef:sd_phylo(species):z`. DRM.jl returns that block under the key the
# bridge payload sends it as, which is everything before the first `(`, so
# the bridge's targets read `fixef:sd_phylo:z`.
#
# MEASURED 2026-09-05 at DRM.jl pin 430ef64cc, one Gaussian fit of
# `bf(y ~ x + phylo(1 | species, tree), sigma ~ 1, sd(species, level =
# "phylogenetic") ~ z)` on 32 tips, fitted on both engines:
#
#   confint(julia, "fixef:sd_phylo:z",         "wald") -> [0.1548585, 0.5961239]
#   confint(tmb,   "fixef:sd_phylo(species):z","wald") -> [0.1548584, 0.5961240]
#   confint(julia, "fixef:sd_phylo(species):z")        -> Unknown ... target
#   confint(tmb,   "fixef:sd_phylo:z")                 -> Unknown ... target
#
# Same estimand, same interval to six significant figures, and each engine
# refused the other's name -- so a script could not be moved between engines
# by changing `engine =` alone.
#
# The NATIVE form is CANONICAL (docs/design/258-coefficient-naming-contract.md
# section 9): it carries the grouping factor that the bridge's block key drops.
# The bridge keeps REPORTING its own short form -- that is the name in
# `coef(fit)`, `vcov(fit)` and `profile_targets(fit)`, and renaming those is a
# far wider change than a target-name alias -- but it now ACCEPTS the
# canonical form wherever a target name is taken, and resolves it to the row
# it reports. This returns the map from public SD-target label to bridge block
# key, derived from the fit's own formula rather than guessed.
drm_julia_lss_dpar_aliases <- function(object) {
  entries <- object$formula$entries
  if (!is.list(entries) || length(entries) == 0L) {
    return(character(0))
  }
  canonical <- character()
  keys <- character()
  ordinary_unselected <- 0L
  for (entry in entries) {
    if (is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) next
    target <- parse_sd_lhs(entry$lhs)
    if (identical(target$fun, "sd") && is.na(target$level)) {
      key <- drm_julia_sd_fit_block(object, target)
      if (identical(key, "sd") && is.na(target$target_coef)) {
        ordinary_unselected <- ordinary_unselected + 1L
      }
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    } else if (identical(target$fun, "sd_animal") &&
               identical(target$level, "animal")) {
      key <- drm_julia_sd_fit_block(object, target)
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    } else if (identical(target$fun, "sd_relmat") &&
               identical(target$level, "relmat")) {
      key <- drm_julia_sd_fit_block(object, target)
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    } else if (identical(target$fun, "sd_spatial") &&
               identical(target$level, "spatial")) {
      key <- drm_julia_sd_fit_block(object, target)
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    } else if (identical(target$fun, "sd_phylo") &&
               identical(target$level, "phylogenetic_interaction")) {
      key <- drm_julia_sd_fit_block(object, target)
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    } else if (grepl("^sd_phylo\\([^()]+\\)$", target$dpar)) {
      key <- "sd_phylo"
      if (key %in% names(object$coefficients)) {
        canonical <- c(canonical, drm_julia_sd_public_dpar(target))
        keys <- c(keys, key)
      }
    }
  }
  if (length(canonical) == 0L) return(character(0))
  keep <- !duplicated(canonical)
  # Multiple bare sd(group) formulas still share the legacy `sd` block and are
  # ambiguous. Explicit coef() targets receive distinct stable parameter keys.
  keep <- keep & !(keys == "sd" & ordinary_unselected > 1L)
  if (!any(keep)) return(character(0))
  stats::setNames(keys[keep], canonical[keep])
}

# Rewrite any canonical native-engine LSS target name in `parm` to the
# bridge's own spelling -- but ONLY where the rewrite lands on a real target
# of this fit. A name that is a target under neither spelling is left
# untouched, so the "Unknown confidence-interval target" message still quotes
# what the user actually typed rather than a rewritten variant of it.
drm_julia_canonicalise_parm <- function(object, parm, targets) {
  if (!is.character(parm) || length(parm) == 0L) {
    return(parm)
  }
  aliases <- drm_julia_lss_dpar_aliases(object)
  if (length(aliases) == 0L || is.null(targets) || nrow(targets) == 0L) {
    return(parm)
  }
  known <- targets$parm
  for (i in seq_along(aliases)) {
    from <- paste0("fixef:", names(aliases)[[i]], ":")
    to <- paste0("fixef:", aliases[[i]], ":")
    suffix_for <- function(value, prefix) {
      if (is.na(value) || !startsWith(value, prefix)) return(NA_character_)
      substring(value, nchar(prefix) + 1L)
    }
    # Older bare `sd(group)` fits expose the short `sd` block; keep accepting
    # their canonical formula target. Explicit selectors expose the canonical
    # formula target publicly and retain the stable hash only in the internal
    # `dpar` field used for dispatch. Also accept the hash spelling emitted by
    # early development builds when it does not collide with a public target.
    hit_from <- which(!is.na(parm) & startsWith(parm, from))
    for (j in hit_from) {
      suffix <- suffix_for(parm[[j]], from)
      rewritten <- paste0(to, suffix)
      if (rewritten %in% known && !(parm[[j]] %in% known)) parm[[j]] <- rewritten
    }
    hit_to <- which(!is.na(parm) & startsWith(parm, to))
    for (j in hit_to) {
      suffix <- suffix_for(parm[[j]], to)
      rewritten <- paste0(from, suffix)
      if (rewritten %in% known && !(parm[[j]] %in% known)) parm[[j]] <- rewritten
    }
  }
  parm
}

# `profile_targets()` reports the UNION of the Wald and profile/bootstrap
# inventories (`drm_julia_profile_target_union()`, R/profile.R), but
# `method = "profile"` / `"bootstrap"` can only dispatch the subset DRM.jl has
# an inference entry point for. The response-scale `sigma` alias is listed
# there -- with `profile_ready = FALSE` and note `missing_tmb_parameter` --
# yet is absent from the dispatch table, so `profile_match_confint_targets()`
# reported it as an UNKNOWN target.
#
# MEASURED 2026-09-05 at DRM.jl pin 430ef64cc on the fit described above:
# `profile_targets(fit)$parm` lists "sigma", and
# `confint(fit, parm = "sigma", method = "profile")` answered
#   Unknown confidence-interval target: "sigma".
# -- the documented discovery route naming a target the inference route then
# calls unknown. That is #1156's mismatch in the opposite direction. Catch it
# before the generic matcher and say what is actually true.
drm_julia_listed_not_dispatchable <- function(object, parm, dispatchable) {
  if (!is.character(parm) || length(parm) == 0L) {
    return(invisible(NULL))
  }
  matchable <- c(
    dispatchable$parm,
    paste0(dispatchable$dpar, ":", dispatchable$term)
  )
  unmatched <- setdiff(parm, matchable)
  if (length(unmatched) == 0L) {
    return(invisible(NULL))
  }
  inventory <- tryCatch(
    drm_julia_profile_target_union(object),
    error = function(cnd) NULL
  )
  if (is.null(inventory) || nrow(inventory) == 0L) {
    return(invisible(NULL))
  }
  listed <- intersect(unmatched, inventory$parm)
  if (length(listed) == 0L) {
    return(invisible(NULL))
  }
  bad <- listed[[1L]]
  row <- inventory[match(bad, inventory$parm), , drop = FALSE]
  note <- row$profile_note[[1L]]
  ready <- dispatchable$parm[dispatchable$profile_ready]
  hint <- if (length(ready) > 0L) {
    paste0(
      "Profile and bootstrap targets on this fit: ",
      paste0("\"", ready, "\"", collapse = ", "),
      "."
    )
  } else {
    "No target on this fit is profile or bootstrap-ready."
  }
  listed_tmb_parameter <- row$tmb_parameter[[1L]]
  alias_of <- if (is.na(listed_tmb_parameter)) {
    character(0)
  } else {
    dispatchable$parm[which(
      dispatchable$target_class == "fixed-effect" &
        !is.na(dispatchable$tmb_parameter) &
        dispatchable$tmb_parameter == listed_tmb_parameter
    )]
  }
  alias_of <- alias_of[!is.na(alias_of)]
  msg <- c(
    "Julia-engine target {.val {bad}} is listed by {.fn profile_targets} but is not a profile or bootstrap target.",
    i = "Inventory note: {.val {note}}."
  )
  if (length(alias_of) > 0L) {
    alias_name <- alias_of[[1L]]
    msg <- c(
      msg,
      i = "It is a Wald-only display alias of {.val {alias_name}}; use that name for a profile or bootstrap interval, or {.code method = \"wald\"} for this one."
    )
  } else {
    msg <- c(msg, i = "Use {.code method = \"wald\"} for this target.")
  }
  msg <- c(msg, i = "{hint}")
  cli::cli_abort(msg)
}

drm_julia_validate_threads <- function(threads) {
  if (
    !is.logical(threads) ||
      length(threads) != 1L ||
      is.na(threads)
  ) {
    cli::cli_abort(
      "{.arg threads} must be a single {.code TRUE} or {.code FALSE}."
    )
  }
  isTRUE(threads)
}

drm_julia_validate_seed <- function(seed) {
  if (is.null(seed)) {
    return(NULL)
  }
  if (
    !is.numeric(seed) ||
      length(seed) != 1L ||
      is.na(seed) ||
      !is.finite(seed) ||
      seed != as.integer(seed)
  ) {
    cli::cli_abort("{.arg seed} must be {.code NULL} or one finite integer.")
  }
  as.integer(seed)
}

drm_julia_validate_inference_targets <- function(targets) {
  biv_dpars <- c("mu1", "mu2", "sigma1", "sigma2")

  # Bivariate case: exactly 4 rows, one per axis, all phylo RE-SDs.
  is_biv_targets <- nrow(targets) == 4L &&
    all(targets$target_class == "random-effect-sd") &&
    identical(sort(targets$dpar), sort(biv_dpars)) &&
    all(startsWith(targets$term, "phylo(")) &&
    all(startsWith(targets$tmb_parameter, "resd_"))
  if (is_biv_targets) {
    not_ready <- !targets$profile_ready
    if (any(not_ready)) {
      first_bad <- which(not_ready)[[1L]]
      cli::cli_abort(c(
        "Julia-engine bivariate target {.val {targets$parm[[first_bad]]}} is not ready for profile or bootstrap intervals.",
        i = "Inventory note: {.val {targets$profile_note[[first_bad]]}}."
      ))
    }
    return(invisible(NULL))
  }

  # Ordinary fixed-effect coefficient target (#460): one row, any dpar/term
  # (not the bivariate q = 4 route, which is out of scope for this target).
  is_fixef_target <- nrow(targets) == 1L &&
    identical(targets$target_class[[1L]], "fixed-effect")
  if (is_fixef_target) {
    if (!isTRUE(targets$profile_ready[[1L]])) {
      cli::cli_abort(c(
        "Julia-engine target {.val {targets$parm[[1L]]}} is not ready for profile or bootstrap intervals.",
        i = "Inventory note: {.val {targets$profile_note[[1L]]}}."
      ))
    }
    return(invisible(NULL))
  }

  is_binomial_q2_correlation <- nrow(targets) == 1L &&
    identical(targets$target_class[[1L]], "random-effect-correlation") &&
    identical(targets$dpar[[1L]], "recov") &&
    grepl(":atanh_rho$", targets$term[[1L]])
  if (is_binomial_q2_correlation) {
    if (!isTRUE(targets$profile_ready[[1L]])) {
      cli::cli_abort(c(
        "Julia-engine target {.val {targets$parm[[1L]]}} is not ready for profile or bootstrap intervals.",
        i = "Inventory note: {.val {targets$profile_note[[1L]]}}."
      ))
    }
    return(invisible(NULL))
  }

  # Univariate SD case: exactly one phylogenetic mean or scale axis.
  if (
    nrow(targets) != 1L ||
      !identical(targets$target_class[[1L]], "random-effect-sd") ||
      !targets$dpar[[1L]] %in% c("mu", "sigma") ||
      !startsWith(targets$term[[1L]], "phylo(") ||
      !targets$tmb_parameter[[1L]] %in% c("resd", "resd_mu", "resd_sigma")
  ) {
    cli::cli_abort(c(
      "Julia-engine profile and bootstrap intervals currently support one fixed-effect coefficient ({.code fixef:<dpar>:<coef>}), one Gaussian phylogenetic SD target (univariate), or all four axes (bivariate biv_gaussian).",
      i = "Use {.code parm = \"fixef:mu:x\"} for an ordinary fixed-effect coefficient, {.code parm = \"sd:mu:phylo(1 | species)\"} or {.code parm = \"sd:sigma:phylo(1 | species)\"} for an admitted univariate SD bridge slice, or one of {.code sd:mu1:*}, {.code sd:mu2:*}, {.code sd:sigma1:*}, or {.code sd:sigma2:*} for a bivariate q = 4 bridge fit."
    ))
  }
  if (!isTRUE(targets$profile_ready[[1L]])) {
    cli::cli_abort(c(
      "Julia-engine target {.val {targets$parm[[1L]]}} is not ready for profile or bootstrap intervals.",
      i = "Inventory note: {.val {targets$profile_note[[1L]]}}."
    ))
  }
}

# Build a fit-specific "here is a target you can actually use" hint for the
# no-parm profile/bootstrap error (#460 defect A). `targets` is the FULL,
# unfiltered inventory (SD rows rbind()ed with fixed-effect rows).
drm_julia_inference_parm_hint <- function(targets) {
  ready <- targets[targets$profile_ready, , drop = FALSE]
  biv_dpars <- c("mu1", "mu2", "sigma1", "sigma2")
  is_biv_targets <- nrow(ready) == 4L &&
    all(ready$target_class == "random-effect-sd") &&
    identical(sort(ready$dpar), sort(biv_dpars))
  if (is_biv_targets) {
    ordered <- ready[match(biv_dpars, ready$dpar), , drop = FALSE]
    quoted <- paste0("\"", ordered$parm, "\"", collapse = ", ")
    return(paste0(
      "This bivariate q = 4 fit needs all four axis names at once, e.g. ",
      "{.code parm = c(", quoted, ")}."
    ))
  }
  if (nrow(ready) == 0L) {
    return(
      "No target on this fit is currently profile/bootstrap-ready; see the fixed-effect and SD rows in the inventory for why."
    )
  }
  # Prefer an ordinary fixed effect as the example -- it is available on
  # every non-bivariate Julia fit with a stored bridge payload -- else fall
  # back to whichever SD target is ready.
  fixef_rows <- ready[ready$target_class == "fixed-effect", , drop = FALSE]
  example <- if (nrow(fixef_rows) > 0L) {
    fixef_rows$parm[[1L]]
  } else {
    ready$parm[[1L]]
  }
  paste0("Use {.code parm = \"", example, "\"}, for example.")
}

drm_julia_inference_confint_row <- function(target, result, level, method) {
  result <- as.list(result)
  scale <- target$estimate[[1L]] / exp(target$link_estimate[[1L]])
  interval <- exp(c(
    as.numeric(result[["lower"]]),
    as.numeric(result[["upper"]])
  )) *
    scale
  diagnostics <- profile_interval_diagnostics(
    interval,
    transformation = target$transformation[[1L]]
  )
  out <- data.frame(
    parm = target$parm,
    level = level,
    lower = interval[[1L]],
    upper = interval[[2L]],
    scale = target$scale,
    transformation = target$transformation,
    tmb_parameter = target$tmb_parameter,
    index = target$index,
    method = method,
    profile.engine = if (identical(method, "profile")) {
      "julia_profile_result"
    } else {
      NA_character_
    },
    conf.status = as.character(result[["status"]]),
    profile.boundary = diagnostics$boundary,
    profile.message = if (nzchar(as.character(result[["message"]]))) {
      as.character(result[["message"]])
    } else {
      diagnostics$message
    },
    julia.threaded = isTRUE(result[["threaded"]]),
    julia.workers = as.integer(result[["worker_threads"]]),
    julia.threads = as.integer(result[["julia_threads"]]),
    julia.blas_threads = as.integer(result[["blas_threads"]]),
    julia.elapsed = as.numeric(result[["elapsed"]]),
    stringsAsFactors = FALSE
  )
  if (identical(method, "bootstrap")) {
    out$bootstrap.n <- as.integer(result[["used"]])
    out$bootstrap.failed <- as.integer(result[["failed"]])
    out$bootstrap.parallel <- if (isTRUE(result[["threaded"]])) {
      "julia_threads"
    } else {
      "none"
    }
    out$bootstrap.workers <- as.integer(result[["worker_threads"]])
  }
  row.names(out) <- NULL
  out
}

# Confidence-interval row for an ordinary fixed-effect profile / bootstrap
# target (#460). Unlike the phylogenetic SD target, DRM.jl's fixed-effect
# profile_result() / bootstrap_result() rows are already on the coefficient's
# own linear-predictor (link) scale -- no exp() transform, no tree-height
# rescale -- so this mirrors drm_julia_inference_confint_row() but drops that
# SD-specific step.
drm_julia_fixef_inference_confint_row <- function(
  target,
  result,
  level,
  method,
  link_offset = 0
) {
  result <- as.list(result)
  interval <- c(as.numeric(result[["lower"]]), as.numeric(result[["upper"]]))
  if (identical(target$target_class[[1L]], "random-effect-correlation")) {
    interval <- profile_transform_values(interval, target)
  }
  interval <- interval + link_offset
  # Below the retained-refit floor, native confint() returns NA_real_
  # endpoints and a missing profile.boundary. DRM.jl's percentile can still
  # be finite, and the bridge snippet sends NaN; neither may be published.
  unavailable <- identical(method, "bootstrap") &&
    identical(as.character(result[["status"]]), "bootstrap_unavailable")
  diagnostics <- if (isTRUE(unavailable)) {
    interval <- c(NA_real_, NA_real_)
    list(boundary = NA, message = "")
  } else {
    profile_interval_diagnostics(
      interval,
      transformation = target$transformation[[1L]]
    )
  }
  out <- data.frame(
    parm = target$parm,
    level = level,
    lower = interval[[1L]],
    upper = interval[[2L]],
    scale = target$scale,
    transformation = target$transformation,
    tmb_parameter = target$tmb_parameter,
    index = target$index,
    method = method,
    profile.engine = if (identical(method, "profile")) {
      "julia_profile_result"
    } else {
      NA_character_
    },
    conf.status = as.character(result[["status"]]),
    profile.boundary = diagnostics$boundary,
    profile.message = if (nzchar(as.character(result[["message"]]))) {
      as.character(result[["message"]])
    } else {
      diagnostics$message
    },
    julia.threaded = isTRUE(result[["threaded"]]),
    julia.workers = as.integer(result[["worker_threads"]]),
    julia.threads = as.integer(result[["julia_threads"]]),
    julia.blas_threads = as.integer(result[["blas_threads"]]),
    julia.elapsed = as.numeric(result[["elapsed"]]),
    stringsAsFactors = FALSE
  )
  if (identical(method, "bootstrap")) {
    out$bootstrap.n <- as.integer(result[["used"]])
    out$bootstrap.failed <- as.integer(result[["failed"]])
    out$bootstrap.parallel <- if (isTRUE(result[["threaded"]])) {
      "julia_threads"
    } else {
      "none"
    }
    out$bootstrap.workers <- as.integer(result[["worker_threads"]])
  }
  row.names(out) <- NULL
  out
}

# Bivariate multi-row confint builder.
#
# DRM.jl returns a multi-row payload (result[["multi"]] == TRUE) with equal-length
# vectors: param ("sd_mu1", "sd_mu2", "sd_sigma1", "sd_sigma2"), lower, upper,
# estimate, std_error (NaN for profile), bounded (profile only), status,
# message, elapsed (scalar). We join by dpar: "sd_mu1" -> dpar "mu1", etc.
# `upper` may be Inf on a flat/collapsed axis  -  left as-is, never coerced to NA.
# `std_error` may be NaN for profile  -  ignored (only lower/upper matter).
drm_julia_inference_confint_multi <- function(targets, result, level, method) {
  result <- as.list(result)

  # Julia returns param names like "sd_mu1"; strip leading "sd_" to get dpar.
  julia_params <- as.character(unlist(result[["param"]], use.names = FALSE))
  julia_dpar <- sub("^sd_", "", julia_params)
  julia_lower <- as.numeric(unlist(result[["lower"]], use.names = FALSE))
  julia_upper <- as.numeric(unlist(result[["upper"]], use.names = FALSE))
  julia_estimate <- as.numeric(unlist(result[["estimate"]], use.names = FALSE))
  julia_status <- as.character(unlist(result[["status"]], use.names = FALSE))
  julia_message <- as.character(unlist(result[["message"]], use.names = FALSE))
  # bounded is profile-only; may be absent for bootstrap.
  julia_bounded <- if (!is.null(result[["bounded"]])) {
    as.logical(unlist(result[["bounded"]], use.names = FALSE))
  } else {
    rep(TRUE, length(julia_params))
  }

  # Scalar diagnostics (elapsed, thread counts) come from the top-level result.
  # NULL-safe scalars: the profile payload omits the bootstrap/threading fields, so
  # as.integer(NULL) would give a length-0 column and break data.frame() ("1, 0 rows").
  .int1 <- function(v) {
    if (is.null(v) || length(v) == 0L) NA_integer_ else as.integer(v)[[1L]]
  }
  .num1 <- function(v) {
    if (is.null(v) || length(v) == 0L) NA_real_ else as.numeric(v)[[1L]]
  }
  elapsed <- .num1(result[["elapsed"]])
  threaded <- isTRUE(result[["threaded"]])
  worker_threads <- .int1(result[["worker_threads"]])
  julia_threads <- .int1(result[["julia_threads"]])
  blas_threads <- .int1(result[["blas_threads"]])
  bootstrap_used <- .int1(result[["used"]])
  bootstrap_failed <- .int1(result[["failed"]])

  rows <- vector("list", nrow(targets))
  for (i in seq_len(nrow(targets))) {
    target <- targets[i, , drop = FALSE]
    dpar_i <- target$dpar[[1L]]
    # Match target dpar to Julia param ("mu1" -> "sd_mu1").
    ji <- match(dpar_i, julia_dpar)
    if (is.na(ji)) {
      cli::cli_abort(c(
        "Bivariate confint: DRM.jl result has no entry for axis {.val {dpar_i}}.",
        i = "Julia returned params: {.val {julia_params}}."
      ))
    }
    # DRM.jl returns the among-axis SD bounds ALREADY on the SD scale (no exp()  - 
    # that is the univariate log-SD convention), but on the RAW-Q scale (Q built
    # from raw branch lengths). To keep the CI on the same native (unit-height)
    # scale as the rescaled point estimate, multiply the bounds by the per-axis
    # sd_scale, recovered as estimate / exp(link_estimate) exactly as the
    # univariate drm_julia_inference_confint_row does (#693). `upper` may be Inf
    # on a flat/collapsed axis; Inf * scale stays Inf (never coerced to NA).
    axis_scale <- target$estimate[[1L]] / exp(target$link_estimate[[1L]])
    if (!is.finite(axis_scale) || axis_scale <= 0) {
      axis_scale <- 1
    }
    lo <- julia_lower[[ji]] * axis_scale
    hi <- julia_upper[[ji]] * axis_scale
    is_bounded <- isTRUE(julia_bounded[[ji]])
    # status/message are SCALAR for the whole call (one profile/bootstrap run), so
    # recycle them across axes rather than indexing per-axis.
    status_i <- if (length(julia_status) >= ji) {
      julia_status[[ji]]
    } else if (length(julia_status) >= 1L) {
      julia_status[[1L]]
    } else {
      NA_character_
    }
    message_i <- if (length(julia_message) >= ji) {
      julia_message[[ji]]
    } else if (length(julia_message) >= 1L) {
      julia_message[[1L]]
    } else {
      ""
    }
    diagnostics <- if (all(is.finite(c(lo, hi)))) {
      profile_interval_diagnostics(
        c(lo, hi),
        transformation = target$transformation[[1L]]
      )
    } else {
      list(
        boundary = TRUE,
        message = "upper bound unbounded (flat / collapsed axis)"
      )
    }
    row_i <- data.frame(
      parm = target$parm,
      level = level,
      lower = lo,
      upper = hi,
      scale = target$scale,
      transformation = target$transformation,
      tmb_parameter = target$tmb_parameter,
      index = target$index,
      method = method,
      profile.engine = if (identical(method, "profile")) {
        "julia_profile_result"
      } else {
        NA_character_
      },
      conf.status = status_i,
      profile.boundary = if (identical(method, "profile")) {
        !is_bounded
      } else {
        diagnostics$boundary
      },
      profile.message = if (nzchar(message_i)) {
        message_i
      } else {
        diagnostics$message
      },
      julia.threaded = threaded,
      julia.workers = worker_threads,
      julia.threads = julia_threads,
      julia.blas_threads = blas_threads,
      julia.elapsed = elapsed,
      stringsAsFactors = FALSE
    )
    if (identical(method, "bootstrap")) {
      row_i$bootstrap.n <- bootstrap_used
      row_i$bootstrap.failed <- bootstrap_failed
      row_i$bootstrap.parallel <- if (threaded) "julia_threads" else "none"
      row_i$bootstrap.workers <- worker_threads
    }
    rows[[i]] <- row_i
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

#' Summarise an `engine = "julia"` `drmTMB` fit
#'
#' `engine = "julia"` is a current, actively-admitted fitting route (see
#' `R/julia-family-registry.R`). This method summarises a `drmTMB_julia`
#' object it produced.
#'
#' Builds a fixed-effect coefficient table (estimate, standard error, z value,
#' and two-sided p value, all on the linear-predictor / link scale) from the
#' coefficients and fixed-effect covariance DRM.jl marshals back through the
#' bridge. Standard errors are the square roots of the diagonal of
#' `vcov(object)`; when DRM.jl did not return a finite covariance for a route
#' the SE / z / p columns are `NA` and `uncertainty$status` records why. The
#' random-effect SD block (e.g. a phylogenetic SD) is reported on its positive
#' response scale.
#'
#' Set `conf.int = TRUE` to append Wald (default) or profile confidence-interval
#' columns. Profile / bootstrap intervals are available for admitted Gaussian
#' phylogenetic mean- and scale-axis SD targets; see [confint.drmTMB_julia()].
#'
#' @param object A `drmTMB_julia` fit.
#' @param conf.int Logical; append confidence-interval columns.
#' @param level Confidence level for the interval columns.
#' @param method `"wald"` (default) or `"profile"`; only used when
#'   `conf.int = TRUE`.
#' @param ... Unused.
#'
#' @return An object of class `summary.drmTMB_julia` with `coefficients`,
#'   `random` (random-effect SDs), and fit-summary scalars.
#' @export
summary.drmTMB_julia <- function(
  object,
  conf.int = FALSE,
  level = 0.95,
  method = c("wald", "profile"),
  ...
) {
  if (isTRUE(conf.int)) drm_abort_fixed_prior_inference(object, "summary confidence intervals")
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "Additional arguments in {.arg ...} are not used by the Julia-engine summary yet."
    )
  }
  if (!is.logical(conf.int) || length(conf.int) != 1L || is.na(conf.int)) {
    cli::cli_abort(
      "{.arg conf.int} must be a single {.code TRUE} or {.code FALSE}."
    )
  }
  validate_profile_level(level)
  method <- validate_interval_method(method, c("wald", "profile"), "summary()")

  coefficients <- drm_julia_summary_coefficients(object)
  if (conf.int && nrow(coefficients) > 0L) {
    ci <- if (identical(method, "wald")) {
      drm_julia_wald_confint(object, parm = NULL, level = level)
    } else {
      tryCatch(
        confint.drmTMB_julia(
          object,
          parm = NULL,
          level = level,
          method = method
        ),
        error = function(e) NULL
      )
    }
    coefficients <- drm_julia_summary_attach_ci(coefficients, ci, level)
  }

  out <- list(
    call = object$call,
    family = object$family,
    engine = "julia",
    coefficients = coefficients,
    random = drm_julia_summary_random(object),
    sigma = object$sigma,
    logLik = object$logLik,
    fit_failed = isTRUE(object$fit_failed),
    aic = object$aic,
    bic = object$bic,
    df = object$df,
    nobs = object$nobs,
    convergence_status = convergence_status(object),
    converged = identical(convergence_status(object), "converged"),
    uncertainty = object$uncertainty,
    se_convention = drm_reml_se_convention(object)
  )
  if (drm_has_fixed_priors(object)) {
    out$covariance_interpretation <- object$covariance_interpretation
    out$estimator <- object$estimator
  }
  class(out) <- "summary.drmTMB_julia"
  out
}

# Fixed-effect coefficient table (link scale) for the Julia-engine summary.
drm_julia_summary_coefficients <- function(object) {
  beta <- object$coef_vector
  if (is.null(beta) || length(beta) == 0L) {
    return(data.frame(
      dpar = character(),
      term = character(),
      estimate = numeric(),
      std.error = numeric(),
      statistic = numeric(),
      p.value = numeric(),
      stringsAsFactors = FALSE
    ))
  }
  nm <- names(beta)
  V <- object$vcov
  se <- rep(NA_real_, length(beta))
  if (is.matrix(V) && length(V) > 0L) {
    pos <- match(nm, rownames(V))
    in_cov <- !is.na(pos)
    variances <- rep(NA_real_, length(beta))
    variances[in_cov] <- V[cbind(pos[in_cov], pos[in_cov])]
    se <- profile_wald_standard_errors(variances)
  }
  estimate <- unname(beta)
  statistic <- estimate / se
  p.value <- 2 * stats::pnorm(-abs(statistic))
  if (drm_has_fixed_priors(object)) {
    statistic[] <- NA_real_
    p.value[] <- NA_real_
  }
  data.frame(
    dpar = drm_julia_split_coef_name(nm)$dpar,
    term = drm_julia_split_coef_name(nm)$term,
    estimate = estimate,
    std.error = se,
    statistic = statistic,
    p.value = p.value,
    stringsAsFactors = FALSE
  )
}

# Append lower / upper interval columns from a confint table onto the
# coefficient table, matching on the `fixef:<dpar>:<term>` key.
drm_julia_summary_attach_ci <- function(coefficients, ci, level) {
  coefficients$conf.low <- NA_real_
  coefficients$conf.high <- NA_real_
  coefficients$conf.level <- level
  if (is.null(ci) || nrow(ci) == 0L) {
    return(coefficients)
  }
  key <- paste0("fixef:", coefficients$dpar, ":", coefficients$term)
  idx <- match(key, ci$parm)
  found <- !is.na(idx)
  coefficients$conf.low[found] <- ci$lower[idx[found]]
  coefficients$conf.high[found] <- ci$upper[idx[found]]
  coefficients
}

# Random-effect SD block (response scale) for the Julia-engine summary.
drm_julia_summary_random <- function(object) {
  sdpars <- object$sdpars
  if (is.null(sdpars)) {
    return(data.frame(
      dpar = character(),
      term = character(),
      sd = numeric(),
      stringsAsFactors = FALSE
    ))
  }
  rows <- list()
  for (dpar in names(sdpars)) {
    values <- sdpars[[dpar]]
    if (is.null(values) || length(values) == 0L) {
      next
    }
    rows[[length(rows) + 1L]] <- data.frame(
      dpar = dpar,
      term = names(values),
      sd = unname(values),
      stringsAsFactors = FALSE
    )
  }
  if (length(rows) == 0L) {
    return(data.frame(
      dpar = character(),
      term = character(),
      sd = numeric(),
      stringsAsFactors = FALSE
    ))
  }
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

#' @export
print.summary.drmTMB_julia <- function(x, ...) {
  cli::cli_text("<drmTMB Julia-engine fit summary>")
  if (!is.null(x$covariance_interpretation)) {
    cli::cli_text("  estimator: {x$estimator}")
    cli::cli_text("  covariance: local penalized-Hessian curvature; confidence intervals are not implemented")
  }
  cli::cli_text("  observations: {x$nobs}")
  cli::cli_text("  logLik: {format(x$logLik, digits = 4)}")
  if (isTRUE(x$fit_failed)) {
    cli::cli_text("  FAILED FIT: the Julia fit failed; logLik is NaN. Refit with engine = \"tmb\".")
  }
  if (!is.null(x$convergence_status)) {
    cli::cli_text("  convergence_status: {x$convergence_status}")
  }
  cli::cli_text(
    "  convergence: {if (isTRUE(x$converged)) 'converged' else 'not converged'}"
  )
  if (!is.null(x$uncertainty) && !is.null(x$uncertainty$status)) {
    cli::cli_text("  uncertainty: {x$uncertainty$status}")
  }
  if (!is.null(se_note <- drm_reml_se_convention_note(x$se_convention))) {
    cli::cli_text("  {se_note}")
  }
  cli::cli_text("")
  if (isTRUE(x$fit_failed)) {
    cli::cli_text("Fixed effects (link scale) -- NOT VALID, the fit failed:")
  } else {
    cli::cli_text("Fixed effects (link scale):")
  }
  print(x$coefficients, row.names = FALSE)
  if (!is.null(x$random) && nrow(x$random) > 0L) {
    cli::cli_text("")
    if (isTRUE(x$fit_failed)) {
      cli::cli_text("Random effects (SD, response scale) -- NOT VALID, the fit failed:")
    } else {
      cli::cli_text("Random effects (SD, response scale):")
    }
    print(x$random, row.names = FALSE)
  }
  invisible(x)
}

#' @export
logLik.drmTMB_julia <- function(object, ...) {
  drm_warn_ic_convergence_status(list(object), "logLik")
  # Same estimator attributes as logLik.drmTMB() (#1498).
  drm_loglik_object(object)
}

#' @export
nobs.drmTMB_julia <- function(object, ...) {
  object$nobs
}

#' @export
df.residual.drmTMB_julia <- function(object, ...) {
  object$nobs - object$df
}

#' @export
deviance.drmTMB_julia <- function(object, ...) {
  -2 * as.numeric(drm_stored_loglik(object))
}

# b34: a structured relmat() / animal() / spatial() mean field on a route that
# exports its conditional mode (Gaussian, Binomial, Poisson, NB2, Gamma; see
# NEWS.md) now returns the conditional mean like native fitted(): the inverse
# link of the bridge's population-level linear predictor plus the field's
# link-scale contribution at its mode. Routes that do not export the payload
# keep the population-level bridge slot.
drm_julia_conditional_structured_fitted <- function(object, model_type) {
  payload <- object$conditional_structured
  if (is.list(payload) && identical(payload$kind, "structured_eta_re_v1_failed")) {
    cli::cli_warn(c(
      "The Julia engine could not compute the conditional mode of the structured field for this fit.",
      i = "{.fn fitted} and {.fn residuals} return the population-level value (random effects at zero), which differs from {.code engine = \"tmb\"}."
    ))
    return(NULL)
  }
  if (!is.list(payload) || !identical(payload$kind, "structured_eta_re_v1")) {
    return(NULL)
  }
  link <- switch(
    model_type,
    gaussian = "identity",
    poisson = ,
    nbinom2 = ,
    gamma = "log",
    binomial = {
      binom_link <- object$family$link
      if (is.null(binom_link)) "logit" else binom_link
    },
    NULL
  )
  population <- object$fitted
  eta_re <- payload$eta_re
  if (is.null(link) || length(eta_re) != length(population) || anyNA(eta_re) ||
      !all(is.finite(eta_re))) {
    cli::cli_abort(c(
      "The Julia bridge returned a structured conditional payload that does not match this fit.",
      i = "Expected {length(population)} finite per-row values for model type {.val {model_type}}; got {length(eta_re)}."
    ))
  }
  # Population probabilities may round to a boundary (or log-link means
  # overflow). Retained coefficients preserve the fixed link predictor.
  eta0 <- if (is.data.frame(object$data) && !is.null(object$coefficients$mu)) {
    drm_julia_predict_fixed_eta(object, "mu", object$data, "stored")$eta
  } else {
    switch(link,
      identity = population, log = log(population),
      logit = stats::qlogis(population), probit = stats::qnorm(population),
      cloglog = log(-log1p(-population)))
  }
  if (length(eta0) != length(eta_re)) {
    cli::cli_abort("The structured conditional payload does not match the stored prediction rows.")
  }
  eta <- eta0 + eta_re
  switch(
    link,
    identity = eta,
    log = exp(eta),
    logit = stats::plogis(eta),
    probit = stats::pnorm(eta),
    cloglog = -expm1(-exp(eta))
  )
}


# fitted() and residuals() on the bridge follow ?fitted.drmTMB, not DRModels.jl
# (#1566). The bridge slot carries the DRModels.jl fitted definition, which
# differs from the drmTMB one for three routes on the same converged model:
#   * lognormal: DRModels.jl returns exp(mu), the median; drmTMB the mean
#     exp(mu + sigma^2 / 2);
#   * truncated_nbinom2: DRModels.jl returns mu; drmTMB the truncated mean
#     mu / (1 - P_NB2(0));
#   * Gaussian (1 | g): DRModels.jl returns X beta (modes at 0); drmTMB
#     includes the fitted modes.
# These are recomputed here from the bridged dpars (the same path
# predict.drmTMB_julia() uses), through the shared native helpers. Every other
# route keeps the bridge slot. A fit whose dpars cannot be rebuilt R-side (a
# random effect without a retained payload, or an offset) returns NULL here;
# the callers then use the slot, except that non-Gaussian fits with an ordinary
# random-effect bar are refused (#1775, drm_julia_refuse_population_fitted()).
# The relmat(), animal() and spatial() routes whose Julia fitter exports the
# conditional field (drm_julia_conditional_structured_fitted(), above this
# comment) return the conditional mean like native fitted(). Any
# structured route that does not export it keeps the bridge slot, the
# population-level value (inverse link of X beta, modes at zero, rows in data
# order), so fitted() and residuals() still differ from engine = "tmb" there
# (measured 2026-11-02, batch 32 audit; coefficients and logLik are unaffected).
# Returns NULL when the bridge slot is already the documented value.
drm_julia_student_conditional_fitted <- function(object) {
  stats::predict(object, dpar = "mu")
}

drm_julia_fitted_recomputed <- function(object) {
  model_type <- drm_julia_predict_model_object(object)$model$model_type
  structured <- drm_julia_conditional_structured_fitted(object, model_type)
  if (!is.null(structured)) {
    return(structured)
  }
  if (model_type %in% c("lognormal", "truncated_nbinom2")) {
    for (entry in object$formula$entries) {
      if (
        entry$dpar %in% c("mu", "sigma") &&
          (drm_julia_predict_has_random_effect(entry) ||
            formula_contains_call(entry$rhs, "offset"))
      ) {
        return(NULL)
      }
    }
    mu <- stats::predict(object, dpar = "mu")
    sigma <- stats::predict(object, dpar = "sigma")
    if (identical(model_type, "lognormal")) {
      return(exp(mu + 0.5 * sigma^2))
    }
    return(truncated_nbinom2_mean(mu, sigma))
  }
  # Student-t bridge slots omit ordinary random effects. Never use them as
  # conditional fitted values or residuals when modes are unavailable (#1757).
  if (identical(model_type, "student")) {
    for (entry in object$formula$entries) {
      if (identical(entry$dpar, "mu") &&
          any(vapply(flatten_plus_terms(entry$rhs), is_random_bar_call, logical(1L)))) {
        conditional_re <- object[["conditional_re"]]
        if (is.list(conditional_re) && length(conditional_re) > 0L) {
          out <- tryCatch(
            drm_julia_student_conditional_fitted(object),
            error = function(cnd) NULL
          )
          expected_n <- length(object[["fitted"]])
          if (expected_n == 0L) {
            expected_n <- NROW(object[["data"]])
          }
          if (is.numeric(out) && is.null(dim(out)) && length(out) > 0L &&
              (expected_n == 0L || length(out) == expected_n) &&
              any(is.finite(out))) {
            return(out)
          }
        }
        cli::cli_abort(
          c(
            "Conditional random effects are unavailable for this Student-t fit: the Julia bridge did not retain its random-effect payload in a usable form.",
            "i" = "Refit with {.code engine = \"tmb\"} to obtain conditional fitted values and residuals."
          ),
          class = "drmTMB_julia_missing_conditional_re"
        )
      }
    }
  }
  spec <- drm_julia_conditional_gaussian_components_spec(
    object$formula,
    model_type
  )
  if (!is.null(spec) && is.list(object$conditional_re)) {
    return(stats::predict(object, dpar = "mu"))
  }
  NULL
}

# #1775: when nothing above could rebuild the conditional mean, the bridge slot
# is DRModels.jl's population-level value (random effects at zero). For a
# non-Gaussian fit with an ordinary `(1 | g)` / `(0 + x | g)` bar in a dpar the
# mean uses (mu, zi or hu; also sigma for lognormal and truncated or hurdle
# NB2) that differs from engine = "tmb" by whole units (3 to
# 11 on the #1775 grid), with no warning. Refuse loudly instead, with the same
# reason predict() already gives for these fits. A Gaussian fit is refused only
# when it has an ordinary `mu` bar in a shape that predict() cannot reconstruct
# either, such as `(1 | g) + (0 + x | g)`; the other Gaussian fits keep their
# documented slot fallback (#1566, #1757), and structured phylo/relmat/animal/spatial
# routes keep theirs (see the comment above drm_julia_fitted_recomputed()).
drm_julia_refuse_population_fitted <- function(object, fn) {
  model_type <- tryCatch(
    drm_julia_predict_model_object(object)$model$model_type,
    error = function(e) NULL
  )
  entries <- object$formula$entries
  if (!is.character(model_type) || length(model_type) != 1L ||
      !is.list(entries)) {
    return(invisible(NULL))
  }
  if (identical(model_type, "gaussian") && (
    is.list(object$conditional_re) ||
      any(vapply(entries, function(e) length(e$structured) > 0L, logical(1L))) ||
      !is.null(drm_julia_conditional_gaussian_components_spec(object$formula, model_type))
  )) {
    return(invisible(NULL))
  }
  mean_dpars <- c("mu", "zi", "hu")
  if (model_type %in% c("lognormal", "truncated_nbinom2", "hurdle_nbinom2")) {
    mean_dpars <- c(mean_dpars, "sigma")
  }
  dpars <- Filter(
    function(dpar) drm_julia_dpar_has_ordinary_bar(object$formula, dpar),
    mean_dpars
  )
  if (length(dpars) == 0L) {
    return(invisible(NULL))
  }
  cli::cli_abort(c(
    "{.fn {fn}} cannot reconstruct the conditional {.val {model_type}} mean: the Julia bridge did not retain its random-effect payload.",
    x = "Found an ordinary random-effect bar term in the {.code {dpars}} formula; the stored value has the random effects at zero.",
    i = "Use native {.code engine = \"tmb\"} for conditional {.fn fitted} and {.fn residuals} on this model. Coefficients, {.fn logLik} and {.code predict(newdata = )} are unaffected."
  ))
}

#' @export
fitted.drmTMB_julia <- function(object, ...) {
  drm_refuse_fitted_dpar(...names())
  out <- drm_julia_fitted_recomputed(object)
  if (is.null(out)) {
    drm_julia_refuse_population_fitted(object, "fitted")
    return(object$fitted)
  }
  out
}

# Use the retained response for qualified structured fits. Recovering it as
# residual + population mean loses small responses when that mean is huge.
# Older payload-only objects keep their existing residual-rebasing fallback.
drm_julia_structured_retained_response <- function(object) {
  if (!is.list(object$conditional_structured) ||
      !identical(object$conditional_structured$kind, "structured_eta_re_v1") ||
      !is.data.frame(object$data) || !is.list(object$formula$entries)) {
    return(NULL)
  }
  entry <- drm_julia_predict_entry(object, "mu")
  response <- entry$response
  if (!is.character(response) || length(response) != 1L ||
      is.na(response) || !nzchar(response)) {
    return(NULL)
  }
  columns <- drm_julia_expand_response_columns(response)
  if (!(length(columns) %in% 1:2) ||
      !all(columns %in% names(object$data))) {
    return(NULL)
  }
  y <- if (length(columns) == 2L) {
    cbind(object$data[[columns[[1L]]]], object$data[[columns[[2L]]]])
  } else {
    object$data[[columns[[1L]]]]
  }
  # Missing-response and legacy response encodings retain their previous path.
  if (anyNA(y)) return(NULL)
  model_type <- drm_julia_predict_model_object(object)$model$model_type
  if (identical(model_type, "binomial")) {
    prepared <- prepare_binomial_response(y, response)
    y <- prepared$successes / prepared$trials
  } else if (!is.numeric(y) || !is.null(dim(y))) {
    return(NULL)
  }
  if (length(y) != length(object$fitted)) {
    cli::cli_abort("The retained response does not match the structured prediction rows.")
  }
  names(y) <- names(object$residuals)
  y
}

# A bivariate Lognormal or Student-t bridge fit has response residuals only.
# Say so in plain words, and name the one type that works, instead of letting
# `match.arg()` print its generic "'arg' should be ..." text. Any other fit
# keeps the old behaviour.
drm_julia_refuse_biv_residual_type <- function(object, type) {
  if (!is.character(type) || length(type) != 1L || !type %in% c("pearson", "quantile")) {
    return(invisible(NULL))
  }
  model_type <- tryCatch(
    drm_julia_predict_model_object(object)$model$model_type,
    error = function(cnd) NULL
  )
  if (!isTRUE(model_type %in% c("biv_lognormal", "biv_student"))) {
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "{.val {type}} residuals are not available for a {.val {model_type}} fit from {.code engine = \"julia\"}.",
      "i" = "Only {.code type = \"response\"} is available. It returns a list of two named vectors, {.code mu1} and {.code mu2}, of observed minus fitted values."
    ),
    class = "drmTMB_julia_biv_residual_type"
  )
}

#' @export
residuals.drmTMB_julia <- function(object, type = c("response"), ...) {
  drm_julia_refuse_biv_residual_type(object, type)
  match.arg(type)
  out <- drm_julia_fitted_recomputed(object)
  if (is.null(out)) {
    drm_julia_refuse_population_fitted(object, "residuals")
    return(object$residuals)
  }
  response <- drm_julia_structured_retained_response(object)
  if (!is.null(response)) {
    return(response - out)
  }
  # Older payload-only objects recover y from their bridge residual and mean.
  object$residuals + object$fitted - out
}

#' @export
sigma.drmTMB_julia <- function(object, ...) {
  object$sigma
}

# Raw residual rho12 vector as returned by the bridge (per-observation
# `tanh(Xrho . beta_rho)`; constant when `rho12 ~ 1`). This backs `rho12()` and
# `predict(dpar = "rho12")`; it is NOT the public `corpairs()` table. Returns a
# zero-length numeric for fits with no residual correlation block.
drm_julia_rho12_values <- function(object) {
  rho <- object$corpairs
  if (is.null(rho) || (is.list(rho) && length(rho) == 0L)) {
    return(numeric())
  }
  as.numeric(rho)
}

#' @export
corpairs.drmTMB_julia <- function(
  object,
  level = NULL,
  group = NULL,
  block = NULL,
  class = NULL,
  ...
) {
  rows <- list()

  rho <- drm_julia_rho12_values(object)
  if (length(rho) > 0L) {
    rows[[length(rows) + 1L]] <- drm_julia_residual_rho12_corpair(object, rho)
  }

  phylo_rows <- drm_julia_phylo_corpairs(object)
  if (length(phylo_rows) > 0L) {
    rows <- c(rows, phylo_rows)
  }

  out <- if (length(rows) == 0L) {
    empty_corpairs()
  } else {
    do.call(rbind, rows)
  }

  if (!is.null(level)) {
    out <- out[out$level %in% level, , drop = FALSE]
  }
  if (!is.null(group)) {
    out <- out[out$group %in% group, , drop = FALSE]
  }
  if (!is.null(block)) {
    out <- out[out$block %in% block, , drop = FALSE]
  }
  if (!is.null(class)) {
    class <- normalize_corpairs_class_filter(class)
    out <- out[out$class %in% class, , drop = FALSE]
  }
  row.names(out) <- NULL
  corpairs_add_default_interval_provenance(out)
}

# Response names (e.g. "y1" / "y2") carried by the bridge formula entries, used
# to label corpairs rows. Falls back to "y1" / "y2" if an entry is missing.
drm_julia_response_names <- function(object) {
  responses <- stats::setNames(rep(NA_character_, 2L), c("mu1", "mu2"))
  entries <- object$formula$entries
  if (!is.null(entries)) {
    for (entry in entries) {
      if (
        !is.null(entry$dpar) &&
          entry$dpar %in% names(responses) &&
          is.character(entry$response) &&
          length(entry$response) == 1L &&
          !is.na(entry$response)
      ) {
        responses[[entry$dpar]] <- entry$response
      }
    }
  }
  if (is.na(responses[["mu1"]])) {
    responses[["mu1"]] <- "y1"
  }
  if (is.na(responses[["mu2"]])) {
    responses[["mu2"]] <- "y2"
  }
  responses
}

drm_julia_response_for_dpar <- function(responses, dpar) {
  if (dpar %in% c("mu1", "sigma1")) {
    return(unname(responses[["mu1"]]))
  }
  if (dpar %in% c("mu2", "sigma2")) {
    return(unname(responses[["mu2"]]))
  }
  NA_character_
}

# Residual between-response correlation as a one-row corpairs table, mirroring
# `residual_rho12_corpair()` on the native path but reading the raw per-row rho12
# vector the bridge already returns.
drm_julia_residual_rho12_corpair <- function(object, rho) {
  responses <- drm_julia_response_names(object)
  n_coef <- length(object$coefficients[["rho12"]])
  # Same guarded link as the native engine (#1190, decision 16): TMB maps
  # rho12 = 0.999999 * tanh(eta), so eta = atanh(rho / 0.999999), computed with
  # guarded_correlation_link() as the random-effect corpairs do. The old
  # atanh(rho) clamp reported a link value inconsistent with that map.
  eta <- guarded_correlation_link(rho, guard = 0.999999)
  new_corpair_row(
    level = "residual",
    group = NA_character_,
    block = NA_character_,
    from_dpar = "residual",
    to_dpar = "residual",
    from_coef = NA_character_,
    to_coef = NA_character_,
    from_response = unname(responses[["mu1"]]),
    to_response = unname(responses[["mu2"]]),
    class = "residual",
    parameter = "rho12",
    estimate = mean(rho),
    min = min(rho),
    max = max(rho),
    n_values = length(rho),
    link_estimate = mean(eta),
    link_min = min(eta),
    link_max = max(eta),
    modelled = n_coef > 1L
  )
}

# Among-axis structured correlations for q2/q4 bivariate bridge fits. The
# shared structured axes carry a 2x2 or 4x4 group-level covariance Sigma_a,
# stored on the fit by the bridge as the 3 or 10
# log-Cholesky entries `phylocov$"Sigma_a:Lij"` (diagonal on the log scale,
# off-diagonals raw; Sigma_a = L L'). This reconstructs Sigma_a, converts it to
# the among-axis correlation matrix, and emits one corpairs row per cross-axis
# pair -- the interpretable coevolution correlations (mean1-mean2 etc.) that the
# native `corpairs.drmTMB` surfaces for phylo / relmat / animal q2 and q4
# blocks. The bridge never populates `object$corpars`, so this rebuilds the rows
# directly from Sigma_a. Returns an empty list for any non-q2/q4 fit.
drm_julia_phylo_corpairs <- function(object) {
  Sigma_a <- drm_julia_phylocov_matrix(object)
  if (is.null(Sigma_a)) {
    return(list())
  }
  info <- drm_julia_phylo_block_info(object)
  if (is.null(info)) {
    return(list())
  }
  axes <- if (nrow(Sigma_a) == 2L) {
    c("mu1", "mu2")
  } else {
    c("mu1", "mu2", "sigma1", "sigma2")
  }
  responses <- drm_julia_response_names(object)

  d <- sqrt(diag(Sigma_a))
  if (any(!is.finite(d)) || any(d <= 0)) {
    return(list())
  }
  R <- Sigma_a / outer(d, d)

  pair_index <- utils::combn(seq_along(axes), 2L)
  lapply(seq_len(ncol(pair_index)), function(k) {
    i <- pair_index[1L, k]
    j <- pair_index[2L, k]
    from_dpar <- axes[[i]]
    to_dpar <- axes[[j]]
    estimate <- R[i, j]
    new_corpair_row(
      level = info$level,
      group = info$group,
      block = info$block,
      from_dpar = from_dpar,
      to_dpar = to_dpar,
      from_coef = "(Intercept)",
      to_coef = "(Intercept)",
      from_response = drm_julia_response_for_dpar(responses, from_dpar),
      to_response = drm_julia_response_for_dpar(responses, to_dpar),
      class = random_correlation_class(
        from_dpar,
        "(Intercept)",
        "(Intercept)",
        to_dpar = to_dpar
      ),
      parameter = format_cross_dpar_cor_label(
        from_dpar,
        to_dpar,
        group = info$group,
        covariance_label = info$block
      ),
      estimate = estimate,
      min = estimate,
      max = estimate,
      n_values = 1L,
      link_estimate = guarded_correlation_link(estimate, guard = 0.999999),
      link_min = guarded_correlation_link(estimate, guard = 0.999999),
      link_max = guarded_correlation_link(estimate, guard = 0.999999),
      modelled = FALSE
    )
  })
}

# Reconstruct the q2/q4 among-axis covariance Sigma_a from the bridge's stored
# log-Cholesky factor, or NULL if this fit has no supported `phylocov` block. The
# entries are named "Sigma_a:L11", "Sigma_a:L21", ...; the diagonal is
# exponentiated (working scale), off-diagonals are taken as-is.
drm_julia_phylocov_matrix <- function(object) {
  if (!identical(object$model$model_type, "biv_gaussian")) {
    return(NULL)
  }
  # Read from the dedicated `phylocov` slot (live fits, #692); fall back to the
  # legacy `coefficients[["phylocov"]]` block for synthetic fixtures that still
  # construct fits that way.
  phylocov <- object$phylocov
  if (is.null(phylocov)) {
    phylocov <- object$coefficients[["phylocov"]]
  }
  if (is.null(phylocov)) {
    return(NULL)
  }
  q <- if (length(phylocov) == 3L) {
    2L
  } else if (length(phylocov) == 10L) {
    4L
  } else {
    return(NULL)
  }
  L <- matrix(0, q, q)
  for (col in seq_len(q)) {
    for (rw in col:q) {
      nm <- sprintf("Sigma_a:L%d%d", rw, col)
      value <- phylocov[[nm]]
      if (is.null(value) || !is.finite(value)) {
        return(NULL)
      }
      L[rw, col] <- if (rw == col) exp(value) else value
    }
  }
  L %*% t(L)
}

# Shared level, group, and covariance-block labels for q2/q4 structured
# bivariate blocks, read off the fit's formula terms. The bridge guards
# guarantee that all axes share one grouping factor and block, so the first term
# is representative. `block` is the explicit covariance label (e.g. "p"); NA
# when the term was written without one. Returns NULL if no supported structured
# term is present.
drm_julia_phylo_block_info <- function(object) {
  entries <- object$formula$entries
  if (is.null(entries)) {
    return(NULL)
  }
  for (entry in entries) {
    for (term in entry$structured) {
      if (term$type %in% c("phylo", "relmat", "animal", "spatial")) {
        block <- term$covariance_label
        if (is.null(block) || !nzchar(block)) {
          block <- NA_character_
        }
        level <- if (identical(term$type, "phylo")) {
          "phylogenetic"
        } else {
          term$type
        }
        return(list(level = level, group = term$group, block = block))
      }
    }
  }
  NULL
}

#' @export
rho12.drmTMB_julia <- function(object, ...) {
  rho <- drm_julia_rho12_values(object)
  if (length(rho) == 0L) {
    cli::cli_abort("This Julia-engine fit has no residual {.code rho12}.")
  }
  rho
}

#' @export
is_converged.drmTMB_julia <- function(object, include_hessian = FALSE, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort(
      "{.arg ...} is reserved for future {.fn is_converged} options."
    )
  }
  if (
    !is.logical(include_hessian) ||
      length(include_hessian) != 1L ||
      is.na(include_hessian)
  ) {
    cli::cli_abort("{.arg include_hessian} must be `TRUE` or `FALSE`.")
  }
  status <- convergence_status(object)
  if (!identical(status, "converged")) {
    return(FALSE)
  }
  if (!include_hessian) {
    return(TRUE)
  }
  identical(object$uncertainty$status, "ok") &&
    drm_twin_vcov_positive_definite(object$vcov)
}

# Locate the formula entry that supplies a retained fixed-effect distributional
# parameter. The coefficient vector and the entry's right-hand side together
# describe its linear predictor, so this is the anchor for a stored fixed-effect
# or fresh-data prediction. Errors if the parameter has no explicit or proven
# intercept-only default entry.
drm_julia_predict_entry <- function(object, dpar) {
  entries <- object$formula$entries
  for (entry in entries) {
    if (identical(entry$dpar, dpar)) {
      return(entry)
    }
  }
  # `bf()` omits default atom axes from its explicit entries.  The bridge can
  # recover such an axis only when its retained fixed-effect block proves that
  # the omitted formula was intercept-only.  Do not manufacture a formula for
  # a varying block: that would silently change the prediction contract.
  beta <- object$coefficients[[dpar]]
  if (
    length(beta) == 1L &&
      identical(names(beta), "(Intercept)")
  ) {
    return(list(dpar = dpar, rhs = quote(1)))
  }
  cli::cli_abort(
    "{.fn predict} could not find a {.code {dpar}} formula entry on this Julia-engine fit."
  )
}

# `engine = "julia"` fits code every factor with treatment contrasts (the fit
# refuses any other coding), so prediction must not follow the current
# `options("contrasts")` (#1995).
drm_julia_treatment_contrasts <- function(frame) {
  coded <- names(frame)[vapply(
    frame,
    function(col) is.factor(col) || is.character(col) || is.logical(col),
    logical(1L)
  )]
  if (length(coded) == 0L) {
    return(NULL)
  }
  stats::setNames(rep(list("contr.treatment"), length(coded)), coded)
}

# Joint missing-predictor fits (`drmTMB_julia_joint`) build their design
# matrices in R before Julia fits them, so prediction reuses the fit-time
# contrasts recorded on `object$joint` (such as `contr.poly` for an ordinal
# `mi()` predictor; Refs #2176). Non-joint Julia fits keep treatment coding.
drm_julia_predict_contrasts <- function(object, entry, frame) {
  if (!inherits(object, "drmTMB_julia_joint")) {
    return(drm_julia_treatment_contrasts(frame))
  }
  design_contrasts <- object$joint$design_contrasts
  if (is.list(design_contrasts) && entry$dpar %in% names(design_contrasts)) {
    fit_contrasts <- design_contrasts[[entry$dpar]]
    fit_contrasts <- fit_contrasts[names(fit_contrasts) %in% names(frame)]
    return(if (length(fit_contrasts) > 0L) fit_contrasts else NULL)
  }
  coded <- names(frame)[vapply(
    frame,
    function(col) is.factor(col) || is.character(col) || is.logical(col),
    logical(1L)
  )]
  if (length(coded) == 0L) {
    return(NULL)
  }
  stats::setNames(
    lapply(coded, function(nm) {
      if (is.ordered(frame[[nm]])) "contr.poly" else "contr.treatment"
    }),
    coded
  )
}

# Build a fixed-effect dpar design matrix, reconstructing model terms from the
# fit's TRAINING data so factor contrasts and column ordering match the fitted
# coefficients. Structured and ordinary random-effect terms contribute nothing
# to the population-level linear predictor; they are dropped before the design
# is built, so the returned columns exactly match
# `object$coefficients[[dpar]]`. Random effects are held at zero; a grouping
# column supplied in `newdata` is checked by
# `drm_julia_check_newdata_group_levels()` before the design is built.
#
# `cumulative_logit`'s `mu` is the one dpar whose *fitted* coefficient block
# never carries "(Intercept)" (the cutpoints absorb it -- design 258 section
# 8.9 / `R/julia-family-cumulative_logit.R`), while its retained R formula is
# an ordinary intercept formula. `stats::model.matrix()` always restores that
# column, so it is dropped here the same way the native engine's own
# `ordinal_mu_model_matrix()` (R/drmTMB.R) drops it -- scoped to this one
# family and dpar so every other family's design is untouched.
drm_julia_predict_design <- function(object, entry, newdata) {
  rhs <- drm_strip_structured_terms(entry$rhs)
  train <- object$data
  if (is.null(train)) {
    cli::cli_abort(
      "{.fn predict} with {.arg newdata} needs the original {.arg data}; this Julia-engine fit did not store it."
    )
  }
  fixed_formula <- stats::reformulate(deparse1(rhs))
  train_terms <- stats::terms(
    stats::model.frame(fixed_formula, data = train)
  )
  xlev <- stats::.getXlevels(
    train_terms,
    stats::model.frame(train_terms, train)
  )
  newdata_frame <- stats::model.frame(
    train_terms,
    data = newdata,
    na.action = stats::na.pass,
    xlev = xlev
  )
  X <- stats::model.matrix(
    train_terms,
    newdata_frame,
    xlev = xlev,
    contrasts.arg = drm_julia_predict_contrasts(object, entry, newdata_frame)
  )
  if (
    identical(object$model$model_type, "cumulative_logit") &&
      identical(entry$dpar, "mu")
  ) {
    X <- X[, colnames(X) != "(Intercept)", drop = FALSE]
  }
  X
}

# Drop structured markers, ordinary random-effect bars, and model-level known
# sampling-covariance markers from a right-hand side, leaving only
# population-level fixed-effect terms. Returns the intercept (`1`) when nothing
# else remains. New-data predictions set every random effect to zero, and
# `meta_V()` / deprecated `meta_known_V()` contribute no design column.
drm_strip_structured_terms <- function(rhs) {
  rhs_terms <- stats::terms(stats::reformulate(deparse1(rhs)))
  labels <- attr(rhs_terms, "term.labels")
  markers <- c("phylo", "phylo_interaction", "spatial", "relmat", "animal")
  is_structured <- vapply(
    labels,
    function(lab) {
      parsed <- tryCatch(str2lang(lab), error = function(e) NULL)
      is.call(parsed) &&
        is.name(parsed[[1L]]) &&
        as.character(parsed[[1L]]) %in% markers
    },
    logical(1L)
  )
  is_ordinary_random <- vapply(
    labels,
    function(lab) {
      parsed <- tryCatch(str2lang(lab), error = function(e) NULL)
      !is.null(parsed) && is_random_bar_call(parsed)
    },
    logical(1L)
  )
  is_known_v <- vapply(
    labels,
    function(lab) {
      parsed <- tryCatch(str2lang(lab), error = function(e) NULL)
      !is.null(parsed) && is_meta_known_v_call(parsed)
    },
    logical(1L)
  )
  kept <- labels[!is_structured & !is_ordinary_random & !is_known_v]
  if (length(kept) == 0L) {
    return(if (identical(attr(rhs_terms, "intercept"), 0L)) quote(0) else quote(1))
  }
  stats::reformulate(
    kept,
    intercept = !identical(attr(rhs_terms, "intercept"), 0L)
  )[[2L]]
}

# Apply the canonical R inverse link to a bridge linear predictor.  The native
# link table handles scale, shape, atom and correlation parameters separately
# from the response mean. Binomial mu retains its fitted response link.
drm_julia_predict_response <- function(object, dpar, eta) {
  if (identical(dpar, "mu") &&
      identical(object$model$model_type, "binomial")) {
    return(stats::make.link(object$family$link %||% "logit")$linkinv(eta))
  }
  if (dpar %in% c("mu1", "mu2") && !is.null(object$families)) {
    tag <- object$families[[if (identical(dpar, "mu1")) 1L else 2L]]
    return(drm_julia_tag_linkinv(tag)(eta))
  }
  drm_inverse_link(object, dpar, eta)
}

# Does this distributional-parameter formula carry an effect that native
# stored-data prediction would condition on?  The bridge does not retain a
# general latent mode / observation-level eta payload, so these cannot be
# reconstructed from its fixed coefficients alone.
drm_julia_predict_has_random_effect <- function(entry) {
  if (length(entry$structured) > 0L) {
    return(TRUE)
  }
  rhs_terms <- stats::terms(stats::reformulate(deparse1(entry$rhs)))
  labels <- attr(rhs_terms, "term.labels")
  any(vapply(labels, function(label) {
    parsed <- tryCatch(str2lang(label), error = function(e) NULL)
    !is.null(parsed) && is_random_bar_call(parsed)
  }, logical(1L)))
}

# Validate a versioned conditional payload before it can change a stored
# prediction. The v1 intercept record remains readable; v2 carries each
# ordinary component explicitly and verifies it against the training rows.
drm_julia_predict_conditional_gaussian_ri <- function(object, dpar) {
  spec <- drm_julia_conditional_gaussian_ri_spec(
    object$formula, object$model$model_type
  )
  if (is.null(spec) || !identical(dpar, spec$dpar)) {
    return(NULL)
  }
  payload <- object$conditional_re
  if (!is.list(payload) ||
      !identical(payload$kind, "gaussian_mu_random_intercept_v1") ||
      !identical(payload$group, spec$group)) {
    cli::cli_abort(
      "{.fn predict} cannot reconstruct a conditional stored {.code mu} prediction: the Julia bridge did not retain its validated Gaussian random-intercept payload."
    )
  }
  data <- object$data
  if (!is.data.frame(data) || !spec$group %in% names(data)) {
    cli::cli_abort(
      "{.fn predict} cannot validate the conditional payload against the stored training group column."
    )
  }
  levels <- as.character(payload$levels)
  labels <- as.character(data[[spec$group]])
  if (length(levels) == 0L || anyNA(levels) || anyDuplicated(levels) ||
      anyNA(labels) || !identical(levels, unique(labels))) {
    cli::cli_abort(
      "{.fn predict} found a conditional payload whose first-seen group levels do not match the training rows."
    )
  }
  expected_index <- match(labels, levels)
  gidx <- payload$gidx
  if (!is.numeric(gidx) || length(gidx) != nrow(data) ||
      any(!is.finite(gidx)) || any(gidx != as.integer(gidx)) ||
      anyNA(expected_index) || !identical(as.integer(gidx), as.integer(expected_index))) {
    cli::cli_abort(
      "{.fn predict} found a conditional payload whose group map does not match the training rows."
    )
  }
  blup <- payload$blup
  if (!is.numeric(blup) || length(blup) != length(levels) ||
      any(!is.finite(blup))) {
    cli::cli_abort(
      "{.fn predict} found an invalid conditional random-effect BLUP payload."
    )
  }
  list(index = as.integer(expected_index), blup = as.numeric(blup))
}

drm_julia_predict_conditional_component <- function(component, spec, data) {
  if (!is.list(component) || !identical(component$kind, spec$kind) ||
      !identical(component$group, spec$group) ||
      !identical(component$loading_source, spec$loading_source)) {
    cli::cli_abort("{.fn predict} found a conditional payload component that does not match the admitted formula.")
  }
  group <- spec$group
  if (!group %in% names(data)) {
    cli::cli_abort("{.fn predict} cannot validate the conditional payload against the stored training group column.")
  }
  levels <- as.character(component$levels)
  labels <- as.character(data[[group]])
  if (length(levels) == 0L || anyNA(levels) || anyDuplicated(levels) ||
      anyNA(labels) || !identical(levels, unique(labels))) {
    cli::cli_abort("{.fn predict} found a conditional payload whose first-seen group levels do not match the training rows.")
  }
  index <- match(labels, levels)
  gidx <- component$gidx
  if (!is.numeric(gidx) || length(gidx) != nrow(data) ||
      any(!is.finite(gidx)) || any(gidx != as.integer(gidx)) || anyNA(index) ||
      !identical(as.integer(gidx), as.integer(index))) {
    cli::cli_abort("{.fn predict} found a conditional payload whose group map does not match the training rows.")
  }
  expected_loading <- if (identical(spec$loading_source, "(Intercept)")) {
    rep(1, nrow(data))
  } else {
    if (!spec$loading_source %in% names(data)) {
      cli::cli_abort("{.fn predict} cannot validate the conditional payload loading against the stored training rows.")
    }
    as.numeric(data[[spec$loading_source]])
  }
  loading <- component$loading
  if (!is.numeric(loading) || length(loading) != nrow(data) ||
      any(!is.finite(loading)) || anyNA(expected_loading) ||
      any(!is.finite(expected_loading)) ||
      !isTRUE(all.equal(as.numeric(loading), expected_loading, tolerance = 0, check.attributes = FALSE))) {
    cli::cli_abort("{.fn predict} found a conditional payload loading that does not match the training rows.")
  }
  modes <- component$modes
  if (identical(spec$kind, "scalar")) {
    if (!is.numeric(modes) || length(modes) != length(levels) || any(!is.finite(modes))) {
      cli::cli_abort("{.fn predict} found an invalid conditional scalar mode payload.")
    }
    return(as.numeric(loading) * as.numeric(modes)[index])
  }
  modes <- as.matrix(modes)
  if (!is.numeric(modes) || nrow(modes) != length(levels) || ncol(modes) != 2L ||
      any(!is.finite(modes))) {
    cli::cli_abort("{.fn predict} found an invalid conditional correlated mode payload.")
  }
  as.numeric(modes[index, 1L] + loading * modes[index, 2L])
}

drm_julia_predict_conditional_gaussian_components <- function(object, dpar) {
  spec <- drm_julia_conditional_gaussian_components_spec(
    object$formula, object$model$model_type
  )
  if (is.null(spec) || !identical(dpar, spec$dpar)) {
    return(NULL)
  }
  payload <- object$conditional_re
  if (is.list(payload) && identical(payload$kind, "gaussian_mu_random_intercept_v1")) {
    legacy <- drm_julia_predict_conditional_gaussian_ri(object, dpar)
    if (is.null(legacy)) {
      cli::cli_abort("{.fn predict} found a random-intercept v1 payload on an ordinary Gaussian formula it cannot validate.")
    }
    return(list(contribution = legacy$blup[legacy$index]))
  }
  if (!is.list(payload) || !identical(payload$kind, "gaussian_mu_ordinary_components_v2") ||
      !is.list(payload$components) || length(payload$components) != length(spec$components)) {
    # Retain the established v1 refusal for the one v1 formula shape so existing
    # hand-built objects do not experience a changed public error contract.
    if (!is.null(drm_julia_conditional_gaussian_ri_spec(object$formula, object$model$model_type))) {
      drm_julia_predict_conditional_gaussian_ri(object, dpar)
    }
    cli::cli_abort("{.fn predict} cannot reconstruct a conditional stored {.code mu} prediction: the Julia bridge did not retain its validated ordinary Gaussian component payload.")
  }
  data <- object$data
  if (!is.data.frame(data)) {
    cli::cli_abort("{.fn predict} cannot validate the conditional payload against stored training rows.")
  }
  contributions <- Map(
    drm_julia_predict_conditional_component,
    payload$components,
    spec$components,
    MoreArgs = list(data = data)
  )
  list(contribution = Reduce(`+`, contributions))
}

# Historical hand-built bridge objects did not always retain model_type.  Infer
# it only through the same family classifier used at bridge admission; an
# unknown family remains an explicit prediction refusal rather than a Gaussian
# guess.
drm_julia_predict_model_object <- function(object) {
  model <- object$model
  if (!is.list(model)) {
    model <- list()
  }
  model_type <- model$model_type
  if (!is.character(model_type) || length(model_type) != 1L || !nzchar(model_type)) {
    model_type <- tryCatch(
      drm_julia_bridge_family_type(object$family),
      error = function(cnd) NULL
    )
  }
  if (!is.character(model_type) || length(model_type) != 1L || !nzchar(model_type)) {
    cli::cli_abort(
      "{.fn predict} needs a recognized Julia-bridge model type; this legacy object has insufficient family metadata."
    )
  }
  model$model_type <- model_type
  object$model <- model
  object
}

# `drm_check_newdata_group_levels()` for a Julia-engine fit: a missing or
# unfitted value in a grouping column of the requested dpar is refused, and the
# column may be left out (DRModels.jl#1564). The fit keeps no random-effect
# structure, so the groups are read from the formula entry and the fitted levels
# from the retained rows. An `animal()` or `relmat()` level without data is
# refused here although the native engine accepts it: the bridge sends only the
# matrix rows of the levels in the data, so that level is not in this fit.
drm_julia_check_newdata_group_levels <- function(object, newdata, entry) {
  if (!is.data.frame(newdata) || !is.data.frame(object$data)) {
    return(invisible(NULL))
  }
  bars <- Filter(is_random_bar_call, flatten_plus_terms(entry$rhs))
  groups <- lapply(bars, function(bar) {
    list(kind = "random-effect", columns = all.vars(strip_parens(bar)[[3L]]))
  })
  groups <- c(groups, lapply(entry$structured, function(term) {
    list(
      kind = if (identical(term$type, "phylo")) "phylogenetic" else term$type,
      columns = if (identical(term$type, "phylo_interaction")) {
        c(term$group1, term$group2)
      } else {
        term$group
      }
    )
  }))
  used <- intersect(
    unlist(lapply(groups, `[[`, "columns"), use.names = FALSE), names(newdata)
  )
  if (length(used) == 0L) {
    return(invisible(NULL))
  }
  # The native exemption for a column that is also a predictor reads the
  # fixed-effect terms, so rebuild those that use one of these columns.
  terms <- list()
  for (one in object$formula$entries) {
    fixed <- stats::reformulate(deparse1(drm_strip_structured_terms(one$rhs)))
    if (any(used %in% all.vars(fixed))) {
      terms[[one$dpar]] <- stats::terms(
        stats::model.frame(fixed, data = object$data)
      )
    }
  }
  newdata <- newdata[setdiff(names(newdata), drm_newdata_covariate_columns(
    list(model = list(terms = terms)), newdata, entry$dpar
  ))]
  for (group in groups) {
    for (column in group$columns) {
      fitted <- unique(drm_id_labels(object$data[[column]]))
      drm_abort_unknown_group_levels(
        newdata, column, fitted[!is.na(fitted)], group$kind
      )
    }
  }
  invisible(NULL)
}

# Rebuild a fixed-effect linear predictor from the retained formula, training
# data, and coefficient block.  This is exact for a fixed-effect stored fit and
# is also the population-level (`RE = 0`) newdata contract.
drm_julia_predict_fixed_eta <- function(object, dpar, data, context) {
  entry <- drm_julia_predict_entry(object, dpar)
  if (formula_contains_call(entry$rhs, "offset")) {
    cli::cli_abort(
      "{.fn predict} cannot reconstruct {.code {dpar}} with an offset on this Julia bridge payload."
    )
  }
  if (identical(context, "newdata")) {
    drm_julia_check_newdata_group_levels(object, data, entry)
  }
  X <- drm_julia_predict_design(object, entry, data)
  if (anyNA(X) || any(!is.finite(X))) {
    cli::cli_abort(
      "{.fn predict} requires finite, non-missing predictors for Julia-engine prediction."
    )
  }
  beta <- object$coefficients[[dpar]]
  # RETIRED 2026-09-03 (N1, design 258 section 7.4): every route that reaches
  # `new_drmTMB_julia()` now carries base-R coefficient spelling by
  # construction -- the base bridge, structured (relmat/animal/spatial), and
  # bivariate-known-structured payload builders all send `coef_labels`
  # (section 7) and are fail-closed-checked against base-R names at fit time
  # (section 7.3); the joint route (`drm_julia_joint_result()`) builds its own
  # `beta` names directly from R's `colnames(model.matrix(...))` and never
  # goes through DRM.jl's synthetic spelling at all; the cross-family route
  # has its own dedicated `predict.drmTMB_julia_xfam()` method and never
  # reaches this function. There is no longer a route whose `beta` names can
  # be DRM.jl's raw synthetic spelling (`" & "`-joined interactions, `": "`-
  # joined factor levels) by the time predict() runs, so the punctuation
  # rewrite this comment used to guard is deleted -- no `gsub()` remains
  # anywhere in this file.
  common <- intersect(colnames(X), names(beta))
  if (length(common) != length(beta) || length(common) != ncol(X)) {
    cli::cli_abort(c(
      "{.fn predict} could not align the {.arg {context}} design with the fitted {.code {dpar}} coefficients.",
      i = "{.arg {context}} must use the same predictors as the fitted model."
    ))
  }
  list(entry = entry, eta = as.numeric(X[, common, drop = FALSE] %*% beta[common]))
}

drm_julia_predict_check_dpar <- function(object, dpar) {
  if (dpar %in% c("mu1", "mu2") && !is.null(object$families)) {
    return(invisible(dpar))
  }
  tryCatch(
    drm_dpar_link(object, dpar),
    error = function(cnd) cli::cli_abort(
      "{.fn predict} has no canonical prediction link for Julia-engine {.code {dpar}}; this is not a retained fixed-effect distributional parameter."
    )
  )
}

# Mean inverse-link for a DRM.jl cross-family axis tag. Mirrors the links the
# bridge enforces for each family (see `drm_julia_xfam_family_tag`).
drm_julia_tag_linkinv <- function(tag) {
  switch(
    tag,
    gaussian = stats::gaussian()$linkinv,
    poisson = stats::poisson()$linkinv,
    nbinom2 = stats::poisson()$linkinv,
    gamma = stats::poisson()$linkinv,
    binomial = stats::binomial()$linkinv,
    beta = stats::binomial()$linkinv,
    cli::cli_abort(
      "{.fn predict} has no response-scale inverse link for cross-family axis {.val {tag}} yet; use {.code type = \"link\"}."
    )
  )
}

# ---- predict(type = "quantile") through the bridge (drmTMB#1198) -----------
#
# NO NEW STATISTICS. This hands the fit to the SAME native
# `drm_predict_quantile()` (R/distributional-outputs.R) that `engine = "tmb"`
# uses, so the `prob` validation, the per-family {d,p,q} registry
# (R/family-dpq.R), the percentage column labels, and the
# `calibrated`/`prob`/`label` attributes keep ONE source of truth. Only the
# per-row distributional parameters differ, and those come from this file's own
# `predict.drmTMB_julia()` reconstruction -- so a bridge quantile inherits the
# bridge's prediction scope (population-level for `newdata`, the earned
# conditional routes for stored rows), not a second, parallel one.
#
# Two bridge-side adjustments make that reuse possible:
#
#   1. DISPATCH. The native chain calls three generics: `fitted_distribution()`,
#      `predict_parameters()`, and `predict()`. A `drmTMB_julia` object has a
#      method for the last only, so the first two would abort with "no
#      applicable method". Appending "drmTMB" to the class for the duration of
#      this call resolves those two to their native methods -- which read
#      nothing but `object$model$model_type`, `names(object$coefficients)`, and
#      whatever `predict()` returns -- while `predict()` still resolves to
#      `predict.drmTMB_julia()` because that method is more specific. The
#      extended class is local to this call and never reaches the user object.
#   2. `trials`. `fitted_distribution_params()` reads `object$model$trials` for
#      binomial / beta_binomial FITTED rows. The native engine stores it when
#      it prepares the response; `new_drmTMB_julia()` does not (DRM.jl ships
#      trials as per-row bridge context, not a dpar). It is rebuilt below from
#      the retained response label and training data with the native
#      `prepare_binomial_response()` / `prepare_betabinomial_response()` rule --
#      the same "reconstruct from the retained formula + data" move
#      `drm_julia_predict_fixed_eta()` already makes for the design matrix. NO
#      DRM.jl change is involved. `newdata` rows carry their own `trials`
#      column on both engines (native `drm_newdata_trials()`), unchanged here.
drm_julia_predict_quantile <- function(object, newdata, dpar, prob) {
  drm_julia_quantile_refuse_meta_v(object)
  object <- drm_julia_reconstruct_trials(object, newdata)
  class(object) <- c(class(object), "drmTMB")
  drm_predict_quantile(object, newdata = newdata, dpar = dpar, prob = prob)
}

# THE ONE MEASURED HAZARD OF THE REUSE ABOVE, fenced (drmTMB#1198).
# A gaussian quantile is taken at the TOTAL observation SD
# `sqrt(V_known + sigma^2)` (`drm_gaussian_obs_sigma()`, R/family-dpq.R), and
# `fitted_distribution_params()` reads `V_known` from `known_v_diag()`, i.e.
# from `object$model$V_known_diag` / `$V_known`. A Julia-bridge fit retains
# NEITHER, so `known_v_diag()` returns NULL, `V_known` silently becomes 0, and
# a `meta_V()` fit's quantiles would come back too narrow -- WITHOUT any error.
# Measured on the Workflow G meta cell (2026-09-05, n = 200, DRM.jl 430ef64cc):
# 3.485e-01 absolute on stored rows and 2.731e-01 on newdata rows against
# `engine = "tmb"`, versus <= 5e-11 for every non-meta family. Refuse instead:
# a wrong interval the user cannot see is worse than a named boundary.
# Reconstructing V_known from the retained formula is a separate change with
# its own receipt, not this leaf's.
drm_julia_has_meta_v <- function(object) {
  entries <- object$formula$entries
  length(entries) > 0L && any(vapply(
    entries,
    function(entry) {
      formula_contains_call(entry$rhs, "meta_V") ||
        formula_contains_call(entry$rhs, "meta_known_V")
    },
    logical(1L)
  ))
}

drm_julia_quantile_refuse_meta_v <- function(object) {
  if (!drm_julia_has_meta_v(object)) {
    return(invisible(FALSE))
  }
  cli::cli_abort(c(
    "{.code predict(type = \"quantile\")} is not available for a {.fn meta_V} fit through {.code engine = \"julia\"}.",
    "x" = "A Julia-bridge fit does not retain the per-row known sampling variance, so its quantiles would silently use {.code sigma} alone and be too narrow.",
    i = "Use {.code engine = \"tmb\"} for meta-analysis quantiles; {.code type = \"response\"} and {.code type = \"link\"} on this fit are unaffected."
  ))
}

# Rebuild `object$model$trials` for a binomial / beta_binomial bridge fit's
# stored rows. Returns the object unchanged for every other family, for
# `newdata` rows (the native newdata rule owns those), and when a caller-built
# object already carries the slot.
drm_julia_reconstruct_trials <- function(object, newdata) {
  model_type <- object$model$model_type
  if (!model_type %in% c("binomial", "beta_binomial")) {
    return(object)
  }
  if (!is.null(newdata) || !is.null(object$model$trials)) {
    return(object)
  }
  data <- object$data
  if (!is.data.frame(data)) {
    cli::cli_abort(
      "{.fn predict} cannot rebuild the {.val {model_type}} trial denominators: this Julia-engine fit did not retain its training data."
    )
  }
  entry <- drm_julia_predict_entry(object, "mu")
  response <- entry$response
  if (is.null(response) || length(response) != 1L || is.na(response)) {
    cli::cli_abort(
      "{.fn predict} cannot rebuild the {.val {model_type}} trial denominators: this Julia-engine fit did not retain a {.code mu} response."
    )
  }
  response <- as.character(response)
  columns <- drm_julia_expand_response_columns(response)
  missing <- setdiff(columns, names(data))
  if (length(missing) > 0L) {
    cli::cli_abort(
      "{.fn predict} could not find response column{?s} {.val {missing}} in this Julia-engine fit's training data."
    )
  }
  y <- if (length(columns) == 2L) {
    cbind(data[[columns[[1L]]]], data[[columns[[2L]]]])
  } else {
    data[[columns[[1L]]]]
  }
  prepared <- if (identical(model_type, "binomial")) {
    prepare_binomial_response(y, response)
  } else {
    prepare_betabinomial_response(y, response)
  }
  object$model$trials <- prepared$trials
  object
}

# Single-target group-level SD predictions drop the `dpar:` prefix so the
# names are the group levels, matching native `predict.drmTMB()`. Gamma
# animal SD predictions keep `dpar:group`. Marginal simulation matches those
# prefixed names to the fitted animal groups (#1745).
drm_julia_predict_keeps_sd_dpar_prefix <- function(object, entry) {
  if (!identical(object$model$model_type, "gamma") ||
      is.null(entry$lhs) || !is_random_scale_lhs(entry$lhs)) {
    return(FALSE)
  }
  target <- parse_sd_lhs(entry$lhs)
  identical(target$fun, "sd_animal") && identical(target$level, "animal")
}

#' Predict from a Julia-bridge `drmTMB` fit
#'
#' This optional bridge method reconstructs predictions from the retained R
#' formula, fixed-effect coefficient blocks, and training data. It covers a
#' distributional parameter only when that payload and its canonical native link
#' are available; it does not make a general engine-parity claim.
#'
#' With `newdata = NULL`, `predict()` reconstructs a fixed-effect stored-data
#' prediction, except for validated ordinary Gaussian or structured mean
#' payloads. Structured payloads cover Gaussian, Poisson, NB2, Gamma, and
#' Binomial fits whose Julia fitter exports a per-row conditional field.
#' Ordinary Gaussian conditional routes are one scalar intercept or slope, one correlated
#' intercept-and-slope component, or scalar components with distinct grouping
#' variables. It refuses repeated groups, multiple correlated components, wider
#' slopes, and scale random effects. Structured fits without a valid retained
#' conditional field are also refused. With
#' `newdata` supplied, it returns a **population-level
#' fixed-effect** prediction (`RE = 0`) from `X %*% beta`, using the training
#' data to preserve factor contrasts and column order. `type = "link"` returns
#' the linear predictor and `type = "response"` applies the canonical native
#' dpar link.
#'
#' Fresh-data support includes only retained fixed-effect distributional
#' parameters with a recognized native link. Random-effect scale components and
#' other non-dpar coefficient blocks are refused.
#'
#' `type = "quantile"` returns per-row conditional quantiles of the fitted
#' RESPONSE distribution, computed by the SAME native code the `engine = "tmb"`
#' method uses ([predict.drmTMB()] -> `fitted_distribution()`'s `q()`), driven
#' by this fit's own reconstructed distributional parameters. It therefore
#' inherits that method's contract exactly: a matrix with one row per
#' observation and one column per `prob`, columns named as percentages,
#' `attr(., "calibrated") == FALSE` (a distributional plug-in interval at the
#' point estimate, not a calibrated-coverage interval), and the
#' `"spike"`/`"unimplemented"` family status rules. Because the parameters come
#' from this method's own reconstruction, the quantiles are FIXED-EFFECT,
#' population-level for `newdata` rows and carry the same conditional
#' random-effect scope as `type = "response"` for stored rows. For a bivariate
#' `biv_gaussian` fit, `dpar` selects which response's MARGINAL quantile to
#' return (`"mu1"`/`"sigma1"` or `"mu2"`/`"sigma2"`); `rho12` is ignored. A
#' `binomial` or `beta_binomial` `newdata` quantile needs a `trials` column, as
#' it does natively.
#'
#' `type = "quantile"` is REFUSED on a `meta_V()` fit through this engine: a
#' Julia-bridge fit does not retain the per-row known sampling variance, so its
#' gaussian quantiles would silently use `sigma` alone instead of the total
#' observation SD `sqrt(V + sigma^2)`. Use `engine = "tmb"` for meta-analysis
#' quantiles; `type = "response"` and `type = "link"` are unaffected.
#'
#' A legacy cross-family object (`drmTMB_julia_xfam`) is narrower still: only
#' `mu1` and `mu2` are available. Stored and new-data predictions are response
#' means with the shared latent effect fixed at `u = 0`; they are not marginal
#' means. Cross-family covariance, fixed-effect Wald inference, and scale-axis
#' prediction are unavailable because that legacy bridge did not retain the
#' required payload. It has no `type = "quantile"`.
#'
#' @param object A `drmTMB_julia` fit.
#' @param newdata Optional data frame. When supplied, predictions are
#'   population-level (random effects set to zero). If `newdata` includes the
#'   grouping column of an ordinary or structured random effect on the requested
#'   `dpar`, a missing value or a level that is not in the fit is an error; leave
#'   the column out for a population-level prediction. A column that the
#'   fixed-effect terms also use is exempt, as in [predict.drmTMB()]. Only levels
#'   with data are in a Julia-engine fit, so an `animal()` or `relmat()` level
#'   that is in the matrix but has no data is refused here, although
#'   `engine = "tmb"` accepts it.
#' @param dpar Distributional parameter to predict. Defaults to `"mu"`.
#'   For `type = "quantile"` on a bivariate
#'   `biv_gaussian` fit, `dpar` instead selects which response's marginal
#'   quantile to compute.
#' @param type `"response"` (default), `"link"`, or `"quantile"`.
#' @param prob Numeric vector of probabilities in (0, 1), used only when
#'   `type = "quantile"`.
#' @param ... Reserved.
#'
#' @return A numeric vector of predictions, length `nrow(newdata)` when
#'   `newdata` is supplied. For `type = "quantile"`, a numeric matrix with one
#'   row per observation and one column per `prob`, with
#'   `attr(., "calibrated") == FALSE`. Group-level Gamma animal SD
#'   predictions are named `dpar:group`. Other single-target group-level SD
#'   predictions are named by the group level.
#' @export
predict.drmTMB_julia <- function(
  object,
  newdata = NULL,
  dpar = NULL,
  type = c("response", "link", "quantile"),
  prob = c(0.025, 0.5, 0.975),
  ...
) {
  if (...length() > 0L) {
    cli::cli_abort("{.arg ...} is reserved for future options.")
  }
  type <- match.arg(type)
  object <- drm_julia_predict_model_object(object)
  if (is.null(dpar)) {
    # Default to the location parameter like the native engine; the bridge
    # lists blocks in the engine's own order (a hurdle fit starts with "hu").
    dpar <- if ("mu" %in% names(object$coefficients)) {
      "mu"
    } else {
      names(object$coefficients)[[1L]]
    }
  }
  sd_aliases <- drm_julia_lss_dpar_aliases(object)
  sd_target <- if (length(dpar) == 1L && dpar %in% names(sd_aliases)) {
    dpar
  } else {
    NA_character_
  }
  if (!is.na(sd_target)) {
    if (identical(type, "quantile")) {
      cli::cli_abort(
        "Quantile prediction is not defined for random-effect SD target {.val {sd_target}}."
      )
    }
    values <- drm_julia_predict_sd(
      object,
      sd_target,
      newdata = newdata,
      type = type
    )
    if (is.null(newdata)) {
      sd_entries <- Filter(function(entry) {
        !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs)
      }, object$formula$entries)
      target_entry <- Filter(function(entry) {
        identical(
          drm_julia_sd_public_dpar(parse_sd_lhs(entry$lhs)), sd_target
        )
      }, sd_entries)
      if (length(target_entry) == 1L &&
          !drm_julia_predict_keeps_sd_dpar_prefix(
            object, target_entry[[1L]]
          )) {
        prefix <- paste0(sd_target, ":")
        output_names <- names(values)
        if (!is.null(output_names) && all(startsWith(output_names, prefix))) {
          names(values) <- substring(output_names, nchar(prefix) + 1L)
        }
      }
    }
    return(values)
  }
  dpar <- drm_resolve_fitted_dpar_name(dpar, names(object$coefficients))
  drm_julia_predict_check_dpar(object, dpar)
  if (identical(type, "quantile")) {
    return(drm_julia_predict_quantile(
      object,
      newdata = newdata,
      dpar = dpar,
      prob = prob
    ))
  }

  if (!is.null(newdata)) {
    fixed <- drm_julia_predict_fixed_eta(object, dpar, newdata, "newdata")
    eta <- fixed$eta
    if (identical(type, "link")) {
      return(eta)
    }
    return(drm_julia_predict_response(object, dpar, eta))
  }

  entry <- drm_julia_predict_entry(object, dpar)
  payload <- object$conditional_structured
  if (identical(dpar, "mu") && length(entry$structured) > 0L &&
      is.list(payload) && identical(payload$kind, "structured_eta_re_v1")) {
    # Validate the same exported per-row field used by fitted(), then build
    # the link predictor directly to avoid inverting rounded probabilities.
    drm_julia_conditional_structured_fitted(object, object$model$model_type)
    fixed <- drm_julia_predict_fixed_eta(object, dpar, object$data, "stored")
    if (length(payload$eta_re) != length(fixed$eta)) {
      cli::cli_abort("The structured conditional payload does not match the stored prediction rows.")
    }
    eta <- fixed$eta + payload$eta_re
    if (identical(type, "link")) {
      return(eta)
    }
    return(drm_julia_predict_response(object, dpar, eta))
  }
  component_spec <- drm_julia_conditional_gaussian_components_spec(
    object$formula, object$model$model_type
  )
  if (identical(dpar, "sigma") && !is.null(component_spec) &&
      length(component_spec$components) > 1L) {
    # The multi-component Gaussian fitter clamps both the fitted sigma linear
    # predictor and its BLUP path. Validate the same v2 payload before using
    # that stored-scale rule; fresh rows intentionally remain population-level.
    drm_julia_predict_conditional_gaussian_components(object, "mu")
    fixed <- drm_julia_predict_fixed_eta(object, dpar, object$data, "stored")
    eta <- pmax(pmin(fixed$eta, 30), -30)
    if (identical(type, "link")) {
      return(eta)
    }
    return(drm_julia_predict_response(object, dpar, eta))
  }
  conditional <- drm_julia_predict_conditional_gaussian_components(object, dpar)
  if (!is.null(conditional)) {
    fixed <- drm_julia_predict_fixed_eta(object, dpar, object$data, "stored")
    eta <- fixed$eta + conditional$contribution
    if (identical(type, "link")) {
      return(eta)
    }
    return(drm_julia_predict_response(object, dpar, eta))
  }
  if (drm_julia_predict_has_random_effect(entry)) {
    cli::cli_abort(
      "{.fn predict} cannot reconstruct a conditional stored {.code {dpar}} prediction: the Julia bridge did not retain its random-effect payload."
    )
  }
  fixed <- drm_julia_predict_fixed_eta(object, dpar, object$data, "stored")
  if (identical(type, "link")) {
    return(fixed$eta)
  }
  drm_julia_predict_response(object, dpar, fixed$eta)
}

# ---------------------------------------------------------------------------
# Univariate structured (general-covariance) route via engine = "julia".
#
# Routes a univariate `relmat(1 | g)` / `animal(1 | g)` / `spatial(1 | g)` mean
# random intercept to DRM.jl's general-covariance sparse Laplace. Unlike the
# phylo route -- which serializes a tree and lets DRM.jl rebuild the precision --
# these markers carry a USER-SUPPLIED covariance matrix that crosses JuliaCall as
# a plain numeric matrix and is handed to `drm(...)` through the matching keyword:
#
#   relmat(1 | g, K = K)   -> drm(...; K = K)        (relatedness / GRM / kernel)
#   animal(1 | g, A = A)   -> drm(...; A = A)        (additive relationship matrix)
#   spatial(1 | g, coords) -> native fixed-range K -> drm(...; K = K)
#   spatial(1 | g, K = K)  -> drm(...; K = K)        (counts/Gamma: precomputed cov)
#
# DRM.jl uses K / A as supplied. Its public `re_sd` is a multiplier on that
# supplied covariance and equals the marginal group SD only when its diagonal is
# one (no tree-depth SD rescaling applies here). The matrix's rows must be ordered
# as the grouping levels first appear in `data` (DRM.jl's convention); the bridge
# passes `data` unreordered, so no row permutation is applied.
#
# Supported families are exactly DRM.jl's general-covariance set: Gaussian,
# Poisson, NB2, and Gamma, plus Binomial `relmat()` intercept SDs and
# animal-intercept/slope SDs, including Binomial animal SD models from pedigree
# input. Beta has no general-covariance route. Binomial's other general-
# covariance models are rejected. `Q` (precision) and
# mesh marker forms are rejected; animal `Ainv` is admitted for the Poisson
# intercept and the explicitly supported Binomial intercept, slope, q2, and
# animal-plus-IID SD routes.
# ---------------------------------------------------------------------------

# Families that route through the Julia engine with a general-covariance
# structured term (relmat / animal / spatial). The registry lists the general
# family set. Binomial's narrow relmat-SD exception is formula-gated below;
# it does not admit other Binomial or Beta structured fits.
drm_julia_structured_families <- function() {
  drm_julia_registry_families("structured")
}

# Structured-marker types this route marshals. Excludes "phylo" (its own
# tree-serializing route) and "phylo_interaction" (Kronecker pair precision, no
# single-matrix bridge form yet).
drm_julia_structured_marker_types <- function() {
  c("relmat", "animal", "spatial")
}

# TRUE when any formula entry carries a relmat / animal / spatial structured term.
drm_julia_has_structured_term <- function(formula) {
  length(drm_julia_collect_structured_terms(formula)) > 0L
}

drm_julia_collect_structured_terms <- function(formula) {
  marker_types <- drm_julia_structured_marker_types()
  unlist(
    lapply(formula$entries, function(entry) {
      Filter(
        function(term) term$type %in% marker_types,
        entry$structured
      )
    }),
    recursive = FALSE
  )
}

drmTMB_julia_biv_known_structured_bridge <- function(
  formula,
  family,
  data,
  env,
  weights_missing,
  control,
  impute,
  missing,
  REML = FALSE,
  call
) {
  if (!isTRUE(weights_missing)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models do not support {.arg weights} yet.",
      i = "Use native {.code engine = \"tmb\"} for weighted structured fits until the bridge has a weights payload."
    ))
  }
  if (!is.null(impute)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models do not support {.arg impute} yet.",
      i = "Use native {.code engine = \"tmb\"} for structured imputation workflows until the bridge has an imputation payload."
    ))
  }
  family_type <- drm_julia_bridge_family_type(family)
  missing_control <- drm_parse_missing_control(missing)
  if (
    !identical(missing_control$predictor, "fail") ||
      !identical(missing_control$response, "drop")
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models require complete responses and predictors.",
      i = "Use {.code missing = miss_control(response = \"drop\", predictor = \"fail\")}, or use native {.code engine = \"tmb\"} for missing-data routes."
    ))
  }
  # The control gate above accepts the default drop policy. It does not look
  # at the data, so NA rows used to reach Julia (#1454). This route does not
  # subset the shared covariance, so incomplete rows are refused.
  drm_julia_require_complete_rows(
    data,
    formula,
    "bivariate q2 structured models"
  )
  if (!drm_julia_default_control(control)) {
    drm_julia_abort_nondefault_control(
      route = "bivariate q2 structured models",
      advice = "Use the native {.code engine = \"tmb\"} path for TMB optimizer, storage, sparse, or aggregation controls.",
      control = control
    )
  }

  # The caller (`drmTMB_julia_bridge()`) has already refused `REML = TRUE` for
  # every q2 structured provider outside `drm_julia_biv_q2_reml_providers()`,
  # so `REML` reaching here TRUE means DRM.jl's `fit_coevolution_q2_reml` route
  # is the intended target. `new_drmTMB_julia()` still cross-checks the label
  # against the engine's own `estim_method` before the fit is called REML.
  reml_effective <- isTRUE(REML) && drm_julia_biv_q2_reml_supported(formula)
  # Incomplete rows were refused above (#1454), so the rows sent are the rows
  # the K / A matrix is aligned to (#1512); no row drop is needed here.
  payload <- drm_julia_biv_known_structured_payload(
    formula = formula,
    family_type = family_type,
    data = data,
    env = env,
    method = if (reml_effective) "REML" else "ML"
  )
  result <- drm_julia_call_structured(
    formula = payload$formula,
    family = "biv_gaussian",
    data = payload$data,
    matrix = payload$matrix,
    kwarg = payload$kwarg,
    options = payload$options,
    matrix_labels = payload$matrix_labels,
    structured_group = payload$structured_group
  )
  new_drmTMB_julia(
    result = result,
    call = call,
    formula = formula,
    family = family,
    data = data,
    family_type = family_type,
    structured_sd_scales = payload$structured_sd_scales,
    bridge_payload = payload,
    requested_REML = isTRUE(REML),
    effective_REML = reml_effective
  )
}

drm_julia_biv_known_structured_payload <- function(
  formula,
  family_type,
  data,
  env,
  method = "ML"
) {
  # #1454: the bridge's miss_control gate does not look at the rows. Refuse
  # here as well so a direct payload call cannot forward NA responses.
  drm_julia_require_complete_rows(
    data,
    formula,
    "bivariate q2 structured models"
  )
  if (!identical(family_type, "biv_gaussian")) {
    cli::cli_abort(
      "{.code engine = \"julia\"} bivariate q2 structured payloads require {.fn biv_gaussian}."
    )
  }
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 2L) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models require matching structured terms in {.code mu1} and {.code mu2}.",
      i = "Use matching {.code relmat(1 | p | group, K = K)} or {.code animal(1 | p | group, A = A)} terms in both location formulas, or use native {.code engine = \"tmb\"}."
    ))
  }
  dpars <- vapply(terms, `[[`, character(1L), "dpar")
  if (!setequal(dpars, c("mu1", "mu2"))) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models route only {.code mu1}/{.code mu2} terms.",
      x = "Structured axes supplied: {.val {dpars}}.",
      i = "Use native {.code engine = \"tmb\"} for q4, scale-side, or partial structured layouts."
    ))
  }
  type <- unique(vapply(terms, `[[`, character(1L), "type"))
  if (length(type) != 1L) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires the q2 structured terms on {.code mu1} and {.code mu2} to use the same marker type."
    )
  }
  if (!type %in% c("relmat", "animal", "spatial")) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models route only {.fn relmat}, {.fn animal}, or fixed-covariance {.fn spatial}.",
      i = "Use the existing {.fn phylo} bivariate bridge route for q2 phylogenetic fits."
    ))
  }
  if (
    !all(vapply(
      terms,
      function(term) identical(term$coef_names, "(Intercept)"),
      logical(1L)
    ))
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models support only intercept markers.",
      i = "Use syntax such as {.code relmat(1 | p | group, K = K)} in both location formulas."
    ))
  }
  groups <- vapply(terms, `[[`, character(1L), "group")
  objects <- vapply(terms, `[[`, character(1L), "object")
  structures <- vapply(terms, `[[`, character(1L), "structure")
  blocks <- vapply(
    terms,
    function(term) {
      block <- term$covariance_label
      if (is.null(block) || !nzchar(block)) {
        return(NA_character_)
      }
      block
    },
    character(1L)
  )
  if (length(unique(groups)) != 1L) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires q2 structured terms on {.code mu1} and {.code mu2} to share one grouping variable."
    )
  }
  if (length(unique(objects)) != 1L || length(unique(structures)) != 1L) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires q2 structured terms on {.code mu1} and {.code mu2} to share one matrix object and matrix slot."
    )
  }
  if (!(all(is.na(blocks)) || length(unique(blocks)) == 1L)) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires q2 structured terms on {.code mu1} and {.code mu2} to share one covariance-block label."
    )
  }
  if (!groups[[1L]] %in% names(data)) {
    cli::cli_abort(
      "Structured grouping variable {.field {groups[[1L]]}} was not found in {.arg data}."
    )
  }
  scale_entries <- Filter(
    function(entry) entry$dpar %in% c("sigma1", "sigma2", "rho12"),
    formula$entries
  )
  if (
    length(scale_entries) > 0L &&
      !all(vapply(
        scale_entries,
        function(entry) drm_julia_is_intercept_rhs(entry$rhs),
        logical(1L)
      ))
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} bivariate q2 structured models require {.code sigma1 ~ 1}, {.code sigma2 ~ 1}, and {.code rho12 ~ 1}.",
      i = "Use native {.code engine = \"tmb\"} for predictor-dependent residual scale or residual correlation."
    ))
  }

  term <- terms[[1L]]
  resolved <- drm_julia_structured_matrix(
    term = term,
    family_type = family_type,
    env = env,
    data = data
  )
  formula_spec <- drm_julia_formula_spec(formula)
  matrix <- resolved$matrix
  kwarg <- resolved$kwarg
  matrix_labels <- resolved$labels
  if (identical(type, "spatial")) {
    matrix_labels <- NULL
    native_spatial <- drm_spatial_coords_precision(
      matrix,
      site = data[[groups[[1L]]]],
      group = groups[[1L]]
    )
    matrix <- solve(as.matrix(native_spatial$precision))
    kwarg <- "K"
    formula_spec$mu1 <- sub(
      "spatial(",
      "relmat(",
      formula_spec$mu1,
      fixed = TRUE
    )
    formula_spec$mu2 <- sub(
      "spatial(",
      "relmat(",
      formula_spec$mu2,
      fixed = TRUE
    )
  }
  labels <- vapply(terms, `[[`, character(1L), "label")
  data_out <- drm_julia_bridge_data(data, formula)
  # Design 258 S7, widened to this route (N1, 2026-09-03): the SAME producer
  # labels mu1/mu2/sigma1/sigma2/rho12 from `formula$entries` and, for this
  # route's shape (matching relmat/animal/spatial terms on mu1 and mu2), the
  # 2x2 `phylocov` block DRM.jl also reports (see the producer body for the
  # empirical evidence).
  coef_labels <- drm_julia_bridge_payload_coef_labels(
    formula = formula,
    data = data_out,
    env = env,
    family_type = family_type
  )
  options <- list(g_tol = 1e-4)
  # `method = "REML"` crosses through `DRM.drm_bridge()`'s `options[:method]`
  # hook (DRM.jl src/bridge.jl `_bridge_fit`) and selects
  # `fit_coevolution_q2_reml` inside `_fit_bivariate_q2_structured()`. The
  # default "ML" leaves this payload byte-identical to the parity-tested
  # baseline.
  if (identical(method, "REML")) {
    options$method <- "REML"
  }
  if (length(coef_labels) > 0L) {
    # Wire form only, same reasoning as the base bridge: a list of single
    # strings so JuliaCall never unboxes a length-1 vector to a scalar String.
    options$coef_labels <- lapply(coef_labels, as.list)
  }
  list(
    formula = formula_spec,
    data = data_out,
    coef_labels = coef_labels,
    matrix = matrix,
    kwarg = kwarg,
    matrix_labels = matrix_labels,
    structured_group = if (is.null(matrix_labels)) NULL else groups[[1L]],
    options = options,
    row_order = NULL,
    structured_sd_scales = stats::setNames(rep(1, length(labels)), labels),
    bivariate = TRUE,
    bivariate_dimension = "q2",
    structured_type = type,
    covariance_label = if (all(is.na(blocks))) NA_character_ else blocks[[1L]]
  )
}

drmTMB_julia_structured_bridge <- function(
  formula,
  family,
  data,
  env,
  weights_missing,
  control,
  impute,
  missing,
  REML = FALSE,
  call
) {
  if (!isTRUE(weights_missing)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} structured models do not support {.arg weights} yet.",
      i = "Use native {.code engine = \"tmb\"} for weighted structured fits until the bridge has a weights payload."
    ))
  }
  if (!is.null(impute)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} structured models do not support {.arg impute} yet.",
      i = "Use native {.code engine = \"tmb\"} for structured imputation workflows until the bridge has an imputation payload."
    ))
  }
  family_type <- drm_julia_bridge_family_type(family)
  missing_control <- drm_parse_missing_control(missing)
  if (!drm_julia_missing_supported(missing_control, family_type)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} structured models do not support this {.arg missing} route yet.",
      i = "Supported: {.code response = \"drop\"}, or {.code response = \"include\"} for Gaussian (observed-data fit, tree kept whole). Use {.code engine = \"tmb\"} otherwise."
    ))
  }
  # response = "drop" is the supported default, but this route used to forward
  # data unchanged (#1454). Drop the same complete-case rows as the main
  # bridge. response = "include" still passes the supplied rows through.
  if (identical(missing_control$response, "drop")) {
    data <- drm_julia_drop_structured_missing(data, formula)
  }
  if (identical(family_type, "gaussian")) {
    drm_julia_abort_if_nonfinite_gaussian(formula, data, env)
  }
  if (!drm_julia_default_control(control)) {
    drm_julia_abort_nondefault_control(
      route = "structured models",
      advice = "Use the native {.code engine = \"tmb\"} path for TMB optimizer, storage, sparse, or aggregation controls.",
      control = control
    )
  }

  family_tag <- drm_julia_structured_family_tag(
    family_type, formula, link = family$link
  )
  # Under response = "drop" the incomplete rows were already dropped above by
  # drm_julia_drop_structured_missing() (#1454), which aborts if a grouping level
  # would be lost. The K / A matrix is therefore aligned (#1512) to the levels of
  # the rows actually sent.
  payload <- drm_julia_structured_payload(
    formula = formula,
    family_type = family_type,
    data = data,
    env = env
  )

  payload$family_tag <- family_tag
  result <- drm_julia_call_structured(
    formula = payload$formula,
    family = family_tag,
    data = payload$data,
    matrix = payload$matrix,
    kwarg = payload$kwarg,
    options = payload$options,
    matrix_labels = payload$matrix_labels,
    structured_group = payload$structured_group
  )
  new_drmTMB_julia(
    result = result,
    call = call,
    formula = formula,
    family = family,
    data = data,
    family_type = family_type,
    structured_sd_scales = payload$structured_sd_scales,
    bridge_payload = payload,
    requested_REML = isTRUE(REML),
    effective_REML = FALSE
  )
}

# Gate which families route with a general-covariance structured term. Mirrors
# `drm_julia_family_tag` but for the relmat/animal/spatial set; structured terms
# never appear in a bivariate bridge fit, so only the univariate tags pass.
drm_julia_structured_family_tag <- function(
  family_type, formula = NULL, link = NULL
) {
  structured_families <- drm_julia_structured_families()
  if (family_type %in% structured_families) {
    return(family_type)
  }
  if (identical(family_type, "binomial") && !is.null(link) &&
      link %in% c("probit", "cloglog") && !is.null(formula)) {
    nonlogit_routes <- list(
      drm_julia_binomial_animal_sd_intercept_route_admitted,
      drm_julia_binomial_animal_iid_sd_route_admitted,
      drm_julia_binomial_animal_sd_slope_route_admitted,
      drm_julia_binomial_animal_q2_sd_route_admitted,
      drm_julia_binomial_relmat_sd_route_admitted,
      drm_julia_binomial_relmat_iid_sd_route_admitted,
      drm_julia_binomial_spatial_sd_route_admitted,
      drm_julia_binomial_phylo_interaction_sd_route_admitted
    )
    if (any(vapply(nonlogit_routes, function(admit) admit(formula),
                    logical(1L)))) {
      return(paste0("binomial_", link))
    }
  }
  if (identical(family_type, "tweedie") && !is.null(formula) &&
      drm_julia_tweedie_relmat_sd_route_admitted(formula)) {
    return(family_type)
  }
  if (identical(family_type, "binomial") && !is.null(formula) &&
      (drm_julia_binomial_animal_sd_intercept_route_admitted(formula) ||
       drm_julia_binomial_animal_iid_sd_route_admitted(formula) ||
       drm_julia_binomial_animal_sd_slope_route_admitted(formula) ||
       drm_julia_binomial_animal_q2_sd_route_admitted(formula) ||
       drm_julia_binomial_relmat_sd_route_admitted(formula) ||
       drm_julia_binomial_relmat_iid_sd_route_admitted(formula) ||
       drm_julia_binomial_spatial_sd_route_admitted(formula) ||
       drm_julia_binomial_phylo_interaction_sd_route_admitted(formula))) {
    return(family_type)
  }
  cli::cli_abort(c(
    "{.code engine = \"julia\"} routes general-covariance structured terms for Gaussian, Poisson, NB2, and Gamma, plus explicitly admitted Binomial animal, related-matrix, fixed-coordinate spatial, and phylogenetic-interaction SD models.",
    i = "Use {.code engine = \"tmb\"} for other {.val {family_type}} structured combinations."
  ))
}

# Validate the single structured term and marshal its user-supplied matrix.
# Returns the DRM.jl formula spec (marker matrix kwarg stripped), the column
# table, the numeric matrix, the `drm()` keyword it maps to ("K" / "A" /
# "Ainv" / "coords"), the structured SD scale (always 1 here), and options.
drm_julia_structured_payload <- function(formula, family_type, data, env) {
  terms <- drm_julia_collect_structured_terms(formula)
  if (length(terms) != 1L) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} currently supports one {.fn relmat} / {.fn animal} / {.fn spatial} structured term.",
      i = "Use native {.code engine = \"tmb\"} for multiple structured terms."
    ))
  }
  term <- terms[[1L]]

  binomial_animal_slope <- identical(family_type, "binomial") &&
    drm_julia_binomial_animal_sd_slope_route_admitted(formula)
  binomial_animal_q2_sd <- identical(family_type, "binomial") &&
    drm_julia_binomial_animal_q2_sd_route_admitted(formula)
  binomial_animal_iid_slope <- identical(family_type, "binomial") &&
    drm_julia_binomial_animal_iid_sd_route_admitted(formula) &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  poisson_animal_slope <- identical(family_type, "poisson") &&
    drm_julia_poisson_animal_sd_slope_route_admitted(formula)
  nbinom2_animal_slope <- identical(family_type, "nbinom2") &&
    drm_julia_nbinom2_animal_sd_slope_route_admitted(formula)
  poisson_relmat_slope <- identical(family_type, "poisson") &&
    drm_julia_poisson_relmat_sd_slope_route_admitted(formula)
  gaussian_animal_slope <- identical(family_type, "gaussian") &&
    drm_julia_gaussian_animal_sd_slope_route_admitted(formula)
  gaussian_relmat_slope <- identical(family_type, "gaussian") &&
    drm_julia_gaussian_relmat_sd_slope_route_admitted(formula)
  gaussian_spatial_slope <- identical(family_type, "gaussian") &&
    drm_julia_gaussian_spatial_sd_slope_route_admitted(formula)
  gamma_animal_slope <- identical(family_type, "gamma") &&
    drm_julia_gamma_animal_sd_slope_route_admitted(formula, family_type)
  gamma_relmat_slope <- identical(family_type, "gamma") &&
    drm_julia_gamma_relmat_sd_slope_route_admitted(formula)
  gamma_spatial_slope <- identical(family_type, "gamma") &&
    drm_julia_gamma_spatial_sd_slope_route_admitted(formula)
  nbinom2_relmat_slope <- identical(family_type, "nbinom2") &&
    drm_julia_nbinom2_relmat_sd_slope_route_admitted(formula)
  nbinom2_spatial_slope <- identical(family_type, "nbinom2") &&
    drm_julia_nbinom2_spatial_sd_slope_route_admitted(formula)
  gamma_animal_intercept_slope <- gamma_animal_slope &&
    length(term$coef_names) == 2L && "(Intercept)" %in% term$coef_names
  binomial_relmat_sd <- identical(family_type, "binomial") &&
    (drm_julia_binomial_relmat_sd_route_admitted(formula) ||
       drm_julia_binomial_relmat_iid_sd_route_admitted(formula))
  binomial_relmat_slope <- binomial_relmat_sd &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  binomial_spatial_sd <- identical(family_type, "binomial") &&
    drm_julia_binomial_spatial_sd_route_admitted(formula)
  binomial_spatial_slope <- binomial_spatial_sd &&
    length(term$coef_names) == 1L &&
    !identical(term$coef_names, "(Intercept)")
  tweedie_relmat_sd <- identical(family_type, "tweedie") &&
    drm_julia_tweedie_relmat_sd_route_admitted(formula)
  spatial_intercept_sd <- family_type %in% c(
    "gaussian", "poisson", "nbinom2", "gamma"
  ) && drm_julia_spatial_sd_intercept_route_admitted(formula)
  supported_coefficient <- identical(term$coef_names, "(Intercept)") ||
    ((binomial_relmat_slope || binomial_spatial_slope || binomial_animal_slope ||
      binomial_animal_iid_slope ||
      poisson_animal_slope || nbinom2_animal_slope || poisson_relmat_slope ||
      gaussian_animal_slope || gaussian_relmat_slope ||
      gaussian_spatial_slope || gamma_animal_slope || gamma_relmat_slope ||
      gamma_spatial_slope || nbinom2_relmat_slope || nbinom2_spatial_slope) &&
       length(term$coef_names) == 1L) ||
    gamma_animal_intercept_slope ||
    (binomial_animal_q2_sd && length(term$coef_names) == 2L &&
       "(Intercept)" %in% term$coef_names)
  if (!identical(term$dpar, "mu") || !supported_coefficient ||
      ((binomial_animal_slope || binomial_animal_iid_slope ||
        binomial_animal_q2_sd ||
        poisson_animal_slope || nbinom2_animal_slope || gamma_animal_slope ||
        gaussian_animal_slope) &&
         !identical(term$type, "animal")) ||
      ((binomial_relmat_sd || tweedie_relmat_sd || poisson_relmat_slope ||
        gaussian_relmat_slope || gamma_relmat_slope || nbinom2_relmat_slope) &&
         !identical(term$type, "relmat")) ||
      ((binomial_spatial_sd || gaussian_spatial_slope || gamma_spatial_slope ||
        nbinom2_spatial_slope || spatial_intercept_sd) &&
         !identical(term$type, "spatial"))) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} supports structured {.code mu} intercepts and explicitly admitted animal-, relmat-, or fixed-coordinate spatial-slope SD routes.",
      i = "The direct-SD exceptions include a Poisson or Binomial animal slope (Binomial may pair it with one IID intercept), Binomial relmat or fixed-coordinate spatial intercept and slope-only terms, and a Gamma animal slope or intercept-plus-slope pair with coefficient-specific SD targets and fixed {.code sigma ~ 1}; use native {.code engine = \"tmb\"} for other structured slopes or direct-SD combinations."
    ))
  }
  sigma_entries <- Filter(
    function(entry) identical(entry$dpar, "sigma"),
    formula$entries
  )
  if (
    length(sigma_entries) > 0L &&
      !all(vapply(
        sigma_entries,
        function(entry) drm_julia_is_intercept_rhs(entry$rhs),
        logical(1L)
      ))
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} uses DRM.jl's general-covariance sparse route, which currently requires {.code sigma ~ 1}.",
      i = "Use native {.code engine = \"tmb\"} for structured models with predictor-dependent residual scale."
    ))
  }
  if (tweedie_relmat_sd) {
    nu_entries <- Filter(
      function(entry) identical(entry$dpar, "nu"),
      formula$entries
    )
    if (length(nu_entries) != 1L ||
        !drm_julia_is_intercept_rhs(nu_entries[[1L]]$rhs)) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} Tweedie relmat SD regression requires fixed {.code nu ~ 1}.",
        i = "Use native {.code engine = \"tmb\"} for predictor-dependent Tweedie power with a related-matrix random effect."
      ))
    }
  }
  if (!term$group %in% names(data)) {
    cli::cli_abort(
      "Structured grouping variable {.field {term$group}} was not found in {.arg data}."
    )
  }

  resolved <- drm_julia_structured_matrix(
    term = term,
    family_type = family_type,
    env = env,
    data = data,
    spatial_sd_admitted = spatial_intercept_sd
  )
  if (identical(resolved$kwarg, "Ainv")) {
    poisson_intercept <- identical(family_type, "poisson") &&
      identical(term$type, "animal") &&
      identical(term$coef_names, "(Intercept)") &&
      length(Filter(function(entry) startsWith(entry$dpar, "sd_"),
                    formula$entries)) == 1L
    poisson_animal_slope <- identical(family_type, "poisson") &&
      drm_julia_poisson_animal_sd_slope_route_admitted(formula)
    binomial_intercept <- identical(family_type, "binomial") &&
      drm_julia_binomial_animal_sd_intercept_route_admitted(formula)
    binomial_animal_slope <- identical(family_type, "binomial") &&
      drm_julia_binomial_animal_sd_slope_route_admitted(formula)
    binomial_animal_q2 <- identical(family_type, "binomial") &&
      drm_julia_binomial_animal_q2_sd_route_admitted(formula)
    binomial_animal_iid <- identical(family_type, "binomial") &&
      drm_julia_binomial_animal_iid_sd_route_admitted(formula)
    if (!poisson_intercept && !poisson_animal_slope && !binomial_intercept &&
        !binomial_animal_slope &&
        !binomial_animal_q2 && !binomial_animal_iid) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} admits animal {.arg Ainv} only for supported Poisson or Binomial animal SD regression routes.",
        i = "Use {.code animal(1 | group, Ainv = Q)} or {.code animal(0 + x | group, Ainv = Q)} with a matching admitted animal SD formula, or use {.code engine = \"tmb\"} for other precision-matrix routes."
      ))
    }
  }
  formula_spec <- drm_julia_formula_spec(formula)
  if (binomial_animal_q2_sd && !is.null(term$covariance_label)) {
    # Here the block label requests a free intercept-slope correlation; without
    # it DRM.jl fits independent fields (DRModels.jl#1401). Other routes still
    # drop the label.
    mu_entry <- Filter(
      function(entry) identical(entry$dpar, "mu"), formula$entries
    )[[1L]]
    formula_spec[["mu"]] <- drm_julia_formula_entry(
      mu_entry, keep_block_label = TRUE
    )
  }
  matrix <- resolved$matrix
  kwarg <- resolved$kwarg
  matrix_labels <- resolved$labels
  if (identical(term$type, "spatial") &&
      (identical(family_type, "gaussian") || binomial_spatial_sd ||
         gamma_spatial_slope || nbinom2_spatial_slope ||
         spatial_intercept_sd)) {
    matrix_labels <- NULL
    native_spatial <- drm_spatial_coords_precision(
      matrix,
      site = data[[term$group]],
      group = term$group
    )
    matrix <- solve(as.matrix(native_spatial$precision))
    kwarg <- "K"
    formula_spec[[term$dpar]] <- sub(
      "spatial(",
      "relmat(",
      formula_spec[[term$dpar]],
      fixed = TRUE
    )
    if (binomial_spatial_sd || gaussian_spatial_slope || gamma_spatial_slope ||
        nbinom2_spatial_slope || spatial_intercept_sd) {
      spatial_sd_key <- paste0("sd_spatial(", term$group, ")")
      spatial_sd_idx <- match(spatial_sd_key, names(formula_spec))
      if (is.na(spatial_sd_idx)) {
        cli::cli_abort("Could not find the spatial SD formula while preparing the Julia covariance route.")
      }
      formula_spec[[spatial_sd_idx]] <- sub(
        paste0("sd_spatial(", term$group, ")"),
        paste0("sd(", term$group, ", relmat)"),
        formula_spec[[spatial_sd_idx]],
        fixed = TRUE
      )
      names(formula_spec)[[spatial_sd_idx]] <-
        paste0("sd(", term$group, ", relmat)")
    }
  }

  data_out <- drm_julia_bridge_data(data, formula)
  # Design 258 S7, widened to this route (N1, 2026-09-03): the SAME producer
  # the base bridge uses labels mu/sigma from `formula$entries` and, for this
  # route's shape (one relmat/animal/spatial term on `mu`), the `resd` block
  # DRM.jl's general-covariance sparse Laplace also reports (see the producer
  # body for the empirical evidence).
  coef_labels <- drm_julia_bridge_payload_coef_labels(
    formula = formula,
    data = data_out,
    env = env,
    family_type = family_type
  )
  options <- list()
  if (length(coef_labels) > 0L) {
    # Wire form only, same reasoning as the base bridge: a list of single
    # strings so JuliaCall never unboxes a length-1 vector to a scalar String.
    options$coef_labels <- lapply(coef_labels, as.list)
  }

  list(
    formula = formula_spec,
    data = data_out,
    coef_labels = coef_labels,
    matrix = matrix,
    kwarg = kwarg,
    matrix_labels = matrix_labels,
    structured_group = if (is.null(matrix_labels)) NULL else term$group,
    options = options,
    structured_sd_scales = stats::setNames(1, term$label)
  )
}

# Resolve a structured term's user-supplied matrix to the (numeric matrix,
# `drm()` keyword) pair the Julia bridge needs. The parser stores the marker's
# matrix slot as `structure` (the keyword the USER wrote: "K"/"Q"/"A"/"Ainv"/
# "coords"/"mesh") and `object` (the symbol to look up in `env`). Only the slots
# DRM.jl's `drm()` consumes for these routes are accepted; precision ("Q"),
# mesh forms are rejected with a pointer to `engine="tmb"`. Pedigrees are
# converted to additive relationship covariance and subset to observed groups.
# Animal `Ainv` is separately gated to the family-specific routes that consume it.
drm_julia_structured_matrix <- function(
  term, family_type, env, data, spatial_sd_admitted = FALSE
) {
  type <- term$type
  slot <- term$structure
  obj_name <- term$object

  if (identical(type, "relmat")) {
    if (!identical(slot, "K")) {
      drm_julia_structured_reject_slot(type, slot, "K", "covariance")
    }
    kwarg <- "K"
  } else if (identical(type, "animal")) {
    if (!slot %in% c("A", "Ainv", "pedigree")) {
      drm_julia_structured_reject_slot(type, slot, "A", "relatedness")
    }
    kwarg <- if (identical(slot, "pedigree")) "A" else slot
  } else {
    # spatial: native drmTMB fixes the coordinate-spatial range at the median
    # positive distance. The bridge preserves that target by converting Gaussian
    # spatial coords to a fixed covariance K in `drm_julia_structured_payload`.
    # Non-Gaussian spatial has no native-compatible bridge form here; pass a
    # precomputed spatial covariance through `relmat(1 | g, K = K)` instead.
    gamma_spatial_slope_term <- family_type %in% c("gamma", "nbinom2") &&
      !identical(term$coef_names, "(Intercept)")
    # Batch 32: Poisson, NB2 and Gamma coordinate spatial INTERCEPT with its
    # matching direct-SD formula (decided by the payload's admission gate).
    count_spatial_intercept_term <- isTRUE(spatial_sd_admitted) &&
      family_type %in% c("poisson", "nbinom2", "gamma") &&
      identical(term$coef_names, "(Intercept)")
    if (!family_type %in% c("gaussian", "biv_gaussian", "binomial") &&
        !gamma_spatial_slope_term && !count_spatial_intercept_term) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} routes {.fn spatial} only for Gaussian or explicitly admitted Binomial coordinate models.",
        i = "For a {.val {family_type}} spatial model, pass a precomputed covariance as {.code relmat(1 | {term$group}, K = K)}, or use {.code engine = \"tmb\"}."
      ))
    }
    if (!identical(slot, "coords")) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} Gaussian {.fn spatial} models require {.arg coords}.",
        x = "Got {.code spatial(1 | {term$group}, {slot} = ...)}.",
        i = "Use {.code spatial(1 | {term$group}, coords = coords)}; {.arg mesh} is not wired into the bridge yet."
      ))
    }
    kwarg <- "coords"
  }

  value <- get(obj_name, envir = env, inherits = TRUE)
  if (identical(type, "animal") && identical(slot, "pedigree")) {
    value <- drm_pedigree_additive_relationship(value, object = obj_name)
  }
  if (!is.matrix(value) && !is.data.frame(value)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} could not marshal {.fn {type}} {.arg {slot}} object {.val {obj_name}}.",
      x = "Expected a numeric matrix or data frame, got {.cls {class(value)}}.",
      i = "Sparse precision objects and meshes are not marshalled by this route. Pedigree input is converted only for supported animal SD routes."
    ))
  }
  matrix <- drm_julia_as_matrix(value)
  if (identical(kwarg, "coords") && !is.null(rownames(as.matrix(value)))) {
    # Measured 2026-11-02 (drmTMB batch 22): stripping the coordinate rownames
    # made drm_spatial_coords_precision() treat the rows as already in
    # first-seen group order, so named coords listed in any other order paired
    # the wrong kernel rows with groups on the Julia side (logLik gap 24 on a
    # shuffled Gaussian spatial slope fixture). Keep the rownames so the
    # native by-name reordering applies.
    rownames(matrix) <- rownames(as.matrix(value))
  }
  labels <- NULL
  if (!all(is.finite(matrix))) {
    cli::cli_abort(
      "{.code engine = \"julia\"} requires finite values in the {.fn {type}} {.arg {slot}} matrix."
    )
  }
  if (!identical(kwarg, "coords") && nrow(matrix) == ncol(matrix)) {
    # DRModels.jl pairs row i of K / A with the i-th group in first-appearance
    # order and never sees names, so align by name here (drmTMB#1512).
    aligned <- drm_julia_align_structured_matrix(
      matrix = matrix,
      dimnames = dimnames(as.matrix(value)),
      group = data[[term$group]],
      type = type,
      slot = slot
    )
    matrix <- aligned$matrix
    labels <- aligned$labels
  }
  if (identical(kwarg, "coords")) {
    if (ncol(matrix) < 1L) {
      cli::cli_abort(
        "{.code engine = \"julia\"} {.fn spatial} {.arg coords} must have at least one coordinate column."
      )
    }
  } else if (nrow(matrix) != ncol(matrix)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} {.fn {type}} {.arg {slot}} matrix must be square.",
      x = "Got a {nrow(matrix)} x {ncol(matrix)} matrix."
    ))
  }
  list(matrix = matrix, kwarg = kwarg, labels = labels)
}

# Reorder a labelled square K / A matrix to the first-appearance order of the
# grouping variable, the order DRModels.jl assumes. Names are matched as
# character, so numeric and factor ids behave like the native engine.
# - labelled, alignable: rows and columns reordered (extra labels are dropped);
# - labelled but not alignable (duplicated, row/column names disagree, or a
#   group level missing): classed error `drmTMB_julia_structured_labels`;
# - unlabelled: unchanged, with the classed warning
#   `drmTMB_julia_unlabelled_structured_matrix`, because the order cannot be
#   checked.
drm_julia_align_structured_matrix <- function(
  matrix,
  dimnames,
  group,
  type,
  slot
) {
  rn <- dimnames[[1L]]
  cn <- dimnames[[2L]]
  levels_in_data <- unique(drm_julia_group_key(group[!is.na(group)]))
  if (is.null(rn) && is.null(cn)) {
    cli::cli_warn(
      c(
        "{.code engine = \"julia\"} cannot check the order of the unlabelled {.fn {type}} {.arg {slot}} matrix.",
        i = "Rows are paired with the grouping levels in order of first appearance in {.arg data}. Give {.arg {slot}} row and column names to match by name."
      ),
      class = "drmTMB_julia_unlabelled_structured_matrix"
    )
    return(list(matrix = matrix, labels = NULL))
  }
  if (is.null(rn) || is.null(cn) || !identical(rn, cn)) {
    cli::cli_abort(
      c(
        "{.code engine = \"julia\"} requires the {.fn {type}} {.arg {slot}} matrix to have identical row and column names.",
        i = "Set {.code rownames({slot}) <- colnames({slot})}, or drop both to use first-appearance order."
      ),
      class = "drmTMB_julia_structured_labels"
    )
  }
  if (anyDuplicated(rn) > 0L) {
    dup <- unique(rn[duplicated(rn)])
    cli::cli_abort(
      c(
        "{.fn {type}} {.arg {slot}} matrix has duplicated names: {.val {utils::head(dup, 5L)}}.",
        i = "Row and column names must identify each individual once."
      ),
      class = "drmTMB_julia_structured_labels"
    )
  }
  absent <- setdiff(levels_in_data, rn)
  if (length(absent) > 0L) {
    cli::cli_abort(
      c(
        "{.fn {type}} {.arg {slot}} matrix has no row for {length(absent)} grouping level{?s}: {.val {utils::head(absent, 5L)}}.",
        i = "Every level of the grouping variable must appear in the matrix names."
      ),
      class = "drmTMB_julia_structured_labels"
    )
  }
  idx <- match(levels_in_data, rn)
  list(matrix = matrix[idx, idx, drop = FALSE], labels = rn[idx])
}

# Character key for a grouping vector, the form K / A row names are matched in
# and the form DRModels.jl re-derives from the column it receives. Integer-valued
# doubles are written without a decimal point or exponent (R's as.character()
# gives "1e+05" for 100000 and DRModels.jl's string(1.0) gives "1.0"; both sides
# normalise to "100000" / "1").
drm_julia_group_key <- function(x) {
  if (is.factor(x)) {
    return(as.character(x))
  }
  if (is.double(x)) {
    whole <- is.finite(x) & x == trunc(x) & abs(x) < 1e15
    out <- as.character(x)
    out[whole] <- sprintf("%.0f", x[whole])
    return(out)
  }
  as.character(x)
}

# DRM.jl pairs rows of K/A/Ainv with first-appearance group order and
# does not receive matrix dimnames. Align labelled matrices here so a permuted
# input still describes the same covariance as it does in native TMB.
drm_julia_align_labelled_matrix <- function(
  matrix,
  dimnames_in,
  group_values,
  type,
  slot,
  group
) {
  rn <- dimnames_in[[1L]]
  cn <- dimnames_in[[2L]]
  if (is.null(rn) || is.null(cn) || nrow(matrix) != ncol(matrix)) {
    return(matrix)
  }
  if (is.null(group_values)) {
    return(matrix)
  }
  lev <- as.character(unique(group_values[!is.na(group_values)]))
  ri <- match(lev, rn)
  ci <- match(lev, cn)
  if (anyNA(ri) || anyNA(ci)) {
    missing_lev <- lev[is.na(ri) | is.na(ci)]
    cli::cli_abort(c(
      "{.code engine = \"julia\"} {.fn {type}} {.arg {slot}} matrix is missing rows or columns for grouping levels of {.field {group}}.",
      x = "Not found in the matrix dimnames: {.val {utils::head(missing_lev, 5L)}}.",
      i = "Label rows and columns with the levels of {.field {group}} (as character)."
    ))
  }
  matrix[ri, ci, drop = FALSE]
}

drm_julia_structured_reject_slot <- function(type, slot, expected, kind) {
  cli::cli_abort(c(
    "{.code engine = \"julia\"} routes {.fn {type}} only with a {kind} matrix supplied as {.arg {expected}}.",
    x = "Got {.code {type}(1 | group, {slot} = ...)}.",
    i = "Precision {.arg Q} and mesh inputs are not marshalled by the bridge. Animal {.arg Ainv} is admitted only for supported Poisson and Binomial animal SD routes; otherwise supply the supported {.arg {expected}} matrix or use {.code engine = \"tmb\"}."
  ))
}

drm_julia_call_structured <- function(
  formula,
  family,
  data,
  matrix,
  kwarg,
  options = list(),
  matrix_labels = NULL,
  structured_group = NULL
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} requires the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }

  drm_julia_setup()
  K <- if (identical(kwarg, "K")) matrix else NULL
  A <- if (identical(kwarg, "A")) matrix else NULL
  Ainv <- if (identical(kwarg, "Ainv")) matrix else NULL
  coords <- if (identical(kwarg, "coords")) matrix else NULL
  # Row names of the K / A matrix cross as `K_labels` / `A_labels` (a list of
  # single strings, so JuliaCall never unboxes a length-1 vector) together with
  # the grouping column, and DRModels.jl re-aligns by name or refuses (#1512).
  has_labels <- length(matrix_labels) > 0L && !is.null(structured_group)
  K_labels <- if (has_labels && identical(kwarg, "K")) as.list(matrix_labels)
  A_labels <- if (has_labels && identical(kwarg, "A")) as.list(matrix_labels)
  JuliaCall::julia_call(
    "drmTMB_drm_bridge_structured",
    formula,
    family,
    as.list(data),
    K,
    A,
    coords,
    if (length(options) == 0L) NULL else options,
    Ainv,
    K_labels,
    A_labels,
    if (has_labels) structured_group
  )
}

# ---------------------------------------------------------------------------
# Cross-family bivariate route (engine = "julia").
#
# Routes `family = c(faA, faB)` with faA / faB possibly DIFFERENT (e.g.
# c(poisson(), gaussian())) to DRM.fit_mixed_family, which fits
#   y1 ~ famA(eta1), y2 ~ famB(eta2),  eta_k = X_k beta_k + lambda_k u,  u ~ N(0, 1)
# and reports the dependence on the latent / link scale (Nakagawa & Schielzeth
# 2010). The Gaussian x Gaussian pair keeps the verified residual-rho12
# biv_gaussian route; this cross-family path is taken only when at least one
# axis is non-Gaussian. The TMB path never reaches here.
# ---------------------------------------------------------------------------

# R family -> DRM family tag. NULL means "not a cross-family-supported axis".
#
# Tier-1 axes (Gaussian / Poisson / Binomial) and Tier-2 axes (NB2 / Beta /
# Gamma) are both keyed off base-R `family` objects (class "family"), because
# the cross-family route is composed via `drm_composed_families()` /
# `is_r_family_object()`. The link guard for each axis matches the link the
# DRM.jl `_mf_obs_ll` likelihood assumes: log mean for Poisson / NB2 / Gamma,
# logit mean for Binomial / Beta, identity for Gaussian. DRM.jl fits each
# axis's dispersion internally (log sigma for Gaussian/Beta/Gamma, log size
# for NB2) and returns it, so there is no R-side dispersion to pass in.
#
# Constructors that produce the required base-R `family` objects:
#   gaussian()  poisson()  binomial()                       (Tier 1, stats)
#   glmmTMB::nbinom2()                  -> family "nbinom2"  (Tier 2, NB2)
#   glmmTMB::beta_family()              -> family "beta"     (Tier 2, Beta)
#   Gamma(link = "log")                 -> family "Gamma"    (Tier 2, Gamma)
# MASS::negative.binomial(theta) fixes the size at theta, which the route cannot
# do, so it is refused here rather than fitted with an estimated size (#2064).
drm_julia_xfam_family_tag <- function(family) {
  if (!is_r_family_object(family)) {
    return(NULL)
  }
  if (identical(family$family, "gaussian")) {
    if (!identical(family$link, "identity")) {
      return(NULL)
    }
    return("gaussian")
  }
  if (identical(family$family, "poisson")) {
    if (!identical(family$link, "log")) {
      return(NULL)
    }
    return("poisson")
  }
  if (identical(family$family, "binomial")) {
    if (!identical(family$link, "logit")) {
      return(NULL)
    }
    return("binomial")
  }
  if (drm_is_mass_nbinom_family(family)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models do not support {.code MASS::negative.binomial(theta)}.",
      x = "That family fixes the size at {.arg theta}, but this route estimates the size.",
      i = "Use {.code glmmTMB::nbinom2()}, which estimates the size, for this axis."
    ))
  }
  if (identical(family$family, "nbinom2")) {
    if (!identical(family$link, "log")) {
      return(NULL)
    }
    return("nbinom2")
  }
  if (identical(family$family, "beta")) {
    if (!identical(family$link, "logit")) {
      return(NULL)
    }
    return("beta")
  }
  if (identical(family$family, "Gamma")) {
    # DRM.jl's Gamma axis uses a log mean link; base R Gamma() defaults to
    # "inverse", so only the log-link Gamma composes here.
    if (!identical(family$link, "log")) {
      return(NULL)
    }
    return("gamma")
  }
  NULL
}

# MASS::negative.binomial(theta) tags its family as "Negative Binomial(<theta>)"
# rather than "nbinom2".
drm_is_mass_nbinom_family <- function(family) {
  is.character(family$family) &&
    length(family$family) == 1L &&
    grepl("^Negative Binomial", family$family)
}

# TRUE when `family` is a two-element composed family that the cross-family
# Julia route should handle, i.e. both axes map to DRM families and the pair is
# NOT gaussian x gaussian (which keeps the verified biv_gaussian route).
drm_julia_is_cross_family <- function(family) {
  composed <- drm_composed_families(family)
  if (is.null(composed) || length(composed) != 2L) {
    return(FALSE)
  }
  tags <- lapply(composed, drm_julia_xfam_family_tag)
  if (any(vapply(tags, is.null, logical(1L)))) {
    return(FALSE)
  }
  tags <- vapply(tags, identity, character(1L))
  !identical(tags, c("gaussian", "gaussian"))
}

drmTMB_julia_xfam_bridge <- function(
  formula,
  family,
  data,
  env,
  weights_missing,
  control,
  impute,
  missing,
  REML = FALSE,
  call
) {
  if (!isTRUE(weights_missing)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models do not support {.arg weights} yet.",
      i = "Use native {.code engine = \"tmb\"} for weighted fits until the cross-family bridge has a weights payload."
    ))
  }
  if (!is.null(impute)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models do not support {.arg impute} yet.",
      i = "Use native {.code engine = \"tmb\"} for imputation workflows until the cross-family bridge has an imputation payload."
    ))
  }
  missing_control <- drm_parse_missing_control(missing)
  if (
    !identical(missing_control$response, "drop") ||
      !identical(missing_control$predictor, "fail")
  ) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models do not support {.arg missing} routes yet.",
      i = "Cross-family bivariate fits currently require complete responses and predictors."
    ))
  }
  if (!drm_julia_default_control(control)) {
    drm_julia_abort_nondefault_control(
      route = "cross-family models",
      advice = "TMB optimizer / storage / sparse controls do not apply to the cross-family latent engine.",
      control = control
    )
  }

  composed <- drm_composed_families(family)
  tags <- vapply(composed, drm_julia_xfam_family_tag, character(1L))
  axes <- drm_julia_xfam_axes(
    formula = formula,
    data = data,
    env = env,
    tags = tags
  )

  result <- drm_julia_call_xfam(
    y1 = axes$mu1$y,
    X1 = axes$mu1$X,
    fam1 = tags[[1L]],
    y2 = axes$mu2$y,
    X2 = axes$mu2$X,
    fam2 = tags[[2L]],
    Xsigma1 = axes$sigma1$X,
    Xsigma2 = axes$sigma2$X
  )

  new_drmTMB_julia_xfam(
    result = result,
    call = call,
    formula = formula,
    family = family,
    families = tags,
    axes = axes,
    data = data,
    requested_REML = isTRUE(REML)
  )
}

# Build the (y, X) design for the mu1 / mu2 location formulas and the optional
# Xsigma1 / Xsigma2 dispersion (log-sigma sub-model) designs. Mirrors the native
# biv_gaussian extraction: each location entry carries a response and an RHS,
# which we turn into `response ~ rhs` and pass through model.frame on complete
# cases. The design matrix is built only after every axis has been cut to the
# same original-row index, so a factor level emptied by that cut is not left
# as an all-zero column.
#
# A `sigma_k` entry carries only an RHS (no response), so we pair it with its
# axis's mu response to build `mu_response ~ sigma_rhs`. na.omit on that frame
# can drop extra rows when a sigma covariate is missing. An absent `sigma_k`
# formula yields an intercept-only Xsigma (the current scalar-dispersion
# behaviour). `tags` is the per-axis DRM family tag (e.g. "gaussian",
# "poisson"); a `sigma_k` formula on a dispersionless axis (Poisson / Binomial)
# is rejected, since DRM.jl carries no dispersion sub-model there.
# `cbind(successes, failures)` and `offset()` are refused here: model.matrix
# would otherwise drop the failures column or the offset with no message.
drm_julia_xfam_axes <- function(formula, data, env, tags) {
  entries <- formula$entries
  dpars <- vapply(entries, `[[`, character(1L), "dpar")

  unsupported <- setdiff(
    unique(dpars),
    c("mu1", "mu2", "sigma1", "sigma2")
  )
  if (length(unsupported) > 0L) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models currently support only {.code mu1} / {.code mu2} location and {.code sigma1} / {.code sigma2} dispersion formulas.",
      x = "Unsupported parameter{?s}: {.val {unsupported}}.",
      i = "Correlation ({.code rho12}) formulas are not wired into the cross-family latent engine yet."
    ))
  }
  for (required in c("mu1", "mu2")) {
    if (sum(dpars == required) != 1L) {
      cli::cli_abort(
        "{.code engine = \"julia\"} cross-family models require exactly one {.code {required}} formula."
      )
    }
  }
  for (optional in c("sigma1", "sigma2")) {
    if (sum(dpars == optional) > 1L) {
      cli::cli_abort(
        "{.code engine = \"julia\"} cross-family models accept at most one {.code {optional}} formula."
      )
    }
  }

  mu1 <- drm_julia_xfam_axis(
    entries[[which(dpars == "mu1")]], data, env, "mu1", tags[[1L]]
  )
  mu2 <- drm_julia_xfam_axis(
    entries[[which(dpars == "mu2")]], data, env, "mu2", tags[[2L]]
  )
  # Each axis records the original rows its own model.frame kept. A length
  # check is not alignment (#1454): y1 missing on row 3 and y2 missing on row
  # 7 both leave n - 1 rows of different observations. The intersection below
  # is the shared complete case, in the original row order. Designs are built
  # from those shared rows, not from each axis's own complete cases.

  sigma1 <- drm_julia_xfam_sigma(
    entry = if (any(dpars == "sigma1")) {
      entries[[which(dpars == "sigma1")]]
    } else {
      NULL
    },
    mu = mu1,
    tag = tags[[1L]],
    data = data,
    env = env,
    dpar = "sigma1"
  )
  sigma2 <- drm_julia_xfam_sigma(
    entry = if (any(dpars == "sigma2")) {
      entries[[which(dpars == "sigma2")]]
    } else {
      NULL
    },
    mu = mu2,
    tag = tags[[2L]],
    data = data,
    env = env,
    dpar = "sigma2"
  )
  # An intercept-only sigma design has no covariate missingness of its own.
  # Tie it to its location rows so it does not widen the shared index.
  if (is.null(sigma1$rows)) {
    sigma1$rows <- mu1$rows
  }
  if (is.null(sigma2$rows)) {
    sigma2$rows <- mu2$rows
  }

  drm_julia_xfam_align_axes(mu1, mu2, sigma1, sigma2)
}

# Record one axis's model frame and the original rows it kept. The design
# matrix is not built here: shared-row alignment can empty a factor level, and
# a matrix built before that cut would keep an all-zero column (#1454).
drm_julia_xfam_sigma <- function(entry, mu, tag, data, env, dpar) {
  dispersionless <- drm_julia_dispersionless_families()
  if (is.null(entry)) {
    return(list(rows = NULL))
  }
  if (tag %in% dispersionless) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models cannot fit a {.code {dpar}} dispersion sub-model on a {.val {tag}} axis.",
      i = "{.val {tag}} has no dispersion parameter; drop the {.code {dpar}} formula."
    ))
  }
  if (!is.na(entry$response)) {
    cli::cli_abort(
      "The {.code {dpar}} formula must be one-sided (no response on the left-hand side)."
    )
  }
  drm_julia_xfam_refuse_offset(entry$rhs, dpar)
  rhs <- deparse1(entry$rhs)
  f <- stats::as.formula(
    paste(mu$response, "~", rhs),
    env = env
  )
  mf <- stats::model.frame(f, data = data, na.action = stats::na.omit)
  drm_julia_xfam_refuse_offset_terms(mf, dpar)
  rows <- drm_julia_model_frame_rows(mf, nrow(data))
  # Do not require rows == mu$rows here. A sigma covariate can be missing on
  # a row the location axis kept. drm_julia_xfam_align_axes() drops that row
  # from every axis so the designs stay paired (#1454).
  list(mf = mf, rows = rows)
}

drm_julia_xfam_axis <- function(entry, data, env, dpar, tag) {
  if (is.na(entry$response)) {
    cli::cli_abort(
      "The {.code {dpar}} formula must include a response on the left-hand side."
    )
  }
  # Refuse before the shared-row index is chosen. A complete cbind() fit and a
  # cbind() fit with NA rows both hit this gate. The old length check aborted
  # the same fits only because as.numeric() had turned the two columns into 2n
  # values; subsetting that vector then kept the successes and dropped the
  # failures (#1454).
  drm_julia_xfam_refuse_cbind(entry$response, dpar)
  drm_julia_xfam_refuse_offset(entry$rhs, dpar)
  rhs <- deparse1(entry$rhs)
  f <- stats::as.formula(
    paste(entry$response, "~", rhs),
    env = env
  )
  mf <- stats::model.frame(f, data = data, na.action = stats::na.omit)
  drm_julia_xfam_refuse_offset_terms(mf, dpar)
  y <- stats::model.response(mf)
  drm_julia_xfam_refuse_matrix_response(y, dpar)
  drm_julia_reject_factor_response(y, entry$response, tag)
  y <- as.numeric(y)
  if (length(y) == 0L) {
    cli::cli_abort(
      "No complete observations remain for {.code {dpar}} after dropping missing rows."
    )
  }
  list(
    response = entry$response,
    y = y,
    mf = mf,
    rows = drm_julia_model_frame_rows(mf, nrow(data))
  )
}

drm_julia_xfam_refuse_cbind <- function(response, dpar) {
  response <- as.character(response)
  if (length(response) != 1L || is.na(response)) {
    return(invisible(NULL))
  }
  if (grepl("^cbind\\s*\\(", response)) {
    drm_julia_xfam_cbind_abort(dpar)
  }
  invisible(NULL)
}

drm_julia_xfam_refuse_matrix_response <- function(y, dpar) {
  if (is.matrix(y)) {
    drm_julia_xfam_cbind_abort(dpar)
  }
  invisible(NULL)
}

drm_julia_xfam_cbind_abort <- function(dpar) {
  cli::cli_abort(c(
    "{.code engine = \"julia\"} cross-family models cannot take a {.code cbind()} response on {.code {dpar}}.",
    x = "Flattening {.code cbind(successes, failures)} and then keeping the first {.code n} entries drops the failures on every fit, with or without missing values.",
    i = "Use a single 0/1 column, or {.code engine = \"tmb\"} for binomial trials."
  ))
}

drm_julia_xfam_refuse_offset <- function(rhs, dpar) {
  if (formula_contains_call(rhs, "offset")) {
    drm_julia_xfam_offset_abort(dpar)
  }
  invisible(NULL)
}

drm_julia_xfam_refuse_offset_terms <- function(mf, dpar) {
  if (!is.null(attr(stats::terms(mf), "offset"))) {
    drm_julia_xfam_offset_abort(dpar)
  }
  invisible(NULL)
}

drm_julia_xfam_offset_abort <- function(dpar) {
  cli::cli_abort(c(
    "{.code engine = \"julia\"} cross-family models cannot include {.fn offset} on {.code {dpar}}.",
    x = "{.fn model.matrix} drops {.fn offset}, so the fit would ignore that term.",
    i = "Move the offset into the linear predictor as a covariate, or use {.code engine = \"tmb\"}."
  ))
}

drm_julia_xfam_used_levels <- function(col) {
  if (!is.factor(col)) {
    return(character())
  }
  lv <- levels(col)
  lv[tabulate(as.integer(col), nbins = length(lv)) > 0L]
}

# Treatment reference: the contrast row that is all zeros. `contr.sum` and
# `contr.poly` have no such row. `NA` means "do not treat any level as the
# baseline that other columns are compared with".
drm_factor_reference_level <- function(col) {
  if (!is.factor(col) || nlevels(col) < 2L) {
    return(NA_character_)
  }
  ctr <- tryCatch(stats::contrasts(col), error = function(e) NULL)
  if (!is.matrix(ctr) || is.null(rownames(ctr))) {
    return(NA_character_)
  }
  zero <- which(apply(abs(ctr) < 1e-8, 1L, all))
  if (length(zero) == 1L) rownames(ctr)[zero] else NA_character_
}

# Rows of a stored contrast matrix for the levels that remain. NULL when the
# stored coding cannot be kept (the remaining columns would not be a full
# contrast basis). Callers then refuse, instead of letting `factor()` invent
# treatment columns.
drm_contrast_subset <- function(col, levels_keep) {
  ctr <- attr(col, "contrasts")
  if (!is.matrix(ctr) || is.null(rownames(ctr))) {
    return(NULL)
  }
  if (!all(levels_keep %in% rownames(ctr))) {
    return(NULL)
  }
  sub <- ctr[levels_keep, , drop = FALSE]
  if (ncol(sub) == 0L) {
    return(NULL)
  }
  alive <- colSums(abs(sub)) > 1e-8
  sub <- sub[, alive, drop = FALSE]
  if (ncol(sub) != length(levels_keep) - 1L || nrow(sub) != length(levels_keep)) {
    return(NULL)
  }
  sub
}

# `droplevels.factor()` calls `factor()`, which drops a contrasts attribute.
# `contrasts(f) <- contr.sum(3)` then becomes treatment columns `fb`, `fc`
# even when every level is still present (#1495). This helper drops unused
# levels and writes the stored contrasts back, for ordered factors too. A
# contrast function name (`contrasts(f) <- "contr.sum"`) is kept as is. A
# matrix keeps its rows for the levels that remain. When those rows are not a
# contrast basis (`contr.sum(4)` on three levels), the default coding is used
# with a warning, as `model.frame()` does.
drm_droplevels_keep_contrasts_factor <- function(col, name = NULL) {
  if (!is.factor(col)) {
    return(col)
  }
  used <- levels(col)[tabulate(as.integer(col), nbins = nlevels(col)) > 0L]
  if (length(used) == nlevels(col)) {
    return(col)
  }
  ctr <- attr(col, "contrasts")
  new <- droplevels(col)
  if (is.null(ctr) || nlevels(new) < 2L) {
    return(new)
  }
  if (is.character(ctr)) {
    stats::contrasts(new) <- ctr
    return(new)
  }
  sub <- drm_contrast_subset(col, used)
  if (!is.null(sub)) {
    stats::contrasts(new) <- sub
    return(new)
  }
  lost <- setdiff(levels(col), used)
  target <- if (is.null(name)) "a fixed-effect factor" else paste0("factor `", name, "`")
  cli::cli_warn(
    c(
      "The contrasts set on {target} could not be kept after dropping {cli::qty(length(lost))}unused level{?s} {.val {lost}}.",
      x = "Their rows for the {length(used)} levels that remain are not a contrast basis, so the default coding is used and the coefficients change meaning.",
      i = "Drop the unused levels first ({.code droplevels()}), then set the contrasts on the levels that remain."
    ),
    class = "drmTMB_contrasts_dropped"
  )
  new
}

drm_droplevels_keep_contrasts <- function(data) {
  if (!is.data.frame(data)) {
    return(data)
  }
  for (nm in names(data)) {
    if (is.factor(data[[nm]])) {
      data[[nm]] <- drm_droplevels_keep_contrasts_factor(data[[nm]], name = nm)
    }
  }
  data
}

# Rank check used by the cross-family design.
drm_complete_case_design <- function(X) {
    if (!anyNA(X)) {
      return(X)
    }
    if (inherits(X, "Matrix")) {
      keep <- Matrix::rowSums(is.na(X)) == 0
      return(X[keep, , drop = FALSE])
    }
    X[stats::complete.cases(X), , drop = FALSE]
  }

  drm_qr_rank_and_pivot <- function(q, tol) {
    dollar <- tryCatch(
      list(rank = q$rank, pivot = q$pivot),
      error = function(e) NULL
    )
    if (!is.null(dollar) && !is.null(dollar$rank)) {
      return(dollar)
    }
    if (!isS4(q) || !methods::is(q, "sparseQR")) {
      return(list(rank = NULL, pivot = NULL))
    }
    Rdiag <- tryCatch(
      abs(diag(as.matrix(qr.R(q)))),
      error = function(e) NULL
    )
    if (is.null(Rdiag) || length(Rdiag) == 0L || !any(is.finite(Rdiag))) {
      return(list(rank = NULL, pivot = NULL))
    }
    scale <- max(Rdiag, na.rm = TRUE)
    rank <- if (!is.finite(scale) || scale <= 0) {
      0L
    } else {
      as.integer(sum(Rdiag > tol * scale))
    }
    pivot <- if (methods::.hasSlot(q, "q")) as.integer(q@q) + 1L else NULL
    list(rank = rank, pivot = pivot)
  }

  drm_aliased_columns <- function(X, tol = 1e-10) {
    if (is.null(X) || (!is.matrix(X) && !inherits(X, "Matrix"))) {
      return(character())
    }
    n_col <- ncol(X)
    if (is.null(n_col) || n_col < 2L || nrow(X) < 1L) {
      return(character())
    }
    X <- drm_complete_case_design(X)
    n_col <- ncol(X)
    if (is.null(n_col) || n_col < 2L || nrow(X) < 1L) {
      return(character())
    }
    design <- X
    info <- tryCatch(
      drm_qr_rank_and_pivot(qr(design, tol = tol), tol),
      error = function(e) NULL
    )
    if (
      (is.null(info) || is.null(info$rank)) &&
        inherits(design, "Matrix") &&
        nrow(design) * n_col <= 200000L
    ) {
      design <- as.matrix(design)
      info <- tryCatch(
        drm_qr_rank_and_pivot(qr(design, tol = tol), tol),
        error = function(e) NULL
      )
    }
    if (is.null(info) || is.null(info$rank)) {
      if (inherits(X, "Matrix") && nrow(X) * n_col > 200000L) {
        cli::cli_warn(
          c(
            "The rank check could not factor a large sparse design, so aliased columns were not identified.",
            "i" = "The fit continues. If standard errors are missing, drop linearly dependent columns and refit."
          ),
          class = "drmTMB_rank_check_skipped"
        )
      }
      return(character())
    }
    if (info$rank >= n_col) {
      return(character())
    }
    cols <- colnames(X)
    if (is.null(cols) || length(cols) != n_col) {
      cols <- paste0("column_", seq_len(n_col))
    }
    pivot <- info$pivot
    if (is.null(pivot) || length(pivot) != n_col) {
      return(cols)
    }
    cols[pivot[seq.int(info$rank + 1L, n_col)]]
  }

# Rebuild one design on the shared rows. Unused factor levels are dropped
# without discarding a contrasts attribute, so `contr.sum` stays `f1`, `f2`
# and an ordered factor stays on `contr.poly`. Character and logical
# predictors are factored from the full frame first: `model.frame()` leaves
# them as character or logical, and `model.matrix()` would otherwise build
# levels from the rows that remain and move the treatment baseline.
# Emptying the treatment reference level is refused: `droplevels()` would
# keep the column name and change the baseline. Fewer than two observed
# levels, a contrast coding that cannot be kept, or any other aliased
# column (tolerance 1e-10) is refused.
drm_julia_xfam_design_from_frame <- function(mf, pos, dpar) {
  resp <- attr(stats::terms(mf), "response")
  resp_name <- if (!is.null(resp) && resp > 0L) names(mf)[[resp]] else NA_character_
  for (nm in names(mf)) {
    if (!is.na(resp_name) && identical(nm, resp_name)) {
      next
    }
    col <- mf[[nm]]
    if (is.character(col) || is.logical(col)) {
      mf[[nm]] <- factor(col)
    }
  }
  after <- mf[pos, , drop = FALSE]
  for (nm in names(mf)) {
    col <- mf[[nm]]
    if (!is.factor(col)) {
      next
    }
    used_before <- drm_julia_xfam_used_levels(col)
    used_after <- drm_julia_xfam_used_levels(after[[nm]])
    lost <- setdiff(used_before, used_after)
    ref <- drm_factor_reference_level(col)
    if (!is.na(ref) && !(ref %in% used_after)) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} cross-family alignment removed the reference level {.val {ref}} of {.field {nm}} on {.code {dpar}}.",
        x = "Refitting would keep a column such as {.code {nm}c} and change its baseline. The fit stops instead of switching the reference silently.",
        i = "Set the reference to a level that still has rows, then refit."
      ))
    }
    if (length(lost) > 0L && length(used_after) < 2L) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} cross-family alignment removed every shared row of a factor level on {.code {dpar}}.",
        x = "{.field {nm}} would keep {length(used_after)} observed level{?s}, so the design is no longer identifiable. Lost level{?s}: {.val {lost}}.",
        i = "Drop that level from the data and refit, or use {.code engine = \"tmb\"}."
      ))
    }
    if (length(lost) > 0L && is.matrix(attr(col, "contrasts"))) {
      if (is.null(drm_contrast_subset(col, used_after))) {
        cli::cli_abort(c(
          "{.code engine = \"julia\"} cross-family alignment removed level{?s} {.val {lost}} of {.field {nm}} on {.code {dpar}}, and that contrast coding cannot be kept.",
          i = "Drop those levels and set the contrasts again on the levels that remain, or use {.code engine = \"tmb\"}."
        ))
      }
    }
  }
  after <- drm_droplevels_keep_contrasts(after)
  tt <- stats::terms(after)
  attr(tt, "xlev") <- NULL
  X <- tryCatch(
    stats::model.matrix(stats::delete.response(tt), after),
    error = function(e) {
      cli::cli_abort(c(
        "{.code engine = \"julia\"} could not rebuild the {.code {dpar}} design on the shared rows.",
        x = conditionMessage(e),
        i = "A missing value on another axis can empty a factor level. Drop that level, or use {.code engine = \"tmb\"}."
      ))
    }
  )
  aliased <- drm_aliased_columns(X, tol = 1e-10)
  if (
    length(aliased) == 0L &&
      ncol(X) < 2L &&
      nrow(X) > 0L &&
      max(abs(X)) == 0
  ) {
    aliased <- if (is.null(colnames(X))) "column_1" else colnames(X)
  }
  if (length(aliased) > 0L) {
    cli::cli_abort(
      c(
        "{.code engine = \"julia\"} cross-family alignment made the {.code {dpar}} design rank deficient.",
        x = "Aliased columns: {.val {aliased}}.",
        i = "An {.code NA} on another axis removed the rows that identified a column. Drop that level or covariate pattern, or use {.code engine = \"tmb\"}."
      ),
      class = "drmTMB_rank_deficient_design"
    )
  }
  X
}

# Row positions kept by model.frame(..., na.action = na.omit). The omitted
# index is into the data passed to model.frame, which is the user's data.
drm_julia_model_frame_rows <- function(mf, n) {
  dropped <- attr(mf, "na.action")
  if (is.null(dropped) || length(dropped) == 0L) {
    return(seq_len(n))
  }
  seq_len(n)[-as.integer(dropped)]
}

# One complete-case index for every cross-family design (#1454). `rows` on
# each piece are original data positions. The result keeps those positions
# that every piece kept, in increasing order, subsets y to match, and builds
# each design matrix on that shared frame.
drm_julia_xfam_align_axes <- function(mu1, mu2, sigma1, sigma2) {
  common <- Reduce(
    intersect,
    list(mu1$rows, mu2$rows, sigma1$rows, sigma2$rows)
  )
  if (length(common) == 0L) {
    cli::cli_abort(c(
      "No complete observations remain for {.code engine = \"julia\"} cross-family models after aligning missing rows.",
      i = "Each response and modelled predictor has to be observed together on at least one row. Drop the incomplete rows yourself, or use {.code engine = \"tmb\"}."
    ))
  }
  list(
    mu1 = drm_julia_xfam_finalize_axis(mu1, common, "mu1"),
    mu2 = drm_julia_xfam_finalize_axis(mu2, common, "mu2"),
    sigma1 = drm_julia_xfam_finalize_axis(sigma1, common, "sigma1"),
    sigma2 = drm_julia_xfam_finalize_axis(sigma2, common, "sigma2")
  )
}

drm_julia_xfam_finalize_axis <- function(axis, rows, dpar) {
  pos <- match(rows, axis$rows)
  if (anyNA(pos)) {
    cli::cli_abort(
      "Cross-family row alignment lost a shared row while subsetting a design."
    )
  }
  if (!is.null(axis$y)) {
    axis$y <- axis$y[pos]
  }
  if (is.null(axis$mf)) {
    axis$X <- matrix(
      1,
      nrow = length(rows),
      ncol = 1L,
      dimnames = list(NULL, "(Intercept)")
    )
    axis$coef_names <- "(Intercept)"
  } else {
    axis$X <- drm_julia_xfam_design_from_frame(axis$mf, pos, dpar)
    axis$coef_names <- colnames(axis$X)
    axis$mf <- NULL
  }
  axis$rows <- rows
  axis
}

# Place reduced-row fitted values and residuals back onto the original data.
# Dropped rows stay NA, so position i of fitted() is row i of data.
drm_julia_xfam_place_rows <- function(values, rows, n) {
  values <- as.numeric(values)
  if (length(rows) != length(values)) {
    cli::cli_abort(
      "Cross-family fitted values and kept rows have different lengths."
    )
  }
  out <- rep(NA_real_, n)
  out[rows] <- values
  out
}

drm_julia_call_xfam <- function(
  y1,
  X1,
  fam1,
  y2,
  X2,
  fam2,
  Xsigma1 = matrix(1, nrow = length(y1), ncol = 1L),
  Xsigma2 = matrix(1, nrow = length(y2), ncol = 1L)
) {
  if (!requireNamespace("JuliaCall", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.code engine = \"julia\"} cross-family models require the {.pkg JuliaCall} package.",
      i = "Install it with {.code install.packages(\"JuliaCall\")}, then retry."
    ))
  }
  drm_julia_setup()
  JuliaCall::julia_call(
    "drmTMB_mixed_family",
    as.double(y1),
    drm_julia_as_matrix(X1),
    fam1,
    as.double(y2),
    drm_julia_as_matrix(X2),
    fam2,
    drm_julia_as_matrix(Xsigma1),
    drm_julia_as_matrix(Xsigma2)
  )
}

drm_julia_as_matrix <- function(x) {
  out <- as.matrix(x)
  storage.mode(out) <- "double"
  dimnames(out) <- NULL
  out
}

# Julia-side helper, registered once in drm_julia_setup(). Maps family tag
# strings to DRM family instances and calls DRM.fit_mixed_family with the
# profile-likelihood CI on the latent-scale correlation.
drm_julia_xfam_helper_source <- function() {
  paste(
    "function drmTMB_mixed_family(y1, X1, fam1::AbstractString, y2, X2, fam2::AbstractString, Xsigma1, Xsigma2)",
    "    _fam(s) = s == \"gaussian\" ? drmTMB_backend.Gaussian() :",
    "             s == \"poisson\"  ? drmTMB_backend.Poisson() :",
    "             s == \"binomial\" ? drmTMB_backend.Binomial() :",
    "             s == \"nbinom2\"  ? drmTMB_backend.NegBinomial2() :",
    "             s == \"beta\"     ? drmTMB_backend.Beta() :",
    "             s == \"gamma\"    ? drmTMB_backend.Gamma() :",
    "             error(\"unsupported cross-family tag: \" * s)",
    "    r = drmTMB_backend.fit_mixed_family(; y1 = Float64.(vec(y1)), X1 = Float64.(X1), fam1 = _fam(fam1),",
    "                               y2 = Float64.(vec(y2)), X2 = Float64.(X2), fam2 = _fam(fam2),",
    "                               Xsigma1 = Float64.(Xsigma1), Xsigma2 = Float64.(Xsigma2),",
    "                               profile = true, B = 0)",
    # A non-finite objective is replaced by the penalty 1e10 inside
    # fit_mixed_family(), so a fit that ends there returns loglik = -1e10.
    "    failed = !isfinite(r.loglik) || r.loglik == -1.0e10 ||",
    "        (isdefined(drmTMB_backend, :_loglik_is_failed) &&",
    "         drmTMB_backend._loglik_is_failed(r.loglik, r.converged))",
    "    return Dict{String,Any}(",
    "        \"fit_failed\"        => failed,",
    "        \"fit_failed_message\" => failed ?",
    "            \"The cross-family objective was non-finite or hit its failure value.\" : \"\",",
    "        \"rho_latent\"        => r.rho_latent,",
    "        \"rho_ci_wald_lower\" => r.rho_ci_wald[1],",
    "        \"rho_ci_wald_upper\" => r.rho_ci_wald[2],",
    "        \"rho_ci_prof_lower\" => r.rho_ci_profile[1],",
    "        \"rho_ci_prof_upper\" => r.rho_ci_profile[2],",
    "        \"beta1\"             => collect(r.\u{03b2}1),",
    "        \"beta2\"             => collect(r.\u{03b2}2),",
    "        \"sigma_coef1\"       => collect(r.\u{03b2}\u{03c3}1),",
    "        \"sigma_coef2\"       => collect(r.\u{03b2}\u{03c3}2),",
    "        \"lambda1\"           => r.\u{03bb}1,",
    "        \"lambda2\"           => r.\u{03bb}2,",
    "        \"sigma1\"            => r.\u{03c3}1,",
    "        \"sigma2\"            => r.\u{03c3}2,",
    "        \"loglik\"            => failed ? NaN : r.loglik,",
    "        \"converged\"         => failed ? false : r.converged,",
    "        \"iterations\"        => r.iterations)",
    "end",
    sep = "\n"
  )
}

new_drmTMB_julia_xfam <- function(
  result,
  call,
  formula,
  family,
  families,
  axes,
  data,
  requested_REML = FALSE
) {
  result <- as.list(result)
  drm_julia_warn_fit_failed(result)
  scalar <- function(x) as.numeric(x)[[1L]]
  rho_latent <- scalar(result[["rho_latent"]])
  rho_ci_wald <- c(
    lower = scalar(result[["rho_ci_wald_lower"]]),
    upper = scalar(result[["rho_ci_wald_upper"]])
  )
  rho_ci_profile <- c(
    lower = scalar(result[["rho_ci_prof_lower"]]),
    upper = scalar(result[["rho_ci_prof_upper"]])
  )

  coefficients <- list(
    mu1 = stats::setNames(
      as.numeric(unlist(result[["beta1"]], use.names = FALSE)),
      axes$mu1$coef_names
    ),
    mu2 = stats::setNames(
      as.numeric(unlist(result[["beta2"]], use.names = FALSE)),
      axes$mu2$coef_names
    )
  )

  # Dispersion (log-sigma) sub-model coefficients, one block per axis. The engine
  # returns an empty vector for a dispersionless axis (Poisson / Binomial), in
  # which case the block is a zero-length named numeric. Otherwise the names are
  # the Xsigma design columns ("(Intercept)" + any sigma_k covariates).
  sigma_coef_axis <- function(raw, coef_names) {
    vals <- as.numeric(unlist(raw, use.names = FALSE))
    if (length(vals) == length(coef_names)) {
      stats::setNames(vals, coef_names)
    } else {
      vals
    }
  }
  sigma_coef <- list(
    sigma1 = sigma_coef_axis(result[["sigma_coef1"]], axes$sigma1$coef_names),
    sigma2 = sigma_coef_axis(result[["sigma_coef2"]], axes$sigma2$coef_names)
  )
  kept_rows <- axes$mu1$rows
  n_data <- nrow(data)
  link_kept <- list(
    mu1 = as.numeric(axes$mu1$X %*% coefficients$mu1),
    mu2 = as.numeric(axes$mu2$X %*% coefficients$mu2)
  )
  fitted_kept <- list(
    mu1 = drm_julia_tag_linkinv(families[[1L]])(link_kept$mu1),
    mu2 = drm_julia_tag_linkinv(families[[2L]])(link_kept$mu2)
  )
  # fitted() and residuals() use the original row positions. A row dropped
  # by the shared complete case is NA, including a row the other response
  # still observed.
  fitted_link <- list(
    mu1 = drm_julia_xfam_place_rows(link_kept$mu1, kept_rows, n_data),
    mu2 = drm_julia_xfam_place_rows(link_kept$mu2, kept_rows, n_data)
  )
  fitted <- list(
    mu1 = drm_julia_xfam_place_rows(fitted_kept$mu1, kept_rows, n_data),
    mu2 = drm_julia_xfam_place_rows(fitted_kept$mu2, kept_rows, n_data)
  )
  residuals <- list(
    mu1 = drm_julia_xfam_place_rows(
      as.numeric(axes$mu1$y) - fitted_kept$mu1,
      kept_rows,
      n_data
    ),
    mu2 = drm_julia_xfam_place_rows(
      as.numeric(axes$mu2$y) - fitted_kept$mu2,
      kept_rows,
      n_data
    )
  )
  coefficient_blocks <- c(coefficients, sigma_coef)
  coefficient_blocks <- coefficient_blocks[vapply(
    coefficient_blocks,
    length,
    integer(1L)
  ) > 0L]
  coef_vector <- unlist(
    unname(Map(
      function(dpar, values) {
        stats::setNames(values, paste(dpar, names(values), sep = "_"))
      },
      names(coefficient_blocks),
      coefficient_blocks
    )),
    use.names = TRUE
  )
  # `fit_mixed_family()` estimates two latent loadings in addition to the
  # linear-predictor coefficients. rho_latent is derived from those loadings
  # and the fitted dispersion, so it is not an additional free parameter.
  df <- length(coef_vector) + 2L
  logLik <- scalar(result[["loglik"]])
  aic <- -2 * logLik + 2 * df
  bic <- -2 * logLik + log(length(axes$mu1$y)) * df

  out <- list(
    call = call,
    formula = formula,
    family = family,
    families = families,
    data = data,
    engine = "julia",
    estimator = "ML",
    REML = FALSE,
    requested_REML = isTRUE(requested_REML),
    effective_REML = FALSE,
    model = list(
      model_type = "cross_family",
      families = families,
      responses = c(axes$mu1$response, axes$mu2$response),
      dpars = c("mu1", "mu2")
    ),
    axes = axes,
    bridge = result,
    coefficients = coefficients,
    sigma_coef = sigma_coef,
    coef_vector = coef_vector,
    fitted_link = fitted_link,
    fitted = fitted,
    residuals = residuals,
    kept_rows = kept_rows,
    loadings = c(
      lambda1 = scalar(result[["lambda1"]]),
      lambda2 = scalar(result[["lambda2"]])
    ),
    sigma = c(
      sigma1 = scalar(result[["sigma1"]]),
      sigma2 = scalar(result[["sigma2"]])
    ),
    rho_latent = rho_latent,
    rho_ci_wald = rho_ci_wald,
    rho_ci_profile = rho_ci_profile,
    logLik = logLik,
    fit_failed = drm_julia_fit_failed(result),
    aic = aic,
    bic = bic,
    df = df,
    nobs = length(axes$mu1$y),
    missing_rows = list(
      n_input = nrow(data),
      n_dropped = as.integer(nrow(data) - length(axes$mu1$rows))
    ),
    opt = drm_julia_opt_slot(result),
    uncertainty = list(
      status = "unavailable",
      se = FALSE,
      message = paste(
        "The legacy cross-family Julia bridge does not return a named",
        "coefficient covariance matrix; fixed-effect standard errors and",
        "Wald intervals are unavailable."
      )
    )
  )
  class(out) <- c("drmTMB_julia_xfam", "drmTMB_julia")
  out
}

#' @export
print.drmTMB_julia_xfam <- function(x, ...) {
  cli::cli_text("<drmTMB Julia-engine cross-family fit>")
  cli::cli_text(
    "  families: {x$families[[1]]} \u{00d7} {x$families[[2]]}"
  )
  cli::cli_text("  observations: {x$nobs}")
  cli::cli_text("  logLik: {format(x$logLik, digits = 4)}")
  if (isTRUE(x$fit_failed)) {
    cli::cli_text("  FAILED FIT: the Julia fit failed; logLik is NaN. Refit with engine = \"tmb\".")
  }
  cli::cli_text(
    "  latent rho: {format(x$rho_latent, digits = 4)}"
  )
  cli::cli_text("  convergence_status: {convergence_status(x)}")
  cli::cli_text("  convergence: {x$opt$convergence}")
  invisible(x)
}

#' @export
coef.drmTMB_julia_xfam <- function(object, dpar = NULL, ...) {
  if (is.null(dpar)) {
    return(object$coefficients)
  }
  # Location blocks (mu1 / mu2) plus, when present, the log-sigma dispersion
  # sub-model blocks (sigma1 / sigma2). The latter are zero-length for a
  # dispersionless axis (Poisson / Binomial).
  blocks <- c(object$coefficients, object$sigma_coef)
  dpar <- drm_resolve_fitted_dpar_name(dpar, names(blocks))
  blocks[[dpar]]
}

#' @exportS3Method nlme::fixef
fixef.drmTMB_julia_xfam <- function(object, ...) {
  coef.drmTMB_julia_xfam(object, ...)
}

#' Extractor unavailable for a legacy cross-family Julia fit
#'
#' The cross-family Julia bridge is retained only to inspect legacy fitted
#' objects. It does not marshal a named coefficient covariance matrix, so
#' covariance-based fixed-effect inference cannot be reconstructed safely.
#'
#' @param object A `drmTMB_julia_xfam` cross-family fit.
#' @param ... Unused.
#' @return This method always errors with an explanation.
#' @export
vcov.drmTMB_julia_xfam <- function(object, ...) {
  cli::cli_abort(c(
    "{.fn vcov} is unavailable for a legacy Julia cross-family fit.",
    i = "The bridge did not retain a named coefficient covariance matrix.",
    i = "Use a native {.code engine = \"tmb\"} fit for covariance-based inference."
  ))
}

#' @export
logLik.drmTMB_julia_xfam <- function(object, ...) {
  drm_warn_ic_convergence_status(list(object), "logLik")
  drm_loglik_object(object)
}

#' @export
nobs.drmTMB_julia_xfam <- function(object, ...) {
  object$nobs
}

#' @export
df.residual.drmTMB_julia_xfam <- function(object, ...) {
  object$nobs - object$df
}

#' Summary for a cross-family Julia fit
#'
#' The cross-family route
#' `drmTMB(bf(...), c(fam1, fam2), engine = "julia")` is experimental and
#' partial. This summary reports point estimates only: the bridge does not retain a named
#' covariance matrix, so standard errors and Wald intervals are deliberately
#' unavailable.
#'
#' @param object A `drmTMB_julia_xfam` cross-family fit.
#' @param conf.int Logical; requesting intervals errors because the bridge did
#'   not return fixed-effect covariance.
#' @param ... Unused.
#' @return An object of class `summary.drmTMB_julia` containing point estimates
#'   and an explicit unavailable-uncertainty status.
#' @export
summary.drmTMB_julia_xfam <- function(object, conf.int = FALSE, ...) {
  dots <- list(...)
  if (length(dots) > 0L) {
    cli::cli_abort("Additional arguments in {.arg ...} are not used by this legacy summary.")
  }
  if (!is.logical(conf.int) || length(conf.int) != 1L || is.na(conf.int)) {
    cli::cli_abort("{.arg conf.int} must be a single {.code TRUE} or {.code FALSE}.")
  }
  if (isTRUE(conf.int)) {
    vcov.drmTMB_julia_xfam(object)
  }
  beta <- object$coef_vector
  coefficients <- data.frame(
    dpar = drm_julia_split_coef_name(names(beta))$dpar,
    term = drm_julia_split_coef_name(names(beta))$term,
    estimate = unname(beta),
    std.error = NA_real_,
    statistic = NA_real_,
    p.value = NA_real_,
    stringsAsFactors = FALSE
  )
  out <- list(
    call = object$call,
    family = object$family,
    engine = "julia",
    coefficients = coefficients,
    random = data.frame(
      dpar = character(), term = character(), sd = numeric(),
      stringsAsFactors = FALSE
    ),
    sigma = object$sigma,
    logLik = object$logLik,
    fit_failed = isTRUE(object$fit_failed),
    aic = object$aic,
    bic = object$bic,
    df = object$df,
    nobs = object$nobs,
    convergence_status = convergence_status(object),
    converged = identical(convergence_status(object), "converged"),
    uncertainty = object$uncertainty
  )
  class(out) <- "summary.drmTMB_julia"
  out
}

#' @export
fitted.drmTMB_julia_xfam <- function(object, ...) {
  drm_refuse_fitted_dpar(
    ...names(),
    hint = "Use {.code predict(fit, dpar = \"mu1\")} or {.code predict(fit, dpar = \"mu2\")} for one response."
  )
  object$fitted
}

#' @export
residuals.drmTMB_julia_xfam <- function(object, type = c("response"), ...) {
  match.arg(type)
  object$residuals
}

#' @rdname predict.drmTMB_julia
#' @export
predict.drmTMB_julia_xfam <- function(
  object,
  newdata = NULL,
  dpar = NULL,
  type = c("response", "link"),
  ...
) {
  type <- match.arg(type)
  if (is.null(dpar)) {
    dpar <- "mu1"
  }
  dpar <- drm_resolve_fitted_dpar_name(dpar, c("mu1", "mu2"))
  if (is.null(newdata)) {
    if (identical(type, "link")) {
      return(object$fitted_link[[dpar]])
    }
    return(object$fitted[[dpar]])
  }
  predict.drmTMB_julia(
    object = object,
    newdata = newdata,
    dpar = dpar,
    type = type,
    ...
  )
}

#' @export
is_converged.drmTMB_julia_xfam <- function(
  object,
  include_hessian = FALSE,
  ...
) {
  is_converged.drmTMB_julia(object, include_hessian = include_hessian, ...)
}

#' Extract a latent-scale correlation from a cross-family Julia fit
#'
#' The cross-family route is experimental and partial. It is reachable from R
#' with `engine = "julia"` and a `c(family1, family2)` pair, but it currently
#' provides point estimates without standard errors or confidence intervals.
#' This extractor reads `rho_latent` from an existing
#' `drmTMB_julia_xfam` object.
#'
#' @param object A `drmTMB_julia_xfam` cross-family fit.
#' @param ... Unused.
#' @return The latent / link-scale correlation between the two responses.
#' @export
#'
rho_latent <- function(object, ...) {
  UseMethod("rho_latent")
}

#' @export
rho_latent.drmTMB_julia_xfam <- function(object, ...) {
  object$rho_latent
}

#' @rdname confint.drmTMB_julia
#' @usage \method{confint}{drmTMB_julia_xfam}(object, parm = "rho_latent",
#'   level = 0.95, method = c("profile", "wald"), ...)
#' @details For the legacy experimental `drmTMB_julia_xfam` route, only
#'   `parm = "rho_latent"` and `level = 0.95` are accepted. The method returns
#'   the stored latent-correlation interval selected by `method`. This
#'   inspection route adds no admission, standard-error, calibration, or
#'   coverage claim.
#' @export
confint.drmTMB_julia_xfam <- function(
  object,
  parm = "rho_latent",
  level = 0.95,
  method = c("profile", "wald"),
  ...
) {
  method <- match.arg(method)
  if (!identical(level, 0.95)) {
    cli::cli_abort(c(
      "Cross-family Julia fits currently return a fixed 95% interval for {.code rho_latent}.",
      i = "The latent-correlation CIs are computed at {.code level = 0.95} inside {.code fit_mixed_family}."
    ))
  }
  if (!is.null(parm) && !identical(parm, "rho_latent")) {
    cli::cli_abort(c(
      "Cross-family Julia fits currently expose a confidence interval only for {.code rho_latent}.",
      i = "Use {.code parm = \"rho_latent\"} (the latent-scale residual correlation)."
    ))
  }
  interval <- if (identical(method, "profile")) {
    object$rho_ci_profile
  } else {
    object$rho_ci_wald
  }
  data.frame(
    parm = "rho_latent",
    level = level,
    lower = unname(interval[["lower"]]),
    upper = unname(interval[["upper"]]),
    scale = "latent",
    method = method,
    stringsAsFactors = FALSE,
    row.names = NULL
  )
}
