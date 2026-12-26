#' Portable SHA-256 hex digest for a file
#'
#' Uses `tools::sha256sum()` when the running R version exports it (R 4.5+),
#' otherwise optional Suggested packages or the `sha256sum` / `shasum` system
#' utilities. Returns a 64-character lowercase hexadecimal string, matching
#' `tools::sha256sum()` byte-for-byte on R 4.5+.
#' @param path Path to an existing file.
#' @param backend Force a hashing backend for tests (`"auto"` picks the same
#'   order as production).
#' @return Character scalar SHA-256 hex digest.
#' @keywords internal
#' @noRd
sha256_file_portable <- function(
    path,
    backend = c("auto", "tools", "openssl", "digest", "sha256sum", "shasum")) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !nzchar(path)) {
    stop("`path` must be a single non-empty character string, not NA.", call. = FALSE)
  }
  if (dir.exists(path)) {
    stop("`path` is a directory: ", path, call. = FALSE)
  }
  if (!file.exists(path)) {
    stop("File does not exist: path[1]=", path, call. = FALSE)
  }
  if (!missing(backend) &&
      (!is.character(backend) || length(backend) != 1L || is.na(backend) || !nzchar(backend))) {
    stop("`backend` must be a single non-empty character string, not NA.", call. = FALSE)
  }
  path <- normalizePath(path, mustWork = TRUE)
  backend <- match.arg(backend)
  sha256_with_tools <- function() {
    if (!exists("sha256sum", envir = asNamespace("tools"), inherits = FALSE)) {
      stop("tools::sha256sum is not available", call. = FALSE)
    }
    unname(tools::sha256sum(path)[[1L]])
  }
  sha256_with_openssl <- function() {
    if (!requireNamespace("openssl", quietly = TRUE)) {
      stop("the openssl package is not installed", call. = FALSE)
    }
    con <- file(path, "rb")
    on.exit(close(con), add = TRUE)
    raw_digest <- openssl::sha256(con)
    paste0(sprintf("%02x", as.integer(raw_digest)), collapse = "")
  }
  sha256_with_digest <- function() {
    if (!requireNamespace("digest", quietly = TRUE)) {
      stop("the digest package is not installed", call. = FALSE)
    }
    digest::digest(file = path, algo = "sha256")
  }
  parse_checksum <- function(out, command) {
    status <- attr(out, "status")
    if ((!is.null(status) && status != 0L) || !length(out) || is.na(out[[1L]])) {
      stop(command, " failed for ", path, call. = FALSE)
    }
    # GNU checksum utilities prefix escaped filenames with a backslash.
    line <- out[[1L]]
    if (startsWith(line, "\\")) {
      line <- substring(line, 2L)
    }
    tolower(sub("[[:space:]].*$", "", line))
  }
  sha256_with_sha256sum <- function() {
    sha256sum <- Sys.which("sha256sum")
    if (!nzchar(sha256sum)) {
      stop("sha256sum is not on PATH", call. = FALSE)
    }
    quoted <- shQuote(path)
    out <- suppressWarnings(system2(sha256sum, quoted, stdout = TRUE, stderr = TRUE))
    parse_checksum(out, "sha256sum")
  }
  sha256_with_shasum <- function() {
    shasum <- Sys.which("shasum")
    if (!nzchar(shasum)) {
      stop("shasum is not on PATH", call. = FALSE)
    }
    command <- shasum
    args <- c("-a", "256", shQuote(path))
    if (.Platform$OS.type == "windows" && grepl("\\.bat$", shasum, ignore.case = TRUE)) {
      wrapper <- tryCatch(readLines(shasum, n = 25L, warn = FALSE), error = function(e) character())
      perl <- Sys.which("perl")
      if (nzchar(perl) && any(grepl("^#!perl", wrapper))) {
        command <- perl
        args <- c("-x", shQuote(shasum), args)
      }
    }
    out <- suppressWarnings(system2(command, args, stdout = TRUE, stderr = TRUE))
    parse_checksum(out, "shasum")
  }
  dispatch <- c(
    tools = sha256_with_tools,
    openssl = sha256_with_openssl,
    digest = sha256_with_digest,
    sha256sum = sha256_with_sha256sum,
    shasum = sha256_with_shasum
  )
  run_backend <- function(name) {
    value <- dispatch[[name]]()
    if (!is.character(value) || length(value) != 1L || is.na(value) ||
        !grepl("^[0-9a-f]{64}$", value)) {
      stop(name, " failed for ", path, ": invalid SHA-256 digest", call. = FALSE)
    }
    value
  }
  if (!identical(backend, "auto")) {
    return(run_backend(backend))
  }
  errors <- character()
  for (name in names(dispatch)) {
    got <- tryCatch(
      run_backend(name),
      error = function(e) {
        errors <<- c(errors, paste0(name, ": ", conditionMessage(e)))
        NULL
      }
    )
    if (!is.null(got)) {
      return(got)
    }
  }
  stop(
    "Cannot compute SHA-256 for ", path,
    ": need R 4.5+ tools::sha256sum, Suggested openssl or digest, ",
    "or a sha256sum/shasum system utility.",
    if (length(errors)) paste0("\n", paste(errors, collapse = "\n")) else "",
    call. = FALSE
  )
}
