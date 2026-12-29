# Rebuild the small shared-grid fixture from the two saved #2095 pilots.
# No fit, draw or convergence flag is replaced. See README.md.
args <- commandArgs(TRUE)
stopifnot(length(args) == 3L)
grid <- c(0, .1, .2, .35, .5, .75, 1.1)
tol <- 1e-8

# The pilots used 39 draws. Thus the equal-tailed 95% empirical percentile
# limits are order statistics 1 and 39. A failed draw can extend either end.
percentile <- function(sd, ok) {
  stopifnot(length(sd) == 39L, length(ok) == 39L, !anyNA(ok),
            all(is.finite(sd[ok])), all(sd[ok] >= 0))
  if (!any(ok)) return(rep(NA, length(grid)))
  inside <- grid >= min(sd[ok]) & grid <= max(sd[ok])
  if (!all(ok)) inside[!inside] <- NA
  inside
}

calibrated_test <- function(observed, draws, valid) {
  stopifnot(length(draws) == 39L, length(valid) == 39L, !anyNA(valid))
  tail <- sum(draws[valid] >= observed - tol)
  p <- (1 + c(tail, tail + sum(!valid))) / (length(draws) + 1)
  if (p[1] > .05) TRUE else if (p[2] <= .05) FALSE else NA
}

# One tie gives p = .05. Two give .075. With the second draw missing
# the 95% decision is unresolved.
ties <- c(2, 2, rep(0, 37))
stopifnot(calibrated_test(2, ties, rep(TRUE, 39)),
          !calibrated_test(2, replace(ties, 2, 0), rep(TRUE, 39)),
          is.na(calibrated_test(2, ties, seq_along(ties) != 2)))

# Invert the constrained tests only at attempted points. Include ties,
# and treat every unresolved refit as a possible tail event.
decisions <- function(d, fit) {
  boot <- d$target == -1
  stopifnot(identical(sort(d$draw[boot]), 1:39))
  pct <- percentile(fit$sd[boot], fit$ok[boot])
  obs <- which(d$draw == 0 & d$target == 0)
  stopifnot(length(obs) == 1L)
  lr <- 2 * (fit$ll - fit$fixed_ll)
  # A boundary observation has an accepted zero-SD fit matching the
  # unrestricted likelihood. Keep the original failed bootstrap flags.
  stopifnot(fit$ok[obs] || (fit$fixed_ok[obs] && abs(lr[obs]) <= tol))
  wald <- profile <- calibrated <- rep(NA, length(grid))
  if (fit$ok[obs] && fit$sd[obs] > 0 &&
      !is.null(fit[["se"]]) && is.finite(fit$se[obs])) {
    wald <- abs(log(grid) - log(fit$sd[obs])) <= qnorm(.975) * fit$se[obs]
  }
  for (i in seq_along(grid)) {
    rows <- which(d$target == grid[i])
    if (!length(rows)) next
    o <- rows[d$draw[rows] == 0]
    b <- rows[d$draw[rows] > 0]
    stopifnot(length(o) == 1L, fit$fixed_ok[o], abs(fit$ll[o] - fit$ll[obs]) <= tol)
    profile[i] <- lr[o] <= qchisq(.95, 1)
    if (!length(b)) next
    stopifnot(identical(sort(d$draw[b]), 1:39))
    valid <- fit$ok[b] & fit$fixed_ok[b]
    calibrated[i] <- calibrated_test(lr[o], lr[b], valid)
  }
  data.frame(sd = grid, calibrated, profile, percentile = pct, wald)
}

