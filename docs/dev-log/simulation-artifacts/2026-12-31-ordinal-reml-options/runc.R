source("libc.R"); a <- commandArgs(TRUE); nrep <- as.integer(a[1]); cores <- as.integer(a[2]); out <- a[3]
cells <- expand.grid(K = c(2L, 3L, 4L, 6L), G = c(6L, 15L, 40L), m = c(3L, 8L), sd = c(0.25, 1.5, 4), p = c(1L, 4L), shape = c("even", "skew"), stringsAsFactors = FALSE)
cells$cell <- seq_len(nrow(cells)); jobs <- merge(cells, data.frame(rep = seq_len(nrep)))
jobs <- jobs[sample.int(nrow(jobs)), ]
one <- function(i) { j <- jobs[i, ]; set.seed(as.integer(a[4]) + 100000L * j$cell + j$rep); d <- NULL
  for (t in 1:50) { d <- sim(j$G, j$m, j$K, j$sd, j$p, j$shape); if (all(tabulate(d$y + 1L, j$K) > 0)) break }
  o3 <- c("ml", "slopes", "all", "p_hn", "p_t3", "s_hn", "s_t3", if (j$K > 2L && j$rep <= as.integer(a[5])) c("q_slopes", "q_all"))
  do.call(rbind, lapply(o3, function(o) { F <- if (o %in% names(PEN)) list(fitp, fitp1) else if (o %in% names(QOPT)) list(fitq, fitq1) else list(fit, fit1)
    z <- F[[1]](d, o); f <- tryCatch(F[[2]](d, o, fix_sd = j$sd), error = function(e) NULL)
    if (is.null(z)) return(data.frame(j[c("cell", "rep")], opt = o, est = NA, conv = NA, grad = NA, lr = NA, b1 = NA, draws = t))
    data.frame(j[c("cell", "rep")], opt = o, est = z$sd, conv = z$conv, grad = z$grad, lr = if (is.null(f)) NA else 2 * (f$obj - z$obj), b1 = z$beta[1], draws = t) })) }
t0 <- Sys.time(); r <- parallel::mclapply(seq_len(nrow(jobs)), one, mc.cores = cores, mc.preschedule = TRUE)
bad <- vapply(r, inherits, NA, "try-error"); cat("job errors", sum(bad), "\n"); r <- do.call(rbind, r[!bad]); saveRDS(list(cells = cells, res = r), out)
cat("minutes", as.numeric(difftime(Sys.time(), t0, units = "mins")), "rows", nrow(r), "\n")
