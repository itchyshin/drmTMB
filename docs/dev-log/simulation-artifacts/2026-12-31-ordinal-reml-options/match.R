source("lib.R"); suppressMessages({library(drmTMB); library(glmmTMB)})
set.seed(11); for (K in c(2L, 3L, 5L)) { d <- sim(20, 8, K, 0.8, 2); df <- data.frame(y = factor(d$y, ordered = TRUE), y2 = d$y, x1 = d$X[,1], x2 = d$X[,2], g = factor(d$g))
 r <- sapply(names(OPT), function(o) { z <- fit(d, o); c(sd = z$sd, nll = z$obj) }); cat("K", K, "\n"); print(r, digits = 8)
 for (R in c(FALSE, TRUE)) { f <- drmTMB(bf(y ~ x1 + x2 + (1 | g)), cumulative_logit(), df, REML = R); cat("drmTMB REML", R, exp(f$opt$par[["log_sd_mu"]]), f$opt$objective, "\n")
  h <- suppressWarnings(glmmTMB(if (K == 2) y2 ~ x1 + x2 + (1 | g) else y ~ x1 + x2 + (1 | g), df, family = if (K == 2) binomial() else glmmTMB::ordinal(), REML = R)); cat("glmmTMB REML", R, attr(VarCorr(h)$cond$g, "stddev"), h$fit$objective, "\n") } }
