# The scripts live outside the installed package. Only the last test needs
# JuliaCall. The other tests use native fits and the Julia result adapter.
w63_tools <- testthat::test_path("..", "..", "tools")
if (!dir.exists(w63_tools)) skip("Parity scripts are only shipped in the source tree")
w63_env <- new.env(parent = baseenv())
sys.source(file.path(w63_tools, "parity-estimator.R"), envir = w63_env)
w63_check <- w63_env$parity_validate_fit

test_that("bootstrap overlap requires two complete finite ordered intervals", {
  interval <- function(lo, hi) list(lower = lo, upper = hi)
  overlap <- w63_env$parity_bootstrap_overlap
  a <- interval(-2, 1)
  expect_true(overlap(a, interval(1, 2)))
  expect_true(overlap(a, interval(-1, 0)))
  compare <- w63_env$parity_compare_interval
  expect_false(compare(a, a)$fail_tight)
  expect_true(compare(a, interval(-2, 1 + 1e-8))$fail_tight)
  expect_true(compare(a, interval(-2, 1 + 1e-8))$pass)
  expect_false(compare(a, interval(-2, 1 + 2e-4))$pass)
  expect_false(compare(a, interval(-2 - 2e-4, 1))$pass)
  expect_false(compare(a, interval(-2, 1 + 2e-6), tol = 1e-6)$pass)
  for (bad in list(interval(0, -1), interval(NaN, 1), interval(-1, Inf))) {
    expect_error(compare(a, bad), "finite, ordered")
  }
  for (bad in list(interval(2, 3), interval(0, -1), interval(NA, 1),
                   interval(-Inf, Inf), interval(NULL, 1), interval(0, c(1, 2)))) {
    expect_false(overlap(a, bad))
    expect_false(overlap(bad, a))
  }
})

w63_pilot <- function() {
  # Load these definitions without starting a Julia session or a worker pool.
  pilot <- new.env(parent = environment())
  needed <- c("drm_rows", "fit_row", "simulate_row_response", "load_row_data",
              "row_gaussian_response_mask_data")
  for (expr in parse(file = file.path(w63_tools, "parity-p2-pilot.R"))) {
    if (is.call(expr) && identical(expr[[1L]], quote(`<-`)) &&
        as.character(expr[[2L]])[1] %in% needed) {
      eval(expr, pilot)
    }
  }
  pilot$parity_validate_fit <- w63_check
  pilot
}

test_that("the interval pilot checks fits before using them and keeps the seed mask", {
  pilot <- w63_pilot()
  pilot$simulate <- function(...) data.frame(sim_1 = 1:4)
  seed <- list(data = data.frame(x = 1:4, y = c(0, NA, 0, NA)))
  draw <- pilot$simulate_row_response("gaussian_response_mask", seed, 1L)
  expect_identical(draw$y, c(1, NA, 3, NA))
  pilot$drmTMB <- function(...) structure(list(estimator = "REML"), class = "drmTMB")
  expect_error(pilot$fit_row("gaussian_response_mask", draw, "tmb"), "estimator")
})

w63_data <- function() {
  i <- seq_len(96)
  x <- sin(.47 * i)
  data.frame(x, y = .2 + .35 * x + .21 * cos(1.87 * i) + .20 * sin(.72 * i))
}

# Construct a bridge response independently from least squares. ml_loglik is
# evaluated at the returned sigma, even when the criterion was restricted.
w63_bridge <- function(d, method) {
  X <- stats::model.matrix(~ x, d)
  qr_x <- qr(X)
  beta <- qr.coef(qr_x, d$y)
  r <- qr.resid(qr_x, d$y)
  reml <- identical(method, "REML")
  n <- nrow(X)
  df <- n - reml * ncol(X)
  s <- sqrt(sum(r^2) / df)
  ml <- sum(stats::dnorm(r, sd = s, log = TRUE))
  ll <- ml
  if (reml) {
    ll <- ml + log(2 * pi * s^2) - sum(log(abs(diag(qr.R(qr_x)))))
  }
  result <- list(
    coef_names = c("mu_(Intercept)", "mu_x", "sigma_(Intercept)"),
    coefficients = c(beta, log(s)), vcov = diag(3), nobs = n, df = 3L,
    estim_method = method, loglik = ll, ml_loglik = ml,
    infocrit_basis = tolower(method), converged = TRUE,
    fitted = d$y - r, residuals = r, sigma = rep(s, n)
  )
  if (reml) result$reml_loglik <- ll
  form <- bf(y ~ x, sigma ~ 1)
  payload <- drm_julia_bridge_payload(form, "gaussian", d, environment(), method = method)
  new_drmTMB_julia(
    result, quote(drmTMB(form, data = d, engine = "julia")),
    form, gaussian(), d, "gaussian", bridge_payload = payload
  )
}

