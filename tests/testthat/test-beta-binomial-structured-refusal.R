# After drmTMB #1282, q1 phylo()/relmat() mu intercepts are admitted on
# beta_binomial(). Remaining unsupported structured neighbours still refuse
# at the family validator, with a next-step bullet.
test_that("beta_binomial phylo()/relmat() q1 intercepts fit (#1282)", {
  skip_if_not_installed("ape")
  skip_on_cran()
  set.seed(1282)
  tree <- ape::rcoal(8)
  tree$tip.label <- paste0("s", 1:8)
  K <- diag(8)
  dimnames(K) <- list(tree$tip.label, tree$tip.label)
  dat <- data.frame(
    sp = factor(rep(tree$tip.label, each = 4), levels = tree$tip.label),
    x = stats::rnorm(32)
  )
  dat$success <- stats::rbinom(32, 10, 0.5)
  dat$failure <- 10L - dat$success
  fit_phylo <- drmTMB(
    bf(cbind(success, failure) ~ x + phylo(1 | sp, tree = tree)),
    family = beta_binomial(),
    data = dat
  )
  fit_relmat <- drmTMB(
    bf(cbind(success, failure) ~ x + relmat(1 | sp, K = K)),
    family = beta_binomial(),
    data = dat
  )
  expect_s3_class(fit_phylo, "drmTMB")
  expect_s3_class(fit_relmat, "drmTMB")
  expect_true(isTRUE(fit_phylo$model$structured$phylo_mu$has))
  expect_true(isTRUE(fit_relmat$model$structured$phylo_mu$has))
})

test_that("beta_binomial phylo slopes still refuse with a next-step bullet (#1282)", {
  skip_if_not_installed("ape")
  set.seed(1282)
  tree <- ape::rcoal(8)
  tree$tip.label <- paste0("s", 1:8)
  dat <- data.frame(
    sp = factor(rep(tree$tip.label, each = 4), levels = tree$tip.label),
    x = stats::rnorm(32)
  )
  dat$success <- stats::rbinom(32, 10, 0.5)
  dat$failure <- 10L - dat$success
  err <- expect_error(
    drmTMB(
      bf(cbind(success, failure) ~ x + phylo(0 + x | sp, tree = tree)),
      family = beta_binomial(),
      data = dat
    )
  )
  msg <- gsub("`", "", cli::ansi_strip(conditionMessage(err)), fixed = TRUE)
  msg <- gsub("[[:space:]]+", " ", msg)
  expect_match(msg, "intercept-only", fixed = TRUE)
  expect_match(msg, "phylo(1 | species, tree = tree)", fixed = TRUE)
})
