# DG3 quantified power-arm harness (Curie, 2026-07-12; verification-spec.md
# Sec "DG3 -- behavioural recovery + honest power arm").
#
# Generic, family-agnostic machinery: given a family spec, run an Arm-A
# correctly-specified DGP+fit and one or more Arm-B mis-specifications over
# a seed grid. Stream one row per fit immediately, plus a companion log.
# A stopped run must leave its completed observations behind.
#
# The adequacy statistic combines the KS and PIT-histogram chi-square
# p-values using Fisher's formula. Both checks use the same quantile
# residual draw; the chi-square(4) reference is the existing diagnostic
# convention, not a claim that the two checks are independent in practice.
#
# Family specs live in families.R, sourced after this file. The simulation
# driver (run-toy-pass.R) enforces the NOT_CRAN=true gate. Sourcing this
# file alone never launches a simulation.

# ---- shared validation -----------------------------------------------------

.dg3_string <- function(x, label) {
  if (!is.character(x) || length(x) != 1L || !is.null(dim(x)) ||
      is.na(x) || !nzchar(trimws(x))) {
    stop(label, " must be a non-empty scalar string.", call. = FALSE)
  }
  invisible(x)
}

.dg3_integer <- function(x, label, lower = -.Machine$integer.max) {
  if (!is.numeric(x) || length(x) != 1L || !is.null(dim(x)) ||
      !is.finite(x) || x != trunc(x) || x < lower ||
      x > .Machine$integer.max) {
    stop(label, " must be a finite integer-valued scalar between ",
         lower, " and ", .Machine$integer.max, ".", call. = FALSE)
  }
  invisible(x)
}

.dg3_alpha <- function(alpha) {
  if (!is.numeric(alpha) || length(alpha) != 1L || !is.null(dim(alpha)) ||
      !is.finite(alpha) || alpha <= 0 || alpha >= 1) {
    stop("alpha must be a finite numeric scalar in (0, 1).", call. = FALSE)
  }
  invisible(alpha)
}

.dg3_response <- function(response, label = "response") {
  if (!is.null(response)) .dg3_integer(response, label, 1L)
  invisible(response)
}

.dg3_seeds <- function(seeds) {
  if (!is.numeric(seeds) || !is.null(dim(seeds)) || !length(seeds) ||
      any(!is.finite(seeds)) || any(seeds != trunc(seeds)) ||
      any(abs(seeds) > .Machine$integer.max)) {
    stop("seeds must be a non-empty vector of finite integer-valued seeds in the R integer range.",
         call. = FALSE)
  }
  invisible(seeds)
}

.dg3_check_spec <- function(spec) {
  if (!is.list(spec) || is.data.frame(spec) || !is.null(dim(spec))) {
    stop("spec must be a list.", call. = FALSE)
  }
  .dg3_string(spec[["name"]], "spec$name")
  if (grepl("[/\\\\\t\r\n]", spec[["name"]]) ||
      spec[["name"]] %in% c(".", "..")) {
    stop("spec$name must be a safe file stem without path separators or control characters.",
         call. = FALSE)
  }
  .dg3_integer(spec[["n"]], "spec$n", 1L)
  arm <- spec[["arm_a"]]
  if (!is.list(arm) || is.data.frame(arm) || !is.null(dim(arm))) {
    stop("spec$arm_a must be a list.", call. = FALSE)
  }
  if (!is.function(arm[["dgp"]])) {
    stop("spec$arm_a$dgp must be a function.", call. = FALSE)
  }
  if (!is.function(arm[["fit"]])) {
    stop("spec$arm_a$fit must be a function.", call. = FALSE)
  }
  .dg3_response(arm[["response"]], "spec$arm_a$response")
  mis <- spec[["mis_specs"]]
  if (!is.list(mis) || is.data.frame(mis) || !is.null(dim(mis)) || !length(mis)) {
    stop("spec$mis_specs must be a non-empty list.", call. = FALSE)
  }
  for (i in seq_along(mis)) {
    ms <- mis[[i]]
    label <- sprintf("spec$mis_specs[[%d]]", i)
    if (!is.list(ms) || is.data.frame(ms) || !is.null(dim(ms))) {
      stop(label, " must be a list.", call. = FALSE)
    }
    .dg3_string(ms[["name"]], paste0(label, "$name"))
    if (grepl("[\t\r\n]", ms[["name"]])) {
      stop(label, "$name must not contain tabs or line breaks.", call. = FALSE)
    }
    if (!is.function(ms[["dgp"]])) {
      stop(label, "$dgp must be a function.", call. = FALSE)
    }
    if (!is.function(ms[["fit_wrong"]])) {
      stop(label, "$fit_wrong must be a function.", call. = FALSE)
    }
    if (!is.null(ms[["fit_true"]]) && !is.function(ms[["fit_true"]])) {
      stop(label, "$fit_true must be NULL or a function.", call. = FALSE)
    }
    .dg3_response(ms[["response"]], paste0(label, "$response"))
  }
  invisible(TRUE)
}

