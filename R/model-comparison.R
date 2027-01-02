# model-comparison.R -- AICc and the nested likelihood-ratio test.
#
# Ported from DRM.jl `src/comparison.jl` at pin 430ef64cc (#1117):
#   * `aicc()`       <- comparison.jl:209-215 (`aicc(fit)`), with `aic` from
#                       gaussian_core.jl:1940-1944 and `dof` from
#                       gaussian_core.jl:1897 (`dof(fit) = length(fit.theta)`).
#   * `drm_lrtest()` <- comparison.jl:65-78 (`lrtest(reduced, full)`), its REML
#                       guard (:133-142), MAP guard (:151-158), and the boundary
#                       variance-component warning (:101-114).
#
# `weights()` needs no port: `weights.drmTMB()` (R/methods.R) already returns
# the prior observation weights, which DRM.jl's `weights(fit)` (comparison.jl:231)
# only approximates with `ones(nobs(fit))`. DRM.jl's `_marginal_compare_guard`
# (comparison.jl:162-168, VA vs Laplace) has no counterpart because drmTMB fits
# carry no variational marginal.
#
# `drm_lrtest()` is deliberately NOT exported. `anova.drmTMB()` (R/methods.R)
# calls it through `drm_anova_lrt()` below (#1240); `anova()` on an
# `engine = "julia"` fit still refuses.
#
# `update.drmTMB()` replays the stored drmTMB() call; a new bf() replaces
# `call$formula` directly (stats::update.default() cannot, because it routes
# through update(formula(fit), formula.) and formula(<drmTMB>) is drm_formula).

#' Corrected Akaike information criterion (AICc)
#'
#' Small-sample (second-order) correction to [AIC()]:
#'
#' \deqn{\mathrm{AICc} = \mathrm{AIC} + \frac{2k(k + 1)}{n - k - 1}}
#'
#' with \eqn{k} the number of estimated parameters (the `"df"` attribute of
#' [logLik()]) and \eqn{n} the number of observations (the `"nobs"` attribute).
#' The correction is strictly positive, so `aicc(fit) > AIC(fit)`, and it
#' vanishes as \eqn{n \to \infty}. Prefer AICc over AIC when \eqn{n / k} is
#' small (a common rule of thumb is \eqn{n / k < 40}). Like AIC, AICc compares
#' models fit by maximum likelihood on the same data; lower is better.
#' For a `drmTMB` fit \eqn{n} is [nobs()], which includes rows whose prior weight
#' is zero, whereas [BIC()] on an `engine = "tmb"` fit counts only rows with
#' weight above zero.
#' For penalized / MAP fits, AICc is returned with a warning as a diagnostic:
#' it uses the unpenalized data log-likelihood at the penalized estimate and a
#' nominal parameter count, not an estimated effective degrees of freedom.
#'
#' This is the R port of DRM.jl's `aicc(fit)` (`src/comparison.jl`); the two
#' agree to `1e-8` on the same fit.
#'
#' @param object A fitted `drmTMB` model (either engine), or any object whose
#'   [logLik()] method reports `"df"` and `"nobs"` attributes.
#' @param ... Unused; present for S3 consistency.
#' @param test Present only so `anova.drmTMB_julia()` matches the signature of
#'   [stats::anova()]; it is never consulted, because that method refuses.
#'
#' @return A single number. When \eqn{n - k - 1 \le 0} (too few observations
#'   for the correction to be defined -- a saturated or near-saturated model)
#'   the value is `Inf`, as in DRM.jl.
#'
#' @details
#' On a REML fit the same caveat as [AIC()] applies and the same warning is
#' emitted: the restricted likelihood is comparable only across models with
#' identical fixed effects. This holds for both engines: `engine = "julia"`
#' fits have their own `aicc()`, [AIC()] and [BIC()] methods that run the same
#' REML guard before computing the value. Experimental MSPL fits do not expose a likelihood
#' and error, as they do for [AIC()]. For penalized / MAP fits, AICc, [AIC()],
#' and [BIC()] return warning-labeled diagnostics, not standard ML information
#' criteria; ordinary model selection requires refits without priors or
#' penalties. Likelihood-ratio tests warn and refuse penalized fits because
#' their usual reference distributions do not apply.
#'
#' @seealso [AIC()], [BIC()], [logLik()]
#'
#' @examples
#' \donttest{
#' set.seed(1)
#' n <- 60
#' x <- rnorm(n)
#' dat <- data.frame(y = 0.5 - 0.8 * x + exp(-0.3 + 0.4 * x) * rnorm(n), x = x)
#' fit <- drmTMB(bf(y ~ x, sigma ~ x), family = gaussian(), data = dat)
#' aicc(fit) > AIC(fit)   # the correction is strictly positive
#' }
#' @name model-comparison
#' @export
aicc <- function(object, ...) {
  UseMethod("aicc")
}

#' @rdname model-comparison
#' @export
aicc.default <- function(object, ...) {
  ll <- stats::logLik(object)
  drm_aicc_from_loglik(
    as.numeric(ll),
    attr(ll, "df"),
    attr(ll, "nobs"),
    what = class(object)[[1L]]
  )
}

#' @rdname model-comparison
#' @export
aicc.drmTMB <- function(object, ...) {
  drm_abort_mspl_inference(object, "aicc")
  drm_warn_ic_convergence_status(list(object), "AICc")
  drm_warn_information_criterion(list(object), "AICc")
  drm_aicc_from_loglik(object$logLik, object$df, object$nobs, what = "drmTMB")
}

#' @rdname model-comparison
#' @export
aicc.drmTMB_julia <- function(object, ...) {
  drm_warn_ic_convergence_status(list(object), "AICc")
  drm_warn_information_criterion(list(object), "AICc")
  drm_muffle_ic_convergence_warning(NextMethod())
}

# AIC(), BIC() and aicc() on an `engine = "julia"` fit warn once themselves
# and then defer to the stats default, which calls logLik() on every fit. The
# nested logLik() warning is dropped so each call warns once (#1892).
drm_muffle_ic_convergence_warning <- function(expr) {
  withCallingHandlers(
    expr,
    drmTMB_ic_convergence_warning = function(w) invokeRestart("muffleWarning")
  )
}

# AICc from its three ingredients. DRM.jl comparison.jl:209-215:
#   k = dof(fit); n = nobs(fit)
#   n - k - 1 > 0 || return Inf
#   aic(fit) + 2 * k * (k + 1) / (n - k - 1)
drm_aicc_from_loglik <- function(loglik, k, n, what = "object") {
  if (is.null(k) || is.null(n)) {
    cli::cli_abort(
      "{.fn aicc} needs a {.fn logLik} method that reports {.code df} and {.code nobs} attributes; {.cls {what}} does not."
    )
  }
  loglik <- as.numeric(loglik)
  k <- as.numeric(k)
  n <- as.numeric(n)
  aic <- -2 * loglik + 2 * k
  if (n - k - 1 <= 0) {
    return(Inf)
  }
  aic + 2 * k * (k + 1) / (n - k - 1)
}

# Response values that entered the likelihood, one row per observation.
# `model$y` survives `keep_data = FALSE`. Unobserved responses kept by
# `miss_control(response = "include")` are masked and dropped. Julia fits store
# no response here and are not compared (#1661).
drm_likelihood_response <- function(object) {
  model <- object$model
  mask <- function(y, observed) {
    if (length(observed) == length(y)) {
      y[!observed] <- NA
    }
    y
  }
  miss <- object$missing_data
  if (!is.null(model$y1)) {
    out <- data.frame(
      y1 = mask(model$y1, miss$observed_y1),
      y2 = mask(model$y2, miss$observed_y2)
    )
    keep <- !is.na(out$y1) | !is.na(out$y2)
  } else if (!is.null(model$y)) {
    out <- data.frame(y = mask(model$y, miss$observed_y))
    out$trials <- model$trials
    keep <- !is.na(out$y)
  } else {
    return(NULL)
  }
  # Row numbers in the data given to drmTMB(). `model$keep` marks the rows that
  # were not dropped; it survives `keep_data = FALSE` and
  # `keep_model_frame = FALSE`.
  rows <- which(as.logical(model$keep))
  # One kept input row per likelihood row lets a masked response be left out.
  # Otherwise (aggregated rows) all kept input rows stand for the fit.
  rows <- if (length(rows) == nrow(out)) rows[keep] else rows
  # Row names of the kept rows, from the stored data or else a model frame.
  # A data frame keeps its row names when rows are removed; a tibble does not.
  row_names <- NULL
  for (frame in c(list(object$data), unname(model$model_frame))) {
    if (is.data.frame(frame) && nrow(frame) == nrow(out)) {
      row_names <- rownames(frame)[keep]
      break
    }
  }
  columns <- lapply(drm_likelihood_columns(model, nrow(out)), `[`, keep)
  list(
    response = out[keep, , drop = FALSE],
    known = lapply(drm_known_row_values(model, nrow(out)), `[`, keep),
    known_matrix = drm_known_v_matrix(model, keep),
    columns = columns,
    # Every input column at the likelihood rows, or the model-frame columns when
    # the data were not kept.
    recorded = drm_input_columns(model$input_data, rows) %||% columns,
    used = drm_likelihood_variables(object),
    rows = if (is.null(model$keep)) NULL else rows,
    row_names = row_names,
    n_input = length(model$keep)
  )
}

# Known inputs of the likelihood with one value per row that need not be data
# columns: the sampling variances of `meta_V()` (zero without it, two per row
# for a bivariate fit) and the place of each row in a mesh. The place is given
# by one number, a fixed combination of the row's projection weights.
drm_known_row_values <- function(model, n) {
  v <- model$V_known_diag
  out <- list()
  if (length(v) == n) {
    out$V <- as.numeric(v)
  } else if (length(v) == 2L * n) {
    out$V1 <- as.numeric(v[seq(1L, by = 2L, length.out = n)])
    out$V2 <- as.numeric(v[seq(2L, by = 2L, length.out = n)])
  }
  projection <- model$structured$mesh_spatial_mu$projection
  if (!is.null(projection) && nrow(projection) == n) {
    out$mesh <- as.numeric(projection %*% cos(seq_len(ncol(projection))))
  }
  out
}

# The full `meta_V()` matrix at the rows in `keep`, NULL when it is diagonal.
drm_known_v_matrix <- function(model, keep) {
  if (!identical(model$V_known_type, "matrix")) {
    return(NULL)
  }
  per_row <- nrow(model$V_known) / length(keep)
  model$V_known[rep(keep, each = per_row), rep(keep, each = per_row), drop = FALSE]
}

# Are the known sampling covariance matrices of two fits the same once the rows
# are put in one order? `values` are the compared columns of each fit. NA when
# rows with equal values leave the order open.
drm_same_known_matrix <- function(a, b, values_a, values_b) {
  if (is.null(a$known_matrix) && is.null(b$known_matrix)) {
    return(TRUE)
  }
  if (is.null(a$known_matrix) || is.null(b$known_matrix)) {
    return(FALSE)
  }
  ordered <- function(x, values) {
    rows <- do.call(order, unname(as.list(values)))
    per_row <- nrow(x$known_matrix) / length(rows)
    index <- as.vector(outer(seq_len(per_row), (rows - 1L) * per_row, `+`))
    unname(x$known_matrix[index, index])
  }
  if (
    isTRUE(all.equal(unname(a$known_matrix), unname(b$known_matrix))) ||
      isTRUE(all.equal(ordered(a, values_a), ordered(b, values_b)))
  ) {
    return(TRUE)
  }
  if (anyDuplicated(as.data.frame(unname(values_a))) > 0L) NA else FALSE
}

