# Partial response pairs through engine = "julia" for the two fixed-effect
# bivariate families. Native tests check each likelihood against an independent
# density. These tests check that the bridge keeps the measured half of a pair,
# reaches the native fit, and refuses what it cannot keep.

drm_biv_partial_fixture <- function(family) {
  set.seed(6301)
  n <- 240L
  x <- stats::rnorm(n)
  z1 <- stats::rnorm(n)
  z2 <- 0.35 * z1 + sqrt(1 - 0.35^2) * stats::rnorm(n)
  scale <- if (family == "biv_student") sqrt(7 / stats::rchisq(n, df = 7)) else 1
  dat <- data.frame(
    x = x,
    y1 = 0.2 + 0.3 * x + 0.45 * z1 * scale,
    y2 = -0.1 - 0.2 * x + 0.8 * z2 * scale
  )
  if (family == "biv_lognormal") dat[c("y1", "y2")] <- exp(dat[c("y1", "y2")])
  dat$y1[c(2L, 7L, 11L)] <- NA_real_
  dat$y2[c(5L, 7L)] <- NA_real_
  dat
}

test_that("the bridge admits partial pairs only for the bivariate routes that keep them", {
  include <- miss_control(response = "include")
  for (family in c("biv_gaussian", "biv_lognormal", "biv_student")) {
    expect_true(drm_julia_missing_supported(include, family), info = family)
  }
  for (family in c("lognormal", "student", "poisson")) {
    expect_false(drm_julia_missing_supported(include, family), info = family)
  }
})

test_that("the bridge refuses a missing predictor before Julia starts", {
  local_mocked_bindings(
    drm_julia_setup = function(...) stop("Julia was started"),
    drm_julia_call_bridge = function(...) stop("Julia was called")
  )
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    dat$x[3L] <- NA_real_
    expect_error(
      drmTMB(bf(mu1 = y1 ~ x, mu2 = y2 ~ x), family = get(family)(), data = dat,
             missing = miss_control(response = "include"), engine = "julia"),
      "complete predictor columns", info = family
    )
  }
})

# Inputs the bridge cannot keep are refused in R, before Julia starts. The
# mocks make a call that reaches Julia fail with a different message, so a
# passing expectation also shows that Julia was never started.
drm_biv_partial_refusal <- function(family, data, formula = NULL, ..., missing = NULL) {
  testthat::local_mocked_bindings(
    drm_julia_setup = function(...) stop("Julia was started"),
    drm_julia_call_bridge = function(...) stop("Julia was called"),
    .env = parent.frame()
  )
  if (is.null(formula)) formula <- bf(mu1 = y1 ~ x, mu2 = y2 ~ x)
  if (is.null(missing)) missing <- miss_control(response = "include")
  drmTMB(formula, family = get(family)(), data = data, missing = missing,
         engine = "julia", ...)
}

test_that("the bridge refuses data with no complete response pair, as native does", {
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    dat$y1[1:120] <- NA_real_
    dat$y2[121:240] <- NA_real_
    expect_error(drm_biv_partial_refusal(family, dat),
                 "At least one complete response pair", info = family)
    expect_error(
      drmTMB(bf(mu1 = y1 ~ x, mu2 = y2 ~ x), family = get(family)(), data = dat,
             missing = miss_control(response = "include")),
      "At least one complete response pair", info = paste(family, "native")
    )
    # One complete pair is enough to get past this check.
    dat$y1[121L] <- 1
    dat$y2[121L] <- 1
    expect_error(drm_biv_partial_refusal(family, dat), "Julia was", info = family)
  }
})

test_that("the bridge refuses mvbind() with partial pairs and names the mu1 and mu2 form", {
  for (family in c("biv_lognormal", "biv_student")) {
    expect_error(
      drm_biv_partial_refusal(family, drm_biv_partial_fixture(family),
                              formula = bf(mvbind(y1, y2) ~ x)),
      "mu1 = y1 ~ x.*mu2 = y2 ~ x", info = family
    )
  }
})

test_that("the bridge refuses a transformed response with partial pairs", {
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    dat$z <- 1
    expect_error(
      drm_biv_partial_refusal(family, dat,
                              formula = bf(mu1 = log(y1 + z) ~ x, mu2 = y2 ~ x)),
      "log\\(y1 \\+ z\\).*not a column", info = family
    )
  }
})

test_that("the bridge refuses infinite responses, and NaN counts as missing", {
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    inf <- dat
    inf$y1[3L] <- Inf
    expect_error(drm_biv_partial_refusal(family, inf), "infinite", info = family)
    nan <- dat
    nan$y1[3L] <- NaN
    expect_error(drm_biv_partial_refusal(family, nan), "Julia was", info = family)
  }
})

