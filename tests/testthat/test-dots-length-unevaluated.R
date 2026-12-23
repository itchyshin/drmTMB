# Unused `...` checks must not force (evaluate) the dot arguments: a dot
# argument that errors when evaluated should still reach the intended
# "unused arguments" message instead of its own error.

test_that("corpairs() rejects extra arguments without evaluating them", {
  dat <- data.frame(y = c(-0.4, 0.1, 0.7, 1.0, 1.3), x = c(-1, 0, 1, 2, 3))
  fit <- drmTMB(bf(y ~ x), family = gaussian(), data = dat)

  expect_error(
    corpairs(fit, extra = stop("dot argument was evaluated")),
    "only used when"
  )
  expect_error(corpairs(fit, extra = 1), "only used when")
  expect_equal(nrow(corpairs(fit)), 0L)
})

test_that("predict.drmTMB_julia() rejects reserved dots without evaluating them", {
  fake <- structure(list(), class = "drmTMB_julia")

  expect_error(
    predict(fake, extra = stop("dot argument was evaluated")),
    "reserved for future options"
  )
  expect_error(predict(fake, extra = 1), "reserved for future options")
})
