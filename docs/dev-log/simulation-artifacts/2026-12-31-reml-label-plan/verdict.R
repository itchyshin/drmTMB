# Applies the pass rule. Caps: 3 and 10 times the true SD (200%, 900%); 800% on the variance is the same 3 times. Rscript verdict.R <file.rds> [one-sided level, .95; .975 after a top-up]
a <- commandArgs(TRUE); r <- readRDS(a[1]); z <- qnorm(if (length(a) > 1) as.numeric(a[2]) else .95); options(width = 220)
n0 <- sum(r$ok); r$ok <- r$ok & (r$code == 0 | abs(r$restart_gain) < 1e-3); r$ok[is.na(r$ok)] <- FALSE; cat("zero-SD fits now counted as failed:", n0 - sum(r$ok), "\n")
r$run <- !is.na(r$est) & r$est > 10 * r$S; r$good <- r$ok & !r$run
wide <- function(v) { m <- r[r$method == "ML", ]; q <- r[r$method == "REML", ]; k <- c("fam", "cell", "rep"); o <- merge(m[c(k, "M", v)], q[c(k, v)], by = k, suffixes = c("_M", "_R")); o[order(o$fam, o$cell, o$rep), ] }
tri <- function(lo, hi, cut) if (hi < cut) "pass" else if (lo > cut) "FAIL" else "undecided"
rule <- function(x, cap, pow) { eM <- pmin(100 * ((x$est_M / x$S)^pow - 1), cap); eR <- pmin(100 * ((x$est_R / x$S)^pow - 1), cap); k <- is.finite(eM) & is.finite(eR); eM <- eM[k]; eR <- eR[k]; g <- factor(x$cell[k]); C <- nlevels(g); sg <- function(e) sign(tapply(e, g, mean))[g]
  b <- function(v) mean(abs(tapply(v, g, mean))); se <- function(v) sqrt(sum(tapply(v, g, function(u) var(u) / length(u)))) / C; d <- sg(eR) * eR - sg(eM) * eM; ms <- function(e) mean(tapply(e^2, g, mean))
  A <- ms(eR); B <- ms(eM); lr <- .5 * log(A / B); sl <- .5 * se(eR^2 / A - eM^2 / B); db <- b(eR) - b(eM); sb <- se(d)
  ratio <- sqrt(tapply(eR^2, g, mean) / tapply(eM^2, g, mean)); sc <- tapply(seq_along(g), g, function(i) .5 * sd(eR[i]^2 / mean(eR[i]^2) - eM[i]^2 / mean(eM[i]^2)) / sqrt(length(i)))
  data.frame(bias_ML = b(eM), bias_RE = b(eR), rmse = exp(lr), bias = tri(db - z * sb, db + z * sb, 0), RMSE = tri(lr - z * sl, lr + z * sl, log(1.1)), worse = sum(log(ratio) - z * sc > log(1.1))) }
all3 <- function(v) if (any(v == "FAIL")) "FAIL" else if (any(v == "undecided")) "undecided" else "pass"
x <- wide(c("est", "good", "S", "run")); x$S <- x$S_M; out <- do.call(rbind, lapply(unique(r$fam), function(f) do.call(rbind, lapply(c(10, 25), function(M) { y <- x[x$fam == f & x$M == M, ]; n <- nrow(y); s <- sum(y$good_R)
  ci <- c(if (s == 0) 0 else qbeta(1 - pnorm(z), s, n - s + 1), if (s == n) 1 else qbeta(pnorm(z), s + 1, n - s)); sd2 <- rule(y, 200, 1); sd9 <- rule(y, 900, 1); v2 <- rule(y, 800, 2)
  data.frame(fam = f, M, conv_RE = 100 * s / n, runaway = sum(y$run_R), bias_ML = sd2$bias_ML, bias_RE = sd2$bias_RE, rmse = sd2$rmse, rmse_cap9 = sd9$rmse, rmse_var = v2$rmse, worse = sd2$worse, conv = tri(-ci[2], -ci[1], -.99), SD = all3(c(sd2$bias, sd2$RMSE, sd9$bias, sd9$RMSE)), var = all3(c(v2$bias, v2$RMSE))) }))))
num <- vapply(out, is.numeric, NA); out[num] <- lapply(out[num], round, 2); print(out, row.names = FALSE)
cat("\nLabel by family (10 and 25 groups both needed)\n"); print(do.call(rbind, lapply(unique(out$fam), function(f) { y <- out[out$fam == f, ]; data.frame(fam = f, SD_scale = all3(c(y$conv, y$SD)), variance_scale = all3(c(y$conv, y$var)), settings_clearly_worse = sum(y$worse)) })), row.names = FALSE)
cat("\nharness errors", sum(grepl("^HARNESS", r$msg)), " fit errors", sum(is.na(r$est)), " lr missing", sum(is.na(r$lr) & r$ok), " zero SD rescued", sum(r$ok & r$code != 0, na.rm = TRUE), "\n"); print(round(100 * tapply(r$lr < qchisq(.95, 1), r[c("method", "M")], mean, na.rm = TRUE), 1))
