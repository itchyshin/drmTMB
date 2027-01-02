# Independent implementation of the pass rule, written from PLAN.md only.
# Usage: Rscript myrule.R data.rds [out_prefix]
#
# Choices where PLAN.md is silent or ambiguous:
#  a. Error = (estimate - truth) / truth on each scale. Cap k in {3, 10} is applied
#     to the SD error (estimate capped at (1+k)*S); the variance error is computed
#     from that same capped SD.
#  b. Pooled RMSE = sqrt(mean over the 12 settings of the setting MSE).
#  c. Bias passes only if |bias| REML - ML is below 0 with its one-sided upper limit;
#     RMSE passes only if the upper limit of the ratio is <= 1.10. Fail if the
#     opposite one-sided limit is beyond the line. Otherwise undecided.
#  d. Convergence (ok, and SD <= 10*truth) is judged on the point value (>= 0.99).
#  e. A data set with a missing estimate in either method is left out of bias and
#     RMSE for both, counted, and counts as a failed fit.
#  f. A family with more than 1000 data sets per setting is judged at 97.5%.
#  g. "Clearly worse" setting (not defined in PLAN): lower limit of |bias| difference
#     > 0, or lower limit of the RMSE ratio > 1.10, cap 3, per setting.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) >= 1)
prefix <- if (length(args) >= 2) args[2] else NULL
B <- 1000L
set.seed(20261231)
t0 <- proc.time()[[3]]

d <- as.data.frame(readRDS(args[1]))
keep <- c("fam", "cell", "M", "S", "rep", "method", "est", "ok")
stopifnot(all(keep %in% names(d)), all(d$method %in% c("ML", "REML")))
d <- d[keep]
key <- c("fam", "cell", "M", "S", "rep")
ml <- d[d$method == "ML", c(key, "est", "ok")]
re <- d[d$method == "REML", c(key, "est", "ok")]
stopifnot(!anyDuplicated(ml[c("fam", "cell", "rep")]),
          !anyDuplicated(re[c("fam", "cell", "rep")]))
w <- merge(ml, re, by = key, all = TRUE, suffixes = c(".ml", ".re"))
rm(d, ml, re)
w$conv.re <- w$ok.re %in% TRUE & !is.na(w$est.re) & w$est.re <= 10 * w$S

caps <- c(3, 10)
scales <- c("sd", "var")
stats <- expand.grid(stat = c("e.ml", "e.re", "s.ml", "s.re"), cap = caps,
                     scale = scales, stringsAsFactors = FALSE)

one_setting <- function(x) {
  S <- x$S[1]
  use <- !is.na(x$est.ml) & !is.na(x$est.re)
  n <- sum(use)
  X <- matrix(0, n, nrow(stats))
  j <- 0L
  for (sc in scales) for (k in caps) {
    f <- function(est) {
      r <- pmin(est[use] / S, 1 + k)
      if (sc == "sd") r - 1 else r^2 - 1
    }
    a <- f(x$est.ml); b <- f(x$est.re)
    X[, j + 1:4] <- cbind(a, b, a^2, b^2)
    j <- j + 4L
  }
  W <- rmultinom(B, n, rep(1, n))
  storage.mode(W) <- "double"
  list(obs = colMeans(X), boot = crossprod(X, W) / n,   # nstat x B
       n = nrow(x), dropped = sum(!use), conv = sum(x$conv.re))
}

judge <- function(boot_val, line, level, inclusive) {
  lo <- quantile(boot_val, 1 - level, names = FALSE)
  hi <- quantile(boot_val, level, names = FALSE)
  pass <- if (inclusive) hi <= line else hi < line
  list(lo = lo, hi = hi,
       v = if (pass) "pass" else if (lo > line) "fail" else "undecided")
}
combine <- function(v) if (any(v == "fail")) "fail" else
  if (all(v == "pass")) "pass" else "undecided"

