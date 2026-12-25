#' OpenMP thread control for drmTMB
#'
#' `drm_openmp()` sets or queries the OpenMP thread count used by the
#' `drmTMB` compiled library. It wraps [TMB::openmp()] with
#' `DLL = "drmTMB"`, which matters on Windows where each DLL keeps its own
#' thread state. `drm_omp_available()` reports whether this build was
#' compiled with OpenMP. A single [drmTMB()] fit defaults to one thread
#' through `drm_control(threads = 1)`; raise `threads` only when you are
#' fitting one model at a time. See [drmTMB-parallel] for the nested-thread
#' policy.
#'
#' When `n` is `NULL`, `drm_openmp()` returns the current thread count and
#' does not change it. `OMP_NUM_THREADS=1` and `TMB::openmp(1)` keep a
#' serial fit even if the library was built with OpenMP. macOS builds whose
#' compiler has no OpenMP runtime stay serial; requesting more than one
#' thread then leaves the fit single-threaded.
#'
#' @param n `NULL` to query the current count, or a single whole number
#'   `>= 1` giving the requested OpenMP threads for the `drmTMB` library.
#' @param autopar `NULL` to leave TMB tape-level autopar unchanged, or
#'   `TRUE` / `FALSE` to set it. Random-effect models typically need
#'   `autopar = TRUE` before extra threads can change the tape evaluation.
#'
#' @return For `drm_openmp()`, a list with `n` (integer thread count) and
#'   `autopar`. For `drm_omp_available()`, `TRUE` when this `drmTMB` build
#'   was compiled with OpenMP.
#'
#' @seealso [drm_control()], [drmTMB-parallel], [TMB::openmp()]
#' @export
#'
#' @examples
#' drm_omp_available()
#' drm_openmp()
#' old <- drm_openmp(1)
#' drm_openmp(old$n, autopar = old$autopar)
drm_openmp <- function(n = NULL, autopar = NULL) {
  n <- drm_validate_openmp_n(n)
  autopar <- drm_validate_openmp_autopar(autopar)
  drm_ensure_dll_loaded()
  tt <- tryCatch(
    TMB::openmp(n, autopar = autopar, DLL = "drmTMB"),
    error = function(e) {
      cli::cli_abort(c(
        "Could not set OpenMP threads on the {.pkg drmTMB} library.",
        "x" = conditionMessage(e),
        ">" = "Reload {.pkg drmTMB}, then call {.code drm_openmp(1)} for a serial fit."
      ))
    }
  )
  list(n = as.integer(unname(c(tt))), autopar = attr(tt, "autopar"))
}

#' @rdname drm_openmp
#' @export
drm_omp_available <- function() {
  drm_ensure_dll_loaded()
  isTRUE(.Call(drm_omp_compiled, PACKAGE = "drmTMB"))
}

drm_ensure_dll_loaded <- function() {
  if (!isNamespaceLoaded("drmTMB")) {
    return(invisible(FALSE))
  }
  if (!"drmTMB" %in% names(getLoadedDLLs())) {
    try(dyn.load(getLoadedDLLs()[["drmTMB"]][["path"]]), silent = TRUE)
  }
  invisible(TRUE)
}

drm_validate_openmp_n <- function(n) {
  if (is.null(n)) {
    return(NULL)
  }
  if (
    !is.numeric(n) ||
      length(n) != 1L ||
      !is.finite(n) ||
      n < 1 ||
      n != as.integer(n)
  ) {
    cli::cli_abort(c(
      "{.arg n} must be {.code NULL} or a single whole number >= 1.",
      ">" = "Call {.code drm_openmp()} to query the current count, or {.code drm_openmp(1)} for a serial fit."
    ))
  }
  as.integer(n)
}

drm_validate_openmp_autopar <- function(autopar) {
  if (is.null(autopar)) {
    return(NULL)
  }
  if (!is.logical(autopar) || length(autopar) != 1L || is.na(autopar)) {
    cli::cli_abort(c(
      "{.arg autopar} must be {.code NULL}, {.code TRUE}, or {.code FALSE}.",
      ">" = "Leave {.arg autopar} as {.code NULL} to keep the current TMB tape setting."
    ))
  }
  autopar
}

drm_omp_env_thread_cap <- function() {
  raw <- Sys.getenv("OMP_NUM_THREADS", unset = "")
  if (!nzchar(raw)) {
    return(NULL)
  }
  first <- strsplit(raw, ",", fixed = TRUE)[[1L]][[1L]]
  cap <- suppressWarnings(as.integer(first))
  if (length(cap) != 1L || is.na(cap) || cap < 1L) {
    return(NULL)
  }
  cap
}

drm_control_threads <- function(threads) {
  if (
    !is.numeric(threads) ||
      length(threads) != 1L ||
      !is.finite(threads) ||
      threads < 1 ||
      threads != as.integer(threads)
  ) {
    cli::cli_abort(c(
      "{.arg threads} must be a single whole number >= 1.",
      ">" = "Use {.code drm_control(threads = 1)} for the default serial fit."
    ))
  }
  as.integer(threads)
}

drm_control_autopar <- function(autopar) {
  drm_validate_openmp_autopar(autopar)
}

drm_abort_nested_openmp <- function(threads, parallel, multi_start) {
  nested <- isTRUE(threads > 1L) &&
    isTRUE(multi_start > 1L) &&
    parallel %in% c("multicore", "cluster")
  if (!nested) {
    return(invisible(FALSE))
  }
  cli::cli_abort(c(
    "{.arg threads} > 1 cannot be combined with {.code parallel = \"{parallel}\"} and {.arg multi_start} > 1.",
    ">" = "Keep {.code drm_control(threads = 1)} when multi-start workers run, or set {.code parallel = \"none\"} and raise {.arg threads} for a single fit."
  ))
}

drm_effective_fit_threads <- function(control) {
  threads <- control$threads
  if (is.null(threads)) {
    threads <- 1L
  }
  threads <- as.integer(threads)
  cap <- drm_omp_env_thread_cap()
  if (!is.null(cap)) {
    threads <- min(threads, cap)
  }
  max(1L, threads)
}

drm_openmp_begin_fit <- function(control) {
  threads <- drm_effective_fit_threads(control)
  drm_abort_nested_openmp(
    threads = threads,
    parallel = if (is.null(control$parallel)) "none" else control$parallel,
    multi_start = if (is.null(control$multi_start)) 1L else control$multi_start
  )
  previous <- tryCatch(drm_openmp(), error = function(e) NULL)
  available <- tryCatch(drm_omp_available(), error = function(e) FALSE)
  if (threads > 1L && !isTRUE(available)) {
    cli::cli_warn(c(
      "{.arg threads} = {threads} was requested, but this {.pkg drmTMB} build has no OpenMP support.",
      ">" = "Keep {.code drm_control(threads = 1)}; the fit stays serial on this toolchain."
    ))
    threads <- 1L
  }
  autopar <- control$autopar
  if (is.null(autopar) && threads > 1L) {
    autopar <- TRUE
  }
  tryCatch(
    drm_openmp(threads, autopar = autopar),
    error = function(e) NULL
  )
  list(previous = previous, threads = threads)
}

drm_openmp_end_fit <- function(state) {
  if (is.null(state) || is.null(state$previous) || is.null(state$previous$n)) {
    return(invisible(NULL))
  }
  restore_n <- state$previous$n
  if (length(restore_n) != 1L || is.na(restore_n) || restore_n < 1L) {
    restore_n <- 1L
  }
  tryCatch(
    drm_openmp(restore_n, autopar = state$previous$autopar),
    error = function(e) NULL
  )
  invisible(NULL)
}
