# Finite-state missing predictors use the common Julia likelihood. Native R
# owns parsing, ordered-factor contrasts and the response-row policy.
drm_julia_finite_names <- function(x, minimum = 1L) {
  is.character(x) && is.null(dim(x)) && length(x) >= minimum &&
    !anyNA(x) && all(nzchar(x)) && !anyDuplicated(x)
}

drm_julia_finite_rows <- function(x, upper = .Machine$integer.max) {
  if (!is.numeric(x) || !is.null(dim(x)) || any(!is.finite(x)) ||
      any(x < 1 | x > upper | x != floor(x)) || anyDuplicated(x)) {
    cli::cli_abort("Finite-state Julia original_row must contain unique positive integer row IDs in range.")
  }
  as.integer(x)
}

drm_julia_finite_mask <- function(x, label) {
  if (!is.null(dim(x)) || !(is.logical(x) || is.numeric(x))) {
    cli::cli_abort("Finite-state Julia {label} must be a logical or binary vector.")
  }
  drm_julia_joint_mask(x, label)
}

# Julia uses rank([1 X]) == rank(X), including implicit intercepts from dummy columns.
drm_julia_finite_rank <- function(x) {
  d <- svd(x, nu = 0L, nv = 0L)$d
  sum(d > min(dim(x)) * .Machine$double.eps * d[1L])
}

drm_julia_finite_validate_payload <- function(p) {
  if (!drm_julia_finite_names(p$variable) || length(p$variable) != 1L ||
      !drm_julia_finite_names(p$levels, 3L)) {
    cli::cli_abort("Finite-state Julia predictors need one variable and at least three distinct declared levels.")
  }
  if (!drm_julia_finite_names(p$mu_names) || !drm_julia_finite_names(p$sigma_names) ||
      !drm_julia_finite_names(p$predictor_names, as.integer(p$predictor == "categorical"))) {
    cli::cli_abort("Finite-state Julia design names must be distinct and nonempty within each block.")
  }
  n <- length(drm_julia_finite_rows(p$original_row))
  K <- length(p$levels)
  oy <- drm_julia_finite_mask(p$observed_y, "observed_y")
  ox <- drm_julia_finite_mask(p$observed_x, "observed_x")
  if (!n || length(oy) != n || length(ox) != n || !is.numeric(p$x) ||
      !is.null(dim(p$x)) || length(p$x) != n || any(!p$x[ox] %in% seq_len(K))) {
    cli::cli_abort("Finite-state Julia rows, masks or observed state codes are invalid.")
  }

  # Result-only callers may retain just the row and coefficient metadata.
  designs <- c("X_mu", "X_mu_state", "X_sigma", "X_predictor")
  transport <- c(designs, "y", "state_layout", "options")
  if (!any(transport %in% names(p))) return(invisible(NULL))
  required <- c("schema", "predictor", "variable", "levels", "x", "observed_y",
                "observed_x", "mu_names", "sigma_names", "predictor_names", "original_row",
                transport)
  if (!setequal(names(p), required) || !identical(p$state_layout, "row_then_state") ||
      !is.numeric(p$y) || !is.null(dim(p$y)) || length(p$y) != n ||
      any(!is.finite(p$y[oy]))) {
    cli::cli_abort("Finite-state Julia payload requires the v1 fields, row_then_state layout and finite observed responses.")
  }
  opts <- p$options
  if (!is.list(opts) || (length(opts) &&
      (!identical(names(opts), "g_tol") || !is.numeric(opts$g_tol) ||
       length(opts$g_tol) != 1L || !is.null(dim(opts$g_tol)) ||
       !is.finite(opts$g_tol) || opts$g_tol <= 0))) {
    cli::cli_abort("Finite-state Julia options allow only a finite positive g_tol.")
  }
  widths <- c(length(p$mu_names), length(p$mu_names), length(p$sigma_names),
              length(p$predictor_names))
  for (j in seq_along(designs)) {
    key <- designs[j]
    A <- p[[key]]
    nr <- if (key == "X_mu_state") n * K else n
    if (!is.matrix(A) || !is.numeric(A) || nrow(A) != nr || ncol(A) != widths[j] ||
        any(!is.finite(A))) {
      cli::cli_abort("Finite-state Julia {key} must be a finite matrix with dimensions {nr} by {widths[j]}.")
    }
  }
  Xp <- p$X_predictor
  if (p$predictor == "ordinal" && ncol(Xp) &&
      drm_julia_finite_rank(cbind(1, Xp)) == drm_julia_finite_rank(Xp)) {
    cli::cli_abort("Finite-state Julia ordinal predictor design must not span an intercept.")
  }
  ids <- which(ox)
  state <- p$X_mu_state[(ids - 1) * K + p$x[ids], , drop = FALSE]
  mu <- p$X_mu[ids, , drop = FALSE]
  if (any(abs(state - mu) > 1e-12 * pmax(1, abs(state), abs(mu)))) {
    cli::cli_abort("Finite-state Julia observed design and state order disagree.")
  }
  invisible(NULL)
}

