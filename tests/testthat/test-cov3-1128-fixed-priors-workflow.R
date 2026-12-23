# Coverage: additional branches in R/fixed-priors-workflow.R (cov3 slice).

test_that("drm_validate_fixed_prior_request guards priors object, links, and controls", {
  d <- data.frame(y = seq_len(8), x = seq_len(8))
  p <- drm_priors(drm_prior_normal("mu", "x", sd = 2))
  validate <- drmTMB:::drm_validate_fixed_prior_request
  expect_no_error(validate(NULL, bf(y ~ x), gaussian(), d))
  expect_error(validate(p[-1], bf(y ~ x), gaussian(), d), "drm_priors")
  expect_error(validate(p, bf(y ~ x), gaussian(), d, penalty = 1), "penalty|MSPL")
  expect_error(
    validate(p, bf(y ~ x), gaussian(link = "log"), d),
    "Gaussian models currently require.*identity link"
  )
  expect_error(
    validate(p, bf(y ~ x), binomial(link = "probit"), d),
    "Gaussian identity|binomial logit"
  )
  sd_prior <- drm_priors(drm_prior_sd_gamma(group = "g", shape = 2, rate = 1))
  expect_error(
    validate(sd_prior, bf(y ~ x, sigma ~ 1), gaussian(), d),
    "random intercept"
  )
  expect_error(
    validate(p, bf(y ~ x, sigma ~ 1), gaussian(), d,
             control = list(logsigma_clamp = c(-2, 2))),
    "logsigma clamp"
  )
  expect_error(
    validate(p, bf(y ~ x), gaussian(), d, control = list(sparse_fixed = TRUE)),
    "dense|aggregated"
  )
  expect_error(
    validate(p, bf(y ~ x), gaussian(), d, control = list(aggregate_gaussian = TRUE)),
    "dense|aggregated"
  )
  expect_error(
    validate(p, bf(y ~ 1, sigma ~ 1, nu ~ 1), gaussian(), d),
    "distributional-parameter formula"
  )
})

test_that("drm_fixed_prior_phylo_lss detects the narrow phylogenetic LSS shape", {
  lss <- drmTMB:::drm_fixed_prior_phylo_lss
  priors <- drm_priors(drm_prior_normal("mu", "(Intercept)", sd = 1))
  expect_false(lss(priors, bf(y ~ x), "binomial"))
  expect_false(lss(priors, bf(y ~ x), "gaussian"))
  skip_if_not_installed("ape")
  tree <- ape::read.tree(text = "((a:0.5,b:0.5):0.5,(c:0.5,d:0.5):0.5);")
  dat <- data.frame(
    y = c(.2, .7, .35, 1.1),
    x = c(-1, 0, 1, .5),
    sp = c("a", "b", "c", "d"),
    z = c(-1, -1, 1, 1)
  )
  f <- bf(
    y ~ x + phylo(1 | sp, tree = tree),
    sigma ~ x,
    sd(sp, level = "phylogenetic") ~ z
  )
  pri_phylo <- drm_priors(
    drm_prior_normal("mu", "x", sd = 1),
    drm_prior_normal("sigma", "x", sd = 1)
  )
  expect_true(lss(pri_phylo, f, "gaussian"))
  expect_false(lss(pri_phylo, bf(y ~ x + phylo(1 | sp, tree = tree)), "gaussian"))
})

test_that("drm_has_fixed_priors and drm_abort_fixed_prior_inference cover SD rows", {
  has <- drmTMB:::drm_has_fixed_priors
  expect_false(has(list(resolved_priors = NULL, resolved_sd_prior = NULL)))
  expect_true(has(list(
    resolved_priors = data.frame(precision = 0),
    resolved_sd_prior = data.frame(block = "g")
  )))
  expect_false(has(list(
    resolved_priors = data.frame(precision = 0),
    resolved_sd_prior = NULL
  )))
  abort <- drmTMB:::drm_abort_fixed_prior_inference
  sd_fit <- structure(
    list(resolved_priors = NULL, resolved_sd_prior = data.frame(dpar = "mu")),
    class = "drmTMB"
  )
  expect_error(abort(sd_fit, "confint"), "SD prior|fixed-effect")
})

test_that("drm_resolve_priors validates inputs and table replay guards", {
  d <- data.frame(y = 1:4, x = 1:4)
  p <- drm_priors(drm_prior_normal("mu", "x", sd = 2))
  expect_error(drm_resolve_priors(y ~ x, gaussian(), d, p), "bf|data frame")
  expect_error(
    drm_resolve_priors(bf(y ~ x), gaussian(), as.matrix(d), p),
    "bf|data frame"
  )
  bad_table <- data.frame(
    prior = "normal(0,2)",
    class = "fixef",
    coef = "all",
    stringsAsFactors = FALSE
  )
  expect_error(drm_resolve_priors(bf(y ~ x, sigma ~ 1), gaussian(), d, bad_table), "invalid fixed selector")
  bin <- drm_resolve_priors(
    bf(y ~ x),
    binomial(),
    data.frame(y = c(0, 1, 1, 0), x = 1:4),
    p
  )
  expect_true(is.data.frame(bin))
  expect_gt(nrow(bin), 0L)
})

test_that("drm_fixed_prior_bridge_options records intercept on ridge selectors", {
  p <- drm_priors(drm_prior_ridge("mu", "all", lambda = 1.5, intercept = "exclude"))
  d <- data.frame(y = seq_len(6), x = seq_len(6))
  r <- drm_resolve_priors(bf(y ~ x, sigma ~ 1), gaussian(), d, p)
  o <- drmTMB:::drm_fixed_prior_bridge_options(p, r)
  expect_identical(o$priors[[1]]$intercept, "exclude")
  expect_equal(o$priors[[1]]$lambda, 1.5)
})