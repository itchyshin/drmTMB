phase18_named_pair <- function(x, expected, name) {
  if (!is.character(expected) || !is.null(dim(expected)) ||
      length(expected) != 2L || anyNA(expected) ||
      any(!nzchar(expected)) || anyDuplicated(expected) > 0L) {
    stop("`expected` must contain two distinct non-empty names.", call. = FALSE)
  }
  if (!is.numeric(x) || !is.null(dim(x)) || length(x) != 2L ||
      any(!is.finite(x))) {
    stop(
      "`",
      name,
      "` must be a finite numeric vector of length 2.",
      call. = FALSE
    )
  }
  current <- names(x)
  if (is.null(current) || (!anyNA(current) && all(!nzchar(current)))) {
    names(x) <- expected
    return(x)
  }
  if (anyNA(current) || any(!nzchar(current)) ||
      anyDuplicated(current) > 0L || !setequal(current, expected)) {
    stop(
      "`",
      name,
      "` must be unnamed or named with ",
      paste(expected, collapse = " and "),
      ".",
      call. = FALSE
    )
  }
  x[expected]
}

assert_phase18_correlation <- function(x, name) {
  ok <- is.numeric(x) &&
    is.null(dim(x)) &&
    length(x) == 1L &&
    is.finite(x) &&
    abs(x) < 1
  if (!ok) {
    stop(
      "`",
      name,
      "` must be one finite number with absolute value below 1.",
      call. = FALSE
    )
  }
  invisible(x)
}

assert_phase18_positive_number <- function(x, name) {
  ok <- is.numeric(x) &&
    is.null(dim(x)) &&
    length(x) == 1L &&
    is.finite(x) &&
    x > 0
  if (!ok) {
    stop("`", name, "` must be one positive finite number.", call. = FALSE)
  }
  invisible(x)
}

phase18_with_seed <- function(seed, code) {
  if (!is.numeric(seed) || !is.null(dim(seed)) || length(seed) != 1L ||
      !is.finite(seed) || seed < 1 || seed > .Machine$integer.max ||
      seed != floor(seed)) {
    stop("`seed` must be a positive whole number.", call. = FALSE)
  }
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
  # Forcing a lazily supplied callback can itself consume RNG or unwind.
  if (!is.function(code)) {
    stop("`code` must be a function.", call. = FALSE)
  }
  code()
}
