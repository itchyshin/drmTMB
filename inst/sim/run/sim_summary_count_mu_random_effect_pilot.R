phase18_summarise_count_mu_re_pilot <- function(
  poisson_conditions = phase18_poisson_mu_re_conditions(
    n_group = c(36L, 48L),
    n_per_group = 9L
  ),
  nbinom2_conditions = phase18_nbinom2_mu_re_conditions(
    n_group = c(44L, 56L),
    n_per_group = 10L
  ),
  n_rep = 1L,
  master_seed = 20260520L,
  result_dir = NULL,
  overwrite = FALSE,
  cores = 1L,
  backend = "none"
) {
  phase18_count_mu_assert_controls(n_rep, master_seed, overwrite, cores, backend)
  if (!is.null(result_dir)) {
    phase18_count_mu_assert_path(result_dir, "result_dir")
  }
  phase18_count_mu_assert_conditions(poisson_conditions, "poisson_conditions")
  phase18_count_mu_assert_conditions(nbinom2_conditions, "nbinom2_conditions")

  poisson_result_dir <- NULL
  nbinom2_result_dir <- NULL
  if (!is.null(result_dir)) {
    poisson_result_dir <- file.path(result_dir, "poisson_mu_random_effect")
    nbinom2_result_dir <- file.path(result_dir, "nbinom2_mu_random_effect")
    phase18_count_mu_check_dir(result_dir, "result_dir")
    for (path in c(poisson_result_dir, nbinom2_result_dir)) {
      phase18_count_mu_check_dir(path, "result_dir", managed = TRUE)
      phase18_count_mu_check_tree(path, "result_dir")
    }
    phase18_count_mu_make_dir(poisson_result_dir, "result_dir", managed = TRUE)
    phase18_count_mu_make_dir(nbinom2_result_dir, "result_dir", managed = TRUE)
  }

  poisson <- phase18_summarise_poisson_mu_re_smoke(
    conditions = poisson_conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = poisson_result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  phase18_count_mu_assert_summary(poisson, "poisson")
  nbinom2 <- phase18_summarise_nbinom2_mu_re_smoke(
    conditions = nbinom2_conditions,
    n_rep = n_rep,
    master_seed = master_seed + 1L,
    result_dir = nbinom2_result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  phase18_count_mu_assert_summary(nbinom2, "nbinom2")

  list(
    surface = "count_mu_random_effect_pilot",
    poisson = poisson,
    nbinom2 = nbinom2,
    aggregate = phase18_bind_count_mu_re_outputs(
      poisson$aggregate,
      nbinom2$aggregate
    ),
    replicates = phase18_bind_count_mu_re_outputs(
      poisson$replicates,
      nbinom2$replicates
    ),
    manifest = phase18_bind_count_mu_re_outputs(
      poisson$manifest,
      nbinom2$manifest
    ),
    failures = phase18_bind_count_mu_re_outputs(
      poisson$failures,
      nbinom2$failures
    ),
    wald_intervals = phase18_bind_count_mu_re_outputs(
      poisson$wald_intervals,
      nbinom2$wald_intervals
    ),
    wald_coverage = phase18_bind_count_mu_re_outputs(
      poisson$wald_coverage,
      nbinom2$wald_coverage
    ),
    profile_intervals = phase18_bind_count_mu_re_outputs(
      poisson$profile_intervals,
      nbinom2$profile_intervals
    ),
    profile_coverage = phase18_bind_count_mu_re_outputs(
      poisson$profile_coverage,
      nbinom2$profile_coverage
    )
  )
}

phase18_count_mu_assert_whole <- function(x, name, maximum = .Machine$integer.max) {
  if (
    !is.numeric(x) || is.object(x) || length(x) != 1L || !is.null(dim(x)) ||
      !is.finite(x) || x < 1 || x > maximum || x != floor(x)
  ) {
    stop(
      "`", name, "` must be one positive whole number no greater than ",
      format(maximum, scientific = FALSE, trim = TRUE), ".",
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_count_mu_assert_overwrite <- function(overwrite) {
  if (
    !is.logical(overwrite) || length(overwrite) != 1L ||
      !is.null(dim(overwrite)) || is.na(overwrite)
  ) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  invisible(overwrite)
}

phase18_count_mu_assert_controls <- function(n_rep, master_seed, overwrite, cores, backend) {
  phase18_count_mu_assert_overwrite(overwrite)
  phase18_count_mu_assert_whole(n_rep, "n_rep")
  # Reserve the next seed for the paired negative-binomial run.
  phase18_count_mu_assert_whole(master_seed, "master_seed", .Machine$integer.max - 1L)
  phase18_count_mu_assert_whole(cores, "cores")
  if (
    !is.character(backend) || length(backend) != 1L || !is.null(dim(backend)) ||
      is.na(backend) || !nzchar(trimws(backend))
  ) {
    stop("`backend` must be one non-empty character string.", call. = FALSE)
  }
  # Backend capabilities and supported names belong to the simulation runner.
  invisible(TRUE)
}

phase18_count_mu_assert_path <- function(path, name) {
  if (
    !is.character(path) || length(path) != 1L || !is.null(dim(path)) ||
      is.na(path) || !nzchar(trimws(path))
  ) {
    stop("`", name, "` must be one non-empty path string.", call. = FALSE)
  }
  invisible(path)
}

phase18_count_mu_is_link <- function(path) {
  target <- suppressWarnings(Sys.readlink(path))
  !is.na(target) & nzchar(target)
}

phase18_count_mu_check_dir <- function(path, name, managed = FALSE) {
  phase18_count_mu_assert_path(path, name)
  if (phase18_count_mu_is_link(path) && (managed || !dir.exists(path))) {
    stop("`", name, "` must not be an unsafe symbolic link: ", path, call. = FALSE)
  }
  if (file.exists(path) && !dir.exists(path)) {
    stop("`", name, "` must be a directory: ", path, call. = FALSE)
  }
  if (dir.exists(path) && file.access(path, 2L) != 0L) {
    stop("`", name, "` must be a writable directory: ", path, call. = FALSE)
  }
  invisible(path)
}

phase18_count_mu_make_dir <- function(path, name, managed = FALSE) {
  phase18_count_mu_check_dir(path, name, managed)
  if (!dir.exists(path)) {
    dir.create(path, recursive = TRUE, showWarnings = FALSE)
  }
  if (!dir.exists(path)) {
    stop("Could not create `", name, "` directory: ", path, call. = FALSE)
  }
  phase18_count_mu_check_dir(path, name, managed)
  invisible(path)
}

phase18_count_mu_check_tree <- function(path, name) {
  # Do not recursively enumerate through symlinks, including dangling links.
  if (!dir.exists(path)) {
    return(invisible(path))
  }
  pending <- path
  while (length(pending)) {
    current <- pending[[length(pending)]]
    pending <- pending[-length(pending)]
    if (phase18_count_mu_is_link(current)) {
      stop("Unsafe symbolic link in `", name, "`: ", current, call. = FALSE)
    }
    if (file.access(current, 4L) != 0L) {
      stop("Cannot inspect `", name, "` directory: ", current, call. = FALSE)
    }
    entries <- list.files(current, all.files = TRUE, full.names = TRUE, no.. = TRUE)
    if (!length(entries)) {
      next
    }
    links <- phase18_count_mu_is_link(entries)
    if (any(links)) {
      stop("Unsafe symbolic link in `", name, "`: ", entries[which(links)[1L]], call. = FALSE)
    }
    pending <- c(pending, entries[dir.exists(entries)])
  }
  invisible(path)
}

phase18_count_mu_assert_frame <- function(x, name, allow_empty = TRUE) {
  if (!is.data.frame(x) || (!allow_empty && (nrow(x) == 0L || ncol(x) == 0L))) {
    requirement <- if (allow_empty) "a data frame" else "a non-empty data frame"
    stop("`", name, "` must be ", requirement, ".", call. = FALSE)
  }
  if (nrow(x) > 0L && ncol(x) == 0L) {
    stop("`", name, "` must have columns when it has rows.", call. = FALSE)
  }
  if (ncol(x) > 0L) {
    columns <- names(x)
    if (
      length(columns) != ncol(x) || anyNA(columns) ||
        any(!nzchar(trimws(columns))) || anyDuplicated(columns)
    ) {
      stop("`", name, "` must have unique, non-empty column names.", call. = FALSE)
    }
    if (any(vapply(x, NROW, integer(1L)) != nrow(x))) {
      stop("`", name, "` has inconsistent column lengths.", call. = FALSE)
    }
  }
  invisible(x)
}

phase18_assert_nonempty_data_frame <- function(x, name) {
  phase18_count_mu_assert_frame(x, name, allow_empty = FALSE)
}

phase18_count_mu_assert_conditions <- function(x, name) {
  phase18_assert_nonempty_data_frame(x, name)
  required <- c("n_group", "n_per_group")
  missing <- setdiff(required, names(x))
  if (length(missing)) {
    stop("`", name, "` is missing required columns: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  for (column in required) {
    value <- x[[column]]
    if (
      !is.numeric(value) || is.object(value) || !is.null(dim(value)) ||
        any(!is.finite(value)) || any(value < 1) ||
        any(value > .Machine$integer.max) || any(value != floor(value))
    ) {
      stop("`", name, "$", column, "` must contain positive whole numbers.", call. = FALSE)
    }
  }
  if (any(as.double(x$n_group) * as.double(x$n_per_group) > .Machine$integer.max)) {
    stop("`", name, "` has an unrepresentable n_group * n_per_group.", call. = FALSE)
  }
  invisible(x)
}

phase18_count_mu_output_names <- function() {
  c(
    "aggregate", "replicates", "manifest", "failures",
    "wald_intervals", "wald_coverage", "profile_intervals", "profile_coverage"
  )
}

phase18_count_mu_assert_summary <- function(x, name) {
  required <- phase18_count_mu_output_names()
  if (
    !is.list(x) || is.data.frame(x) || is.null(names(x)) ||
      anyNA(names(x)) || any(!nzchar(trimws(names(x)))) || anyDuplicated(names(x))
  ) {
    stop("`", name, "` must be a uniquely named summary list.", call. = FALSE)
  }
  missing <- setdiff(required, names(x))
  if (length(missing)) {
    stop("`", name, "` is missing summary tables: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  for (field in required) {
    phase18_count_mu_assert_frame(x[[field]], paste0(name, "$", field))
  }
  if (!nrow(x$manifest) || !"status" %in% names(x$manifest)) {
    stop("`", name, "$manifest` must contain rows and a `status` column.", call. = FALSE)
  }
  status <- x$manifest[["status"]]
  if (
    !(is.character(status) || is.factor(status)) || !is.null(dim(status)) ||
      anyNA(status) || any(!nzchar(trimws(as.character(status))))
  ) {
    stop("`", name, "$manifest$status` must contain non-empty statuses.", call. = FALSE)
  }
  if (any(as.character(status) == "ok") && (!nrow(x$aggregate) || !nrow(x$replicates))) {
    stop("`", name, "` has successful fits but empty aggregate or replicate output.", call. = FALSE)
  }
  if (nrow(x$aggregate)) {
    if (!"surface" %in% names(x$aggregate)) {
      stop("`", name, "$aggregate` is missing required column `surface`.", call. = FALSE)
    }
    surface <- x$aggregate[["surface"]]
    if (
      !(is.character(surface) || is.factor(surface)) || !is.null(dim(surface)) ||
        anyNA(surface) || any(!nzchar(trimws(as.character(surface))))
    ) {
      stop("`", name, "$aggregate$surface` must contain non-empty names.", call. = FALSE)
    }
  }
  invisible(x)
}

phase18_bind_count_mu_re_outputs <- function(...) {
  pieces <- list(...)
  # NULL and zero-row pieces carry no rows, including after failed fits.
  pieces <- Filter(Negate(is.null), pieces)
  for (i in seq_along(pieces)) {
    phase18_count_mu_assert_frame(pieces[[i]], paste0("pieces[[", i, "]]"))
  }
  pieces <- Filter(function(x) nrow(x) > 0L, pieces)
  if (length(pieces) == 0L) {
    return(data.frame())
  }
  columns <- names(pieces[[1L]])
  if (!all(vapply(pieces, function(x) setequal(names(x), columns), logical(1L)))) {
    stop("Count mu output tables must have matching columns.", call. = FALSE)
  }
  out <- do.call(rbind, unname(pieces))
  row.names(out) <- NULL
  out
}
