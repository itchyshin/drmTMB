# Head-to-head on the same data sets. Errors in the group SD as percent of the truth, capped at +200% unless stated.
f <- function(file, lab) { z <- readRDS(file); r <- merge(z$res, z$cells); r <- r[!grepl("^q_", r$opt), ]; r$raw <- 100 * (r$est - r$sd) / r$sd; r$e <- pmin(r$raw, 200)
  cat("\n====", lab, "\n"); print(aggregate(cbind(missing = is.na(est), nonconv = is.na(conv) | conv != 0, over20 = !is.na(est) & est > 20) ~ opt, r, sum))
  ids <- c("cell", "rep", "K", "G", "p", "sd"); w <- reshape(r[c(ids, "opt", "e")], idvar = ids, timevar = "opt", direction = "wide"); names(w) <- sub("^e\\.", "", names(w)); w <- w[complete.cases(w), ]
  o <- setdiff(names(w), ids); prs <- list(c("p_g15","p_hn"), c("p_g2","p_hn"), c("p_g11","p_hn"), c("p_g15","slopes"), c("all", "slopes"), c("p_hn", "slopes"), c("p_t3", "slopes"), c("p_hn", "s_hn"), c("p_t3", "s_t3")); prs <- prs[vapply(prs, function(p) all(p %in% o), NA)]
  for (S in c("K>2", "K=2")) { x <- w[if (S == "K>2") w$K > 2 else w$K == 2, ]; cl <- aggregate(x[o], x["cell"], mean); rm <- aggregate(x[o]^2, x["cell"], mean)
    cat("\n", S, nrow(x), "data sets,", nrow(cl), "settings\n"); print(round(rbind(bias = colMeans(x[o]), absbias = colMeans(abs(cl[o])), rmse = sqrt(colMeans(x[o]^2)), abs_err = colMeans(abs(x[o]))), 1))
    cat("size of bias by true SD\n"); cs <- aggregate(x[o], x[c("cell","sd")], mean); print(round(aggregate(abs(cs[o]), cs["sd"], mean), 1))
    for (p in prs) { d <- x[[p[1]]]^2 - x[[p[2]]]^2; cat(sprintf("%s vs %s: squared error %.0f (se %.0f); less bias in %d, lower RMSE in %d of %d\n", p[1], p[2], mean(d), sd(d) / sqrt(length(d)), sum(abs(cl[[p[1]]]) < abs(cl[[p[2]]])), sum(rm[[p[1]]] < rm[[p[2]]]), nrow(cl))) } } }
f("outg/first.rds", "first test, Gamma added"); f("outg/tough.rds", "tougher test, Gamma added")
