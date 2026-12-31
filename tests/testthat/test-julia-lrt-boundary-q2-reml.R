# lrt_boundary() on two engine = "julia" fits: the q = 2 mixture and a REML pair.
# The single-component ML case is in test-lrt-boundary.R. These two cells were
# native-only on the bridge axis (ledger row accessor_chibar_boundary).
#
# Each cell fits the same pair on engine = "tmb" and engine = "julia", then
# compares the coefficients, the log-likelihoods, the accessor result, and
# DRModels.jl's own lrt_boundary() run on the same data.

lrt_q2reml_crossed_data <- function(seed = 31415, G = 30, H = 25, n = 600,
                                    sd_b = 0.3) {
  set.seed(seed)
  g <- sample(seq_len(G), n, replace = TRUE)
  h <- sample(seq_len(H), n, replace = TRUE)
  x <- stats::rnorm(n)
  bg <- sd_b * stats::rnorm(G)
  bh <- sd_b * stats::rnorm(H)
  data.frame(
    y = 0.5 - 0.4 * x + bg[g] + bh[h] + 0.7 * stats::rnorm(n),
    x = x,
    g = factor(g),
    h = factor(h)
  )
}

lrt_q2reml_intercept_data <- function(seed = 20261231, G = 30, m = 12,
                                      sd_b = 0.6) {
  set.seed(seed)
  g <- rep(seq_len(G), each = m)
  x <- stats::rnorm(G * m)
  b <- sd_b * stats::rnorm(G)
  data.frame(
    y = 0.5 - 0.4 * x + b[g] + 0.7 * stats::rnorm(G * m),
    x = x,
    g = factor(g)
  )
}

# DRModels.jl's own lrt_boundary() on the same data, the oracle for the cell.
lrt_q2reml_oracle <- function(dat, full_rhs, reduced_rhs, q, reml) {
  JuliaCall::julia_assign("lq_y", dat$y)
  JuliaCall::julia_assign("lq_x", dat$x)
  JuliaCall::julia_assign("lq_g", as.integer(dat$g))
  if (!is.null(dat$h)) JuliaCall::julia_assign("lq_h", as.integer(dat$h))
  JuliaCall::julia_command(
    if (is.null(dat$h)) "lq_d = (; y = lq_y, x = lq_x, g = lq_g);"
    else "lq_d = (; y = lq_y, x = lq_x, g = lq_g, h = lq_h);"
  )
  method <- if (reml) ", method = :REML" else ""
  fit <- function(name, rhs) {
    JuliaCall::julia_command(sprintf(
      "%s = drmTMB_backend.drm(drmTMB_backend.bf(drmTMB_backend.@formula(y ~ %s), drmTMB_backend.@formula(sigma ~ 1)), drmTMB_backend.Gaussian(); data = lq_d%s);",
      name, rhs, method
    ))
  }
  fit("lq_full", full_rhs)
  fit("lq_reduced", reduced_rhs)
  JuliaCall::julia_eval(sprintf(
    "let t = drmTMB_backend.lrt_boundary(lq_full, lq_reduced; q = %d); Dict(\"statistic\" => t.statistic, \"pvalue\" => t.pvalue, \"pvalue_naive\" => t.pvalue_naive) end",
    q
  ))
}

lrt_q2reml_flat <- function(fit) {
  cf <- stats::coef(fit)
  unlist(lapply(names(cf), function(d) {
    stats::setNames(as.numeric(cf[[d]]), paste0(d, ":", names(cf[[d]])))
  }))
}

