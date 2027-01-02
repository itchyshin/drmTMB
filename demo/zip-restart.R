# An 80-row example from drmTMB #2153 and DRModels.jl #1371.
# Use a fresh fit for each start so the previous inner solve is discarded.
library(drmTMB)

zip_best <- function(attempts) {
  # The gradient threshold is for this example's scale. Match the relative
  # likelihood check in DRModels.jl's ZIP restart rule (issue #1371).
  ok <- with(attempts, which(
    status == "converged" & pd_hessian & is.finite(logLik) &
      is.finite(max_abs_gradient) & max_abs_gradient < 1e-3 &
      is.finite(cold_logLik) & abs(cold_logLik - logLik) <= 1e-6 * pmax(1, abs(logLik))
  ))
  if (!length(ok)) {
    print(attempts)
    stop("No reliable restart. Check the counts in each group and the model specification.")
  }
  ok[which.max(attempts$logLik[ok])]
}

# For this unpenalised model, -fn() is the log-likelihood. Rebuild the TMB
# objective at zero random effects so no modes carry over from optimisation.
zip_cold_logLik <- function(fit) {
  m <- fit$model
  obj <- TMB::MakeADFun(
    data = m$tmb_data, parameters = m$start, map = m$map,
    random = m$tmb_random_names, DLL = "drmTMB", silent = TRUE
  )
  -as.numeric(obj$fn(fit$opt$par))
}

zip_restart <- function(d, sd_start = c(0.3, 1, 1.5, 2)) {
  if (!all(complete.cases(d[c("y", "x", "g")]))) {
    stop("Use the same complete rows for the starting regression and the count model.")
  }
  if (!is.numeric(d$x) || !all(is.finite(d$x)) || length(unique(d$x)) < 2L) {
    stop("The numeric predictor x must be finite and vary across rows.")
  }
  if (!is.numeric(d$y) || any(!is.finite(d$y) | d$y < 0 | d$y != floor(d$y))) {
    stop("Use finite non-negative integer counts for y.")
  }
  if (!is.numeric(sd_start) || !length(sd_start) ||
      any(!is.finite(sd_start) | sd_start <= 0)) {
    stop("Supply positive finite starting SDs.")
  }

  # Only the starting regression uses the half-count correction.
  b <- coef(lm(log(y + 0.5) ~ x, data = d))
  form <- bf(mu = y ~ x + (1 | g), zi = ~ x)
  run <- function(s) {
    start <- list(
      "fixef:mu:(Intercept)" = b[[1L]],
      "fixef:mu:x" = b[[2L]],
      "sd:mu:(1 | g)" = s
    )
    fit <- drmTMB(
      form, family = poisson(), data = d, engine = "tmb",
      control = drm_control(start = start)
    )
    info <- convergence_info(fit)
    row <- data.frame(
      sd_start = s, status = info$convergence_status,
      pd_hessian = info$pd_hessian,
      max_abs_gradient = if (length(fit$gradient)) max(abs(fit$gradient)) else NA_real_,
      logLik = if (info$converged) as.numeric(logLik(fit)) else NA_real_,
      cold_logLik = if (info$converged) zip_cold_logLik(fit) else NA_real_
    )
    list(fit = fit, row = row)
  }
  results <- lapply(sd_start, function(s) {
    tryCatch(run(s), error = function(e) {
      list(fit = NULL, row = data.frame(
        sd_start = s, status = conditionMessage(e), pd_hessian = NA,
        max_abs_gradient = NA_real_, logLik = NA_real_, cold_logLik = NA_real_
      ))
    })
  })
  attempts <- do.call(rbind, lapply(results, `[[`, "row"))
  best <- zip_best(attempts)
  list(fit = results[[best]]$fit, attempts = attempts, selected = best)
}

zip_data <- read.csv(system.file("extdata", "zip-restart.csv", package = "drmTMB",
                                 mustWork = TRUE))
zip_data$g <- factor(zip_data$g, levels = unique(zip_data$g))
zip_result <- zip_restart(zip_data)
print(zip_result$attempts)
fixef(zip_result$fit)
logLik(zip_result$fit)
