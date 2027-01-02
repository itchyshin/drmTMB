# Arc B slice S3: CondExp branch-continuity and AD-safety audit.
#
# Scope: every `CppAD::CondExp*` site in src/drmTMB.cpp and the drm_*.h
# headers. Each site is declared a smoothness class BEFORE testing (see the
# per-`test_that` header comments), because a blanket "value and derivative
# must both be continuous" is false by design for the guard/floor sites: a
# floor that clamps a shape parameter or a normalizing constant is meant to
# have a derivative that jumps to zero once the floor engages. Asserting C1
# there would red-flag a deliberate, correct guard. Only the series/direct
# approximation switches (drm_log1mexp, the NB2 series, drm_log1p_nonnegative)
# and the identity-preserving softclamp are expected to be C1.
#
# Pre-registered tolerances (fixed before any result was inspected):
#   VALUE_TOL <- 1e-9   (relative, value continuity, every site)
#   DERIV_TOL <- 1e-6   (relative, first-derivative continuity, C1 sites only)
# A finite-difference cross-check at two step sizes is also run for the three
# series/direct sites; it is corroborating evidence (its own, looser,
# truncation-scaled tolerance), never the primary gate -- the primary gate is
# always the analytic derivative of each closed-form branch, which avoids the
# catastrophic-cancellation noise that a too-small finite-difference step
# would inject right at these thresholds (that noise is exactly why the
# series branches exist).
#
# No skip_*() anywhere in this file.

VALUE_TOL <- 1e-9
DERIV_TOL <- 1e-6

rel_diff <- function(a, b) abs(a - b) / abs(b)

# The C++ sources sit at different relative locations depending on how this
# suite is invoked. Under `test_check()` (R CMD check), `testthat::test_path()`
# returns paths relative to getwd(), and getwd() is `<pkg>.Rcheck/tests/` — not
# `tests/testthat/`. The historical `../../00_pkg_src/...` candidate therefore
# overshoots the Rcheck tree (it looks beside Rcheck, not inside it). Local
# macOS checks still "passed" only when the Rcheck lived inside a source
# checkout, so `../../src` accidentally hit that checkout's `src/`; win-builder
# has no such sibling and both candidates missed.
#
# Layouts we must hit:
#   - source checkout, cwd = pkg/tests/testthat  -> ../../src
#   - Unix/macOS R CMD check, cwd = *.Rcheck/tests -> ../00_pkg_src/drmTMB/src
#   - win-builder, cwd = *.Rcheck/tests, often no usable 00_pkg_src under the
#     relative path the old helper tried -> ../../drmTMB/src (unpacked tarball
#     sibling of *.Rcheck)
#
# Deliberately no skip_*() when the file is absent: if no candidate resolves,
# fail loudly. A drift guard that quietly opts out when it cannot find its
# subject is worse than no guard at all.
drm_src_candidates <- function(rel, start_dir = getwd()) {
  rel <- as.character(rel)[[1L]]
  start_dir <- normalizePath(start_dir, winslash = "/", mustWork = FALSE)

  out <- c(
    # Relative to tests/testthat (devtools::test / test_dir).
    file.path(start_dir, "..", "..", "src", rel),
    file.path(start_dir, "..", "..", "00_pkg_src", "drmTMB", "src", rel),
    # Relative to *.Rcheck/tests (test_check / R CMD check).
    file.path(start_dir, "..", "src", rel),
    file.path(start_dir, "..", "00_pkg_src", "drmTMB", "src", rel),
    # win-builder / CRAN Windows: unpacked source sits beside *.Rcheck.
    file.path(start_dir, "..", "..", "drmTMB", "src", rel),
    file.path(start_dir, "..", "..", "..", "drmTMB", "src", rel)
  )

  # Walk upward: prefer dir/src/<rel>, then 00_pkg_src, then a non-Rcheck
  # sibling named drmTMB* (the unpacked tarball next to *.Rcheck).
  dir <- start_dir
  for (i in seq_len(6L)) {
    out <- c(
      out,
      file.path(dir, "src", rel),
      file.path(dir, "00_pkg_src", "drmTMB", "src", rel)
    )
    parent <- dirname(dir)
    if (!identical(parent, dir) && dir.exists(parent)) {
      sibs <- list.files(parent, full.names = TRUE)
      sibs <- sibs[basename(sibs) == "drmTMB" | startsWith(basename(sibs), "drmTMB_")]
      sibs <- sibs[!grepl("\\.Rcheck$", sibs)]
      out <- c(out, file.path(sibs, "src", rel))
    }
    if (identical(parent, dir)) {
      break
    }
    dir <- parent
  }

  # Keep raw relatives from test_path for the error message / older callers.
  out <- c(
    out,
    testthat::test_path("..", "..", "src", rel),
    testthat::test_path("..", "..", "00_pkg_src", "drmTMB", "src", rel),
    testthat::test_path("..", "00_pkg_src", "drmTMB", "src", rel),
    testthat::test_path("..", "..", "drmTMB", "src", rel)
  )

  unique(out)
}

drm_src_path <- function(rel, start_dir = getwd()) {
  candidates <- drm_src_candidates(rel, start_dir = start_dir)
  exists <- file.exists(candidates)
  hit <- candidates[exists]
  if (length(hit) == 0L) {
    stop(
      "Cannot locate C++ source '", rel, "'. Tried:\n  ",
      paste(candidates, collapse = "\n  "),
      call. = FALSE
    )
  }
  normalizePath(hit[[1L]], winslash = "/", mustWork = TRUE)
}

