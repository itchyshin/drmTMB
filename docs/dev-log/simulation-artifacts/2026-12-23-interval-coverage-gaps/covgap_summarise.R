# Usage: Rscript covgap_summarise.R <rawdir> <out.csv>. Bands and denominators: the campaign plan.
args <- commandArgs(trailingOnly = TRUE)
files <- list.files(args[1], pattern = "[.]rds$", full.names = TRUE)
d <- do.call(rbind, lapply(files, readRDS))
d$G[is.na(d$G)] <- 0L; d$sd_g[is.na(d$sd_g)] <- 0  # NA keys would drop whole cells from the summary
d$usable <- !is.na(d$lower) & !is.na(d$upper)
d$cover <- d$usable & d$lower <= d$truth & d$truth <= d$upper
d$infinite <- d$usable & (!is.finite(d$lower) | !is.finite(d$upper))
key <- c("cell_id", "gap", "family", "n", "G", "sd_g", "arm", "parm")
k <- interaction(d[key], drop = TRUE, lex.order = TRUE)
s <- do.call(rbind, lapply(split(d, k), function(x) {
  n <- nrow(x); p <- mean(x$cover)
  data.frame(x[1, key], reps = n, coverage = p, mcse = sqrt(p * (1 - p) / n),
    coverage_usable = if (any(x$usable)) mean(x$cover[x$usable]) else NA,
    miss_low = mean(x$usable & x$truth < x$lower), miss_high = mean(x$usable & x$truth > x$upper),
    no_bounds = sum(!x$usable), infinite = mean(x$infinite),
    upper_gt_10x = if (startsWith(x$parm[1], "sd:")) mean(x$usable & x$upper > 10 * x$truth) else NA,
    median_width = median((x$upper - x$lower)[x$usable & !x$infinite]),
    nonconverged = sum(!x$converged), errors = sum(!is.na(x$error)))
}))
s$verdict <- ifelse(s$infinite > 0.05, "uninformative",
  ifelse(s$coverage >= 0.93 & s$coverage <= 0.97, "PASS",
  ifelse(s$coverage < 0.925 | s$coverage > 0.975, "FAIL", "BORDERLINE")))
write.csv(s, args[2], row.names = FALSE)
# timing: seconds per replicate, per cell (each arm's time counted once per call)
calls <- d[!duplicated(d[c("cell_id", "rep", "arm", "secs")]), ]
t1 <- aggregate(secs ~ cell_id + gap + rep, calls, sum)
cat("seconds per replicate (interval calls only), by block:\n")
print(aggregate(secs ~ gap, t1, function(v) c(mean = mean(v), max = max(v))))
cat("\nrows:", nrow(d), " files:", length(files), " rows without bounds:", sum(!d$usable),
    " infinite:", sum(d$infinite), " nonconverged rows:", sum(!d$converged), "\n")
cat("\nno-bounds by arm:\n"); print(table(d$arm, d$usable))
e <- d$error[!is.na(d$error)]; if (length(e)) { cat("\nerrors:\n"); print(head(sort(table(substr(e, 1, 200)), decreasing = TRUE), 6)) }
st <- table(d$arm, d$status, useNA = "no"); cat("\nstatus:\n"); print(st)