# Do two structured terms use the same known matrix, tree or coordinates? The
# precision matrices are compared by label. When they differ, the covariances of
# the levels in the data decide, because one matrix may hold more levels or
# number the nodes of a tree in another way. NA when that is too large to do.
drm_same_known_structure <- function(s, t) {
  q_s <- s$precision$precision
  q_t <- t$precision$precision
  order_t <- match(s$node_labels, t$node_labels)
  if (identical(dim(q_s), dim(q_t)) && !anyNA(order_t) && !anyDuplicated(order_t)) {
    gap <- max(abs(q_s - q_t[order_t, order_t]))
    if (gap <= 1e-8 * max(abs(q_s))) {
      return(TRUE)
    }
  }
  if (identical(s$structure, "mesh")) {
    return(FALSE)
  }
  levels <- intersect(
    unique(s$node_labels[s$observation_node_index]),
    unique(t$node_labels[t$observation_node_index])
  )
  if (length(levels) * max(nrow(q_s), nrow(q_t)) > 2e7) {
    return(NA)
  }
  covariance <- function(q, labels) {
    at <- match(levels, labels)
    unit <- matrix(0, nrow(q), length(at))
    unit[cbind(at, seq_along(at))] <- 1
    unname(as.matrix(Matrix::solve(q, unit))[at, , drop = FALSE])
  }
  isTRUE(all.equal(
    covariance(q_s, s$node_labels), covariance(q_t, t$node_labels),
    tolerance = 1e-6
  ))
}

# Labels of the structured terms that both models hold but with another known
# matrix, tree, mesh or set of coordinates. Attribute `unknown` holds the terms
# that could not be compared.
drm_different_known_structures <- function(a, b, types = NULL) {
  different <- unknown <- character()
  for (slot in intersect(names(a$structured), names(b$structured))) {
    s <- a$structured[[slot]]
    t <- b$structured[[slot]]
    if (
      !is.list(s) || !is.list(t) || !isTRUE(s$has) || !isTRUE(t$has) ||
        is.null(s$precision$precision) || is.null(t$precision$precision) ||
        !identical(s$type, t$type) || !identical(s$group, t$group) ||
        !(is.null(types) || s$type %in% types)
    ) {
      next
    }
    same <- drm_same_known_structure(s, t)
    if (is.na(same)) {
      unknown <- c(unknown, s$label[[1L]])
    } else if (!same) {
      different <- c(different, s$label[[1L]])
    }
  }
  structure(unique(different), unknown = unique(unknown))
}

# Columns of the input data at `rows`, as plain vectors. A matrix column gives
# one vector per matrix column; a list column cannot be compared and is left out.
drm_input_columns <- function(data, rows) {
  if (!is.data.frame(data) || length(rows) == 0L) {
    return(NULL)
  }
  out <- list()
  for (name in names(data)) {
    x <- data[[name]]
    if (is.factor(x)) x <- as.character(x)
    if (is.matrix(x) && is.atomic(x)) {
      parts <- lapply(seq_len(ncol(x)), function(j) as.vector(x[rows, j]))
      names(parts) <- paste0(name, "[", seq_along(parts), "]")
      out <- c(out, parts)
    } else if (is.atomic(x) && is.null(dim(x))) {
      out[[name]] <- as.vector(x)[rows]
    }
  }
  out
}

# Data columns that the likelihood of a fit reads: the names in its formulas and
# in `impute`. Without the input data the names that are not columns cannot be
# told from objects such as a relatedness matrix, so all names are returned.
drm_likelihood_variables <- function(object) {
  used <- drm_call_names(c(object$formula$calls, list(object$call$impute)))$values
  data <- object$model$input_data
  if (!is.data.frame(data)) {
    # The left-hand side of `sigma ~ x` names a parameter, not a variable.
    return(setdiff(used, names(object$coefficients)))
  }
  unlist(lapply(intersect(used, names(data)), function(name) {
    x <- data[[name]]
    if (is.matrix(x)) paste0(name, "[", seq_len(ncol(x)), "]") else name
  }))
}

# Plain model-frame columns by name, pooled over the distributional parameters.
# Group-level `sd()` and correlation frames are left out (their rows are not
# observations), and so are matrix columns such as poly(). Factors become
# character so that unused levels do not matter. Empty when
# `keep_model_frame = FALSE`.
drm_likelihood_columns <- function(model, n) {
  frames <- model$model_frame
  row_level <- grepl("^(mu|sigma|nu|zi|hu|zoi|coi|rho)[0-9]*$", names(frames))
  out <- list()
  for (frame in frames[row_level]) {
    if (!is.data.frame(frame) || nrow(frame) != n) {
      next
    }
    for (name in setdiff(names(frame), names(out))) {
      x <- frame[[name]]
      if (is.atomic(x) && is.null(dim(x))) {
        out[[name]] <- if (is.factor(x)) as.character(x) else as.vector(x)
      }
    }
  }
  out
}

# Do two fits hold the same values at every row number that both kept?
drm_same_row_order <- function(a, b, shared) {
  # Aggregated rows have no row number of their own; take the order as equal.
  if (
    length(a$rows) != nrow(a$response) || length(b$rows) != nrow(b$response)
  ) {
    return(TRUE)
  }
  both <- intersect(a$rows, b$rows)
  values <- function(x) {
    lapply(c(x$response, x$columns[shared]), `[`, match(both, x$rows))
  }
  isTRUE(all.equal(values(a), values(b), check.attributes = FALSE))
}

# Are the values of `x` and `y`, two lists of equally named columns, the same
# set of rows? The rows are sorted, so their order does not matter.
drm_same_row_values <- function(x, y) {
  sorted <- function(values) {
    values <- unname(as.list(values))
    rows <- do.call(order, values)
    lapply(values, `[`, rows)
  }
  isTRUE(all.equal(sorted(x), sorted(y), check.attributes = FALSE))
}

# Columns that both lists hold in the same mode. A column held as a number in
# one fit and as a factor in the other is not compared.
drm_comparable_columns <- function(x, y) {
  shared <- intersect(names(x), names(y))
  shared[vapply(
    shared,
    function(name) mode(x[[name]]) == mode(y[[name]]),
    logical(1L)
  )]
}

# Would fit `a` be the same fit on the rows of `b`? TRUE when the rows of `b`
# hold the same values of the response and of every variable that `a` reads,
# FALSE when they do not, NA when `b` does not hold all those variables.
drm_fit_holds_on_rows <- function(a, b) {
  shared <- intersect(a$used, drm_comparable_columns(a$recorded, b$recorded))
  # Aggregated rows are not input rows; the response is then compared through
  # its input columns only.
  with_response <- all(
    length(a$rows) == nrow(a$response), length(b$rows) == nrow(b$response)
  )
  if (length(shared) == 0L && !with_response) {
    return(NA)
  }
  values <- function(x) {
    c(if (with_response) c(x$response, x$known), x$recorded[shared])
  }
  if (!drm_same_row_values(values(a), values(b))) {
    return(FALSE)
  }
  if (all(a$used %in% shared)) TRUE else NA
}

# Different values prove different observations. The response is compared
# together with every model-frame column that both fits hold, because responses
# alone often match for binary or count data (#1661).
#
# Equal values there do not prove the same rows: responses tie, a model may hold
# a predictor only as a matrix (`poly(x, 2)`), and the model frames may have been
# dropped. The input data settle it. The comparison is valid when one of the two
# models would be the same fit on the rows of the other: those rows then hold the
# same response and the same values of every variable that model reads. Row
# order, row names, renumbering and the class of the data do not matter for this,
# and nor do ties. When neither model would be, or when a variable that both
# read differs, the pair is refused.
#
# Known sampling variances from `meta_V()` and the places of the rows in a mesh
# are compared with the response, because they need not be data columns. The
# known matrix, tree or coordinates of a structured term that both models hold
# are compared at the end.
#
# With `keep_data = FALSE`, or when a variable is not in the other data frame,
# less is known, and the row names and numbers are used:
#
# * equal row names that are not just 1..n (a tibble, or renumbered rows) are the
#   same rows, because a data frame keeps its row names when rows are removed or
#   sorted;
# * different numbers of the kept rows are refused when both inputs have the
#   same number of rows in the same order. The order is known to differ when a
#   row number that both fits kept holds different values.
#
# When this does not settle it, the test goes ahead with a warning. It is left
# out only when nothing speaks against the same rows and no compared row occurs
# twice.
drm_abort_unless_same_likelihood_rows <- function(a, b, fn) {
  drm_abort_unless_same_rows(a, b, fn)
  different <- drm_different_known_structures(a$model, b$model)
  if (length(different) > 0L) {
    drm_abort_known_inputs(fn, paste0(
      "The term `", different[[1L]],
      "` has another known matrix, tree, mesh or set of coordinates in the two fits."
    ))
  }
  unknown <- attr(different, "unknown")
  if (length(unknown) > 0L) {
    cli::cli_warn(
      c(
        "{.fn {fn}}: could not confirm that the two fits use the same known matrix or tree.",
        "x" = "The matrices of {.code {unknown}} differ in size or labels and are too large to compare."
      ),
      class = "drmTMB_lrt_rows_unconfirmed"
    )
  }
  invisible(NULL)
}

drm_abort_known_inputs <- function(fn, reason) {
  cli::cli_abort(
    c(
      "{.fn {fn}}: the two fits do not use the same known inputs.",
      "x" = "{reason}",
      "i" = "A likelihood ratio needs one set of observations with one set of known variances and matrices in both fits.",
      "i" = "If only one fit has {.fn meta_V}, use the same {.fn meta_V} term in both, or compare the two with {.fn AIC}."
    ),
    class = c("drmTMB_lrt_known_input_mismatch", "drmTMB_lrt_row_mismatch")
  )
}

drm_abort_unless_same_rows <- function(a, b, fn) {
  a <- drm_likelihood_response(a)
  b <- drm_likelihood_response(b)
  if (
    is.null(a) ||
      is.null(b) ||
      !identical(names(a$response), names(b$response))
  ) {
    return(invisible(NULL))
  }
  shared <- drm_comparable_columns(a$columns, b$columns)
  known <- intersect(names(a$known), names(b$known))
  a$known <- a$known[known]
  b$known <- b$known[known]
  compared <- function(x) c(x$response, x$known, x$columns[shared])
  same_known_matrix <- TRUE
  reason <- if (!drm_same_row_values(a$response, b$response)) {
    "The response values that entered the two likelihoods differ."
  } else if (!drm_same_row_values(c(a$response, a$known), c(b$response, b$known))) {
    drm_abort_known_inputs(fn, paste(
      "The response values match, but the known sampling variances from",
      "`meta_V()` or the mesh locations that go with them differ."
    ))
  } else if (!drm_same_row_values(compared(a), compared(b))) {
    "The response values match, but the predictor values that go with them differ."
  }
  if (is.null(reason)) {
    same_known_matrix <- drm_same_known_matrix(a, b, compared(a), compared(b))
    if (isFALSE(same_known_matrix)) {
      drm_abort_known_inputs(
        fn, "The known sampling covariances from `meta_V()` differ."
      )
    }
  }
  if (is.null(reason) && isTRUE(same_known_matrix)) {
    a_holds <- drm_fit_holds_on_rows(a, b)
    b_holds <- drm_fit_holds_on_rows(b, a)
    if (isTRUE(a_holds) || isTRUE(b_holds)) {
      return(invisible(NULL))
    }
    both <- a
    both$used <- intersect(a$used, b$used)
    values_differ <- (isFALSE(a_holds) && isFALSE(b_holds)) ||
      isFALSE(drm_fit_holds_on_rows(both, b))

    numbered <- function(x) all(grepl("^[0-9]+$", x$row_names))
    names_known <- !is.null(a$row_names) && !is.null(b$row_names) &&
      numbered(a) == numbered(b)
    names_match <- names_known && setequal(a$row_names, b$row_names)
    if (
      names_match && !values_differ &&
        !setequal(a$row_names, as.character(seq_along(a$row_names)))
    ) {
      return(invisible(NULL))
    }
    rows_known <- !is.null(a$rows) && !is.null(b$rows) &&
      identical(a$n_input, b$n_input)
    rows_differ <- rows_known && !setequal(a$rows, b$rows)
    if (rows_differ && drm_same_row_order(a, b, shared)) {
      only_a <- setdiff(a$rows, b$rows)
      only_b <- setdiff(b$rows, a$rows)
      reason <- paste0(
        "The compared values match, but the fits kept different row numbers of ",
        "their input data (row ", paste(utils::head(only_a, 5L), collapse = ", "),
        if (length(only_a) > 5L) ", ...",
        " in one fit only, row ", paste(utils::head(only_b, 5L), collapse = ", "),
        if (length(only_b) > 5L) ", ...",
        " in the other only)."
      )
    } else if (values_differ) {
      reason <- "The response values match, but in the data given to the two fits the predictor values that go with them differ."
    }
  }
  if (is.null(reason)) {
    unconfirmed <- if (is.na(same_known_matrix)) {
      "The known sampling covariances from `meta_V()` are in a different order, and rows with equal values leave open which rows belong together."
    } else if (rows_differ) {
      "The fits were given their rows in a different order and dropped some, and row names do not settle which rows they share."
    } else if (names_known && !names_match) {
      "The rows of the two fits have different row names, so the two data frames may hold different rows."
    } else if (anyDuplicated(as.data.frame(unname(compared(a)))) > 0L) {
      "Some rows hold the same compared values, and the fits store nothing else that tells which rows they used."
    }
    if (!is.null(unconfirmed)) {
      cli::cli_warn(
        c(
          "{.fn {fn}}: could not confirm that the two fits use the same rows.",
          "x" = "{unconfirmed}",
          "i" = "The response values and shared predictor values match, which does not prove the same rows when values tie.",
          "i" = "To be sure, fit both models to one data frame without incomplete rows, and keep the data in the fits ({.code keep_data = TRUE}, the default)."
        ),
        class = "drmTMB_lrt_rows_unconfirmed"
      )
    }
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "{.fn {fn}}: the two fits do not use the same rows.",
      "x" = reason,
      "i" = "A likelihood ratio needs one set of observations. Missing values must drop the same rows in both fits.",
      "i" = "Drop the incomplete rows first and fit both models to that one data frame."
    ),
    class = "drmTMB_lrt_row_mismatch"
  )
}