read_src <- function(rel) {
  readLines(drm_src_path(rel), warn = FALSE)
}

test_that("drm_src_path resolves checkout, Rcheck 00_pkg_src, and win-builder sibling layouts", {
  tmp <- tempfile("drm-src-layouts-")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  write_cpp <- function(path) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    writeLines("// layout probe", path)
    normalizePath(path, winslash = "/", mustWork = TRUE)
  }

  # A: source checkout; cwd = pkg/tests/testthat
  pkg_a <- file.path(tmp, "checkout", "drmTMB")
  src_a <- write_cpp(file.path(pkg_a, "src", "drmTMB.cpp"))
  dir.create(file.path(pkg_a, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_src_path("drmTMB.cpp", start_dir = file.path(pkg_a, "tests", "testthat")),
    src_a
  )

  # B: Unix/macOS R CMD check; cwd = *.Rcheck/tests; sources in 00_pkg_src
  rcheck_b <- file.path(tmp, "unix", "drmTMB.Rcheck")
  src_b <- write_cpp(file.path(rcheck_b, "00_pkg_src", "drmTMB", "src", "drmTMB.cpp"))
  dir.create(file.path(rcheck_b, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_src_path("drmTMB.cpp", start_dir = file.path(rcheck_b, "tests")),
    src_b
  )

  # C: win-builder; cwd = *.Rcheck/tests; no 00_pkg_src; sibling unpacked src
  root_c <- file.path(tmp, "winbuilder")
  src_c <- write_cpp(file.path(root_c, "drmTMB", "src", "drmTMB.cpp"))
  rcheck_c <- file.path(root_c, "drmTMB.Rcheck")
  dir.create(file.path(rcheck_c, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_src_path("drmTMB.cpp", start_dir = file.path(rcheck_c, "tests")),
    src_c
  )
})

test_that("drm_pkg_path resolves checkout, Rcheck 00_pkg_src, and win-builder sibling layouts", {
  tmp <- tempfile("drm-pkg-layouts-")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)

  write_pkg_file <- function(path) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    writeLines("# layout probe", path)
    normalizePath(path, winslash = "/", mustWork = TRUE)
  }

  rel <- "R/drmTMB.R"

  pkg_a <- file.path(tmp, "checkout", "drmTMB")
  r_a <- write_pkg_file(file.path(pkg_a, rel))
  dir.create(file.path(pkg_a, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_pkg_path(rel, start_dir = file.path(pkg_a, "tests", "testthat")),
    r_a
  )

  rcheck_b <- file.path(tmp, "unix", "drmTMB.Rcheck")
  r_b <- write_pkg_file(file.path(rcheck_b, "00_pkg_src", "drmTMB", rel))
  dir.create(file.path(rcheck_b, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_pkg_path(rel, start_dir = file.path(rcheck_b, "tests")),
    r_b
  )

  root_c <- file.path(tmp, "winbuilder")
  r_c <- write_pkg_file(file.path(root_c, "drmTMB", rel))
  rcheck_c <- file.path(root_c, "drmTMB.Rcheck")
  dir.create(file.path(rcheck_c, "tests", "testthat"), recursive = TRUE)
  expect_equal(
    drm_pkg_path(rel, start_dir = file.path(rcheck_c, "tests")),
    r_c
  )

  # D: covr::package_coverage(); cwd = <lib>/drmTMB/drmTMB-tests/testthat.
  # `../..` is the installed package, which has its own DESCRIPTION; the
  # source tree is planted at <lib>/00_pkg_src/drmTMB.
  lib_d <- file.path(tmp, "covr", "package")
  write_pkg_file(file.path(lib_d, "drmTMB", "DESCRIPTION"))
  write_pkg_file(file.path(lib_d, "drmTMB", "Meta", "package.rds"))
  desc_d <- write_pkg_file(file.path(lib_d, "00_pkg_src", "drmTMB", "DESCRIPTION"))
  covr_wd <- file.path(lib_d, "drmTMB", "drmTMB-tests", "testthat")
  dir.create(covr_wd, recursive = TRUE)
  expect_equal(drm_pkg_path("DESCRIPTION", start_dir = covr_wd), desc_d)
})

# ---------------------------------------------------------------------------
# Part A anchor: the enumeration this suite is built against. If a future
# edit adds/removes a CondExp site, this count changes and flags that the
# enumeration (and this suite) needs revisiting -- it is not a correctness
# check on its own, just a drift guard.
# ---------------------------------------------------------------------------
test_that("the CondExp enumeration this suite audits has not silently drifted", {
  n_cpp <- sum(grepl("CppAD::CondExp", read_src("drmTMB.cpp")))
  n_numeric <- sum(grepl("CppAD::CondExp", read_src("drm_numeric.h")))
  n_count <- sum(grepl("CppAD::CondExp", read_src("drm_count_kernels.h")))
  n_response <- sum(grepl("CppAD::CondExp", read_src("drm_response_kernels.h")))

  # Arc D Design 1 adds three overflow-only direct-SD guards: two CondExpGt
  # calls in the shared helper and one CondExpGt fail-closed objective gate.
  # They are intentionally C0/C1-unclassified here because their separate
  # overflow and AD behavior is exercised in test-arc-d-sd-overflow-guard.R.
  # Experimental MSPL adds four audited source sites to drmTMB.cpp: stable
  # abs(log-sech), negative-Huber abs and knot selection, and log-weight max
  # scaling. Their numerical contracts are exercised in test-mspl-kernels.R
  # and test-mspl-estimator.R. A3 beta-binomial finite-shape handling adds two
  # beta_shape_floor guards to drmTMB.cpp, so n_cpp = 30L. The binomial link
  # generalisation below did not add any drmTMB.cpp sites.
  #
  # The binomial link generalisation (probit/cloglog) separately adds THREE
  # CondExp sites to drm_numeric.h, all inside drm_log_pnorm() -- the
  # tail-safe log-Phi the probit link needs. They are the branch-selects
  # between the direct log(pnorm(x)) form and the Mills-ratio asymptotic
  # expansion below x = -20. This anchor is bumped 2L -> 5L DELIBERATELY,
  # together with the paired continuity test for that switch point below.
  # Bumping the anchor WITHOUT the paired test would be precisely the silent
  # normalisation this guard exists to prevent.
  #
  # A3 response-kernel parity brings drm_response_kernels.h to four
  # shape-floor guards: two for beta and two for beta-binomial. These mirror
  # the already-audited beta_shape_floor C0 contract below.
  #
  # #1472 adds two argument clamps inside drm_log1mexp() and two inside
  # drm_log1p_nonnegative(), so each unselected branch stays finite. The
  # selected value is unchanged; continuity at the existing switch points
  # is still the paired check below, and the Hessian at the cloglog and
  # truncated-NB edge is test-log1mexp-ad.R. n_numeric is therefore 9L.
  # #1462 adds four clamps in drm_student_log_density() (the lgamma branch,
  # the Stirling branch, the switch, and the kernel cap). Value continuity
  # across nu = 1e4 is test-student-large-nu.R. n_response is therefore 8L.
  #
  # #1476 / #1477 drop the two IS s_floor CondExps and add Newton clamps
  # in drm_gamma_mi_adaptive_quadrature (mu floor, Hessian floor, two
  # step clamps, and -H floor). Twelve steps (five before #1532), no
  # data-dependent stop.
  # Weight 0 stays a data-level `if (asDouble(weights(i)) > 0)`.
  #
  # #1477 (round 5) replaces the Gauss-Hermite node rule with a sinh-mapped
  # trapezoid and makes each of the Newton steps a safeguarded choice
  # between the clamped log-x step and a Newton step on G(x) = g / x. That
  # adds ten CondExp sites to drm_gamma_mi_adaptive_quadrature: the (H - g)
  # floor, the ratio floor, two log-step clamps, two validity selects, two
  # non-finite-loses floors on the candidate log integrands, the candidate
  # select, and the node clamp u_q <= 500. Dropping the w*cosh weight on a
  # capped node adds one more CondExp, so n_cpp is 46L before the temporal route. The paired checks
  # are the next two tests: a step-B fallback row and an overflow row that
  # also asserts the capped terms are zeroed.
  #
  # The temporal AR1 route (#1302) adds SEVEN drmTMB.cpp sites. In
  # drm_neg_log_abs_tanh(): an |theta| select, an a < 0.5 clamp (never active
  # on the selected branch, where a <= exp(-2)), and a series/direct switch at
  # a = 1e-3. In drm_ar1_transition_sd(): an x < 700 clamp (C0; exp(-700) is
  # below double resolution of 1), a series/expm1 switch at x = 1e-5, an
  # |theta| select, and a direct/expm1 switch at |theta| = 1. These sites are
  # counted together with the paired continuity tests below.
  #
  # The temporal OU route (#1302) adds ONE drmTMB.cpp site,
  # drm_one_minus_exp_neg(): a series/direct switch for 1 - exp(-x) at
  # x = 1e-5, used for the OU transition variance. It is counted
  # together with its paired C1 continuity test below.
  #
  # Main (46L) plus the AR1 (7) and OU (1) sites, and +2 for the Tweedie
  # eta_nu cap-hit indicators (#1795), is 56L.
  expect_equal(n_cpp, 56L)
  # #1504 (f12) adds eleven sites for the large-argument helpers in
  # drm_numeric.h: three each in drm_expm1_minus_x() (|w| = 0.5),
  # drm_log1p_pos() (x = 0.01) and drm_stirling_remainder() (x = 30), and two
  # in drm_x_minus_log1p() (|u| = 0.1). The paired value, gradient and Hessian
  # checks either side of every switch are in test-large-argument-kernels.R.
  # The Student switch moves to nu = 100 with the same four clamps, so
  # n_response stays 8L. The beta-binomial helpers shared with #1514 add five more:
  # three in drm_log1p_accurate() (x = 1e-4) and two in drm_lgamma_ratio()
  # (x = 100), with their gradient checks in test-large-argument-kernels.R.
  # n_numeric is therefore 25L.
  #
  # #1740 adds seven: three in drm_log_pnorm() (the upper tail above x = 4)
  # and four in the new drm_log_inv_cloglog() (switch at eta = -5, upper
  # clamp at 7). Value, score and curvature either side of the switches at
  # -15, 4, -5 and 7 are checked in test-w59-binomial-reml.R. n_numeric is
  # therefore 32L.
  expect_equal(n_numeric, 32L)
  expect_equal(n_count, 1L)
  # #1464 rewrites drm_student_log_density() and adds nine sites (switches at
  # nu = 100, |z| = 1, z^2 = nu and u = 1e-3), so n_response is 17L. The
  # paired checks are in test-w61-student-limit.R.
  expect_equal(n_response, 17L)
})

# ---------------------------------------------------------------------------
# Site: drm_gamma_mi_adaptive_quadrature Newton clamps.
# Class: C0 floor. Tiny CV would send the posterior Hessian toward 0.
# The Newton steps stay on the tape; CondExp clamps the step and -H.
# ---------------------------------------------------------------------------
test_that("Gamma adaptive GH Newton clamps keep nodes finite at tiny CV", {
  z <- 0
  w <- 1
  gamma_tiny <- drmTMB:::drm_gamma_mi_adaptive_nodes(
    z, w, mu = 10, sigma = 1e-12, response = "none"
  )
  expect_true(is.finite(gamma_tiny$x))
  expect_true(all(is.finite(gamma_tiny$log_terms)))
  expect_gt(gamma_tiny$x, 0)
})

# ---------------------------------------------------------------------------
# Site: drm_gamma_mi_adaptive_quadrature step B (Newton on G(x) = g / x).
# Class: C0 selection. When H - g >= 0 or the ratio is not positive, step B
# is invalid and step A is used; when both are valid the better log integrand
# wins. Poisson with beta_x < 0 and a response that wants x < 0 sends the
# ratio negative on the first steps, so the fallback runs on the tape.
# ---------------------------------------------------------------------------
test_that("Gamma Newton step B falls back to step A when its ratio is invalid (#1477)", {
  quad <- drmTMB:::drm_gamma_mi_quadrature()
  nodes <- drmTMB:::drm_gamma_mi_adaptive_nodes(
    quad$nodes, quad$weights, mu = 100, sigma = 0.5,
    y = 10, mu_y = 1.2, sigma_y = 1, beta_x = -0.05, x_base = 0,
    response = "poisson"
  )
  expect_true(is.finite(drmTMB:::drm_logsumexp(nodes$log_terms)))
  ref <- drm_gamma_mi_reference_loglik(
    10, 1.2, 1, -0.05, 0, 100, 0.5, response = "poisson"
  )
  expect_lt(
    abs(drmTMB:::drm_logsumexp(nodes$log_terms) - log(ref)),
    1e-4
  )
})

# Site: u_q clamp at 500 in the node placement. Class: C0 floor. A huge prior
# mean with a flat curvature floor (-H -> 1e-8) would send exp(u_q) to Inf.
# The clamped node keeps a finite x; the log-term is dropped so the full
# w*cosh weight is not used at the cap.
test_that("Gamma node clamp keeps x finite at a huge prior mean (#1477)", {
  quad <- drmTMB:::drm_gamma_mi_quadrature()
  nodes <- drmTMB:::drm_gamma_mi_adaptive_nodes(
    quad$nodes, quad$weights, mu = 1e200, sigma = 2, response = "none"
  )
  expect_true(all(is.finite(nodes$x)))
  expect_true(all(is.finite(nodes$log_terms)))
  expect_true(any(nodes$log_terms <= -1e299))
})

# ---------------------------------------------------------------------------
# Sites: drm_neg_log_abs_tanh() and drm_ar1_transition_sd() (src/drmTMB.cpp).
# Class: C1 expected at all three switches: a = 1e-3 (series vs direct
# 2 * atanh(a)), x = 1e-5 (series vs 1 - exp(-x)), and |theta| = 1 (direct
# 1 - phi^(2 gap) vs the expm1 form). Each pair is the same analytic function.
# ---------------------------------------------------------------------------
test_that("temporal AR1 transition switches agree in value and derivative", {
  a0 <- 1e-3
  atanh_series <- function(a) 2 * a * (1 + a^2 * (1 / 3 + a^2 / 5))
  atanh_direct <- function(a) log((1 + a) / (1 - a))
  expect_lt(rel_diff(atanh_series(a0), atanh_direct(a0)), VALUE_TOL)
  expect_lt(
    rel_diff(2 * (1 + a0^2 + a0^4), 2 / (1 - a0^2)),
    DERIV_TOL
  )

  x0 <- 1e-5
  om_series <- function(x) x * (1 - x * (0.5 - x / 6))
  om_direct <- function(x) 1 - exp(-x)
  expect_lt(rel_diff(om_series(x0), om_direct(x0)), VALUE_TOL)
  expect_lt(rel_diff(1 - x0 + x0^2 / 2, exp(-x0)), DERIV_TOL)

  one_minus_direct <- function(theta, gap) 1 - (tanh(theta)^2)^gap
  one_minus_expm1 <- function(theta, gap) {
    a <- exp(-2 * abs(theta))
    neg_log_abs_tanh <- if (a < 1e-3) atanh_series(a) else atanh_direct(a)
    -expm1(-2 * gap * neg_log_abs_tanh)
  }
  for (gap in c(1, 7, 50)) {
    expect_lt(rel_diff(one_minus_expm1(1, gap), one_minus_direct(1, gap)), VALUE_TOL)
    h <- 1e-6
    d_direct <- (one_minus_direct(1 + h, gap) - one_minus_direct(1 - h, gap)) / (2 * h)
    d_expm1 <- (one_minus_expm1(1 + h, gap) - one_minus_expm1(1 - h, gap)) / (2 * h)
    expect_lt(rel_diff(d_expm1, d_direct), 1e-4)
  }

  # Why the expm1 branch exists: near the unit root the direct subtraction is
  # zero while the expm1 form keeps the correct tiny positive variance.
  expect_identical(one_minus_direct(25, 1), 0)
  expect_gt(one_minus_expm1(25, 1), 0)
})

# ---------------------------------------------------------------------------
# Site: drm_one_minus_exp_neg (src/drmTMB.cpp), threshold x = 1e-5.
# Class: C1 expected. The temporal OU transition variance needs 1 - exp(-x),
# whose direct form loses its positive difference for x far below machine
# precision. Below the threshold a third-order Taylor series takes over. The
# branches must agree in value and first derivative at the switch point.
# ---------------------------------------------------------------------------
test_that("drm_one_minus_exp_neg: series and direct branches agree at x = 1e-5", {
  x0 <- 1e-5
  series <- function(x) x * (1 - x * (0.5 - x / 6))
  direct <- function(x) 1 - exp(-x)
  series_der <- 1 - x0 + x0^2 / 2
  direct_der <- exp(-x0)

  expect_lt(rel_diff(series(x0), direct(x0)), VALUE_TOL)
  expect_lt(rel_diff(series_der, direct_der), DERIV_TOL)

  for (h in c(1e-2 * x0, 1e-3 * x0)) {
    fd_s <- (series(x0 + h) - series(x0 - h)) / (2 * h)
    fd_d <- (direct(x0 + h) - direct(x0 - h)) / (2 * h)
    expect_lt(rel_diff(fd_s, fd_d), 1e-4)
  }

  # Why the branch exists: far below the threshold the direct form loses
  # all relative precision while the series stays exact to rounding.
  expect_lt(rel_diff(series(1e-18), 1e-18), 1e-12)
  expect_gt(rel_diff(direct(1e-18), 1e-18), 1e-3)
})

# ---------------------------------------------------------------------------
# Site: drm_log_pnorm (src/drm_numeric.h), threshold x = -20.
# Class: C1 expected. Below the threshold the direct form log(pnorm(x))
# underflows -- pnorm(-100) is zero in double precision -- so a Mills-ratio
# asymptotic expansion takes over. This test confirms the branches still agree
# in value AND derivative at the switch point, which is what makes the branch
# safe to differentiate through under AD.
# ---------------------------------------------------------------------------
test_that("drm_log_pnorm: direct and Mills-ratio branches agree at x = -20", {
  x0 <- -20

  mills <- function(x) {
    -x^2 / 2 - log(-x) - log(sqrt(2 * pi)) +
      log(1 - 1 / x^2 + 3 / x^4 - 15 / x^6 + 105 / x^8)
  }
  direct <- function(x) log(stats::pnorm(x))

  expect_lt(rel_diff(mills(x0), direct(x0)), VALUE_TOL)

  # Derivative agreement. d/dx log(pnorm(x)) is the inverse Mills ratio
  # dnorm(x)/pnorm(x); compare against a central difference of the asymptotic
  # branch at two step sizes, matching the drm_log1mexp pattern above.
  direct_der <- stats::dnorm(x0) / stats::pnorm(x0)
  for (h in c(1e-4, 1e-5)) {
    mills_der <- (mills(x0 + h) - mills(x0 - h)) / (2 * h)
    expect_lt(rel_diff(mills_der, direct_der), DERIV_TOL)
  }

  # Why the branch exists at all: the direct form dies further out, while the
  # asymptotic branch stays finite and accurate.
  expect_true(is.finite(mills(-100)))
  expect_false(is.finite(direct(-100)))
})

# ---------------------------------------------------------------------------
# Site: drm_log1mexp (src/drm_numeric.h:28-35), threshold u = 1e-6.
# Class: C1 expected. Per the recon pass this threshold is already measured
# and defensible (naive vs exact log(1-exp(-u)) over u in [1e-7,1e-1]: max
# rel error 3.0e-11); this test only confirms the two branches are still
# consistent at the switch point (a regression guard), it does not
# re-investigate the threshold choice.
# ---------------------------------------------------------------------------
test_that("drm_log1mexp: series and direct branches agree at u = 1e-6 (confirm and close)", {
  u0 <- 1e-6
  series_val <- log(u0 - u0^2 / 2 + u0^3 / 6)
  direct_val <- log(1 - exp(-u0))
  series_der <- (1 - u0 + u0^2 / 2) / (u0 - u0^2 / 2 + u0^3 / 6)
  direct_der <- exp(-u0) / (1 - exp(-u0))

  expect_lt(rel_diff(series_val, direct_val), VALUE_TOL)
  expect_lt(rel_diff(series_der, direct_der), DERIV_TOL)

  # Corroborating finite-difference cross-check at two step sizes (moderate,
  # away from the cancellation regime the series branch exists to avoid).
  f_series <- function(u) log(u - u^2 / 2 + u^3 / 6)
  f_direct <- function(u) log(1 - exp(-u))
  for (h in c(1e-2 * u0, 1e-3 * u0)) {
    fd_s <- (f_series(u0 + h) - f_series(u0 - h)) / (2 * h)
    fd_d <- (f_direct(u0 + h) - f_direct(u0 - h)) / (2 * h)
    expect_lt(rel_diff(fd_s, fd_d), 1e-4)
  }
})

# ---------------------------------------------------------------------------
# Site: drm_log1p_nonnegative (src/drm_numeric.h:19-25), threshold x = 1e-5.
# Class: C1 expected.
# ---------------------------------------------------------------------------
test_that("drm_log1p_nonnegative: series and direct branches are C1 at x = 1e-5", {
  x0 <- 1e-5
  series_val <- x0 - x0^2 / 2 + x0^3 / 3
  direct_val <- log(1 + x0)
  series_der <- 1 - x0 + x0^2
  direct_der <- 1 / (1 + x0)

  expect_lt(rel_diff(series_val, direct_val), VALUE_TOL)
  expect_lt(rel_diff(series_der, direct_der), DERIV_TOL)

  f_series <- function(x) x - x^2 / 2 + x^3 / 3
  f_direct <- function(x) log(1 + x)
  for (h in c(1e-2 * x0, 1e-3 * x0)) {
    fd_s <- (f_series(x0 + h) - f_series(x0 - h)) / (2 * h)
    fd_d <- (f_direct(x0 + h) - f_direct(x0 - h)) / (2 * h)
    expect_lt(rel_diff(fd_s, fd_d), 1e-4)
  }
})

# ---------------------------------------------------------------------------
# Site: NB2 count-normalizer series (src/drm_count_kernels.h:6-27), threshold
# alpha * y = 1e-2. Class: C1 expected. This is also the switch implicated in
# Part D below.
# ---------------------------------------------------------------------------
nb2_series <- function(alpha, y) {
  y1 <- y - 1
  sj <- y * y1 / 2
  sj2 <- y * y1 * (2 * y - 1) / 6
  sj3 <- sj^2
  sj4 <- y * y1 * (2 * y - 1) * (3 * y^2 - 3 * y - 1) / 30
  sj5 <- y^2 * y1^2 * (2 * y^2 - 2 * y - 1) / 12
  a2 <- alpha^2
  alpha * sj - a2 * sj2 / 2 + a2 * alpha * sj3 / 3 -
    a2 * a2 * sj4 / 4 + a2 * a2 * alpha * sj5 / 5
}
nb2_lgamma_ratio <- function(alpha, y) {
  inv_a <- 1 / alpha
  lgamma(y + inv_a) - lgamma(inv_a) + y * log(alpha)
}

test_that("NB2 series and lgamma-ratio branches are C1 at alpha * y = 1e-2", {
  y0 <- 5
  alpha0 <- 1e-2 / y0
  series_val <- nb2_series(alpha0, y0)
  lr_val <- nb2_lgamma_ratio(alpha0, y0)
  y1 <- y0 - 1
  sj <- y0 * y1 / 2
  sj2 <- y0 * y1 * (2 * y0 - 1) / 6
  sj3 <- sj^2
  sj4 <- y0 * y1 * (2 * y0 - 1) * (3 * y0^2 - 3 * y0 - 1) / 30
  sj5 <- y0^2 * y1^2 * (2 * y0^2 - 2 * y0 - 1) / 12
  series_der <- sj - alpha0 * sj2 + alpha0^2 * sj3 - alpha0^3 * sj4 + alpha0^4 * sj5
  inv_a <- 1 / alpha0
  lr_der <- (-1 / alpha0^2) * (digamma(y0 + inv_a) - digamma(inv_a)) + y0 / alpha0

  expect_lt(rel_diff(series_val, lr_val), VALUE_TOL)
  expect_lt(rel_diff(series_der, lr_der), DERIV_TOL)

  for (h in c(1e-2 * alpha0, 1e-3 * alpha0)) {
    fd_s <- (nb2_series(alpha0 + h, y0) - nb2_series(alpha0 - h, y0)) / (2 * h)
    fd_d <- (nb2_lgamma_ratio(alpha0 + h, y0) - nb2_lgamma_ratio(alpha0 - h, y0)) / (2 * h)
    expect_lt(rel_diff(fd_s, fd_d), 1e-4)
  }
})

# ---------------------------------------------------------------------------
# Site: drm_softclamp_log_sigma (src/drmTMB.cpp:26-36). Class: C1 by
# construction (hi + margin*tanh((x-hi)/margin) equals hi with derivative 1
# at x = hi, algebraically). Expected to pass; confirmed both analytically
# and through the compiled model's own REPORT(log_sigma).
# ---------------------------------------------------------------------------
test_that("drm_softclamp_log_sigma is C1 by construction at the hi/lo boundary", {
  softclamp_above <- function(x, hi, margin) hi + margin * tanh((x - hi) / margin)
  hi <- 12
  margin <- 3
  expect_equal(softclamp_above(hi, hi, margin), hi, tolerance = 1e-15)
  h <- 1e-6
  der_below <- 1 # identity branch, exact
  der_above <- (softclamp_above(hi + h, hi, margin) - softclamp_above(hi - h, hi, margin)) / (2 * h)
  expect_lt(abs(der_above - der_below), 1e-9)
})

test_that("drm_softclamp_log_sigma keeps REPORT(log_sigma) within the clamped band from the public API", {
  set.seed(1)
  n <- 20
  dat <- data.frame(y = stats::rpois(n, 3))
  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = nbinom2(),
    data = dat,
    control = drm_control(
      se = FALSE,
      optimizer = list(eval.max = 1, iter.max = 1)
    )
  ))
  par0 <- fit$obj$par
  sig_idx <- which(names(par0) == "beta_sigma")

  # Sweep the raw (unconstrained) intercept dense across the upper boundary
  # hi = 12 (margin 3, saturating band (-15, 15)) and confirm the reported,
  # post-clamp log_sigma is continuous.
  grid <- seq(12 - 1.2, 12 + 1.2, length.out = 41)
  reported <- vapply(grid, function(v) {
    par <- par0
    par[sig_idx] <- v
    fit$obj$report(par)$log_sigma[[1]]
  }, numeric(1))
  step <- diff(grid)[[1]]
  jumps <- abs(diff(reported))
  expect_true(all(jumps < 5 * step)) # no discontinuity: consecutive steps stay O(step)
  expect_true(all(reported <= 15 + 1e-8))
})

