# Run from the checkout with this version of drmTMB installed. See README.md.
library(drmTMB)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 2L, args[1] %in% c("prepare", "compare"))
path <- function(name) file.path(args[2], name)
source("tests/testthat/fixtures/w57-group-sd/cases.R")
new_drmTMB_julia <- getFromNamespace("new_drmTMB_julia", "drmTMB")
profile_sd <- getFromNamespace("drm_group_sd_profile", "drmTMB")
dat <- group_sd_cases()

if (args[1] == "prepare") {
  dir.create(args[2], showWarnings = FALSE, recursive = TRUE)
  responses <- list(dat)
  results <- list()
  for (key in unique(dat$case)) {
    d <- dat[dat$case == key, ]
    fit <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
    group <- match(d$g, unique(d$g))
    n <- nrow(d)
    set.seed(5700L + n)
    z <- matrix(rnorm((n + max(group)) * 19L), n + max(group))
    p <- profile_sd(fit, c(0, .1, .5), innovations = z)
    X <- cbind(1, d$x)
    for (k in seq_len(nrow(p$profile))) {
      target <- p$profile$sd[k]
      y <- drop(X %*% p$mu[k, ]) +
        exp(drop(X %*% p$sigma[k, ])) * z[seq_len(n), ] + target * z[n + group, ]
      for (j in seq_len(ncol(y))) {
        id <- paste(key, k, j, sep = "_")
        responses[[id]] <- data.frame(case = id, g = d$g, x = d$x, y = y[, j])
        results[[id]] <- data.frame(case = id, source = key, target,
                                    observed = p$profile$lr[k], p = p$profile$lower[k],
                                    p$draws[[k]][j, ])
      }
    }
  }
  saveRDS(do.call(rbind, results), path("native.rds"))
  write.table(do.call(rbind, responses), path("cases.tsv"), sep = "\t",
              quote = FALSE, row.names = FALSE)
} else {
  # Join by identifiers. A failed draw must not shift every later comparison.
  r <- readRDS(path("native.rds"))
  julia <- read.delim(path("direct.tsv"))
  data <- read.delim(path("cases.tsv"))
  stopifnot(nrow(r) == 342L, !anyDuplicated(r$case), all(is.na(r$error)),
            identical(unique(data$case), c(unique(dat$case), r$case)),
            setequal(data$case, julia$case), !anyDuplicated(julia[c("case", "target")]))
  index <- function(id, sd) paste(id, sd, sep = "/")
  keys <- index(julia$case, julia$target)
  ref <- julia[match(index(r$case, r$target), keys), ]
  observed <- julia[match(index(r$source, r$target), keys), ]
  stopifnot(identical(ref$case, r$case), identical(observed$case, r$source),
            all(ref$fixed_status %in% c("accepted", "converged")))
  # Replay the original Julia slots through the R constructor. Retain the R
  # status even when the independent variance refit confirms the boundary.
  by_case <- split(data, data$case)
  replay <- lapply(seq_len(nrow(r)), function(i) {
    model <- list(formula = bf(y ~ x + (1 | g), sigma ~ x), data = by_case[[r$case[i]]],
                  call = quote(drmTMB(bf(y ~ x + (1 | g), sigma ~ x), engine = "julia")))
    fit <- replay_group_sd_bridge(ref[i, ], model)
    p <- profile_sd(fit, r$target[i])
    data.frame(lr = p$profile$lr, status = p$source_status, raw = p$engine_status)
  })
  bridge <- do.call(rbind, replay)
  lr <- function(x) {
    value <- 2 * (x$free_ll - x$fixed_ll)
    stopifnot(all(is.finite(value)), all(value >= -2e-7))
    ifelse(value <= 2e-9, 0, value)
  }
  reference <- lr(ref)
  hit <- reference >= lr(observed)
  cell <- index(r$source, r$target)
  tail_p <- (1 + ave(as.integer(hit), cell, FUN = sum)) / 20
  errors <- c(free_ll = max(abs(r$free_ll - ref$free_ll)),
              fixed_ll = max(abs(r$fixed_ll - ref$fixed_ll)),
              native = max(abs(r$lr - reference)),
              replay = max(abs(bridge$lr - reference)),
              observed = max(abs(r$observed - lr(observed))))
  print(errors)
  print(table(Julia = bridge$raw, R = bridge$status))
  stopifnot(all(errors < 1e-6), all(tail_p == r$p), all(bridge$raw == ref$status),
            all((r$sd == 0) == (ref$status == "boundary")),
            length(unique(cell)) == 18L, all(table(cell) == 19L))
  message("342 matched response draws and 18 matched upper-tail counts.")
}
