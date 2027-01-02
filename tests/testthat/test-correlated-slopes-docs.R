# Post-#2230 documentation guard (#2237): family help pages and vignettes must
# match the correlated (1 + x | id) mu block admitted for Gamma(link = "log"),
# student(), beta_family(), beta_binomial(), and zero_one_beta().
# The Rd checks read the committed man/*.Rd files, which test-man-roxygen-sync.R
# keeps identical to the roxygen blocks in R/.

test_that("family help pages document correlated (1 + x | id) slopes (#2237)", {
  for (nm in c("student", "beta_family", "zero_one_beta", "beta_binomial")) {
    rd <- test_path("..", "..", "man", paste0(nm, ".Rd"))
    skip_if_not(file.exists(rd), "man/ is unavailable in an installed-package check.")
    text <- gsub("\\s+", " ", paste(readLines(rd, warn = FALSE), collapse = " "))
    expect_true(grepl("(1 + x | id)", text, fixed = TRUE), info = nm)
    expect_true(grepl("point fit only", text, fixed = TRUE), info = nm)
        # REML fits the block since #1742, except with an sd() formula.
    expect_true(grepl("REML = TRUE} is accepted for this block", text, fixed = TRUE), info = nm)
    expect_false(grepl("REML = TRUE}, and", text, fixed = TRUE), info = nm)
    expect_true(grepl('engine = "julia"', text, fixed = TRUE), info = nm)
  }

  read_rd <- function(nm) {
    rd <- test_path("..", "..", "man", paste0(nm, ".Rd"))
    skip_if_not(file.exists(rd), "man/ is unavailable in an installed-package check.")
    gsub("\\s+", " ", paste(readLines(rd, warn = FALSE), collapse = " "))
  }

  expect_false(grepl("are supported. Correlated slopes,", read_rd("student"), fixed = TRUE))
  expect_false(grepl("slope. Correlated slopes,", read_rd("beta_binomial"), fixed = TRUE))
  expect_false(grepl("modes. Correlated or labelled effects,", read_rd("zero_one_beta"), fixed = TRUE))
})

test_that("family vignettes do not claim correlated (1 + x | id) slopes are unsupported (#2237)", {
  read_vig <- function(path) {
    full <- test_path("..", "..", path)
    skip_if_not(file.exists(full), "vignettes/ is unavailable in an installed-package check.")
    gsub("\\s+", " ", paste(readLines(full, warn = FALSE), collapse = " "))
  }

  student_vig <- read_vig("vignettes/robust-student.Rmd")
  expect_true(grepl("(1 + x | id)", student_vig, fixed = TRUE))
  expect_false(grepl("exploratory. Correlated slopes,", student_vig, fixed = TRUE))

  prop_vig <- read_vig("vignettes/proportion-beta-binomial.Rmd")
  expect_true(grepl("(1 + x | id)", prop_vig, fixed = TRUE))
  expect_false(grepl("trial weights, correlated or labelled slopes,", prop_vig, fixed = TRUE))
  expect_false(grepl("do not open correlated slopes or", prop_vig, fixed = TRUE))
  expect_false(grepl("- correlated random slopes, labelled covariance blocks", prop_vig, fixed = TRUE))

  fg_vig <- read_vig("vignettes/formula-grammar.Rmd")
  expect_false(grepl("structured-mean routes. Correlated or labelled slopes,", fg_vig, fixed = TRUE))
  expect_false(grepl("other `zoi` slope forms, correlated or labelled covariance,", fg_vig, fixed = TRUE))
  expect_false(grepl("independent numeric slope. Correlated slopes,", fg_vig, fixed = TRUE))
  expect_false(grepl("on `mu` is fitted (point estimate only). Correlated or labelled slopes,", fg_vig, fixed = TRUE))

  mm_vig <- read_vig("vignettes/model-map.Rmd")
  expect_false(grepl("| correlated or labelled non-Gaussian slopes,", mm_vig, fixed = TRUE))

  # Current behaviour: REML is accepted, and binomial takes more than one slope.
  for (text in list(student_vig, prop_vig, fg_vig, mm_vig)) {
    expect_false(grepl("`REML = TRUE`, and `engine", text, fixed = TRUE))
    expect_false(grepl("and `REML = TRUE` are refused", text, fixed = TRUE))
  }
  expect_true(grepl("(1 + x1 + x2 | id)", prop_vig, fixed = TRUE))
  expect_true(grepl("one or more numeric slopes for binomial", mm_vig, fixed = TRUE))
  # The Julia engine takes the binomial block only with an sd() formula for
  # every coefficient.
  expect_true(grepl("unless every coefficient has an `sd()` formula", prop_vig, fixed = TRUE))
  expect_true(grepl("admitted when every coefficient has an `sd()` formula", mm_vig, fixed = TRUE))
})