# ---------------------------------------------------------------------------
# Site: beta_shape_floor (src/drmTMB.cpp:2901-2910, byte-identical at
# 2984-2993, 1363-1374, 1479-1490, 1618-1629, and
# src/drm_response_kernels.h:64-67 -- verified identical via the shared
# `shape_floor`/`beta_shape_floor` constant and CondExpLt form). Class: C0
# only. Both CondExp branches equal the floor constant exactly at the switch
# point (`alpha_raw == shape_floor`), so value continuity holds by
# construction; a derivative jump from 1 (identity branch) to 0 (floor
# branch) is expected and is NOT asserted.
# ---------------------------------------------------------------------------
test_that("beta_shape_floor: REPORT(alpha) is continuous at alpha_raw = 1e-8 from the public API", {
  set.seed(1)
  n <- 20
  dat <- data.frame(y = stats::rbeta(n, 5, 5))
  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = beta_family(),
    data = dat,
    control = drm_control(
      se = FALSE,
      optimizer = list(eval.max = 1, iter.max = 1)
    )
  ))
  par0 <- fit$obj$par
  par0[names(par0) == "beta_mu"] <- 0 # eta_mu = 0 -> mu = 0.5 exactly
  sig_idx <- which(names(par0) == "beta_sigma")

  # alpha_raw = mu * phi = 0.5 * exp(-2*log_sigma) crosses 1e-8 at:
  target <- -0.5 * log(1e-8 / 0.5)

  for (h in c(1e-2, 1e-5)) {
    par_below <- par0
    par_below[sig_idx] <- target - h
    par_above <- par0
    par_above[sig_idx] <- target + h
    a_below <- fit$obj$report(par_below)$alpha[[1]]
    a_above <- fit$obj$report(par_above)$alpha[[1]]
    # Both sides sit at (or a hair below/above) the floor: value gap must
    # shrink with h, not sit at a fixed offset.
    expect_lt(abs(a_below - a_above), 5 * h * 1e-8)
  }
  # At the floor itself, alpha_raw and shape_floor are numerically identical.
  par_at <- par0
  par_at[sig_idx] <- target
  expect_equal(fit$obj$report(par_at)$alpha[[1]], 1e-8, tolerance = VALUE_TOL)
})