test_that("the bridge refuses weights with partial pairs", {
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    expect_error(
      drm_biv_partial_refusal(family, dat, weights = rep(1, nrow(dat))),
      "weights", info = family
    )
  }
})

test_that("native partial-pair fits refuse missing predictors in plain words", {
  for (family in c("biv_lognormal", "biv_student")) {
    dat <- drm_biv_partial_fixture(family)
    dat$x[3L] <- NA_real_
    err <- tryCatch(
      drmTMB(bf(mu1 = y1 ~ x, mu2 = y2 ~ x), family = get(family)(), data = dat,
             missing = miss_control(response = "include")),
      error = function(e) conditionMessage(e)
    )
    expect_match(err, "predictor", info = family)
    expect_false(grepl("Gaussian|MD2", err), info = family)
  }
})

test_that("the bridge refuses a backend that dropped a measured half-pair", {
  # 239 of the 240 rows have a measured response. A complete-case fit has 236.
  local_mocked_bindings(drm_julia_call_bridge = function(...) list(nobs = 236L))
  expect_error(
    drmTMB(bf(mu1 = y1 ~ x, mu2 = y2 ~ x), family = biv_student(),
           data = drm_biv_partial_fixture("biv_student"),
           missing = miss_control(response = "include"), engine = "julia"),
    "did not retain the expected bivariate response rows"
  )
})

test_that("the bridge residual refusal names the type that works and leaves other fits alone", {
  # No live Julia needed: the refusal reads only the model type.
  fake_fit <- function(model_type) {
    structure(list(model = list(model_type = model_type)),
              class = c("drmTMB_julia", "drmTMB"))
  }
  for (family in c("biv_lognormal", "biv_student")) {
    for (type in c("pearson", "quantile")) {
      err <- expect_error(
        stats::residuals(fake_fit(family), type = type),
        class = "drmTMB_julia_biv_residual_type"
      )
      message <- gsub("\\s+", " ", conditionMessage(err))
      expect_match(
        message,
        paste0("\"", type, "\" residuals are not available for a \"", family,
               "\" fit from `engine = \"julia\"`."),
        fixed = TRUE
      )
      expect_match(message, "Only `type = \"response\"` is available.", fixed = TRUE)
    }
  }
  # A univariate bridge fit keeps the old behaviour: the plain match.arg error.
  err <- expect_error(stats::residuals(fake_fit("gaussian"), type = "pearson"))
  expect_false(inherits(err, "drmTMB_julia_biv_residual_type"))
  expect_match(conditionMessage(err), "should be")
  # A bridge object whose model type cannot be recovered, or has length two,
  # also keeps the old message and never fails with a length-zero condition.
  no_type <- structure(list(), class = c("drmTMB_julia", "drmTMB"))
  two_types <- fake_fit(c("biv_lognormal", "biv_student"))
  for (odd in list(no_type, two_types)) {
    for (type in c("pearson", "quantile")) {
      err <- expect_error(stats::residuals(odd, type = type))
      expect_false(inherits(err, "drmTMB_julia_biv_residual_type"))
      expect_match(conditionMessage(err), "should be")
      expect_no_match(conditionMessage(err), "length zero")
    }
  }
})

