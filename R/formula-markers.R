#' Known sampling covariance marker
#'
#' `meta_V()` marks known sampling variance or covariance in a formula. It is
#' designed for meta-analysis and other regression problems where part of the
#' observation covariance is known in advance.
#'
#' @param V A column name, vector, diagonal matrix, block-diagonal matrix, or
#'   full covariance matrix. Diagonal/vector `V` represents independent known
#'   sampling variances. A matrix represents the known covariance among rows.
#'   `V` must match `data` as you supply it: one variance per row, or a matrix
#'   with one row and one column per row. When `drmTMB()` drops a row of `data`,
#'   for example for a missing response, it drops the matching entries of `V`, so
#'   do not shorten `V` yourself. A bivariate model needs the `2n` by `2n` matrix
#'   for `n` rows that [meta_vcov_bivariate()] builds.
#'   `meta_V()` matches `V` to `data` by row position; it does not reorder a
#'   covariance matrix by row names or dimnames. Put the rows of `data` and the
#'   rows and columns of `V` in the same order before fitting.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' bf(yi ~ moderator + meta_V(V = vi), sigma ~ moderator)
meta_V <- function(V) {
  if (missing(V)) {
    stop("`meta_V()` requires `V`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Missing-predictor model marker
#'
#' `mi()` marks a predictor whose missing values should be handled by the
#' missing-data predictor model. Most fitted routes support one `mi(x)` term in
#' a univariate Gaussian location formula. Numeric missing predictors can use a
#' matching Gaussian fixed-effect, one random-intercept, or one intercept-only
#' structured predictor model supplied through `impute`, for example
#' `impute = list(x = x ~ z)` or
#' `impute = list(x = x ~ z + relmat(1 | line, Q = Q))`. Family-aware
#' fixed-effect predictor models supplied with [impute_model()] cover binary,
#' ordered categorical, unordered categorical, strict proportion, zero-one
#' boundary proportion, denominator-aware beta-binomial proportion, count,
#' positive continuous, and semi-continuous predictors. The non-Gaussian
#' response routes support one binary `mi()` predictor modelled by
#' `family = binomial()` for `family = poisson()`, `binomial()`, `nbinom2()`,
#' `beta_family()`, `lognormal()`, `Gamma(link = "log")`, `student()`, and
#' `beta_binomial()`.
#'
#' Strict-proportion and zero-one boundary proportion `mi()` predictors
#' integrate the Beta prior with a fixed 15-node Gauss-Legendre rule. This is
#' not an adaptive rule or an accuracy guarantee for every Beta prior shape.
#' A successful fit warns with class `drmTMB_mi_quadrature_inaccurate` when the
#' estimated prior mean of a missing row is within 0.10 of 0 or 1. The warning
#' flags the limitation without changing the integration rule; treat that fit
#' as approximate. Absence of this warning does not certify quadrature accuracy.
#'
#' @param x A predictor in a supported missing-predictor route.
#'
#' @return `x`, so standard R model-frame construction can evaluate the marker.
#' @export
#'
#' @examples
#' bf(y ~ z + mi(x), sigma ~ 1)
mi <- function(x) {
  x
}

#' Deprecated known sampling covariance marker
#'
#' `meta_known_V()` is deprecated as a formula marker in `drmTMB 0.1.3.9000`.
#' Use [meta_V()] for known sampling variance or covariance. The deprecated
#' marker still routes to the same additive known-`V` likelihood path for
#' compatibility.
#'
#' @inheritParams meta_V
#'
#' @return A formula marker; never evaluated by users.
#' @keywords internal
#' @export
meta_known_V <- function(V) {
  warn_meta_known_v_deprecated()
  meta_V(V = V)
}

warn_meta_known_v_deprecated <- function() {
  .Deprecated(
    old = "meta_known_V()",
    new = "meta_V()",
    msg = paste(
      "`meta_known_V()` is deprecated as a drmTMB formula marker.",
      "Use `meta_V(V = V)` for known sampling variance or covariance."
    )
  )
  invisible(NULL)
}

#' Deprecated legacy known-covariance group effect marker
#'
#' `gr()` is deprecated as a public formula marker in `drmTMB 0.1.3.9000`.
#' Use [relmat()] for a validated lower-level user-supplied relatedness or
#' precision matrix, [animal()] for pedigree or additive-relatedness animal
#' models, [phylo()] for phylogenetic dependence, or [spatial()] for spatial
#' dependence. The exported `gr()` placeholder remains only for compatibility
#' with older design notes and should not be used in new model formulas.
#'
#' @param group Grouping factor.
#' @param cov Known covariance or precision structure.
#'
#' @return A formula marker; never evaluated by users.
#' @keywords internal
#' @export
gr <- function(group, cov) {
  if (missing(group)) {
    stop("`gr()` requires `group`.", call. = FALSE)
  }
  if (missing(cov)) {
    stop("`gr()` requires `cov`.", call. = FALSE)
  }
  .Deprecated(
    msg = paste(
      "`gr()` is deprecated as a public drmTMB formula marker.",
      "Use `relmat()` for lower-level known relatedness matrices,",
      "or `animal()`, `phylo()`, or `spatial()` for biological structured effects."
    )
  )
  invisible(NULL)
}

#' Animal-model structured-effect marker
#'
#' `animal()` marks pedigree or additive-relatedness animal-model syntax. It is
#' the biological front door for questions such as whether among-individual
#' additive genetic variance appears in the location `mu`, residual scale
#' `sigma`, shape or skewness, inflation, or a bivariate covariance. The fitted
#' routes are univariate Gaussian `mu` and `sigma` random intercepts from a
#' small pedigree data frame, precomputed additive relationship matrix `A`, or
#' inverse relationship matrix `Ainv`, for example
#' `animal(1 | id, pedigree = pedigree)` or
#' `animal(1 | id, Ainv = Ainv)`. Matching univariate `mu` and `sigma`
#' intercept terms estimate one animal-model mean-scale correlation. The first
#' bivariate Gaussian q=2 location covariance comes from matching labelled
#' terms in `mu1` and `mu2`, and the constant all-four q=4 location-scale block
#' comes from matching labelled terms in `mu1`,
#' `mu2`, `sigma1`, and `sigma2`, for example
#' `animal(1 | p | id, pedigree = pedigree)`. The pedigree route builds a dense
#' additive relationship matrix from `id`, `dam`, and `sire` columns. The
#' univariate Gaussian `mu` path also supports one numeric slope, for example
#' `animal(1 + x | id, pedigree = pedigree)`, as independent intercept and
#' slope fields with separate SDs and no intercept-slope correlation.
#' Large-pedigree sparse precision construction, multiple structured slopes,
#' slope correlations, predictor-dependent `corpair()` regression,
#' residual-scale structured slopes, and animal-model `sd*()` direct-SD grammar
#' are not supported.
#'
#' @param term Structured random-effect term, such as `1 | id` or
#'   `1 + x | id`.
#' @param pedigree Pedigree data frame with columns `id`, `dam`, and `sire`.
#' Unknown parents can be `NA`, `""`, or `"0"`. When a pedigree is supplied,
#' drmTMB builds
#'   a dense additive relationship matrix for Gaussian `mu` animal effects.
#' @param A Additive relatedness or covariance matrix for the supported
#'   univariate Gaussian `mu` path.
#' @param Ainv Sparse or dense inverse additive relatedness matrix for the supported
#' univariate Gaussian `mu` path.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' # Fitted: additive genetic variance in body size from a precomputed Ainv.
#' bf(body_size ~ age + sex + animal(1 | id, Ainv = Ainv),
#'   sigma ~ habitat
#' )
#'
#' # Fitted: the same route can build a small additive matrix from a pedigree.
#' bf(activity ~ treatment + animal(1 | id, pedigree = pedigree),
#'   sigma ~ treatment
#' )
animal <- function(term, pedigree = NULL, A = NULL, Ainv = NULL) {
  if (missing(term)) {
    stop("`animal()` requires `term`.", call. = FALSE)
  }
  # Count expressions so names in the formula need not exist yet.
  supplied <- c(
    !missing(pedigree) && !is.null(substitute(pedigree)),
    !missing(A) && !is.null(substitute(A)),
    !missing(Ainv) && !is.null(substitute(Ainv))
  )
  if (sum(supplied) != 1L) {
    stop("`animal()` requires exactly one of `pedigree`, `A`, or `Ainv`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Phylogenetic structured-effect marker
#'
#' `phylo()` marks user-facing syntax for phylogenetic dependence. The current
#' fitted paths support Gaussian location and residual-scale effects,
#' response-specific direct-SD formulas for location effects, labelled
#' bivariate Gaussian location-scale blocks, and single-axis ordinary Poisson
#' and NB2 location effects. Use `phylo(1 | species, tree = tree)` in
#' univariate Gaussian `mu`, univariate Gaussian `sigma`, ordinary Poisson `mu`,
#' or ordinary NB2 `mu`, `phylo(1 + x | species, tree = tree)` for the
#' supported unlabelled ordinary Poisson/NB2 count slope, one numeric univariate
#' Gaussian `mu` slope with independent intercept/slope SDs, matching
#' univariate Gaussian `mu` and
#' `sigma` intercept terms for a mean-scale phylogenetic correlation, matching
#' terms in bivariate Gaussian `mu1` and `mu2`, matching labelled all-four
#' intercept terms across Gaussian `mu1`, `mu2`, `sigma1`, and `sigma2`, or the
#' supported shared-label all-four one-slope model. A single
#' shared intercept label estimates the full q4 block; a `mu1`/`mu2` intercept
#' label plus a separate `sigma1`/`sigma2` intercept label estimates the
#' block-diagonal fallback. The all-four `phylo(1 + x | p | species, tree = tree)`
#' model has native point-fit/extractor evidence only; bridge parity,
#' intervals, coverage, REML, AI-REML, block-diagonal all-four slope layouts,
#' Gaussian multiple phylogenetic slopes, pure, labelled, or multiple
#' non-Gaussian phylogenetic slopes,
#' zero-inflated phylogenetic effects, and phylogenetic slope correlations
#' are not supported. The public `phylo()` API requires an ultrametric tree with
#' branch lengths and normalizes the Brownian covariance by the tree height,
#' the largest root-to-tip distance.
#' It builds a sparse precision over the non-root tips and ancestral nodes
#' from the tree-edge branch lengths. This augmented-node Brownian
#' representation follows the sparse \eqn{S^{-1}} approach described by Hadfield
#' and Nakagawa (2010), rather than forming the dense tip-level \eqn{A^{-1}}
#' matrix. Thus the latent Brownian field has unit variance at each tip, and the fitted
#' phylogenetic SD uses this unit-height convention.
#' Multiplying all branch lengths by a positive constant
#' leaves the normalized covariance unchanged. The supplied tree object is not
#' modified.
#'
#' @param term Structured random-effect term, currently `1 | species` or
#'   `1 + x | species`.
#' @param tree Ultrametric phylogeny input with branch lengths. Relative branch
#'   lengths determine the phylogenetic covariance; absolute tree height is
#'   normalized internally.
#' @param tolerance Relative tolerance for the ultrametricity check, applied as
#'   `tolerance * scale` where `scale` is the tree height (see
#'   `validate_phylo_tree()`). Defaults to `sqrt(.Machine$double.eps)`. Raise
#'   it only after confirming with
#'   `range(ape::node.depth.edgelength(tree)[seq_len(ape::Ntip(tree))])` that
#'   the tip-depth spread is genuinely negligible for the tree, not a real
#'   problem with it.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ z)
#' bf(count ~ x + phylo(1 | species, tree = tree))
#' bf(count ~ x + phylo(1 + x | species, tree = tree))
#' bf(y ~ x + phylo(1 | species, tree = tree, tolerance = 1e-4))
phylo <- function(term, tree, tolerance = sqrt(.Machine$double.eps)) {
  if (missing(term)) {
    stop("`phylo()` requires `term`.", call. = FALSE)
  }
  if (missing(tree)) {
    stop("`phylo()` requires `tree`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Temporal structure marker
#'
#' @description
#' `temporal()` adds a Gaussian temporal structure for repeated observations
#' within a sampled individual or site. `structure = "ar1"` uses finite integer
#' occasions and permits signed one-occasion persistence. `structure = "ou"`
#' uses finite numeric elapsed time and estimates a positive decay rate, so
#' correlation at a gap `d` is `exp(-decay * d)`. `structure = "homtoep"`
#' uses a common, complete, equally spaced integer schedule and estimates one
#' correlation for each discrete lag. It is a marginal covariance model: its
#' `sigma` is the total within-series SD, with no separately estimated iid
#' residual SD or temporal conditional mode. An ordinary `(1 | id)` may
#' accompany AR1 or OU to represent stable between-series differences separately
#' from persistent within-series deviations; it is deferred for homogeneous
#' Toeplitz covariance. Homogeneous Toeplitz fits provide likelihood-profile
#' intervals for mean regression coefficients only. Scale and lag-correlation
#' intervals remain unavailable.
#'
#' Development only: with `structure = "ou"`, `temporal()` may be paired with
#' `phylo(1 | species, tree = tree)` on the same grouping column. That fits a
#' stable tree-correlated species intercept plus independent within-species OU
#' deviations, reported as `sd_phylo_stable`, `sd_temporal` and
#' `decay_temporal`. The paired route refuses an ordinary `(1 | species)`
#' intercept (the stable component is already the phylogenetic term), needs
#' tree tips that exactly match the observed species, at least three species,
#' two distinct times per species and three distinct positive lags, and has
#' point estimates only: its intervals are not calibrated.
#'
#' @param term Temporal structure term, currently `1 | id`.
#' @param time Name of the integer occasion (`"ar1"` or `"homtoep"`) or
#'   numeric elapsed-time (`"ou"`) variable.
#' @param structure Temporal covariance structure: `"ar1"`, `"ou"`, or
#'   `"homtoep"`.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' bf(y ~ treatment + temporal(1 | id, time = occasion, structure = "ar1"),
#'    sigma ~ 1)
#' bf(y ~ treatment + temporal(1 | id, time = elapsed, structure = "ou"),
#'    sigma ~ 1)
#' bf(y ~ treatment + temporal(1 | id, time = occasion, structure = "homtoep"),
#'    sigma ~ 1)
temporal <- function(term, time, structure = "ar1") {
  if (missing(term)) {
    stop("`temporal()` requires `term`.", call. = FALSE)
  }
  if (missing(time)) {
    stop("`temporal()` requires `time`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Bipartite phylogenetic interaction marker
#'
#' `phylo_interaction()` marks a pair-level phylogenetic interaction between two
#' partner clades. It is the friendly route for bipartite ecological-network
#' effects where rows are plant-pollinator, host-symbiont, predator-prey, or
#' other two-partner interactions. The currently supported model has a single
#' location random intercept whose latent precision is the sparse Kronecker
#' product of the two phylogenetic augmented precisions. Use
#' `relmat(1 | pair, Q = Q_pair)` as the lower-level user-supplied precision
#' escape hatch.
#'
#' This random-intercept model supports ordinary Gaussian, ordinary Poisson, and
#' ordinary NB2 location responses wherever a single structured `mu`
#' machinery is active. Binary/Bernoulli incidence models and additive models
#' that combine partner main phylogenies with the pair-level interaction are not
#' supported.
#'
#' @param term Structured pair random-effect term, currently
#'   `1 | partner1:partner2`.
#' @param tree1 Ultrametric phylogeny for the first partner clade.
#' @param tree2 Ultrametric phylogeny for the second partner clade.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' bf(
#'   count ~ x + phylo_interaction(
#'     1 | plant:pollinator,
#'     tree1 = plant_tree,
#'     tree2 = pollinator_tree
#'   )
#' )
phylo_interaction <- function(term, tree1, tree2) {
  if (missing(term)) {
    stop("`phylo_interaction()` requires `term`.", call. = FALSE)
  }
  if (missing(tree1)) {
    stop("`phylo_interaction()` requires `tree1`.", call. = FALSE)
  }
  if (missing(tree2)) {
    stop("`phylo_interaction()` requires `tree2`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Spatial structured-effect marker
#'
#' `spatial()` marks structured spatial dependence. The supported base model is
#' the univariate Gaussian location random intercept
#' `spatial(1 | site, coords = coords)`, where `coords` is a matrix or data
#' frame with one row per site or one row per observation. The univariate
#' Gaussian location path also supports one numeric slope,
#' `spatial(1 + x | site, coords = coords)`, as independent intercept and slope
#' fields with separate SDs and no intercept-slope correlation. Matching
#' labelled bivariate Gaussian `mu1`/`mu2` terms fit the supported q=2
#' coordinate-spatial location covariance, matching univariate Gaussian `mu` and
#' `sigma` intercept terms fit one spatial mean-scale correlation, and matching
#' labelled all-four `mu1`/`mu2`/`sigma1`/`sigma2` terms fit the supported constant
#' q=4 location-scale block. Fitted non-Gaussian spatial routes cover the
#' univariate student `mu` q=1 intercept or one-slope, ordinary Poisson and NB2
#' `mu` q=1 intercepts or one-slopes, zero-inflated Poisson `zi` q=1 intercept,
#' and the NB2 `sigma` q=1 one-slope, all at recovery grade: trust the point
#' estimate, not the interval.
#'
#' A precomputed mesh from [make_mesh()] is fitted for two routes only, with
#' kappa fixed at the value given to [make_mesh()]. The first is a univariate
#' Gaussian, unlabelled `mu` intercept with constant residual scale,
#' `bf(y ~ x + spatial(1 | site, mesh = mesh), sigma ~ 1)`; its point estimates
#' have recovery evidence for the tested designs, and intervals, coverage, and
#' the spatial range are not claimed. The second is the native Binomial `mu`
#' spatial intercept across logit, probit, and complementary log-log links.
#' Native Binomial mesh slopes also support coefficient-specific
#' predictor-dependent SD formulas for logit, probit, and complementary log-log
#' links, for example `spatial(0 + x | site, mesh = mesh)` with
#' `sd(site, level = "spatial", coef = "x") ~ z`. All three links have focused
#' point-recovery checks; the logit route also has output-workflow checks. No
#' interval-coverage or Julia parity claim is made. Any other mesh use,
#' including `sigma ~ z` with a Gaussian mesh term, a Gaussian mesh slope, a
#' labelled or bivariate mesh term, or another non-Gaussian family, is
#' rejected; use `coords = coords` for those models where a coordinate route
#' exists.
#' Multiple structured slopes, residual-scale structured slopes beyond the
#' supported NB2 slope, slope correlations, and predictor-dependent spatial
#' `corpair()` regression are not supported.
#'
#' The `coords =` route fits an exponential kernel, `exp(-dist / range)`, with
#' `range` fixed at the median positive pairwise distance between sites (the
#' value `drm_spatial_coords_precision()` computes). The range is not
#' estimated: only the sill (the spatial SD) and the residual nugget are
#' estimated, so a fit can have a lower log-likelihood than a model that also
#' estimates the range. If you need a different range or kernel, build the
#' covariance yourself and pass it through [relmat()] with `K =`, which is the
#' more flexible route. For the same Gaussian mean model with `coords =`,
#' `DRModels.jl` also fixes the range at the median positive pairwise distance
#' between sites.
#'
#' @param term Structured random-effect term, such as `1 | site`.
#' @param coords Coordinate object, such as a data frame or matrix of spatial
#'   coordinates.
#' @param mesh A fixed-kappa mesh object from [make_mesh()]. Fitted only for the
#'   univariate Gaussian `mu` intercept with `sigma ~ 1` and the native Binomial
#'   `mu` spatial intercept or slope routes; see Description.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' # Fitted for univariate Gaussian mu with coords:
#' bf(y ~ x + spatial(1 | site, coords = coords), sigma ~ z)
#' # Supported q=2 bivariate spatial location block:
#' bf(
#'   mu1 = y1 ~ x + spatial(1 | p | site, coords = coords),
#'   mu2 = y2 ~ x + spatial(1 | p | site, coords = coords),
#'   sigma1 = ~ 1,
#'   sigma2 = ~ 1,
#'   rho12 = ~ 1
#' )
#' # Fixed-kappa mesh intercept (mesh from make_mesh()); requires sigma ~ 1:
#' bf(y ~ x + spatial(1 | site, mesh = mesh), sigma ~ 1)
#' # Native Binomial logit mesh slope with a predictor-dependent SD:
#' bf(
#'   y ~ x + spatial(0 + x | site, mesh = mesh),
#'   sd(site, level = "spatial", coef = "x") ~ z
#' )
spatial <- function(term, coords = NULL, mesh = NULL) {
  if (missing(term)) {
    stop("`spatial()` requires `term`.", call. = FALSE)
  }
  supplied <- c(
    !missing(coords) && !is.null(substitute(coords)),
    !missing(mesh) && !is.null(substitute(mesh))
  )
  if (sum(supplied) != 1L) {
    stop("`spatial()` requires exactly one of `coords` or `mesh`.", call. = FALSE)
  }
  invisible(NULL)
}

#' User-supplied relatedness structured-effect marker
#'
#' `relmat()` marks syntax for a validated user-supplied relatedness matrix. It
#' is the lower-level route for latent group-level dependence structures that
#' are not best named as `animal()`, `phylo()`, or `spatial()`: for example a
#' genomic relationship matrix, a laboratory relatedness kernel, or a graph,
#' river-network, areal, or Gaussian Markov random-field precision matrix built
#' outside `drmTMB` and checked by the analyst. If the matrix is known sampling
#' covariance among observed estimates, use [meta_V()] instead.
#'
#' Use `K` for a covariance or relatedness matrix and `Q` for an inverse
#' covariance or precision matrix. A correlation matrix with diagonal 1 is a
#' natural `K` input because the fitted relatedness SD supplies the latent
#' variance scale. The fitted known-matrix routes are a univariate Gaussian
#' `mu` random intercept, for example
#' `relmat(1 | line, Q = Q)`, the first bivariate Gaussian q=2 location
#' covariance from matching labelled terms in `mu1` and `mu2`, matching
#' univariate Gaussian `mu` and `sigma` intercept terms estimate one
#' relatedness mean-scale correlation, and the constant all-four q=4
#' location-scale block comes from matching labelled terms in `mu1`, `mu2`,
#' `sigma1`, and `sigma2`, for example `relmat(1 | p | line, Q = Q)`. The exact
#' bivariate Gaussian REML exception requires matching labelled
#' `relmat(1 | p | line, K = K)` location intercepts in `mu1` and `mu2`, the
#' same named supplied covariance `K`, intercept-only residual formulas,
#' complete pairs, unit weights, and no additional model layer. This exception
#' has point-estimate recovery evidence only; bivariate `Q`, slopes, models
#' with more than two structured coefficient axes, intervals,
#' and coverage remain outside it. The
#' univariate Gaussian `mu` path also
#' supports one numeric slope, for example `relmat(1 + x | line, Q = Q)`, as
#' independent intercept and slope fields with separate SDs and no
#' intercept-slope correlation. The exact one-axis `sigma` one-slope route is also
#' fitted for `K` and `Q`. Bivariate labelled maximum-likelihood models are
#' supported with 2, 4, 6, or 12 structured coefficient axes;
#' additional structured-slope layouts, structured slope correlations,
#' predictor-dependent `corpair()` regression, and relatedness `sd*()`
#' direct-SD grammar are not supported.
#' `relmat()` is
#' intentionally separate from [meta_V()], which adds known sampling covariance
#' among observations, and from residual `rho12`, which models
#' within-observation bivariate residual correlation.
#'
#' @param term Structured random-effect term, such as `1 | id` or
#'   `1 + x | id`.
#' @param K Known relatedness or covariance matrix for the documented fitted
#'   univariate and bivariate routes.
#' @param Q Known precision or inverse covariance matrix for the documented
#'   fitted routes. The exact bivariate REML exception requires `K`; bivariate
#'   `Q` remains available under ML.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' # Fitted: a genomic relatedness matrix for among-line genetic variance.
#' bf(seed_mass ~ temperature + relmat(1 | line, K = G),
#'   sigma ~ temperature
#' )
#'
#' # Fitted: a user-built sparse precision for another dependence structure.
#' bf(growth ~ treatment + relmat(1 | plot, Q = Q_plot),
#'   sigma ~ treatment
#' )
relmat <- function(term, K = NULL, Q = NULL) {
  if (missing(term)) {
    stop("`relmat()` requires `term`.", call. = FALSE)
  }
  supplied <- c(
    !missing(K) && !is.null(substitute(K)),
    !missing(Q) && !is.null(substitute(Q))
  )
  if (sum(supplied) != 1L) {
    stop("`relmat()` requires exactly one of `K` or `Q`.", call. = FALSE)
  }
  invisible(NULL)
}

#' Latent random-effect correlation formula marker
#'
#' `corpair()` marks predictor-dependent latent random-effect correlations. It
#' is distinct from residual `rho12` and from the [corpairs()] extractor.
#' Residual within-observation correlation is already available through
#' `rho12 = ~ x` in [bf()]; the `corpair()` LHS marker is for predictor-dependent
#' latent random effects.
#' For bivariate Gaussian models with matching labelled `mu1`/`mu2` random
#' intercepts, q=2 location-location regressions are fitted at the group and
#' phylogenetic levels:
#' `corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~ x`
#' and
#' `corpair(species, level = "phylogenetic", block = "p", from = "mu1", to = "mu2") ~ ecology`.
#' Predictors must be constant within the grouping factor. Spatial
#' `corpair()` regressions, location-scale `corpair()` regressions,
#' scale-scale `corpair()` regressions, and q=4 `corpair()` regressions are
#' not supported.
#' The phylogenetic q=2 route uses a positive-definite two-field loading
#' contract for the whole tree-coupled species block.
#'
#' @param group Grouping factor for the latent covariance block.
#' @param level Optional latent correlation level, such as `"group"`,
#'   `"phylogenetic"`, or `"spatial"`.
#' @param block Optional covariance-block label, such as `"p"`.
#' @param class Optional latent correlation class: `"location-location"`,
#'   `"location-scale"`, or `"scale-scale"`. This is an extraction-oriented
#' shorthand and does not select a q=4 correlation-regression model.
#' @param from,to Optional endpoint-specific distributional parameters, such as
#' `"mu1"` and `"mu2"` for the supported q=2 targets. Other endpoint
#' combinations are not supported.
#'
#' @return A formula marker; never evaluated by users.
#' @export
#'
#' @examples
#' bf(corpair(id, level = "group", block = "p",
#'   from = "mu1", to = "mu2") ~ ecology)
#'
#' # fitted q=2 phylogenetic sibling
#' bf(corpair(species, level = "phylogenetic", block = "p",
#'   from = "mu1", to = "mu2") ~ ecology)
corpair <- function(
  group,
  level = NULL,
  block = NULL,
  class = NULL,
  from = NULL,
  to = NULL
) {
  invisible(NULL)
}
