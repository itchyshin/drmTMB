suppressMessages(library(TMB)); dyn.load(dynlib("ord"))
# options: which parameters are integrated with u
OPT <- list(ml = character(), slopes = "beta", intercept = c("beta", "first"),
            all = c("beta", "first", "lgap"), cuts = c("beta", "first", "lgap"))
fit1 <- function(d, opt, fix_sd = NULL, start = 0.5) {
  K <- d$K; p <- cumsum(tabulate(d$y + 1L, K))[-K] / length(d$y)
  if (any(tabulate(d$y + 1L, K) == 0)) stop("empty level")
  cut <- qlogis(p); par <- list(first = cut[1], lgap = log(diff(cut)), beta = rep(0, ncol(d$X)),
                               log_sd = log(if (is.null(fix_sd)) start else fix_sd), u = rep(0, d$G))
  rnd <- c("u", OPT[[opt]]); if (K == 2L) rnd <- setdiff(rnd, "lgap")
  map <- if (is.null(fix_sd)) list() else list(log_sd = factor(NA))
  o <- MakeADFun(list(y = d$y, X = d$X, g = d$g, jac = as.integer(opt == "cuts")), par, map = map,
                 random = rnd, DLL = "ord", silent = TRUE)
  if (!length(o$par)) return(list(obj = as.numeric(o$fn()), conv = 0L, sd = fix_sd, beta = NA))
  f <- nlminb(o$par, o$fn, o$gr, control = list(iter.max = 500, eval.max = 800))
  b <- o$env$last.par.best; gm <- max(abs(o$gr(f$par)))
  list(obj = f$objective, conv = f$convergence, grad = gm,
       sd = if (is.null(fix_sd)) unname(exp(f$par["log_sd"])) else fix_sd, beta = unname(b[names(b) == "beta"]))
}
fit <- function(d, opt) { # two starts, keep the best
  a <- lapply(c(0.7, 0.1), function(s) tryCatch(fit1(d, opt, start = s), error = function(e) NULL))
  a <- Filter(function(z) !is.null(z) && is.finite(z$obj), a); if (!length(a)) return(NULL)
  a[[which.min(vapply(a, `[[`, 0, "obj"))]]
}
sim <- function(G, m, K, sd, p, shape = "even") {
  n <- G * m; g <- rep(seq_len(G), each = m)
  X <- matrix(rnorm(n * p), n); ng <- if (p == 1) 0 else 2  # p = 5: two are group-level
  if (ng) X[, seq_len(ng)] <- matrix(rnorm(G * ng), G)[g, ]
  beta <- rep(0.5, p); eta <- drop(X %*% beta) + rnorm(G, 0, sd)[g]
  pr <- if (shape == "even") seq_len(K - 1) / K else cumsum(c(0.6, rep(0.4 / (K - 1), K - 1)))[-K]
  cut <- qlogis(pr) * 1.3
  list(y = as.integer(findInterval(eta + rlogis(n), cut)), X = X, g = g - 1L, G = G, K = K, beta = beta)
}