lrt_q2reml_check_cell <- function(id, dat, full_rhs, reduced_rhs, q, reml) {
  mk <- function(rhs, engine) {
    args <- list(
      do.call(bf, list(stats::as.formula(paste("y ~", rhs)), sigma ~ 1)),
      family = gaussian(), data = dat, engine = engine
    )
    if (reml) args$REML <- TRUE
    suppressWarnings(do.call(drmTMB, args))
  }
  tmb <- list(full = mk(full_rhs, "tmb"), reduced = mk(reduced_rhs, "tmb"))
  jl <- list(full = mk(full_rhs, "julia"), reduced = mk(reduced_rhs, "julia"))

  for (f in c(tmb, jl)) expect_true(isTRUE(is_converged(f)), info = id)
  expect_s3_class(jl$full, "drmTMB_julia")
  expect_s3_class(jl$reduced, "drmTMB_julia")
  # The bridge fit says which estimator it used; the accessor reads it.
  expect_identical(isTRUE(jl$full$REML), reml, info = id)
  expect_identical(isTRUE(jl$reduced$REML), reml, info = id)

  # (a) the two engines found the same optimum on both models.
  for (pair in list(list(tmb$full, jl$full), list(tmb$reduced, jl$reduced))) {
    ct <- lrt_q2reml_flat(pair[[1L]])
    cj <- lrt_q2reml_flat(pair[[2L]])
    expect_identical(sort(names(ct)), sort(names(cj)), info = id)
    expect_lt(max(abs(ct - cj[names(ct)])), 1e-5, label = paste(id, "coef"))
    expect_lt(
      abs(as.numeric(stats::logLik(pair[[1L]])) -
            as.numeric(stats::logLik(pair[[2L]]))),
      1e-6, label = paste(id, "logLik")
    )
  }

  # (b) the accessor, through the bridge and natively.
  lj <- lrt_boundary(jl$full, jl$reduced, q = q)
  lt <- lrt_boundary(tmb$full, tmb$reduced, q = q)
  expect_s3_class(lj, "drm_lrt_boundary")
  expect_identical(lj$q, as.integer(q))
  expect_gt(lj$statistic, 0)
  for (field in c("statistic", "pvalue", "pvalue_naive", "df")) {
    expect_lt(abs(lj[[field]] - lt[[field]]), 1e-6, label = paste(id, field))
  }
  # The q = 2 mixture is 0.25 chi^2_0 + 0.5 chi^2_1 + 0.25 chi^2_2.
  expect_equal(lj$pvalue, chibar_pvalue(lj$statistic, q), tolerance = 1e-12)

  # (c) DRModels.jl's own lrt_boundary() on the same data.
  oracle <- lrt_q2reml_oracle(dat, full_rhs, reduced_rhs, q, reml)
  expect_lt(abs(lj$statistic - oracle$statistic), 1e-8, label = paste(id, "oracle stat"))
  expect_lt(abs(lj$pvalue - oracle$pvalue), 1e-8, label = paste(id, "oracle p"))
  expect_lt(
    abs(log(lj$pvalue) - log(oracle$pvalue)), 1e-8,
    label = paste(id, "oracle log p")
  )
  cat(sprintf(
    "\n[lrt_boundary BRIDGE %s] julia stat=%.10f p=%.12g | tmb stat=%.10f p=%.12g | DRM.jl stat=%.10f p=%.12g | |dstat| julia-tmb=%.2e julia-DRM.jl=%.2e\n",
    id, lj$statistic, lj$pvalue, lt$statistic, lt$pvalue,
    oracle$statistic, oracle$pvalue,
    abs(lj$statistic - lt$statistic), abs(lj$statistic - oracle$statistic)
  ))
  invisible(list(julia = lj, tmb = lt, oracle = oracle))
}

test_that("lrt_boundary reaches engine = 'julia' fits for q = 2 (two crossed intercepts)", {
  skip_on_cran()
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  drmTMB:::drm_julia_setup()
  lrt_q2reml_check_cell(
    "q2_crossed_ml", lrt_q2reml_crossed_data(),
    full_rhs = "x + (1 | g) + (1 | h)", reduced_rhs = "x", q = 2L, reml = FALSE
  )
})

test_that("lrt_boundary reaches engine = 'julia' fits for a REML pair", {
  skip_on_cran()
  drm_skip_live_julia()
  skip_if_not_installed("JuliaCall")
  drmTMB:::drm_julia_setup()
  cell <- lrt_q2reml_check_cell(
    "q1_reml", lrt_q2reml_intercept_data(),
    full_rhs = "x + (1 | g)", reduced_rhs = "x", q = 1L, reml = TRUE
  )
  # The REML statistic is not the ML one: the cell exercises the REML path.
  ml_full <- drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(),
    data = lrt_q2reml_intercept_data(), engine = "julia"
  )
  ml_reduced <- drmTMB(
    bf(y ~ x, sigma ~ 1), family = gaussian(),
    data = lrt_q2reml_intercept_data(), engine = "julia"
  )
  ml <- lrt_boundary(ml_full, ml_reduced, q = 1L)
  expect_gt(abs(ml$statistic - cell$julia$statistic), 1e-3)
  # The bridge fits keep the REML guard: an ML fit against a REML fit is refused.
  reml_full <- suppressWarnings(drmTMB(
    bf(y ~ x + (1 | g), sigma ~ 1), family = gaussian(),
    data = lrt_q2reml_intercept_data(), engine = "julia", REML = TRUE
  ))
  expect_error(
    lrt_boundary(reml_full, ml_reduced, q = 1L),
    "ML fit with a REML fit"
  )
})
