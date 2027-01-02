# Paired Gaussian REML likelihood. P multiplies the supplied record kernel K;
# Q multiplies the independent record covariance I.
.cal_corr_design <- function(Y, X, K) {
  real_matrix <- function(m) is.matrix(m) && is.numeric(m) && !is.complex(m) && all(is.finite(m))
  if (!real_matrix(Y) || ncol(Y) != 2L || !real_matrix(X) || nrow(X) != nrow(Y) ||
      ncol(X) == 0L || ncol(X) >= nrow(X)) {
    stop("Supply complete two-column Y and finite X with positive residual degrees of freedom.")
  }
  n <- nrow(Y)
  if (!real_matrix(K) || !all(dim(K) == n) || !isSymmetric(unname(K))) {
    stop("K must be a finite symmetric record covariance matrix.")
  }
  design_qr <- qr(X)
  if (design_qr$rank != ncol(X)) stop("X must have full column rank.")
  kernel <- eigen(K, symmetric = TRUE)
  tol <- 64 * n * .Machine$double.eps * max(abs(kernel$values))
  if (min(kernel$values) < -tol) stop("K must be positive semidefinite.")
  if (any(kernel$values < 0)) {
    K <- tcrossprod(sweep(kernel$vectors, 2L, sqrt(pmax(0, kernel$values)), "*"))
  }
  U <- qr.Q(design_qr, complete = TRUE)[, seq.int(ncol(X) + 1L, n), drop = FALSE]
  projected <- eigen(crossprod(U, K %*% U), symmetric = TRUE)
  contrasts <- U %*% projected$vectors
  z <- crossprod(contrasts, Y)
  lambda <- pmax(0, projected$values)
  m <- nrow(z)
  identified <- diff(range(lambda)) > sqrt(.Machine$double.eps) * max(lambda)
  degenerate <- qr(z)$rank < 2L
  status <- if (!identified) "unidentified_covariance" else
    if (degenerate) "degenerate_response" else "ok"
  list(Y = Y, X = X, K = K, contrasts = contrasts, z = z, lambda = lambda,
       minimum_kernel_eigenvalue = max(0, min(kernel$values)), m = m,
       logdet_X = 2 * sum(log(abs(diag(qr.R(design_qr))))), status = status)
}

.cal_corr_fg <- function(d, w) {
  invalid <- function() list(nll = Inf, gradient = rep(NA_real_, 6L))
  if (length(w) != 6L || !is.numeric(w) || is.complex(w) || any(!is.finite(w)) ||
      any(w[c(1L, 2L, 4L, 5L)] < 0) || any(abs(w[c(3L, 6L)]) > 1)) return(invalid())
  p1 <- w[1L]
  p2 <- w[2L]
  pr <- w[3L]
  q1 <- w[4L]
  q2 <- w[5L]
  qr <- w[6L]
  p12 <- p1 * p2
  q12 <- q1 * q2
  # This expansion avoids subtracting nearly equal products at |rho|=1.
  det_p <- p12^2 * (1 - pr) * (1 + pr)
  det_q <- q12^2 * (1 - qr) * (1 + qr)
  mix <- (p1 * q2 - p2 * q1)^2 + 2 * p12 * q12 * (1 - pr * qr)
  determinant <- function(weight) weight * (weight * det_p + mix) + det_q
  full_min_det <- determinant(d$minimum_kernel_eigenvalue)
  if (!is.finite(full_min_det) || full_min_det <= 0) return(invalid())

  k <- d$lambda
  det <- determinant(k)
  if (any(!is.finite(det) | det <= 0)) return(invalid())
  u <- (k * p2^2 + q2^2) / det
  v <- (k * p1^2 + q1^2) / det
  cross_precision <- -(k * pr * p12 + qr * q12) / det
  x1 <- d$z[, 1L]
  x2 <- d$z[, 2L]
  e1 <- u * x1 + cross_precision * x2
  e2 <- cross_precision * x1 + v * x2
  quadratic <- x1 * e1 + x2 * e2
  if (any(!is.finite(quadratic) | quadratic < 0)) return(invalid())
  nll <- d$m * log(2 * pi) + d$logdet_X + sum(log(det) + quadratic) / 2
  s11 <- (u - e1^2) / 2
  s22 <- (v - e2^2) / 2
  s12 <- cross_precision - e1 * e2
  p11g <- sum(k * s11)
  p22g <- sum(k * s22)
  p12g <- sum(k * s12)
  q11g <- sum(s11)
  q22g <- sum(s22)
  q12g <- sum(s12)
  gradient <- c(2 * p1 * p11g + pr * p2 * p12g,
                2 * p2 * p22g + pr * p1 * p12g, p12 * p12g,
                2 * q1 * q11g + qr * q2 * q12g,
                2 * q2 * q22g + qr * q1 * q12g, q12 * q12g)
  if (!is.finite(nll) || any(!is.finite(gradient))) return(invalid())
  list(nll = nll, gradient = gradient,
       structured_gradient = c(p11g, p22g, p12g))
}