# Nested likelihood-ratio test for two ML fits on the same data.
# DRM.jl comparison.jl:65-78:
#   dof     = dof(full) - dof(reduced)          (must be > 0)
#   statistic = 2 * (loglik(full) - loglik(reduced))
#   pvalue  = ccdf(Chisq(dof), max(statistic, 0))
# Returns list(statistic, df, p.value) -- DRM.jl's (statistic, dof, pvalue).
# A negative statistic (the reduced fit is better: not nested, or one fit did
# not converge) is returned as-is; only the p-value clamps it at zero.
# test = "bootstrap" (FX6b / #1559 / #1560) replaces the reference p-value
# with a parametric bootstrap from the reduced (null) fit.
drm_lrtest <- function(reduced, full, test = NULL, nsim = 199L, seed = NULL) {
  drm_abort_mspl_inference(reduced, "lrtest")
  drm_abort_mspl_inference(full, "lrtest")
  kind <- drm_lrt_test_kind(test)
  drm_lrtest_map_guard(reduced, full)
  ll_reduced <- drm_stored_loglik(reduced)
  ll_full <- drm_stored_loglik(full)
  n_reduced <- attr(ll_reduced, "nobs")
  n_full <- attr(ll_full, "nobs")
  if (!identical(as.numeric(n_reduced), as.numeric(n_full))) {
    cli::cli_abort(
      "{.fn lrtest}: the two fits use different numbers of observations ({n_reduced} vs {n_full}); a likelihood ratio needs the same data."
    )
  }
  drm_abort_unless_same_likelihood_rows(reduced, full, "lrtest")
  drm_lrtest_weights_guard(reduced, full)
  drm_lrtest_reml_guard(reduced, full)
  df <- as.numeric(attr(ll_full, "df")) - as.numeric(attr(ll_reduced, "df"))
  if (!isTRUE(df > 0)) {
    cli::cli_abort(
      c(
        "{.fn lrtest}: {.arg full} must have more parameters than {.arg reduced}.",
        "i" = "df(full) = {attr(ll_full, 'df')}, df(reduced) = {attr(ll_reduced, 'df')}; did you pass the arguments as (reduced, full)?"
      )
    )
  }
  drm_lrtest_boundary_warn(reduced, full, df)
  statistic <- 2 * (as.numeric(ll_full) - as.numeric(ll_reduced))
  if (identical(kind, "bootstrap")) {
    boot <- drm_lrt_bootstrap(
      reduced,
      full,
      statistic = statistic,
      nsim = nsim,
      seed = seed
    )
    return(list(
      statistic = statistic,
      df = df,
      p.value = boot$p.value,
      nsim = boot$nsim,
      seed = boot$seed,
      failed = boot$failed
    ))
  }
  p.value <- stats::pchisq(max(statistic, 0), df = df, lower.tail = FALSE)
  list(statistic = statistic, df = df, p.value = p.value)
}

# Parse the LRT reference: default chi-square (anova may then swap in chi-bar)
# or a parametric bootstrap from the reduced fit.
drm_lrt_test_kind <- function(test) {
  if (is.null(test)) {
    return("default")
  }
  if (!(is.character(test) && length(test) == 1L && !is.na(test))) {
    cli::cli_abort(c(
      "{.arg test} must be {.val Chisq}, {.val LRT}, {.val bootstrap}, or {.code NULL}.",
      "i" = "The default is the usual likelihood-ratio reference; {.code test = \"bootstrap\"} simulates from the reduced (null) fit."
    ))
  }
  key <- tolower(test)
  if (key %in% c("chisq", "lrt", "chi-square", "chi-squared")) {
    return("default")
  }
  if (key %in% c("bootstrap", "parametric", "parametric_bootstrap")) {
    return("bootstrap")
  }
  cli::cli_abort(c(
    "{.arg test} must be {.val Chisq}, {.val LRT}, {.val bootstrap}, or {.code NULL}.",
    "i" = "The default is the usual likelihood-ratio reference; {.code test = \"bootstrap\"} simulates from the reduced (null) fit."
  ))
}

drm_validate_lrt_nsim <- function(nsim) {
  if (
    !is.numeric(nsim) ||
      length(nsim) != 1L ||
      is.na(nsim) ||
      !is.finite(nsim) ||
      nsim < 1L ||
      nsim != as.integer(nsim)
  ) {
    cli::cli_abort("{.arg nsim} must be a positive whole number.")
  }
  as.integer(nsim)
}

# Refit one model on a bootstrap data set. Follows bootstrap_refit_one(), but
# returns the fit (or an error) so the likelihood ratio can be recomputed.
drm_lrt_bootstrap_refit <- function(object, data, refit_control) {
  tryCatch(
    {
      arguments <- list(
        formula = bootstrap_refit_formula(object, data),
        family = object$family,
        data = data,
        control = refit_control,
        REML = isTRUE(object$REML)
      )
      # As in bootstrap_refit_one(): implicit all-one weights are left out, so
      # routes that refuse explicit weights can still be refitted.
      weights <- object$model$weights
      if (
        !object$model$model_type %in% c("biv_lognormal", "biv_student") &&
          !is.null(weights) &&
          !isTRUE(all(weights == 1))
      ) {
        arguments$weights <- weights
      }
      refit_missing <- bootstrap_refit_missing_control(object)
      if (!is.null(refit_missing)) {
        arguments$missing <- refit_missing
      }
      # Under the null about half of the larger refits end on the boundary.
      # Their status is counted below, so the fit-time warning is not repeated
      # for every draw.
      withCallingHandlers(
        do.call(drmTMB, arguments),
        drmTMB_meta_v_zero_sampling_variance_warning = function(w) {
          invokeRestart("muffleWarning")
        },
        drmTMB_gradient_not_small_warning = function(w) {
          invokeRestart("muffleWarning")
        },
        drmTMB_degenerate_status_warning = function(w) {
          invokeRestart("muffleWarning")
        }
      )
    },
    error = function(err) err
  )
}

# Only a refit that failed or did not converge is dropped, as in
# bootstrap_refit_one(). A boundary refit must stay: under a boundary null it
# is the draw whose statistic is zero, and dropping it leaves only the positive
# statistics, which makes the bootstrap p-value about twice too large.
drm_lrt_bootstrap_fit_ok <- function(fit) {
  if (inherits(fit, "error")) {
    return(FALSE)
  }
  status <- tryCatch(convergence_status(fit), error = function(e) "not_converged")
  !identical(status, "not_converged")
}

# The ordinary likelihood comparison accepts a permutation of the rows.
# A bootstrap instead writes the two simulated traits back by position.
drm_check_coevolution_comparison <- function(reduced, full) {
  responses <- bivariate_response_names(reduced)
  for (fit in list(reduced, full)) {
    rhs <- lapply(fit$formula$entries, function(entry) entry$rhs)
    if (anyDuplicated(responses) ||
        !identical(responses, bivariate_response_names(fit)) ||
        !all(responses %in% names(fit$data)) ||
        any(responses %in% unlist(lapply(rhs, all.vars)))) {
      cli::cli_abort(c(
        "Paired phylogenetic bootstraps need two distinct response columns in both fits.",
        i = "Use the same two trait names and keep both traits out of the predictors."
      ))
    }
  }
  group <- reduced$model$structured$phylo_mu$group
  variables <- c(responses, group)
  if (!all(vapply(variables, function(x) {
    identical(reduced$data[[x]], full$data[[x]])
  }, logical(1)))) {
    cli::cli_abort(c(
      "Paired phylogenetic bootstraps require the same row order.",
      i = "Fit both models to the same data frame with one column per trait."
    ), class = "drmTMB_lrt_row_mismatch")
  }
  axes <- c("mu1", "mu2", "sigma1", "sigma2")
  if (!drm_is_coevolution_pair(full) ||
      !identical(group, full$model$structured$phylo_mu$group) ||
      !identical(reduced$model$X[axes], full$model$X[axes]) ||
      !isTRUE(ncol(full$model$X$rho12) > 0L)) {
    cli::cli_abort(c(
      "Use the same mean, scale and phylogenetic terms in both models.",
      i = "Change only {.code rho12 = ~0} to a residual correlation formula such as {.code rho12 = ~1}."
    ))
  }
  invisible(NULL)
}

# A formula can still refer to a tree that was reassigned after the fit.
drm_check_coevolution_refit <- function(object, refit) {
  original <- object$model$structured$phylo_mu
  current <- refit$model$structured$phylo_mu
  if (!isTRUE(drm_same_known_structure(original, current))) {
    cli::cli_abort(c(
      "The phylogenetic tree changed during the bootstrap refit.",
      i = "Restore the original tree or fit both models again with the new tree."
    ))
  }
}

