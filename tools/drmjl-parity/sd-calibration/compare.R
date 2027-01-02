# Replay complete matched refits through the fixed-budget decision rules.
source("R/sd-calibration.R")
out <- commandArgs(TRUE)
stopifnot(length(out) == 1L)
read_bank <- function(name) read.csv(file.path(out, paste0(name, ".csv")))
save_bank <- function(x, name) {
  write.csv(x, file.path(out, paste0(name, ".csv")), row.names = FALSE, quote = FALSE)
}
key <- read_bank("index")
input <- read_bank("input")
tmb <- read_bank("tmb")
direct <- read_bank("direct")
bridge <- read_bank("julia")
stopifnot(identical(key$id, seq_len(nrow(key))), identical(key$id, input$id),
          identical(key$target, input$target), identical(key$groups, input$groups),
          !anyDuplicated(key[c("groups", "truth", "rep", "target", "draw")]))
for (fit in list(tmb, direct, bridge)) {
  stopifnot(identical(key$id, fit$id), all(fit$ok %in% 0:1))
  print(c(first = fit$elapsed[1], warm_median = median(fit$elapsed[-1]),
          total = sum(fit$elapsed), nonconverged = sum(!fit$ok)))
}
# Missing or materially better constrained fits stay unresolved in all
# engines. Do not let a complete-case join hide a disagreement.
check <- function(a, b, label) {
  good <- is.finite(a) & is.finite(b)
  stopifnot(any(good))
  gap <- max(abs(a[good] - b[good]))
  message(label, ": ", sum(good), " pairs, maximum difference ", signif(gap, 5))
  if (gap > 1e-6) stop("Inspect ", label, " at row ", which.max(abs(a - b)))
}
check(tmb$ll, direct$ll, "free TMB/direct")
check(tmb$ll, bridge$ll, "free TMB/bridge")
check(tmb$fixed_ll, direct$fixed_ll, "fixed TMB/direct")
print(table(tmb = tmb$ok, direct = direct$ok, bridge = bridge$ok))
print(table(tmb_fixed = tmb$fixed_ok, direct_fixed = direct$fixed_ok))
stopifnot(identical(tmb$ok, direct$ok), identical(tmb$ok, bridge$ok),
          identical(tmb$fixed_ok, direct$fixed_ok))
lr <- drm_sd_lr(tmb$ll, tmb$fixed_ll)
jl_lr <- drm_sd_lr(direct$ll, direct$fixed_ll)
check(lr, jl_lr, "likelihood ratios")
stopifnot(all(key$draw[key$optimum] == 0L),
          all(lr[key$optimum] <= 1e-6), all(jl_lr[key$optimum] <= 1e-6))
# Keep the public verdict and a separate numerical sensitivity analysis.
# A tiny positive SD alone does not justify replacing an estimate by zero.
public <- tmb$ok == 1 & direct$ok == 1 & bridge$ok == 1
boundary <- vapply(key$id, function(i) {
  n <- 10L * key$groups[i]
  y <- as.numeric(input[i, 3 + seq_len(n)])
  estimates <- c(tmb$sd[i], direct$sd[i], bridge$sd[i])
  if (!all(is.finite(estimates)) || max(estimates) > 1e-4 * sd(y)) return(FALSE)
  zero <- drm_sd_zero_fit(y)
  ll <- c(tmb$ll[i], direct$ll[i], bridge$ll[i])
  !is.null(zero) && zero$score <= 0 && all(is.finite(ll)) &&
    max(abs(ll - zero$ll)) <= 1e-7
}, logical(1))
print(table(public, boundary))
save_bank(data.frame(key, tmb = tmb$ok, direct = direct$ok, bridge = bridge$ok,
                     optimizer = direct$optimizer_ok, boundary,
                     tmb_fixed = tmb$fixed_ok, direct_fixed = direct$fixed_ok,
                     lr, jl_lr), "status")
estimates <- tmb$sd
estimates[boundary] <- 0
check(estimates[!boundary], direct$sd[!boundary], "interior group SD")
check(estimates[!boundary], bridge$sd[!boundary], "interior bridge SD")
valid <- tmb$fixed_ok == 1 & direct$fixed_ok == 1 & is.finite(lr) & is.finite(jl_lr)
lr[!valid] <- jl_lr[!valid] <- NA_real_

