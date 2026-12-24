# Fast regression tests for formula lookup and Binomial q2 eligibility.
# No model fitting, external engines, or structured covariance construction.

wave9b_formula <- function(entries) {
  structure(list(entries = entries), class = "drm_formula")
}

wave9b_entry <- function(dpar, tag = NULL) {
  list(dpar = dpar, tag = tag)
}

# Isolate the eligibility predicate from parser-specific term construction.
# The copied closure retains the package namespace as its parent; only the two
# downstream parser helpers are replaced, without modifying package bindings.
wave9b_q2_predicate <- function() {
  predicate <- drmTMB:::drm_binomial_labelled_q2_ok
  helpers <- new.env(parent = environment(predicate))
  helpers$structured_mu_type <- function(term) term[["marker"]]
  helpers$structured_term_is_intercept_one_slope <- function(term) {
    identical(term[["shape"]], "intercept_one_slope")
  }
  environment(predicate) <- helpers
  predicate
}

wave9b_term <- function(marker = "animal", provider = "A", label = "p") {
  list(
    marker = marker,
    structure = provider,
    covariance_label = label,
    shape = "intercept_one_slope"
  )
}

test_that("primary location lookup preserves priority and original entries", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  mu1 <- wave9b_entry("mu1", "first bivariate location")
  mu <- wave9b_entry("mu", "first univariate location")
  attr(mu, "metadata") <- list(source = "original")
  entries <- list(
    scale = wave9b_entry("sigma"),
    first = mu1,
    preferred = mu,
    duplicate = wave9b_entry("mu", "second univariate location")
  )
  expect_identical(primary(wave9b_formula(entries)), mu)
  expect_identical(
    primary(wave9b_formula(list(mu1, wave9b_entry("mu1", "second")))),
    mu1
  )
  named <- wave9b_entry(c(parameter = "mu"), "named scalar")
  expect_identical(primary(wave9b_formula(list(named))), named)
})

test_that("entry collection names do not control location selection", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  mu <- wave9b_entry("mu", "selected")
  entries <- list(wave9b_entry("mu1"), mu, wave9b_entry("mu", "later"))
  names(entries) <- c("repeated", "repeated", NA_character_)
  expect_identical(primary(wave9b_formula(entries)), mu)
  entries <- list(wave9b_entry("sd_phylo(\u00e9sp\u00e8ce)"), mu)
  expect_identical(primary(wave9b_formula(entries)), mu)
})

test_that("primary location lookup never partially matches the entry collection", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  stale <- structure(
    list(entries_backup = list(wave9b_entry("mu", "stale"))),
    class = "drm_formula"
  )
  expect_error(primary(stale), "No location formula found")

  current <- wave9b_entry("mu1", "current")
  stale[["entries"]] <- list(current)
  expect_identical(primary(stale), current)
})

test_that("missing locations retain the documented diagnostic", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  expect_error(primary(list()), "must inherit")
  expect_error(primary(wave9b_formula(NULL)), "No location formula found")
  expect_error(primary(wave9b_formula(list())), "No location formula found")
  expect_error(
    primary(wave9b_formula(list(wave9b_entry("sigma"), wave9b_entry("mu2")))),
    "No location formula found"
  )
  expect_error(
    primary(structure(list(), class = "drm_formula")),
    "No location formula found"
  )
})

test_that("malformed formula containers give controlled diagnostics", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  expect_error(
    primary(structure(1L, class = "drm_formula")),
    "expected a list"
  )
  tabular <- data.frame(dpar = "mu")
  class(tabular) <- c("drm_formula", class(tabular))
  expect_error(primary(tabular), "expected a list")
  bad_collections <- list(
    "mu", 1L, TRUE, factor("mu"), character(),
    data.frame(dpar = "mu"), data.frame(),
    matrix(list(wave9b_entry("mu")), nrow = 1L)
  )
  for (bad in bad_collections) {
    expect_error(primary(wave9b_formula(bad)), "entries.*must be a list")
  }
})

test_that("duplicate record fields cannot silently choose a location", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  ambiguous <- structure(
    list(entries = list(wave9b_entry("mu")), entries = list(wave9b_entry("mu1"))),
    class = "drm_formula"
  )
  expect_error(primary(ambiguous), "duplicate.*entries")
  duplicate <- list(dpar = "mu", dpar = "sigma")
  expect_error(primary(wave9b_formula(list(duplicate))), "entry 1:.*dpar")
  unrelated <- list(dpar = "mu", tag = 1, tag = 2)
  expect_identical(primary(wave9b_formula(list(unrelated))), unrelated)
})

test_that("malformed formula entries identify the offending position", {
  primary <- drmTMB:::drm_formula_primary_location_entry
  malformed <- list(
    NULL,
    1L,
    "mu",
    list(),
    list(dpar_extra = "mu"),
    list(dpar = NULL),
    list(dpar = character()),
    list(dpar = NA_character_),
    list(dpar = ""),
    list(dpar = " \t\n"),
    list(dpar = c("mu", "mu1")),
    list(dpar = factor("mu")),
    list(dpar = 1L),
    list(dpar = NA),
    list(dpar = NaN),
    list(dpar = Inf),
    list(dpar = list("mu")),
    list(dpar = matrix("mu")),
    list(dpar = array("mu", dim = c(1L, 1L, 1L))),
    data.frame(dpar = "mu"),
    matrix(list("mu"), nrow = 1L)
  )
  for (bad in malformed) {
    form <- wave9b_formula(list(wave9b_entry("mu"), bad))
    expect_error(primary(form), "entry 2:.*dpar")
  }
})