.cal_corr_nll <- function(d, w) .cal_corr_fg(d, w)$nll

.cal_corr_starting_values <- function(d, rho) {
  C <- crossprod(d$z) / d$m
  base_sd <- unname(sqrt(diag(C)))
  kr <- mean(d$lambda)
  r <- max(-.8, min(.8, C[1L, 2L] / prod(base_sd)))
  starts <- list()
  for (frac in c(.2, .5, .8)) {
    for (rg in c(r, -.6, .6)) {
      rp <- if (is.null(rho)) rg else rho
      rq <- if (rg == r) r else -rg
      starts[[length(starts) + 1L]] <- c(base_sd * sqrt(frac / kr), rp,
                                        base_sd * sqrt(1 - frac), rq)
    }
  }
  # Add a moment-based start; clip starting correlations only.
  k <- d$lambda - kr
  P <- crossprod(d$z, k * d$z) / sum(k^2)
  Q <- C - kr * P
  p <- sqrt(pmax(diag(P), .05 * diag(C) / kr))
  q <- sqrt(pmax(diag(Q), .05 * diag(C)))
  pr <- if (is.null(rho)) max(-.9, min(.9, P[1L, 2L] / prod(p))) else rho
  qr <- max(-.9, min(.9, Q[1L, 2L] / prod(q)))
  c(starts, list(c(p, pr, q, qr)))
}

# Check inward directions on a fitted zero face. If rho is free it becomes
# unidentified at the face, so check the most favorable permissible sign.
.cal_corr_face_score <- function(fit, w, scale, rho, zero) {
  if (!length(zero)) return(0)
  g <- fit$structured_gradient
  if (length(zero) == 1L) {
    other <- 3L - zero
    derivative <- if (is.null(rho)) -abs(g[3L]) else rho * g[3L]
    variance_direction <- if (is.null(rho) || rho == 0) g[zero] * scale[zero]^2 else 0
    return(max(0, -derivative * w[other] * scale[zero], -variance_direction))
  }
  a <- g[1L] * scale[1L]^2
  b <- g[2L] * scale[2L]^2
  c <- (if (is.null(rho)) -abs(g[3L]) else rho * g[3L]) * scale[1L] * scale[2L] / 2
  max(0, -a, -b, -c - sqrt(max(0, a)) * sqrt(max(0, b)))
}

