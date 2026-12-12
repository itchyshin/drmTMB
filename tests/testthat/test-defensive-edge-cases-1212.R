## Defensive edge cases (12 Dec): internal helpers handle NA / NULL inputs the
## way their callers and sibling paths expect instead of erroring in base R.

test_that("drm_atom_left_limit() propagates NA responses like the other paths", {
  fd <- list(atoms = 0, d = function(y) rep(0.2, length(y)))
  expect_equal(
    drmTMB:::drm_atom_left_limit(fd, y = c(0.5, NA_real_), upper = c(0.4, NA_real_)),
    c(0.4, NA_real_)
  )
  expect_equal(
    drmTMB:::drm_atom_left_limit(fd, y = c(0, NA_real_), upper = c(0.3, NA_real_)),
    c(0.1, NA_real_)
  )
  ## non-NA behaviour unchanged
  expect_equal(
    drmTMB:::drm_atom_left_limit(fd, y = c(0, 1), upper = c(0.3, 0.9)),
    c(0.1, 0.9)
  )
})

test_that("drm_resolve_sd_target() accepts the NULL fun its validation permits", {
  m <- list(provider = "ordinary", group = "g", dpar = "mu",
            coef = "(Intercept)", block = NA_character_)
  expect_no_error(drmTMB:::drm_resolve_sd_target(list(group = "g"), list(m)))
})
