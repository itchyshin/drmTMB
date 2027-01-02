.libPaths(c("/home/snakagaw/hsq_work/drm-aireml-suite/live0/lib", .libPaths()))
suppressMessages({library(drmTMB); library(glmmTMB); library(parallel)})
ns <- asNamespace("drmTMB")
patch <- function(fn, subs) { f <- get(fn, ns); tx <- paste(deparse(f, width.cutoff = 500L), collapse = "\n")
  for (s in subs) { n <- lengths(regmatches(tx, gregexpr(s[1], tx, fixed = TRUE))); if (n != 1L) stop(fn, ": found ", n, " of ", s[1]); tx <- sub(s[1], s[2], tx, fixed = TRUE) }
  g <- eval(parse(text = tx), ns); environment(g) <- ns; unlockBinding(fn, ns); assign(fn, g, ns) }
patch("drmTMB", list(c('!family_type %in% c("gaussian", "biv_gaussian", "binomial")', "FALSE")))
patch("drm_validate_reml_spec", list(c('!spec$model_type %in% c("gaussian", "binomial")', "FALSE"), c('identical(spec$model_type, "binomial")', "FALSE")))
drmTMB <- get("drmTMB", ns)
patch("drm_apply_estimator_spec", list(c('spec$tmb_random_names <- c(spec$random_names, mean_fixed, scale_fixed)', 'if (identical(spec$model_type, "cumulative_logit")) mean_fixed <- c(mean_fixed, "theta_ord"); spec$tmb_random_names <- c(spec$random_names, mean_fixed, scale_fixed)')))
drmTMB <- get("drmTMB", ns); RNGkind("L'Ecuyer-CMRG")
k <- 10; S <- .6; R <- 200; tr <- 8L; p4 <- c("x1","x2","x3","b1","b2")
# two of the five slopes are group-level covariates, where REML should matter most
gen <- function(M, fam) { N <- M * k; g <- factor(rep(seq_len(M), each = k)); X <- matrix(rnorm(3 * N), N); B <- matrix(rnorm(2 * M), M)[as.integer(g), ]
  u <- rnorm(M, 0, S)[g]; lp <- .3 * X[, 1] + .2 * B[, 1] + u; mu <- exp(1 + lp); p <- plogis(lp)
  pos <- function(r) { z <- r(); while (any(i <- z == 0)) z[i] <- r()[i]; z }
  y <- switch(fam, gaussian = 1 + lp + rnorm(N), poisson = rpois(N, mu), nbinom2 = rnbinom(N, mu = mu, size = 2.5), gamma = rgamma(N, 4, 4 / mu),
    beta = pmin(pmax(rbeta(N, p * 8, (1 - p) * 8), 1e-6), 1 - 1e-6), beta_binomial = rbinom(N, tr, rbeta(N, p * 6, (1 - p) * 6)), lognormal = exp(1 + lp + rnorm(N, 0, .7)),
    student = 1 + lp + .7 * rt(N, 5), binary = rbinom(N, 1, p), binomial8 = rbinom(N, tr, p), truncated_nbinom2 = pos(function() rnbinom(N, mu = mu, size = 2.5)),
    tweedie = { n <- rpois(N, mu^.5 * 1.5); ifelse(n == 0, 0, rgamma(N, pmax(n, 1), 1 / (mu^.5 / 1.5))) },
    ordinal = cut(lp + rlogis(N), c(-Inf, -1, 0, 1, Inf), ordered_result = TRUE), zi_poisson = rpois(N, mu) * rbinom(N, 1, .75))
  data.frame(y, f = tr - if (is.numeric(y)) y else 0, x1 = X[, 1], x2 = X[, 2], x3 = X[, 3], b1 = B[, 1], b2 = B[, 2], g) }
fs <- bf(y ~ x1 + x2 + x3 + b1 + b2 + (1 | g), sigma ~ 1); f0 <- bf(y ~ x1 + x2 + x3 + b1 + b2 + (1 | g)); fb <- bf(cbind(y, f) ~ x1 + x2 + x3 + b1 + b2 + (1 | g))
fbs <- bf(cbind(y, f) ~ x1 + x2 + x3 + b1 + b2 + (1 | g), sigma ~ 1); fst <- bf(y ~ x1 + x2 + x3 + b1 + b2 + (1 | g), sigma ~ 1, nu ~ 1); fz <- bf(y ~ x1 + x2 + x3 + b1 + b2 + (1 | g), zi ~ 1)
FM <- list(gaussian = list(fs, gaussian()), poisson = list(f0, poisson()), nbinom2 = list(fs, drmTMB::nbinom2()), gamma = list(fs, Gamma("log")), beta = list(fs, drmTMB::beta_family()), beta_binomial = list(fbs, drmTMB::beta_binomial()),
  lognormal = list(fs, drmTMB::lognormal()), student = list(fst, drmTMB::student()), binary = list(f0, binomial()), binomial8 = list(fb, binomial()), truncated_nbinom2 = list(fs, drmTMB::truncated_nbinom2()), tweedie = list(fs, drmTMB::tweedie()), ordinal = list(f0, drmTMB::cumulative_logit()), zi_poisson = list(fz, poisson()))
fit <- function(z, d, r) tryCatch({ t <- system.time(f <- suppressWarnings(drmTMB(z[[1]], z[[2]], d, REML = r, control = drm_control(se = FALSE))))[[3]]; c(exp(f$opt$par[["log_sd_mu"]]), f$opt$convergence == 0, t) }, error = function(e) c(NA, 0, NA))
J <- expand.grid(rep = 1:R, M = c(10, 25), fam = names(FM), stringsAsFactors = FALSE); J$seed <- J$rep + 1000 * J$M
w <- mclapply(split(seq_len(nrow(J)), seq_len(nrow(J)) %% 400), function(ii) t(sapply(ii, function(i) { set.seed(J$seed[i]); d <- gen(J$M[i], J$fam[i]); c(i, fit(FM[[J$fam[i]]], d, FALSE), fit(FM[[J$fam[i]]], d, TRUE)) })), mc.cores = 40, mc.preschedule = FALSE)
w <- do.call(rbind, w); w <- w[order(w[, 1]), ]; J[c("ml", "ml_ok", "ml_t", "re", "re_ok", "re_t")] <- w[, -1]; saveRDS(J, "pilot.rds")
o <- do.call(rbind, by(J, list(J$M, factor(J$fam, names(FM))), function(z) { k <- z$ml_ok == 1 & z$re_ok == 1; m <- z$ml[k]; r <- z$re[k]
  data.frame(fam = z$fam[1], M = z$M[1], bias_ML = 100 * (mean(m) / S - 1), bias_REML = 100 * (mean(r) / S - 1), se = 100 * sd(r) / S / sqrt(sum(k)), rmse_ML = sqrt(mean((m - S)^2)), rmse_REML = sqrt(mean((r - S)^2)), conv_ML = mean(z$ml_ok), conv_REML = mean(z$re_ok), sec = mean(z$re_t, na.rm = TRUE)) }))
o$rmse_ratio <- o$rmse_REML / o$rmse_ML; options(width = 200); print(format(o, digits = 2, nsmall = 2), row.names = FALSE)
