# Keep engine status separate from the likelihood check at the zero boundary.
# Withhold any disputed bootstrap draw in the sensitivity analysis. The same
# observed data and grid are used in both analyses.
sd_align <- function(index, fits) {
  if (!length(index$id) || anyNA(index$id) || anyDuplicated(index$id) || anyDuplicated(fits$id) ||
      !setequal(index$id, fits$id)) stop("Missing or duplicate draw ID.")
  fits[match(index$id, fits$id), , drop = FALSE]
}

sd_reduce <- function(data, withhold = FALSE) {
  obs <- data[data$draw == 0, ]
  obs <- obs[order(obs$sd), ]
  boot <- data[data$sd == -1, ]
  null <- data[data$sd >= 0 & data$draw > 0, ]
  null <- null[order(null$sd, null$draw), ]
  B <- nrow(boot)
  if (!B || !nrow(obs) || nrow(obs) + B + nrow(null) != nrow(data) ||
      !identical(sort(boot$draw), seq_len(B)) ||
      !identical(null$sd, rep(obs$sd, each = B)) ||
      !identical(null$draw, rep(seq_len(B), nrow(obs)))) {
    stop("Incomplete or duplicated bootstrap draws. Keep failed fits as NA.")
  }
  # The observed free fit is common to every candidate.
  if (any(!is.finite(obs$estimate)) || diff(range(obs$estimate)) > 1e-6) {
    stop("Inconsistent observed unrestricted fit.")
  }
  if (withhold) {
    boot$estimate[!boot$agreed] <- NA_real_
    null$lr[!null$agreed] <- NA_real_
  }
  drmTMB:::drm_group_sd_intervals(
    obs$sd, obs$lr, matrix(null$lr, nrow = B), boot$estimate,
    obs$estimate[1], obs$se_log[1], tol = 1e-6
  )
}

sd_comparison <- function(data) {
  full <- sd_reduce(data)
  strict <- sd_reduce(data, withhold = TRUE)
  p <- full$points
  methods <- names(full$sets)
  stats <- do.call(rbind, lapply(methods, function(m) {
    decision <- p[[m]]
    sensitive <- strict$points[[m]]
    stopifnot(all(is.na(sensitive) | (decision == sensitive & !is.na(decision))))
    data.frame(method = m, zero = decision[1], unresolved = sum(is.na(decision)),
               components = nrow(full$sets[[m]]$definite),
               right_edge = full$sets[[m]]$right_edge,
               span_min = full$sets[[m]]$span[["definite"]],
               span_max = full$sets[[m]]$span[["possible"]],
               extra_unresolved = sum(!is.na(decision) & is.na(sensitive)),
               strict_min = strict$sets[[m]]$span[["definite"]],
               strict_max = strict$sets[[m]]$span[["possible"]])
  }))
  list(points = cbind(p, strict_calibrated = strict$points$calibrated,
                      strict_percentile = strict$points$percentile),
       stats = stats, endpoints = full$endpoints)
}