# Parametric bootstrap under the reduced (null) fit: simulate new responses,
# refit both models, and return the Davison–Hinkley p-value
#   (1 + #{T* >= T_obs}) / (1 + n_ok)
# plus nsim, the caller seed, and the number of failed refits.
drm_lrt_bootstrap <- function(
  reduced,
  full,
  statistic,
  nsim = 199L,
  seed = NULL,
  refit_control = NULL
) {
  nsim <- drm_validate_lrt_nsim(nsim)
  if (is.null(reduced$data)) {
    cli::cli_abort(c(
      "Parametric bootstrap LRT requires the fitted model data on the reduced (null) fit.",
      "i" = "Refit the reduced model with {.code drm_control(keep_data = TRUE)}."
    ))
  }
  if (is.null(full$data)) {
    cli::cli_abort(c(
      "Parametric bootstrap LRT requires the fitted model data on the full fit.",
      "i" = "Refit the full model with {.code drm_control(keep_data = TRUE)}."
    ))
  }
  refit_control <- bootstrap_refit_control(refit_control)
  paired <- drm_is_coevolution_null(reduced)
  simulations <- if (paired) {
    drm_check_coevolution_comparison(reduced, full)
    if (!is.finite(statistic) || statistic < -sqrt(.Machine$double.eps)) {
      cli::cli_abort("The full model has a lower likelihood or the comparison is non-finite. Check both fits before bootstrapping.")
    }
    drm_simulate_coevolution(reduced, nsim, seed)
  } else {
    stats::simulate(reduced, nsim = nsim, seed = seed)
  }
  stats_star <- rep(NA_real_, nsim)
  ok <- logical(nsim)
  for (i in seq_len(nsim)) {
    data_reduced <- bootstrap_response_data(reduced, simulations, i)
    data_full <- bootstrap_response_data(full, simulations, i)
    fit_reduced <- drm_lrt_bootstrap_refit(reduced, data_reduced, refit_control)
    fit_full <- drm_lrt_bootstrap_refit(full, data_full, refit_control)
    if (!drm_lrt_bootstrap_fit_ok(fit_reduced) ||
        !drm_lrt_bootstrap_fit_ok(fit_full)) {
      next
    }
    if (paired) {
      drm_check_coevolution_refit(reduced, fit_reduced)
      drm_check_coevolution_refit(full, fit_full)
    }
    ll_r <- tryCatch(as.numeric(drm_stored_loglik(fit_reduced)), error = function(e) NA_real_)
    ll_f <- tryCatch(as.numeric(drm_stored_loglik(fit_full)), error = function(e) NA_real_)
    if (!is.finite(ll_r) || !is.finite(ll_f)) {
      next
    }
    # A likelihood ratio is never below zero; a boundary refit can miss zero
    # by rounding, so both sides of the comparison are held at zero.
    lr <- 2 * (ll_f - ll_r)
    if (paired && (!is.finite(lr) || lr < -sqrt(.Machine$double.eps))) {
      next
    }
    stats_star[[i]] <- max(lr, 0)
    ok[[i]] <- TRUE
  }
  n_ok <- sum(ok)
  failed <- nsim - n_ok
  if (n_ok < 1L) {
    cli::cli_abort(c(
      "Parametric bootstrap LRT: every one of {nsim} refit pair{?s} failed.",
      "i" = "Inspect the original fits with {.fn check_drm}, or try a larger {.arg nsim}."
    ))
  }
  list(
    p.value = (1 + sum(stats_star[ok] >= max(statistic, 0))) / (1 + n_ok),
    nsim = nsim,
    seed = seed,
    failed = as.integer(failed),
    n_ok = as.integer(n_ok)
  )
}

# "ML" when the fit records no estimator (TMB fits always do; keep the same
# default `drm_warn_information_criterion()` uses).
drm_fit_estimator <- function(object) {
  if (is.null(object$estimator)) "ML" else object$estimator
}

# Mean-structure fingerprint (DRM.jl `_mean_structure`, comparison.jl:117-126):
# the coefficient names of every mean (`mu`, or `mu1`/`mu2`) block.
drm_lrtest_mean_structure <- function(object) {
  coefs <- object$coefficients
  mu <- coefs[grepl("^mu", names(coefs))]
  unlist(lapply(names(mu), function(d) paste(d, names(mu[[d]]))), use.names = FALSE)
}

# Prior observation weights aligned for comparison: missing or all-one weights
# are treated as a vector of ones (same effective likelihood as drm_weights_are_unit).
drm_lrtest_prior_weights_vector <- function(object) {
  w <- stats::weights(object)
  n <- stats::nobs(object)
  if (drm_weights_are_unit(w)) {
    return(rep(1, n))
  }
  as.numeric(w)
}

# Likelihood ratios need the same row multipliers, not only the same nrow/nobs.
drm_lrtest_weights_guard <- function(reduced, full, fn = "lrtest") {
  w_reduced <- drm_lrtest_prior_weights_vector(reduced)
  w_full <- drm_lrtest_prior_weights_vector(full)
  if (identical(w_reduced, w_full)) {
    return(invisible(NULL))
  }
  cli::cli_abort(
    c(
      "{.fn {fn}}: the two fits use different prior observation weights; a likelihood ratio needs the same weighted data.",
      "i" = "Refit both models with the same {.arg weights}, or omit {.arg weights} on both."
    ),
    class = "drmTMB_lrtest_weights_error"
  )
}

# DRM.jl `_reml_compare_guard` (comparison.jl:133-142): REML likelihoods are
# built on different error-contrast bases when the mean structures differ, so
# the ratio is meaningless. Same mean, different variance structure is fine.
drm_lrtest_reml_guard <- function(reduced, full) {
  if (!("REML" %in% c(drm_fit_estimator(reduced), drm_fit_estimator(full)))) {
    return(invisible(NULL))
  }
  if (!identical(drm_lrtest_mean_structure(reduced), drm_lrtest_mean_structure(full))) {
    cli::cli_abort(
      c(
        "{.fn lrtest}: cannot compare REML fits with different fixed-effect (mean) structures.",
        "i" = "REML log-likelihoods are comparable only across variance structures; refit both with {.code REML = FALSE} for a cross-mean-structure test."
      ),
      class = "drmTMB_lrtest_reml_error"
    )
  }
  invisible(NULL)
}

# DRM.jl `_map_compare_guard` (comparison.jl:151-158): a penalized (MAP) fit
# shrinks its variance components, so the likelihood ratio has no chi-square
# reference; refuse rather than report a silently wrong p-value.
drm_lrtest_map_guard <- function(reduced, full) {
  if (!("MAP" %in% c(drm_fit_estimator(reduced), drm_fit_estimator(full)))) {
    return(invisible(NULL))
  }
  drm_lrtest_map_warning()
  cli::cli_abort(
    c(
      "{.fn lrtest}: cannot compare penalized (MAP) fits.",
      "i" = "A penalized fit optimizes a prior-adjusted objective, so the likelihood-ratio statistic does not have the usual chi-square reference; refit both without priors or penalties."
    ),
    class = "drmTMB_lrtest_map_error"
  )
}

drm_lrtest_map_warning <- function(what = "lrtest") {
  cli::cli_warn(
    c(
      "{.fn {what}}: penalized (MAP) fits have no usual chi-square reference distribution.",
      "i" = "Refit without priors or penalties for an ordinary likelihood-ratio test."
    ),
    class = "drmTMB_lrtest_map_warning"
  )
  invisible(NULL)
}

# Variance-component labels (DRM.jl `_variance_component_blocks`,
# comparison.jl:89-92): every random-effect SD and correlation the fit
# estimates, tagged by distributional parameter so `mu:(1 | g)` and
# `sigma:(1 | g)` are distinct components.
drm_lrtest_vc_labels <- function(object) {
  lab <- function(block) {
    unlist(
      lapply(names(block), function(d) paste0(d, ":", names(block[[d]]))),
      use.names = FALSE
    )
  }
  as.character(c(lab(object$sdpars), lab(object$corpars)))
}

# DRM.jl `_boundary_vc_warn` (comparison.jl:101-114, issue #304): when `full`
# adds a variance component `reduced` lacks, the null (variance = 0) sits on the
# boundary of the parameter space and the chi-square(df) reference is invalid
# (the p-value is conservative). Warn; do not silently swap the reference.
# Family-dispersion nests (Poisson ⊂ NB2, #1557) use the same warning: the extra
# `sigma` is tested at 0. The pairwise helper still reports the naive p-value;
# `anova.drmTMB()` swaps in the chi-bar mixture when the nest is clean.
drm_lrtest_boundary_warn <- function(reduced, full, df) {
  dropped <- setdiff(drm_lrtest_vc_labels(full), drm_lrtest_vc_labels(reduced))
  if (length(dropped) > 0L) {
    cli::cli_warn(
      c(
        "{.fn lrtest}: {.arg full} adds variance component{?s} {.val {dropped}} that {.arg reduced} lacks, so this tests a variance against 0: a boundary null.",
        "!" = "The chi-square({df}) p-value is conservative there (too large; the test loses power); the correct reference is a chi-bar-square mixture.",
        "i" = "Use {.fn lrt_boundary} or a parametric bootstrap for a valid p-value."
      ),
      class = "drmTMB_lrtest_boundary_warning"
    )
    return(invisible(NULL))
  }
  nest <- drm_family_boundary_nest(
    drm_anova_family_type(reduced),
    drm_anova_family_type(full)
  )
  if (is.null(nest)) {
    return(invisible(NULL))
  }
  cli::cli_warn(
    c(
      "{.fn lrtest}: {.arg full} is {.val {drm_anova_family_type(full)}} and {.arg reduced} is {.val {drm_anova_family_type(reduced)}}, so this tests the extra {.val {nest$added}} at 0: a boundary null.",
      "!" = "The chi-square({df}) p-value is conservative there (too large; the test loses power); the correct reference is a chi-bar-square mixture.",
      "i" = "Use {.fn lrt_boundary} (q = {nest$q}) or a parametric bootstrap for a valid p-value."
    ),
    class = "drmTMB_lrtest_boundary_warning"
  )
  invisible(NULL)
}

# ---------------------------------------------------------------------------
# anova.drmTMB(): likelihood-ratio table (#1240, owner decision 2026-10-11).
#
# `anova(reduced, full, ...)` runs `drm_lrtest()` on each consecutive pair of
# fits ordered by parameter count, so every guard that function carries (same
# observations, REML mean-structure, MAP) applies. Two additions the pairwise
# helper does not make:
#   * ML and REML fits are never mixed (as `lrt_boundary()`);
#   * when `full` adds one or two variance components (random-effect SDs) and
#     nothing else, OR when `full` is nbinom2 and `reduced` is poisson with
#     only the extra `sigma` intercept (#1557), the reported p-value is the
#     chi-bar-square mixture from `lrt_boundary()`, because the null sits on
#     the boundary; any other boundary case keeps the naive chi-square
#     p-value and says it is conservative. A boundary warning is always
#     signalled.
# The chi-bar mixture is a large-sample reference and is conservative in small
# samples (few observations for Poisson against NB2, few groups for an added
# SD): at the 5% level it rejects a true null in less than 5% of data sets.
# The measured rates are in ?anova.drmTMB. `test = "bootstrap"` (FX6b)
# replaces the reference with a parametric null from the reduced fit.

drm_anova_vc_labels <- function(object, slot) {
  block <- object[[slot]]
  as.character(unlist(
    lapply(names(block), function(d) paste0(d, ":", names(block[[d]]))),
    use.names = FALSE
  ))
}

drm_anova_numeric_equal <- function(a, b, tolerance = 1e-10) {
  if (identical(a, b)) {
    return(TRUE)
  }
  if (is.null(a) || is.null(b) || length(a) != length(b)) {
    return(FALSE)
  }
  if (length(a) == 0L) {
    return(TRUE)
  }
  m <- max(abs(as.numeric(a) - as.numeric(b)))
  is.finite(m) && m <= tolerance
}

drm_anova_matrix_equal <- function(a, b, tolerance = 1e-10) {
  if (identical(a, b)) {
    return(TRUE)
  }
  if (is.null(a) || is.null(b)) {
    return(FALSE)
  }
  if (is.null(dim(a)) || is.null(dim(b)) || !identical(dim(a), dim(b))) {
    return(FALSE)
  }
  if (length(a) == 0L) {
    return(TRUE)
  }
  m <- max(abs(a - b))
  is.finite(m) && m <= tolerance
}

drm_anova_iid_sd_axis <- function(re, idx, label) {
  dpar <- if (is.character(re$dpars) && length(re$dpars) >= idx) {
    re$dpars[[idx]]
  } else {
    NA_character_
  }
  coef <- if (is.character(re$coef_names) && length(re$coef_names) >= idx) {
    re$coef_names[[idx]]
  } else {
    NA_character_
  }
  group <- if (is.character(re$group_names) && length(re$group_names) >= idx) {
    re$group_names[[idx]]
  } else {
    NA_character_
  }
  if (is.na(dpar) || is.na(coef) || is.na(group)) {
    return(list(kind = "label", label = label))
  }
  group_levels <- if (
    is.list(re$groups) && length(re$groups) >= idx && !is.null(re$groups[[idx]])
  ) {
    as.character(re$groups[[idx]])
  } else {
    NULL
  }
  design_value <- if (is.matrix(re$value) && ncol(re$value) >= idx) {
    unname(as.numeric(re$value[, idx]))
  } else {
    NULL
  }
  list(
    kind = "iid",
    label = label,
    dpar = dpar,
    coef = coef,
    group = group,
    group_levels = group_levels,
    design_value = design_value
  )
}

