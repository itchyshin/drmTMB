# Exact Gaussian constraints on V = a K + b I. The likelihood is evaluated
# on an eigensystem of K (or its restriction to REML error contrasts).
.drm_cal_design <- function(X, K, reml) {
  if (!is.matrix(X) || !is.numeric(X) || any(!is.finite(X)) ||
      ncol(X) < 1L || nrow(X) - ncol(X) < 2L ||
      !is.matrix(K) || !is.numeric(K) || any(!is.finite(K)) ||
      !identical(dim(K), rep(nrow(X), 2L)) || !isSymmetric(unname(K))) {
    stop("Supply a complete full-rank design and an aligned symmetric kernel.")
  }
  if (!is.null(rownames(K)) && !is.null(colnames(K)) &&
      !identical(rownames(K), colnames(K))) stop("Align rows and columns of the kernel.")
  if (!is.null(rownames(K)) && !is.null(rownames(X)) &&
      !identical(rownames(K), rownames(X))) stop("Align the kernel with the design.")
  design <- qr(X)
  if (design$rank != ncol(X)) stop("The fixed-effect design must have full column rank.")
  eig <- eigen((K + t(K)) / 2, symmetric = TRUE)
  tol <- max(abs(eig$values)) * .Machine$double.eps * nrow(X) * 8
  if (min(eig$values) < -tol) stop("K must be positive semidefinite.")
  eig$values[abs(eig$values) <= tol] <- 0
  if (reml) {
    residual_basis <- qr.Q(design, complete = TRUE)[, -seq_len(ncol(X)), drop = FALSE]
    rotated <- crossprod(eig$vectors, residual_basis)
    projected <- crossprod(rotated, eig$values * rotated)
    contrast <- eigen((projected + t(projected)) / 2, symmetric = TRUE)
    U <- residual_basis %*% contrast$vectors
    lambda <- pmax(0, contrast$values)
  } else {
    U <- eig$vectors
    lambda <- eig$values
  }
  if (diff(range(lambda)) <= max(lambda) * sqrt(.Machine$double.eps)) {
    stop("The structured and residual variances cannot be separated in this design.")
  }
  constant <- if (reml) sum(log(abs(diag(qr.R(design))))) else 0
  list(X = X, Q = design, U = U, lambda = lambda, eig = eig, reml = reml,
       Xrot = crossprod(eig$vectors, X), constant = constant)
}

.drm_cal_response <- function(d, y) {
  if (!is.numeric(y) || !is.null(dim(y)) || length(y) != nrow(d$X) || any(!is.finite(y))) {
    stop("Supply one finite Gaussian response per row of X.")
  }
  if (!is.null(names(y)) && !is.null(rownames(d$X)) &&
      !identical(names(y), rownames(d$X))) stop("Align the response with the design.")
  r <- qr.resid(d$Q, y)
  sse <- sum(r^2)
  yrot <- drop(crossprod(d$U, y))
  status <- if (!is.finite(sse) || sse <= sum(y^2) * (.Machine$double.eps * length(y))^2) {
    "undefined_total"
  } else "ok"
  # When K is singular, a residual-free null-space projection can make
  # the log likelihood unbounded as the residual variance tends to zero.
  zero <- d$lambda <= max(d$lambda) * .Machine$double.eps * length(d$lambda) * 8
  if (status == "ok" && any(zero)) {
    null_residual <- yrot[zero]
    if (!d$reml) null_residual <- qr.resid(qr(d$Xrot[zero, , drop = FALSE]), null_residual)
    if (sum(null_residual^2) <= sse * (.Machine$double.eps * length(y))^2) {
      status <- "unbounded_fit"
    }
  }
  list(y = y, yrot = yrot, sse = sse, status = status)
}

.drm_cal_profile <- function(d, response, variance, profile_total = FALSE) {
  if (any(!is.finite(variance)) || any(variance <= 0)) return(list(nll = Inf))
  weights <- sqrt(variance)
  yw <- response$yrot / weights
  residual <- if (d$reml) yw else qr.resid(qr(d$Xrot / weights), yw)
  sse <- sum(residual^2)
  df <- length(variance)
  scale <- if (profile_total) sse / df else 1
  if (!is.finite(scale) || scale <= 0) return(list(nll = Inf))
  list(nll = d$constant + (df * log(2 * pi * scale) + sum(log(variance)) + sse / scale) / 2,
       scale = scale)
}

.drm_cal_minimum <- function(objective, lower, upper, probes = numeric()) {
  # A profile can have a second, narrow mode close to either bound (a very small
  # residual or structured variance), which an evenly spaced grid steps over.
  near <- (upper - lower) * 10^-(2:12)
  grid <- sort(unique(c(seq(lower, upper, length.out = 33L),
                        lower + near, upper - near, probes)))
  values <- vapply(grid, objective, numeric(1))
  index <- which.min(values)
  best <- list(where = grid[index], value = values[index])
  for (i in seq_along(grid)) {
    adjacent <- c(max(1L, i - 1L), min(length(grid), i + 1L))
    if (is.finite(values[i]) && values[i] <= min(values[adjacent]) &&
        values[i] < max(values[adjacent])) {
      fit <- stats::optimize(function(x) {
        value <- objective(x)
        if (is.finite(value)) value else .Machine$double.xmax
      }, grid[adjacent], tol = 1e-10)
      if (fit$objective < best$value) best <- list(where = fit$minimum, value = fit$objective)
    }
  }
  best
}

