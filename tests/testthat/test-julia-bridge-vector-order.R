# The bridge turns the Julia result into R lists. For a two-response model the
# per-response vectors (fitted, residuals, sigma) arrive as a Julia Dict, and
# the order of a Dict's keys depends on the Julia version: mu1, mu2 on 1.13.5
# but mu2, mu1 on 1.10.14. drm_julia_plain() is the one place those vectors are
# decoded, so it must give the same order whatever order the keys arrive in.
# These tests need no Julia.

test_that("two-response vectors come out as mu1, mu2 whichever order they arrive in", {
  a <- c(1, 2, 3)
  b <- c(4, 5, 6)
  one_two <- drmTMB:::drm_julia_plain(list(mu1 = a, mu2 = b))
  two_one <- drmTMB:::drm_julia_plain(list(mu2 = b, mu1 = a))
  expect_identical(names(one_two), c("mu1", "mu2"))
  expect_identical(names(two_one), c("mu1", "mu2"))
  expect_identical(two_one, one_two)
  expect_identical(two_one$mu1, a)
  expect_identical(two_one$mu2, b)
})

test_that("two-response scale vectors come out as sigma1, sigma2, nu, rho12", {
  v <- list(sigma1 = c(0.5, 0.6), sigma2 = c(0.7, 0.8), nu = c(5, 5), rho12 = c(0.1, 0.1))
  # The two orders measured from Julia: 1.10.14 and 1.13.5.
  arrivals <- list(
    c("sigma1", "rho12", "sigma2", "nu"),
    c("nu", "sigma1", "rho12", "sigma2"),
    c("rho12", "nu", "sigma2", "sigma1")
  )
  for (arrival in arrivals) {
    out <- drmTMB:::drm_julia_plain(v[arrival])
    expect_identical(names(out), c("sigma1", "sigma2", "nu", "rho12"))
    expect_identical(out$sigma2, v$sigma2)
    expect_identical(out$rho12, v$rho12)
  }
  no_nu <- drmTMB:::drm_julia_plain(v[c("rho12", "sigma2", "sigma1")])
  expect_identical(names(no_nu), c("sigma1", "sigma2", "rho12"))
})

test_that("one-response vectors keep the order they arrive in", {
  # Only a two-response result is put in the fixed order. A one-response fit has
  # no mu1/mu2/sigma1/sigma2, so names such as sigma, nu and zi stay as they came.
  v <- list(sigma = c(0.5, 0.6), nu = c(5, 5), zi = c(0.1, 0.1))
  for (arrival in list(
    c("sigma", "nu"), c("nu", "sigma"),
    c("zi", "nu", "sigma"), c("nu", "zi", "sigma"), c("sigma", "zi", "nu")
  )) {
    out <- drmTMB:::drm_julia_plain(v[arrival])
    expect_identical(names(out), arrival, info = paste(arrival, collapse = ","))
    expect_identical(out[[arrival[[1L]]]], v[[arrival[[1L]]]])
  }
  one <- drmTMB:::drm_julia_plain(list(mu = c(1, 2), sigma = c(3, 4)))
  expect_identical(names(one), c("mu", "sigma"))
  one <- drmTMB:::drm_julia_plain(list(sigma = c(3, 4), mu = c(1, 2)))
  expect_identical(names(one), c("sigma", "mu"))
})

test_that("restoring the row order and decoding keep mu1, mu2 for either arrival order", {
  row_order <- c(2L, 3L, 1L)
  for (arrival in list(c("mu1", "mu2"), c("mu2", "mu1"))) {
    pieces <- list(mu1 = c(10, 20, 30), mu2 = c(40, 50, 60))[arrival]
    result <- list(fitted = pieces, residuals = pieces, sigma = pieces)
    restored <- drmTMB:::drm_julia_restore_row_order(result, row_order)
    for (field in c("fitted", "residuals")) {
      out <- drmTMB:::drm_julia_plain(restored[[field]])
      expect_identical(names(out), c("mu1", "mu2"), info = paste(field, paste(arrival, collapse = ",")))
      expect_identical(out$mu1, c(30, 10, 20))
      expect_identical(out$mu2, c(60, 40, 50))
    }
  }
})

test_that("other decoded shapes are untouched", {
  expect_null(drmTMB:::drm_julia_plain(NULL))
  expect_identical(drmTMB:::drm_julia_plain(c(1, 2)), c(1, 2))
  expect_identical(drmTMB:::drm_julia_plain(list()), list())
  expect_identical(drmTMB:::drm_julia_plain(list(1, 2)), c(1, 2))
  # Names outside the two-response set keep the order they arrived in.
  expect_identical(
    names(drmTMB:::drm_julia_plain(list(trials = 1, other = 2))),
    c("trials", "other")
  )
  # A stray two-response name beside unlisted ones still puts the listed names
  # in the fixed order, and the unlisted ones after them in arrival order.
  expect_identical(
    names(drmTMB:::drm_julia_plain(list(other = 2, mu2 = 1, mu1 = 3, trials = 1))),
    c("mu1", "mu2", "other", "trials")
  )
  m <- matrix(1:4, 2)
  expect_identical(drmTMB:::drm_julia_plain(m), m)
})
