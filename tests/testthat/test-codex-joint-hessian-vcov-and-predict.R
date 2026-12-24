codex_joint_fit <- function(status = "observed_information_inverse") {
  labels <- c("mu:(Intercept)", "mu:x", "sigma:(Intercept)")
  V <- diag(c(0.25, 0.09, 0.04))
  dimnames(V) <- list(labels, labels)
  ok <- identical(status, "observed_information_inverse")
  structure(
    list(
      coefficients = list(
        mu = c(`(Intercept)` = 1, x = 2),
        sigma = c(`(Intercept)` = log(2))
      ),
      coef_vector = stats::setNames(c(1, 2, log(2)), labels),
      vcov = V,
      fitted = c(1, 3, 5),
      sigma = rep(2, 3),
      model = list(model_type = "gaussian", dpars = c("mu", "sigma")),
      bridge_payload = list(observed_y = rep(TRUE, 3)),
      uncertainty = list(status = if (ok) "ok" else status, se = ok),
      joint = list(
        labels = labels,
        blocks = c("mu", "mu", "sigma"),
        terms = c("(Intercept)", "x", "(Intercept)"),
        natural_sd = rep(FALSE, 3),
        raw_vcov = V,
        covariance_status = status,
        predictor = "bernoulli",
        variable = "x",
        predictor_levels = c("no", "yes")
      )
    ),
    class = c("drmTMB_julia_joint", "drmTMB_julia")
  )
}

testthat::test_that("failed joint Hessians do not expose diagnostic covariance for inference", {
  for (status in c("hessian_not_positive_definite", "hessian_unavailable")) {
    fit <- codex_joint_fit(status)
    stored <- fit$vcov
    V <- stats::vcov(fit)
    testthat::expect_identical(dim(V), dim(stored))
    testthat::expect_identical(dimnames(V), dimnames(stored))
    testthat::expect_true(all(is.na(V)))
    testthat::expect_identical(fit$vcov, stored)
    testthat::expect_identical(fit$joint$raw_vcov, stored)

    for (dpar in c("mu", "sigma")) {
      block <- stats::vcov(fit, dpar = dpar)
      reference <- stats::vcov(codex_joint_fit(), dpar = dpar)
      testthat::expect_identical(dim(block), dim(reference))
      testthat::expect_identical(dimnames(block), dimnames(reference))
      testthat::expect_true(all(is.na(block)))
    }
    testthat::expect_error(stats::vcov(fit, dpar = "unknown"))
    se <- summary(fit)$coefficients$std.error
    testthat::expect_length(se, nrow(stored))
    testthat::expect_true(all(is.na(se)))
    conf_status <- stats::confint(fit)$conf.status
    testthat::expect_length(conf_status, nrow(stored))
    testthat::expect_true(all(conf_status == "unavailable"))

    row <- drmTMB:::check_julia_bridge_standard_errors(fit)
    testthat::expect_identical(row$check, "bridge_standard_errors")
    testthat::expect_identical(row$status, "warning")
    testthat::expect_match(row$value, "unavailable=3")
  }
})

testthat::test_that("joint covariance preserves missing and successful covariance contracts", {
  fit <- codex_joint_fit("hessian_unavailable")
  fit$vcov <- NULL
  testthat::expect_null(stats::vcov(fit))
  testthat::expect_null(drmTMB:::check_julia_bridge_standard_errors(fit))

  fit <- codex_joint_fit("hessian_unavailable")
  fit$vcov[] <- NaN
  testthat::expect_identical(stats::vcov(fit), fit$vcov)
  testthat::expect_identical(
    drmTMB:::check_julia_bridge_standard_errors(fit)$status, "warning"
  )

  fit <- codex_joint_fit()
  testthat::expect_identical(stats::vcov(fit), fit$vcov)
  testthat::expect_equal(unname(stats::vcov(fit, dpar = "mu")), diag(c(0.25, 0.09)))
  testthat::expect_identical(
    drmTMB:::check_julia_bridge_standard_errors(fit)$status, "ok"
  )
  fit$vcov[1, 1] <- -1
  testthat::expect_identical(
    drmTMB:::check_julia_bridge_standard_errors(fit)$status, "warning"
  )
})

testthat::test_that("named joint prediction selectors match unnamed selectors", {
  fit <- codex_joint_fit()
  for (dpar in c("mu", "sigma")) {
    for (type in c("response", "link")) {
      testthat::expect_identical(
        stats::predict(fit, dpar = c(target = dpar), type = type),
        stats::predict(fit, dpar = dpar, type = type)
      )
    }
  }
  testthat::expect_identical(stats::predict(fit, dpar = c(target = "mu")), fit$fitted)
  testthat::expect_identical(
    stats::predict(fit, dpar = c(target = "sigma"), type = "link"), log(fit$sigma)
  )
  testthat::expect_error(
    stats::predict(fit, dpar = c(target = "mu"), newdata = data.frame(z = 1)),
    "modelled binary predictor"
  )
  testthat::expect_error(
    stats::predict(fit, dpar = c(target = "other")), "mu and sigma"
  )
  testthat::expect_error(
    stats::predict(fit, dpar = c("mu", "sigma")), "mu and sigma"
  )
})