# ---------------------------------------------------------------------------
# Site: prior_norm floor (src/drmTMB.cpp:1437-1438, byte-identical at
# 1583-1584, 1764-1765, 1850-1851, 1955-1956, 2031-2032, 2119-2120,
# 2213-2214 -- eight occurrences, all `CondExpGt(prior_norm, 1e-300,
# prior_norm, 1e-300)`, verified identical via grep). Class: C0 only. As
# above, both branches equal the constant exactly at the switch, so value
# continuity holds by construction; a derivative jump to zero on the floored
# side is expected and not asserted. Tested here through the actual
# mi()-quadrature branch that computes prior_norm (both predictor and
# response missing on the same row), reading the downstream REPORT(mi_x_full)
# imputed value, which is what a user-facing bug would actually corrupt.
# ---------------------------------------------------------------------------
test_that("prior_norm floor: REPORT(mi_x_full) stays finite and continuous as prior_norm crosses 1e-300", {
  set.seed(1)
  n <- 40
  z <- seq(-1.5, 1.5, length.out = n)
  cover <- stats::plogis(-0.2 + 0.8 * z)
  y <- 0.3 + 1.1 * cover - 0.2 * z + stats::rnorm(n, 0, 0.05)
  dat <- data.frame(y = y, z = z, cover = cover)
  both_missing <- c(5, 15, 25)
  dat$cover[both_missing] <- NA_real_
  dat$y[both_missing] <- NA_real_

  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ z + mi(cover), sigma ~ 1),
    data = dat,
    impute = list(cover = impute_model(cover ~ z, family = beta_family())),
    missing = miss_control(response = "include", predictor = "model"),
    control = drm_control(
      se = FALSE,
      optimizer = list(eval.max = 1, iter.max = 1)
    )
  ))
  target_row <- both_missing[[1]]
  par0 <- fit$obj$par
  log_sigma_mi_idx <- which(names(par0) == "log_sigma_mi")

  # Restored 15-node Gauss-Legendre: sweep log_sigma_mi and read
  # REPORT(mi_x_full). The plug-in mean must stay finite and must not
  # jump between two values when the 1e-300 prior_norm floor engages.
  grid <- seq(-8, 2, length.out = 41)
  reported <- vapply(grid, function(ls) {
    par <- par0
    par[log_sigma_mi_idx] <- ls
    fit$obj$report(par)$mi_x_full[[target_row]]
  }, numeric(1))
  expect_true(all(is.finite(reported)))
  # Tiny sigma underflows every 15-node term, so the 1e-300 floor
  # returns 0. After the floor releases, the plug-in mean is a
  # continuum in (0, 1), not a two-level step.
  released <- reported[reported > 0]
  expect_true(all(released > 0 & released < 1))
  expect_gt(length(released), 20)
  expect_lt(max(abs(diff(released))), 0.05)
  n_interior <- sum(reported > min(reported) + 1e-15 & reported < max(reported) - 1e-15)
  expect_gt(n_interior, 10)
})

