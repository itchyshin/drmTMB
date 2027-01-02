# Wave-1 r_bridge_status promotion (experimental -> partial) and live parity
# receipt for general_covariance_structured (2027-01-02, Refs #544).

test_that("general_covariance_structured is locked at r_bridge_status=partial and claim_status=covered", {
  registry <- drmTMB:::drm_julia_capability_comparison()
  row <- registry[registry$capability_id == "general_covariance_structured", , drop = FALSE]

  expect_identical(nrow(row), 1L)
  expect_identical(row$r_bridge_status, "partial")
  expect_identical(row$claim_status, "covered")
  expect_true(grepl(
    "PROMOTED r_bridge_status experimental -> partial 2027-01-02",
    row$claim_boundary,
    fixed = TRUE
  ))
  expect_true(grepl("test-julia-general-cov-bridge.R", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("SE_PASS", row$claim_boundary, fixed = TRUE))
  expect_true(grepl("NOT interval coverage", row$claim_boundary, fixed = TRUE))

  inst_path <- system.file("extdata", "julia-capabilities.tsv", package = "drmTMB")
  if (!nzchar(inst_path)) {
    inst_path <- testthat::test_path("..", "..", "inst", "extdata", "julia-capabilities.tsv")
  }
  expect_true(nzchar(inst_path) && file.exists(inst_path))
  inst_tbl <- utils::read.delim(
    inst_path,
    stringsAsFactors = FALSE,
    check.names = FALSE,
    quote = "",
    encoding = "UTF-8"
  )
  inst_row <- inst_tbl[inst_tbl$capability_id == "general_covariance_structured", , drop = FALSE]
  expect_identical(nrow(inst_row), 1L)
  expect_identical(inst_row$r_bridge_status, "partial")
  expect_identical(inst_row$claim_status, "covered")
})

test_that("general_covariance_structured runs unopted non-interactively and passes relmat SE/post-fit smoke", {
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")

  sub_script <- tempfile(fileext = ".R")
  on.exit(unlink(sub_script), add = TRUE)
  writeLines(c(
    "suppressMessages(library(drmTMB))",
    "set.seed(20260624L)",
    "n_id <- 12L; n_each <- 4L; ids <- paste0('id_', seq_len(n_id))",
    "M <- matrix(stats::rnorm(n_id * n_id), n_id, n_id)",
    "K0 <- crossprod(M) / n_id + diag(n_id); d0 <- sqrt(diag(K0)); K <- K0 / outer(d0, d0)",
    "dimnames(K) <- list(ids, ids)",
    "id <- factor(rep(ids, each = n_each), levels = ids); x <- stats::rnorm(length(id))",
    "u <- as.vector(t(chol(K)) %*% stats::rnorm(n_id, sd = 0.5)); names(u) <- ids",
    "dat <- data.frame(y = 0.2 + 0.6 * x + u[as.character(id)] + stats::rnorm(length(id), 0, 0.35), x = x, id = id)",
    "fit <- drmTMB(bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1), family = stats::gaussian(), data = dat, engine = 'julia')",
    "stopifnot(inherits(fit, 'drmTMB_julia'), isTRUE(is_converged(fit)), is.finite(as.numeric(stats::logLik(fit))))",
    "cat('UNOPTED_GENERAL_COV_OK\\n')"
  ), sub_script)

  rscript_bin <- file.path(R.home("bin"), "Rscript")
  out <- system2(
    rscript_bin,
    args = c("--no-init-file", sub_script),
    stdout = TRUE,
    stderr = TRUE,
    env = c(
      "DRMTMB_JULIA_TESTS=",
      "NOT_CRAN=",
      "_R_CHECK_PACKAGE_NAME_=",
      "TESTTHAT_IS_CHECKING="
    )
  )
  status <- attr(out, "status")
  expect_true(is.null(status) || identical(status, 0L), info = paste(out, collapse = "\n"))
  expect_true(any(grepl("UNOPTED_GENERAL_COV_OK", out, fixed = TRUE)), info = paste(out, collapse = "\n"))

  set.seed(20260624L)
  n_id <- 16L
  n_each <- 4L
  ids <- paste0("id_", seq_len(n_id))
  M <- matrix(stats::rnorm(n_id * n_id), n_id, n_id)
  K0 <- crossprod(M) / n_id + diag(n_id)
  d0 <- sqrt(diag(K0))
  K <- K0 / outer(d0, d0)
  dimnames(K) <- list(ids, ids)
  id <- factor(rep(ids, each = n_each), levels = ids)
  n <- length(id)
  x <- stats::rnorm(n)
  u <- as.vector(t(chol(K)) %*% stats::rnorm(n_id, sd = 0.55))
  names(u) <- ids
  eta <- 0.25 + 0.55 * x + u[as.character(id)]

  check_pair <- function(form, fam, dat, label) {
    ft <- drmTMB(form, family = fam, data = dat, engine = "tmb")
    fj <- drmTMB(form, family = fam, data = dat, engine = "julia")
    st <- sqrt(diag(as.matrix(stats::vcov(ft))))
    sj <- sqrt(diag(as.matrix(stats::vcov(fj))))
    names(sj) <- sub("^([^_]+)_", "\\1:", names(sj))
    common <- intersect(names(st), names(sj))
    expect_true(is_converged(ft) && is_converged(fj), info = label)
    expect_lt(max(abs(unlist(stats::coef(ft)) - unlist(stats::coef(fj)))), 1e-5)
    expect_lt(abs(as.numeric(stats::logLik(ft)) - as.numeric(stats::logLik(fj))), 1e-6)
    expect_lt(max(abs(st[common] - sj[common]) / pmax(abs(st[common]), 1e-12)), 1e-3)
    expect_lt(abs(unname(ft$sdpars$mu[[1L]]) - unname(fj$sdpars$mu[[1L]])), 1e-5)
    expect_length(stats::fitted(fj), n)
    expect_true(all(is.finite(stats::fitted(fj))))
    expect_true(all(is.finite(stats::residuals(fj))))
    expect_lt(max(abs(unname(stats::fitted(fj)) - unname(stats::predict(fj, newdata = dat)))), 1e-10)
    expect_lt(max(abs(unname(stats::residuals(fj)) - (dat$y - unname(stats::fitted(fj))))), 1e-10)
  }

  check_pair(
    bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    stats::gaussian(),
    data.frame(y = eta + stats::rnorm(n, 0, 0.35), x = x, id = id),
    "gaussian"
  )
  check_pair(
    bf(y ~ x + relmat(1 | id, K = K)),
    stats::poisson(),
    data.frame(y = stats::rpois(n, exp(eta)), x = x, id = id),
    "poisson"
  )
  check_pair(
    bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    nbinom2(),
    data.frame(y = stats::rnbinom(n, mu = exp(eta), size = 3), x = x, id = id),
    "nbinom2"
  )
  check_pair(
    bf(y ~ x + relmat(1 | id, K = K), sigma ~ 1),
    stats::Gamma(link = "log"),
    data.frame(y = stats::rgamma(n, shape = 5, rate = 5 / exp(eta)), x = x, id = id),
    "gamma"
  )
})