drm_anova_qgt2_sd_axis <- function(member, label) {
  dpar <- if ("dpar" %in% names(member)) as.character(member$dpar[[1L]]) else NA_character_
  coef <- if ("coef" %in% names(member)) as.character(member$coef[[1L]]) else NA_character_
  group <- if ("group" %in% names(member)) as.character(member$group[[1L]]) else NA_character_
  if (is.na(dpar) || is.na(coef) || is.na(group)) {
    return(list(kind = "label", label = label))
  }
  group_levels <- if (
    "group_levels" %in% names(member) && !is.null(member$group_levels[[1L]])
  ) {
    as.character(member$group_levels[[1L]])
  } else {
    NULL
  }
  design_value <- if (
    "design_value" %in% names(member) && !is.null(member$design_value[[1L]])
  ) {
    unname(as.numeric(member$design_value[[1L]]))
  } else {
    NULL
  }
  list(
    kind = "iid",
    label = label,
    dpar = dpar,
    coef = coef,
    group = group,
    group_levels = group_levels,
    design_value = design_value
  )
}

drm_anova_structured_sd_axis <- function(structured, idx, label) {
  dpars <- phylo_mu_endpoint_dpars(structured)
  coef_names <- structured_mu_endpoint_coef_names(structured)
  dpar <- if (length(dpars) >= idx) as.character(dpars[[idx]]) else NA_character_
  coef <- if (length(coef_names) >= idx) as.character(coef_names[[idx]]) else NA_character_
  group <- if (is.character(structured$group) && length(structured$group) == 1L) {
    structured$group
  } else {
    NA_character_
  }
  if (is.na(dpar) || is.na(coef) || is.na(group)) {
    return(list(kind = "label", label = label))
  }
  precision_mat <- if (is.list(structured$precision)) {
    structured$precision$precision
  } else {
    NULL
  }
  design_value <- if (is.matrix(structured$value) && ncol(structured$value) >= idx) {
    unname(as.numeric(structured$value[, idx]))
  } else {
    NULL
  }
  list(
    kind = "structured",
    label = label,
    type = structured_mu_type(structured),
    paired_temporal_ou = isTRUE(structured$paired_temporal_ou),
    dpar = dpar,
    coef = coef,
    group = group,
    group1 = structured$group1,
    group2 = structured$group2,
    tree = structured$tree,
    tree1 = structured$tree1,
    tree2 = structured$tree2,
    structure = structured$structure,
    object = structured$object,
    precision = precision_mat,
    node_labels = structured$node_labels,
    observation_node_index = structured$observation_node_index,
    design_value = design_value
  )
}

# Build axis-and-provider descriptors mirroring split_tmb_sdpars() so
# covariance-block relabeling (e.g., split-to-full q=4 blocks) does not look
# like added variance axes when the fitted axes and providers are shared.
drm_anova_model_sd_axes <- function(spec) {
  if (!is.list(spec)) {
    return(list())
  }
  out <- list()
  add_axis <- function(axis) {
    out[[length(out) + 1L]] <<- axis
  }

  re_cov_sd <- is.list(spec$random_scale) &&
    is.list(spec$random_scale$mu) &&
    !is.null(spec$random_scale$mu$re_cov_sd_row0)

  re_mu <- if (is.list(spec$random)) spec$random$mu else NULL
  if (is.list(re_mu) && isTRUE(re_mu$n_re > 0L) && isTRUE(re_mu$n_terms > 0L)) {
    unmodelled <- seq_len(re_mu$n_terms)
    if (
      is.list(spec$random_scale) &&
        is.list(spec$random_scale$mu) &&
        isTRUE(spec$random_scale$mu$n_models > 0L) &&
        !re_cov_sd
    ) {
      unmodelled <- setdiff(unmodelled, unname(spec$random_scale$mu$target_coef))
    }
    for (idx in unmodelled) {
      if (is.character(re_mu$labels) && length(re_mu$labels) >= idx) {
        add_axis(drm_anova_iid_sd_axis(re_mu, idx, paste0("mu:", re_mu$labels[[idx]])))
      }
    }
  }

  re_sigma <- if (is.list(spec$random)) spec$random$sigma else NULL
  if (is.list(re_sigma) && isTRUE(re_sigma$n_re > 0L) && isTRUE(re_sigma$n_terms > 0L)) {
    unmodelled <- seq_len(re_sigma$n_terms)
    if (
      is.list(spec$random_scale) &&
        is.list(spec$random_scale$sigma) &&
        isTRUE(spec$random_scale$sigma$n_models > 0L)
    ) {
      unmodelled <- setdiff(unmodelled, unname(spec$random_scale$sigma$target_coef))
    }
    for (idx in unmodelled) {
      if (is.character(re_sigma$labels) && length(re_sigma$labels) >= idx) {
        add_axis(drm_anova_iid_sd_axis(re_sigma, idx, paste0("sigma:", re_sigma$labels[[idx]])))
      }
    }
  }

  if (identical(spec$model_type, "zero_one_beta") && is.list(spec$random)) {
    re_zoi <- spec$random$zoi
    if (is.list(re_zoi) && isTRUE(re_zoi$n_re > 0L) && isTRUE(re_zoi$n_terms > 0L)) {
      for (idx in seq_len(re_zoi$n_terms)) {
        if (is.character(re_zoi$labels) && length(re_zoi$labels) >= idx) {
          add_axis(drm_anova_iid_sd_axis(re_zoi, idx, paste0("zoi:", re_zoi$labels[[idx]])))
        }
      }
    }
    re_coi <- spec$random$coi
    if (is.list(re_coi) && isTRUE(re_coi$n_re > 0L) && isTRUE(re_coi$n_terms > 0L)) {
      for (idx in seq_len(re_coi$n_terms)) {
        if (is.character(re_coi$labels) && length(re_coi$labels) >= idx) {
          add_axis(drm_anova_iid_sd_axis(re_coi, idx, paste0("coi:", re_coi$labels[[idx]])))
        }
      }
    }
  }

  cov_blocks <- if (is.list(spec$random)) spec$random$covariance_blocks else NULL
  if (is.list(cov_blocks) && isTRUE(cov_blocks$n_blocks > 0L)) {
    qgt2_members <- qgt2_covariance_members(cov_blocks)
    if (is.data.frame(qgt2_members) && nrow(qgt2_members) > 0L) {
      for (i in seq_len(nrow(qgt2_members))) {
        if (
          re_cov_sd &&
            qgt2_members$source_term_id0[[i]] %in%
              (unname(spec$random_scale$mu$target_coef) - 1L)
        ) {
          next
        }
        member <- qgt2_members[i, , drop = FALSE]
        key <- covariance_registry_member_sd_key(member)
        add_axis(drm_anova_qgt2_sd_axis(member, paste0(key, ":", member$label[[1L]])))
      }
    }
  }

  phylo_mu <- if (is.list(spec$structured)) spec$structured$phylo_mu else NULL
  if (is.list(phylo_mu) && isTRUE(phylo_mu$has)) {
    phylo_names <- phylo_mu_sd_labels(phylo_mu, spec$model_type)
    phylo_dpars <- phylo_mu_endpoint_dpars(phylo_mu)
    if (
      is.list(spec$random_scale) &&
        is.list(spec$random_scale$phylo) &&
        isTRUE(spec$random_scale$phylo$n_models > 0L)
    ) {
      indices <- setdiff(
        seq_along(phylo_names),
        unname(spec$random_scale$phylo$target_endpoint)
      )
      slots <- rep("mu", length(indices))
    } else if (identical(spec$model_type, "biv_gaussian")) {
      indices <- seq_along(phylo_names)
      slots <- rep("mu", length(indices))
    } else {
      indices <- seq_along(phylo_names)
      slots <- phylo_dpars[indices]
    }
    for (k in seq_along(indices)) {
      i <- indices[[k]]
      add_axis(drm_anova_structured_sd_axis(
        phylo_mu,
        i,
        paste0(slots[[k]], ":", phylo_names[[i]])
      ))
    }
  }

  phylo_mu2 <- if (is.list(spec$structured)) spec$structured$phylo_mu2 else NULL
  if (is.list(phylo_mu2) && isTRUE(phylo_mu2$has)) {
    if (
      !(is.list(spec$random_scale) &&
        is.list(spec$random_scale$phylo2) &&
        isTRUE(spec$random_scale$phylo2$n_models > 0L))
    ) {
      phylo2_names <- phylo_mu_sd_labels(phylo_mu2, spec$model_type)
      for (i in seq_along(phylo2_names)) {
        add_axis(drm_anova_structured_sd_axis(
          phylo_mu2,
          i,
          paste0("mu:", phylo2_names[[i]])
        ))
      }
    }
  }

  out
}

drm_anova_sd_axes <- function(object) {
  vc_labels <- drm_anova_vc_labels(object, "sdpars")
  if (length(vc_labels) == 0L) {
    return(list())
  }
  model_axes <- if (is.list(object$model)) {
    drm_anova_model_sd_axes(object$model)
  } else {
    list()
  }
  used <- rep(FALSE, length(model_axes))
  model_labels <- if (length(model_axes) > 0L) {
    vapply(model_axes, `[[`, character(1L), "label")
  } else {
    character()
  }
  lapply(vc_labels, function(lbl) {
    hits <- which(!used & model_labels == lbl)
    if (length(hits) > 0L) {
      idx <- hits[[1L]]
      used[[idx]] <<- TRUE
      return(model_axes[[idx]])
    }
    list(kind = "label", label = lbl)
  })
}

drm_anova_structured_provider_equal <- function(a, b) {
  if (!identical(a$node_labels, b$node_labels) ||
      !identical(a$observation_node_index, b$observation_node_index)) {
    return(FALSE)
  }
  has_a <- !is.null(a$precision)
  has_b <- !is.null(b$precision)
  if (has_a && has_b) {
    return(drm_anova_matrix_equal(a$precision, b$precision))
  }
  if (has_a || has_b) {
    return(FALSE)
  }
  identical(a$tree, b$tree) &&
    identical(a$tree1, b$tree1) &&
    identical(a$tree2, b$tree2) &&
    identical(a$structure, b$structure) &&
    identical(a$object, b$object)
}

drm_anova_sd_axis_equal <- function(a, b) {
  if (!identical(a$kind, b$kind)) {
    return(FALSE)
  }
  if (identical(a$kind, "label")) {
    return(identical(a$label, b$label))
  }
  if (identical(a$kind, "iid")) {
    return(
      identical(a$dpar, b$dpar) &&
        identical(a$coef, b$coef) &&
        identical(a$group, b$group) &&
        identical(a$group_levels, b$group_levels) &&
        drm_anova_numeric_equal(a$design_value, b$design_value)
    )
  }
  if (identical(a$kind, "structured")) {
    return(
      identical(a$type, b$type) &&
        identical(a$paired_temporal_ou, b$paired_temporal_ou) &&
        identical(a$dpar, b$dpar) &&
        identical(a$coef, b$coef) &&
        identical(a$group, b$group) &&
        identical(a$group1, b$group1) &&
        identical(a$group2, b$group2) &&
        drm_anova_structured_provider_equal(a, b) &&
        drm_anova_numeric_equal(a$design_value, b$design_value)
    )
  }
  FALSE
}

