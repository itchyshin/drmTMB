# Labelling simulation of drmTMB issue 1742: ML against REML = TRUE, same data, one random intercept.
suppressMessages({library(drmTMB); library(parallel)}); RNGkind("L'Ecuyer-CMRG")
TR <- 8L
pos <- function(r) { z <- r(); while (any(i <- z == 0)) z[i] <- r()[i]; z }
# p slopes: 1 row-level, or 5 = 3 row-level + 2 group-level. The non-zero ones are x1 and b1.
gen <- function(fam, M, m, S, p) {
  N <- M * m; g <- rep(seq_len(M), each = m); X <- matrix(rnorm(3 * N), N); B <- matrix(rnorm(2 * M), M)[g, , drop = FALSE]
  lp <- .3 * X[, 1] + (if (p == 5) .2 * B[, 1] else 0) + rnorm(M, 0, S)[g]; mu <- exp(1 + lp); q <- plogis(lp)
  be <- function(a) pmin(pmax(rbeta(N, q * a, (1 - q) * a), 1e-6), 1 - 1e-6); nb <- function() rnbinom(N, mu = mu, size = 2.5)
  y <- switch(fam, gaussian = 1 + lp + rnorm(N), poisson = rpois(N, mu), poisson_low = rpois(N, exp(-.5 + lp)), binary = rbinom(N, 1, q), binary_rare = rbinom(N, 1, plogis(-1.5 + lp)),
    binary_probit = rbinom(N, 1, pnorm(lp)), binomial8 = rbinom(N, TR, q), nbinom2 = nb(), gamma = rgamma(N, 4, 4 / mu), beta = be(8), beta_binomial = rbinom(N, TR, be(6)),
    lognormal = exp(1 + lp + rnorm(N, 0, .7)), student = 1 + lp + .7 * rt(N, 5), truncated_nbinom2 = pos(nb), hurdle_nbinom2 = pos(nb) * rbinom(N, 1, .7),
    zi_poisson = rpois(N, mu) * rbinom(N, 1, .75), zi_nbinom2 = nb() * rbinom(N, 1, .75), tweedie = { n <- rpois(N, 1.5 * sqrt(mu)); ifelse(n == 0, 0, rgamma(N, pmax(n, 1), 1.5 / sqrt(mu))) },
    ordinal = cut(lp + rlogis(N), c(-Inf, -1, 0, 1, Inf), ordered_result = TRUE), skew_normal = 1 + lp + .7 * (abs(rnorm(N)) * .9 + rnorm(N) * .4), zero_one_beta = ifelse(runif(N) < .1, rbinom(N, 1, .5), be(8)))
  data.frame(y, f = if (is.numeric(y)) TR - y else 0, x1 = X[, 1], x2 = X[, 2], x3 = X[, 3], b1 = B[, 1], b2 = B[, 2], g = factor(g)) }
D <- function(n) get(n, asNamespace("drmTMB"))()
FAM <- list(gaussian = list("s", gaussian()), binary = list("", binomial()), binary_rare = list("", binomial()), poisson = list("", poisson()), poisson_low = list("", poisson()), binary_probit = list("", binomial("probit")),
  binomial8 = list("c", binomial()), nbinom2 = list("s", D("nbinom2")), gamma = list("s", Gamma("log")), beta = list("s", D("beta_family")), beta_binomial = list("cs", D("beta_binomial")), lognormal = list("s", D("lognormal")),
  student = list("sn", D("student")), truncated_nbinom2 = list("s", D("truncated_nbinom2")), hurdle_nbinom2 = list("sh", D("truncated_nbinom2")), zi_poisson = list("z", poisson()), zi_nbinom2 = list("sz", D("nbinom2")),
  tweedie = list("s", D("tweedie")), ordinal = list("", D("cumulative_logit")), skew_normal = list("sn", D("skew_normal")), zero_one_beta = list("s", D("zero_one_beta")))
form <- function(k, p) { rhs <- if (p == 5) "x1 + x2 + x3 + b1 + b2 + (1 | g)" else "x1 + (1 | g)"; has <- function(z) grepl(z, k, fixed = TRUE)
  a <- list(as.formula(paste(if (has("c")) "cbind(y, f)" else "y", "~", rhs))); if (has("s")) a <- c(a, sigma ~ 1); if (has("n")) a <- c(a, nu ~ 1); if (has("z")) a <- c(a, zi ~ 1); if (has("h")) a <- c(a, hu ~ 1)
  do.call(bf, a) }