drm_julia_finite_joint_payload <- function(spec, mi_setup, response_drop) {
  if (missing(spec) || missing(mi_setup) || missing(response_drop) ||
      !is.list(spec) || !is.list(mi_setup) || !is.list(response_drop) ||
      !is.list(spec$X) || !is.list(spec$missing_data)) {
    cli::cli_abort("Invalid finite-state Julia preparation inputs.")
  }
  model <- spec[["missing_predictor"]]
  fixed <- function(effect) {
    is.null(effect) || (is.list(effect) && (is.null(effect$enabled) || isFALSE(effect$enabled)))
  }
  if (!is.list(model) || !is.character(model$family) || length(model$family) != 1L ||
      !is.null(dim(model$family)) || !model$family %in% c("ordinal", "categorical") ||
      !fixed(model$random) || !fixed(model$structured)) {
    cli::cli_abort("Finite-state Julia predictors require fixed-effect ordinal or categorical imputation models.")
  }
  if (!identical(model$variable, mi_setup$variable)) {
    cli::cli_abort("Finite-state Julia predictor name mismatch.")
  }
  row_map <- drm_julia_finite_rows(response_drop$original_row)
  remap <- function(ids) row_map[drm_julia_finite_rows(ids, length(row_map))]
  spec$missing_data$original_row <- remap(spec$missing_data$original_row)
  spec$missing_data$predictors <- lapply(spec$missing_data$predictors, function(info) {
    if (!is.list(info)) cli::cli_abort("Invalid finite-state Julia predictor row metadata.")
    info$original_row <- remap(info$original_row)
    info
  })
  mu <- spec$X[["mu"]]
  state <- model[["X_mu_state"]]
  if (!all(vapply(list(mu, state, spec$X$sigma, model[["X"]]), is.matrix, logical(1)))) {
    cli::cli_abort("Finite-state Julia designs must be matrices.")
  }
  if (!is.null(colnames(state)) && !identical(colnames(state), colnames(mu))) {
    cli::cli_abort("Finite-state Julia state design columns must match the mu design in order.")
  }
  payload <- list(
    schema = "joint_missing_finite_v1", predictor = model$family, variable = model$variable,
    levels = unname(model$levels), y = spec$y, x = model$x,
    observed_y = drm_julia_finite_mask(spec$missing_data$observed_y, "observed_y"),
    observed_x = drm_julia_finite_mask(model$observed, "observed_x"),
    X_mu = mu, X_mu_state = state, state_layout = "row_then_state",
    X_sigma = spec$X$sigma, X_predictor = model$X,
    mu_names = unname(colnames(mu)), sigma_names = unname(colnames(spec$X$sigma)),
    predictor_names = unname(as.character(colnames(model$X))),
    original_row = spec$missing_data$original_row, options = list(g_tol = 1e-8)
  )
  drm_julia_finite_validate_payload(payload)
  payload$y <- as.numeric(payload$y)
  payload$x <- as.numeric(payload$x)
  for (key in c("X_mu", "X_mu_state", "X_sigma", "X_predictor")) {
    payload[[key]] <- drm_julia_joint_numeric_matrix(payload[[key]], key)
  }
  list(payload = payload, spec = spec)
}

