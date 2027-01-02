# Published check: Maestrini, Hui and Welsh, binary scenario 3 (extra = 10): 50 clusters of 10, intercept and slope variance 0.5, extra predictors vary between clusters. extra = 14 is a sensitivity run.
# Published bias (RMSE): intercept variance ML -0.225 (0.295), REML 0.109 (0.334); slope variance ML -0.069 (0.333), REML 0.085 (0.430).
source("simlib.R"); M <- 50; m <- 10
one <- function(i, extra) { set.seed(7e8 + i); g <- rep(1:M, each = m); x1 <- (rep(1:m, M) - 5) / 4; x2 <- as.numeric(g > 25); E <- matrix(rnorm(M * extra), M)[g, , drop = FALSE]; colnames(E) <- paste0("e", seq_len(extra))
  lp <- .5 + x1 - x2 - .5 * x1 * x2 + rnorm(M, 0, sqrt(.5))[g] + rnorm(M, 0, sqrt(.5))[g] * x1; d <- data.frame(y = rbinom(M * m, 1, plogis(lp)), x1, x2, x3 = x1 * x2, E, g = factor(g))
  fm <- do.call(bf, list(as.formula(paste("y ~ x1 + x2 + x3 +", paste(colnames(E), collapse = " + "), "+ (1 + x1 | g)"))))
  do.call(rbind, lapply(c(FALSE, TRUE), function(r) { f <- tryCatch(suppressWarnings(drmTMB(fm, binomial(), d, REML = r, control = drm_control(se = FALSE))), error = function(e) e)
    if (inherits(f, "error")) return(data.frame(extra, reml = r, v0 = NA, v1 = NA, conv = 0, msg = substr(conditionMessage(f), 1, 100))); s <- f$sdpars$mu; data.frame(extra, reml = r, v0 = s[[1]]^2, v1 = s[[2]]^2, conv = as.numeric(f$opt$convergence == 0), msg = "") })) }
J <- expand.grid(i = 1:500, extra = c(10, 14)); w <- mclapply(seq_len(nrow(J)), function(k) one(J$i[k], J$extra[k]), mc.cores = 20); w <- do.call(rbind, w); saveRDS(w, "maes_g.rds")
print(unique(w$msg)); w <- w[!is.na(w$v0), ]
print(do.call(rbind, by(w, list(w$reml, w$extra), function(z) data.frame(extra = z$extra[1], reml = z$reml[1], n = nrow(z), conv = mean(z$conv), bias_int = mean(z$v0) - .5, rmse_int = sqrt(mean((z$v0 - .5)^2)), bias_slope = mean(z$v1) - .5, rmse_slope = sqrt(mean((z$v1 - .5)^2))))), digits = 3)
