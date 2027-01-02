source("lib.R"); dyn.load(dynlib("ordq"))
gh <- function(n) { b <- sqrt(seq_len(n - 1)); e <- eigen({ J <- matrix(0, n, n); J[cbind(1:(n-1), 2:n)] <- b; J[cbind(2:n, 1:(n-1))] <- b; J }, symmetric = TRUE); w <- e$vectors[1, ]^2; k <- w > 1e-14; list(x = e$values[k], lw = log(w[k])) }
Q <- gh(35L)
QOPT <- list(q_ml = character(), q_slopes = "beta", q_intercept = c("beta", "first"), q_all = c("beta", "first", "lgap"))
fitq1 <- function(d, opt, fix_sd = NULL, start = .5, q = Q) {
  K <- d$K; p <- cumsum(tabulate(d$y + 1L, K))[-K] / length(d$y); cut <- qlogis(p)
  par <- list(first = cut[1], lgap = log(diff(cut)), beta = rep(0, ncol(d$X)), log_sd = log(if (is.null(fix_sd)) start else fix_sd))
  rnd <- QOPT[[opt]]; if (K == 2L) rnd <- setdiff(rnd, "lgap"); if (!length(rnd)) rnd <- NULL
  o <- MakeADFun(list(y = d$y, X = d$X, g = d$g, G = d$G, x = q$x, lw = q$lw), par, map = if (is.null(fix_sd)) list() else list(log_sd = factor(NA)), random = rnd, DLL = "ordq", silent = TRUE)
  if (!length(o$par)) return(list(obj = as.numeric(o$fn()), conv = 0L))
  f <- nlminb(o$par, o$fn, o$gr, control = list(iter.max = 500, eval.max = 800), upper = ifelse(names(o$par) == "log_sd", log(20), Inf))
  b <- o$env$last.par.best
  list(obj = f$objective, conv = f$convergence, grad = max(abs(o$gr(f$par))), sd = if (is.null(fix_sd)) unname(exp(f$par["log_sd"])) else fix_sd, beta = unname(b[names(b) == "beta"]))
}
fitq <- function(d, opt) { a <- lapply(c(0.7, 0.1), function(s) tryCatch(fitq1(d, opt, start = s), error = function(e) NULL))
  a <- Filter(function(z) !is.null(z) && is.finite(z$obj), a); if (!length(a)) return(NULL); a[[which.min(vapply(a, `[[`, 0, "obj"))]] }

# "all" with a weak penalty on the group SD (logit scale), fixed before any result was seen
PEN0 <- list(p_hn = list(f = function(s) s^2 / (2 * 2.5^2), g = function(s) s^2 / 2.5^2),            # half-normal, scale 2.5
            p_exp = list(f = function(s) s / 2, g = function(s) s / 2),                             # exponential, mean 2
            p_t3 = list(f = function(s) 2 * log1p(s^2 / (3 * 2.5^2)), g = function(s) 4 * s^2 / (3 * 2.5^2 + s^2))) # half-t(3), scale 2.5
PEN <- c(PEN0, s_hn = list(PEN0$p_hn), s_t3 = list(PEN0$p_t3))
# drmTMB's present penalty: Gamma(mean, shape) density on the natural SD, no Jacobian. Values fixed before their results.
gam <- function(mean, shape) { r <- shape / mean; list(f = function(s) r * s - (shape - 1) * log(s), g = function(s) r * s - (shape - 1)) }
PEN <- c(PEN, p_g15 = list(gam(2, 1.5)), p_g2 = list(gam(2, 2)), p_g11 = list(gam(2.5, 1.1)))
fitp1 <- function(d, opt, fix_sd = NULL, start = .5) { P <- PEN[[opt]]
  if (!is.null(fix_sd)) { z <- fit1(d, if (startsWith(opt, "s_")) "slopes" else "all", fix_sd = fix_sd); z$obj <- z$obj + P$f(fix_sd); return(z) }
  K <- d$K; p <- cumsum(tabulate(d$y + 1L, K))[-K] / length(d$y); cut <- qlogis(p)
  par <- list(first = cut[1], lgap = log(diff(cut)), beta = rep(0, ncol(d$X)), log_sd = log(start), u = rep(0, d$G))
  rnd <- c("u", "beta", if (!startsWith(opt, "s_")) c("first", if (K > 2L) "lgap"))
  o <- MakeADFun(list(y = d$y, X = d$X, g = d$g, jac = 0L), par, random = rnd, DLL = "ord", silent = TRUE)
  fn <- function(x) as.numeric(o$fn(x)) + P$f(exp(x[["log_sd"]])); gr <- function(x) as.numeric(o$gr(x)) + (names(o$par) == "log_sd") * P$g(exp(x[["log_sd"]]))
  f <- nlminb(o$par, fn, gr, control = list(iter.max = 500, eval.max = 800)); b <- o$env$last.par.best
  list(obj = f$objective, conv = f$convergence, grad = max(abs(gr(f$par))), sd = unname(exp(f$par["log_sd"])), beta = unname(b[names(b) == "beta"])) }
fitp <- function(d, opt) { a <- lapply(c(0.7, 0.1), function(s) tryCatch(fitp1(d, opt, start = s), error = function(e) NULL))
  a <- Filter(function(z) !is.null(z) && is.finite(z$obj), a); if (!length(a)) return(NULL); a[[which.min(vapply(a, `[[`, 0, "obj"))]] }
