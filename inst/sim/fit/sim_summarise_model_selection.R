phase18_ms_fit_spec <- function() {
  data.frame(
    scenario = c("normal_tail", "heavy_tail", "nb2_counts", "extra_zeros",
                 "constant_sigma", "sigma_signal"),
    candidate_set = rep(c("gaussian_student", "nb2_zinb2", "sigma_formula"),
                        each = 2L),
    selection_target = c("Gaussian", "Student-t", "NB2", "ZINB2",
                         "sigma ~ 1", "sigma ~ x"),
    response_family = c("gaussian", "student", "nbinom2", "zinb2",
                        "gaussian", "gaussian"),
    stringsAsFactors = FALSE
  )
}

phase18_ms_fit_columns <- function(x, required, name) {
  if (!is.data.frame(x) || nrow(x) == 0L) {
    stop("`", name, "` must be a non-empty data frame.", call. = FALSE)
  }
  absent <- setdiff(required, names(x))
  if (length(absent)) {
    stop("`", name, "` must contain ", paste(absent, collapse = ", "),
         ".", call. = FALSE)
  }
  for (key in required) {
    if (sum(names(x) == key, na.rm = TRUE) != 1L) {
      stop("`", name, "` has an ambiguous `", key, "` column.", call. = FALSE)
    }
    value <- x[[key]]
    if (!is.atomic(value) || !is.null(dim(value)) || length(value) != nrow(x)) {
      stop("`", name, "$", key, "` must be a vector with one value per row.",
           call. = FALSE)
    }
  }
  invisible(TRUE)
}