# ---- adequacy statistic ----------------------------------------------------

.dg3_empty_stat <- function(n = NA_real_) {
  list(
    n = n, ks_stat = NA_real_, ks_p = NA_real_,
    chisq_stat = NA_real_, chisq_p = NA_real_, combined_p = NA_real_
  )
}

#' Fisher-combined KS + PIT-chi-square adequacy statistic for one residual
#' vector. Non-finite entries (masked missing responses) are dropped first.
dg3_adequacy_stat <- function(r, nbin = 10L) {
  .dg3_integer(nbin, "nbin", 2L)
  if (!is.null(r) && !is.numeric(r)) {
    stop("r must be numeric or NULL.", call. = FALSE)
  }
  if (is.null(r)) return(.dg3_empty_stat(0L))
  r <- r[is.finite(r)]
  n <- length(r)
  if (n < 20L) return(.dg3_empty_stat(n))

  # Ties are expected for degenerate residuals. The one-sample test still
  # supplies a useful finite distance and asymptotic p-value in this case.
  ks <- suppressWarnings(stats::ks.test(r, "pnorm"))
  u <- stats::pnorm(r)
  if (nbin <= 1000000L) {
    breaks <- seq(0, 1, length.out = as.double(nbin) + 1)
    bin <- findInterval(u, breaks, rightmost.closed = TRUE, all.inside = TRUE)
    counts <- tabulate(bin, nbins = nbin)
    chisq <- suppressWarnings(stats::chisq.test(counts, p = rep(1 / nbin, nbin)))
    chisq_stat <- unname(chisq$statistic)
    chisq_p <- chisq$p.value
  } else {
    # Avoid allocating a huge dense histogram for sparse, user-supplied
    # bin counts. Empty cells contribute their expected count to Pearson X2.
    bin <- pmin(floor(u * as.double(nbin)), as.double(nbin) - 1)
    counts <- as.double(rle(sort(bin))$lengths)
    expected <- n / as.double(nbin)
    chisq_stat <- sum((counts - expected)^2 / expected) +
      (as.double(nbin) - length(counts)) * expected
    chisq_p <- stats::pchisq(chisq_stat, df = as.double(nbin) - 1,
                             lower.tail = FALSE)
  }
  ks_p <- ks$p.value
  if (!is.finite(ks_p) || !is.finite(chisq_p)) {
    combined_p <- NA_real_
  } else if (ks_p <= 0 || chisq_p <= 0) {
    combined_p <- 0
  } else {
    combined_stat <- -2 * (log(ks_p) + log(chisq_p))
    combined_p <- stats::pchisq(combined_stat, df = 4, lower.tail = FALSE)
  }
  list(
    n = n,
    ks_stat = unname(ks$statistic), ks_p = ks_p,
    chisq_stat = chisq_stat, chisq_p = chisq_p,
    combined_p = combined_p
  )
}

# ---- one fit + diagnose ----------------------------------------------------

.dg3_clean_text <- function(x) {
  gsub("[\t\r\n]", " ", x)
}

.dg3_failure <- function(message, elapsed = 0) {
  if (!is.character(message) || length(message) != 1L || is.na(message) ||
      !nzchar(trimws(message))) message <- "Unknown diagnostic failure."
  c(list(ok = FALSE, elapsed = elapsed, error = .dg3_clean_text(message)),
    .dg3_empty_stat())
}

