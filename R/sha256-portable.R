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
  if (!is.character(path) || !is.null(dim(path)) || length(path) != 1L ||
      is.na(path) || !nzchar(path)) {
    stop("path must be one non-empty, non-missing file path", call. = FALSE)
  }
  path <- normalizePath(path, mustWork = TRUE)
  if (dir.exists(path)) {
    stop("path must be a file, not a directory: ", path, call. = FALSE)
  }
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
    # Hash the stored bytes, including compression headers, not decoded data.
    con <- file(path, "rb", raw = TRUE)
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
  sha256_with_sha256sum <- function() {
    sha256sum <- Sys.which("sha256sum")
    if (!nzchar(sha256sum)) {
      stop("sha256sum is not on PATH", call. = FALSE)
    }
    quoted <- shQuote(path)
    out <- suppressWarnings(system2(sha256sum, quoted, stdout = TRUE, stderr = TRUE))
    drm_sha256_command_digest(out, "sha256sum", path)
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
    drm_sha256_command_digest(out, "shasum", path)
  }
  dispatch <- c(
    tools = sha256_with_tools,
    openssl = sha256_with_openssl,
    digest = sha256_with_digest,
    sha256sum = sha256_with_sha256sum,
    shasum = sha256_with_shasum
  )
  run_backend <- function(name) {
    drm_sha256_validate_digest(dispatch[[name]](), name)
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

drm_sha256_validate_digest <- function(value, backend) {
  if (!is.character(value) || !is.null(dim(value)) || length(value) != 1L ||
      is.na(value) || nchar(value, type = "bytes") != 64L ||
      !grepl("^[0-9a-fA-F]{64}$", value, useBytes = TRUE)) {
    stop(backend, " returned an invalid SHA-256 digest", call. = FALSE)
  }
  tolower(value[[1L]])
}

drm_sha256_command_digest <- function(out, backend, path) {
  status <- attr(out, "status", exact = TRUE)
  if ((!is.null(status) &&
       (!is.numeric(status) || !is.null(dim(status)) || !isTRUE(status == 0L))) ||
      !is.character(out) || !is.null(dim(out)) || !length(out) || is.na(out[[1L]])) {
    stop(backend, " failed for ", path, call. = FALSE)
  }
  # Only the digest and its separator are ASCII. A filename can contain
  # arbitrary bytes that cannot be decoded in the current locale.
  bytes <- charToRaw(out[[1L]])
  # GNU checksum utilities prefix escaped filenames with a backslash.
  if (length(bytes) && bytes[[1L]] == as.raw(0x5c)) {
    bytes <- bytes[-1L]
  }
  if (length(bytes) < 64L ||
      (length(bytes) > 64L &&
       !as.integer(bytes[[65L]]) %in% c(9L:13L, 32L))) {
    stop(backend, " failed for ", path, call. = FALSE)
  }
  token <- rawToChar(bytes[seq_len(64L)])
  if (!grepl("^[0-9a-fA-F]{64}$", token, useBytes = TRUE)) {
    stop(backend, " failed for ", path, call. = FALSE)
  }
  tolower(token)
}
