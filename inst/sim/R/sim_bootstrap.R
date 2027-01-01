phase18_parametric_bootstrap <- function(
  fit,
  statistic_fun,
  refit_fun,
  nsim = 100L,
  seed = NULL,
  cores = 1L,
  backend = "none"
) {
  if (!inherits(fit, "drmTMB")) {
    stop("`fit` must be a drmTMB object.", call. = FALSE)
  }
  phase18_assert_bootstrap_function(statistic_fun, "statistic_fun")
  phase18_assert_bootstrap_function(refit_fun, "refit_fun")
  phase18_assert_bootstrap_count(nsim, "nsim")
  if (!is.null(seed)) {
    phase18_assert_bootstrap_count(seed, "seed")
  }
  plan <- phase18_bootstrap_parallel_plan(
    nsim = as.integer(nsim),
    cores = cores,
    backend = backend
  )

  if (!is.null(seed)) {
    had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    if (had_seed) {
      old_seed <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    }
    on.exit({
      if (had_seed) {
        assign(".Random.seed", old_seed, envir = .GlobalEnv)
      } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
        rm(list = ".Random.seed", envir = .GlobalEnv)
      }
    }, add = TRUE)
    set.seed(as.integer(seed))
  }
  # A seed passed to simulate() would restore the pre-simulation RNG state,
  # so the first stochastic refit could replay the response draws.
  simulations <- stats::simulate(fit, nsim = nsim, seed = NULL)
  # Give each forked refit a reproducible seed independent of scheduling.
  # Serial callbacks continue the stream used to generate the responses.
  worker_seeds <- if (!is.null(seed) && identical(plan$backend, "multicore")) {
    sample.int(.Machine$integer.max, nsim, replace = FALSE)
  }
  worker <- function(i) {
    if (!is.null(worker_seeds)) set.seed(worker_seeds[[i]])
    phase18_parametric_bootstrap_one(
      fit = fit,
      simulations = simulations,
      index = i,
      statistic_fun = statistic_fun,
      refit_fun = refit_fun
    )
  }
  rows <- phase18_bootstrap_lapply(seq_len(nsim), worker, plan)
  out <- do.call(rbind, rows)
  row.names(out) <- NULL
  out$bootstrap_backend <- plan$backend
  out$bootstrap_requested_cores <- plan$requested_cores
  out$bootstrap_cores <- plan$cores
  out
}

phase18_parametric_bootstrap_one <- function(
  fit,
  simulations,
  index,
  statistic_fun,
  refit_fun
) {
  tryCatch(
    {
      boot_fit <- refit_fun(
        fit = fit,
        simulations = simulations,
        index = index
      )
      statistic <- statistic_fun(boot_fit)
      phase18_bootstrap_statistic_rows(
        statistic = statistic,
        index = index,
        status = "ok",
        error = NA_character_
      )
    },
    error = function(e) {
      data.frame(
        artifact_grain = "bootstrap",
        bootstrap = index,
        parameter = NA_character_,
        estimate = NA_real_,
        status = "error",
        error = conditionMessage(e),
        stringsAsFactors = FALSE
      )
    }
  )
}

phase18_bootstrap_statistic_rows <- function(
  statistic,
  index,
  status,
  error
) {
  if (!is.numeric(statistic) || !is.null(dim(statistic)) ||
      length(statistic) == 0L) {
    stop(
      "`statistic_fun()` must return a non-empty numeric vector.",
      call. = FALSE
    )
  }
  statistic_names <- names(statistic)
  if (is.null(statistic_names) ||
      (!anyNA(statistic_names) && all(!nzchar(statistic_names)))) {
    names(statistic) <- paste0("statistic_", seq_along(statistic))
  } else if (anyNA(statistic_names) || any(!nzchar(statistic_names)) ||
             anyDuplicated(statistic_names) > 0L) {
    stop("`statistic_fun()` must return unique, non-empty parameter names or an unnamed vector.",
         call. = FALSE)
  }
  phase18_assert_bootstrap_count(index, "index")
  if (!is.character(status) || !is.null(dim(status)) || length(status) != 1L ||
      is.na(status) || !nzchar(status) ||
      !(is.character(error) || (is.logical(error) && all(is.na(error)))) ||
      !is.null(dim(error)) || length(error) != 1L) {
    stop("`status` and `error` must be scalar bootstrap metadata.", call. = FALSE)
  }
  data.frame(
    artifact_grain = "bootstrap",
    bootstrap = index,
    parameter = names(statistic),
    estimate = unname(statistic),
    status = status,
    error = error,
    stringsAsFactors = FALSE
  )
}