# One fit. ok = optimiser code 0, or an SD at zero that a restart cannot improve (code 7 is common there).
# lr = likelihood-ratio statistic at the true SD, nuisance parameters refitted; NA unless both fits converged.
fit1 <- function(fm, fam, d, S, reml) { W <- character(); quiet <- function(e) withCallingHandlers(e, warning = function(w) { W <<- c(W, conditionMessage(w)); invokeRestart("muffleWarning") })
  out <- data.frame(est = NA_real_, code = NA_real_, ok = FALSE, restart_gain = NA_real_, obj = NA_real_, grad = NA_real_, lr = NA_real_, sec = NA_real_, msg = "", warn = "")
  t0 <- proc.time()[[3]]; f <- tryCatch(quiet(drmTMB(fm, fam, d, REML = reml, control = drm_control(se = FALSE))), error = function(e) e); out$sec <- proc.time()[[3]] - t0
  sh <- function(x) substr(gsub("\\s+", " ", paste(unique(x), collapse = " | ")), 1, 200); out$warn <- sh(W)
  if (inherits(f, "error")) { out$msg <- sh(conditionMessage(f)); return(out) }
  p <- f$opt$par; k <- which(names(p) == "log_sd_mu"); o <- f$obj; out$est <- exp(p[[k]]); out$code <- f$opt$convergence; out$obj <- f$opt$objective; out$grad <- max(abs(f$gradient)); out$msg <- sh(f$opt$message); out$ok <- out$code == 0 && is.finite(out$est)
  nb <- function(...) tryCatch(suppressWarnings(nlminb(..., control = list(eval.max = 2000, iter.max = 1000))), error = function(e) list(objective = NA, convergence = 9))
  if (!out$ok && is.finite(out$est) && out$est < 1e-3) { st <- p; st[k] <- log(.3); b <- nb(st, o$fn, o$gr); out$restart_gain <- out$obj - b$objective; out$ok <- isTRUE(out$restart_gain < 1e-3) }
  if (out$ok) { full <- function(z) { v <- p; v[-k] <- z; v[k] <- log(S); v }
    if (length(p) == 1L) out$lr <- 2 * (tryCatch(as.numeric(o$fn(log(S))), error = function(e) NA) - out$obj) else {
      at <- function(st) nb(st, function(z) o$fn(full(z)), function(z) o$gr(full(z))[-k]); a <- at(p[-k]); lr <- 2 * (a$objective - out$obj)
      if (a$convergence != 0 || !isTRUE(lr > -1e-3)) { a <- at(p[-k] + .2); lr <- 2 * (a$objective - out$obj) }
      if (a$convergence == 0 && isTRUE(lr > -1e-3)) out$lr <- lr } }
  out }
CELLS <- expand.grid(M = c(10, 25), m = c(5, 20), S = c(.3, .6, 1.2), p = c(1, 5))
# Every data set gives two rows; an error anywhere becomes a row with ok = FALSE. One file per chunk, so a run can resume.
run <- function(fams, reps, offset, cores, dir, chunk = 20L) { dir.create(dir, FALSE, TRUE)
  J <- expand.grid(rep = reps, cell = seq_len(nrow(CELLS)), fam = fams, stringsAsFactors = FALSE); J$seed <- offset + J$rep + 1e4 * J$cell + 1e6 * match(J$fam, names(FAM)); stopifnot(!anyDuplicated(J$seed), max(J$seed) < 2^31)
  J <- J[order(J$rep, J$cell), ]; ix <- split(seq_len(nrow(J)), (seq_len(nrow(J)) - 1L) %/% chunk); fl <- file.path(dir, sprintf("r%s_%05d.rds", min(reps), seq_along(ix)))
  one <- function(i) { j <- J[i, ]; c1 <- CELLS[j$cell, ]; id <- cbind(fam = j$fam, cell = j$cell, c1, rep = j$rep, method = c("ML", "REML"), row.names = NULL)
    r <- tryCatch({ set.seed(j$seed); d <- gen(j$fam, c1$M, c1$m, c1$S, c1$p); fm <- form(FAM[[j$fam]][[1]], c1$p); rbind(fit1(fm, FAM[[j$fam]][[2]], d, c1$S, FALSE), fit1(fm, FAM[[j$fam]][[2]], d, c1$S, TRUE)) },
      error = function(e) data.frame(est = NA_real_, code = NA_real_, ok = FALSE, restart_gain = NA_real_, obj = NA_real_, grad = NA_real_, lr = NA_real_, sec = NA_real_, msg = paste("HARNESS", conditionMessage(e)), warn = "")[c(1, 1), ])
    cbind(id, r, row.names = NULL) }
  for (pass in 1:2) { todo <- which(!file.exists(fl)); if (length(todo)) mclapply(todo, function(b) { x <- do.call(rbind, lapply(ix[[b]], one)); saveRDS(x, paste0(fl[b], ".part")); file.rename(paste0(fl[b], ".part"), fl[b]); NULL }, mc.cores = cores, mc.preschedule = FALSE) }
  if (!all(file.exists(fl))) stop("missing chunks: ", sum(!file.exists(fl))); r <- do.call(rbind, lapply(fl, readRDS)); stopifnot(nrow(r) == 2 * nrow(J)); r }