test_that("the pilot rejects missing, inconsistent and wrong estimators before inference", {
  d <- w63_data()
  check <- function(f) w63_check(f, "julia", "ML", "gaussian_constant_scale", d)
  j <- w63_bridge(d, "ML")
  expect_silent(check(j))
  for (bad in list(NULL, NA_character_, "", "REML", "MAP", c("ML", "ML"), 1L)) {
    f <- j
    f$estimator <- f$bridge$estim_method <- bad
    expect_error(check(f), "estimator")
  }
  f <- j
  f$bridge$estim_method_other <- "ML"
  f$bridge$estim_method <- NULL
  expect_error(check(f), "estim_method")
  for (key in c("requested_REML", "effective_REML", "REML")) {
    f <- j
    f[[key]] <- TRUE
    expect_error(check(f), key)
    f[[key]] <- NULL
    expect_error(check(f), key)
  }
  f <- j
  f$bridge_payload$options$method <- "REML"
  expect_error(check(f), "method")
  f$bridge_payload$options <- list()
  expect_silent(check(f))
  for (key in c("priors", "priors_v5", "prior_contract")) {
    f <- j
    f$bridge_payload$options[[key]] <- "unexpected"
    expect_error(check(f), "prior")
  }
  f <- j
  f$bridge_payload$options <- NULL
  expect_error(check(f), "payload options")
  f <- j
  f$bridge_payload$data$y[2] <- NA
  expect_error(check(f), "payload data")
  f <- j
  f$bridge$infocrit_basis <- "reml"
  expect_error(check(f), "infocrit_basis")
  f <- j
  f$priors <- drm_priors(drm_prior_normal("mu", "x", mean = 0, sd = 1))
  expect_error(check(f), "prior")
  expect_error(check(w63_bridge(d, "REML")), "estimator")
  expect_error(w63_check(j, "tmb", "ML", "gaussian_constant_scale", d), "engine")

  t <- drmTMB(bf(y ~ x, sigma ~ 1), data = d, REML = TRUE)
  expect_error(w63_check(t, "tmb", "ML", "gaussian_constant_scale", d), "estimator")
  t$model$estimator <- "ML"
  expect_error(w63_check(t, "tmb", "REML", "gaussian_constant_scale", d), "model")
})

test_that("Gaussian parity distinguishes three likelihoods and checks the data", {
  d <- w63_data()
  check <- function(f, method, data = d) {
    w63_check(f, "julia", method, "gaussian_constant_scale", data)
  }
  ml <- w63_bridge(d, "ML")
  re <- w63_bridge(d, "REML")
  for (method in c("ML", "REML")) {
    j <- if (method == "ML") ml else re
    t <- drmTMB(bf(y ~ x, sigma ~ 1), data = d, REML = method == "REML")
    expect_silent(check(j, method))
    expect_silent(w63_check(t, "tmb", method, "gaussian_constant_scale", d))
    expect_lt(abs(j$logLik - t$logLik), 1e-7)
    expect_equal(predict(j, newdata = d["x"]), predict(t, newdata = d["x"]), tolerance = 1e-6)
  }
  expect_gt(ml$logLik - re$bridge$ml_loglik, 1e-3)
  expect_gt(re$bridge$ml_loglik - re$logLik, 1)
  f <- re
  f$bridge$ml_loglik <- ml$logLik
  expect_error(check(f, "REML"), "ml_loglik")
  f <- re
  f$logLik <- f$bridge$loglik <- f$bridge$reml_loglik <- f$bridge$ml_loglik
  expect_error(check(f, "REML"), "logLik")
  f <- re
  f$bridge$reml_loglik <- NULL
  expect_error(check(f, "REML"), "reml_loglik")
  f <- re
  f$bridge_payload$options$method <- NULL
  expect_error(check(f, "REML"), "payload method")
  f <- re
  f$coefficients$mu["x"] <- f$coefficients$mu["x"] + .01
  expect_error(check(f, "REML"), "GLS mean")
  flat <- d
  flat$x <- rep(1, nrow(flat))
  f <- re
  f$data <- f$bridge_payload$data <- flat
  expect_error(check(f, "REML", flat), "rank")
  f <- ml
  f$bridge$reml_loglik <- re$logLik
  expect_error(check(f, "ML"), "reml_loglik")
  f <- ml
  f$nobs <- nrow(d) - 1L
  expect_error(check(f, "ML"), "nobs")
  expect_error(check(ml, "ML", d[nrow(d):1, ]), "data")
})

