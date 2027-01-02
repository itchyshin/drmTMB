# Exercise the native boundary directly, before the R wrapper can reorder or
# replace missing parent IDs with zero.
ml_inbreeding <- function(sire, dam) {
  .Call("drm_meuwissen_luo_inbreeding", sire, dam, PACKAGE = "drmTMB")
}

test_that("empty pedigrees, founders and one known parent give exact doubles", {
  expect_identical(ml_inbreeding(integer(), numeric()), numeric())
  expect_identical(ml_inbreeding(integer(3), integer(3)), numeric(3))
  expect_identical(ml_inbreeding(c(0L, 1L, 0L), c(0, 0, 2)), numeric(3))
})

test_that("first cousins share two grandparents", {
  # Full siblings 3 and 4 mate with unrelated founders 5 and 6.
  # Their children 7 and 8 each contribute a path to both grandparents.
  sire <- c(0, 0, 1, 1, 0, 0, 3, 4, 7)
  dam  <- c(0, 0, 2, 2, 0, 0, 5, 6, 8)
  expect_identical(ml_inbreeding(sire, dam), c(numeric(8), 1/16))
})

test_that("successive full-sib matings account for repeated ancestors", {
  sire <- c(0L, 0L, 1L, 1L, 3L, 3L, 5L, 5L, 7L)
  dam  <- c(0L, 0L, 2L, 2L, 4L, 4L, 6L, 6L, 8L)
  expected <- c(numeric(4), 1/4, 1/4, 3/8, 3/8, 1/2)
  expect_identical(ml_inbreeding(sire, dam), expected)
  expect_identical(ml_inbreeding(as.double(dam), sire), expected)
})

test_that("selfing uses the same earlier parent twice", {
  # F(child) = (1 + F(parent)) / 2.
  expect_identical(ml_inbreeding(0:3, 0:3), c(0, 1/2, 3/4, 7/8))
})

test_that("a deep line of unrelated matings stays outbred", {
  # The last individual has unrelated parents. Following the long line
  # halves the ancestor weight enough times to underflow a double.
  sire <- c(0:1100, 0L, 1101L)
  dam <- c(integer(1102), 1102L)
  expect_identical(ml_inbreeding(sire, dam), numeric(length(sire)))
})

test_that("both parents must precede the offspring even when one is unknown", {
  for (bad in list(c(0L, 2L, 0L),    # self-parent
                   c(0L, 3L, 0L),    # forward reference
                   c(0L, 3L, 2L))) { # two-cycle
    expect_error(ml_inbreeding(bad, integer(3)), "sire.*before the offspring")
    expect_error(ml_inbreeding(c(0L, 1L, 1L), as.double(bad)),
                 "dam.*before the offspring")
  }
})

test_that("invalid parent codes fail before truncation or traversal", {
  for (bad in list(NA_integer_, NA_real_, NaN, Inf, -Inf, 1.5)) {
    expect_error(ml_inbreeding(c(0L, 0L, bad), integer(3)), "sire.*finite integer")
    expect_error(ml_inbreeding(integer(3), c(0L, 0L, bad)), "dam.*finite integer")
  }
  for (bad in list(-1L, -1, 4L, 4, .Machine$integer.max + 1)) {
    expect_error(ml_inbreeding(c(0L, 0L, bad), integer(3)), "sire.*out of range")
    expect_error(ml_inbreeding(integer(3), c(0L, 0L, bad)), "dam.*out of range")
  }
})

test_that("native inputs must be integer or double vectors of equal length", {
  for (bad in list("0", FALSE, list(0L), NULL, raw(1), 0+0i)) {
    zeros <- integer(length(bad))
    expect_error(ml_inbreeding(bad, zeros), "integer or double")
    expect_error(ml_inbreeding(zeros, bad), "integer or double")
  }
  expect_error(ml_inbreeding(integer(), 0L), "same length")
  expect_error(ml_inbreeding(0, c(0, 1)), "same length")
})

test_that("oversized pedigrees fail before materializing compact sequences", {
  skip_if(.Machine$sizeof.pointer < 8L)
  long <- 0:.Machine$integer.max
  expect_error(ml_inbreeding(long, long), "INT_MAX")
})