# Cutpoint coordinates stay in raw transport, while public coef/vcov contain
# only regression coefficients, matching native ordinal-predictor fits.
drm_julia_finite_joint_contract <- function(result, prepared) {
  p <- if (is.list(prepared)) prepared[["payload"]]
  if (!is.list(p) || !is.list(result) || anyDuplicated(names(p)) ||
      anyDuplicated(names(result)) ||
      !identical(p[["schema"]], "joint_missing_finite_v1") ||
      !identical(result[["schema"]], "joint_missing_finite_result_v1") ||
      !is.character(p[["predictor"]]) || length(p$predictor) != 1L ||
      !is.null(dim(p$predictor)) || !p$predictor %in% c("ordinal", "categorical")) {
    cli::cli_abort("Unknown finite-state Julia result schema or family.")
  }
  metadata <- c("levels", "variable", "mu_names", "sigma_names", "predictor_names",
                "original_row", "observed_y", "observed_x", "x")
  fields <- c("coefficients", "coefficient_blocks", "coefficient_terms", "coef_names",
              "vcov", "vcov_names", "covariance_status", "original_row", "observed_y",
              "observed_x", "imputation", "predictor_levels", "conditional_probabilities")
  if (!all(metadata %in% names(p)) || !all(fields %in% names(result))) {
    cli::cli_abort("Finite-state Julia payload or result is missing required fields.")
  }
  drm_julia_finite_validate_payload(p)
  K <- length(p$levels)
  blocks <- c(rep("mu",length(p$mu_names)),rep("sigma",length(p$sigma_names)))
  terms <- c(p$mu_names,p$sigma_names)
  if(p$predictor=="ordinal") {
    blocks <- c(blocks,rep(paste0("rawcut_",p$variable),K-1L))
    terms <- c(terms,"cut1",paste0("log_spacing",seq.int(2L,K-1L)))
    pn <- p$predictor_names
  } else pn <- unlist(lapply(p$levels[-1L],function(level) paste0(level,":",p$predictor_names)),use.names=FALSE)
  blocks <- c(blocks,rep(paste0("mi_",p$variable),length(pn)));terms <- c(terms,pn)
  raw_names <- paste0(blocks,"_",terms)
  if (!identical(unname(result$coefficient_blocks), blocks) ||
      !identical(unname(result$coefficient_terms), terms) ||
      !identical(unname(result$coef_names), raw_names) || anyDuplicated(raw_names)) {
    cli::cli_abort("Finite-state Julia coefficient ordering does not match the prepared contract.")
  }
  if (!is.numeric(result$coefficients) || !is.null(dim(result$coefficients)) ||
      length(result$coefficients) != length(blocks) ||
      (!is.null(names(result$coefficients)) && !identical(names(result$coefficients), raw_names))) {
    cli::cli_abort("Finite-state Julia coefficients must be a numeric vector in raw parameter order.")
  }
  theta <- drm_julia_joint_result_vector(result$coefficients, "coefficients")
  V <- result$vcov
  if (!(is.numeric(V) || (is.logical(V) && all(is.na(V)))) ||
      (!is.null(dim(V)) && !is.matrix(V)) ||
      any(vapply(dimnames(V), function(x) !is.null(x) && !identical(x, raw_names), logical(1))) ||
      !identical(unname(result$vcov_names), raw_names) ||
      !is.character(result$covariance_status) || !is.null(dim(result$covariance_status))) {
    cli::cli_abort("Finite-state Julia covariance must use numeric values and both axes in coefficient order.")
  }
  V <- drm_julia_vcov(drm_julia_joint_validate_raw_vcov(result, raw_names), raw_names)
  if (!anyNA(V) && any(abs(V - t(V)) > 1e-12 * pmax(1, abs(V), abs(t(V))))) {
    cli::cli_abort("Finite-state Julia covariance must be symmetric entry by entry.")
  }
  for (key in c("original_row", "observed_y", "observed_x")) {
    if (!is.null(dim(result[[key]])) || !is.atomic(result[[key]])) {
      cli::cli_abort("Finite-state Julia {key} must be a vector.")
    }
  }
  tab <- result$imputation
  if (!is.list(tab) || anyDuplicated(names(tab)) ||
      any(vapply(tab, function(x) !is.atomic(x) || !is.null(dim(x)), logical(1))) ||
      !is.numeric(tab$estimate) ||
      !(is.numeric(tab$std_error) || (is.logical(tab$std_error) && all(is.na(tab$std_error)))) ||
      any(is.infinite(tab$std_error))) {
    cli::cli_abort("Invalid finite-state Julia imputation columns, estimates or standard errors.")
  }
  rows <- drm_julia_joint_validate_result_rows(result,p)
  imputation <- drm_julia_joint_validate_imputation(result,p,rows)
  if(identical(as.character(result$covariance_status),"observed_information_inverse")) {
    expected_status <- ifelse(!rows$observed_x & p$predictor=="categorical",
      "route_conditional_se_unavailable","ok")
    if(!identical(as.character(imputation$uncertainty_status),expected_status)) {
      cli::cli_abort("Finite-state Julia uncertainty statuses do not match the predictor family and observed rows.")
    }
    if(p$predictor=="categorical" && (any(imputation$se_available) || any(is.finite(imputation$std_error)))) {
      cli::cli_abort("Categorical imputation has no metric standard error.")
    }
  }
  probabilities <- result$conditional_probabilities;n <- length(rows$original_row)
  if(!identical(unname(result$predictor_levels), p$levels) ||
     !is.matrix(probabilities) || !is.numeric(probabilities) ||
     (!is.null(colnames(probabilities)) && !identical(colnames(probabilities), p$levels)) ||
     !identical(dim(probabilities),c(n,K)) || any(!is.finite(probabilities)) ||
     any(probabilities < 0 | probabilities > 1) || any(abs(rowSums(probabilities)-1)>1e-10)) {
    cli::cli_abort("Finite-state Julia posterior probabilities or level order are invalid.")
  }
  ids <- which(rows$observed_x)
  if(length(ids)) {
    expected <- matrix(0,length(ids),K);expected[cbind(seq_along(ids),as.integer(p$x[ids]))] <- 1
    if(max(abs(probabilities[ids,,drop=FALSE]-expected))>1e-12) cli::cli_abort("Observed finite-state posteriors must retain their observed category.")
  }
  point <- if(p$predictor=="ordinal") as.numeric(probabilities %*% seq_len(K)) else max.col(probabilities,ties.method="first")
  if(max(abs(point-as.numeric(imputation$estimate)))>1e-10) cli::cli_abort("Finite-state Julia imputation does not match posterior probabilities.")
  if(p$predictor=="ordinal") {
    raw <- theta[startsWith(blocks,"rawcut_")];cuts <- cumsum(c(raw[1L],exp(raw[-1L])))
    ordinal <- result[["ordinal"]]
    if (!is.list(ordinal) || anyDuplicated(names(ordinal)) ||
        !identical(unname(ordinal[["labels"]]), paste0(p$levels[-K], "|", p$levels[-1L])) ||
        !is.numeric(ordinal[["cutpoints"]]) || !is.numeric(ordinal[["theta_raw"]]) ||
        !is.null(dim(ordinal$cutpoints)) || !is.null(dim(ordinal$theta_raw)) ||
        length(ordinal$cutpoints) != K - 1L || length(ordinal$theta_raw) != K - 1L ||
        any(!is.finite(ordinal$cutpoints)) || any(!is.finite(ordinal$theta_raw)) ||
        any(!is.finite(cuts)) || any(diff(cuts) <= 0) || any(diff(ordinal$cutpoints) <= 0) ||
        any(abs(ordinal$cutpoints - cuts) > 1e-10) || any(abs(ordinal$theta_raw - raw) > 1e-10)) {
      cli::cli_abort("Finite-state Julia cutpoint metadata disagrees with raw coordinates.")
    }
    sd <- sqrt(rowSums(probabilities*(matrix(seq_len(K),n,K,byrow=TRUE)-point)^2))
    valid <- !rows$observed_x & as.character(imputation$uncertainty_status)=="ok"
    if(any(abs(as.numeric(imputation$std_error)[valid]-sd[valid])>1e-10)) cli::cli_abort("Ordinal imputation SD must be the conditional score SD.")
  } else if(!is.null(result[["ordinal"]])) cli::cli_abort("Categorical predictor must not contain ordinal cutpoint metadata.")
  list(result=result,payload=p,variable=p$variable,predictor=p$predictor,
       raw_names=raw_names,raw_theta=stats::setNames(theta,raw_names),raw_vcov=V,
       blocks=blocks,terms=terms,rows=rows,imputation=imputation)
}