test_that("tibbles cannot masquerade as formula records or structured terms", {
  skip_if_not_installed("tibble")
  primary <- drmTMB:::drm_formula_primary_location_entry
  tab <- tibble::tibble(dpar = "mu")
  expect_error(primary(wave9b_formula(tab)), "entries.*must be a list")
  expect_error(primary(wave9b_formula(list(tab))), "entry 1:.*dpar")
  eligible <- wave9b_q2_predicate()
  term <- tibble::as_tibble(wave9b_term())
  expect_identical(eligible(term, list(list(), list()), "logit"), FALSE)
})

test_that("formula coercion still preserves caller environment and response", {
  form <- local({
    adjustment <- 4
    drmTMB::bf(y ~ I(x + adjustment), sigma ~ 1)
  })
  out <- stats::formula(form)
  expect_s3_class(out, "formula")
  expect_identical(out[[2L]], quote(y))
  expect_identical(out[[3L]], quote(I(x + adjustment)))
  expect_identical(get("adjustment", envir = environment(out)), 4)
  dat <- data.frame(y = c(3, 5), x = c(1, 2))
  frame <- stats::model.frame(out, data = dat)
  expect_equal(as.numeric(frame[[2L]]), c(5, 6))
  coerced <- stats::as.formula(form)
  expect_identical(environment(coerced), environment(out))
  expect_identical(coerced[[2L]], out[[2L]])
  expect_identical(coerced[[3L]], out[[3L]])
})

test_that("q2 eligibility rejects absent and malformed terms without warnings", {
  eligible <- drmTMB:::drm_binomial_labelled_q2_ok
  entries <- list(list(), list())
  malformed <- list(
    NULL, list(), 1L, TRUE, "animal", NA_real_, factor("animal"),
    as.data.frame(wave9b_term()), matrix(list("p"), nrow = 1L)
  )
  for (bad in malformed) {
    expect_silent(result <- eligible(bad, entries, "logit"))
    expect_identical(result, FALSE)
  }
})

test_that("q2 eligibility requires a genuine nonempty scalar covariance label", {
  eligible <- wave9b_q2_predicate()
  entries <- list(list(), list())
  malformed <- list(
    NULL, character(), NA_character_, "", " \t\n", c("p", "q"),
    c("p", NA_character_), TRUE, NA, 1L, NaN, Inf, factor("p"), list("p"),
    matrix("p"), array("p", dim = c(1L, 1L, 1L))
  )
  for (label in malformed) {
    term <- wave9b_term(label = label)
    expect_silent(result <- eligible(term, entries, "logit"))
    expect_identical(result, FALSE)
  }
  partial <- wave9b_term()
  partial[["covariance_label_backup"]] <- "p"
  partial[["covariance_label"]] <- NULL
  expect_identical(eligible(partial, entries, "logit"), FALSE)
  for (label in list(c(block = "p"), "\u00e9volution", "\u03b1")) {
    expect_identical(eligible(wave9b_term(label = label), entries, "logit"), TRUE)
  }
})

test_that("q2 animal provider validation always returns a scalar logical", {
  eligible <- wave9b_q2_predicate()
  entries <- list(list(), list())
  malformed <- list(
    NULL, character(), NA_character_, "", " ", "Q", "K", "a",
    c("A", "Ainv"), c("A", NA_character_), c("unsupported", "A"),
    TRUE, NA, 1L, NaN, Inf, factor("A"), list("A"), matrix("A"),
    array("Ainv", dim = c(1L, 1L, 1L))
  )
  for (provider in malformed) {
    term <- wave9b_term(provider = provider)
    expect_silent(result <- eligible(term, entries, "logit"))
    expect_identical(result, FALSE)
  }
  partial <- wave9b_term()
  partial[["structure_backup"]] <- "A"
  partial[["structure"]] <- NULL
  expect_identical(eligible(partial, entries, "logit"), FALSE)
  named <- wave9b_term(provider = c(source = "Ainv"))
  expect_identical(eligible(named, entries, "logit"), TRUE)
})

test_that("q2 rejects ambiguous eligibility fields without policing unrelated names", {
  eligible <- wave9b_q2_predicate()
  entries <- list(list(), list())
  labels <- c(wave9b_term(), list(covariance_label = "other"))
  providers <- c(wave9b_term(), list(structure = "Q"))
  expect_identical(eligible(labels, entries, "logit"), FALSE)
  expect_identical(eligible(providers, entries, "logit"), FALSE)
  unrelated <- c(wave9b_term(), list(extra = 1, extra = 2))
  expect_identical(eligible(unrelated, entries, "logit"), TRUE)
  phylo <- c(wave9b_term(marker = "phylo"), list(structure = "other"))
  expect_identical(eligible(phylo, entries, "logit"), TRUE)
})

