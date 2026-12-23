# #1892: logLik(), AIC(), and BIC() warn when convergence_status() is not converged
# but still return the same finite values.

boundary_re_fit <- function() {
  set.seed(20261016)
  g <- factor(rep(seq_len(8), each = 25))
  u <- stats::rnorm(nlevels(g), sd = 0.8)
  fit <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1),
    data = data.frame(
      y = stats::rnorm(length(g), sd = 0.4) + u[g],
      x = stats::rnorm(length(g)),
      g = g
    )
  )
  fit$sdpars$mu[[1L]] <- 1e-8
  fit
}

# A separated binomial fit: the optimizer finishes but no finite MLE exists.
separated_fit <- function() {
  set.seed(20261016)
  x <- stats::rnorm(50)
  d <- data.frame(y = as.integer(x > 0), x = x)
  suppressWarnings(drmTMB(bf(y ~ x), family = binomial(), data = d))
}

test_that("logLik/AIC/BIC/aicc do not warn on a boundary fit (#1879)", {
  fit <- boundary_re_fit()
  expect_identical(convergence_status(fit), "boundary")
  expect_no_warning(ll <- stats::logLik(fit))
  expect_equal(as.numeric(ll), as.numeric(fit$logLik))
  expect_no_warning(a <- AIC(fit))
  expect_equal(a, as.numeric(-2 * ll + 2 * attr(ll, "df")))
  expect_no_warning(b <- BIC(fit))
  expect_equal(b, as.numeric(-2 * ll + log(fit$nobs) * attr(ll, "df")))
  expect_no_warning(aicc(fit))
})

# The issue's NB2 fixture (seed 11) sits at the Poisson limit and now reads
# "boundary" (#1535), so a separated binomial fit is the degenerate case here.
test_that("logLik/AIC/BIC warn on a degenerate fit but return finite values (#1892)", {
  fit <- separated_fit()
  expect_identical(convergence_status(fit), "degenerate")
  expect_warning(ll <- stats::logLik(fit), "degenerate")
  expect_equal(as.numeric(ll), as.numeric(fit$logLik))
  expect_warning(a <- AIC(fit), "degenerate")
  expect_equal(a, as.numeric(-2 * ll + 2 * attr(ll, "df")))
  expect_warning(b <- BIC(fit), "degenerate")
  expect_equal(b, as.numeric(-2 * ll + log(fit$nobs) * attr(ll, "df")))
})

count_ic_convergence_warnings <- function(expr) {
  n <- 0L
  withCallingHandlers(
    expr,
    drmTMB_ic_convergence_warning = function(w) {
      n <<- n + 1L
      invokeRestart("muffleWarning")
    },
    warning = function(w) invokeRestart("muffleWarning")
  )
  n
}

test_that("logLik/AIC/BIC/aicc warn exactly once on a native degenerate fit (#1892)", {
  fit <- separated_fit()
  expect_identical(count_ic_convergence_warnings(stats::logLik(fit)), 1L)
  expect_identical(count_ic_convergence_warnings(AIC(fit)), 1L)
  expect_identical(count_ic_convergence_warnings(BIC(fit)), 1L)
  expect_identical(count_ic_convergence_warnings(aicc(fit)), 1L)
  expect_identical(count_ic_convergence_warnings(AIC(fit, fit)), 1L)
  # In a table, a boundary fit is not named beside the degenerate one.
  expect_warning(
    AIC(boundary_re_fit(), fit),
    "in \"degenerate\"",
    class = "drmTMB_ic_convergence_warning"
  )
})

test_that("internal readers of the log-likelihood do not raise the IC warning (#1892)", {
  fit <- boundary_re_fit()
  # A status that logLik() itself warns about; the internal readers must not.
  fit$opt$convergence <- 1L
  expect_identical(count_ic_convergence_warnings(stats::logLik(fit)), 1L)
  expect_identical(count_ic_convergence_warnings(sm <- summary(fit)), 0L)
  expect_identical(
    count_ic_convergence_warnings(utils::capture.output(print(sm))),
    0L
  )
  expect_identical(count_ic_convergence_warnings(dev <- deviance(fit)), 0L)
  expect_equal(dev, -2 * as.numeric(fit$logLik))
  reduced <- drmTMB(bf(y ~ x, sigma ~ 1), data = fit$data)
  expect_identical(count_ic_convergence_warnings(tab <- anova(reduced, fit)), 0L)
  expect_s3_class(tab, "data.frame")
  expect_identical(
    count_ic_convergence_warnings(lrt_boundary(fit, reduced)),
    0L
  )
})

test_that("logLik/AIC/BIC/aicc warn exactly once on an engine = 'julia' fit (#1892)", {
  stub <- structure(
    list(
      logLik = -100,
      df = 3L,
      nobs = 50L,
      estimator = "ML",
      REML = FALSE,
      coefficients = list(
        mu = c("(Intercept)" = 0.1, x = 0.1),
        sigma = c("(Intercept)" = 0)
      ),
      opt = list(convergence = 1L)
    ),
    class = "drmTMB_julia"
  )
  expect_identical(convergence_status(stub), "not_converged")
  expect_identical(count_ic_convergence_warnings(ll <- stats::logLik(stub)), 1L)
  expect_identical(count_ic_convergence_warnings(a <- stats::AIC(stub)), 1L)
  expect_equal(a, 206)
  expect_identical(count_ic_convergence_warnings(b <- stats::BIC(stub)), 1L)
  expect_equal(b, 200 + 3 * log(50))
  expect_identical(count_ic_convergence_warnings(ac <- aicc(stub)), 1L)
  expect_equal(ac, 206 + 2 * 3 * 4 / (50 - 3 - 1))
  stub2 <- stub
  expect_identical(count_ic_convergence_warnings(tab <- stats::AIC(stub, stub2)), 1L)
  expect_identical(rownames(tab), c("stub", "stub2"))
  expect_equal(tab$AIC, c(206, 206))
  expect_identical(count_ic_convergence_warnings(deviance(stub)), 0L)
  ok <- stub
  ok$opt$convergence <- 0L
  ok$vcov <- diag(3) * 0.01
  expect_identical(count_ic_convergence_warnings(stats::AIC(ok)), 0L)
})