# Invalid caller arguments fail immediately. Model and residual failures
# instead become ordinary failed observations in the streamed experiment.
dg3_fit_and_diagnose <- function(dat, fit_fn, response = NULL, resid_seed = NULL) {
  if (!is.function(fit_fn)) {
    stop("fit_fn must be a function.", call. = FALSE)
  }
  .dg3_response(response)
  if (!is.null(resid_seed)) .dg3_integer(resid_seed, "resid_seed")
  t0 <- Sys.time()
  fit <- tryCatch(fit_fn(dat), error = function(e) e, warning = function(w) w)
  el <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  if (inherits(fit, "condition")) {
    return(.dg3_failure(conditionMessage(fit), el))
  }
  r <- tryCatch(
    residuals(fit, type = "quantile", seed = resid_seed, response = response),
    error = function(e) e
  )
  if (inherits(r, "condition")) {
    return(.dg3_failure(paste("residuals:", conditionMessage(r)), el))
  }
  if (!is.numeric(r) || !length(r)) {
    return(.dg3_failure("residuals: expected non-empty numeric residuals.", el))
  }
  if (!any(is.finite(r))) {
    return(.dg3_failure("residuals: no finite residuals.", el))
  }
  stat <- tryCatch(dg3_adequacy_stat(r), error = function(e) e)
  if (inherits(stat, "condition")) {
    return(.dg3_failure(paste("adequacy:", conditionMessage(stat)), el))
  }
  c(list(ok = TRUE, elapsed = el, error = NA_character_), stat)
}

# ---- streaming I/O ---------------------------------------------------------

dg3_tsv_cols <- c(
  "family", "arm", "role", "seed", "n", "ok", "n_resid",
  "ks_stat", "ks_p", "chisq_stat", "chisq_p", "combined_p", "reject",
  "elapsed_s", "error"
)

.dg3_directory <- function(path, label) {
  .dg3_string(path, label)
  if (!dir.exists(path)) {
    suppressWarnings(dir.create(path, recursive = TRUE, showWarnings = FALSE))
    if (!dir.exists(path)) {
      stop("Cannot create ", label, " directory: ", path, call. = FALSE)
    }
  }
  invisible(path)
}

.dg3_output_path <- function(path, label) {
  .dg3_string(path, label)
  if (dir.exists(path)) {
    stop(label, " must be a file path, not a directory: ", path, call. = FALSE)
  }
  .dg3_directory(dirname(path), paste0(label, " parent"))
  invisible(path)
}

.dg3_write <- function(text, path, label, append = TRUE) {
  tryCatch(
    suppressWarnings(cat(text, file = path, append = append, sep = "")),
    error = function(e) {
      stop("Cannot write ", label, " '", path, "': ", conditionMessage(e),
           call. = FALSE)
    }
  )
  invisible(NULL)
}

dg3_write_header <- function(tsv) {
  .dg3_output_path(tsv, "tsv")
  if (!file.exists(tsv) || isTRUE(file.size(tsv) == 0)) {
    .dg3_write(paste0(paste(dg3_tsv_cols, collapse = "\t"), "\n"),
               tsv, "tsv", append = FALSE)
  }
  invisible(NULL)
}

dg3_stream_row <- function(tsv, family, arm, role, seed, n, res, alpha = 0.05) {
  .dg3_string(tsv, "tsv")
  .dg3_alpha(alpha)
  .dg3_string(family, "family")
  .dg3_string(arm, "arm")
  .dg3_string(role, "role")
  .dg3_integer(seed, "seed")
  .dg3_integer(n, "n", 1L)
  fields <- c("ok", "n", "ks_stat", "ks_p", "chisq_stat", "chisq_p",
              "combined_p", "elapsed", "error")
  if (!is.list(res) || is.data.frame(res) || !is.null(dim(res)) ||
      !all(fields %in% names(res))) {
    stop("res must be a diagnostic result with all required fields.", call. = FALSE)
  }
  if (anyDuplicated(names(res)[names(res) %in% fields])) {
    stop("res required field names must be unique.", call. = FALSE)
  }
  if (!is.logical(res[["ok"]]) || length(res[["ok"]]) != 1L ||
      !is.null(dim(res[["ok"]])) || is.na(res[["ok"]])) {
    stop("res$ok must be TRUE or FALSE.", call. = FALSE)
  }
  for (field in fields[2:8]) {
    value <- res[[field]]
    if (length(value) != 1L || !is.null(dim(value)) ||
        !(is.numeric(value) || (is.logical(value) && is.na(value)))) {
      stop("res$", field, " must be a numeric scalar or NA.", call. = FALSE)
    }
    if (!is.finite(value)) res[[field]] <- NA_real_
  }
  if (length(res[["error"]]) != 1L || !is.null(dim(res[["error"]])) ||
      !(is.character(res[["error"]]) ||
        (is.logical(res[["error"]]) && is.na(res[["error"]])))) {
    stop("res$error must be a scalar string or NA.", call. = FALSE)
  }
  reject <- if (isTRUE(res$ok) && is.finite(res$combined_p)) {
    res$combined_p < alpha
  } else {
    NA
  }
  row <- c(
    family, arm, role, seed, n, res$ok, res$n,
    round(res$ks_stat, 4), signif(res$ks_p, 4),
    round(res$chisq_stat, 4), signif(res$chisq_p, 4), signif(res$combined_p, 4),
    reject, round(res$elapsed, 3),
    if (is.na(res$error)) "" else res$error
  )
  # Sanitize every text field, including user-supplied labels. Do not quote
  # fields: error messages can themselves contain unmatched quotation marks.
  row <- .dg3_clean_text(row)
  dg3_write_header(tsv)
  .dg3_write(paste0(paste(row, collapse = "\t"), "\n"), tsv, "tsv")
  flush(stdout())
  invisible(NULL)
}

