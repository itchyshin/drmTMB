# Every setting, and likelihood-ratio coverage of the true SD: Rscript detail.R <file.rds> <out.csv>
a <- commandArgs(TRUE); r <- readRDS(a[1]); options(width = 160); r$ok <- r$ok & (r$code == 0 | abs(r$restart_gain) < 1e-3); r$ok[is.na(r$ok)] <- FALSE
r$e <- 100 * (pmin(r$est / r$S, 3) - 1); r$e2 <- r$e^2; r$zero <- 100 * (r$est < 1e-3); r$bad <- 100 * (!r$ok | r$est > 10 * r$S); r$cover <- 100 * (r$lr < qchisq(.95, 1))
k <- c("fam", "M", "m", "S", "p"); s <- aggregate(r[c("e", "e2", "zero", "bad", "cover")], r[c(k, "method")], mean, na.rm = TRUE); s$rmse <- sqrt(s$e2); s$e2 <- NULL
w <- merge(s[s$method == "ML", names(s) != "method"], s[s$method == "REML", names(s) != "method"], by = k, suffixes = c("_ML", "_REML")); names(w) <- sub("^e_", "bias_", names(w)); names(w)[2:5] <- c("groups", "rows", "sd", "slopes")
w$ratio <- w$rmse_REML / w$rmse_ML; v <- vapply(w, is.numeric, NA); w[v] <- lapply(w[v], round, 3); write.csv(w[order(w$fam, w$groups, w$rows, w$sd, w$slopes), ], a[2], row.names = FALSE)
b <- c("fam", "groups", "rows", "sd", "slopes", "bias_ML", "bias_REML", "ratio", "bad_REML"); f <- grepl("^binary|ordinal", w$fam); p <- w[!f, ]; d <- abs(p$bias_REML) - abs(p$bias_ML)
cat("worst ratios, failing models\n"); print(head(w[f, ][order(-w$ratio[f]), b], 20), row.names = FALSE); cat("worst ratios, passing models\n"); print(head(p[order(-p$ratio), b], 8), row.names = FALSE)
cat("largest rise in |bias|, passing models\n"); print(head(p[order(-d), b], 8), row.names = FALSE); cat("share of settings with smaller |bias| under REML:", mean(d < 0), "\n"); cat("coverage of the true SD (%)\n"); print(round(tapply(r$cover, r[c("fam", "method", "M")], mean, na.rm = TRUE), 1))