# ---------------------------------------------------------------------------
# Site: max_eta running-max for the categorical mi() logsumexp
# (src/drmTMB.cpp:1284-1286). Not a series/direct or floor switch: it is a
# numerically-stable log-sum-exp (softmax normalizer), where
# log(sum_i exp(eta_i)) = M + log(sum_i exp(eta_i - M)) is an exact algebraic
# identity for ANY M, so the reported quantity is invariant to which state's
# eta the running-max CondExp happens to select. Class: C-infinity by
# algebraic identity (stronger than C1-expected); confirmed here across a
# genuine argmax tie between two states.
# ---------------------------------------------------------------------------
test_that("categorical mi() state-probability logsumexp is smooth across an argmax tie", {
  set.seed(1)
  n <- 30
  z <- seq(-1.5, 1.5, length.out = n)
  score <- 0.4 * z
  habitat_full <- factor(
    ifelse(score < -0.2, "forest", ifelse(score < 0.3, "grass", "wetland")),
    levels = c("forest", "grass", "wetland")
  )
  y <- 0.2 + 0.5 * z + stats::rnorm(n, 0, 0.1)
  dat <- data.frame(y = y, z = z, habitat = habitat_full)
  miss_rows <- c(5, 15, 25)
  dat$habitat[miss_rows] <- NA

  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ z + mi(habitat), sigma ~ 1),
    data = dat,
    impute = list(habitat = impute_model(habitat ~ z, family = categorical())),
    missing = miss_control(predictor = "model"),
    control = drm_control(
      se = FALSE,
      optimizer = list(eval.max = 1, iter.max = 1)
    )
  ))
  par0 <- fit$obj$par
  mi_idx <- which(names(par0) == "beta_mi")
  target_row <- miss_rows[[1]]
  z_row <- dat$z[[target_row]]

  # beta_mi layout: [state1_intercept, state1_z, state2_intercept, state2_z].
  # Solve for the state2 intercept that ties eta_state(1) == eta_state(2) at
  # this row, forcing the running-max CondExp to switch which state it
  # selects as the max.
  eta1 <- par0[[mi_idx[[1]]]] + par0[[mi_idx[[2]]]] * z_row
  target <- eta1 - par0[[mi_idx[[4]]]] * z_row

  for (h in c(1e-3, 1e-6)) {
    par_below <- par0
    par_below[mi_idx[[3]]] <- target - h
    par_above <- par0
    par_above[mi_idx[[3]]] <- target + h
    prob_below <- fit$obj$report(par_below)$mi_state_probability[target_row, ]
    prob_above <- fit$obj$report(par_above)$mi_state_probability[target_row, ]
    expect_true(all(is.finite(prob_below)))
    expect_true(all(is.finite(prob_above)))
    expect_lt(max(abs(prob_below - prob_above)), 50 * h) # shrinks with h: smooth, not a jump
  }
})