drm_anova_sd_diff <- function(reduced, full) {
  red_axes <- drm_anova_sd_axes(reduced)
  full_axes <- drm_anova_sd_axes(full)
  red_matched <- rep(FALSE, length(red_axes))
  full_matched <- rep(FALSE, length(full_axes))
  for (i in seq_along(full_axes)) {
    for (j in seq_along(red_axes)) {
      if (!red_matched[[j]] && drm_anova_sd_axis_equal(full_axes[[i]], red_axes[[j]])) {
        full_matched[[i]] <- TRUE
        red_matched[[j]] <- TRUE
        break
      }
    }
  }
  list(
    added = vapply(full_axes[!full_matched], `[[`, character(1L), "label"),
    removed = vapply(red_axes[!red_matched], `[[`, character(1L), "label")
  )
}

drm_anova_family_type <- function(object) {
  mt <- object$model$model_type
  if (is.null(mt) || length(mt) == 0L) {
    return(NA_character_)
  }
  as.character(mt[[1L]])
}

# Nested family pairs whose extra distributional parameter is tested at 0.
# Only the filed t10 pair is wired: poisson ⊂ nbinom2 (sigma → 0, size → ∞).
# Sibling nests (poisson ⊂ zi_poisson, binomial ⊂ beta_binomial, nbinom2 ⊂
# zi_nbinom2) stay on the naive chi-square path; see the FX6 methods note.
drm_family_boundary_nest <- function(reduced_type, full_type) {
  if (identical(reduced_type, "poisson") && identical(full_type, "nbinom2")) {
    return(list(added = "sigma", q = 1L))
  }
  NULL
}

# Family-dispersion analogue of `drm_anova_boundary()`: chi-bar applies when
# the pair is a wired nest, no RE SD/correlation changed, and the extra
# parameter count equals q (so the only new term is the boundary dpar).
drm_anova_family_boundary <- function(reduced, full) {
  nest <- drm_family_boundary_nest(
    drm_anova_family_type(reduced),
    drm_anova_family_type(full)
  )
  sd_diff <- drm_anova_sd_diff(reduced, full)
  changed_cor <- c(
    setdiff(
      drm_anova_vc_labels(full, "corpars"),
      drm_anova_vc_labels(reduced, "corpars")
    ),
    setdiff(
      drm_anova_vc_labels(reduced, "corpars"),
      drm_anova_vc_labels(full, "corpars")
    )
  )
  df <- as.numeric(full$df) - as.numeric(reduced$df)
  list(
    added_dpar = if (is.null(nest)) character() else nest$added,
    q = if (is.null(nest)) 0L else nest$q,
    applies = !is.null(nest) &&
      length(sd_diff$added) == 0L &&
      length(sd_diff$removed) == 0L &&
      length(changed_cor) == 0L &&
      isTRUE(df == nest$q)
  )
}

# Which p-value applies to the comparison `reduced` -> `full`: the chi-bar
# mixture needs exactly q = 1 or 2 added SDs, no added or removed correlation,
# and an extra-parameter count equal to q (so every other parameter is shared).
drm_anova_boundary <- function(reduced, full) {
  sd_diff <- drm_anova_sd_diff(reduced, full)
  added_sd <- sd_diff$added
  removed_sd <- sd_diff$removed
  changed_cor <- c(
    setdiff(
      drm_anova_vc_labels(full, "corpars"),
      drm_anova_vc_labels(reduced, "corpars")
    ),
    setdiff(
      drm_anova_vc_labels(reduced, "corpars"),
      drm_anova_vc_labels(full, "corpars")
    )
  )
  q <- length(added_sd)
  df <- as.numeric(full$df) - as.numeric(reduced$df)
  list(
    added_sd = added_sd,
    q = q,
    applies = q %in% c(1L, 2L) &&
      length(removed_sd) == 0L &&
      length(changed_cor) == 0L &&
      isTRUE(df == q)
  )
}

drm_anova_lrt <- function(fits, labels, test = NULL, nsim = 199L, seed = NULL) {
  mspl <- vapply(fits, drm_is_mspl, logical(1L))
  if (any(mspl)) {
    drm_abort_mspl_inference(fits[[which(mspl)[[1L]]]], "anova")
  }
  kind <- drm_lrt_test_kind(test)
  native <- vapply(fits, inherits, logical(1L), what = "drmTMB")
  if (!all(native)) {
    cli::cli_abort(c(
      "{.fn anova} compares {.cls drmTMB} fits fitted with {.code engine = \"tmb\"}.",
      "x" = "Argument{?s} {.val {labels[!native]}} {?is/are} not {?a/} native {.cls drmTMB} fit{?s}.",
      "i" = "Fit every model with the same engine; {.code engine = \"julia\"} fits do not support {.fn anova}."
    ))
  }
  if (length(fits) < 2L) {
    cli::cli_abort(c(
      "{.fn anova} needs at least two nested {.cls drmTMB} fits.",
      "i" = "Call {.code anova(reduced, full)}. For a single fit, or for non-nested models, compare with {.fn AIC} or {.fn BIC}."
    ))
  }
  estimators <- vapply(fits, drm_fit_estimator, character(1L))
  if (length(unique(estimators)) > 1L) {
    if ("MAP" %in% estimators) drm_lrtest_map_warning("anova")
    cli::cli_abort(
      c(
        "{.fn anova} cannot mix fits with different estimators ({.val {unique(estimators)}}).",
        "i" = "Refit all models with the same {.arg REML}/{.arg estimator} setting."
      ),
      class = "drmTMB_anova_estimator_error"
    )
  }
  if ("MAP" %in% estimators) {
    drm_lrtest_map_warning("anova")
    cli::cli_abort(
      c(
        "{.fn anova} cannot compare penalized (MAP) fits.",
        "i" = "Refit without priors or penalties for an ordinary likelihood-ratio test."
      ),
      class = "drmTMB_anova_map_error"
    )
  }

  npar <- vapply(fits, function(f) as.numeric(f$df), numeric(1L))
  nobs_vec <- vapply(fits, nobs, numeric(1L))
  ord <- order(npar)
  fits <- fits[ord]
  labels <- labels[ord]
  npar <- npar[ord]
  nobs_vec <- nobs_vec[ord]
  if (any(diff(npar) <= 0)) {
    if (length(unique(nobs_vec)) > 1L) {
      cli::cli_abort(c(
        "{.fn anova}: the fits use different numbers of observations ({unique(nobs_vec)}).",
        "i" = "A likelihood-ratio test needs the same data; did you subset rows between nested models?"
      ))
    }
    cli::cli_abort(c(
      "{.fn anova} needs fits with strictly increasing numbers of parameters to form nested comparisons.",
      "x" = "Models {.val {labels[c(FALSE, diff(npar) <= 0)]}} have as many parameters as the model before {?it/them}.",
      "i" = "A likelihood-ratio test compares a model with a larger one that contains it; use {.fn AIC} for models of equal size."
    ))
  }

  k <- length(fits)
  loglik <- vapply(fits, function(f) as.numeric(drm_stored_loglik(f)), numeric(1L))
  chisq <- df <- p <- rep(NA_real_, k)
  p_method <- rep(NA_character_, k)
  boot_nsim <- boot_failed <- rep(NA_integer_, k)
  boot_seed <- rep(NA_character_, k)
  for (i in seq.int(2L, k)) {
    reduced <- fits[[i - 1L]]
    full <- fits[[i]]
    res <- withCallingHandlers(
      drm_lrtest(reduced, full, test = test, nsim = nsim, seed = seed),
      drmTMB_lrtest_boundary_warning = function(w) invokeRestart("muffleWarning")
    )
    chisq[[i]] <- res$statistic
    df[[i]] <- res$df
    p[[i]] <- res$p.value
    p_method[[i]] <- if (identical(kind, "bootstrap")) "bootstrap" else "chisq"
    if (identical(kind, "bootstrap")) {
      boot_nsim[[i]] <- as.integer(res$nsim)
      boot_seed[[i]] <- bootstrap_seed_label(res$seed)
      boot_failed[[i]] <- as.integer(res$failed)
    }
    bd <- drm_anova_boundary(reduced, full)
    fam <- drm_anova_family_boundary(reduced, full)
    if (length(bd$added_sd) > 0L) {
      pair <- paste0(labels[[i - 1L]], " -> ", labels[[i]])
      if (identical(kind, "bootstrap")) {
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} adds variance component{?s} {.val {bd$added_sd}}, so the test puts {?a variance/variances} on the boundary at 0.",
            "i" = "The reported p-value is the parametric bootstrap under the reduced (null) fit ({res$nsim} draw{?s}; {res$failed} failed refit{?s})."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      } else if (bd$applies) {
        p[[i]] <- lrt_boundary(full, reduced, q = bd$q)$pvalue
        p_method[[i]] <- "chibar"
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} adds variance component{?s} {.val {bd$added_sd}}, so the test puts {?a variance/variances} on the boundary at 0.",
            "i" = "The reported p-value is the chi-bar-square mixture p-value from {.fn lrt_boundary}. It is a large-sample result. With few groups it is conservative: the test rejects a true null less often than the stated level.",
            "i" = "Use {.code test = \"bootstrap\"} to simulate from the reduced fit.",
            "i" = if (bd$q == 2L) "For two added components the mixture assumes they are independent; confirm with {.code test = \"bootstrap\"} if in doubt."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      } else {
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} adds variance component{?s} {.val {bd$added_sd}}, a boundary test, but the chi-bar-square mixture does not apply to this pair.",
            "x" = "It needs exactly one or two added standard deviations and no other new parameters (here {res$df} extra parameter{?s}).",
            "i" = "The reported chi-square p-value is conservative (too large). Use {.code test = \"bootstrap\"} for a parametric null."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      }
    } else if (length(fam$added_dpar) > 0L) {
      pair <- paste0(labels[[i - 1L]], " -> ", labels[[i]])
      if (identical(kind, "bootstrap")) {
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} is {.val {drm_anova_family_type(full)}} and {.val {labels[[i - 1L]]}} is {.val {drm_anova_family_type(reduced)}}, so the test puts {.val {fam$added_dpar}} on the boundary at 0.",
            "i" = "The reported p-value is the parametric bootstrap under the reduced (null) fit ({res$nsim} draw{?s}; {res$failed} failed refit{?s})."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      } else if (fam$applies) {
        p[[i]] <- lrt_boundary(full, reduced, q = fam$q)$pvalue
        p_method[[i]] <- "chibar"
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} is {.val {drm_anova_family_type(full)}} and {.val {labels[[i - 1L]]}} is {.val {drm_anova_family_type(reduced)}}, so the test puts {.val {fam$added_dpar}} on the boundary at 0.",
            "i" = "The reported p-value is half the chi-square(1) p-value: the 50:50 chi-bar-square mixture from {.fn lrt_boundary}. It is a large-sample result. In small samples it is conservative: the test rejects a true Poisson model less often than the stated level.",
            "i" = "Use {.code test = \"bootstrap\"} to simulate from the reduced fit."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      } else {
        cli::cli_warn(
          c(
            "{pair}: {.val {labels[[i]]}} adds distributional parameter{?s} {.val {fam$added_dpar}} on the boundary at 0, but the chi-bar-square mixture does not apply to this pair.",
            "x" = "It needs exactly {fam$q} extra parameter{?s} and no new random-effect terms (here {res$df} extra parameter{?s}).",
            "i" = "The reported chi-square p-value is conservative (too large). Use {.code test = \"bootstrap\"} for a parametric null."
          ),
          class = "drmTMB_anova_boundary_warning"
        )
      }
    }
  }

  out <- data.frame(
    npar = npar,
    logLik = loglik,
    deviance = -2 * loglik,
    Chisq = chisq,
    Df = df,
    `Pr(>Chisq)` = p,
    row.names = labels,
    check.names = FALSE
  )
  heading <- c(
    sprintf(
      "Likelihood-ratio comparison of %d drmTMB fits (%s)",
      k, estimators[[1L]]
    ),
    "Each model is tested against the one before it, ordered by number of parameters."
  )
  if (identical(kind, "bootstrap")) {
    heading <- c(
      heading,
      sprintf(
        "P-values use a parametric bootstrap from the reduced fit (nsim = %d).",
        as.integer(nsim)
      )
    )
  }
  attrs <- list(
    heading = heading,
    p.method = p_method,
    estimator = estimators[[1L]],
    class = c("anova", "data.frame")
  )
  if (identical(kind, "bootstrap")) {
    attrs$bootstrap.nsim <- boot_nsim
    attrs$bootstrap.seed <- boot_seed
    attrs$bootstrap.failed <- boot_failed
  }
  do.call(structure, c(list(out), attrs))
}