.cal_corr_fit <- function(d, rho = NULL, start = NULL) {
  empty <- function(status, best_evaluated_nll = Inf) {
    list(status = status, nll = NA_real_, w = rep(NA_real_, 6L), projected_score = NA_real_,
         best_evaluated_nll = best_evaluated_nll)
  }
  if (!is.null(rho) && (!is.numeric(rho) || is.complex(rho) || length(rho) != 1L ||
                      !is.finite(rho) || abs(rho) > 1)) stop("rho must be in [-1, 1].")
  if (d$status != "ok") return(empty(d$status))
  sd <- unname(sqrt(colMeans(d$z^2)))
  scale <- c(sd / sqrt(mean(d$lambda)), 1, sd, 1)
  if (any(!is.finite(scale) | scale <= 0)) return(empty("numerical_failure"))
  lo <- c(0, 0, -1, 0, 0, -1)
  hi <- c(Inf, Inf, 1, Inf, Inf, 1)
  free <- if (is.null(rho)) seq_len(6L) else c(1L, 2L, 4L, 5L, 6L)
  starts <- .cal_corr_starting_values(d, rho)
  if (!is.null(start)) {
    warm <- if (is.list(start)) start else list(start)
    starts <- c(warm, starts)
  }

  # Numeric search is scaled by each contrast response SD and mean kernel
  # eigenvalue. Constraints and returned estimates remain in original units.
  best_seen <- Inf
  run <- function(w0, coordinates = free, zero = integer()) {
    if (length(w0) != 6L || !is.numeric(w0) || any(!is.finite(w0))) {
      stop("Each warm start must supply six finite coordinates.")
    }
    if (!is.null(rho)) w0[3L] <- rho
    if (length(zero)) {
      w0[zero] <- 0
      if (is.null(rho)) w0[3L] <- 0
    }
    if (!is.finite(.cal_corr_nll(d, w0))) return(NULL)
    physical <- function(z) {
      w <- w0
      w[coordinates] <- z * scale[coordinates]
      w
    }
    last <- NULL
    value <- function(z) {
      if (!is.null(last) && identical(z, last$z)) return(last$result)
      result <- .cal_corr_fg(d, physical(z))
      best_seen <<- min(best_seen, result$nll)
      last <<- list(z = z, result = result)
      result
    }
    # An attempted covariance may be singular at exact parameter bounds.
    # It receives infinite objective and cannot qualify as a fit.
    opt <- tryCatch(
      withCallingHandlers(
        stats::nlminb(w0[coordinates] / scale[coordinates], function(z) value(z)$nll,
                      function(z) value(z)$gradient[coordinates] * scale[coordinates],
                      lower = lo[coordinates], upper = hi[coordinates],
                      control = list(iter.max = 500L, eval.max = 1000L,
                                     rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-16)),
        warning = function(w) {
          if (startsWith(conditionMessage(w), "NA/NaN function evaluation")) {
            invokeRestart("muffleWarning")
          }
        }
      ),
      error = function(e) NULL
    )
    if (is.null(opt)) return(NULL)
    fit <- value(opt$par)
    if (!is.finite(fit$nll)) return(NULL)
    grad <- fit$gradient[coordinates] * scale[coordinates]
    active <- (opt$par == lo[coordinates] & grad > 0) |
              (opt$par == hi[coordinates] & grad < 0)
    grad[active] <- 0
    w <- physical(opt$par)
    score <- max(abs(grad), .cal_corr_face_score(fit, w, scale, rho, zero)) / d$m
    list(nll = fit$nll, w = w, projected_score = score,
         optimizer_code = opt$convergence)
  }
  attempts <- lapply(starts, run)
  accepted <- Filter(function(x) !is.null(x) && x$projected_score <= 2e-6, attempts)
  if (!length(accepted)) return(empty("fit_failed", best_seen))
  best <- accepted[[which.min(vapply(accepted, function(x) x$nll, numeric(1)))]]
  if (best$nll > best_seen + 1e-7) return(empty("unqualified_better_fit", best_seen))

  # The optimum can sit on a zero-variance face while every start settles at an
  # interior local minimum, so compare each face with the best interior fit.
  # Start the other structured SD away from zero, where its gradient vanishes.
  away <- best$w
  away[1:2] <- pmax(away[1:2], scale[1:2] / 2)
  on_face <- lapply(list(1L, 2L, c(1L, 2L)), function(zero) {
    run(away, setdiff(free, c(zero, 3L)), zero)
  })
  lower <- Filter(function(x) !is.null(x) && x$projected_score <= 2e-6 &&
                    x$nll < best$nll - 1e-7, on_face)
  if (length(lower)) {
    best <- lower[[which.min(vapply(lower, function(x) x$nll, numeric(1)))]]
  }

  # Refit exact zero faces, rather than treating a small nonzero SD as zero.
  # Prefer a certified face if its likelihood is tied at floating-point scale.
  weak <- which(best$w[1:2] / scale[1:2] <= 8 * sqrt(.Machine$double.eps))
  if (length(weak)) {
    zero_faces <- lapply(weak, function(i) i)
    if (length(weak) == 2L) zero_faces <- c(list(weak), zero_faces)
    faces <- lapply(zero_faces, function(zero) {
      coordinates <- setdiff(free, c(zero, 3L))
      run(best$w, coordinates, zero)
    })
    tied <- Filter(function(x) !is.null(x) && x$projected_score <= 2e-6 &&
                     x$nll <= best$nll + 128 * .Machine$double.eps * max(1, abs(best$nll)), faces)
    if (!length(tied)) return(empty("unresolved_weak_variance", best_seen))
    best <- tied[[which.min(vapply(tied, function(x) x$nll, numeric(1)))]]
  }
  if (best$nll > best_seen + 1e-7) return(empty("unqualified_better_fit", best_seen))
  undefined <- any(best$w[1:2] == 0)
  status <- if (!undefined) "ok" else
    if (is.null(rho)) "undefined_target" else "undefined_constraint"
  c(list(status = status, best_evaluated_nll = best_seen), best)
}

