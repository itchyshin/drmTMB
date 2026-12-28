phase18_dgp_skew_normal_fe_cell <- function(cell, seed, cell_id, replicate) {
  phase18_assert_one_row_data_frame(cell, "cell")
  required <- c(
    "n",
    "nu_intercept",
    "nu_slope",
    "sigma_slope",
    "rho_xw",
    "beta_mu_intercept",
    "beta_mu_x",
    "beta_sigma_intercept"
  )
  missing <- setdiff(required, names(cell))
  if (length(missing) > 0L) {
    stop(
      "`cell` must contain ",
      paste(missing, collapse = ", "),
      ".",
      call. = FALSE
    )
  }

  phase18_dgp_skew_normal_fe(
    n = cell$n[[1L]],
    beta_mu = c(
      "(Intercept)" = cell$beta_mu_intercept[[1L]],
      x = cell$beta_mu_x[[1L]]
    ),
    beta_sigma = c(
      "(Intercept)" = cell$beta_sigma_intercept[[1L]],
      z = cell$sigma_slope[[1L]]
    ),
    beta_nu = c(
      "(Intercept)" = cell$nu_intercept[[1L]],
      w = cell$nu_slope[[1L]]
    ),
    rho_xw = cell$rho_xw[[1L]],
    seed = seed,
    cell_id = cell_id,
    replicate = replicate
  )
}

phase18_fit_skew_normal_fe <- function(data, cell, engine = "tmb") {
  phase18_assert_one_row_data_frame(cell, "cell")
  phase18_skew_fe_check_engine(engine, character(), 0L)
  drmTMB(
    bf(y ~ x, sigma ~ z, nu ~ w),
    family = skew_normal(),
    data = data,
    engine = engine,
    control = if (engine == "julia") drm_control() else drm_control(optimizer_preset = "careful")
  )
}

phase18_run_skew_normal_fe_smoke <- function(
  conditions = phase18_skew_normal_fe_conditions(
    n = 720L,
    nu_intercept = 1.20,
    nu_slope = 0.35,
    sigma_slope = 0.20,
    rho_xw = 0.20
  ),
  n_rep = 1L,
  master_seed = 20260617L,
  result_dir = NULL,
  overwrite = FALSE,
  profile_parameters = character(),
  profile_level = 0.70,
  profile_args = list(ystep = 0.50),
  bootstrap_nsim = 0L,
  bootstrap_level = 0.70,
  bootstrap_cores = 1L,
  bootstrap_backend = "none",
  cores = 1L,
  backend = "none",
  engine = "tmb"
) {
  assert_positive_whole_number(n_rep, "n_rep")
  if (
    !is.numeric(bootstrap_nsim) ||
      length(bootstrap_nsim) != 1L ||
      is.na(bootstrap_nsim) ||
      bootstrap_nsim < 0 ||
      bootstrap_nsim != as.integer(bootstrap_nsim)
  ) {
    stop("`bootstrap_nsim` must be a non-negative whole number.", call. = FALSE)
  }
  phase18_skew_fe_check_engine(engine, profile_parameters, bootstrap_nsim)
  if (engine == "julia" && !identical(backend, "none")) {
    stop('Use backend = "none" for Julia. Do not fork JuliaCall with multicore.', call. = FALSE)
  }
  # Keep the native cache layout. The shared runner keys on cell and replicate
  # alone, so a Julia run must never resume from its paired TMB result.
  if (!is.null(result_dir)) {
    if (!is.character(result_dir) || length(result_dir) != 1L ||
        is.na(result_dir) || !nzchar(result_dir)) {
      stop("Supply one non-empty result_dir or NULL.", call. = FALSE)
    }
    if (engine == "julia") result_dir <- file.path(result_dir, "julia")
  }
  bootstrap_plan <- NULL
  if (bootstrap_nsim > 0L) {
    bootstrap_plan <- phase18_bootstrap_parallel_plan(
      nsim = as.integer(bootstrap_nsim),
      cores = bootstrap_cores,
      backend = bootstrap_backend
    )
  }
  registry <- phase18_cell_registry(
    surface = "skew_normal_fixed_effect",
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed
  )
  runner_plan <- phase18_runner_parallel_plan(
    n_task = nrow(registry$seeds),
    cores = cores,
    backend = backend
  )
  if (!is.null(bootstrap_plan)) {
    phase18_assert_no_nested_parallel(runner_plan, bootstrap_plan)
  }

  # A cell number does not identify the generating parameters or intervals.
  settings <- function(cell) {
    list(cell = cell, engine = engine, profile_parameters = profile_parameters,
         profile_level = profile_level, profile_args = profile_args,
         bootstrap_nsim = bootstrap_nsim, bootstrap_level = bootstrap_level,
         bootstrap_cores = bootstrap_cores, bootstrap_backend = bootstrap_backend)
  }
  summarise_fun_factory <- function(cell, seed_row) {
    bootstrap_seed <- ((seed_row$seed[[1L]] + 100000L - 1L) %%
      .Machine$integer.max) +
      1L
    function(
      fit,
      truth,
      cell_id,
      replicate,
      elapsed,
      warnings
    ) {
      out <- phase18_summarise_skew_normal_fe_fit(
        fit = fit,
        truth = truth,
        cell_id = cell_id,
        replicate = replicate,
        elapsed = elapsed,
        warnings = warnings,
        profile_parameters = profile_parameters,
        profile_level = profile_level,
        profile_args = profile_args,
        bootstrap_nsim = bootstrap_nsim,
        bootstrap_level = bootstrap_level,
        bootstrap_seed = bootstrap_seed,
        bootstrap_cores = bootstrap_cores,
        bootstrap_backend = bootstrap_backend
      )
      if (!is.null(result_dir)) attr(out, "skew_settings") <- settings(cell)
      out
    }
  }
  results <- phase18_run_replicates(
    cells = registry$cells,
    seeds = registry$seeds,
    dgp_fun = phase18_dgp_skew_normal_fe_cell,
    fit_fun = function(data, cell) phase18_fit_skew_normal_fe(data, cell, engine),
    summarise_fun_factory = summarise_fun_factory,
    result_dir = result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )

  for (i in seq_along(results)) {
    result <- results[[i]]
    if (!isTRUE(result$skipped)) next
    cell <- registry$cells[registry$seeds$cell_index[[i]], , drop = FALSE]
    if (!identical(result$seed, registry$seeds$seed[[i]]) ||
        !identical(attr(result$summary, "skew_settings"), settings(cell))) {
      stop("Cached skew-normal settings differ or are missing. Use a new result_dir or overwrite = TRUE.",
           call. = FALSE)
    }
  }
  summary <- phase18_result_summaries(results)
  attr(summary, "skew_settings") <- NULL

  list(
    surface = "skew_normal_fixed_effect",
    engine = engine,
    result_dir = result_dir,
    registry = registry,
    parallel = attr(results, "phase18_parallel", exact = TRUE),
    results = results,
    summary = summary
  )
}