.drm_cal_ratio <- function(d, response, h) {
  singular <- h == 1 && any(d$eig$values == 0)
  fit <- .drm_cal_profile(d, response, h * d$lambda + (1 - h), profile_total = TRUE)
  status <- if (singular) "singular_covariance" else if (!is.finite(fit$nll)) "refit_failed" else "ok"
  total <- if (is.null(fit$scale)) NA_real_ else fit$scale
  list(status = status, nll = fit$nll, a = h * total, b = (1 - h) * total)
}

.drm_cal_fixed <- function(d, response, target, x) {
  if (target != "variance") return(.drm_cal_ratio(d, response, x))
  if (x == 0) return(.drm_cal_ratio(d, response, 0))
  df <- length(d$lambda)
  base <- response$sse / df
  upper <- base + sqrt(base) * sqrt(base + 4 * x * max(d$lambda))
  if (!is.finite(upper) || upper <= 0) return(list(status = "refit_failed", nll = Inf))
  ratio <- function(t) {
    .drm_cal_profile(d, response, x * d$lambda + t * upper)$nll
  }
  fit <- .drm_cal_minimum(ratio, 0, 1)
  if (!is.finite(fit$value)) return(list(status = "refit_failed", nll = Inf))
  status <- if (fit$where == 0 && any(d$eig$values == 0)) "singular_covariance" else "ok"
  list(status = status, nll = fit$value, a = x, b = fit$where * upper)
}

.drm_cal_ordered <- function(d, response, target, grid) {
  fixed <- lapply(grid, function(x) .drm_cal_fixed(d, response, target, x))
  valid <- Filter(function(fit) fit$status == "ok", fixed)
  probes <- vapply(valid, function(fit) fit$a / (fit$a + fit$b), numeric(1))
  objective <- function(h) .drm_cal_ratio(d, response, h)$nll
  free <- .drm_cal_ratio(d, response, .drm_cal_minimum(objective, 0, 1, probes)$where)
  if (free$status != "ok") return(list(status = free$status))
  ratio <- vapply(fixed, function(fit) {
    if (fit$status != "ok") return(NA_real_)
    2 * (fit$nll - free$nll)
  }, numeric(1))
  if (any(ratio < -2e-8, na.rm = TRUE)) return(list(status = "ordering_failed"))
  list(status = "ok", free = free, fixed = fixed, lr = pmax(0, ratio))
}

.drm_cal_geometry <- function(grid, keep) {
  edges <- c(grid[1], grid[-length(grid)] + diff(grid) / 2, grid[length(grid)])
  kept <- which(keep %in% TRUE)
  pieces <- if (!length(kept)) matrix(numeric(), ncol = 2L) else {
    gaps <- diff(kept) > 1L
    cbind(edges[kept[c(TRUE, gaps)]], edges[kept[c(gaps, TRUE)] + 1L])
  }
  status <- if (anyNA(keep)) "partial_set" else if (!length(kept)) "empty_set" else
    if (length(kept) == length(grid)) "full_range" else "resolved_set"
  list(status = status, components = pieces)
}

.drm_cal_draw_panel <- function(d, y, fit, innovations) {
  sd <- sqrt(fit$a * d$eig$values + fit$b)
  yrot <- drop(crossprod(d$eig$vectors, y))
  beta <- qr.coef(qr(d$Xrot / sd), yrot / sd)
  drop(d$X %*% beta) + d$eig$vectors %*% (sd * innovations)
}

# Pin the simulation stream without changing the user's global RNG state.
.drm_cal_innovations <- function(n, nsim, seed) {
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  saved_seed <- if (had_seed) get(".Random.seed", envir = globalenv())
  saved_kind <- RNGkind()
  on.exit({
    do.call(RNGkind, as.list(saved_kind))
    if (had_seed) {
      assign(".Random.seed", saved_seed, envir = globalenv())
    } else {
      rm(".Random.seed", envir = globalenv())
    }
  })
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  matrix(stats::rnorm(n * nsim), nrow = n)
}