read_pilot <- function(path, first) {
  d <- read.csv(file.path(path, "index.csv"))
  stopifnot(!anyDuplicated(d$id), nrow(d) == if (first) 1994 else 1284)
  if (first) {
    d$target <- d$sd
    d$rep <- 3L
  }
  aligned <- function(name) {
    x <- read.csv(file.path(path, paste0(name, ".csv")))
    stopifnot(!anyDuplicated(x$id), setequal(x$id, d$id))
    x[match(d$id, x$id), ]
  }
  input <- aligned("input")
  stopifnot(all(input$groups == d$groups), all(input[[3]] == d$target))
  y <- input[paste0("y", 1:300)]
  read_fit <- function(engine) {
    x <- aligned(engine)
    if (first) {
      x$ll <- x$loglik
      x$sd <- x$estimate
      x$ok <- x$converged
      x$fixed_ok <- x$accepted
      x$fixed_ll <- x$constrained
      x$se <- x$se_log
    }
    stopifnot(all(x$ok %in% 0:1), all(is.finite(x$ll)))
    x$ok <- as.logical(x$ok)
    if (engine != "julia") {
      stopifnot(all(x$fixed_ok[d$target >= 0] %in% 0:1))
      x$fixed_ok <- as.logical(x$fixed_ok)
    }
    if (!first) {
      stopifnot(all(is.finite(x$elapsed)), all(x$elapsed >= 0))
      cat(engine, "first recorded fit (s)", x$elapsed[x$id == 1],
          "median remaining (s)", median(x$elapsed[x$id != 1]), "\n")
    }
    x
  }
  tmb <- read_fit("tmb")
  direct <- read_fit("direct")
  bridge <- read_fit("julia")
  fixed <- d$target >= 0
  mismatch <- which(tmb$ok != direct$ok)
  lr <- function(x) 2 * (x$ll[fixed] - x$fixed_ll[fixed])
  stopifnot(
    identical(d$id[mismatch], if (first) 1273L else integer()),
    all(tmb$ok[mismatch] & !direct$ok[mismatch]),
    identical(direct$ok, bridge$ok),
    all(tmb$fixed_ok[fixed]), all(direct$fixed_ok[fixed]),
    max(abs(tmb$ll - direct$ll), abs(tmb$ll - bridge$ll)) <= tol,
    min(lr(tmb), lr(direct)) >= -tol,
    max(abs(lr(tmb) - lr(direct))) <= tol
  )
  cat(nrow(d), "shared rows,", sum(fixed), "LRs, max absolute LR difference",
      max(abs(lr(tmb) - lr(direct))), "status differences:", length(mismatch), "\n")
  datasets <- split(seq_len(nrow(d)), interaction(d$groups, d$truth, d$rep, drop = TRUE))
  if (first) archived <- read.csv(file.path(path, "points.csv"))
  points <- do.call(rbind, lapply(datasets, function(idx) {
    z <- d[idx, ]
    stopifnot(nrow(unique(y[idx[z$draw == 0], ])) == 1L)
    a <- decisions(z, tmb[idx, ])
    b <- decisions(z, direct[idx, ])
    boot <- idx[z$target == -1]
    # The bridge transported unrestricted fits only. The second direct
    # run did not record Wald standard errors.
    stopifnot(identical(a[1:4], b[1:4]),
              identical(a$percentile, percentile(bridge$sd[boot], bridge$ok[boot])))
    if (first) {
      old <- archived[archived$seed == z$seed[1] & archived$sd %in% grid, ]
      stopifnot(identical(a$wald, b$wald), identical(old$sd, a$sd),
                identical(old$profile, a$profile), identical(old$wald, a$wald),
                identical(old$strict_calibrated, a$calibrated),
                identical(old$strict_percentile, a$percentile))
    }
    elapsed <- if (first) NA_real_ else sum(tmb$elapsed[idx])
    data.frame(groups = z$groups[1], truth = z$truth[1], replicate = z$rep[1],
               elapsed, a)
  }))
  list(points = points, observed = unique(y[d$draw == 0, ]))
}

early <- read_pilot(args[1], TRUE)
late <- read_pilot(args[2], FALSE)
points <- rbind(early$points, late$points)
stopifnot(nrow(points) == 126L, nrow(unique(rbind(early$observed, late$observed))) == 18L)
write.csv(points, file.path(args[3], "points.csv"), row.names = FALSE, quote = FALSE)
