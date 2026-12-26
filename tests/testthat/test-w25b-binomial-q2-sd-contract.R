w25b_q2_term <- function(type = "animal", structure = "A") {
  list(
    type = type, structure = structure, covariance_label = "p",
    coef_names = c("(Intercept)", "x"), variables = "x", group = "id"
  )
}

test_that("labelled Binomial q2 rejects malformed terms and scalar fields", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  sd2 <- list(1, 2)
  for (term in list(NULL, 1, "animal", NA, TRUE, factor("animal"), list())) {
    expect_identical(ok(term, sd2, "logit"), FALSE)
  }

  invalid <- list(NULL, character(), NA_character_, "", " \t", NA, 1L, TRUE,
                  factor("A"), list("A"), c("A", "B"), c("x", "z"))
  for (type in c("animal", "phylo")) {
    term <- w25b_q2_term(type)
    for (value in c(invalid, list(c("logit", "probit")))) {
      expect_identical(ok(term, sd2, value), FALSE)
      bad <- term
      bad$covariance_label <- value
      expect_identical(ok(bad, sd2, "logit"), FALSE)
    }
  }
  for (field in c("structure", "type", "variables")) {
    for (value in invalid) {
      term <- w25b_q2_term()
      term[[field]] <- value
      expect_identical(ok(term, sd2, "logit"), FALSE, info = field)
    }
  }
  term <- w25b_q2_term()
  term$covariance_label <- NULL
  term$covariance_labels <- "p"
  expect_identical(ok(term, sd2, "logit"), FALSE)
})

test_that("labelled Binomial q2 needs two non-NULL SD entries", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  invalid <- list(NULL, 1:2, c("a", "b"), list(), list(1), list(1, 2, 3),
                  list(NULL, 2), list(1, NULL), list(NULL, NULL))
  for (type in c("animal", "phylo")) {
    term <- w25b_q2_term(type)
    for (entries in invalid) {
      expect_identical(ok(term, entries, "logit"), FALSE)
    }
    expect_identical(ok(term, list(a = list(), b = list()), "logit"), TRUE)
  }
})

test_that("labelled Binomial q2 preserves the provider and link table", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  sd2 <- list(1, 2)
  for (link in c("logit", "probit", "cloglog")) {
    for (key in c("A", "Ainv", "pedigree")) {
      expect_identical(ok(w25b_q2_term("animal", key), sd2, link), TRUE)
    }
    for (key in c("K", "Q", "tree", "a", " A ")) {
      expect_identical(ok(w25b_q2_term("animal", key), sd2, link), FALSE)
    }
    for (type in c("relmat", "spatial", "temporal", "phylo_interaction")) {
      expect_identical(ok(w25b_q2_term(type), sd2, link), FALSE)
    }
    phylo <- w25b_q2_term("phylo")
    phylo$structure <- NULL
    phylo$tree <- "tree"
    expect_identical(ok(phylo, sd2, link), identical(link, "logit"))
  }
  for (link in c("LOGIT", " logit ", "unknown")) {
    expect_identical(ok(w25b_q2_term("phylo"), sd2, link), FALSE)
  }
})

test_that("labelled Binomial q2 requires an intercept and one matching slope", {
  ok <- drmTMB:::drm_binomial_labelled_q2_ok
  invalid <- list(NULL, character(), "x", "(Intercept)", c("x", "z"),
                  c("x", "(Intercept)"), c("(Intercept)", "z"),
                  c("(Intercept)", NA_character_), c("(Intercept)", "x", "z"))
  for (type in c("animal", "phylo")) {
    term <- w25b_q2_term(type)
    for (coefs in invalid) {
      term$coef_names <- coefs
      expect_identical(ok(term, list(1, 2), "logit"), FALSE)
    }
  }
})
