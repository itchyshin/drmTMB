# Run from the repository root. See README.md for the commands.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 2L)
mode <- match.arg(args[1], c("prepare", "tmb", "julia", "reference", "replay"))
out <- args[2]
source("R/balanced-sd.R")

cases <- expand.grid(groups = c(10, 30), truth = c(0, .1, .5))
cases$seed <- 202612290L + seq_len(nrow(cases))
responses <- lapply(seq_len(nrow(cases)), function(i) {
  set.seed(cases$seed[i])
  groups <- cases$groups[i]
  x <- rep(seq(-1, 1, length.out = 10), groups)
  u <- stats::rnorm(groups, sd = cases$truth[i])
  .5 * x + rep(u, each = 10) + stats::rnorm(length(x), sd = exp(.3 * x))
})
responses[[7]] <- c(1, .5, 1, 1, 3.5, -1, -1, -4.5, 1, -1, .5, -1)
size <- c(rep(10L, 6), 3L)
if (mode == "prepare") {
  rows <- vapply(seq_along(responses), function(i) {
    paste(c(i, size[i], sprintf("%.17g", responses[[i]])), collapse = ",")
  }, character(1))
  writeLines(rows, file.path(out, "responses.csv"))
}

if (mode %in% c("tmb", "julia")) {
  library(drmTMB)
  results <- lapply(seq_along(responses), function(i) {
    y <- responses[[i]]
    m <- size[i]
    x <- rep(seq(-1, 1, length.out = m), length.out = length(y))
    g <- factor(rep(seq_len(length(y) / m), each = m))
    data <- data.frame(y, x, g)
    free <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = data, engine = mode)
    null <- drmTMB(bf(y ~ x, sigma ~ x), data = data, engine = mode)
    data.frame(id = i, free = as.numeric(logLik(free)),
               estimate = unname(free$sdpars$mu[[1]]),
               converged = convergence_status(free),
               null = as.numeric(logLik(null)),
               null_converged = convergence_status(null))
  })
  write.csv(do.call(rbind, results), file.path(out, paste0(mode, ".csv")),
            row.names = FALSE)
}

if (mode == "reference") {
  rows <- lapply(c("tmb", "direct", "julia"), function(engine) {
    data <- read.csv(file.path(out, paste0(engine, ".csv")))
    stopifnot(identical(data$id, seq_along(responses)))
    if (engine == "direct") {
      for (key in c("converged", "null_converged")) {
        stopifnot(all(data[[key]] %in% 0:1))
        data[[key]] <- c("not_converged", "converged")[1L + data[[key]]]
      }
    }
    data.frame(engine, data)
  })
  reference <- do.call(rbind, rows)
  for (i in seq_along(responses)) {
    y <- responses[[i]]
    m <- size[i]
    r <- reference[reference$id == i, ]
    fit <- drm_balanced_sd_refit(
      y, rep(seq(-1, 1, length.out = m), length.out = length(y)),
      rep(seq_len(length(y) / m), each = m),
      data.frame(loglik = r$free, converged = r$converged == "converged"),
      sd = 0, fixed = data.frame(loglik = r$null, converged = r$null_converged == "converged")
    )
    stopifnot(fit$status != "unresolved")
    cat(sprintf("case %d  %s  SD %.8f  LR(0) %.8f\n", i, fit$status, fit$sd, fit$lr))
  }
  write.csv(reference, file.path(out, "reference.csv"), row.names = FALSE)
}

# Optional replay of the matched response matrices from #2278. An id binds
# one response vector to three free and (except for percentile draws) two
# constrained fits. Keep the original flags alongside the independent check.
if (mode == "replay") {
  stopifnot(length(args) == 3L)
  read_table <- function(name) read.csv(file.path(args[3], paste0(name, ".csv")))
  index <- read_table("index")
  stopifnot(nrow(index) == 1994L, !anyNA(index), !anyDuplicated(index$id),
            !anyDuplicated(index[c("seed", "sd", "draw")]))
  matched <- function(name) {
    z <- read_table(name)
    stopifnot(!anyDuplicated(z$id), setequal(index$id, z$id))
    z[match(index$id, z$id), ]
  }
  input <- matched("input")
  tmb <- matched("tmb")
  direct <- matched("direct")
  bridge <- matched("julia")
  stopifnot(identical(index$groups, input$groups), identical(index$sd, input$sd),
            all(index$groups %in% c(10, 30)), all(index$sd >= 0 | index$sd == -1))
  flags <- function(z) {
    stopifnot(all(is.na(z) | z %in% c(0, 1)))
    as.logical(z)
  }
  values <- as.matrix(input[paste0("y", seq_len(10 * max(index$groups)))])
  results <- lapply(seq_len(nrow(index)), function(i) {
    groups <- index$groups[i]
    y <- values[i, seq_len(10 * groups)]
    x <- rep(seq(-1, 1, length.out = 10), groups)
    g <- rep(seq_len(groups), each = 10)
    free <- data.frame(
      loglik = c(tmb$loglik[i], direct$loglik[i], bridge$loglik[i]),
      converged = flags(c(tmb$converged[i], direct$converged[i], bridge$converged[i]))
    )
    sd <- fixed <- NULL
    if (index$sd[i] >= 0) {
      sd <- index$sd[i]
      fixed <- data.frame(
        loglik = c(tmb$constrained[i], direct$constrained[i]),
        converged = flags(c(tmb$accepted[i], direct$accepted[i]))
      )
    }
    fit <- drm_balanced_sd_refit(y, x, g, free, sd, fixed)
    flags_fixed <- if (is.null(fixed)) c(NA, NA) else fixed$converged
    data.frame(tmb = free$converged[1], direct = free$converged[2],
               bridge = free$converged[3], tmb_fixed = flags_fixed[1],
               direct_fixed = flags_fixed[2], status = fit$status,
               estimate = fit$sd, lr = fit$lr)
  })
  rows <- cbind(index, do.call(rbind, results))
  write.csv(rows, file.path(out, "refits.csv"), row.names = FALSE)
  print(with(rows, table(status, draw == 0)))
  if (any(rows$status == "unresolved")) {
    stop("Review unresolved cases in refits.csv before counting tails.")
  }
  observed <- rows[rows$draw == 0, ]
  # Count ties in the upper tail. At a zero observed statistic every
  # possible refit counts. The extra one includes the observed statistic.
  observed$p <- vapply(seq_len(nrow(observed)), function(i) {
    keep <- rows$seed == observed$seed[i] & rows$sd == observed$sd[i] & rows$draw > 0
    stopifnot(identical(sort(rows$draw[keep]), 1:39))
    if (observed$lr[i] <= 1e-6) return(1)
    (1 + sum(rows$lr[keep] >= observed$lr[i] - 1e-6)) / (1 + sum(keep))
  }, numeric(1))
  points <- read_table("points")
  stopifnot(!anyDuplicated(points[c("seed", "sd")]))
  pairs <- merge(observed, points, by = c("seed", "sd"))
  stopifnot(nrow(pairs) == 44L, nrow(pairs) == nrow(points),
            nrow(pairs) == nrow(observed), max(abs(pairs$lr.x - pairs$lr.y)) < 1e-6,
            all(pairs$p == pairs$p_min), all(pairs$p == pairs$p_max))
  print(table(strict = pairs$strict_calibrated, verified = pairs$p > .05, useNA = "ifany"))
}