drm_biv_partial_roundtrip <- function(family) {
  callr::r(
    function(pkg, jl_path, dat, family) {
      julia_home <- Sys.getenv("DRM_JL_JULIA_HOME", Sys.getenv("JULIA_HOME", ""))
      if (nzchar(julia_home)) Sys.setenv(JULIA_HOME = julia_home)
      options(drmTMB.DRM.jl.path = jl_path)
      Sys.setenv(DRM_JL_PATH = jl_path)
      suppressMessages(pkgload::load_all(pkg, quiet = TRUE))
      fit <- function(engine, response) {
        drmTMB::drmTMB(
          drmTMB::bf(mu1 = y1 ~ x, mu2 = y2 ~ x), family = getExportedValue("drmTMB", family)(),
          data = dat, engine = engine, missing = drmTMB::miss_control(response = response)
        )
      }
      native <- fit("tmb", "include")
      julia <- fit("julia", "include")
      complete <- fit("julia", "drop")
      columns <- function(x) unname(do.call(cbind, unname(x[c("mu1", "mu2")])))
      refusal <- function(type) {
        tryCatch({ stats::residuals(julia, type = type)
                   list(message = "RETURNED", classes = character()) },
                 error = function(e) {
                   list(message = gsub("\\s+", " ", conditionMessage(e)),
                        classes = class(e))
                 })
      }
      raw_residuals <- stats::residuals(julia, type = "response")
      list(
        nobs = c(native = stats::nobs(native), julia = stats::nobs(julia),
                 complete = stats::nobs(complete)),
        loglik = c(native = as.numeric(stats::logLik(native)),
                   julia = as.numeric(stats::logLik(julia)),
                   complete = as.numeric(stats::logLik(complete))),
        coef_native = lapply(stats::coef(native), as.numeric),
        coef_julia = lapply(stats::coef(julia), as.numeric),
        fitted_native = unname(as.matrix(stats::fitted(native))),
        fitted_julia = columns(stats::fitted(julia)),
        residuals_native = unname(as.matrix(stats::residuals(native))),
        residuals_julia = columns(stats::residuals(julia, type = "response")),
        pearson = refusal("pearson"), quantile = refusal("quantile"),
        fitted_names = names(stats::fitted(julia)),
        sigma_names = names(stats::sigma(julia)),
        bridge_shape = list(
          is_list = is.list(raw_residuals), is_matrix = is.matrix(raw_residuals),
          names = names(raw_residuals),
          numeric = vapply(raw_residuals, is.numeric, logical(1L)),
          lengths = lengths(raw_residuals)
        ),
        native_shape = list(
          is_matrix = is.matrix(stats::residuals(native)),
          colnames = colnames(stats::residuals(native))
        ),
        converged = drmTMB::is_converged(julia)
      )
    },
    args = list(
      pkg = normalizePath(testthat::test_path("..", ".."), mustWork = TRUE),
      jl_path = drm_test_drmjl_path(), dat = drm_biv_partial_fixture(family),
      family = family
    ),
    error = "stack"
  )
}

for (family in c("biv_lognormal", "biv_student")) {
  test_that(paste(family, "partial pairs agree between engine = 'julia' and engine = 'tmb'"), {
    drm_skip_live_julia()
    testthat::skip_if_not_installed("JuliaCall")
    testthat::skip_if_not_installed("callr")
    testthat::skip_if_not_installed("pkgload")

    out <- drm_biv_partial_roundtrip(family)
    dat <- drm_biv_partial_fixture(family)
    response <- unname(as.matrix(dat[c("y1", "y2")]))

    expect_true(out$converged)
    expect_equal(unname(out$nobs), c(239, 239, 236))
    expect_lt(abs(out$loglik[["julia"]] - out$loglik[["native"]]), 1e-4)
    # The complete-pair fit is a different target, so the check above can fail.
    expect_gt(abs(out$loglik[["complete"]] - out$loglik[["native"]]), 0.1)
    expect_setequal(names(out$coef_julia), names(out$coef_native))
    for (block in names(out$coef_native)) {
      expect_lt(max(abs(out$coef_julia[[block]] - out$coef_native[[block]])), 1e-4)
    }

    expect_identical(dim(out$fitted_julia), c(240L, 2L))
    expect_lt(max(abs(out$fitted_julia - out$fitted_native)), 1e-3)
    expect_identical(is.na(out$residuals_julia), is.na(response))
    expect_equal(out$residuals_julia, response - out$fitted_julia, tolerance = 1e-10)
    expect_equal(out$residuals_julia, out$residuals_native, tolerance = 1e-3)

    # The bridge returns a list of two numeric vectors, native R a matrix.
    expect_true(out$bridge_shape$is_list)
    expect_false(out$bridge_shape$is_matrix)
    # The order is the same on every Julia version: mu1, then mu2.
    expect_identical(out$bridge_shape$names, c("mu1", "mu2"))
    expect_identical(out$fitted_names, c("mu1", "mu2"))
    expect_identical(
      out$sigma_names,
      if (family == "biv_student") {
        c("sigma1", "sigma2", "nu", "rho12")
      } else {
        c("sigma1", "sigma2", "rho12")
      }
    )
    expect_true(all(out$bridge_shape$numeric))
    expect_identical(unname(out$bridge_shape$lengths), c(240L, 240L))
    expect_true(out$native_shape$is_matrix)
    expect_identical(out$native_shape$colnames, c("y1", "y2"))

    # Pearson and quantile are refused with a message that names the family,
    # the engine and the one type that works.
    for (type in c("pearson", "quantile")) {
      refused <- out[[type]]
      expect_false(identical(refused$message, "RETURNED"), info = type)
      expect_true("drmTMB_julia_biv_residual_type" %in% refused$classes, info = type)
      expect_match(
        refused$message,
        paste0("\"", type, "\" residuals are not available for a \"", family,
               "\" fit from `engine = \"julia\"`."),
        fixed = TRUE, info = type
      )
      expect_match(
        refused$message,
        "Only `type = \"response\"` is available. It returns a list of two named vectors, `mu1` and `mu2`, of observed minus fitted values.",
        fixed = TRUE, info = type
      )
    }
  })
}