.cal_corr_aligned <- function(Y, X, K) {
  indices <- Filter(Negate(is.null), list(rownames(Y), rownames(X), rownames(K), colnames(K)))
  if (length(indices) && (anyDuplicated(indices[[1L]]) ||
      !all(vapply(indices, identical, logical(1), indices[[1L]])))) {
    stop("Align the record names of Y, X and both dimensions of K.")
  }
}

.cal_corr_innovations <- function(n, nsim, seed) {
  saved_seed <- get0(".Random.seed", envir = globalenv(), inherits = FALSE)
  saved_kind <- RNGkind()
  on.exit({
    do.call(RNGkind, as.list(saved_kind))
    if (is.null(saved_seed)) {
      rm(".Random.seed", envir = globalenv())
    } else {
      assign(".Random.seed", saved_seed, envir = globalenv())
    }
  }, add = TRUE)
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  matrix(stats::rnorm(n * as.double(nsim)), nrow = n)
}

.cal_corr_panel <- function(d, w, mean, innovations) {
  block <- function(s, t, r) matrix(c(s^2, r*s*t, r*s*t, t^2), 2L)
  P <- block(w[1L], w[2L], w[3L])
  Q <- block(w[4L], w[5L], w[6L])
  V <- kronecker(P, d$K) + kronecker(Q, diag(nrow(d$K)))
  mean + crossprod(chol(V), innovations)
}

.cal_corr_geometry <- function(grid, decisions) {
  edges <- c(grid[1L], grid[-length(grid)] + diff(grid) / 2, grid[length(grid)])
  kept <- which(decisions == "retain")
  pieces <- if (!length(kept)) matrix(numeric(), ncol = 2L) else {
    split <- diff(kept) > 1L
    cbind(edges[kept[c(TRUE, split)]], edges[kept[c(split, TRUE)] + 1L])
  }
  colnames(pieces) <- c("lower", "upper")
  status <- if (any(decisions %in% c("invalid", "unresolved"))) "partial_set" else
    if (!length(kept)) "empty_set" else if (length(kept) == length(grid)) "full_range" else
      "resolved_set"
  list(status = status, components = pieces)
}

.cal_corr_response <- function(d, response) {
  if (any(!is.finite(response))) return(NULL)
  d$z <- crossprod(d$contrasts, matrix(response, nrow(d$Y), 2L))
  if (qr(d$z)$rank < 2L) d$status <- "degenerate_response"
  d
}

