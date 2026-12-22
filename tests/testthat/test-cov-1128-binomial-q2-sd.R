# Coverage: labelled Binomial q=2 SD gate in R/binomial-q2-sd.R.

labelled_animal_term <- function() {
  list(
    type = "animal",
    group = "id",
    structure = "pedigree",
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

test_that("drm_binomial_labelled_q2_ok rejects unlabelled or malformed terms", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  term <- labelled_animal_term()
  expect_false(ok(NULL, two_sd, "logit"))
  expect_true(ok(term, two_sd, "logit"))
  unlabelled <- term
  unlabelled$covariance_label <- NULL
  expect_false(ok(unlabelled, two_sd, "logit"))
  bad_coefs <- term
  bad_coefs$coef_names <- c("(Intercept)")
  expect_false(ok(bad_coefs, two_sd, "logit"))
  expect_false(ok(term, list(list()), "logit"))
  expect_false(ok(term, list(list(), list(), list()), "logit"))
})

test_that("drm_binomial_labelled_q2_ok admits animal and phylo logit labelled q2 blocks", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  term <- labelled_animal_term()
  expect_true(ok(term, two_sd, "logit"))
  for (structure in c("pedigree", "A", "Ainv")) {
    animal <- term
    animal$structure <- structure
    expect_true(ok(animal, two_sd, "logit"))
  }
  expect_true(ok(labelled_phylo_term(), two_sd, "logit"))
  expect_false(ok(labelled_phylo_term(), two_sd, "probit"))
  spatial <- labelled_animal_term()
  spatial$type <- "spatial"
  expect_false(ok(spatial, two_sd, "logit"))
})
