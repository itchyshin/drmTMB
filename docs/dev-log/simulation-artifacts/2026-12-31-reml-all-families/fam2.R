.libPaths(c("/home/snakagaw/hsq_work/drm-aireml-suite/live0/lib", .libPaths()))
suppressMessages({library(drmTMB); library(glmmTMB); library(parallel)})
ns <- asNamespace("drmTMB")
patch <- function(fn, subs) { f <- get(fn, ns); tx <- paste(deparse(f, width.cutoff = 500L), collapse = "\n")
  for (s in subs) { n <- lengths(regmatches(tx, gregexpr(s[1], tx, fixed = TRUE))); if (n != 1L) stop(fn, ": found ", n, " of ", s[1]); tx <- sub(s[1], s[2], tx, fixed = TRUE) }
  g <- eval(parse(text = tx), ns); environment(g) <- ns; unlockBinding(fn, ns); assign(fn, g, ns) }
patch("drmTMB", list(c('!family_type %in% c("gaussian", "biv_gaussian", "binomial")', "FALSE")))
patch("drm_validate_reml_spec", list(c('!spec$model_type %in% c("gaussian", "binomial")', "FALSE"), c('identical(spec$model_type, "binomial")', "FALSE")))
drmTMB <- get("drmTMB", ns)
set.seed(1229); M <- 30; k <- 12; N <- M * k
g <- factor(rep(seq_len(M), each = k)); x <- rnorm(N); u <- rnorm(M, 0, .6)[g]; v <- rnorm(M, 0, .4)[g]
eta <- .8 + .4 * x + u; el <- -.2 + .5 * x + u; mu <- exp(eta); p <- plogis(el); tr <- 8L
rt <- function(r) { z <- r(); while (any(i <- z == 0)) z[i] <- r()[i]; z }
d <- data.frame(g, x,
  gau = eta + rnorm(N), poi = rpois(N, mu), poi2 = rpois(N, exp(eta + v * x)), nb = rnbinom(N, mu = mu, size = 2.5),
  gam = rgamma(N, 4, 4 / mu), bet = pmin(pmax(rbeta(N, p * 8, (1 - p) * 8), 1e-6), 1 - 1e-6), ln = exp(eta + rnorm(N, 0, .5)),
  st = eta + .6 * rt(function() rt_ <- stats::rt(N, 6)), bin = rbinom(N, 1, p), bin2 = rbinom(N, 1, plogis(el + v * x)))