# ---------------------------------------------------------------------------
# engine = "julia" methods (parity leaf `uncited-accessors`, 2026-09-05).
#
# What was MEASURED on the bridge axis for this suite (DRM.jl aee371cc9, one
# Gaussian random-intercept pair, n = 360, G = 30; see
# docs/dev-log/evidence/julia-r-parity/uncited-accessors/):
#
#   * `aicc()`   REACHES an `engine = "julia"` fit through `aicc.default()`,
#                because `logLik.drmTMB_julia()` reports both `df` and `nobs`.
#                It equals DRM.jl's own `aicc(fit)` on the same payload to
#                0.000e+00 (856.6308350330), and `aicc(tmb_fit)` to 1.9e-11.
#                The value is the default's; `aicc.drmTMB_julia()` (above)
#                only adds the REML/MAP guard first (#1498).
#   * `lrtest`   `drm_lrtest()` likewise runs on two `drmTMB_julia` fits and
#                reproduces DRM.jl's `lrtest(reduced, full)` exactly
#                (statistic 277.6900074326, df 1, p 2.393265e-62). It stays
#                unexported and unwired, as the file header says.
#   * `anova()`  had NO method for `drmTMB_julia`, so it failed with a bare
#                `UseMethod` error while `anova(tmb_fit)` gave drmTMB's own
#                refusal. Same refusal now, whichever engine fitted the model.
#   * `weights()` fell through to `stats:::weights.default`, which returns
#                `object$weights` -- absent on a bridge fit -- so it returned
#                NULL SILENTLY, where `weights(tmb_fit)` on the same unweighted
#                model returns a length-360 vector of ones and DRM.jl's own
#                `weights(fit)` returns `ones(nobs(fit))` (measured: length
#                360, all one). That silent divergence is what the method below
#                closes.

#' @rdname model-comparison
#' @export
anova.drmTMB_julia <- function(object, ..., test = NULL) {
  cli::cli_abort(
    "{.fn anova} likelihood-ratio comparisons are not implemented for {.cls drmTMB_julia} fits."
  )
}

# AIC()/BIC() for engine = "julia" fits (#1498). A bridge fit does not inherit
# "drmTMB", so without these methods AIC()/BIC() fell through to
# stats::AIC.default()/BIC.default() and skipped the REML/MAP guard that
# AIC.drmTMB()/BIC.drmTMB() run, although the julia route fits REML and records
# `estimator = "REML"`. The guard runs first; NextMethod() then computes the
# values with the stats defaults, which keep the caller's object names as row
# names. Native fits mixed into `...` are read through their logLik() method.

#' @rdname model-comparison
#' @param k Penalty per parameter, as in [stats::AIC()].
#' @export
AIC.drmTMB_julia <- function(object, ..., k = 2) {
  fits <- c(list(object), list(...))
  drm_warn_ic_convergence_status(fits, "AIC")
  drm_warn_information_criterion(fits, "AIC")
  drm_muffle_ic_convergence_warning(NextMethod())
}

#' @rdname model-comparison
#' @export
BIC.drmTMB_julia <- function(object, ...) {
  fits <- c(list(object), list(...))
  drm_warn_ic_convergence_status(fits, "BIC")
  drm_warn_information_criterion(fits, "BIC")
  drm_muffle_ic_convergence_warning(NextMethod())
}

#' Prior weights of an `engine = "julia"` fit
#'
#' `engine = "julia"` refuses the `weights` argument at fit time
#' (`drmTMB_julia_bridge()` and its structured counterparts in
#' `R/julia-bridge.R` abort on a non-missing `weights`), so a bridge fit is unweighted by construction and its
#' prior weights are all one. Without this method `weights()` fell through to
#' `stats:::weights.default()` and returned `NULL` silently, while
#' `weights()` on the same model fitted with `engine = "tmb"` returns a vector
#' of ones. This reports the ones, matching both the native engine and
#' `DRM.jl`'s own `weights(fit) = ones(nobs(fit))` (`src/comparison.jl`).
#'
#' These are PRIOR (per-observation) weights, not Akaike model weights.
#'
#' The length comes from [nobs()], not from `object$nobs`: a joint
#' (`drmTMB_julia_joint`) fit counts only its OBSERVED rows
#' (`nobs.drmTMB_julia_joint()` is `sum(observed_y)`), so reading the raw field
#' would return a weight vector longer than the data the fit actually used.
#'
#' @param object A `drmTMB_julia` fit (including the `_xfam` and `_joint`
#'   subclasses, which inherit this method).
#' @param ... Unused; present for S3 consistency.
#' @return A numeric vector of ones, one per observation.
#' @export
weights.drmTMB_julia <- function(object, ...) {
  rep(1, stats::nobs(object))
}

drm_update_drmTMB_fit <- function(object, formula., extras, evaluate, envir) {
  call <- stats::getCall(object)
  if (is.null(call)) {
    call <- object$call
  }
  if (is.null(call)) {
    cli::cli_abort(
      c(
        "{.fn update} needs a fit that stores its original {.fn drmTMB} call.",
        "i" = "This object has no {.code call} component."
      )
    )
  }
  if (!missing(formula.) && length(formula.)) {
    if (!inherits(formula., "drm_formula")) {
      cli::cli_abort(
        c(
          "{.fn update} on a {.cls drmTMB} fit expects a full {.fn bf} specification.",
          "i" = paste0(
            "Use {.code update(fit, bf(...))} or {.code update(fit, formula = bf(...))}; ",
            "stats-style formula patches such as {.code . ~ . + x} are not supported."
          )
        )
      )
    }
    call$formula <- formula.
  }
  if (length(extras)) {
    if (is.null(names(extras)) || any(!nzchar(names(extras)))) {
      cli::cli_abort("Extra arguments to {.fn update} must be named.")
    }
    if (anyDuplicated(names(extras))) {
      cli::cli_abort("Extra arguments to {.fn update} must have unique names.")
    }
    existing <- !is.na(match(names(extras), names(call)))
    for (a in names(extras)[existing]) {
      call[[a]] <- extras[[a]]
    }
    if (any(!existing)) {
      call <- as.call(c(as.list(call), extras[!existing]))
    }
  }
  if (!evaluate) {
    return(call)
  }
  given <- c(names(extras), if (!missing(formula.) && length(formula.)) "formula")
  stored <- drm_update_stored_arguments(object, call, given, envir)
  drm_update_check_rows(object, call, given, stored, envir)
  if (length(stored) == 0L) {
    return(eval(call, envir = envir))
  }
  symbols <- paste0(".drmTMB_update_", names(stored))
  replay <- call
  replay[names(stored)] <- lapply(symbols, as.name)
  names(stored) <- symbols
  fit <- eval(replay, envir = list2env(stored, parent = envir))
  # The refit keeps the original call, not the names used to replay it.
  replaced <- sub(".drmTMB_update_", "", symbols, fixed = TRUE)
  fit$call[replaced] <- as.list(call)[replaced]
  fit$model$call_record$needs[replaced] <-
    object$model$call_record$needs[replaced]
  if ("data" %in% replaced) {
    drm_update_check_known_inputs(object, fit, "formula" %in% given)
  }
  fit
}

# Weights, the V of `meta_V()`, a mesh and row-wise coordinates belong to the
# rows of the data by position. update() may take them from the fit only
# together with the data of the fit; next to other data they would be paired
# with the wrong rows without any sign of it. The same holds the other way
# round: weights that are looked up now must not go with the stored data when
# they are not the weights of the fit.
drm_update_check_rows <- function(object, call, given, stored, envir) {
  model <- object$model
  abort <- function(what, why, how) {
    cli::cli_abort(
      c(paste0("{.fn update} cannot match ", what, " to the rows of the data."), "x" = why, "i" = how),
      class = "drmTMB_update_rows_unmatched"
    )
  }
  if ("data" %in% names(stored)) {
    if (!is.null(call$weights) && !"weights" %in% c(given, names(stored))) {
      now <- eval(call$weights, model$input_data, envir)
      if (!isTRUE(all.equal(as.numeric(now), as.numeric(model$input_weights)))) {
        abort(
          "{.arg weights}",
          "The data can only be taken from the fit, but {.code {deparse1(call$weights)}} is no longer what the fit was made with.",
          "Give both, for example {.code update(fit, data = ..., weights = ...)}."
        )
      }
    }
    return(invisible(NULL))
  }
  objects <- if ("formula" %in% given) {
    list()
  } else {
    drm_update_hidden_objects(object, call, stored, envir)
  }
  if (!"weights" %in% names(stored) && length(objects) == 0L) {
    return(invisible(NULL))
  }
  # A failure here is reported by the refit itself.
  data <- tryCatch(eval(call$data, envir), error = function(e) NULL)
  if (!is.data.frame(data) || drm_same_data(data, model$input_data)) {
    return(invisible(NULL))
  }
  if ("weights" %in% names(stored)) {
    abort(
      "the stored {.arg weights}",
      "The refit uses other data than the fit, or data that cannot be compared with those of the fit, and {.code {deparse1(call$weights)}} cannot be seen from here.",
      "Give the weights for these data, for example {.code update(fit, data = ..., weights = ...)}."
    )
  }
  bound <- drm_row_bound_objects(
    c(object$formula$calls, as.list(object$call$impute)), objects, data
  )
  if (length(bound) > 0L) {
    abort(
      "{.code {bound}}",
      "The refit uses other data than the fit, or data that cannot be compared with those of the fit, and the formula would still use {.code {bound}} from where the fit was made.",
      "Give a formula too, written where {.code {bound}} is made for these data: {.code update(fit, bf(...), data = ...)}."
    )
  }
  invisible(NULL)
}

# Objects that the formula of the refit takes from where the fit was made and
# not from where update() is called.
drm_update_hidden_objects <- function(object, call, stored, envir) {
  objects <- object$model$call_record$formula_objects
  if (length(objects) == 0L || "formula" %in% names(stored)) {
    return(objects)
  }
  formula <- tryCatch(eval(call$formula, envir), error = function(e) NULL)
  env <- drm_formula_env(formula, envir)
  objects[!vapply(names(objects), function(name) {
    identical(drm_lookup(name, env), drm_lookup(name, envir))
  }, logical(1L))]
}

# Does `new` hold every column of `old` with the same values, row by row?
drm_same_data <- function(new, old) {
  is.data.frame(old) && nrow(new) == nrow(old) &&
    all(names(old) %in% names(new)) &&
    identical(
      lapply(as.list(new)[names(old)], identity),
      lapply(as.list(old), identity)
    )
}

# Names of the `objects` that a formula matches to the rows of `data` by
# position. A relatedness matrix, a tree and a pedigree are matched to the
# groups by label, and drmTMB() stops when a label is missing. Coordinates are
# matched by label only when they have one named row for each group.
drm_row_bound_objects <- function(calls, objects, data) {
  bound <- character()
  by_label <- function(object, group) {
    if (!is.data.frame(object) && !is.matrix(object)) {
      return(FALSE)
    }
    levels <- unique(as.character(data[[group]]))
    nrow(object) == length(levels) &&
      all(levels %in% rownames(as.matrix(object)))
  }
  walk <- function(x) {
    if (!is.call(x)) {
      return(invisible(NULL))
    }
    marker <- drm_call_name(x)
    used <- intersect(unlist(drm_call_names(list(x))), names(objects))
    if (marker %in% c("meta_V", "meta_known_V")) {
      bound <<- c(bound, used)
    } else if (identical(marker, "spatial")) {
      group <- utils::tail(all.vars(x[[2L]]), 1L)
      place <- as.list(x)$coords
      labelled <- is.name(place) && as.character(place) %in% used &&
        by_label(objects[[as.character(place)]], group)
      if (!labelled) {
        bound <<- c(bound, used)
      }
    } else {
      for (part in as.list(x)[-1L]) walk(part)
    }
  }
  for (one in calls) walk(one)
  unique(bound)
}

