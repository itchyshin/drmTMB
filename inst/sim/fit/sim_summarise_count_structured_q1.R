phase18_summarise_count_structured_q1_fit <- function(
  fit,
  truth,
  cell_id = NA_character_,
  replicate = NA_integer_,
  elapsed = NA_real_,
  warnings = character(),
  profile_parameters = character(),
  profile_level = 0.70,
  profile_args = list(ystep = 0.50)
) {
  if (missing(truth)) {
    stop("`truth` is required.", call. = FALSE)
  }
  if (is.data.frame(truth)) {
    truth <- attr(truth, "truth", exact = TRUE)
  }
  if (!is.list(truth) || !identical(truth[["surface"]], "count_structured_q1")) {
    stop("`truth` must be a count structured q1 truth object.", call. = FALSE)
  }
  if (missing(fit) || !is.list(fit) || !inherits(fit, "drmTMB")) {
    stop("`fit` must be a drmTMB object.", call. = FALSE)
  }

  scalar <- function(x) {
    is.numeric(x) && is.null(dim(x)) && length(x) == 1L && is.finite(x)
  }
  choice <- function(x, choices) {
    is.character(x) && is.null(dim(x)) && length(x) == 1L && x %in% choices
  }
  named_values <- function(x, n) {
    is.numeric(x) && is.null(dim(x)) && length(x) == n &&
      all(is.finite(x)) && !is.null(names(x)) && !anyNA(names(x)) &&
      all(nzchar(names(x))) && !anyDuplicated(names(x))
  }
  whole <- function(x, minimum = 1) {
    scalar(x) && x >= minimum && x <= .Machine$integer.max && x == floor(x)
  }
  if (
    !choice(truth[["family"]], c("poisson", "nbinom2")) ||
      !choice(truth[["structured_type"]], c("spatial", "animal", "relmat")) ||
      !choice(truth[["group"]], c("site", "id")) ||
      !choice(truth[["geometry"]], c("ring", "stretched", "clustered")) ||
      !named_values(truth[["beta_mu"]], 2L) ||
      (identical(truth$family, "nbinom2") &&
        !named_values(truth[["beta_sigma"]], 2L)) ||
      !named_values(truth[["sd"]], 1L) || truth$sd < 0 ||
      !whole(truth[["n_level"]], 3) || !whole(truth[["n_per_level"]]) ||
      !scalar(truth[["mean_count"]]) || truth$mean_count <= 0 ||
      !scalar(truth[["sigma_baseline"]]) || truth$sigma_baseline <= 0 ||
      !scalar(truth[["matrix_decay"]]) ||
      truth$matrix_decay < 0 || truth$matrix_decay >= 1
  ) {
    stop("`truth` contains invalid or missing structured q1 fields.", call. = FALSE)
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (
    !identical(replicate, NA_integer_) && !identical(replicate, NA_real_) &&
      !whole(replicate)
  ) {
    stop("`replicate` must be a positive whole number or NA.", call. = FALSE)
  }
  if (
    !identical(elapsed, NA_real_) && !identical(elapsed, NA_integer_) &&
      (!scalar(elapsed) || elapsed < 0)
  ) {
    stop("`elapsed` must be a non-negative finite number or NA.", call. = FALSE)
  }
  if (!is.character(warnings) || !is.null(dim(warnings)) || anyNA(warnings)) {
    stop("`warnings` must be a character vector without NA.", call. = FALSE)
  }
  if (!scalar(profile_level) || profile_level <= 0 || profile_level >= 1) {
    stop("`profile_level` must be one number strictly between 0 and 1.", call. = FALSE)
  }
  if (!is.list(profile_args) || is.data.frame(profile_args)) {
    stop("`profile_args` must be a list.", call. = FALSE)
  }
  if ("ystep" %in% names(profile_args) &&
      (!scalar(profile_args[["ystep"]]) || profile_args[["ystep"]] <= 0)) {
    stop("`profile_args$ystep` must be a positive finite number.", call. = FALSE)
  }
  profile_map <- phase18_count_structured_q1_profile_parameter_map(
    truth = truth,
    parameters = profile_parameters
  )

  safe <- function(expr) tryCatch(expr, error = function(e) NULL)
  extract <- function(values, reference) {
    out <- stats::setNames(rep(NA_real_, length(reference)), names(reference))
    values <- safe(values)
    if (is.numeric(values) && is.null(dim(values)) && !is.null(names(values))) {
      matched <- match(names(reference), names(values))
      ok <- !is.na(matched) & is.finite(values[matched])
      out[ok] <- values[matched[ok]]
    }
    out
  }
  mu_truth <- truth$beta_mu
  sigma_truth <- if (identical(truth$family, "nbinom2")) {
    truth$beta_sigma
  } else {
    numeric()
  }
  sd_truth <- truth$sd

  mu_est <- extract(stats::coef(fit, dpar = "mu"), mu_truth)
  sigma_est <- if (identical(truth$family, "nbinom2")) {
    extract(stats::coef(fit, dpar = "sigma"), sigma_truth)
  } else {
    numeric()
  }
  sd_est <- extract(fit[["sdpars"]][["mu"]], sd_truth)

  estimate <- c(mu_est, sigma_est, sd_est)
  truth_value <- c(mu_truth, sigma_truth, sd_truth)
  sigma_parameter <- if (length(sigma_est) > 0L) {
    paste0("sigma:", names(sigma_est))
  } else {
    character()
  }
  parameter <- c(
    paste0("mu:", names(mu_est)),
    sigma_parameter,
    paste0("sd:mu:", names(sd_est))
  )
  names(estimate) <- parameter
  names(truth_value) <- parameter
  parameter_class <- c(
    rep("fixed_mu", length(mu_est)),
    rep("fixed_sigma", length(sigma_est)),
    rep("structured_sd", length(sd_est))
  )
  convergence <- safe(fit[["opt"]][["convergence"]])
  pd_hess <- safe(fit[["sdr"]][["pdHess"]])
  n_obs <- safe(stats::nobs(fit))
  if (!scalar(n_obs) || n_obs < 0) {
    n_obs <- NA_real_
  }
  error <- estimate - truth_value
  error[!is.finite(error)] <- NA_real_

  out <- data.frame(
    surface = "count_structured_q1",
    family = truth$family,
    structured_type = truth$structured_type,
    group = truth$group,
    cell_id = cell_id,
    replicate = replicate,
    parameter = parameter,
    parameter_class = parameter_class,
    truth = unname(truth_value),
    estimate = unname(estimate),
    std.error = unname(phase18_count_structured_q1_std_error(fit, parameter)),
    error = unname(error),
    converged = scalar(convergence) && isTRUE(convergence == 0),
    pdHess = isTRUE(pd_hess),
    nobs = n_obs,
    n_level = truth$n_level,
    n_per_level = truth$n_per_level,
    sd_structured = unname(sd_truth)[[1L]],
    mean_count = truth$mean_count,
    sigma_baseline = truth$sigma_baseline,
    geometry = truth$geometry,
    matrix_decay = truth$matrix_decay,
    elapsed = elapsed,
    warning_count = length(warnings),
    warnings = paste(warnings, collapse = " | "),
    stringsAsFactors = FALSE
  )
  intervals <- function(parameters) {
    phase18_profile_interval_columns(
      out,
      fit = fit,
      parameters = parameters,
      conf.level = profile_level,
      interval_scale = "public_sd",
      profile_args = profile_args
    )
  }
  out <- tryCatch(
    intervals(profile_map),
    error = function(e) {
      fallback <- intervals(character())
      requested <- fallback$parameter %in% names(profile_map)
      if ("profile.status" %in% names(fallback)) {
        fallback$profile.status[requested] <- "failed"
      }
      if ("profile.message" %in% names(fallback)) {
        fallback$profile.message[requested] <- conditionMessage(e)
      }
      fallback
    }
  )
  for (column in intersect(
    c("profile.conf.low", "profile.conf.high", "conf.low", "conf.high"),
    names(out)
  )) {
    values <- out[[column]]
    if (!is.numeric(values) || !is.null(dim(values))) {
      values <- rep(NA_real_, nrow(out))
    }
    values[!is.finite(values)] <- NA_real_
    out[[column]] <- values
  }
  phase18_count_structured_q1_attach_status(out, fit, truth$structured_type)
}

phase18_count_structured_q1_profile_parameter_map <- function(
  truth,
  parameters = character()
) {
  if (
    !is.list(truth) || !identical(truth[["surface"]], "count_structured_q1") ||
      !is.numeric(truth[["sd"]]) || length(truth[["sd"]]) != 1L ||
      !is.null(dim(truth$sd)) || !is.finite(truth$sd) || truth$sd < 0 ||
      is.null(names(truth$sd)) || anyNA(names(truth$sd)) ||
      !nzchar(names(truth$sd))
  ) {
    stop("`truth` must be a count structured q1 truth object.", call. = FALSE)
  }
  if (
    !is.character(parameters) || !is.null(dim(parameters)) ||
      anyNA(parameters) || any(!nzchar(trimws(parameters)))
  ) {
    stop("`parameters` must be a character vector without missing or empty names.",
      call. = FALSE)
  }
  if (length(parameters) == 0L) {
    return(character())
  }

  public_target <- paste0("sd:mu:", names(truth$sd))
  aliases <- stats::setNames(
    c(public_target, public_target),
    c(public_target, "log_sd_phylo")
  )
  requested <- aliases[intersect(parameters, names(aliases))]
  targets <- unique(unname(requested))
  stats::setNames(targets, targets)
}

phase18_count_structured_q1_attach_status <- function(
  summary,
  fit,
  structured_type
) {
  targets <- tryCatch(
    profile_targets(fit),
    error = function(e) NULL
  )
  diagnostics <- tryCatch(
    check_drm(fit),
    error = function(e) NULL
  )

  summary$profile_target_status <- "unavailable"
  summary$profile_target_parameter <- NA_character_
  summary$diagnostic_status <- NA_character_
  summary$diagnostic_message <- NA_character_
  summary$fit_diagnostic_status <- "unavailable"
  summary$fit_diagnostic_message <- NA_character_
  summary$hessian_status <- "unavailable"
  summary$hessian_message <- NA_character_
  summary$sd_boundary_status <- "unavailable"
  summary$sd_boundary_message <- NA_character_

  if (
    is.data.frame(targets) &&
      all(c("parm", "profile_ready", "tmb_parameter") %in% names(targets)) &&
      is.atomic(targets$parm) && is.null(dim(targets$parm)) &&
      is.logical(targets$profile_ready) && is.null(dim(targets$profile_ready)) &&
      is.atomic(targets$tmb_parameter) && is.null(dim(targets$tmb_parameter))
  ) {
    matched <- match(summary$parameter, targets$parm)
    ready <- targets$profile_ready[matched]
    ok <- !is.na(matched) & !is.na(ready)
    summary$profile_target_status[ok] <- ifelse(ready[ok], "ready", "not_ready")
    summary$profile_target_parameter[ok] <-
      as.character(targets$tmb_parameter[matched[ok]])
  }

  if (
    is.data.frame(diagnostics) &&
      all(c("check", "status", "message") %in% names(diagnostics)) &&
      all(vapply(
        c("check", "status", "message"),
        function(column) {
          x <- diagnostics[[column]]
          is.atomic(x) && is.null(dim(x))
        },
        logical(1L)
      ))
  ) {
    diagnostics <- data.frame(
      check = as.character(diagnostics[["check"]]),
      status = as.character(diagnostics[["status"]]),
      message = as.character(diagnostics[["message"]]),
      stringsAsFactors = FALSE
    )
    summary <- phase18_count_structured_q1_attach_fit_diagnostics(
      summary,
      diagnostics
    )
    diagnostic_rows <- diagnostics$check %in%
      c(
        paste0(structured_type, "_mu_replication"),
        paste0(structured_type, "_mu_diagnostics")
      )
    status <- paste(diagnostics$status[diagnostic_rows], collapse = " | ")
    message <- paste(diagnostics$message[diagnostic_rows], collapse = " | ")
    if (!nzchar(status)) {
      status <- "missing"
      message <- paste0(structured_type, " mu diagnostic row not found")
    }
    summary$diagnostic_status[summary$parameter_class == "structured_sd"] <-
      status
    summary$diagnostic_message[summary$parameter_class == "structured_sd"] <-
      message
  }

  summary
}

phase18_count_structured_q1_attach_fit_diagnostics <- function(
  summary,
  diagnostics
) {
  hessian <- phase18_count_structured_q1_diagnostic_row(
    diagnostics,
    "hessian_positive_definite"
  )
  sd_boundary <- phase18_count_structured_q1_diagnostic_row(
    diagnostics,
    "random_effect_sd_boundary"
  )
  fit_rows <- diagnostics[
    diagnostics$check %in%
      c(
        "hessian_positive_definite",
        "standard_errors_finite",
        "positive_scale",
        "random_effect_sd_boundary"
      ),
    ,
    drop = FALSE
  ]

  summary$hessian_status <- hessian$status
  summary$hessian_message <- hessian$message
  summary$sd_boundary_status <- sd_boundary$status
  summary$sd_boundary_message <- sd_boundary$message
  summary$fit_diagnostic_status <-
    phase18_count_structured_q1_diagnostic_rollup(fit_rows$status)
  summary$fit_diagnostic_message <-
    phase18_count_structured_q1_diagnostic_message(fit_rows)
  summary
}

phase18_count_structured_q1_diagnostic_row <- function(diagnostics, check) {
  if (
    !is.data.frame(diagnostics) ||
      !all(c("check", "status", "message") %in% names(diagnostics))
  ) {
    return(list(status = "missing", message = paste(check, "row missing")))
  }
  row <- diagnostics[diagnostics$check %in% check, , drop = FALSE]
  if (nrow(row) == 0L) {
    return(list(status = "missing", message = paste(check, "row missing")))
  }
  list(
    status = row$status[[1L]],
    message = row$message[[1L]]
  )
}

phase18_count_structured_q1_diagnostic_rollup <- function(status) {
  status <- as.character(status)
  if (length(status) == 0L || all(is.na(status))) {
    return("unavailable")
  }
  if (any(status == "error", na.rm = TRUE)) {
    return("error")
  }
  if (any(status == "warning", na.rm = TRUE)) {
    return("warning")
  }
  if (any(status == "note", na.rm = TRUE)) {
    return("note")
  }
  if (all(status == "ok", na.rm = TRUE)) {
    return("ok")
  }
  "unavailable"
}

phase18_count_structured_q1_diagnostic_message <- function(diagnostics) {
  if (
    !is.data.frame(diagnostics) || nrow(diagnostics) == 0L ||
      !all(c("check", "status", "message") %in% names(diagnostics)) ||
      all(is.na(diagnostics$status))
  ) {
    return("Selected fit-level diagnostic rows are unavailable.")
  }
  flagged <- diagnostics[
    diagnostics$status %in% c("error", "warning", "note"),
    ,
    drop = FALSE
  ]
  if (nrow(flagged) == 0L) {
    return("Selected fit-level diagnostics are ok.")
  }
  paste(
    paste(flagged$check, flagged$message, sep = ": "),
    collapse = " | "
  )
}

phase18_count_structured_q1_std_error <- function(fit, parameter) {
  if (
    !is.character(parameter) || !is.null(dim(parameter)) ||
      anyNA(parameter) || any(!nzchar(parameter))
  ) {
    stop("`parameter` must be a character vector of names.", call. = FALSE)
  }
  out <- stats::setNames(rep(NA_real_, length(parameter)), parameter)
  coefficients <- tryCatch(
    summary(fit)[["coefficients"]],
    error = function(e) NULL
  )
  if (
    !(is.data.frame(coefficients) || is.matrix(coefficients)) ||
      !"std_error" %in% colnames(coefficients) ||
      is.null(rownames(coefficients))
  ) {
    return(out)
  }
  se <- tryCatch(
    if (is.data.frame(coefficients)) {
      coefficients[["std_error"]]
    } else {
      coefficients[, "std_error", drop = TRUE]
    },
    error = function(e) NULL
  )
  if (!is.numeric(se) || !is.null(dim(se)) || length(se) != nrow(coefficients)) {
    return(out)
  }
  matched <- match(parameter, rownames(coefficients))
  ok <- !is.na(matched) & is.finite(se[matched])
  out[ok] <- se[matched[ok]]
  out
}