test_that("the four interval pilot formulas reproduce their own normalized likelihoods", {
  d <- w63_data()
  g <- drmTMB(bf(y ~ x, sigma ~ x), data = d)
  expect_silent(w63_check(g, "tmb", "ML", "base_gaussian_location_scale", d))
  expect_error(w63_check(g, "tmb", "ML", "gaussian_response_mask", d), "mask")
  re <- update(g, REML = TRUE)
  expect_silent(w63_check(re, "tmb", "REML", "base_gaussian_location_scale", d))
  g$logLik <- g$logLik + 1e-4
  expect_error(w63_check(g, "tmb", "ML", "base_gaussian_location_scale", d), "logLik")
  d$y[c(2, 6, 41)] <- NA_real_
  m <- drmTMB(bf(y ~ x, sigma ~ x), data = d, missing = miss_control(response = "include"))
  expect_silent(w63_check(m, "tmb", "ML", "gaussian_response_mask", d))
  bad <- d
  bad$y[c(2, 3)] <- bad$y[c(3, 2)]
  expect_error(w63_check(m, "tmb", "ML", "gaussian_response_mask", bad), "data")
  m$missing_data$observed_y <- !is.na(bad$y)
  expect_error(w63_check(m, "tmb", "ML", "gaussian_response_mask", d), "mask")

  i <- seq_len(nrow(d))
  counts <- data.frame(x = d$x, successes = i %% 5L, failures = 2L + i %% 7L)
  b <- drmTMB(bf(cbind(successes, failures) ~ x), family = binomial(), data = counts)
  expect_silent(w63_check(b, "tmb", "ML", "plain_binomial_nonphylo", counts))
  b$logLik <- b$logLik - sum(lchoose(counts$successes + counts$failures, counts$successes))
  expect_error(w63_check(b, "tmb", "ML", "plain_binomial_nonphylo", counts), "logLik")

  pair <- data.frame(x = d$x, y1 = w63_data()$y, y2 = .3 * cos(i) + .7 * w63_data()$y)
  v <- drmTMB(bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
              family = biv_gaussian(), data = pair)
  expect_silent(w63_check(v, "tmb", "ML", "biv_gaussian_residual", pair))
  v$coefficients$rho12 <- -v$coefficients$rho12
  expect_error(w63_check(v, "tmb", "ML", "biv_gaussian_residual", pair), "logLik")
})

test_that("live: both engines evaluate the same likelihood on the same rows", {
  drm_skip_live_julia()
  pilot <- w63_pilot()
  pilot$drmjl_path <- drm_test_drmjl_path()
  compare <- function(t, j, d, route) {
    expect_lt(abs(as.numeric(logLik(t)) - as.numeric(logLik(j))), 1e-6)
    keys <- if (route == "biv_gaussian_residual") c("mu1", "mu2") else "mu"
    for (key in keys) {
      a <- predict(t, newdata = d["x"], dpar = key)
      b <- predict(j, newdata = d["x"], dpar = key)
      expect_lt(max(abs(a - b)), 1e-6)
    }
  }
  for (route in names(pilot$drm_rows)) {
    d <- pilot$load_row_data(route)
    compare(pilot$fit_row(route, d, "tmb"), pilot$fit_row(route, d, "julia"), d, route)
  }
  # A second binomial design puts almost all the trials in one tail.
  set.seed(99L)
  x <- rep(c(-2, 2), each = 20L)
  s <- rbinom(length(x), 8, ifelse(x < 0, .02, .98))
  d <- data.frame(successes = s, failures = 8L - s, x)
  route <- "plain_binomial_nonphylo"
  compare(pilot$fit_row(route, d, "tmb"), pilot$fit_row(route, d, "julia"), d, route)

  compare_gaussian <- function(form, d, route, method) {
    fit <- function(engine) {
      f <- drmTMB(form, data = d, engine = engine, REML = method == "REML")
      w63_check(f, engine, method, route, d)
    }
    compare(fit("tmb"), fit("julia"), d, route)
  }
  for (method in c("ML", "REML")) {
    compare_gaussian(bf(y ~ x, sigma ~ 1), w63_data(), "gaussian_constant_scale", method)
  }
  route <- "base_gaussian_location_scale"
  compare_gaussian(bf(y ~ x, sigma ~ x), pilot$load_row_data(route), route, "REML")
})