# ---------------------------------------------------------------------------
# Part D: NB2 unselected-branch NaN hazard, drm_nbinom2_log_count_product
# (src/drm_count_kernels.h:6-28). Hypothesis: for alpha lesssim 1e-154
# (log_sigma lesssim -177, since alpha = exp(2*log_sigma) + 1e-300), the
# unselected lgamma_ratio branch's inv_alpha = 1/alpha node has reverse-mode
# local derivative -1/alpha^2 -> -Inf, multiplied by the CondExp-selected
# zero adjoint of the unselected branch, giving 0 * (-Inf) = NaN that would
# poison d(nll)/d(log_sigma).
# ---------------------------------------------------------------------------
test_that("nbinom2 REPORT(log_sigma) is bounded by the default softclamp even at an extreme raw intercept", {
  set.seed(1)
  n <- 20
  dat <- data.frame(y = stats::rpois(n, 3))
  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = nbinom2(),
    data = dat,
    control = drm_control(se = FALSE, optimizer = list(eval.max = 1, iter.max = 1))
    # logsigma_clamp left at its drm_control() default, c(-12, 12), margin 3
    # -> saturating band (-15, 15). This is the default public-API config.
  ))
  par <- fit$obj$par
  par[names(par) == "beta_sigma"] <- -177
  reported <- fit$obj$report(par)$log_sigma[[1]]
  expect_true(is.finite(reported))
  expect_gt(reported, -15 - 1e-6) # never reaches the hazard region by default
  g <- fit$obj$gr(par)
  expect_false(anyNA(g))
  expect_true(all(is.finite(g)))
})

test_that("Part D: with the softclamp explicitly disabled, log_sigma = -177 IS reachable, and obj$gr stays finite", {
  set.seed(1)
  n <- 20
  dat <- data.frame(y = stats::rpois(n, 3))
  fit <- allow_nonconvergence(drmTMB(
    bf(y ~ 1, sigma ~ 1),
    family = nbinom2(),
    data = dat,
    control = drm_control(
      se = FALSE,
      logsigma_clamp = NULL, # user explicitly disables the guard
      optimizer = list(eval.max = 1, iter.max = 1)
    )
  ))
  par0 <- fit$obj$par
  sig_idx <- names(par0) == "beta_sigma"

  for (log_sigma_val in c(-177, -200, -400)) {
    par <- par0
    par[sig_idx] <- log_sigma_val
    reported <- fit$obj$report(par)$log_sigma[[1]]
    expect_equal(reported, log_sigma_val) # confirms the hazard region really is reached

    fn <- fit$obj$fn(par)
    g <- fit$obj$gr(par)
    expect_true(is.finite(fn))
    expect_false(anyNA(g))
    expect_true(all(is.finite(g)))
  }
})
