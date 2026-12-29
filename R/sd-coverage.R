# Internal comparison of Gaussian group-SD intervals (#2095). Register the
# attempts and candidate SDs before fitting. A lost fit must not remove its
# dataset from the denominator, or its candidate from the grid.
sd_coverage_summary <- function(attempts, points, grid) {
  methods <- c("calibrated", "profile", "percentile", "wald")
  keys <- c("groups", "truth", "replicate")
  check_columns <- function(x, required) {
    if (!is.data.frame(x) || anyDuplicated(names(x)) ||
        !all(required %in% names(x))) {
      stop("Supply a data frame with distinct columns including ",
           paste(required, collapse = ", "), ".", call. = FALSE)
    }
  }
  check_columns(attempts, keys)
  check_columns(points, c(keys, "sd", methods))
  numeric_vector <- function(x) is.numeric(x) && is.null(dim(x)) && all(is.finite(x))
  if (!numeric_vector(grid) || length(grid) < 2L || grid[1L] != 0 ||
      any(diff(grid) <= 0)) {
    stop("Use a strictly increasing finite SD grid starting at zero.", call. = FALSE)
  }
  key <- function(x) {
    if (!all(vapply(x[keys], numeric_vector, logical(1))) ||
        any(x$groups < 1 | x$groups != floor(x$groups)) ||
        any(x$replicate != floor(x$replicate)) || !all(x$truth %in% grid)) {
      stop("Use integer group counts and replicates, with each truth on the SD grid.",
           call. = FALSE)
    }
    # Use integer indices: paste() on the SD itself can merge close values.
    paste(match(x$groups, attempts$groups), match(x$truth, grid),
          match(x$replicate, attempts$replicate), sep = "/")
  }
  id <- key(attempts)
  if (!nrow(attempts) || anyDuplicated(id)) {
    stop("Register each attempted dataset exactly once.", call. = FALSE)
  }
  row <- match(key(points), id)
  if (anyNA(row) || !numeric_vector(points$sd) || !all(points$sd %in% grid)) {
    stop("Match every point to a registered dataset and SD grid value.", call. = FALSE)
  }
  index <- cbind(row, match(points$sd, grid))
  if (anyDuplicated(index, MARGIN = 1L)) {
    stop("Supply only one decision per dataset and SD grid value.", call. = FALSE)
  }
  if (!all(vapply(points[methods], function(x) is.logical(x) && is.null(dim(x)),
                  logical(1)))) {
    stop("Use logical interval decisions (TRUE, FALSE or NA).", call. = FALSE)
  }
  elapsed <- attempts[["elapsed"]]
  # read.csv() infers logical for a column containing only NA.
  if (is.null(elapsed) || (is.logical(elapsed) && is.null(dim(elapsed)) && all(is.na(elapsed)))) {
    elapsed <- rep(NA_real_, nrow(attempts))
  }
  if (!is.numeric(elapsed) || !is.null(dim(elapsed)) ||
      any(is.nan(elapsed) | is.infinite(elapsed) | elapsed < 0, na.rm = TRUE)) {
    stop("Record elapsed seconds as nonnegative values or NA.", call. = FALSE)
  }

  # A column of decisions for every planned SD, including untried points.
  # Only adjacent accepted points contribute length. Never span a gap.
  n <- nrow(attempts)
  k <- length(grid)
  edges <- function(inside) {
    inside[, -1L, drop = FALSE] & inside[, -k, drop = FALSE]
  }
  by_method <- lapply(methods, function(method) {
    decision <- matrix(NA, n, k)
    decision[index] <- points[[method]]
    unknown <- is.na(decision)
    accepted <- !unknown & decision
    complete <- rowSums(unknown) == 0
    certain <- edges(accepted)
    possible <- edges(accepted | unknown)
    # An isolated unknown can change topology without changing any edge.
    # Compare edge masks rather than rounded floating-point lengths.
    known_length <- rowSums(certain != possible) == 0
    minimum <- as.vector(certain %*% diff(grid))
    maximum <- as.vector(possible %*% diff(grid))
    starts <- accepted & !cbind(FALSE, accepted[, -k, drop = FALSE])
    data.frame(
      attempts[keys], method = method, available = complete,
      unresolved = rowSums(unknown),
      components = ifelse(complete, rowSums(starts), NA_real_),
      coverage = decision[cbind(seq_len(n), match(attempts$truth, grid))],
      zero = decision[, 1L], right_edge = decision[, k],
      length = ifelse(known_length, minimum, NA_real_),
      length_min = minimum, length_max = maximum
    )
  })

  # Compute differences before averaging. Conditional means and MCSEs use
  # only resolved values. Extremes use *every* attempt, including failures.
  cell <- interaction(match(attempts$groups, unique(attempts$groups)),
                      match(attempts$truth, grid), drop = TRUE)
  cells <- unname(split(seq_len(n), cell))
  pair_ids <- utils::combn(seq_along(methods), 2L)
  metrics <- c("available", "coverage", "zero", "length", "right_edge")
  values <- function(x, metric) {
    y <- as.numeric(x[[metric]])
    if (metric == "length") {
      return(cbind(value = y, lo = x$length_min, hi = x$length_max))
    }
    cbind(value = y, lo = replace(y, is.na(y), 0), hi = replace(y, is.na(y), 1))
  }
  summarise <- function(i, j = NULL) {
    a <- by_method[[i]]
    do.call(rbind, lapply(metrics, function(metric) {
      x <- values(a, metric)
      if (!is.null(j)) {
        # [a_lo, a_hi] minus [b_lo, b_hi] spans [a_lo - b_hi, a_hi - b_lo].
        x <- x - values(by_method[[j]], metric)[, c("value", "hi", "lo"), drop = FALSE]
      }
      do.call(rbind, lapply(cells, function(idx) {
        z <- x[idx, "value"]
        z <- z[!is.na(z)]
        count <- length(z)
        data.frame(
          groups = a$groups[idx[1L]], truth = a$truth[idx[1L]],
          method = methods[i], reference = if (is.null(j)) NA_character_ else methods[j],
          metric = metric, attempted = length(idx), resolved = count,
          estimate = if (count) mean(z) else NA_real_,
          mcse = if (count > 1L) stats::sd(z) / sqrt(count) else NA_real_,
          lower = mean(x[idx, "lo"]), upper = mean(x[idx, "hi"])
        )
      }))
    }))
  }
  # The four procedures share refits. Count time once per dataset.
  timing <- lapply(cells, function(idx) {
    seconds <- elapsed[idx]
    data.frame(groups = attempts$groups[idx[1L]], truth = attempts$truth[idx[1L]],
               attempted = length(idx), timed = sum(!is.na(seconds)),
               seconds = if (all(is.na(seconds))) NA_real_ else sum(seconds, na.rm = TRUE))
  })
  list(
    by_attempt = do.call(rbind, by_method),
    methods = do.call(rbind, lapply(seq_along(methods), summarise)),
    paired = do.call(rbind, lapply(seq_len(ncol(pair_ids)), function(p) {
      summarise(pair_ids[1L, p], pair_ids[2L, p])
    })),
    timing = do.call(rbind, timing)
  )
}
