# #2020: non-Gaussian phylo() uses the same rule as the Gaussian builder in
# #2017. A named non-tip on a response-NA row gives a warning that names it, and
# the fit runs. A named non-tip only on a row dropped for a missing predictor
# gives no such warning.

TMB::openmp(1, DLL = "drmTMB")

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

expect_phylo_species_warning <- function(expr, nobs) {
  warned <- NULL
  fit <- withCallingHandlers(
    expr,
    drmTMB_phylo_species_not_in_tree_warning = function(w) {
      warned <<- c(warned, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(warned, 1L)
  expect_match(warned, "sp_extra", fixed = TRUE)
  expect_equal(fit$nobs, nobs)
}

test_that("count phylo() names a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202011)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- stats::rpois(shell$n, lambda = 2)
  y[[shell$extra]] <- NA_integer_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_species_warning(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::poisson(),
      data = d_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
  )

  y_ok <- stats::rpois(shell$n, lambda = 2)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  expect_no_warning(
    fit <- drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::poisson(),
      data = d_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("continuous positive phylo() names a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202012)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- stats::rgamma(shell$n, shape = 2, rate = 1)
  y[[shell$extra]] <- NA_real_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_species_warning(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = stats::Gamma(link = "log"),
      data = d_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
  )

  y_ok <- stats::rgamma(shell$n, shape = 2, rate = 1)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  expect_no_warning(
    fit <- drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = stats::Gamma(link = "log"),
      data = d_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("proportion phylo() names a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202013)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- 0.1 + 0.8 * stats::rbeta(shell$n, 2, 2)
  y[[shell$extra]] <- NA_real_
  d_na <- data.frame(y = y, x = shell$x, species = shell$species)
  expect_phylo_species_warning(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = beta_family(),
      data = d_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
  )

  y_ok <- 0.1 + 0.8 * stats::rbeta(shell$n, 2, 2)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_x <- data.frame(y = y_ok, x = x_na, species = shell$species)
  expect_no_warning(
    fit <- drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree), sigma ~ 1),
      family = beta_family(),
      data = d_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("binomial and cumulative phylo() name a non-tip on a response-NA row and ignore one only on a masked predictor row (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202014)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)

  y_bin <- stats::rbinom(shell$n, size = 1, prob = 0.4)
  y_bin[[shell$extra]] <- NA_integer_
  d_bin_na <- data.frame(y = y_bin, x = shell$x, species = shell$species)
  expect_phylo_species_warning(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::binomial(),
      data = d_bin_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
  )
  y_bin_ok <- stats::rbinom(shell$n, size = 1, prob = 0.4)
  x_na <- shell$x
  x_na[[shell$extra]] <- NA_real_
  d_bin_x <- data.frame(y = y_bin_ok, x = x_na, species = shell$species)
  expect_no_warning(
    fit_bin <- drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = stats::binomial(),
      data = d_bin_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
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
  expect_phylo_species_warning(
    drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = cumulative_logit(),
      data = d_ord_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
  )
  y_ord_ok <- ordered(
    c(rep(levels_y, length.out = shell$n - 1L), "low"),
    levels = levels_y
  )
  d_ord_x <- data.frame(y = y_ord_ok, x = x_na, species = shell$species)
  expect_no_warning(
    fit_ord <- drmTMB(
      bf(y ~ x + phylo(1 | species, tree = tree)),
      family = cumulative_logit(),
      data = d_ord_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
  )
  expect_s3_class(fit_ord, "drmTMB")
  expect_equal(fit_ord$nobs, shell$n - 1L)
})

test_that("bivariate phylo() names a non-tip on a response-NA row and ignores one only on a masked predictor row (#2020)", {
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
  expect_phylo_species_warning(
    drmTMB(
      biv_formula,
      family = biv_gaussian(),
      data = d_na,
      control = drm_control(se = FALSE)
    ),
    nobs = shell$n - 1L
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
  expect_no_warning(
    fit <- drmTMB(
      biv_formula,
      family = biv_gaussian(),
      data = d_x,
      control = drm_control(se = FALSE)
    ),
    class = "drmTMB_phylo_species_not_in_tree_warning"
  )
  expect_s3_class(fit, "drmTMB")
  expect_equal(fit$nobs, shell$n - 1L)
})

test_that("a species in several phylo() terms is named once, and transformed responses are covered (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202016)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  y <- stats::rnbinom(shell$n, mu = 4, size = 3)
  y[[shell$extra]] <- NA_integer_
  d <- data.frame(y = y, species = shell$species)
  term <- list(group = "species", tree = quote(tree))
  expect_phylo_species_warning(
    {
      drm_warn_phylo_species_not_in_tree(
        d,
        list(term, NULL, term),
        environment(),
        rows = !is.na(d$y),
        response = "log(y + 1)"
      )
      list(nobs = sum(!is.na(d$y)))
    },
    nobs = shell$n - 1L
  )
})

test_that("the remaining phylo() families give the same warning (#2020)", {
  skip_if_not_installed("ape")
  set.seed(202017)
  tree <- phylo_used_rows_tree()
  shell <- phylo_used_rows_shell(tree)
  d <- data.frame(
    pos = stats::rgamma(shell$n, shape = 2, rate = 1),
    count = stats::rnbinom(shell$n, mu = 4, size = 3),
    prop = c(0, 1, stats::rbeta(shell$n - 2L, 2, 2)),
    x = shell$x,
    species = shell$species
  )
  d[shell$extra, c("pos", "count", "prop")] <- NA
  models <- list(
    list(bf(log(pos) ~ 1, sigma ~ 1, nu ~ 1 + phylo(1 | species, tree = tree)), student()),
    list(bf(pos ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1), lognormal()),
    list(bf(pos ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1), tweedie()),
    list(bf(prop ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1), zero_one_beta()),
    list(bf(count ~ 1 + phylo(1 | species, tree = tree), sigma ~ 1), nbinom2()),
    list(bf(count ~ 1, sigma ~ 1 + phylo(1 + x | species, tree = tree)), nbinom2())
  )
  for (model in models) {
    # tryCatch() stops at the warning, so no optimisation is run here.
    cnd <- tryCatch(
      drmTMB(model[[1L]], family = model[[2L]], data = d),
      drmTMB_phylo_species_not_in_tree_warning = identity
    )
    expect_s3_class(cnd, "drmTMB_phylo_species_not_in_tree_warning")
  }
})
