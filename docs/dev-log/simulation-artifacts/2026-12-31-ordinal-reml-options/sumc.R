z <- readRDS(commandArgs(TRUE)[1]); r <- merge(z$res, z$cells); options(width = 170)
r$e <- 100 * pmin((r$est - r$sd) / r$sd, 2); r$ok <- r$conv == 0; q <- qchisq(.95, 1)
cat("rows", nrow(r), "NA", sum(is.na(r$est)), "nonconv", sum(!r$ok, na.rm = TRUE), "\n")
A <- function(r) { cl <- aggregate(e ~ opt + cell, r, mean, na.rm = TRUE); o <- unique(r$opt)
  t(sapply(o, function(k) { x <- r[r$opt == k, ]; c(n = nrow(x), bias = mean(x$e, na.rm = TRUE), se = sd(x$e, na.rm = TRUE) / sqrt(nrow(x)), absbias = mean(abs(cl$e[cl$opt == k])), worst = max(abs(cl$e[cl$opt == k])), rmse = sqrt(mean(x$e^2, na.rm = TRUE)), med = median(x$e, na.rm = TRUE), cover = 100 * mean(x$lr <= q, na.rm = TRUE), big = 100 * mean(x$est > 3 * x$sd, na.rm = TRUE)) })) }
r <- r[order(match(r$opt, c("ml", "slopes", "all", "p_hn", "p_exp", "p_t3", "s_hn", "s_t3", "q_slopes", "q_all"))), ]
main <- r[!grepl("^q_", r$opt), ]
cat("\nK>2, all data sets\n"); print(round(A(main[main$K > 2, ]), 1)); cat("\nK=2\n"); print(round(A(main[main$K == 2, ]), 1))
for (v in c("sd")) for (l in sort(unique(main[[v]]))) { cat("\nK>2", v, l, "\n"); print(round(A(main[main$K > 2 & main[[v]] == l, ]), 1)) }
for (g in sort(unique(main$G))) for (p in sort(unique(main$p))) { cat("\nK>2 G", g, "p", p, "\n"); print(round(A(main[main$K > 2 & main$G == g & main$p == p, ]), 1)) }

w <- reshape(main[c("cell","rep","K","sd","opt","e")], idvar = c("cell","rep","K","sd"), timevar = "opt", direction = "wide"); names(w) <- sub("e.", "", names(w), fixed = TRUE)
for (o in intersect(c("p_hn","p_t3"), names(w))) for (b in c("slopes","all")) for (k in 1:2) { i <- if (k == 1) w$K > 2 else w$K == 2; d <- w[[o]][i]^2 - w[[b]][i]^2; cat(o, "vs", b, c("K>2","K=2")[k], "squared error diff", round(mean(d), 1), "se", round(sd(d) / sqrt(sum(i)), 1), "\n") }
cl <- aggregate(e ~ opt + cell + K, main, mean); rm <- aggregate(e ~ opt + cell + K, main, function(x) sqrt(mean(x^2)))
for (o in intersect(c("p_hn","p_t3"), names(w))) for (b in c("slopes","all")) { f <- function(x, k) x$e[x$opt == k & x$K > 2]; cat(o, "vs", b, ": closer in bias", sum(abs(f(cl, o)) < abs(f(cl, b))), ", smaller RMSE", sum(f(rm, o) < f(rm, b)), "of", length(f(cl, o)), "\n") }
