# Run with this branch installed and DRMODELS_JL_PATH set to DRModels.jl.
# Rscript --vanilla tools/drmjl-parity/observed-factor-data.R
library(drmTMB)

compare <- function(label, a, b, tol = 1e-6) {
  stopifnot(length(a) > 0L, length(a) == length(b), identical(dim(a), dim(b)))
  delta <- max(abs(as.numeric(a) - as.numeric(b)))
  cat(sprintf("%-38s max abs difference %.4g\n", label, delta))
  stopifnot(is.finite(delta), delta < tol)
}

reject_unmeasured <- function(fit, newdata, dpar) {
  err <- tryCatch(predict(fit, newdata = newdata, dpar = dpar), error = identity)
  stopifnot(inherits(err, "error"), grepl("unknown factor level|new level", conditionMessage(err)))
}

# Ordinary fixed effects in #2279 require explicit preparation. The six
# unobserved responses belong to the original treatment reference level.
g <- factor(rep(c("b", "a", "c"), each = 6), levels = c("c", "b", "a", "unused"))
x <- rep(c(-1, 0, 1, -1, 0, 1), 3)
e <- rep(c(-.2, -.1, -.3, .2, .1, .3), 3)
d <- data.frame(y = 1 + .3 * x + 1.7 * (g == "a") + e, x, g)
d$y[g == "c"] <- NA_real_
kept <- drmTMB:::drm_observed_factor_data(d, "y", "g")
ols <- lm(y ~ x + g, d)
for (engine in c("tmb", "julia")) {
  fit <- drmTMB(bf(y ~ x + g), data = kept$data, engine = engine)
  stopifnot(nobs(fit) == 12L, identical(names(coef(fit)$mu), names(coef(ols))))
  compare(paste(engine, "ordinary coefficients"), coef(fit)$mu, coef(ols))
  compare(paste(engine, "ordinary log likelihood"), logLik(fit), logLik(ols))
  compare(paste(engine, "ordinary new means"),
          predict(fit, newdata = data.frame(x = .4, g = c("b", "a"))), c(1.12, 2.82))
  reject_unmeasured(fit, data.frame(x = .4, g = "c"), "mu")
}

# In the Julia joint path pass the original data directly. Build the TMB
# reference independently to catch a shared row or factor-coding error.
i <- seq_len(120L)
g <- factor(rep(c("b", "a", "c", "a", "b"), 24), levels = c("c", "b", "a"))
x <- sin(i / 5)
z <- .2 * x + .55 * (g == "a") + cos(1.37 * i)
y <- .3 + .55 * x + .4 * (g == "a") - .7 * z + (.35 + .14 * (g == "a")) * sin(i * 2.33)
d <- data.frame(y, x, z, g)
d$y[g == "c"] <- NA_real_
d$z[i %% 7 == 1] <- NA_real_
rows <- which(!is.na(d$y))
ref <- droplevels(d[rows, ])
joint <- function(data, engine) {
  drmTMB(bf(y ~ x + g + mi(z), sigma ~ g), data = data, engine = engine,
         impute = list(z = z ~ g + x),
         missing = miss_control(response = "drop", predictor = "model"))
}
tmb <- joint(ref, "tmb")
jul <- joint(d, "julia")
stopifnot(
  convergence_status(tmb) == "converged", convergence_status(jul) == "converged",
  nobs(jul) == length(rows), identical(jul$missing_data$original_row, rows),
  identical(imputed(jul)$original_row, rows[is.na(ref$z)]),
  identical(names(unlist(coef(tmb))), names(unlist(coef(jul)))),
  identical(dimnames(vcov(tmb)), dimnames(vcov(jul)))
)
compare("joint coefficients", unlist(coef(jul)), unlist(coef(tmb)))
compare("joint covariance", vcov(jul), vcov(tmb))
compare("joint log likelihood", logLik(jul), logLik(tmb))
compare("joint fitted means", fitted(jul), fitted(tmb))
compare("imputed values", imputed(jul)$estimate, imputed(tmb)$estimate)
compare("imputation standard errors", imputed(jul)$std_error, imputed(tmb)$std_error)
nd <- data.frame(x = .4, g = c("b", "a"), z = .1)
for (par in c("mu", "sigma")) {
  compare(paste("joint new", par), predict(jul, newdata = nd, dpar = par),
          predict(tmb, newdata = nd, dpar = par))
  reject_unmeasured(jul, transform(nd, g = "c"), par)
  reject_unmeasured(tmb, transform(nd, g = "c"), par)
}

# Independent Gaussian integral. When z is missing, its uncertainty adds
# b^2 * Var(z) to Var(y). The conditional mean uses Cov(z, y) = b * Var(z).
cf <- coef(jul)
b <- cf$mu[["mi(z)"]]
mu <- drop(model.matrix(~ x + g, ref) %*% cf$mu[c("(Intercept)", "x", "ga")])
sd_y <- exp(drop(model.matrix(~ g, ref) %*% cf$sigma))
eta <- drop(model.matrix(~ g + x, ref) %*% cf$mi_z)
sd_z <- unname(cf$sigma_mi_z)
v <- sd_y^2 + b^2 * sd_z^2
miss <- is.na(ref$z)
ll <- dnorm(ref$z, eta, sd_z, log = TRUE) +
  dnorm(ref$y, mu + b * ref$z, sd_y, log = TRUE)
ll[miss] <- dnorm(ref$y[miss], (mu + b * eta)[miss], sqrt(v[miss]), log = TRUE)
compare("joint Gaussian integral", logLik(jul), sum(ll), tol = 1e-8)
conditional <- eta + b * sd_z^2 / v * (ref$y - mu - b * eta)
compare("conditional mean of missing z", imputed(jul)$estimate, conditional[miss], tol = 1e-8)
