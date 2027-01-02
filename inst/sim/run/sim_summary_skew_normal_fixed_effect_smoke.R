phase18_summarise_skew_normal_fe_smoke <- function(
  conditions = phase18_skew_normal_fe_conditions(
    n = 720L,
    nu_intercept = 1.20,
    nu_slope = 0.35,
    sigma_slope = 0.20,
    rho_xw = 0.20
  ),
  n_rep = 2L,
  master_seed = 20260617L,
  result_dir = NULL,
  overwrite = FALSE,
  by = NULL,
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
  run <- phase18_run_skew_normal_fe_smoke(
    conditions = conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = result_dir,
    overwrite = overwrite,
    profile_parameters = profile_parameters,
    profile_level = profile_level,
    profile_args = profile_args,
    bootstrap_nsim = bootstrap_nsim,
    bootstrap_level = bootstrap_level,
    bootstrap_cores = bootstrap_cores,
    bootstrap_backend = bootstrap_backend,
    cores = cores,
    backend = backend,
    engine = engine
  )
  if (nrow(run$summary) == 0L) {
    stop(
      "The skew-normal fixed-effect smoke run produced no summaries.",
      call. = FALSE
    )
  }
  if (is.null(by)) {
    by <- unique(c("engine", phase18_default_summary_groups(run$summary)))
  }
  aggregate <- phase18_aggregate_parameters(run$summary, by = by)
  mcse <- phase18_aggregate_error_mcse(run$summary, by = by)
  aggregate <- merge(
    aggregate,
    mcse,
    by = c(by, "n_replicate"),
    all.x = TRUE,
    sort = FALSE
  )
  manifest <- phase18_result_manifest(run$results)
  failures <- phase18_result_failures(run$results)
  wald_intervals <- phase18_add_wald_intervals(
    run$summary,
    interval_scale = "formula_coefficient"
  )
  wald_coverage <- phase18_summarise_interval_coverage(
    wald_intervals,
    by = by
  )
  profile_intervals <- phase18_optional_intervals_from_columns(
    run$summary,
    prefix = "profile",
    parameters = profile_parameters
  )
  profile_coverage <- phase18_optional_interval_coverage(
    profile_intervals,
    by = by
  )
  bootstrap_intervals <- if (bootstrap_nsim > 0L) {
    phase18_optional_intervals_from_columns(
      run$summary,
      prefix = "bootstrap",
      parameters = unique(run$summary$parameter)
    )
  } else {
    data.frame()
  }
  bootstrap_coverage <- phase18_optional_interval_coverage(
    bootstrap_intervals,
    by = by
  )
  interval_evidence <- phase18_interval_evidence_table(
    wald_intervals,
    profile_intervals,
    bootstrap_intervals
  )
  interval_failures <- phase18_interval_failures(interval_evidence)
  interval_diagnostics <- phase18_optional_interval_diagnostics(
    interval_evidence,
    by = unique(c(by, "interval_method"))
  )

  list(
    surface = "skew_normal_fixed_effect",
    run = run,
    aggregate = aggregate,
    replicates = run$summary,
    manifest = manifest,
    failures = failures,
    wald_intervals = wald_intervals,
    wald_coverage = wald_coverage,
    profile_intervals = profile_intervals,
    profile_coverage = profile_coverage,
    bootstrap_intervals = bootstrap_intervals,
    bootstrap_coverage = bootstrap_coverage,
    interval_evidence = interval_evidence,
    interval_diagnostics = interval_diagnostics,
    interval_failures = interval_failures
  )
}

# Compare the same simulated responses. Keep failed attempts in the denominator
# even though the shared runner emits no coefficient rows for a failed fit.
phase18_skew_normal_fe_agreement <- function(tmb, julia) {
  keys <- c("cell_id", "replicate")
  attempts <- c(keys, "seed")
  a <- tmb$manifest
  b <- julia$manifest
  if (!nrow(a) || anyDuplicated(a[keys]) || anyDuplicated(b[keys]) ||
      anyNA(a[attempts]) || anyNA(b[attempts]) ||
      nrow(merge(a, b, by = attempts)) != nrow(a) || nrow(b) != nrow(a)) {
    stop("Engines must use the same unique replicates and seeds.", call. = FALSE)
  }
  check <- function(run, engine) {
    x <- run$data
    ok <- run$manifest[run$manifest$status == "ok", keys, drop = FALSE]
    expected <- c("mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z",
                  "nu:(Intercept)", "nu:w")
    if (!nrow(ok) || !identical(unique(x$engine), engine) ||
        !all(x$parameter %in% expected) || anyDuplicated(x[c(keys, "parameter")]) ||
        nrow(x) != length(expected) * nrow(ok) ||
        nrow(merge(ok, x, by = keys)) != nrow(x)) {
      stop("Each successful ", engine, " fit needs six distinct coefficients.", call. = FALSE)
    }
    x
  }
  x <- check(tmb, "tmb")
  y <- check(julia, "julia")
  joined <- merge(x, y, by = c(keys, "parameter"), suffixes = c(".r", ".jl"))
  both <- merge(a[a$status == "ok", keys], b[b$status == "ok", keys], by = keys)
  if (!identical(joined$truth.r, joined$truth.jl) ||
      !identical(joined$n_used.r, joined$n_used.jl)) {
    stop("Paired fits disagree on coefficient labels, truth or row count.", call. = FALSE)
  }
  # The existing fixed-effect bridge test uses 1e-4 absolute for the
  # likelihood and coefficients, and 1e-3 relative for standard errors.
  agree <- function(r, j, atol, rtol = 0) {
    is.finite(r) & is.finite(j) & abs(r - j) <= atol + rtol * pmax(abs(r), abs(j))
  }
  all_six <- function(ok) {
    if (!length(ok)) return(0L)
    sum(vapply(split(ok, joined[keys], drop = TRUE), all, logical(1)))
  }
  data.frame(
    attempted = nrow(a), tmb_errors = sum(a$status != "ok"),
    julia_errors = sum(b$status != "ok"), paired = nrow(both),
    status_match = all_six(!is.na(joined$convergence_status.r) &
      !is.na(joined$convergence_status.jl) &
      joined$convergence_status.r == joined$convergence_status.jl),
    logLik_match = all_six(agree(joined$logLik.r, joined$logLik.jl, 1e-4)),
    coef_match = all_six(agree(joined$estimate.r, joined$estimate.jl, 1e-4)),
    se_match = all_six(agree(joined$std.error.r, joined$std.error.jl, 0, 1e-3))
  )
}