sd_compare <- function(path) {
  index <- read.csv(path("index"))
  get_fit <- function(key) sd_align(index, read.csv(path(key)))
  r <- get_fit("tmb")
  j <- get_fit("direct")
  bridge <- get_fit("julia")
  checked <- index$sd >= 0
  # Report raw status differences even when all numerical values agree.
  status <- data.frame(tmb = r$converged, direct = as.logical(j$converged),
                       bridge = bridge$converged, boundary = r$boundary,
                       fixed_tmb = r$accepted, fixed_direct = as.logical(j$accepted))
  write.csv(cbind(index, status), path("status"), row.names = FALSE)
  print(with(status, table(tmb, direct, bridge, boundary)))
  print(with(status[checked, ], table(fixed_tmb, fixed_direct)))

  # Each check needs at least one resolved pair. Missing refits are kept
  # in the denominator of the subsequent bounds, never compared as zero.
  check <- function(name, x, y, tol = 1e-6) {
    keep <- is.finite(x) & is.finite(y)
    if (!any(keep)) stop("No comparable pairs for ", name)
    delta <- max(abs(x[keep] - y[keep]))
    message(sprintf("%s: %d/%d paired, max gap %.6g", name, sum(keep), length(x), delta))
    if (delta > tol) stop(name, " exceeded tolerance at pair ", which.max(abs(x - y)))
  }
  check("direct free logLik", r$loglik, j$loglik)
  check("bridge free logLik", r$loglik, bridge$loglik)
  check("constrained logLik", r$constrained[checked], j$constrained[checked])
  lr <- function(fit) 2 * (fit$loglik - fit$constrained)
  check("likelihood ratio", lr(r)[checked], lr(j)[checked])
  inside <- !r$boundary
  check("interior group SD", r$estimate[inside], j$estimate[inside], 1e-4)
  check("bridge interior SD", r$estimate[inside], bridge$estimate[inside], 1e-4)

  agreed <- with(status, tmb & direct & bridge)
  paired <- (agreed | status$boundary) & is.finite(r$loglik) &
    is.finite(j$loglik) & is.finite(bridge$loglik)
  fixed <- status$fixed_tmb & status$fixed_direct &
    is.finite(r$constrained) & is.finite(j$constrained)
  reduce <- function(fit) {
    data <- index
    data$agreed <- agreed
    data$lr <- ifelse(paired & fixed, lr(fit), NA_real_)
    data$estimate <- ifelse(paired, ifelse(r$boundary, 0, fit$estimate), NA_real_)
    data$se_log <- ifelse(r$boundary, NA_real_, fit$se_log)
    by_case <- lapply(split(data, data$seed), sd_comparison)
    list(data = data, points = do.call(rbind, lapply(by_case, "[[", "points")),
         endpoints = unlist(lapply(by_case, "[[", "endpoints")),
         stats = do.call(rbind, lapply(by_case, "[[", "stats")))
  }
  native <- reduce(r)
  direct <- reduce(j)
  stopifnot(identical(native$stats, direct$stats))
  # Exclude only the floating-point LR column, checked draw by draw above.
  cols <- setdiff(names(native$points), "lr")
  stopifnot(identical(native$points[cols], direct$points[cols]))
  stopifnot(identical(is.na(native$endpoints), is.na(direct$endpoints)))
  check("finite interval endpoints", native$endpoints, direct$endpoints, 1e-4)
  observed <- index[index$draw == 0, ]
  stopifnot(identical(observed$sd, direct$points$sd))
  # Archive the Julia values needed to replay every decision without Julia.
  # Each row carries the 39 null LRs or the 39 unrestricted bootstrap SDs.
  blocks <- split(seq_len(nrow(index)), cumsum(index$draw == 0 |
                                               (index$sd == -1 & index$draw == 1)))
  reference <- do.call(rbind, lapply(blocks, function(rows) {
    i <- rows[1]
    pct <- index$sd[i] < 0
    reps <- if (pct) rows else rows[-1]
    stopifnot(identical(index$draw[reps], 1:39))
    values <- if (pct) direct$data$estimate[reps] else direct$data$lr[reps]
    info <- index[i, c("groups", "truth", "seed", "sd")]
    info$loglik <- if (pct) NA_real_ else j$loglik[i]
    info$estimate <- if (pct) NA_real_ else direct$data$estimate[i]
    info$se_log <- if (pct) NA_real_ else direct$data$se_log[i]
    info$constrained <- if (pct) NA_real_ else j$constrained[i]
    info$withheld <- paste(which(!agreed[reps]), collapse = " ")
    cbind(info, as.data.frame(t(setNames(values, paste0("b", seq_along(values))))))
  }))
  write.csv(reference, path("reference"), row.names = FALSE)
  write.csv(cbind(observed[c("groups", "truth", "seed")], direct$points),
            path("points"), row.names = FALSE)
  cases <- unique(index[c("groups", "truth", "seed")])
  summary <- cbind(cases[rep(seq_len(nrow(cases)), each = 4L), ], direct$stats)
  write.csv(summary, path("sets"), row.names = FALSE)
  print(summary, row.names = FALSE)
}
