# See README.md. Run from the top of a checkout with this version installed.
library(drmTMB)
source("tests/testthat/fixtures/w55-sd-parity/paired.R")
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L)
action <- match.arg(args[1], c("prepare", "bridge", "compare"))
dir <- args[2]
path <- function(file) file.path(dir, file)
write_table <- function(x, file) {
  if ("target" %in% names(x)) x$target <- sprintf("%.17g", x$target)
  write.table(x, path(file), sep = "\t", quote = FALSE, row.names = FALSE)
}
dat <- sd_example()
if (action == "prepare") {
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE)
  fit <- sd_fit(dat)
  stopifnot(is_converged(fit))
  estimate <- unname(fit$sdpars$mu["(1 | g)"])
  grid <- sort(c(0, .1, .2, .3, .4, .5, .6, estimate))
  stopifnot(!anyDuplicated(grid))
  rows <- sd_responses(dat, fit, grid, 39L)
  # Use round-trip precision so every engine sees identical numeric inputs.
  lines <- apply(rbind(c(NA, NA, dat$x), rows), 1, function(x) {
    paste(sprintf("%.17g", x), collapse = "\t")
  })
  writeLines(lines, path("responses.tsv"))
}

if (action %in% c("prepare", "bridge")) {
  engine <- if (action == "prepare") "tmb" else "julia"
  rows <- read.delim(path("responses.tsv"), header = FALSE, skip = 1)
  result <- lapply(seq_len(nrow(rows)), function(i) {
    dat$y <- as.numeric(rows[i, -(1:2)])
    target <- rows[i, 1]
    draw <- rows[i, 2]
    start <- proc.time()[3]
    pair <- tryCatch(sd_refit(dat, target, engine), error = function(e) {
      if (draw == 0) stop(e)
      message("SD ", target, " draw ", draw, " failed. ", conditionMessage(e))
      failed <- data.frame(loglik = NA_real_, sd = NA_real_, status = "failed",
                           fixed_loglik = NA_real_, fixed_status = "failed")
      if (engine == "tmb") {
        failed$zero_loglik <- failed$zero_score <- NA_real_
      } else {
        failed$wire <- "failed"
      }
      failed
    })
    data.frame(target, draw, pair, seconds = unname(proc.time()[3] - start))
  })
  write_table(do.call(rbind, result), paste0(engine, ".tsv"))
}

if (action == "compare") {
  r <- read.delim(path("tmb.tsv"))
  j <- read.delim(path("direct.tsv"))
  b <- read.delim(path("julia.tsv"))
  paired <- sd_compare(r, j)
  checked <- sd_compare(r, j, b)
  write_table(checked, "audit.tsv")

  observed <- paired[paired$draw == 0, ]
  grid <- observed$target
  mle <- which(abs(grid - observed$sd[1]) < 1e-7)
  stopifnot(length(mle) == 1L, all(is.finite(observed$lr)),
            max(observed$lr[mle], observed$lr_jl[mle]) < 1e-7,
            isTRUE(all.equal(grid[-mle], (0:6) / 10)),
            identical(sort(unique(paired$draw)), 0:39))

  fit <- sd_fit(dat)
  parm <- "sd:mu:(1 | g)"
  wald <- confint(fit, parm = parm, method = "wald")
  profile <- confint(fit, parm = parm, method = "profile")
  limits <- function(sd, se) sd * exp(qnorm(c(.025, .975)) * se)
  se <- sd_wald_check(fit)
  jwald <- limits(observed$sd_jl[mle], observed$log_sd_se[mle])
  refined <- limits(grid[mle], se[["refined"]])
  stopifnot(max(abs(c(wald$lower, wald$upper) - limits(grid[mle], se[["coarse"]]))) < 1e-5,
            max(abs(refined - jwald)) < 1e-5,
            identical(grid >= profile$lower & grid <= profile$upper,
                      observed$lr_jl <= qchisq(.95, 1)))
  pct <- sd_percentile(paired, grid[mle])
  intervals <- data.frame(
    method = c("Wald", "Wald_refined", "Wald_Julia", "Profile", "Percentile"),
    lower = c(wald$lower, refined[1], jwald[1], profile$lower, pct[1]),
    upper = c(wald$upper, refined[2], jwald[2], profile$upper, pct[2])
  )
  write_table(intervals, "intervals.tsv")

  # Report a set of tested points. The grid does not identify continuous endpoints.
  tests <- sd_invert(paired)
  direct <- sd_invert(transform(paired, lr = lr_jl))
  sensitivity <- sd_invert(checked)
  stopifnot(identical(tests, direct))
  comparison <- data.frame(
    target = grid, lr = observed$lr, wald = grid >= wald$lower & grid <= wald$upper,
    profile = observed$lr <= qchisq(.95, 1),
    percentile = grid >= pct[1] & grid <= pct[2],
    calibrated = tests$include, p_min = tests$lower, p_max = tests$upper,
    unresolved = tests$failed, bridge_unresolved = sensitivity$failed,
    bridge_p_min = sensitivity$lower, bridge_p_max = sensitivity$upper,
    bridge_include = sensitivity$include
  )
  write_table(comparison, "decisions.tsv")
  # Keep a small direct-Julia oracle for routine package checks.
  replay <- j$draw == 0 | (j$target %in% c(0, .1, .6) & j$draw <= 2)
  write_table(j[replay, names(j) != "seconds"], "reference.tsv")
  print(intervals)
  print(comparison)
  print(with(checked, table(status, status_jl, status_bridge)))
  print(sapply(list(tmb = r, direct = j, bridge = b), function(x) {
    c(first_pair_seconds = x$seconds[1], remaining_seconds = sum(x$seconds[-1]))
  }))
}
