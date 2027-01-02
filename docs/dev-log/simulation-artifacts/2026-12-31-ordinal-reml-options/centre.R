# The same model with a shifted predictor or another reference level must give the same group SD.
source("lib.R"); suppressMessages({library(drmTMB); library(glmmTMB)}); set.seed(5)
G <- 12; m <- 8; g <- rep(1:G, each = m); yr <- rep(sample(0:9, G, TRUE), each = m); tr <- factor(rep(rep(c("a", "b", "c"), length.out = G), each = m))
eta <- 0.15 * yr + c(0, .5, -.5)[tr] + rnorm(G, 0, .8)[g]; y <- findInterval(eta + rlogis(G * m), c(-.5, .7, 2)); df <- data.frame(y = factor(y, ordered = TRUE), yr, yr2 = yr + 2015, tr, tr2 = relevel(tr, "c"), g = factor(g))
one <- function(f, X) { d <- list(y = as.integer(y), X = X[, -1, drop = FALSE], g = g - 1L, G = G, K = 4L)
  h <- suppressWarnings(tryCatch(glmmTMB(f, df, family = glmmTMB::ordinal(), REML = TRUE), error = function(e) NULL)); r <- suppressWarnings(tryCatch(drmTMB(bf(f), cumulative_logit(), df, REML = TRUE), error = function(e) NULL))
  c(glmmTMB = if (is.null(h)) NA else unname(attr(VarCorr(h)$cond$g, "stddev")), glmm_conv = if (is.null(h)) NA else h$fit$convergence, slopes = fit(d, "slopes")$sd, intercept = fit(d, "intercept")$sd, all = fit(d, "all")$sd, drmTMB = if (is.null(r)) NA else unname(exp(r$opt$par[["log_sd_mu"]])), ml = fit(d, "ml")$sd) }
print(rbind(base = one(y ~ yr + tr + (1 | g), model.matrix(~ yr + tr)), minus10 = { df$yr3 <- yr - 10; one(y ~ yr3 + tr + (1 | g), model.matrix(~ df$yr3 + tr)) }, year2015 = one(y ~ yr2 + tr + (1 | g), model.matrix(~ df$yr2 + tr)), reference_c = one(y ~ yr + tr2 + (1 | g), model.matrix(~ yr + df$tr2))), digits = 4)
