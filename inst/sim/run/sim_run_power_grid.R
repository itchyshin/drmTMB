# Generic Phase 18 power-grid runner.
#
# Surface-agnostic engine that drives any DGP / fit / summarise adapter set
# through an effect-size sweep and assembles a per-cell power table, a power
# curve, and the interpolated target sample size. The per-surface runners
# (sim_run_*_power_smoke.R) are thin wrappers around this engine.
#
# Requires these to be sourced first: sim/R/sim_registry.R, sim/R/sim_utils.R,
# sim/R/sim_runner.R, sim/R/sim_uncertainty.R, sim/R/sim_power.R, the surface
# DGP and fit summariser, and the recovery smoke runner that defines the cell
# adapters. Contract: docs/design/154-phase-18-power-simulation-plan.md.

phase18_power_grid_string <- function(x, name) {
  if (!is.character(x) || length(x) != 1L || !is.null(dim(x)) ||
      is.na(x) || !nzchar(trimws(x))) {
    stop("`", name, "` must be one non-empty string.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_grid_number <- function(x, name, whole = FALSE,
                                      probability = FALSE) {
  if (!is.numeric(x) || length(x) != 1L || !is.null(dim(x)) ||
      !is.finite(x)) {
    stop("`", name, "` must be one finite number.", call. = FALSE)
  }
  if (whole && (x <= 0 || x != floor(x) || x > .Machine$integer.max)) {
    stop("`", name, "` must be a positive whole number within the integer range.",
         call. = FALSE)
  }
  if (probability && (x <= 0 || x >= 1)) {
    stop("`", name, "` must be strictly between 0 and 1.", call. = FALSE)
  }
  invisible(x)
}

phase18_power_grid_counts <- function(x, name) {
  if (!is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      any(!is.finite(x)) || any(x <= 0) || any(x != floor(x)) ||
      any(x > .Machine$integer.max)) {
    stop("`", name, "` must contain positive finite whole numbers within the integer range.",
         call. = FALSE)
  }
  invisible(x)
}

phase18_power_grid_frame <- function(x, name, required = character(),
                                     allow_empty = FALSE) {
  if (!is.data.frame(x) || !ncol(x) || (!allow_empty && !nrow(x))) {
    stop("`", name, "` must be a ", if (!allow_empty) "non-empty " else "",
         "data frame with columns.", call. = FALSE)
  }
  nm <- names(x)
  if (anyNA(nm) || any(!nzchar(trimws(nm))) || anyDuplicated(nm)) {
    stop("`", name, "` must have unique non-empty column names.", call. = FALSE)
  }
  absent <- setdiff(required, nm)
  if (length(absent)) {
    stop("`", name, "` is missing required column(s): ",
         paste(absent, collapse = ", "), ".", call. = FALSE)
  }
  invisible(x)
}

phase18_run_power_grid <- function(
  surface,
  base_conditions,
  dgp_fun,
  fit_fun,
  summarise_fun,
  effect_name = "beta_mu_x",
  target_parameter = "mu:x",
  effect_values = c(0, 0.1, 0.2, 0.35, 0.5),
  null_value = 0,
  sample_size = "n",
  n_rep = 1L,
  master_seed = 20260602L,
  conf.level = 0.95,
  target_power = 0.8,
  result_dir = NULL,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_power_grid_string(surface, "surface")
  phase18_power_grid_string(effect_name, "effect_name")
  phase18_power_grid_string(target_parameter, "target_parameter")
  phase18_power_grid_string(sample_size, "sample_size")
  if (effect_name == sample_size) {
    stop("`effect_name` and `sample_size` must name different columns.",
         call. = FALSE)
  }
  if (missing(dgp_fun) || !is.function(dgp_fun)) {
    stop("`dgp_fun` must be a function.", call. = FALSE)
  }
  if (missing(fit_fun) || !is.function(fit_fun)) {
    stop("`fit_fun` must be a function.", call. = FALSE)
  }
  if (missing(summarise_fun) || !is.function(summarise_fun)) {
    stop("`summarise_fun` must be a function.", call. = FALSE)
  }
  phase18_power_grid_number(n_rep, "n_rep", whole = TRUE)
  phase18_power_grid_number(master_seed, "master_seed", whole = TRUE)
  phase18_power_grid_number(cores, "cores", whole = TRUE)
  phase18_power_grid_number(conf.level, "conf.level", probability = TRUE)
  phase18_power_grid_number(target_power, "target_power", probability = TRUE)
  phase18_power_grid_number(null_value, "null_value")
  phase18_power_grid_string(backend, "backend")
  if (!is.logical(overwrite) || length(overwrite) != 1L ||
      !is.null(dim(overwrite)) || is.na(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(result_dir)) {
    phase18_power_grid_string(result_dir, "result_dir")
    if (file.exists(result_dir) && !dir.exists(result_dir)) {
      stop("`result_dir` must be a directory, not a file.", call. = FALSE)
    }
  }
  if (!is.numeric(effect_values) || !is.null(dim(effect_values)) ||
      !length(effect_values) || any(!is.finite(effect_values))) {
    stop("`effect_values` must be a non-empty vector of finite numbers.",
         call. = FALSE)
  }
  if (anyDuplicated(effect_values)) {
    stop("`effect_values` must not contain duplicate values.", call. = FALSE)
  }
  phase18_power_grid_frame(base_conditions, "base_conditions", sample_size)
  phase18_power_grid_counts(base_conditions[[sample_size]], sample_size)
  if (any(vapply(base_conditions, function(x) {
    !is.atomic(x) || !is.null(dim(x)) || length(x) != nrow(base_conditions)
  }, logical(1L)))) {
    stop("`base_conditions` must contain ordinary vector columns.", call. = FALSE)
  }
  # The swept column is replaced by the grid builder. Its original value
  # need not be present or finite; other numeric conditions cannot be infinite.
  fixed <- setdiff(names(base_conditions), effect_name)
  for (column in fixed) {
    x <- base_conditions[[column]]
    if (is.numeric(x) && any(is.infinite(x) | is.nan(x))) {
      stop("`base_conditions` column `", column,
           "` must not contain NaN or infinite values.", call. = FALSE)
    }
  }
  if (as.double(nrow(base_conditions)) * length(effect_values) * n_rep >
      .Machine$integer.max) {
    stop("The power grid and `n_rep` exceed the supported integer range.",
         call. = FALSE)
  }

  conditions <- phase18_power_grid_conditions(
    base_conditions,
    effect_name = effect_name,
    effect_values = effect_values,
    null_value = null_value
  )
  phase18_power_grid_frame(conditions, "conditions",
                           c(sample_size, "effect_size", "is_null"))
  phase18_power_grid_counts(conditions[[sample_size]], sample_size)
  if (!is.numeric(conditions$effect_size) ||
      any(!is.finite(conditions$effect_size)) ||
      !is.logical(conditions$is_null) || anyNA(conditions$is_null)) {
    stop("`conditions` must have finite effect_size and logical is_null values.",
         call. = FALSE)
  }
  registry <- phase18_cell_registry(
    surface = surface,
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed
  )
  if (!is.list(registry) || is.data.frame(registry) ||
      !all(c("cells", "seeds") %in% names(registry)) ||
      is.null(registry[["seeds"]]) || !length(registry[["seeds"]])) {
    stop("`registry` must contain cells and non-empty seeds.", call. = FALSE)
  }
  phase18_power_grid_frame(registry[["cells"]], "registry$cells",
                           c("cell_id", sample_size, "effect_size", "is_null"))
  ids <- registry[["cells"]][["cell_id"]]
  if (anyNA(ids) || any(!nzchar(trimws(as.character(ids)))) ||
      anyDuplicated(ids)) {
    stop("`registry$cells` must contain unique non-missing cell_id values.",
         call. = FALSE)
  }
  results <- phase18_run_replicates(
    cells = registry$cells,
    seeds = registry$seeds,
    dgp_fun = dgp_fun,
    fit_fun = fit_fun,
    summarise_fun = summarise_fun,
    result_dir = result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  summary <- phase18_result_summaries(results)
  phase18_power_grid_frame(summary, "summary",
                           c("surface", "cell_id", "parameter"))
  if (anyNA(summary$cell_id) || any(!summary$cell_id %in% ids)) {
    stop("`summary` contains missing or unknown cell_id values.", call. = FALSE)
  }
  if (!any(summary$parameter == target_parameter, na.rm = TRUE)) {
    stop("`target_parameter` was not found in the replicate summary.",
         call. = FALSE)
  }

  null_target <- stats::setNames(null_value, target_parameter)
  power <- phase18_assemble_power_table(
    summary,
    conditions = registry$cells,
    null_value = null_target,
    conf.level = conf.level,
    by = c("surface", "cell_id", "parameter")
  )
  phase18_power_grid_frame(power, "power",
                           c("cell_id", "parameter", "power", sample_size))
  target_rows <- power[!is.na(power$parameter) &
                       power$parameter == target_parameter, , drop = FALSE]
  if (!nrow(target_rows)) {
    stop("`target_parameter` was not found in the power table.", call. = FALSE)
  }
  curve <- phase18_power_curve_data(
    target_rows,
    sample_size = sample_size,
    conf.level = conf.level
  )
  phase18_power_grid_frame(curve, "curve", c(sample_size, "power"),
                           allow_empty = TRUE)
  target_sample_size <- phase18_power_target_sample_size(
    curve,
    target_power = target_power,
    sample_size = sample_size
  )
  phase18_power_grid_frame(target_sample_size, "sample_size", "status",
                           allow_empty = TRUE)

  list(
    surface = surface,
    effect_name = effect_name,
    target_parameter = target_parameter,
    sample_size_column = sample_size,
    registry = registry,
    parallel = attr(results, "phase18_parallel", exact = TRUE),
    results = results,
    summary = summary,
    power = power,
    curve = curve,
    sample_size = target_sample_size
  )
}
