# Regression tests for Julia-engine beta_family() deprecation warning (Refs #2264).
# No live Julia installation is required: helpers are tested directly and the
# public engine = "julia" path stubs `drm_julia_call_bridge()`.

test_that("Julia registry and default-label helpers handle internal 'beta' without warning", {
  withr::local_options(lifecycle_verbosity = "warning")

  expect_no_warning(
    fam <- drmTMB:::drm_julia_registry_family_object("beta")
  )
  expect_s3_class(fam, "drm_family")
  expect_identical(fam$family, "beta")
  expect_identical(fam$dpars, c("mu", "sigma"))

  expect_no_warning(
    problems <- drmTMB:::drm_julia_family_registry_problems()
  )
  expect_identical(problems, character(0L))

  expect_no_warning(
    explicit_labels <- drmTMB:::drm_julia_bridge_default_dpar_labels(
      labels = list(mu = c("(Intercept)", "x"), sigma = c("(Intercept)", "x")),
      formula = drmTMB::bf(outcome ~ x, sigma ~ x),
      family_type = "beta"
    )
  )
  expect_identical(
    explicit_labels,
    list(mu = c("(Intercept)", "x"), sigma = c("(Intercept)", "x"))
  )

  expect_no_warning(
    bare_labels <- drmTMB:::drm_julia_bridge_default_dpar_labels(
      labels = list(mu = c("(Intercept)", "x")),
      formula = drmTMB::bf(outcome ~ x),
      family_type = "beta"
    )
  )
  expect_identical(
    bare_labels,
    list(mu = c("(Intercept)", "x"), sigma = "(Intercept)")
  )
})

test_that("drmTMB(..., family = beta_family(), engine = 'julia') emits no beta() deprecation warning", {
  withr::local_options(lifecycle_verbosity = "warning")

  state <- drmTMB:::drm_julia_setup_state
  old_noticed <- state$experimental_noticed
  withr::defer(state$experimental_noticed <- old_noticed)
  state$experimental_noticed <- TRUE

  i <- seq_len(84L)
  x <- seq(-1.3, 1.3, length.out = length(i))
  mu <- stats::plogis(0.25 + 0.72 * x)
  phi <- exp(1.25 + 0.85 * x)
  u <- (((47L * i) %% 83L) + 0.5) / 83
  outcome <- stats::qbeta(u, mu * phi, (1 - mu) * phi)
  outcome[c(3L, 14L)] <- NA_real_
  dat <- data.frame(x = x, outcome = outcome)

  seen_calls <- list()
  testthat::local_mocked_bindings(
    drm_julia_call_bridge = function(formula, family, data, tree, options) {
      seen_calls[[length(seen_calls) + 1L]] <<- list(
        formula = formula,
        family = family,
        n = nrow(data),
        coef_labels = options$coef_labels
      )
      coef_names <- unlist(
        lapply(names(options$coef_labels), function(dpar) {
          paste0(dpar, "_", options$coef_labels[[dpar]])
        }),
        use.names = FALSE
      )
      p <- length(coef_names)
      n <- nrow(data)
      list(
        coef_names = coef_names,
        coefficients = seq_len(p) / 10,
        vcov = diag(0.01, p),
        loglik = 42.0,
        aic = -76.0,
        bic = -66.0,
        df = p,
        nobs = n,
        converged = TRUE,
        estim_method = "ML",
        fitted = rep(0.5, n),
        residuals = rep(0, n),
        sigma = rep(0.5, n),
        corpairs = list()
      )
    },
    .package = "drmTMB"
  )

  expect_no_warning(
    fit <- drmTMB::drmTMB(
      drmTMB::bf(outcome ~ x, sigma ~ x),
      data = dat,
      family = drmTMB::beta_family(),
      engine = "julia",
      missing = drmTMB::miss_control(response = "drop", predictor = "fail")
    )
  )
  expect_s3_class(fit, "drmTMB_julia")
  expect_identical(fit$nobs, 82L)
  expect_length(seen_calls, 1L)
  expect_identical(seen_calls[[1L]]$family, "beta")
  expect_identical(
    lapply(seen_calls[[1L]]$coef_labels, unlist),
    list(mu = c("(Intercept)", "x"), sigma = c("(Intercept)", "x"))
  )

  expect_no_warning(
    fit_bare <- drmTMB::drmTMB(
      drmTMB::bf(outcome ~ x),
      data = dat,
      family = drmTMB::beta_family(),
      engine = "julia",
      missing = drmTMB::miss_control(response = "drop", predictor = "fail")
    )
  )
  expect_s3_class(fit_bare, "drmTMB_julia")
  expect_length(seen_calls, 2L)
  expect_identical(
    lapply(seen_calls[[2L]]$coef_labels, unlist),
    list(mu = c("(Intercept)", "x"), sigma = "(Intercept)")
  )
})

test_that("direct calls to deprecated drmTMB:::beta() still emit a deprecation warning", {
  withr::local_options(lifecycle_verbosity = "warning")

  expect_warning(
    fam <- drmTMB:::beta(),
    "beta_family",
    class = "lifecycle_warning_deprecated"
  )
  expect_s3_class(fam, "drm_family")
  expect_identical(fam$family, "beta")
})