d$bb <- rbinom(N, tr, rbeta(N, p * 6, (1 - p) * 6)); d$bbf <- tr - d$bb
d$tp <- rt(function() rpois(N, mu)); d$tnb <- rt(function() rnbinom(N, mu = mu, size = 2.5))
d$zip <- d$poi * rbinom(N, 1, .75); d$zinb <- d$nb * rbinom(N, 1, .75); d$hp <- d$tp * rbinom(N, 1, .7); d$hnb <- d$tnb * rbinom(N, 1, .7)
d$tw <- { n <- rpois(N, mu^.5 * 1.5); ifelse(n == 0, 0, rgamma(N, pmax(n, 1e-9) * 1, 1 / (mu^.5 / 1.5))) }
d$ord <- cut(el + rlogis(N), c(-Inf, -1, 0, 1, Inf), ordered_result = TRUE)
d$sn <- eta + .7 * (abs(rnorm(N)) * .9 + rnorm(N) * .4)
d$zob <- ifelse(runif(N) < .1, rbinom(N, 1, .5), d$bet)
r <- "+ (1 | g)"; s <- "+ (1 | g) + (0 + x | g)"; cs <- "+ (1 + x | g)"
F <- function(...) as.formula(paste0(...))
C <- list(
 gaussian = list(bf(gau ~ x + (1 | g)), gaussian(), list(F("gau ~ x", r), gaussian())),
 poisson = list(bf(poi ~ x + (1 | g)), poisson(), list(F("poi ~ x", r), poisson())),
 poisson_two_terms = list(bf(poi2 ~ x + (1 | g) + (0 + x | g)), poisson(), list(F("poi2 ~ x", s), poisson())),
 poisson_corr_slope = list(bf(poi2 ~ x + (1 + x | g)), poisson(), list(F("poi2 ~ x", cs), poisson())),
 poisson_fixed_only = list(bf(poi ~ x), poisson(), list(poi ~ x, poisson())),
 binomial = list(bf(bin ~ x + (1 | g)), binomial(), list(F("bin ~ x", r), binomial())),
 binomial_two_terms = list(bf(bin2 ~ x + (1 | g) + (0 + x | g)), binomial(), list(F("bin2 ~ x", s), binomial())),
 binomial_corr_slope = list(bf(bin2 ~ x + (1 + x | g)), binomial(), list(F("bin2 ~ x", cs), binomial())),
 nbinom2 = list(bf(nb ~ x + (1 | g), sigma ~ 1), drmTMB::nbinom2(), list(F("nb ~ x", r), glmmTMB::nbinom2())),
 nbinom2_sigma_x = list(bf(nb ~ x + (1 | g), sigma ~ x), drmTMB::nbinom2(), list(F("nb ~ x", r), glmmTMB::nbinom2(), dispformula = ~x)),
 gamma = list(bf(gam ~ x + (1 | g), sigma ~ 1), Gamma("log"), list(F("gam ~ x", r), Gamma("log"))),
 beta = list(bf(bet ~ x + (1 | g), sigma ~ 1), drmTMB::beta_family(), list(F("bet ~ x", r), glmmTMB::beta_family())),
 beta_binomial = list(bf(cbind(bb, bbf) ~ x + (1 | g), sigma ~ 1), beta_binomial(), list(F("cbind(bb, bbf) ~ x", r), glmmTMB::betabinomial())),
 lognormal = list(bf(ln ~ x + (1 | g), sigma ~ 1), drmTMB::lognormal(), list(F("log(ln) ~ x", r), gaussian())),
 student = list(bf(st ~ x + (1 | g), sigma ~ 1, nu ~ 1), student(), list(F("st ~ x", r), glmmTMB::t_family())),
 tweedie = list(bf(tw ~ x + (1 | g), sigma ~ 1), drmTMB::tweedie(), list(F("tw ~ x", r), glmmTMB::tweedie())),
 truncated_poisson = list(bf(tp ~ x + (1 | g)), drmTMB::truncated_poisson(), list(F("tp ~ x", r), glmmTMB::truncated_poisson())),
 truncated_nbinom2 = list(bf(tnb ~ x + (1 | g), sigma ~ 1), drmTMB::truncated_nbinom2(), list(F("tnb ~ x", r), glmmTMB::truncated_nbinom2())),
 zi_poisson = list(bf(zip ~ x + (1 | g), zi ~ 1), poisson(), list(F("zip ~ x", r), poisson(), ziformula = ~1)),
 zi_nbinom2 = list(bf(zinb ~ x + (1 | g), sigma ~ 1, zi ~ 1), drmTMB::nbinom2(), list(F("zinb ~ x", r), glmmTMB::nbinom2(), ziformula = ~1)),
 hurdle_poisson = list(bf(hp ~ x + (1 | g), hu ~ 1), drmTMB::truncated_poisson(), list(F("hp ~ x", r), glmmTMB::truncated_poisson(), ziformula = ~1)),
 hurdle_nbinom2 = list(bf(hnb ~ x + (1 | g), sigma ~ 1, hu ~ 1), drmTMB::truncated_nbinom2(), list(F("hnb ~ x", r), glmmTMB::truncated_nbinom2(), ziformula = ~1)),
 skew_normal = list(bf(sn ~ x + (1 | g), sigma ~ 1, nu ~ 1), skew_normal(), list(F("sn ~ x", r), glmmTMB::skewnormal())),
 zero_one_beta = list(bf(zob ~ x + (1 | g), sigma ~ 1), zero_one_beta(), NULL),
 cumulative_logit = list(bf(ord ~ x + (1 | g)), cumulative_logit(), NULL))
