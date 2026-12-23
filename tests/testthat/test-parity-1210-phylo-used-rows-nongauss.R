# #2020: non-Gaussian phylo() uses the same after-mask species rule as the
# Gaussian builder in #2017. A named non-tip on a response-NA row still
# errors. A named non-tip only on a row dropped for a missing predictor does
# not.

TMB::openmp(1)

phylo_used_rows_tree <- function() {
  ape::read.tree(text = "((s1:0.1,s2:0.1):0.1,(s3:0.1,s4:0.1):0.1);")
}

phylo_used_rows_shell <- function(tree) {
  species <- c(rep(tree$tip.label, each = 4L), "sp_extra")
  n <- length(species)
  list(
    species = species,
    n = n,
    extra = n,
    x = stats::rnorm(n)
  )
}

expect_phylo_missing_tip <- function(expr) {
  err <- expect_error(force(expr), class = "rlang_error")
  if (!inherits(err, "error")) {
    return(invisible(err))
  }
  expect_match(conditionMessage(err), "Missing tip label")
  expect_match(conditionMessage(err), "sp_extra", fixed = TRUE)
  invisible(err)
}

test_that("count phylo() checks a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202011)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- stats::rpois(shell$n, lambda = 2)
  y[[shell$extra]] <- NA_integer_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_missing_tip(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::poisson(),
      data = d_na,
      control = drm_control(se = FALSE)
    )
  )

  y_ok <- stats::rpois(shell$n, lambda = 2)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree)),
    family = stats::poisson(),
    data = d_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("continuous positive phylo() checks a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202012)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- stats::rgamma(shell$n, shape = 2, rate = 1)
  y[[shell$extra]] <- NA_real_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_missing_tip(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = stats::Gamma(link = "log"),
      data = d_na,
      control = drm_control(se = FALSE)
    )
  )

  y_ok <- stats::rgamma(shell$n, shape = 2, rate = 1)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = stats::Gamma(link = "log"),
    data = d_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("proportion phylo() checks a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202013)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- 0.1 + 0.8 * stats::rbeta(shell$n, 2, 2)
  y[[shell$extra]] <- NA_real_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_missing_tip(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = beta_family(),
      data = d_na,
      control = drm_control(se = FALSE)
    )
  )

  y_ok <- 0.1 + 0.8 * stats::rbeta(shell$n, 2, 2)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
    family = beta_family(),
    data = d_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("binomial and cumulative phylo() check a non-tip on a response-NA row and ignore one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202014)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)

  y_bin <- stats::rbinom(shell$n, size = 1, prob = 0.4)
  y_bin[[shell$extra]] <- NA_integer_
  d_bin_na <- data.frame(y = y_bin, x = shell$x, species = shell$species)
  expect_phylo_missing_tip(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::binomial(),
      data = d_bin_na,
      control = drm_control(se = FALSE)
    )
  )
  y_bin_ok <- stats::rbinom(shell$n, size = 1, prob = 0.4)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_bin_x <- data.frame(y = y_bin_ok, x = x_na, species = shell$species)
  fit_bin <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree)),
    family = stats::binomial(),
    data = d_bin_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit_bin, "drmTMB")
  expect_equal(fit_bin$nobs, shell$n - 1L)

  levels_y <- c("low", "mid", "high")
  y_ord <- ordered(
    c(rep(levels_y, length.out = shell$n - 1L), "low"),
    levels = levels_y
  )
  y_ord[[shell$extra]] <- NA
  d_ord_na <- data.frame(y = y_ord, x = shell$x, species = shell$species)
  expect_phylo_missing_tip(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = cumulative_logit(),
      data = d_ord_na,
      control = drm_control(se = FALSE)
    )
  )
  y_ord_ok <- ordered(
    c(rep(levels_y, length.out = shell$n - 1L), "low"),
    levels = levels_y
  )
  d_ord_x <- data.frame(y = y_ord_ok, x = x_na, species = shell$species)
  fit_ord <- drmTMB(
    bf(y ~ x + phylo(1 | species, tree = tree)),
    family = cumulative_logit(),
    data = d_ord_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit_ord, "drmTMB")
  expect_equal(fit_ord$nobs, shell$n - 1L)
})

test_that("bivariate phylo() checks a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202015)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y1 <- stats::rnorm(shell$n)
  y2 <- stats::rnorm(shell$n)
  y2[[shell$extra]] <- NA_real_
  d_na <- data.frame(
    y1 = y1,
    y2 = y2,
    x = shell$x,
    species = shell$species
  )
  biv_formula <- bf(
    mu1 = y1 ~ x + phylo(1 | species, tree = tree),
    mu2 = y2 ~ x + phylo(1 | species, tree = tree),
    sigma1 = ~ 1,
    sigma2 = ~ 1,
    rho12 = ~ 1
  )
  expect_phylo_missing_tip(
    drmTMB(
      biv_formula,
      family = biv_gaussian(),
      data = d_na,
      control = drm_control(se = FALSE)
    )
  )

  y1_ok <- stats::rnorm(shell$n)
  y2_ok <- stats::rnorm(shell$n)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(
    y1 = y1_ok,
    y2 = y2_ok,
    x = x_na,
    species = shell$species
  )
  fit <- drmTMB(
    biv_formula,
    family = biv_gaussian(),
    data = d_x,
    control = drm_control(se = FALSE)
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})