test_that("q2 eligibility preserves supported providers and link restrictions", {
  eligible <- wave9b_q2_predicate()
  entries <- list(list(coef = "(Intercept)"), list(coef = "x"))
  for (provider in c("A", "Ainv", "pedigree")) {
    for (link in c("logit", "probit", "cloglog")) {
      expect_identical(
        eligible(wave9b_term(provider = provider), entries, link),
        TRUE
      )
    }
  }
  phylo <- wave9b_term(marker = "phylo", provider = NULL)
  expect_identical(eligible(phylo, entries, "logit"), TRUE)
  for (link in list("probit", "cloglog", NULL, NA_character_, character(),
                    c("logit", "probit"), matrix("logit"), factor("logit"))) {
    expect_identical(eligible(phylo, entries, link), FALSE)
  }
  for (marker in c("relmat", "spatial", "unknown")) {
    expect_identical(
      eligible(wave9b_term(marker = marker), entries, "logit"),
      FALSE
    )
  }
})

test_that("q2 eligibility still requires exactly two SD entries and the supported shape", {
  eligible <- wave9b_q2_predicate()
  term <- wave9b_term()
  malformed <- list(
    NULL, list(), list(list()), list(list(), list(), list()),
    matrix(1:2, nrow = 1L), matrix(list(list(), list()), nrow = 1L),
    data.frame(first = 1, second = 2)
  )
  for (entries in malformed) {
    expect_identical(eligible(term, entries, "logit"), FALSE)
  }
  entries <- list(list(), list())
  names(entries) <- c("sd", "sd")
  expect_identical(eligible(term, entries, "logit"), TRUE)
  for (shape in c("intercept", "slope", "multiple_slopes")) {
    term[["shape"]] <- shape
    expect_identical(eligible(term, entries, "logit"), FALSE)
  }
})

test_that("indeterminate q2 shapes cannot leak NA into caller conditions", {
  eligible <- wave9b_q2_predicate()
  entries <- list(list(), list())
  for (value in list(NA, NULL, logical(), c(TRUE, FALSE), 1L)) {
    environment(eligible)$structured_term_is_intercept_one_slope <- function(term) value
    expect_silent(result <- eligible(wave9b_term(), entries, "logit"))
    expect_identical(result, FALSE)
  }
  environment(eligible)$structured_term_is_intercept_one_slope <- function(term) {
    c(valid = TRUE)
  }
  expect_identical(eligible(wave9b_term(), entries, "logit"), TRUE)
})

test_that("incorrect SD counts short-circuit before structured term inspection", {
  eligible <- wave9b_q2_predicate()
  environment(eligible)$structured_mu_type <- function(term) {
    stop("unexpected structured term inspection")
  }
  expect_identical(eligible(wave9b_term(), list(), "logit"), FALSE)
  expect_identical(eligible(wave9b_term(), list(list()), "logit"), FALSE)
  expect_identical(eligible(wave9b_term(), matrix(1:2), "logit"), FALSE)
  expect_identical(
    eligible(wave9b_term(label = matrix("p")), list(list(), list()), "logit"),
    FALSE
  )
})

test_that("unsupported providers short-circuit before shape inspection", {
  eligible <- wave9b_q2_predicate()
  environment(eligible)$structured_term_is_intercept_one_slope <- function(term) {
    stop("unexpected shape inspection")
  }
  entries <- list(list(), list())
  expect_identical(eligible(wave9b_term(provider = "Q"), entries, "logit"), FALSE)
  expect_identical(eligible(wave9b_term(marker = "phylo"), entries, "probit"), FALSE)
  expect_identical(eligible(wave9b_term(marker = "relmat"), entries, "logit"), FALSE)
})

test_that("formula marker evaluation remains lazy and mi preserves attributes", {
  never <- function() stop("marker argument was forced")
  expect_identical(withVisible(drmTMB::meta_V(never())), list(value = NULL, visible = FALSE))
  expect_identical(withVisible(drmTMB::animal(never(), A = never())), list(value = NULL, visible = FALSE))
  expect_identical(withVisible(drmTMB::phylo(never(), tree = never())), list(value = NULL, visible = FALSE))
  expect_identical(withVisible(drmTMB::relmat(never(), Q = never())), list(value = NULL, visible = FALSE))
  x <- structure(c(1, NA_real_, NaN, Inf), names = letters[1:4], units = "custom")
  expect_identical(drmTMB::mi(x), x)
  expect_identical(drmTMB::mi(ordered(c("a", NA, "b"))), ordered(c("a", NA, "b")))
  expect_identical(drmTMB::mi(numeric()), numeric())
  expect_identical(drmTMB::mi(NULL), NULL)
  mat <- matrix(c(1, NA_real_), nrow = 1L, dimnames = list("row", c("a", "b")))
  expect_identical(drmTMB::mi(mat), mat)
  tab <- data.frame(x = c("\u00e9", NA_character_), stringsAsFactors = FALSE)
  expect_identical(drmTMB::mi(tab), tab)
})