drm_julia_finite_factor_data <- function(data, variable, levels, ordered, allow_missing=FALSE) {
  if (!is.data.frame(data) || !drm_julia_finite_names(variable) || length(variable) != 1L ||
      sum(names(data) %in% variable) != 1L) {
    cli::cli_abort("Finite-state prediction requires predictor data with one matching column.")
  }
  if (!drm_julia_finite_names(levels, 3L)) {
    cli::cli_abort("Finite-state prediction requires at least three distinct, nonempty fitted levels.")
  }
  flag <- function(x) is.logical(x) && length(x) == 1L && is.null(dim(x)) && !is.na(x)
  if (!flag(ordered) || !flag(allow_missing)) {
    cli::cli_abort("Finite-state prediction requires TRUE or FALSE for ordered and allow_missing.")
  }
  values <- data[[variable]]
  single_column <- is.matrix(values) && ncol(values) == 1L
  if (!is.atomic(values) || (!is.null(dim(values)) && !single_column) ||
      length(values) != nrow(data)) {
    cli::cli_abort("Finite-state prediction requires a vector of fitted levels.")
  }
  x <- as.character(values)
  if (any(!is.na(x) & !x %in% levels) || (!allow_missing && anyNA(x))) {
    cli::cli_abort("Finite-state prediction requires observed predictor values from the fitted levels.")
  }
  if (allow_missing) x[is.na(x)] <- levels[1L]
  data[[variable]] <- factor(x, levels = levels, ordered = ordered)
  data
}
