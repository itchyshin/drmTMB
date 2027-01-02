# drmTMB #2153 and DRModels.jl #1371 use the same 20 groups of four.
# Run the shipped demo in isolation, including its choice between restarts.
# Share the four fits across checks without running them at file load time.
delayedAssign("w45_zip_demo", local({
  path <- test_path("..", "..", "demo", "zip-restart.R")
  if (!file.exists(path)) {
    path <- system.file("demo", "zip-restart.R", package = "drmTMB", mustWork = TRUE)
  }
  env <- new.env()
  invisible(capture.output(sys.source(path, envir = env)))
  env
}))

test_that("the ZIP restart recovers the Julia likelihood, coefficients and covariance", {
  d <- w45_zip_demo$zip_data
  result <- w45_zip_demo$zip_result
  fit <- result$fit
  expect_identical(dim(d), c(80L, 3L))
  expect_equal(as.integer(table(d$g)), rep(4L, 20L))
  expect_identical(result$attempts$sd_start, c(0.3, 1, 1.5, 2))
  selected <- result$attempts[result$selected, ]
  expect_lt(abs(selected$cold_logLik - selected$logLik), 1e-6)
  expect_equal(fit$control$start[["sd:mu:(1 | g)"]], selected$sd_start)
  expect_equal(unname(fit$model$start$log_sd_mu), log(selected$sd_start))
  expect_equal(fit$model$start$beta_mu, coef(lm(log(y + 0.5) ~ x, data = d)))
  expect_identical(convergence_status(fit), "converged")
  expect_true(convergence_info(fit)$pd_hessian)
  expect_lt(max(abs(fit$gradient)), 1e-3)

  # Direct drm() at DRModels.jl 05c6645776d3, test/test_issue_1371_zip_ri.jl.
  # Order: count intercept/slope, extra-zero intercept/slope, log(group SD).
  theta <- c(-0.2089571248, 0.4340773662, 0.4686726451, -0.5089496090, 0.7296388622)
  ll <- -90.4223960153169
  expect_lt(abs(as.numeric(logLik(fit)) - ll), 1e-4)
  expect_identical(names(fixef(fit)$mu), c("(Intercept)", "x"))
  expect_identical(names(fixef(fit)$zi), c("(Intercept)", "x"))
  observed <- c(fixef(fit)$mu, fixef(fit)$zi, log(fit$sdpars$mu[["(1 | g)"]]))
  expect_lt(max(abs(observed - theta)), 1e-4)
  V <- matrix(c(
     0.6969220837, -0.0032173252,  0.2140026638,  0.1002450877, -0.2011052058,
    -0.0032173252,  0.0350406958,  0.0022748684,  0.0228754321, -0.0025139783,
     0.2140026638,  0.0022748684,  0.2168759852,  0.0535148821, -0.0841142197,
     0.1002450877,  0.0228754321,  0.0535148821,  0.2154140487, -0.0451133930,
    -0.2011052058, -0.0025139783, -0.0841142197, -0.0451133930,  0.1144837270
  ), 5L)
  expect_identical(colnames(vcov(fit)), c("mu:(Intercept)", "mu:x", "zi:(Intercept)", "zi:x"))
  expect_lt(max(abs(vcov(fit) - V[1:4, 1:4])), 1e-4)
  expect_lt(max(abs(fit$sdr$cov.fixed - V)), 1e-4)

  expect_true(all(fit$model$start$u_mu == 0))
})

test_that("the reported group modes reproduce the ZIP Laplace likelihood", {
  fit <- w45_zip_demo$zip_result$fit
  d <- w45_zip_demo$zip_data
  b <- fixef(fit)
  sd_g <- fit$sdpars$mu[["(1 | g)"]]
  u <- ranef(fit)$mu$terms[["(1 | g)"]][levels(d$g)] / sd_g
  lambda <- exp(b$mu[1] + b$mu[2] * d$x + sd_g * u[d$g])
  pi0 <- plogis(b$zi[1] + b$zi[2] * d$x)
  count_mass <- (1 - pi0) * dpois(d$y, lambda)
  mass <- count_mass + (d$y == 0) * pi0

  # A zero can come from either component. Weight the Poisson score by
  # its conditional probability and differentiate that weight for curvature.
  w <- count_mass / mass
  by_group <- function(z) as.numeric(tapply(z, d$g, sum))
  score <- sd_g * by_group(d$y - w * lambda) - u
  curvature <- 1 + sd_g^2 * by_group(w * lambda * (1 - (1 - w) * lambda))
  expect_lt(max(abs(score)), 1e-5)
  expect_true(all(curvature > 0))
  # The standard normal density and Laplace correction cancel the 2*pi terms.
  ll <- sum(log(mass)) - sum(u^2 + log(curvature)) / 2
  expect_lt(abs(ll - as.numeric(logLik(fit))), 1e-6)
})

test_that("the ZIP restart preserves mean and zero probabilities under a change of units", {
  d <- w45_zip_demo$zip_data
  # An affine change of units moves both intercepts. Compare predictions
  # with the unscaled fit at the same points.
  scaled <- transform(d, x = 2 * x + 1)
  other <- w45_zip_demo$zip_restart(scaled, sd_start = c(0.3, 2))$fit
  original <- w45_zip_demo$zip_result$fit
  expect_lt(abs(as.numeric(logLik(other)) - as.numeric(logLik(original))), 1e-4)
  nd <- data.frame(x = scaled$x)
  mu <- predict(other, newdata = nd, dpar = "mu", type = "response")
  zi <- predict(other, newdata = nd, dpar = "zi", type = "response")
  beta <- fixef(original)
  expect_lt(max(abs(mu - exp(beta$mu[1] + d$x * beta$mu[2]))), 1e-4)
  expect_lt(max(abs(zi - plogis(beta$zi[1] + d$x * beta$zi[2]))), 1e-4)
})

test_that("a higher reported ZIP likelihood cannot rescue failed or irreproducible fits", {
  ll <- -90.4223960153169
  # A failed solve can report a higher likelihood than any sound fit.
  attempts <- data.frame(
    status = c("not_converged", rep("converged", 8)),
    pd_hessian = c(TRUE, FALSE, rep(TRUE, 7)),
    max_abs_gradient = c(0, 0, 167, NA, 0, 0, 0, 1e-9, 1e-10),
    logLik = c(-73, -74, -75, -76, Inf, -77, -78, -90.681, ll),
    cold_logLik = c(-73, -74, -75, -76, Inf, NA, -91, -90.681, ll)
  )
  expect_identical(w45_zip_demo$zip_best(attempts), 9L)
  expect_error(capture.output(w45_zip_demo$zip_best(attempts[1:7, ])), "No reliable")
})

test_that("the starting regression and the ZIP fit require valid data on the same rows", {
  d <- w45_zip_demo$zip_data
  expect_error(w45_zip_demo$zip_restart(transform(d, x = 1)), "vary")
  expect_error(w45_zip_demo$zip_restart(transform(d, y = replace(y, 1, NA))), "complete")
  for (y1 in c(-2, 0.5, Inf)) {
    expect_error(w45_zip_demo$zip_restart(transform(d, y = replace(y, 1, y1))), "counts")
  }
  expect_error(w45_zip_demo$zip_restart(d, sd_start = c(0, 1)), "positive")
})