parts <- list(); worse <- list(); setting_n <- list()
for (fm in unique(w$fam)) {
  wf <- w[w$fam == fm, ]
  cells <- split(wf, wf$cell)
  res <- lapply(cells, one_setting)
  Mof <- vapply(cells, function(x) x$M[1], 0)
  level <- if (max(vapply(res, `[[`, 0, "n")) > 1000) 0.975 else 0.95
  for (M in sort(unique(Mof))) {
    r <- res[Mof == M]
    nset <- length(r)
    ntot <- sum(vapply(r, `[[`, 0, "n"))
    conv <- sum(vapply(r, `[[`, 0, "conv")) / ntot
    for (sc in scales) for (k in caps) {
      i <- function(s) which(stats$stat == s & stats$cap == k & stats$scale == sc)
      obs <- sapply(r, `[[`, "obs")                       # nstat x nset
      boots <- lapply(r, `[[`, "boot")
      avg <- function(s, f) Reduce(`+`, lapply(boots, function(b) f(b[i(s), ]))) / nset
      bml <- mean(abs(obs[i("e.ml"), ])); bre <- mean(abs(obs[i("e.re"), ]))
      rml <- sqrt(mean(obs[i("s.ml"), ])); rre <- sqrt(mean(obs[i("s.re"), ]))
      bd <- judge(avg("e.re", abs) - avg("e.ml", abs), 0, level, FALSE)
      rr <- judge(sqrt(avg("s.re", identity) / avg("s.ml", identity)), 1.10, level, TRUE)
      vc <- if (conv >= 0.99) "pass" else "fail"
      parts[[length(parts) + 1]] <- data.frame(
        fam = fm, M = M, scale = sc, cap = k, level = level, nset = nset, n = ntot,
        dropped = sum(vapply(r, `[[`, 0, "dropped")),
        bias_ml = 100 * bml, bias_re = 100 * bre,
        bdiff_lo = 100 * bd$lo, bdiff_hi = 100 * bd$hi,
        rmse_ml = 100 * rml, rmse_re = 100 * rre, ratio = rre / rml,
        ratio_lo = rr$lo, ratio_hi = rr$hi, conv_re = conv,
        v_bias = bd$v, v_rmse = rr$v, v_conv = vc,
        verdict = combine(c(bd$v, rr$v, vc)))
    }
  }
  for (cl in names(res)) for (sc in scales) {
    b <- res[[cl]]$boot
    i <- function(s) which(stats$stat == s & stats$cap == 3 & stats$scale == sc)
    bl <- quantile(abs(b[i("e.re"), ]) - abs(b[i("e.ml"), ]), 1 - level, names = FALSE)
    rl <- quantile(sqrt(b[i("s.re"), ] / b[i("s.ml"), ]), 1 - level, names = FALSE)
    if (isTRUE(bl > 0) || isTRUE(rl > 1.10)) {
      x <- cells[[cl]]
      worse[[length(worse) + 1]] <- data.frame(fam = fm, scale = sc, cell = x$cell[1],
        M = x$M[1], S = x$S[1], bias_worse = bl > 0, rmse_worse = rl > 1.10)
    }
  }
  setting_n[[fm]] <- vapply(res, `[[`, 0, "n")
}
parts <- do.call(rbind, parts)
worse <- if (length(worse)) do.call(rbind, worse) else data.frame()
final <- do.call(rbind, lapply(split(parts, list(parts$fam, parts$scale), drop = TRUE),
  function(p) data.frame(fam = p$fam[1], scale = p$scale[1], level = p$level[1],
    verdict = combine(p$verdict),
    nworse = if (nrow(worse)) sum(worse$fam == p$fam[1] & worse$scale == p$scale[1]) else 0L)))
final <- final[order(final$scale, final$fam), ]

options(width = 200)
cat("Data sets per setting (min, max):", range(unlist(setting_n)),
    " settings per family:", range(lengths(setting_n)), "\n")
show <- parts
num <- vapply(show, is.double, TRUE)
show[num] <- lapply(show[num], signif, 4)
for (sc in scales) {
  cat("\n===== scale:", sc, "=====\n")
  print(show[show$scale == sc, setdiff(names(show), c("scale", "nset"))], row.names = FALSE)
}
cat("\n===== family verdicts =====\n"); print(final, row.names = FALSE)
cat("\nTally:\n"); print(table(final$scale, final$verdict))
if (!is.null(prefix)) {
  write.csv(parts, paste0(prefix, "-parts.csv"), row.names = FALSE)
  write.csv(final, paste0(prefix, "-final.csv"), row.names = FALSE)
  write.csv(worse, paste0(prefix, "-worse.csv"), row.names = FALSE)
}
cat("\nSeconds:", round(proc.time()[[3]] - t0, 1), "\n")
