# Regression tests for issue #2175: staged association must refuse unconverged
# margins and record/display margin convergence status.

w1b_2175_data <- function() {
  set.seed(91L)
  n <- 144L
  x <- seq(-1, 1, length.out = n)
  z1 <- stats::rnorm(n)
  z2 <- .43 * z1 + sqrt(1 - .43^2) * stats::rnorm(n)
  data.frame(
    x = x,
    y = .3 + .7 * x + z1,
    b = as.integer(z2 > stats::qnorm(stats::plogis(.2 - .6 * x), lower.tail = FALSE))
  )
}

testthat::test_that("associate_pairs() and biv_associate() refuse not_converged margins (#2175)", {
  d <- w1b_2175_data()
  short <- drm_control(
    optimizer = list(iter.max = 1L, eval.max = 2L),
    newton_polish = FALSE
  )

  g <- suppressWarnings(
    drmTMB(bf(y ~ x, sigma ~ x), stats::gaussian(), d, control = short)
  )
  b <- drmTMB(bf(b ~ x), stats::binomial(), d)

  info <- convergence_info(g)
  testthat::expect_identical(info$convergence_status, "not_converged")
  testthat::expect_identical(as.integer(info$optimizer_code), 1L)
  testthat::expect_identical(convergence_status(b), "converged")

  testthat::expect_error(
    associate_pairs(g, b, kernel = latent_normal(), association = ~ 1),
    regexp = "fit_1.*not_converged.*optimizer code 1",
    class = "drmTMB_unconverged_margin_error"
  )
  testthat::expect_error(
    associate_pairs(b, g, kernel = latent_normal(), association = ~ 1),
    regexp = "fit_2.*not_converged.*optimizer code 1",
    class = "drmTMB_unconverged_margin_error"
  )

  testthat::expect_error(
    suppressWarnings(biv_associate(
      bf(y ~ x, sigma ~ x),
      bf(b ~ x),
      family = list(stats::gaussian(), stats::binomial()),
      data = d,
      control_1 = short
    )),
    regexp = "fit_1.*not_converged.*optimizer code 1",
    class = "drmTMB_unconverged_margin_error"
  )
  testthat::expect_error(
    suppressWarnings(biv_associate(
      bf(b ~ x),
      bf(y ~ x, sigma ~ x),
      family = list(stats::binomial(), stats::gaussian()),
      data = d,
      control_2 = short
    )),
    regexp = "fit_2.*not_converged.*optimizer code 1",
    class = "drmTMB_unconverged_margin_error"
  )
})

testthat::test_that("associate_pairs() records degenerate and converged margin status (#2175)", {
  d <- w1b_2175_data()
  g_ok <- drmTMB(bf(y ~ x, sigma ~ x), stats::gaussian(), d)
  b_ok <- drmTMB(bf(b ~ x), stats::binomial(), d)

  # An aliased covariate leaves the margin "degenerate" with the same fitted
  # values, so the association is still valid and must not be refused.
  d$x2 <- 2 * d$x
  g_alias <- suppressWarnings(
    drmTMB(bf(y ~ x + x2, sigma ~ x), stats::gaussian(), d)
  )
  testthat::expect_identical(convergence_status(g_alias), "degenerate")
  aliased <- associate_pairs(g_alias, b_ok, kernel = latent_normal(), association = ~ 1)
  testthat::expect_identical(aliased$status, "interior")
  testthat::expect_equal(
    aliased$eta,
    associate_pairs(g_ok, b_ok, kernel = latent_normal(), association = ~ 1)$eta,
    tolerance = 1e-5
  )
  testthat::expect_identical(
    aliased$diagnostics$margin_convergence_status,
    c(fit_1 = "degenerate", fit_2 = "converged")
  )
  aliased_text <- paste(utils::capture.output(print(aliased), type = "message"), collapse = "\n")
  testthat::expect_match(aliased_text, "margin convergence: fit_1=degenerate", fixed = TRUE)

  assoc <- associate_pairs(g_ok, b_ok, kernel = latent_normal(), association = ~ 1)
  wrapped <- biv_associate(
    bf(y ~ x, sigma ~ x),
    bf(b ~ x),
    family = list(stats::gaussian(), stats::binomial()),
    data = d
  )

  testthat::expect_identical(assoc$status, "interior")
  testthat::expect_identical(wrapped$status, "interior")
  testthat::expect_identical(assoc$margins$fit_1$convergence_status, "converged")
  testthat::expect_identical(assoc$margins$fit_2$convergence_status, "converged")
  testthat::expect_identical(
    assoc$diagnostics$margin_convergence_status,
    c(fit_1 = "converged", fit_2 = "converged")
  )
  testthat::expect_identical(
    wrapped$diagnostics$margin_convergence_status,
    c(fit_1 = "converged", fit_2 = "converged")
  )
  testthat::expect_identical(
    summary(assoc)$diagnostics$margin_convergence_status,
    c(fit_1 = "converged", fit_2 = "converged")
  )

  ok_text <- paste(utils::capture.output(print(assoc), type = "message"), collapse = "\n")
  testthat::expect_false(grepl("margin convergence:", ok_text, fixed = TRUE))
})

testthat::test_that("boundary margin status is allowed and displayed by print and summary (#2175)", {
  set.seed(1496L)
  dat_nb <- data.frame(y = stats::rbinom(200L, size = 10L, prob = 0.6))
  nb_boundary <- suppressWarnings(
    drmTMB(bf(y ~ 1, sigma ~ 1), family = nbinom2(), data = dat_nb)
  )
  testthat::expect_identical(convergence_status(nb_boundary), "boundary")
  testthat::expect_identical(
    drmTMB:::drm_pair_validate_margin_convergence(nb_boundary, "fit_2"),
    "boundary"
  )

  d <- w1b_2175_data()
  assoc <- biv_associate(
    bf(y ~ x, sigma ~ x),
    bf(b ~ x),
    family = list(stats::gaussian(), stats::binomial()),
    data = d
  )
  assoc$diagnostics$margin_convergence_status <- c(
    fit_1 = "converged",
    fit_2 = "boundary"
  )
  print_text <- paste(
    utils::capture.output(print(assoc), type = "message"),
    collapse = "\n"
  )
  summary_text <- paste(
    utils::capture.output(print(summary(assoc)), type = "message"),
    collapse = "\n"
  )
  testthat::expect_match(
    print_text,
    "margin convergence: fit_1=converged, fit_2=boundary",
    fixed = TRUE
  )
  testthat::expect_match(
    summary_text,
    "margin convergence: fit_1=converged, fit_2=boundary",
    fixed = TRUE
  )
})