phase18_ms_fit_numeric <- function(x, name, scalar = FALSE, finite = TRUE,
                                  whole = FALSE, minimum = -Inf,
                                  allow_na = FALSE) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L)) {
    stop("`", name, "` must be ", if (scalar) "one numeric value" else
           "a non-empty numeric vector", ".", call. = FALSE)
  }
  keep <- if (allow_na) !(is.na(x) & !is.nan(x)) else rep(TRUE, length(x))
  values <- x[keep]
  if (finite && any(!is.finite(values))) {
    stop("`", name, "` must contain finite values.", call. = FALSE)
  }
  if (any(values < minimum, na.rm = TRUE) ||
      (whole && any(!is.finite(values) | values != trunc(values) |
                    values > .Machine$integer.max))) {
    stop("`", name, "` must contain ", if (whole) "whole numbers " else "values ",
         "at least ", minimum, if (whole) " within the integer range" else "",
         ".", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_fit_text <- function(x, name, scalar = TRUE, allow_na = FALSE,
                               allow_empty = FALSE) {
  if (!is.character(x) || !is.null(dim(x)) ||
      (scalar && length(x) != 1L) || (!allow_na && anyNA(x)) ||
      (!allow_empty && any(!is.na(x) & !nzchar(trimws(x))))) {
    stop("`", name, "` must contain valid character ",
         if (scalar) "text of length one." else "values.", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_fit_flag <- function(x, name, scalar = FALSE) {
  if (!is.logical(x) || !is.null(dim(x)) || !length(x) || anyNA(x) ||
      (scalar && length(x) != 1L)) {
    stop("`", name, "` must contain non-missing logical values.", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_fit_metadata <- function(cell_id, replicate, elapsed, warnings) {
  phase18_ms_fit_text(cell_id, "cell_id", allow_na = TRUE)
  phase18_ms_fit_numeric(replicate, "replicate", scalar = TRUE, whole = TRUE,
                         minimum = 1, allow_na = TRUE)
  phase18_ms_fit_numeric(elapsed, "elapsed", scalar = TRUE, minimum = 0,
                         allow_na = TRUE)
  phase18_ms_fit_text(warnings, "warnings", scalar = FALSE, allow_empty = TRUE)
  invisible(TRUE)
}

phase18_ms_fit_check_labels <- function(scenario, candidate_set, selection_target,
                                        response_family = NULL) {
  inputs <- list(scenario = scenario, candidate_set = candidate_set,
                 selection_target = selection_target)
  if (!is.null(response_family)) inputs$response_family <- response_family
  spec <- phase18_ms_fit_spec()
  for (key in names(inputs)) {
    value <- inputs[[key]]
    phase18_ms_fit_text(value, key, scalar = FALSE)
    if (!length(value) || length(value) != length(scenario) ||
        any(!value %in% spec[[key]])) {
      stop("Invalid model-selection `", key, "`.", call. = FALSE)
    }
  }
  index <- match(scenario, spec$scenario)
  for (key in names(inputs)[-1L]) {
    if (any(inputs[[key]] != spec[[key]][index])) {
      stop("`", key, "` is inconsistent with `scenario`.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

phase18_fit_model_selection <- function(data, cell) {
  if (!is.data.frame(cell) || nrow(cell) != 1L) {
    stop("`cell` must be a one-row data frame.", call. = FALSE)
  }
  phase18_ms_fit_columns(cell, "candidate_set", "cell")
  candidate_set <- cell[["candidate_set"]][[1L]]
  phase18_ms_fit_text(candidate_set, "candidate_set")
  spec <- phase18_ms_fit_spec()
  if (!candidate_set %in% spec$candidate_set) {
    stop("Unknown model-selection candidate set.", call. = FALSE)
  }
  available <- intersect(c("scenario", "selection_target", "response_family"),
                         names(cell))
  possible <- spec$candidate_set == candidate_set
  for (key in available) {
    phase18_ms_fit_columns(cell, key, "cell")
    value <- cell[[key]][[1L]]
    phase18_ms_fit_text(value, key)
    possible <- possible & spec[[key]] == value
    if (!any(possible)) {
      stop("Invalid or inconsistent `cell$", key, "`.", call. = FALSE)
    }
  }
  response <- if (candidate_set == "nb2_zinb2") "count" else "y"
  phase18_ms_fit_columns(data, c("x", response), "data")
  phase18_ms_fit_numeric(data[["x"]], "data$x")
  if (response == "count") {
    phase18_ms_fit_numeric(data[[response]], "data$count", whole = TRUE,
                           minimum = 0)
  } else {
    phase18_ms_fit_numeric(data[[response]], "data$y")
  }
  if (candidate_set == "gaussian_student") {
    return(list(
      phase18_fit_model_selection_candidate(
        candidate = "Gaussian",
        quote(drmTMB(
          bf(y ~ x, sigma ~ 1),
          family = gaussian(),
          data = data
        ))
      ),
      phase18_fit_model_selection_candidate(
        candidate = "Student-t",
        quote(drmTMB(
          bf(y ~ x, sigma ~ 1, nu ~ 1),
          family = student(),
          data = data
        ))
      )
    ))
  }
  if (candidate_set == "nb2_zinb2") {
    return(list(
      phase18_fit_model_selection_candidate(
        candidate = "NB2",
        quote(drmTMB(
          bf(count ~ x, sigma ~ 1),
          family = nbinom2(),
          data = data
        ))
      ),
      phase18_fit_model_selection_candidate(
        candidate = "ZINB2",
        quote(drmTMB(
          bf(count ~ x, sigma ~ 1, zi ~ 1),
          family = nbinom2(),
          data = data
        ))
      )
    ))
  }
  list(
    phase18_fit_model_selection_candidate(
      candidate = "sigma ~ 1",
      quote(drmTMB(
        bf(y ~ x, sigma ~ 1),
        family = gaussian(),
        data = data
      ))
    ),
    phase18_fit_model_selection_candidate(
      candidate = "sigma ~ x",
      quote(drmTMB(
        bf(y ~ x, sigma ~ x),
        family = gaussian(),
        data = data
      ))
    )
  )
}

phase18_fit_model_selection_candidate <- function(candidate, expr) {
  phase18_ms_fit_text(candidate, "candidate")
  if (!candidate %in% phase18_ms_fit_spec()$selection_target) {
    stop("Unknown model-selection `candidate`.", call. = FALSE)
  }
  if (missing(expr) || !(is.call(expr) || is.name(expr) ||
                         (is.expression(expr) && length(expr) == 1L))) {
    stop("`expr` must be a quoted fit expression.", call. = FALSE)
  }
  caller <- parent.frame()
  warnings <- character()
  started <- proc.time()[["elapsed"]]
  value <- withCallingHandlers(
    tryCatch({
      model <- eval(expr, envir = caller)
      if (!is.list(model) || !length(model)) {
        stop("The candidate did not return a fit object.", call. = FALSE)
      }
      ll <- stats::logLik(model)
      metrics <- list(aic = stats::AIC(model), bic = stats::BIC(model),
                      logLik = ll, df = attr(ll, "df", exact = TRUE),
                      nobs = stats::nobs(model))
      for (key in names(metrics)) {
        metric <- metrics[[key]]
        if (!is.numeric(metric) || !is.null(dim(metric)) || length(metric) != 1L) {
          stop("Candidate `", key, "` must be one numeric value.", call. = FALSE)
        }
      }
      phase18_ms_fit_numeric(metrics$df, "df", scalar = TRUE, minimum = 0)
      phase18_ms_fit_numeric(metrics$nobs, "nobs", scalar = TRUE,
                             whole = TRUE, minimum = 1)
      for (key in c("aic", "bic", "logLik")) {
        if (!is.finite(metrics[[key]])) {
          stop("Candidate `", key, "` must be finite.", call. = FALSE)
        }
      }
      convergence <- if (is.list(model$opt)) model$opt$convergence else NULL
      hessian <- if (is.list(model$sdr)) model$sdr$pdHess else NULL
      list(candidate = candidate, status = "ok", fit = model,
           aic = as.numeric(metrics$aic), bic = as.numeric(metrics$bic),
           logLik = as.numeric(ll), df = as.numeric(metrics$df),
           nobs = metrics$nobs,
           converged = is.numeric(convergence) && length(convergence) == 1L &&
             is.finite(convergence) && isTRUE(convergence == 0),
           pdHess = isTRUE(hessian))
    }, error = function(e) e),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  elapsed <- proc.time()[["elapsed"]] - started
  if (inherits(value, "error")) {
    return(list(
      candidate = candidate, status = "error", fit = NULL,
      aic = NA_real_, bic = NA_real_, logLik = NA_real_, df = NA_real_,
      nobs = NA_integer_, converged = FALSE, pdHess = FALSE,
      elapsed = elapsed, warnings = unique(warnings), error = conditionMessage(value)
    ))
  }
  value$elapsed <- elapsed
  value$warnings <- unique(warnings)
  value$error <- NA_character_
  value
}

phase18_summarise_model_selection_fit <- function(
    fit,
    truth,
    cell_id = NA_character_,
    replicate = NA_integer_,
    elapsed = NA_real_,
    warnings = character()) {
  if (is.data.frame(truth)) truth <- attr(truth, "truth", exact = TRUE)
  required <- c("surface", "scenario", "candidate_set", "selection_target",
                "response_family")
  if (!is.list(truth) || is.data.frame(truth) ||
      !all(required %in% names(truth)) ||
      anyDuplicated(names(truth)[names(truth) %in% required]) ||
      !identical(truth[["surface"]], "model_selection")) {
    stop("`truth` must be a model-selection truth object.", call. = FALSE)
  }
  for (key in required[-1L]) phase18_ms_fit_text(truth[[key]], key)
  phase18_ms_fit_check_labels(truth$scenario, truth$candidate_set,
                              truth$selection_target, truth$response_family)
  phase18_ms_fit_metadata(cell_id, replicate, elapsed, warnings)
  if (!is.list(fit) || is.data.frame(fit) || !length(fit) || !is.null(dim(fit))) {
    stop("`fit` must be a non-empty list of candidate records.", call. = FALSE)
  }
  rows <- lapply(fit, phase18_model_selection_candidate_row)
  out <- do.call(rbind, rows)
  spec <- phase18_ms_fit_spec()
  allowed <- spec$selection_target[spec$candidate_set == truth$candidate_set]
  if (any(!out$candidate %in% allowed) || anyDuplicated(out$candidate)) {
    stop("`fit` must contain distinct candidates from the truth candidate set.",
         call. = FALSE)
  }
  out$surface <- "model_selection"
  out$artifact_grain <- "replicate"
  out$cell_id <- cell_id
  out$replicate <- replicate
  out$scenario <- truth$scenario
  out$candidate_set <- truth$candidate_set
  out$selection_target <- truth$selection_target
  out$response_family <- truth$response_family
  out$outer_elapsed <- elapsed
  out$outer_warning_count <- length(warnings)
  out$outer_warnings <- paste(warnings, collapse = " | ")
  out <- phase18_model_selection_add_choices(out)
  out[c(
    "surface", "artifact_grain", "cell_id", "replicate", "scenario",
    "candidate_set", "selection_target", "response_family", "candidate",
    "status", "aic", "bic", "delta_aic", "delta_bic", "selected_aic",
    "selected_bic", "truth_selected_aic", "truth_selected_bic", "logLik",
    "df", "nobs", "converged", "pdHess", "elapsed", "warning_count",
    "warnings", "error", "outer_elapsed", "outer_warning_count", "outer_warnings"
  )]
}

phase18_model_selection_candidate_row <- function(record) {
  required <- c("candidate", "status", "aic", "bic", "logLik", "df", "nobs",
                "converged", "pdHess", "elapsed", "warnings", "error")
  if (!is.list(record) || is.data.frame(record) || !is.null(dim(record)) ||
      !all(required %in% names(record)) ||
      anyDuplicated(names(record)[names(record) %in% required])) {
    stop("`record` must contain unambiguous candidate fields: ",
         paste(required, collapse = ", "), ".", call. = FALSE)
  }
  phase18_ms_fit_text(record$candidate, "candidate")
  if (!record$candidate %in% phase18_ms_fit_spec()$selection_target) {
    stop("Unknown model-selection `candidate`.", call. = FALSE)
  }
  phase18_ms_fit_text(record$status, "status")
  if (!record$status %in% c("ok", "error")) {
    stop("`status` must be `ok` or `error`.", call. = FALSE)
  }
  for (key in c("aic", "bic", "logLik")) {
    phase18_ms_fit_numeric(record[[key]], key, scalar = TRUE, finite = FALSE)
    if (!is.finite(record[[key]])) record[[key]] <- NA_real_
  }
  phase18_ms_fit_numeric(record$df, "df", scalar = TRUE, minimum = 0,
                         allow_na = TRUE)
  phase18_ms_fit_numeric(record$nobs, "nobs", scalar = TRUE, whole = TRUE,
                         minimum = 1, allow_na = TRUE)
  phase18_ms_fit_flag(record$converged, "converged", scalar = TRUE)
  phase18_ms_fit_flag(record$pdHess, "pdHess", scalar = TRUE)
  phase18_ms_fit_numeric(record$elapsed, "elapsed", scalar = TRUE, minimum = 0,
                         allow_na = TRUE)
  phase18_ms_fit_text(record$warnings, "warnings", scalar = FALSE,
                      allow_empty = TRUE)
  phase18_ms_fit_text(record$error, "error", allow_na = TRUE, allow_empty = TRUE)
  if (record$status == "error") {
    record$aic <- record$bic <- record$logLik <- NA_real_
    record$converged <- record$pdHess <- FALSE
  }
  data.frame(
    candidate = record$candidate,
    status = record$status,
    aic = record$aic,
    bic = record$bic,
    logLik = record$logLik,
    df = record$df,
    nobs = record$nobs,
    converged = record$converged,
    pdHess = record$pdHess,
    elapsed = record$elapsed,
    warning_count = length(record$warnings),
    warnings = paste(record$warnings, collapse = " | "),
    error = record$error,
    stringsAsFactors = FALSE
  )
}

phase18_model_selection_add_choices <- function(rows) {
  required <- c("candidate", "selection_target", "aic", "bic")
  phase18_ms_fit_columns(rows, required, "rows")
  spec <- phase18_ms_fit_spec()
  for (key in c("candidate", "selection_target")) {
    phase18_ms_fit_text(rows[[key]], key, scalar = FALSE)
    if (any(!rows[[key]] %in% spec$selection_target)) {
      stop("Unknown model-selection `", key, "`.", call. = FALSE)
    }
  }
  if (length(unique(rows$selection_target)) != 1L || anyDuplicated(rows$candidate)) {
    stop("`rows` must contain one selection target and distinct candidates.",
         call. = FALSE)
  }
  set <- spec$candidate_set[match(rows$selection_target[1L], spec$selection_target)]
  if (any(!rows$candidate %in% spec$selection_target[spec$candidate_set == set])) {
    stop("`candidate` and `selection_target` must belong to the same candidate set.",
         call. = FALSE)
  }
  phase18_ms_fit_numeric(rows$aic, "aic", finite = FALSE)
  phase18_ms_fit_numeric(rows$bic, "bic", finite = FALSE)
  if ("status" %in% names(rows)) {
    phase18_ms_fit_columns(rows, "status", "rows")
    phase18_ms_fit_text(rows$status, "status", scalar = FALSE)
    if (any(!rows$status %in% c("ok", "error"))) {
      stop("`status` must be `ok` or `error`.", call. = FALSE)
    }
    failed <- rows$status == "error"
    rows$aic[failed] <- NA_real_
    rows$bic[failed] <- NA_real_
  }
  rows$delta_aic <- phase18_model_selection_delta(rows$aic)
  rows$delta_bic <- phase18_model_selection_delta(rows$bic)
  rows$selected_aic <- phase18_model_selection_selected(rows$aic)
  rows$selected_bic <- phase18_model_selection_selected(rows$bic)
  rows$truth_selected_aic <- rows$selected_aic &
    rows$candidate == rows$selection_target
  rows$truth_selected_bic <- rows$selected_bic &
    rows$candidate == rows$selection_target
  rows
}

phase18_model_selection_delta <- function(value) {
  phase18_ms_fit_numeric(value, "value", finite = FALSE)
  out <- rep(NA_real_, length(value))
  ok <- is.finite(value)
  if (any(ok)) {
    difference <- as.numeric(value[ok]) - min(as.numeric(value[ok]))
    if (any(!is.finite(difference))) {
      stop("Criterion differences exceed the finite numeric range.", call. = FALSE)
    }
    out[ok] <- difference
  }
  out
}

phase18_model_selection_selected <- function(value) {
  phase18_ms_fit_numeric(value, "value", finite = FALSE)
  out <- rep(FALSE, length(value))
  ok <- is.finite(value)
  if (any(ok)) out[which(value == min(value[ok]) & ok)[1L]] <- TRUE
  out
}

phase18_summarise_model_selection_choices <- function(replicates) {
  required <- c(
    "scenario", "candidate_set", "selection_target", "replicate", "candidate",
    "selected_aic", "selected_bic", "truth_selected_aic", "truth_selected_bic",
    "delta_aic", "delta_bic", "converged", "pdHess", "warning_count"
  )
  phase18_ms_fit_columns(replicates, required, "replicates")
  phase18_ms_fit_check_labels(replicates$scenario, replicates$candidate_set,
                              replicates$selection_target)
  phase18_ms_fit_text(replicates$candidate, "candidate", scalar = FALSE)
  spec <- phase18_ms_fit_spec()
  index <- match(replicates$candidate, spec$selection_target)
  if (anyNA(index) || any(spec$candidate_set[index] != replicates$candidate_set)) {
    stop("Invalid `candidate` for the supplied candidate set.", call. = FALSE)
  }
  phase18_ms_fit_numeric(replicates$replicate, "replicate", whole = TRUE,
                         minimum = 1)
  phase18_ms_fit_numeric(replicates$warning_count, "warning_count", whole = TRUE,
                         minimum = 0)
  flags <- c("selected_aic", "selected_bic", "truth_selected_aic",
             "truth_selected_bic", "converged", "pdHess")
  for (key in flags) phase18_ms_fit_flag(replicates[[key]], key)
  for (key in c("delta_aic", "delta_bic")) {
    phase18_ms_fit_numeric(replicates[[key]], key, minimum = 0, allow_na = TRUE)
  }
  is_truth <- replicates$candidate == replicates$selection_target
  keys <- replicates[c("scenario", "candidate_set", "selection_target",
                       "replicate", "candidate")]
  if (anyDuplicated(keys)) {
    stop("`replicates` contains duplicate candidate rows within a replicate.",
         call. = FALSE)
  }
  by_rep <- interaction(replicates$scenario, replicates$replicate,
                        drop = TRUE, lex.order = TRUE)
  if (any(rowsum(as.integer(is_truth), by_rep, reorder = FALSE) != 1L)) {
    stop("Each replicate must contain exactly one selection-target candidate.",
         call. = FALSE)
  }
  for (criterion in c("aic", "bic")) {
    selected <- replicates[[paste0("selected_", criterion)]]
    truth_selected <- replicates[[paste0("truth_selected_", criterion)]]
    delta <- replicates[[paste0("delta_", criterion)]]
    if (any(truth_selected != (selected & is_truth))) {
      stop("Inconsistent `truth_selected_", criterion, "` flags.", call. = FALSE)
    }
    if (any(selected & (is.na(delta) | delta != 0))) {
      stop("Selected candidates must have a zero `delta_", criterion, "`.",
           call. = FALSE)
    }
    winners <- rowsum(as.integer(selected), by_rep, reorder = FALSE)
    available <- rowsum(as.integer(is.finite(delta)), by_rep, reorder = FALSE)
    if (any(winners != as.integer(available > 0))) {
      stop("Each replicate must select exactly one available ", criterion,
           " candidate, or none when all candidates failed.", call. = FALSE)
    }
  }
  truth_rows <- replicates[is_truth, , drop = FALSE]
  groups <- split(
    truth_rows,
    interaction(truth_rows$scenario, truth_rows$candidate_set,
                truth_rows$selection_target, drop = TRUE, lex.order = TRUE)
  )
  mean_available <- function(x) {
    if (all(is.na(x))) NA_real_ else mean(x, na.rm = TRUE)
  }
  rows <- lapply(groups, function(group) {
    all_group <- replicates[
      replicates$scenario == group$scenario[[1L]] &
        replicates$candidate_set == group$candidate_set[[1L]], , drop = FALSE
    ]
    aic_rate <- mean(group$truth_selected_aic)
    bic_rate <- mean(group$truth_selected_bic)
    n_replicate <- length(unique(group$replicate))
    data.frame(
      surface = "model_selection",
      artifact_grain = "selection_summary",
      scenario = group$scenario[[1L]],
      candidate_set = group$candidate_set[[1L]],
      selection_target = group$selection_target[[1L]],
      n_replicate = n_replicate,
      aic_truth_selection_rate = aic_rate,
      aic_truth_selection_mcse =
        phase18_model_selection_binomial_mcse(aic_rate, n_replicate),
      bic_truth_selection_rate = bic_rate,
      bic_truth_selection_mcse =
        phase18_model_selection_binomial_mcse(bic_rate, n_replicate),
      mean_delta_aic_truth = mean_available(group$delta_aic),
      mean_delta_bic_truth = mean_available(group$delta_bic),
      candidate_convergence_rate = mean(all_group$converged),
      candidate_pdHess_rate = mean(all_group$pdHess),
      candidate_warning_rate = mean(all_group$warning_count > 0),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out
}

phase18_model_selection_binomial_mcse <- function(p, n) {
  phase18_ms_fit_numeric(p, "p", scalar = TRUE, minimum = 0)
  if (p > 1) stop("`p` must be in [0, 1].", call. = FALSE)
  phase18_ms_fit_numeric(n, "n", scalar = TRUE, whole = TRUE, minimum = 1)
  sqrt(p * (1 - p) / n)
}