sdg <- function(f) { a <- unlist(lapply(VarCorr(f)$cond, attr, "stddev")); sort(unname(a)) }
one <- function(n) { z <- C[[n]]; W <- character()
  q <- function(e) withCallingHandlers(tryCatch(e, error = function(e) e), warning = function(w) { W <<- c(W, conditionMessage(w)); invokeRestart("muffleWarning") })
  R <- q(drmTMB(z[[1]], family = z[[2]], data = d, REML = TRUE)); L <- q(drmTMB(z[[1]], family = z[[2]], data = d))
  G <- if (is.null(z[[3]])) NULL else q(do.call(glmmTMB, c(z[[3]], list(data = quote(d), REML = TRUE))))
  if (inherits(R, "error")) return(data.frame(model = n, note = substr(gsub("\n", " ", conditionMessage(R)), 1, 160)))
  ds <- function(f) if (inherits(f, "error")) NA else sort(unname(exp(f$opt$par[grep("^log_sd_(mu|re_cov)$", names(f$opt$par))])))
  a <- ds(R); b <- if (is.null(G) || inherits(G, "error")) NA else sdg(G)
  lg <- if (is.null(G) || inherits(G, "error")) NA else -G$fit$objective
  if (n == "lognormal") lg <- lg - sum(log(d$ln))
  data.frame(model = n, ML_sd = paste(round(ds(L), 4), collapse = " "), REML_sd = paste(round(a, 4), collapse = " "),
    glmmTMB_sd = paste(round(b, 4), collapse = " "), sd_diff = if (length(a) && length(a) == length(b)) signif(max(abs(a - b)), 2) else NA, ll_diff = signif(-R$opt$objective - lg, 2),
    conv = R$opt$convergence, pd = isTRUE(R$sdr$pdHess), note = paste(c(if (inherits(G, "error")) substr(conditionMessage(G), 1, 90), substr(unique(W), 1, 70)), collapse = "; ")) }

patch("drm_validate_binomial_q2_context", list(c("isTRUE(REML)", "FALSE")))
C$skew_normal[[3]] <- c(C$skew_normal[[3]], list(control = glmmTMBControl(optimizer = optim, optArgs = list(method = "BFGS"))))
# two-level ordinal with thresholds integrated must equal binomial logit REML
d$o2 <- factor(d$bin, levels = 0:1, ordered = TRUE)
C2 <- c("binomial_corr_slope","nbinom2","nbinom2_sigma_x","zi_nbinom2","skew_normal")
o <- mclapply(C2, function(n) tryCatch(one(n), error = function(e) data.frame(model = n, note = paste("SCRIPT", conditionMessage(e)))), mc.cores = 8, mc.preschedule = FALSE)
options(width = 230); nm <- unique(unlist(lapply(o, names)))
print(do.call(rbind, lapply(o, function(z) { z[setdiff(nm, names(z))] <- NA; z[nm] })), row.names = FALSE, right = FALSE)
sd1 <- function(f) if (inherits(f, "error")) conditionMessage(f) else signif(c(sd = unname(exp(f$opt$par["log_sd_mu"])), ll = -f$opt$objective), 8)
tr1 <- function(e) tryCatch(e, error = function(e) e)
cat("\nordinal, 4 levels: ML / REML slopes only / REML slopes and thresholds\n")
f4 <- bf(ord ~ x + (1 | g)); f2 <- bf(o2 ~ x + (1 | g))
print(sd1(tr1(drmTMB(f4, cumulative_logit(), d)))); print(sd1(tr1(drmTMB(f4, cumulative_logit(), d, REML = TRUE))))
b2a <- sd1(tr1(drmTMB(f2, cumulative_logit(), d, REML = TRUE)))
patch("drm_apply_estimator_spec", list(c('spec$tmb_random_names <- c(spec$random_names, mean_fixed, scale_fixed)', 'if (identical(spec$model_type, "cumulative_logit")) mean_fixed <- c(mean_fixed, "theta_ord"); spec$tmb_random_names <- c(spec$random_names, mean_fixed, scale_fixed)')))
print(sd1(tr1(drmTMB(f4, cumulative_logit(), d, REML = TRUE))))
cat("two levels: ordinal slopes only / ordinal slopes+threshold / binomial REML\n")
print(b2a); print(sd1(tr1(drmTMB(f2, cumulative_logit(), d, REML = TRUE)))); print(sd1(tr1(drmTMB(bf(bin ~ x + (1 | g)), binomial(), d, REML = TRUE))))
