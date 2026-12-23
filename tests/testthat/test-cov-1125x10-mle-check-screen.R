# Coverage shard cursor-cloud-1125x10: check_mle_existence screen on tiny fits.

test_that("check_drm reports mle_existence ok on a simple Gaussian fit", {
  dat <- data.frame(y = rnorm(20), x = rnorm(20))
  fit <- drmTMB(
    bf(y ~ x),
    data = dat,
    family = gaussian(),
    control = drm_control(se = FALSE)
  )
  chk <- check_drm(fit)
  row <- chk[chk$check == "mle_existence", , drop = FALSE]
  expect_s3_class(chk, "data.frame")
  expect_equal(nrow(row), 1L)
  expect_identical(row$status, "ok")
  expect_match(row$message, "finite maximum-likelihood")
  expect_true(attr(chk, "ok"))
})

test_that("check_drm warns on quasi-complete separation", {
  dat <- data.frame(
    y = c(0, 0, 0, 1, 1, 1),
    x = c(-3, -2, -1, 1, 2, 3)
  )
  fit <- drmTMB(
    bf(y ~ x),
    data = dat,
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  chk <- check_drm(fit)
  row <- chk[chk$check == "mle_existence", , drop = FALSE]
  expect_equal(row$status, "warning")
  expect_match(row$value, "binomial_separation")
  expect_match(row$message, "separation")
  expect_false(isTRUE(attr(chk, "ok")))
})

test_that("drm_glm_ray_screen returns a reason for separated binomial fits", {
  dat <- data.frame(
    y = c(0, 0, 0, 1, 1, 1),
    x = c(-3, -2, -1, 1, 2, 3)
  )
  fit <- drmTMB(
    bf(y ~ x),
    data = dat,
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  hit <- drmTMB:::drm_glm_ray_screen(fit)
  expect_type(hit, "list")
  expect_identical(hit$reason, "binomial_separation")
  expect_true(length(hit$flagged) >= 1L)
  expect_true(hit$conclusive)
})

test_that("drm_mle_nonexistent surfaces separation on binomial fixed effects", {
  dat <- data.frame(
    y = c(0, 0, 0, 1, 1, 1),
    x = c(-3, -2, -1, 1, 2, 3)
  )
  fit <- drmTMB(
    bf(y ~ x),
    data = dat,
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  hit <- drmTMB:::drm_mle_nonexistent(fit)
  expect_identical(hit$reason, "binomial_separation")
  expect_true(drmTMB:::drm_mle_nonexistent_is_true(fit))
})

test_that("drm_glm_ray_screen is NULL for mixed binomial outcomes", {
  dat <- data.frame(
    y = c(0, 1, 0, 1, 1, 0),
    x = c(-3, -2, -1, 1, 2, 3)
  )
  fit <- drmTMB(
    bf(y ~ x),
    data = dat,
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  expect_null(drmTMB:::drm_glm_ray_screen(fit))
  expect_false(drmTMB:::drm_mle_nonexistent_is_true(fit))
})

test_that("an undecided separation screen is a note, not ok / finite (#2061)", {
  fit_sep <- drmTMB(
    bf(y ~ x),
    data = data.frame(y = c(0, 0, 0, 1, 1, 1), x = 1:6),
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  fit_ok <- drmTMB(
    bf(y ~ 1),
    data = data.frame(y = c(1, 1, 0)),
    family = binomial(),
    control = drm_control(se = FALSE)
  )
  expect_identical(drmTMB:::check_mle_existence(fit_sep)$value, "binomial_separation")
  expect_identical(drmTMB:::check_mle_existence(fit_ok)$value, "finite")

  # A step budget of 0 leaves the screen without an answer.
  testthat::local_mocked_bindings(
    drm_sep_max_iter = function(q) 0L,
    .package = "drmTMB"
  )
  for (fit in list(fit_sep, fit_ok)) {
    hit <- drmTMB:::drm_glm_ray_screen(fit)
    expect_identical(hit$reason, "inconclusive")
    expect_false(hit$conclusive)
    row <- drmTMB:::check_mle_existence(fit)
    expect_identical(row$status, "note")
    expect_identical(row$value, "inconclusive")
    chk <- check_drm(fit)
    expect_identical(chk$status[chk$check == "mle_existence"], "note")
    expect_identical(chk$value[chk$check == "mle_existence"], "inconclusive")
    # Undecided is not a separation verdict.
    expect_null(drmTMB:::drm_mle_nonexistent(fit))
    expect_false(drmTMB:::drm_mle_nonexistent_is_true(fit))
  }
})
