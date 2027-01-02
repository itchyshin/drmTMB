# Paired comparison of the options on the same data sets, K = 3 and 5; relative errors capped at +200%.
z <- readRDS("out/full.rds"); r <- merge(z$res, z$cells); r <- r[r$K > 2, ]
r$e <- 100 * pmin((r$est - r$sd) / r$sd, 2); r$key <- paste(r$cell, r$rep)
w <- function(v) { x <- reshape(r[c("key", "opt", v)], idvar = "key", timevar = "opt", direction = "wide"); names(x) <- sub(paste0(v, "."), "", names(x), fixed = TRUE); x[order(x$key), ] }
E <- w("e"); L <- w("lr"); info <- r[r$opt == "ml", ]; info <- info[order(info$key), ]; stopifnot(identical(info$key, E$key))
q <- qchisq(.95, 1); se <- function(x) sd(x) / sqrt(length(x)); o <- c("ml", "slopes", "intercept", "all", "cuts"); options(width = 160)
tab <- function(i, lab) data.frame(set = lab, n = sum(i), option = o, bias = sapply(o, function(k) mean(E[i, k])), se = sapply(o, function(k) se(E[i, k])),
  rmse = sapply(o, function(k) sqrt(mean(E[i, k]^2))), cover = sapply(o, function(k) 100 * mean(L[i, k] <= q)),
  low = sapply(o, function(k) 100 * mean(L[i, k] > q & E[i, k] < 0)), high = sapply(o, function(k) 100 * mean(L[i, k] > q & E[i, k] > 0)), row.names = NULL)
G <- info$G; p <- info$p; a <- do.call(rbind, c(list(tab(rep(TRUE, nrow(E)), "all")), lapply(split(expand.grid(G = c(10, 25), p = c(1, 5)), 1:4), function(k) tab(G == k$G & p == k$p, paste0("G", k$G, " p", k$p)))))
print(format(a, digits = 3), row.names = FALSE); write.csv(a, "paired.csv", row.names = FALSE)
for (v in list(c("intercept", "slopes"), c("all", "intercept"), c("cuts", "all"))) for (g in c(10, 25)) { i <- G == g; d <- E[i, v[1]] - E[i, v[2]]; s <- E[i, v[1]]^2 - E[i, v[2]]^2; cat(v[1], "-", v[2], "G", g, ": bias diff", round(mean(d), 2), "se", round(se(d), 3), "; sq err diff", round(mean(s), 1), "se", round(se(s), 1), "\n") }
