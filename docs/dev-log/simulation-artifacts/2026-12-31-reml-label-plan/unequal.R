# Second extra run: unequal groups, no slope at all, and an offset. The models that passed, the same rule, 24 settings and offset; new seeds.
# Group sizes average 5 or 20 rows but vary a lot (1 row at least). Slopes: none, or five. Count, Gamma and Tweedie models carry an offset.
# Rscript unequal.R <last rep> <cores> <dir>
s <- readLines("simlib.R"); swap <- function(a, b) { i <- grep(a, s, fixed = TRUE); stopifnot(length(i) == 1L); s[i] <<- sub(a, b, s[i], fixed = TRUE) }
swap("g <- rep(seq_len(M), each = m);", "g <- rep(seq_len(M), 1 + as.vector(rmultinom(1, N - M, rexp(M)))); off <- if (fam %in% OFF) runif(N, log(.5), log(2)) else numeric(N); if (!fam %in% c('binomial8', 'beta_binomial')) TR <- 8L else TR <- sample(8:30, N, TRUE);")
swap("lp <- .3 * X[, 1] +", "lp <- off + (if (p == 0) 0 else .3 * X[, 1]) +"); swap("b2 = B[, 2],", "b2 = B[, 2], off,")
OFF <- c("poisson", "poisson_low", "nbinom2", "gamma", "tweedie"); eval(parse(text = s)); CELLS$p[CELLS$p == 1] <- 0
form0 <- form; base <- FAM; keep <- setdiff(names(base), c("binary", "binary_rare", "binary_probit", "ordinal"))
for (n in keep) FAM[[paste0("u_", n)]] <- list(paste0(base[[n]][[1]], if (n %in% OFF) "o"), base[[n]][[2]])
FAM <- c(base, rep(list(NULL), 9), FAM[paste0("u_", keep)]) # keeps seeds clear of the earlier runs
form <- function(k, p) { rhs <- paste(if (p == 5) "x1 + x2 + x3 + b1 + b2" else "1", if (grepl("o", k)) "+ offset(off)", "+ (1 | g)"); has <- function(z) grepl(z, k, fixed = TRUE)
  a <- list(as.formula(paste(if (has("c")) "cbind(y, f)" else "y", "~", rhs))); if (has("s")) a <- c(a, sigma ~ 1); if (has("n")) a <- c(a, nu ~ 1); if (has("z")) a <- c(a, zi ~ 1); if (has("h")) a <- c(a, hu ~ 1); do.call(bf, a) }
gen0 <- gen; gen <- function(fam, ...) gen0(sub("^u_", "", fam), ...)
a <- commandArgs(TRUE); r <- run(paste0("u_", keep), seq_len(as.integer(a[1])), 6e8, as.integer(a[2]), a[3]); saveRDS(r, paste0(a[3], ".rds")); cat("rows", nrow(r), "\n")
