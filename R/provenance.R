#' Build provenance of the installed drmTMB package
#'
#' `packageVersion("drmTMB")` identifies a release, not a build: two builds
#' can report the same version string while differing by commits under
#' `R/`, `src/`, or `NAMESPACE`. `drm_provenance()` returns a stable,
#' machine-readable record that identifies the BUILD instead.
#'
#' An installed package has no `.git` directory to consult, so the git
#' commit SHA and working-tree dirty flag are never read at call time.
#' Instead they are captured once, at build time, by
#' the package's configure step and stored with the installed package.
#' `drm_provenance()` only reads that stored record. When it is missing -- for
#' example under `devtools::load_all()`, or
#' a build whose `configure` step did not run -- the git fields are `NA`
#' with `source = "unavailable"` and a stated `reason`, rather than a guess.
#' When `configure` ran but git information itself was unavailable at build
#' time (no git executable, or the tree was not a git checkout, as happens
#' when installing from a released tarball with `.git` excluded via
#' `.Rbuildignore`), `source` is `"baked-without-git"`.
#'
#' @return A list with components:
#'   \describe{
#'     \item{package_version}{Character, `packageVersion("drmTMB")`.}
#'     \item{git_sha}{Character SHA-1 baked at build time, or `NA_character_`.}
#'     \item{git_dirty}{Logical: was the source tree dirty at build time? `NA` if unknown.}
#'     \item{build_time}{Character ISO-8601 UTC timestamp of the bake, or `NA_character_`.}
#'     \item{source}{Character: `"baked"`, `"baked-without-git"`, or `"unavailable"`.}
#'     \item{reason}{Character explanation when `source != "baked"`, else `NA_character_`.}
#'     \item{queried_at}{Character ISO-8601 UTC timestamp of this call.}
#'   }
#' @export
#' @examples
#' drm_provenance()
drm_provenance <- function() {
  queried_at <- format(Sys.time(), tz = "UTC", "%Y-%m-%dT%H:%M:%SZ")
  package_version <- as.character(utils::packageVersion("drmTMB"))

  unavailable <- function(reason) {
    list(
      package_version = package_version,
      git_sha = NA_character_,
      git_dirty = NA,
      build_time = NA_character_,
      source = "unavailable",
      reason = reason,
      queried_at = queried_at
    )
  }

  baked_path <- tryCatch(
    system.file("build-provenance.dcf", package = "drmTMB"),
    error = function(e) ""
  )
  if (is.null(baked_path) || !nzchar(baked_path) || !file.exists(baked_path)) {
    return(unavailable(paste(
      "no baked inst/build-provenance.dcf found;",
      "the installed build was not stamped by tools/drmtmb_provenance.R",
      "(e.g. devtools::load_all(), or a configure step that did not run)"
    )))
  }

  fields <- tryCatch(
    as.data.frame(read.dcf(baked_path), stringsAsFactors = FALSE),
    error = function(e) NULL
  )
  if (is.null(fields) || nrow(fields) == 0L) {
    return(unavailable("inst/build-provenance.dcf found but unreadable or empty"))
  }

  get_field <- function(name) {
    if (!name %in% names(fields)) return(NA_character_)
    val <- as.character(fields[[name]][1L])
    if (is.na(val) || !validEnc(val)) return(NA_character_)
    val <- trimws(val)
    if (!nzchar(val) || toupper(val) == "NA") NA_character_ else val
  }

  git_sha <- get_field("GitSHA")
  git_dirty_chr <- toupper(get_field("GitDirty"))
  git_dirty <- if (identical(git_dirty_chr, "TRUE")) {
    TRUE
  } else if (identical(git_dirty_chr, "FALSE")) {
    FALSE
  } else {
    NA
  }
  git_reason <- get_field("GitReason")
  if (is.na(git_sha) && is.na(git_reason)) {
    git_reason <- "baked provenance record omitted GitSHA and GitReason"
  }
  build_time <- get_field("BuildTimeUTC")

  list(
    package_version = package_version,
    git_sha = git_sha,
    git_dirty = git_dirty,
    build_time = build_time,
    source = if (is.na(git_sha)) "baked-without-git" else "baked",
    reason = if (is.na(git_sha)) git_reason else NA_character_,
    queried_at = queried_at
  )
}

drm_parse_thread_env <- function(var) {
  val <- trimws(Sys.getenv(var, ""))
  if (!nzchar(val)) {
    return(NA_integer_)
  }
  n <- suppressWarnings(as.integer(val))
  if (length(n) != 1L || is.na(n) || n < 1L) NA_integer_ else n
}

# Machine-readable BLAS and OpenMP/TMB thread counts for native fits and
# confint() results (#2335, from #1249). Queries RhpcBLASctl when installed,
# falls back to standard thread environment variables without guessing when
# neither provides a count, and always records TMB::openmp(DLL = "drmTMB").
drm_native_thread_counts <- function() {
  tmb_openmp <- tryCatch(
    {
      n <- as.integer(TMB::openmp(DLL = "drmTMB"))
      if (length(n) == 1L && is.finite(n) && n >= 1L) n else 1L
    },
    error = function(e) 1L
  )

  blas_threads <- NA_integer_
  blas_source <- "unavailable"
  if (requireNamespace("RhpcBLASctl", quietly = TRUE)) {
    n <- tryCatch(
      as.integer(RhpcBLASctl::blas_get_num_procs()),
      error = function(e) NA_integer_
    )
    if (length(n) == 1L && !is.na(n) && n >= 1L) {
      blas_threads <- n
      blas_source <- "RhpcBLASctl"
    }
  }
  if (is.na(blas_threads)) {
    for (env_var in c(
      "OPENBLAS_NUM_THREADS",
      "MKL_NUM_THREADS",
      "VECLIB_MAXIMUM_THREADS",
      "BLIS_NUM_THREADS",
      "OMP_NUM_THREADS"
    )) {
      n <- drm_parse_thread_env(env_var)
      if (!is.na(n)) {
        blas_threads <- n
        blas_source <- paste0("env:", env_var)
        break
      }
    }
  }

  omp_threads <- NA_integer_
  omp_source <- "unavailable"
  if (requireNamespace("RhpcBLASctl", quietly = TRUE)) {
    n <- tryCatch(
      as.integer(RhpcBLASctl::omp_get_max_threads()),
      error = function(e) NA_integer_
    )
    if (length(n) == 1L && !is.na(n) && n >= 1L) {
      omp_threads <- n
      omp_source <- "RhpcBLASctl"
    }
  }
  if (is.na(omp_threads)) {
    n <- drm_parse_thread_env("OMP_NUM_THREADS")
    if (!is.na(n)) {
      omp_threads <- n
      omp_source <- "env:OMP_NUM_THREADS"
    }
  }

  list(
    tmb_openmp = tmb_openmp,
    blas_threads = blas_threads,
    blas_source = blas_source,
    omp_threads = omp_threads,
    omp_source = omp_source,
    env = list(
      OPENBLAS_NUM_THREADS = drm_parse_thread_env("OPENBLAS_NUM_THREADS"),
      MKL_NUM_THREADS = drm_parse_thread_env("MKL_NUM_THREADS"),
      OMP_NUM_THREADS = drm_parse_thread_env("OMP_NUM_THREADS"),
      TMB_NTHREADS = drm_parse_thread_env("TMB_NTHREADS")
    )
  )
}

drm_attach_confint_threads <- function(out) {
  if (is.data.frame(out) && nrow(out) == 0L) {
    return(out)
  }
  attr(out, "threads") <- drm_native_thread_counts()
  out
}