#' Experimental calibrated Gaussian variance confidence sets
#'
#' Fits the Gaussian covariance a K + b I, with nonnegative structured and
#' independent variances a and b. Each candidate determines a constrained fit.
#' Simulations from that fit calibrate its likelihood-ratio test.
#'
#' @param y Complete numeric response vector.
#' @param X Full-column-rank numeric fixed-effect design with one row per response.
#' @param K Aligned symmetric positive semidefinite kernel for one random intercept.
#' @param target Structured variance or its share of the sum of the structured and
#'   independent variances. In this model ICC and repeatability are the same share.
#' @param grid Increasing finite candidates starting at zero. A ratio grid ends at one.
#' @param reml Use restricted maximum likelihood. Set to false for maximum likelihood.
#' @param level Nominal test-inversion level.
#' @param nsim Number of simulated responses per qualified candidate.
#' @param seed Nonnegative integer seed.
#' @param draws Optional list of matrices with one column per supplied response draw
#'   and one matrix per candidate.
#' @details Use a kernel diagonal of one to interpret repeatability as a variance
#'   share of the observation at each unit. The experimental likelihood requires a
#'   positive definite observation covariance. If a ratio of one gives a singular
#'   covariance the candidate is unresolved. Both variances zero leave the ratio
#'   undefined. The supported model has one random-intercept kernel and constant
#'   independent variance. Known sampling variance and bivariate correlation
#'   require separate adapters.
#' @return A list with numerical set components, estimate, and candidate decision
#'   table including likelihood ratios, bounds on the bootstrap p-value and fit
#'   status. A finite variance grid leaves larger candidates untested. Statistical
#'   coverage of full intervals and inference after model selection require
#'   separate validation.
#' @export
calibrated_confset <- function(y, X, K, target = c("variance", "repeatability", "icc"),
                               grid, reml = TRUE, level = .95, nsim = 399L, seed = 1L,
                               draws = NULL) {
  target <- match.arg(target)
  integer_control <- function(x, minimum) {
    is.numeric(x) && length(x) == 1L && is.finite(x) &&
      x >= minimum && x <= .Machine$integer.max && x == floor(x)
  }
  if (!is.numeric(grid) || !is.null(dim(grid)) || length(grid) < 2L ||
      any(!is.finite(grid)) || grid[1] != 0 || any(diff(grid) <= 0) ||
      (target != "variance" && grid[length(grid)] != 1)) stop("Check the candidate grid and its endpoints.")
  if (!is.logical(reml) || length(reml) != 1L || is.na(reml) || !is.numeric(level) ||
      length(level) != 1L || !is.finite(level) || level <= 0 || level >= 1 ||
      !integer_control(nsim, 1) || !integer_control(seed, 0)) stop("Check inference and bootstrap controls.")
  d <- .drm_cal_design(X, K, reml)
  response <- .drm_cal_response(d, y)
  if (!is.null(draws) && (!is.list(draws) || length(draws) != length(grid) ||
      !all(vapply(draws, function(x) is.numeric(x) && is.matrix(x) &&
        all(dim(x) == c(nrow(X), nsim)), logical(1))))) stop("Supply one response panel per candidate.")
  unavailable <- function(status) {
    list(status = status, experimental = TRUE, target = target, estimate = NA_real_,
         components = matrix(numeric(), ncol = 2L), tests = NULL,
         upper_tail_unresolved = target == "variance")
  }
  if (response$status != "ok") return(unavailable(response$status))
  obs <- .drm_cal_ordered(d, response, target, grid)
  if (obs$status != "ok") return(unavailable(obs$status))
  innovations <- if (is.null(draws)) .drm_cal_innovations(length(y), nsim, seed)
  tests <- lapply(seq_along(grid), function(i) {
    fixed <- obs$fixed[[i]]
    if (fixed$status != "ok") {
      return(data.frame(candidate = grid[i], lr = NA_real_, status = "invalid",
                        lower = NA_real_, upper = NA_real_, fit_status = fixed$status,
                        failed = 0L, skipped = nsim))
    }
    panel <- if (is.null(draws)) .drm_cal_draw_panel(d, y, fixed, innovations) else draws[[i]]
    statistic <- vapply(seq_len(nsim), function(k) {
      simulated <- panel[, k]
      if (any(!is.finite(simulated))) return(NA_real_)
      r <- .drm_cal_response(d, simulated)
      if (r$status != "ok") return(NA_real_)
      fit <- .drm_cal_ordered(d, r, target, grid[i])
      if (fit$status == "ok") fit$lr else NA_real_
    }, numeric(1))
    failed <- sum(!is.finite(statistic))
    tail <- sum(statistic >= obs$lr[i] - 1e-8, na.rm = TRUE)
    status <- if (failed / nsim > .05) "unresolved" else
      if ((nsim - tail - failed) / (nsim + 1) >= level) "reject" else
        if ((nsim - tail) / (nsim + 1) < level) "retain" else "unresolved"
    data.frame(candidate = grid[i], lr = obs$lr[i], status = status,
               lower = (tail + 1) / (nsim + 1), upper = (tail + failed + 1) / (nsim + 1),
               fit_status = fixed$status, failed = failed, skipped = 0L)
  })
  tests <- do.call(rbind, tests)
  keep <- ifelse(tests$status == "retain", TRUE, ifelse(tests$status == "reject", FALSE, NA))
  set <- .drm_cal_geometry(grid, keep)
  if (target == "variance") set$status <- "unresolved_upper_tail"
  estimate <- if (target == "variance") obs$free$a else obs$free$a / (obs$free$a + obs$free$b)
  c(set, list(experimental = TRUE, target = target, estimate = estimate, tests = tests,
              upper_tail_unresolved = target == "variance"))
}
