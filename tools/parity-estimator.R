# The interval pilots compare unpenalized fits on fixed, known designs.
# Validate each fit against the request, not against the other fit's label.
# Keep the function self-contained so the PSOCK workers run the same checks.
parity_validate_fit <- function(fit, engine, method, route, data) {
  fail <- function(field) {
    stop(sprintf("%s (%s, %s): inconsistent %s", route, engine, method, field),
         call. = FALSE)
  }
  require_equal <- function(value, expected, field) {
    if (!identical(value, expected)) fail(field)
  }
  check_number <- function(value, expected, field) {
    if (!is.numeric(value) || length(value) != 1L || !is.finite(value) ||
        !is.finite(expected) || abs(value - expected) > 1e-7) fail(field)
  }
  if (!identical(method, "ML") && !identical(method, "REML")) fail("requested method")
  reml <- identical(method, "REML")
  julia <- identical(engine, "julia")
  native <- identical(engine, "tmb") && inherits(fit, "drmTMB")
  if (!native && !(julia && inherits(fit, "drmTMB_julia"))) fail("engine")
  require_equal(fit[["estimator"]], method, "estimator")
  require_equal(fit[["REML"]], reml, "REML flag")
  if (!is.null(fit[["priors"]]) || !is.null(fit[["penalty"]])) fail("prior or penalty")
  if (julia) {
    bridge <- fit[["bridge"]]
    require_equal(fit[["requested_REML"]], reml, "requested_REML")
    require_equal(fit[["effective_REML"]], reml, "effective_REML")
    require_equal(bridge[["estim_method"]], method, "bridge estim_method")
    require_equal(bridge[["infocrit_basis"]], tolower(method), "infocrit_basis")
    # ML is the default when the bridge omits the method option.
    payload <- fit[["bridge_payload"]]
    options <- payload[["options"]]
    if (!is.list(options) || (length(options) && is.null(names(options)))) fail("payload options")
    if (any(grepl("^prior", names(options)))) fail("payload prior")
    if (reml || "method" %in% names(options)) {
      require_equal(options[["method"]], method, "payload method")
    }
    if (!reml && !is.null(bridge[["reml_loglik"]])) fail("unexpected reml_loglik")
  } else {
    require_equal(fit[["model"]][["estimator"]], method, "model estimator")
  }

  # Compare the ordered observations, including the positions of missing
  # responses. nobs alone cannot distinguish masks of the same size.
  gaussian <- route %in% c("base_gaussian_location_scale", "gaussian_response_mask",
                            "gaussian_constant_scale")
  columns <- switch(route,
    base_gaussian_location_scale = , gaussian_response_mask = ,
    gaussian_constant_scale = c("x", "y"),
    plain_binomial_nonphylo = c("x", "successes", "failures"),
    biv_gaussian_residual = c("x", "y1", "y2"),
    fail("route")
  )
  masked <- identical(route, "gaussian_response_mask")
  if (reml && (!gaussian || masked)) fail("REML route")
  same_values <- function(v, x) is.numeric(v) && identical(as.numeric(v), as.numeric(x))
  for (key in columns) {
    x <- data[[key]]
    if (!is.numeric(x) || any(is.infinite(x)) ||
        (anyNA(x) && !(masked && key == "y"))) fail(paste("data column", key))
    if (!same_values(fit[["data"]][[key]], x)) fail(paste("data column", key))
    if (julia && !same_values(payload[["data"]][[key]], x)) fail(paste("payload data column", key))
  }
  observed <- if (masked) !is.na(data$y) else rep(TRUE, nrow(data))
  if (masked) {
    if (all(observed) || !any(observed)) fail("response mask")
    if (native) require_equal(fit$missing_data$observed_y, observed, "response mask")
  }
  if (!isTRUE(stats::nobs(fit) == sum(observed))) fail("nobs")
  if (julia) check_number(bridge[["nobs"]], sum(observed), "bridge nobs")

  # Reconstruct the predictor independently of predict(), using named
  # coordinates. Check population predictions on every row, even masked ones.
  X <- cbind("(Intercept)" = 1, x = data$x)
  blocks <- stats::coef(fit)
  eta <- function(key, slope = TRUE) {
    b <- blocks[[key]]
    design <- if (slope) X else X[, 1L, drop = FALSE]
    if (!is.numeric(b) || any(!is.finite(b)) ||
        !identical(sort(names(b)), sort(colnames(design)))) fail(paste(key, "coefficients"))
    as.numeric(design %*% b[colnames(design)])
  }
  check_prediction <- function(key, expected) {
    got <- stats::predict(fit, newdata = data["x"], dpar = key)
    if (length(got) != nrow(data) || any(!is.finite(got)) ||
        !isTRUE(max(abs(got - expected)) <= 1e-9)) fail(paste(key, "prediction"))
  }

  if (gaussian) {
    mu <- eta("mu")
    sigma <- exp(eta("sigma", route != "gaussian_constant_scale"))
    check_prediction("mu", mu)
    check_prediction("sigma", sigma)
    ml <- sum(stats::dnorm(data$y[observed], mu[observed], sigma[observed], log = TRUE))
    target <- ml
    if (reml) {
      # Integrate beta with the flat measure d beta. The residual quadratic
      # uses the GLS solution; the QR diagonal gives half log|X' V^-1 X|.
      q <- qr(X / sigma)
      if (q$rank != ncol(X)) fail("REML design rank")
      gls <- qr.coef(q, data$y / sigma)
      if (max(abs(mu - as.numeric(X %*% gls))) > 1e-7) fail("REML GLS mean")
      rss <- sum(qr.resid(q, data$y / sigma)^2)
      target <- -0.5 * ((nrow(X) - q$rank) * log(2 * pi) + rss) -
        sum(log(sigma)) - sum(log(abs(diag(qr.R(q)))))
    }
  } else if (route == "plain_binomial_nonphylo") {
    e <- eta("mu")
    check_prediction("mu", stats::plogis(e))
    # Retain the trial normalizer and both log tails even near separation.
    s <- data$successes
    f <- data$failures
    ml <- target <- sum(lchoose(s + f, s) + s * stats::plogis(e, log.p = TRUE) +
                         f * stats::plogis(-e, log.p = TRUE))
  } else {
    mu1 <- eta("mu1")
    mu2 <- eta("mu2")
    s1 <- exp(eta("sigma1", FALSE))
    s2 <- exp(eta("sigma2", FALSE))
    check_prediction("mu1", mu1)
    check_prediction("mu2", mu2)
    check_prediction("sigma1", s1)
    check_prediction("sigma2", s2)
    # Each engine's likelihood uses its own bound on residual correlation.
    guard <- if (julia) 0.99999999 else 0.999999
    rho <- guard * tanh(eta("rho12", FALSE))
    conditional <- mu2 + rho * s2 * (data$y1 - mu1) / s1
    ml <- target <- sum(stats::dnorm(data$y1, mu1, s1, log = TRUE) +
                         stats::dnorm(data$y2, conditional, s2 * sqrt(1 - rho^2), log = TRUE))
  }

  check_number(as.numeric(stats::logLik(fit)), target, "logLik")
  if (julia) {
    check_number(bridge[["loglik"]], target, "bridge loglik")
    # This is the full likelihood at the returned coordinates, *not* the
    # optimum of a separate ML fit.
    check_number(bridge[["ml_loglik"]], ml, "bridge ml_loglik")
    if (reml) check_number(bridge[["reml_loglik"]], target, "bridge reml_loglik")
  }
  invisible(fit)
}

parity_valid_interval <- function(x) {
  finite <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)
  finite(x[["lower"]]) && finite(x[["upper"]]) && x$lower <= x$upper
}

# Both Wald and profile endpoints enter the univariate control in
# docs/dev-log/evidence/julia-r-parity/p2-g3/manifest.md. Use exactly the
# same measured differences for the ordinary and tightened tolerances.
parity_compare_interval <- function(a, b, tol = 1e-4) {
  if (!parity_valid_interval(a) || !parity_valid_interval(b)) {
    stop("Expected one finite, ordered interval per engine.", call. = FALSE)
  }
  delta <- abs(c(a$lower - b$lower, a$upper - b$upper))
  list(delta = delta, pass = all(delta <= tol), fail_tight = any(delta > 1e-9))
}

# The engines use different random number streams for bootstrap draws.
parity_bootstrap_overlap <- function(a, b) {
  parity_valid_interval(a) && parity_valid_interval(b) &&
    max(a$lower, b$lower) <= min(a$upper, b$upper)
}