# The data came from the fit. A V or coordinates that are looked up now must
# then still be those of the fit. With a new formula, only a V that is written
# as before is checked.
drm_update_check_known_inputs <- function(old, new, new_formula) {
  if (!identical(old$model$keep, new$model$keep)) {
    return(invisible(NULL))
  }
  known_v <- function(fit) {
    calls <- character()
    walk <- function(x) {
      if (is.call(x)) {
        if (drm_call_name(x) %in% c("meta_V", "meta_known_V")) {
          calls <<- c(calls, deparse1(as.list(x)[-1L]))
        }
        for (part in as.list(x)[-1L]) walk(part)
      }
    }
    for (one in fit$formula$calls) walk(one)
    unique(calls)
  }
  changed <- if (
    length(known_v(old)) > 0L && identical(known_v(old), known_v(new)) &&
      !isTRUE(all.equal(
        old$model$V_known, new$model$V_known, check.attributes = FALSE
      ))
  ) {
    "the V of {.fn meta_V}"
  } else if (
    !new_formula &&
      length(drm_different_known_structures(old$model, new$model, "spatial")) > 0L
  ) {
    "the coordinates or mesh of {.fn spatial}"
  }
  if (!is.null(changed)) {
    cli::cli_abort(
      c(
        paste0("{.fn update} cannot match ", changed, " to the rows of the data."),
        "x" = "The data can only be taken from the fit, but the object of that name seen from here is not the one the fit was made with.",
        "i" = "Give the data and the formula together: {.code update(fit, bf(...), data = ...)}."
      ),
      class = "drmTMB_update_rows_unmatched"
    )
  }
  invisible(NULL)
}

# Arguments of the stored call that update() takes from the fit and not from the
# call. As in stats::update.default(), the call is evaluated where update() is
# called. When an argument names an object that cannot be seen from there (data
# or a control object made inside a function), that argument gets the value the
# fit was made with. It is not looked up again where the fit was made: a loop or
# a later assignment there may have changed the object, and the refit would use
# other data without saying so. Arguments given to this update() are never
# replaced.
drm_update_stored_arguments <- function(object, call, given, envir) {
  record <- object$model$call_record
  replace <- setdiff(names(record$needs), given)
  replace <- replace[vapply(
    record$needs[replace],
    function(needs) !drm_sees_names(needs, envir),
    logical(1L)
  )]
  replace <- intersect(replace, names(call))
  # A formula given to an earlier update() is held in the call as a value. The
  # objects it names may have changed since, so they come from the fit too.
  if (
    !is.null(call$formula) && !is.language(call$formula) &&
      !"formula" %in% given && length(record$formula_objects) > 0L
  ) {
    replace <- union(replace, "formula")
  }
  stored <- list()
  for (argument in replace) {
    known <- switch(
      argument,
      data = ,
      weights = is.data.frame(object$model$input_data),
      formula = TRUE,
      argument %in% names(record$values)
    )
    if (!known) {
      cli::cli_abort(
        c(
          "{.fn update} cannot find what {.arg {argument}} was in the original call.",
          "x" = "{.code {deparse1(call[[argument]])}} names an object that cannot be seen from here, and the fit does not store it.",
          "i" = "Give it again, for example {.code update(fit, {argument} = ...)}. A fit made with {.code keep_data = FALSE} stores neither its data nor its weights."
        ),
        class = "drmTMB_update_object_not_found"
      )
    }
    stored[argument] <- list(switch(
      argument,
      data = object$model$input_data,
      weights = object$model$input_weights,
      formula = drm_record_formula(object$formula, record$formula_objects),
      record$values[[argument]]
    ))
  }
  stored
}

# The stored formula, with the objects it names (such as a relatedness matrix)
# as they were when the fit was made.
drm_record_formula <- function(formula, objects) {
  if (length(objects) > 0L) {
    formula$env <- list2env(objects, parent = drm_formula_env(formula, globalenv()))
  }
  formula
}

# What update() needs to know about the call that made a fit: per argument, the
# names of the objects it was built from (`needs`), and the values of arguments
# and formula objects that live in a function or `local()`. `values` holds the
# evaluated arguments except the data, the weights and the formula, which the
# fit stores elsewhere.
drm_call_record <- function(call, env, formula, data, values) {
  arguments <- as.list(call)[-1L]
  # Only these arguments are evaluated in the data. Elsewhere a name such as `g`
  # in `data = d[d$g == g, ]` is an object, also when the data have a column `g`.
  needs <- lapply(names(arguments), function(argument) {
    in_data <- argument %in% c("formula", "weights", "impute")
    drm_needed_names(
      arguments[[argument]], env, if (in_data) names(data) else character()
    )
  })
  names(needs) <- names(arguments)
  needs <- needs[lengths(needs) > 0L]
  is_local <- !vapply(needs, drm_sees_names, logical(1L), env = globalenv(), like = env)
  formula_env <- drm_formula_env(formula, env)
  objects <- drm_needed_names(
    c(formula$calls, as.list(values$impute)), formula_env, names(data)
  )
  formula_objects <- list()
  for (kind in names(objects)) {
    for (name in objects[[kind]]) {
      one <- stats::setNames(list(name), kind)
      if (!drm_sees_names(one, globalenv(), like = formula_env)) {
        mode <- if (identical(kind, "functions")) "function" else "any"
        formula_objects[name] <- list(drm_lookup(name, formula_env, mode)$value)
      }
    }
  }
  list(
    needs = needs,
    values = values[intersect(names(values), names(needs)[is_local])],
    formula_objects = formula_objects
  )
}

# Objects that an unevaluated argument (or a list of them) is built from: names
# used as values that stand for an object, and called functions. A name that is
# a data column is not looked up. A function does not count as an object for a
# name used as a value: `data` and `df` are functions on the search path. The
# `..1` that match.call() leaves for a forwarded argument is always needed.
drm_needed_names <- function(x, env, columns) {
  used <- drm_call_names(if (is.list(x)) x else list(x))
  values <- setdiff(used$values, columns)
  dots <- grepl("^[.][.][0-9]+$", values)
  found <- dots | vapply(values, function(name) {
    object <- if (grepl("^[.][.]", name)) NULL else drm_lookup(name, env)
    !is.null(object) && !is.function(object$value)
  }, logical(1L))
  functions <- used$functions[vapply(
    used$functions,
    function(name) !is.null(drm_lookup(name, env, "function")),
    logical(1L)
  )]
  c(
    if (any(found)) list(values = values[found]),
    if (length(functions) > 0L) list(functions = functions)
  )
}

# Can every object in `needs` (from drm_needed_names()) be seen from `env`? With
# `like`, it must also be the same object that is seen from there.
drm_sees_names <- function(needs, env, like = NULL) {
  sees <- function(name, mode) {
    if (grepl("^[.][.][0-9]+$", name)) {
      return(FALSE)
    }
    object <- drm_lookup(name, env, mode)
    if (is.null(object) || (mode == "any" && is.function(object$value))) {
      return(FALSE)
    }
    is.null(like) || identical(object, drm_lookup(name, like, mode))
  }
  all(vapply(needs$values, sees, logical(1L), mode = "any")) &&
    all(vapply(needs$functions, sees, logical(1L), mode = "function"))
}

# The object that `name` stands for in `env`, in a list, or NULL when there is
# none. An argument that was not supplied, or whose value fails, counts as none.
drm_lookup <- function(name, env, mode = "any") {
  tryCatch(
    list(value = get(name, envir = env, mode = mode)),
    error = function(e) NULL
  )
}

# Names in a list of unevaluated arguments: those used as values, and those
# called as functions.
drm_call_names <- function(arguments) {
  values <- functions <- character()
  walk <- function(x) {
    if (is.name(x)) {
      values <<- c(values, as.character(x))
    } else if (is.call(x)) {
      if (is.name(x[[1L]])) {
        functions <<- c(functions, as.character(x[[1L]]))
      } else {
        walk(x[[1L]])
      }
      # The name after `$` or `@` is not an object.
      parts <- seq_along(x)[-1L]
      if (identical(x[[1L]], quote(`$`)) || identical(x[[1L]], quote(`@`))) {
        parts <- 2L
      }
      for (i in parts) walk(x[[i]])
    }
  }
  for (argument in arguments) walk(argument)
  list(
    values = setdiff(unique(values), ""),
    functions = unique(functions)
  )
}

#' Update and refit a `drmTMB` model
#'
#' Replays the stored [drmTMB()] call. A new [bf()] object replaces the
#' formula; further named arguments (for example `data =`) override the
#' original call. As in [stats::update.default()], the call is evaluated in the
#' environment `update()` is called from, so the objects it names (such as the
#' data) are looked up there, and a changed object is used as it is now. A fit
#' made with `weights = D$w` therefore keeps the weights of `D` when you give
#' `data = new`; a column of the data (`weights = w`) follows the new data. When an
#' argument names an object that cannot be seen from there, for example because
#' the fit was made inside a function or `local()`, that argument gets the value
#' the fit was made with, which the fit stores. The data are never looked up
#' again in that function, where they may have changed since. A function of the
#' same name, such as `data()` or `df()`, does not count as the object. Weights, the
#' `V` of [meta_V()], a mesh and coordinates given per row belong to the rows of the
#' data, so `update()` stops when it would pair stored ones with other data, for
#' example in `update(fit, data = new)`; give them for the new data as well. A
#' relatedness matrix or tree is matched by label and is kept. A fit made
#' with `drm_control(keep_data = FALSE)` does not store its data or weights;
#' `update()` then stops and asks for them. Arguments given to `update()` itself,
#' such as `data =`, are always looked up where `update()` is called.
#'
#' Stats-style formula patches such as `. ~ . + x` are not supported; pass a
#' full `bf()` specification instead.
#'
#' @param object A fitted `drmTMB` model.
#' @param formula. A new [bf()] object, or omit to refit the stored formula.
#' @param ... Named arguments passed through to [drmTMB()].
#' @param evaluate If `FALSE`, return the unevaluated call instead of refitting.
#' @return A refitted `drmTMB` object, or an unevaluated call when
#'   `evaluate = FALSE`.
#' @export
update.drmTMB <- function(object, formula., ..., evaluate = TRUE) {
  # Capture ... here: forwarding `...` into drm_update_drmTMB_fit() would
  # leave match.call() with ..1 placeholders instead of the named expressions.
  mc <- match.call(expand.dots = FALSE)
  extras <- as.list(mc$...)
  drm_update_drmTMB_fit(
    object, formula., extras = extras, evaluate = evaluate,
    envir = parent.frame()
  )
}

#' @describeIn update.drmTMB Refit an `engine = "julia"` fit. Formula changes are
#'   not supported; replay the stored call or call [drmTMB()] again.
#' @export
update.drmTMB_julia <- function(object, formula., ..., evaluate = TRUE) {
  if (!missing(formula.) && length(formula.)) {
    cli::cli_abort(
      c(
        "{.fn update} with a new {.fn bf} formula is not implemented for {.cls drmTMB_julia} fits.",
        "i" = "Call {.fn drmTMB} again with {.code engine = \"julia\"}, or refit on {.code engine = \"tmb\"}."
      )
    )
  }
  mc <- match.call(expand.dots = FALSE)
  extras <- as.list(mc$...)
  drm_update_drmTMB_fit(
    object, formula., extras = extras, evaluate = evaluate,
    envir = parent.frame()
  )
}