# The percentile bank is shared by both targets. Strict mode withholds
# every public refusal, including independently verified boundary fits.
rows <- inputs <- list()
for (ids in split(key$id, interaction(key$groups, key$truth, key$rep))) {
  stopifnot(sum(key$optimum[ids]) == 1L)
  truth <- key$truth[ids[1]]
  targets <- unique(c(0, truth))
  boot <- ids[key$target[ids] < 0]
  B <- length(boot)
  stopifnot(B > 0, identical(key$draw[boot], seq_len(B)))
  for (strict in c(FALSE, TRUE)) {
    common <- public | (!strict & boundary)
    sd_draw <- estimates
    sd_draw[!common] <- NA_real_
    percentile <- drm_sd_percentile(targets, B, function(i) sd_draw[boot[i]])
    # Independent all-draw order statistics, including failures as extremes.
    limits <- function(fill) {
      x <- sd_draw[boot]
      quantile(replace(x, is.na(x), fill), c(.025, .975), names = FALSE, type = 1)
    }
    lo <- limits(0)
    hi <- limits(Inf)
    full <- ifelse(targets >= hi[1] & targets <= lo[2], TRUE,
                   ifelse(targets < lo[1] | targets > hi[2], FALSE, NA))
    stopifnot(identical(percentile$include, full))
    for (s in targets) {
      block <- ids[key$target[ids] == s]
      stopifnot(identical(key$draw[block], 0:B))
      j <- block[1]
      wald <- NA
      if (common[j] && is.finite(tmb$se[j]) && tmb$sd[j] > 0 &&
          !any(key$optimum[ids] & key$target[ids] == 0)) {
        ci <- exp(log(tmb$sd[j]) + c(-1, 1) * qnorm(.975) * tmb$se[j])
        if (all(is.finite(ci)) && ci[1] > 0) wald <- s >= ci[1] && s <= ci[2]
      }
      x <- lr[block]
      y <- jl_lr[block]
      x[!common[block]] <- y[!common[block]] <- NA_real_
      a <- drm_sd_calibrate(x[1], B, function(i) x[i + 1L])
      # All-draw check, independent of the early stopping rule.
      if (is.finite(x[1])) {
        hits <- sum(x[-1] >= x[1] - 1e-6, na.rm = TRUE)
        p <- if (x[1] <= 1e-6) c(1, 1) else
          (1 + hits + c(0, sum(is.na(x[-1])))) / (B + 1)
        final <- if (p[1] > .05) TRUE else if (p[2] <= .05) FALSE else NA
        stopifnot(identical(a$include, final), a$bounds[1] <= p[1], a$bounds[2] >= p[2])
      }
      id <- length(rows) + 1L
      rows[[id]] <- data.frame(
        id, key[j, c("groups", "truth", "rep", "target")], strict, wald,
        profile = x[1] <= qchisq(.95, 1),
        percentile = if (common[j]) percentile$include[targets == s] else NA,
        calibrated = a$include, used = a$used, failed = a$failed, B,
        percentile_used = percentile$used
      )
      inputs[[id]] <- c(id, y)
    }
  }
}
points <- do.call(rbind, rows)
save_bank(points, "points")
bank <- do.call(rbind, inputs)
colnames(bank) <- c("id", "observed", paste0("lr", seq_len(ncol(bank) - 2L)))
save_bank(bank, "ratios")
project <- Sys.getenv("DRMODELS_JL_PATH")
stopifnot(dir.exists(project))
status <- system2("julia", c(
  shQuote(paste0("--project=", project)), "tools/drmjl-parity/sd-calibration/direct.jl",
  "--decisions", shQuote(file.path(out, "ratios.csv")),
  shQuote(file.path(out, "decisions.csv"))
))
stopifnot(status == 0)
decisions <- read_bank("decisions")
stopifnot(identical(decisions$id, points$id),
          identical(decisions$decision_draw, points$used),
          identical(as.logical(decisions$include), points$calibrated))
save_bank(data.frame(points[c("groups", "truth", "rep", "target", "strict")],
                     decisions, bank[, -1]), "reference")
# One row per independent dataset and question, even when truth is zero.
primary <- subset(points, !strict)
early <- read_bank("early")
stopifnot(identical(names(early), c("groups", "truth", "rep", "target",
                                    "calibrated", "used", "percentile", "percentile_used")))
for (field in names(early)) stopifnot(identical(early[[field]], primary[[field]]))
print(aggregate(cbind(B, percentile_used) ~ strict, subset(points, target == 0), sum))
methods <- c("wald", "profile", "percentile", "calibrated")
paired <- list()
for (q in c("truth", "zero")) {
  data <- primary[primary$target == if (q == "truth") primary$truth else 0, ]
  for (cell in split(data, interaction(data$groups, data$truth))) {
    for (method in methods) {
      x <- cell[[method]]
      stats <- drm_sd_paired(x, cell$profile)
      paired[[length(paired) + 1L]] <- data.frame(
        cell[1, c("groups", "truth")], question = q, method,
        available = sum(!is.na(x)), included = sum(x, na.rm = TRUE),
        pairs = stats$available, attempts = stats$attempted, difference = stats$estimate,
        mcse = stats$mcse, lower = stats$lower, upper = stats$upper
      )
    }
  }
}
save_bank(do.call(rbind, paired), "paired")
print(aggregate(cbind(B, used, failed) ~ strict, points, sum))
print(with(points, table(strict, calibrated, useNA = "always")))