#' Experimental calibrated structured correlation set
#'
#' Invert fitted-null bootstrap likelihood-ratio tests for the structured
#' correlation in a complete paired Gaussian REML model.
#'
#' @param Y Numeric matrix with one row per record and two trait columns.
#' @param X Full-column-rank fixed-effect design in the same record order as Y.
#' @param K Symmetric positive semidefinite structured kernel in record order.
#' @param grid Strictly increasing finite candidates including -1 and 1.
#' @param level Nominal confidence level, strictly between zero and one.
#' @param nsim Positive number of simulated responses per candidate.
#' @param seed Nonnegative integer seed used for simulation.
#' @param draws Optional list of matrices with one column-major vectorization
#'   of Y per column, in candidate grid order.
#'
#' @return A list with the point estimate and fit status, the numerical
#'   confidence set components, and a decision table. The table includes
#'   likelihood ratios, p-value bounds and failed or skipped draw counts.
#' @export
calibrated_correlation_set <- function(Y, X, K, grid, level = .95, nsim = 399L,
                                       seed = 1L, draws = NULL) {
  is_real <- function(x) is.numeric(x) && !is.complex(x)
  is_integer <- function(x, lower) is_real(x) && length(x) == 1L && is.finite(x) &&
    x >= lower && x <= .Machine$integer.max && x == floor(x)
  if (!is_real(grid) || !is.null(dim(grid)) || length(grid) < 2L ||
      any(!is.finite(grid)) || grid[1L] != -1 || grid[length(grid)] != 1 ||
      is.unsorted(grid, strictly = TRUE)) {
    stop("Supply strictly increasing finite candidates including -1 and 1.")
  }
  if (!is_real(level) || length(level) != 1L || !is.finite(level) ||
      level <= 0 || level >= 1) stop("level must lie in (0, 1).")
  if (!is_integer(nsim, 1)) stop("nsim must be a positive integer.")
  if (!is_integer(seed, 0)) stop("seed must be a nonnegative integer.")
  if (!is.null(draws)) {
    valid <- function(M) is.matrix(M) && is_real(M) &&
      nrow(M) == length(Y) && ncol(M) == nsim
    if (!is.list(draws) || length(draws) != length(grid) ||
        !all(vapply(draws, valid, logical(1)))) {
      stop("Supply a response matrix with length(Y) rows and nsim columns per candidate.")
    }
  }

  .cal_corr_aligned(Y, X, K)
  d <- .cal_corr_design(Y, X, K)
  fit <- .cal_corr_fit(d)
  fit_status <- fit$status
  nulls <- if (fit_status == "ok") lapply(grid, function(rho) .cal_corr_fit(d, rho))
  if (fit_status == "ok" && any(vapply(nulls, function(null) {
    is.finite(null$nll) && null$nll < fit$nll - 1e-7
  }, logical(1)))) fit_status <- "ordering_failed"

  invalid <- function(candidate, reason) {
    data.frame(candidate = candidate, lr = NA_real_, status = "invalid",
               lower = NA_real_, upper = NA_real_, fit_status = reason,
               failed = 0L, skipped = nsim)
  }
  if (fit_status != "ok") {
    rows <- lapply(grid, invalid, reason = fit_status)
  } else {
    if (is.null(draws)) {
      innovations <- .cal_corr_innovations(length(Y), nsim, seed)
      # This fixed-effect mean disappears from every REML contrast.
      mean <- c(qr.fitted(qr(X), Y))
    }
    rows <- lapply(seq_along(grid), function(i) {
      null <- nulls[[i]]
      rho <- grid[i]
      if (null$status != "ok") return(invalid(rho, null$status))
      lr <- max(0, 2 * (null$nll - fit$nll))
      responses <- if (is.null(draws)) {
        tryCatch(.cal_corr_panel(d, null$w, mean, innovations), error = function(error) NULL)
      } else draws[[i]]
      if (is.null(responses)) return(invalid(rho, "simulation_failed"))
      values <- vapply(seq_len(nsim), function(j) {
        simulated <- .cal_corr_response(d, responses[, j])
        if (is.null(simulated)) return(NA_real_)
        free <- .cal_corr_fit(simulated)
        fixed <- .cal_corr_fit(simulated, rho)
        if (free$status != "ok" || fixed$status != "ok" ||
            fixed$nll < free$nll - 1e-7) return(NA_real_)
        max(0, 2 * (fixed$nll - free$nll))
      }, numeric(1))
      failed <- sum(!is.finite(values))
      exceed <- sum(is.finite(values) & values >= lr - 1e-8)
      status <- if (failed / nsim > .05) "unresolved" else
        if ((nsim - exceed - failed) / (nsim + 1) >= level) "reject" else
          if ((nsim - exceed) / (nsim + 1) < level) "retain" else "unresolved"
      data.frame(candidate = rho, lr = lr, status = status,
                 lower = (1 + exceed) / (nsim + 1), upper = (1 + exceed + failed) / (nsim + 1),
                 fit_status = "ok", failed = failed, skipped = 0L)
    })
  }
  tests <- do.call(rbind, rows)
  result <- .cal_corr_geometry(grid, tests$status)
  if (fit_status != "ok") result$status <- "unresolved_fit"
  c(result, list(experimental = TRUE, target = "correlation", level = level,
                 estimate = if (fit_status == "ok") fit$w[3L] else NA_real_,
                 fit_status = fit_status, tests = tests))
}
