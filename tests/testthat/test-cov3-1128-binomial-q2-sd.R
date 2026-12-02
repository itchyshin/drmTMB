# Coverage: labelled Binomial q=2 SD gate in R/binomial-q2-sd.R (cov3 slice).

labelled_animal_term <- function() {
  list(
    type = "animal",
    group = "id",
    structure = "A",
    covariance_label = "p",
    coef_names = c("(Intercept)", "x"),
    variables = c("x")
  )
}

labelled_phylo_term <- function() {
  list(
    type = "phylo",
    group = "id",
    tree = "tree",
    covariance_label = "p",
    coef_names = c("(Intercept)", "x"),
    variables = c("x")
  )
}

two_sd <- list(list(), list())

test_that("drm_binomial_labelled_q2_ok enforces provider, link, and arity", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  animal <- labelled_animal_term()
  expect_false(ok(NULL, two_sd, "logit"))
  expect_true(ok(animal, two_sd, "logit"))
  relmat <- animal
  relmat$type <- "relmat"
  relmat$structure <- "relmat"
  expect_false(ok(relmat, two_sd, "logit"))
  phylo <- labelled_phylo_term()
  expect_true(ok(phylo, two_sd, "logit"))
  expect_false(ok(phylo, two_sd, "cloglog"))
  wrong_sd <- list(list())
  expect_false(ok(animal, wrong_sd, "logit"))
  slope_only <- animal
  slope_only$coef_names <- c("x")
  expect_false(ok(slope_only, two_sd, "logit"))
  unlabelled <- animal
  unlabelled$covariance_label <- NULL
  expect_false(ok(unlabelled, two_sd, "logit"))
})

test_that("drm_binomial_labelled_q2_ok accepts animal structure aliases", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  base <- labelled_animal_term()
  for (structure in c("pedigree", "A", "Ainv")) {
    term <- base
    term$structure <- structure
    expect_true(ok(term, two_sd, "logit"))
  }
})