phase18_bootstrap_percentile_intervals <- function(
  draws,
  conf.level = 0.95,
  parameter = "parameter",
  estimate = "estimate",
  status = "status"
) {
  if (!is.data.frame(draws) || nrow(draws) == 0L) {
    stop("`draws` must be a non-empty data frame.", call. = FALSE)
  }
  valid_column <- function(z) {
    is.character(z) && is.null(dim(z)) && length(z) == 1L &&
      !is.na(z) && nzchar(z)
  }
  use_status <- !is.null(status)
  if (!valid_column(parameter) || !valid_column(estimate) ||
      (use_status && !valid_column(status))) {
    stop("`parameter`, `estimate` and non-NULL `status` must be non-empty column names.",
         call. = FALSE)
  }
  required <- c(parameter, estimate, if (use_status) status else character())
  if (anyDuplicated(required) > 0L || anyNA(names(draws)) ||
      anyDuplicated(names(draws)) > 0L) {
    stop("`draws` must have distinct, unambiguous column names.", call. = FALSE)
  }
  missing <- setdiff(required, names(draws))
  if (length(missing) > 0L) {
    stop(
      "`draws` must contain ",
      paste(missing, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  if (
    !is.numeric(conf.level) ||
      !is.null(dim(conf.level)) ||
      length(conf.level) != 1L ||
      !is.finite(conf.level) ||
      conf.level <= 0 ||
      conf.level >= 1
  ) {
    stop("`conf.level` must be one number between 0 and 1.", call. = FALSE)
  }
  for (column in required) {
    z <- draws[[column]]
    if (!is.atomic(z) || !is.null(dim(z))) {
      stop("`", column, "` must be an atomic vector.", call. = FALSE)
    }
  }
  values <- draws[[estimate]]
  if (!(is.numeric(values) || (is.logical(values) && all(is.na(values))))) {
    stop("The bootstrap estimate column must be numeric.", call. = FALSE)
  }

  ok <- if (use_status) {
    as.character(draws[[status]]) %in% "ok"
  } else {
    rep(TRUE, nrow(draws))
  }
  raw_labels <- draws[[parameter]]
  labels <- as.character(raw_labels)
  keep <- ok & !is.na(raw_labels) & !is.na(labels) & nzchar(labels)
  draws <- draws[keep, , drop = FALSE]
  if (nrow(draws) == 0L) {
    return(phase18_empty_bootstrap_intervals(parameter))
  }
  # Do not create empty groups for unused or entirely filtered factor levels.
  if (is.factor(raw_labels)) {
    draws[[parameter]] <- droplevels(draws[[parameter]])
  }
  split_key <- as.character(draws[[parameter]])
  pieces <- split(draws, split_key)
  alpha <- 1 - conf.level
  rows <- lapply(pieces, function(x) {
    values <- as.numeric(x[[estimate]])
    values <- values[is.finite(values)]
    interval_ok <- length(values) >= 2L
    qs <- if (interval_ok) {
      stats::quantile(
        values,
        probs = c(alpha / 2, 1 - alpha / 2),
        names = FALSE,
        type = 8
      )
    } else {
      c(NA_real_, NA_real_)
    }
    data.frame(
      parameter = x[[parameter]][[1L]],
      conf.low = qs[[1L]],
      conf.high = qs[[2L]],
      conf.level = conf.level,
      n_bootstrap = length(values),
      interval_method = "parametric_bootstrap",
      interval_scale = "statistic",
      interval_status = if (interval_ok) "ok" else "failed",
      interval_message = if (interval_ok) {
        ""
      } else {
        "fewer than two finite bootstrap estimates"
      },
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, unname(rows))
  row.names(out) <- NULL
  out
}

phase18_bootstrap_interval_columns <- function(
  summary,
  fit,
  statistic_fun,
  refit_fun,
  nsim = 0L,
  conf.level = 0.70,
  seed = NULL,
  interval_scale = "formula_coefficient",
  cores = 1L,
  backend = "none"
) {
  phase18_assert_summary_columns(summary, c("parameter"))
  if (!is.data.frame(summary) || nrow(summary) == 0L ||
      anyNA(names(summary)) || anyDuplicated(names(summary)) > 0L ||
      !is.atomic(summary$parameter) || !is.null(dim(summary$parameter))) {
    stop("`summary` must be a non-empty data frame with unique columns and a parameter vector.",
         call. = FALSE)
  }
  phase18_assert_bootstrap_count(nsim, "nsim", allow_zero = TRUE)
  if (!is.null(seed)) {
    phase18_assert_bootstrap_count(seed, "seed")
  }
  phase18_assert_bootstrap_count(cores, "cores")
  if (
    !is.numeric(conf.level) ||
      !is.null(dim(conf.level)) ||
      length(conf.level) != 1L ||
      !is.finite(conf.level) ||
      conf.level <= 0 ||
      conf.level >= 1
  ) {
    stop("`conf.level` must be one number between 0 and 1.", call. = FALSE)
  }
  if (
    !is.character(interval_scale) ||
      !is.null(dim(interval_scale)) ||
      length(interval_scale) != 1L ||
      is.na(interval_scale) ||
      !nzchar(interval_scale)
  ) {
    stop("`interval_scale` must be one non-empty string.", call. = FALSE)
  }

  out <- phase18_initialise_interval_columns(
    summary,
    prefix = "bootstrap",
    conf.level = conf.level,
    method = "parametric_bootstrap",
    interval_scale = interval_scale,
    default_status = "not_requested"
  )
  out$bootstrap.n <- 0L
  out$bootstrap.backend <- NA_character_
  out$bootstrap.requested_cores <- NA_integer_
  out$bootstrap.cores <- NA_integer_
  if (identical(as.integer(nsim), 0L)) {
    return(out)
  }
  out$bootstrap.status <- "failed"
  out$bootstrap.message <- "no finite bootstrap estimates"

  draws <- phase18_parametric_bootstrap(
    fit = fit,
    statistic_fun = statistic_fun,
    refit_fun = refit_fun,
    nsim = as.integer(nsim),
    seed = seed,
    cores = cores,
    backend = backend
  )
  out$bootstrap.backend <- unique(draws$bootstrap_backend)[[1L]]
  out$bootstrap.requested_cores <- unique(draws$bootstrap_requested_cores)[[1L]]
  out$bootstrap.cores <- unique(draws$bootstrap_cores)[[1L]]
  intervals <- phase18_bootstrap_percentile_intervals(
    draws,
    conf.level = conf.level
  )
  matched <- match(out$parameter, intervals$parameter)
  ok <- !is.na(matched)
  out$bootstrap.conf.low[ok] <- intervals$conf.low[matched[ok]]
  out$bootstrap.conf.high[ok] <- intervals$conf.high[matched[ok]]
  out$bootstrap.status[ok] <- intervals$interval_status[matched[ok]]
  out$bootstrap.message[ok] <- intervals$interval_message[matched[ok]]
  out$bootstrap.n[ok] <- intervals$n_bootstrap[matched[ok]]
  out
}

phase18_bootstrap_parallel_plan <- function(
  nsim,
  cores = 1L,
  backend = "none"
) {
  phase18_assert_bootstrap_count(nsim, "nsim")
  phase18_assert_bootstrap_count(cores, "cores")
  if (
    !is.character(backend) ||
      !is.null(dim(backend)) ||
      length(backend) != 1L ||
      is.na(backend) ||
      !nzchar(backend)
  ) {
    stop("`backend` must be one non-empty character string.", call. = FALSE)
  }
  backend <- unname(backend)
  if (!backend %in% c("none", "multicore")) {
    stop(
      "`backend` must be either \"none\" or \"multicore\".",
      call. = FALSE
    )
  }
  if (identical(backend, "multicore") && .Platform$OS.type == "windows") {
    stop(
      "`backend = \"multicore\"` is not available on Windows.",
      call. = FALSE
    )
  }

  requested_cores <- as.integer(cores)
  actual_cores <- if (identical(backend, "none")) {
    1L
  } else {
    min(10L, as.integer(nsim), requested_cores)
  }
  list(
    backend = backend,
    requested_cores = requested_cores,
    cores = actual_cores
  )
}

phase18_bootstrap_lapply <- function(indices, worker, plan) {
  if (identical(plan$backend, "none") || identical(plan$cores, 1L)) {
    return(lapply(indices, worker))
  }
  parallel::mclapply(indices, worker, mc.cores = plan$cores)
}

phase18_empty_bootstrap_intervals <- function(parameter) {
  data.frame(
    parameter = character(),
    conf.low = numeric(),
    conf.high = numeric(),
    conf.level = numeric(),
    n_bootstrap = integer(),
    interval_method = character(),
    interval_scale = character(),
    interval_status = character(),
    interval_message = character(),
    stringsAsFactors = FALSE
  )
}

phase18_assert_bootstrap_count <- function(x, name, allow_zero = FALSE) {
  minimum <- if (allow_zero) 0 else 1
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 1L ||
      !is.finite(x) || x < minimum || x > .Machine$integer.max ||
      x != floor(x)) {
    description <- if (allow_zero) "a non-negative" else "a positive"
    stop("`", name, "` must be ", description, " whole number.", call. = FALSE)
  }
  invisible(x)
}

phase18_assert_bootstrap_function <- function(x, name) {
  if (!is.function(x)) {
    stop("`", name, "` must be a function.", call. = FALSE)
  }
  invisible(x)
}