dg3_heartbeat <- function(log_file, fmt, ...) {
  .dg3_string(log_file, "log_file")
  if (!is.character(fmt) || length(fmt) != 1L || !is.null(dim(fmt)) || is.na(fmt)) {
    stop("fmt must be a non-missing scalar string.", call. = FALSE)
  }
  msg <- sprintf(fmt, ...)
  .dg3_output_path(log_file, "log_file")
  .dg3_write(paste(msg, collapse = " "), log_file, "log_file")
  cat(msg)
  flush(stdout())
  invisible(NULL)
}

# ---- per-family runner -----------------------------------------------------

# Evaluate each DGP exactly once per seed and arm. A failed shared Arm-B DGP
# yields one failure for each requested fit, without calling either fit.
.dg3_generate <- function(dgp, seed, n) {
  tryCatch(
    list(ok = TRUE, dat = dgp(seed, n)),
    error = function(e) list(ok = FALSE, result = .dg3_failure(
      paste("dgp:", conditionMessage(e))
    ))
  )
}

.dg3_diagnose_generated <- function(generated, fit_fn, response, seed) {
  if (!generated$ok) return(generated$result)
  dg3_fit_and_diagnose(generated$dat, fit_fn, response = response,
                       resid_seed = seed)
}

#' Run one family's Arm A + Arm B mis-specs over a seed grid, streaming every
#' fit's result immediately.
#'
#' spec$name is the output file stem; spec$n is the design sample size.
#' spec$arm_a supplies dgp(seed, n), fit(dat) and an optional response.
#' Each spec$mis_specs entry supplies name, dgp, fit_wrong, optional fit_true
#' and optional response. A NULL fit_true requests a single-arm power number.
dg3_run_family <- function(spec, seeds, out_dir, alpha = 0.05) {
  .dg3_check_spec(spec)
  .dg3_seeds(seeds)
  .dg3_string(out_dir, "out_dir")
  .dg3_alpha(alpha)
  .dg3_directory(out_dir, "out_dir")
  tsv <- file.path(out_dir, paste0(spec$name, ".tsv"))
  log_file <- file.path(out_dir, paste0(spec$name, ".log"))
  # Check both destinations before creating or modifying either output file.
  .dg3_output_path(tsv, "tsv")
  .dg3_output_path(log_file, "log_file")
  dg3_write_header(tsv)
  dg3_heartbeat(log_file, "=== %s: start %s (n=%d, %d seeds) ===\n",
    spec$name, format(Sys.time()), spec$n, length(seeds))

  for (seed in seeds) {
    dat_a <- .dg3_generate(spec$arm_a$dgp, seed, spec$n)
    res_a <- .dg3_diagnose_generated(
      dat_a, spec$arm_a$fit, spec$arm_a[["response"]], seed
    )
    dg3_stream_row(tsv, spec$name, "A", "true", seed, spec$n, res_a, alpha)
    dg3_heartbeat(
      log_file, "[%s] armA seed=%d ok=%s combined_p=%s (%.2fs)\n",
      spec$name, seed, res_a$ok,
      if (is.finite(res_a$combined_p)) sprintf("%.3f", res_a$combined_p) else "NA",
      res_a$elapsed
    )

    for (ms in spec$mis_specs) {
      dat_m <- .dg3_generate(ms$dgp, seed, spec$n)
      if (!is.null(ms[["fit_true"]])) {
        res_true <- .dg3_diagnose_generated(
          dat_m, ms[["fit_true"]], ms[["response"]], seed
        )
        dg3_stream_row(tsv, spec$name, ms$name, "true", seed, spec$n, res_true, alpha)
      }
      res_wrong <- .dg3_diagnose_generated(
        dat_m, ms$fit_wrong, ms[["response"]], seed
      )
      dg3_stream_row(tsv, spec$name, ms$name, "wrong", seed, spec$n, res_wrong, alpha)
      dg3_heartbeat(
        log_file, "[%s] %s seed=%d wrong: ok=%s combined_p=%s (%.2fs)\n",
        spec$name, ms$name, seed, res_wrong$ok,
        if (is.finite(res_wrong$combined_p)) sprintf("%.3f", res_wrong$combined_p) else "NA",
        res_wrong$elapsed
      )
    }
  }
  dg3_heartbeat(log_file, "=== %s: done %s ===\n", spec$name, format(Sys.time()))
  invisible(tsv)
}

# ---- summary ---------------------------------------------------------------

.dg3_empty_summary <- function() {
  data.frame(
    family = character(), arm = character(), role = character(),
    n_seed = integer(), n_ok = integer(), n_fail = integer(),
    rejection_rate = double(), stringsAsFactors = FALSE
  )
}

.dg3_read_flag <- function(x, label) {
  value <- toupper(trimws(x))
  missing <- is.na(value) | value %in% c("", "NA")
  yes <- value %in% c("TRUE", "T", "1")
  no <- value %in% c("FALSE", "F", "0")
  if (any(!(missing | yes | no))) {
    stop("Invalid logical value in TSV column '", label, "'.", call. = FALSE)
  }
  out <- rep(NA, length(value))
  out[yes] <- TRUE
  out[no] <- FALSE
  out
}

#' Type-I rate (Arm A, role = "true") and power (each mis-spec, role =
#' "wrong"). Failures are counted separately. Groups with no available
#' rejection decisions have an NA_real_ rejection rate, never NaN.
dg3_summarize <- function(tsv) {
  .dg3_string(tsv, "tsv")
  if (!file.exists(tsv) || dir.exists(tsv)) {
    stop("tsv must be an existing file: ", tsv, call. = FALSE)
  }
  required <- c("family", "arm", "role", "ok", "reject")
  # Character input preserves labels such as '001', 'NA' and 'TRUE'. Disable
  # quote parsing because streamed errors are sanitized, not CSV-escaped.
  d <- tryCatch(
    suppressWarnings(utils::read.delim(
      tsv, stringsAsFactors = FALSE, colClasses = "character",
      quote = "", comment.char = "", na.strings = character(),
      check.names = FALSE, row.names = NULL, fill = FALSE
    )),
    error = function(e) {
      stop("Cannot read TSV '", tsv, "': ", conditionMessage(e), call. = FALSE)
    }
  )
  missing <- setdiff(required, names(d))
  if (length(missing)) {
    stop("TSV is missing required columns: ", paste(missing, collapse = ", "),
         call. = FALSE)
  }
  if (anyDuplicated(names(d))) {
    stop("TSV column names must be unique.", call. = FALSE)
  }
  if (!nrow(d)) return(.dg3_empty_summary())
  for (field in c("family", "arm", "role")) {
    if (anyNA(d[[field]]) || any(!nzchar(trimws(d[[field]])))) {
      stop("TSV column '", field, "' must contain non-empty labels.", call. = FALSE)
    }
  }
  d$reject <- .dg3_read_flag(d$reject, "reject")
  d$ok <- .dg3_read_flag(d$ok, "ok")

  # Sort and compare each key separately. No textual separator can collide
  # with an arm, role or family label, including labels containing spaces.
  d <- d[order(d$arm, d$role, d$family), , drop = FALSE]
  first <- c(TRUE, d$family[-1L] != d$family[-nrow(d)] |
                   d$arm[-1L] != d$arm[-nrow(d)] |
                   d$role[-1L] != d$role[-nrow(d)])
  groups <- split(seq_len(nrow(d)), cumsum(first))
  out <- do.call(rbind, lapply(groups, function(index) {
    g <- d[index, , drop = FALSE]
    # Only successful fits can supply a rejection decision. In particular,
    # an unknown status must not introduce NA into the selection mask.
    available <- (g$ok %in% TRUE) & !is.na(g$reject)
    data.frame(
      family = g$family[1L], arm = g$arm[1L], role = g$role[1L],
      n_seed = nrow(g), n_ok = sum(g$ok, na.rm = TRUE),
      n_fail = sum(!g$ok, na.rm = TRUE),
      rejection_rate = if (any(available)) mean(g$reject[available]) else NA_real_,
      stringsAsFactors = FALSE
    )
  }))
  row.names(out) <- NULL
  out
}
