test_that("calibration stops only at the first irreversible fixed-budget decision", {
  # B=39 means exactly one exceedance gives p=.05, still a rejection.
  x <- c(NA, 1 - 1e-6, 1, rep(0, 36))
  fetch <- function(i) {
    if (i > 3L) stop("refitted a redundant draw")
    x[i]
  }
  a <- drm_sd_calibrate(1, 39, fetch)
  expect_true(a$include)
  expect_equal(a$used, 3L)
  expect_equal(a$failed, 1L)
  expect_equal(a$bounds, c(3/40, 1))
  never <- function(i) stop("a draw was not needed")
  expect_true(drm_sd_calibrate(1e-6, 39, never)$include)
  expect_equal(drm_sd_calibrate(0, 39, never)$bounds, c(1, 1))
  expect_true(drm_sd_calibrate(5, 18, never)$include)
  expect_true(is.na(drm_sd_calibrate(NA_real_, 39, never)$include))
  b <- drm_sd_calibrate(2, 39, function(i) 0)
  expect_false(b$include)
  expect_equal(b$used, 38L)
  expect_equal(b$bounds, c(.025, .05))
  c <- drm_sd_calibrate(2, 39, function(i) if (i == 1) 2 else if (i == 3) NA_real_ else 0)
  expect_true(is.na(c$include))
  expect_equal(c$bounds, c(.05, .075))
  expect_equal(c$used, 39L)
})

test_that("all small ordered streams agree with exhaustive tail counting", {
  values <- c(0, 1, NA_real_)
  bank <- as.matrix(expand.grid(rep(list(values), 5)))
  # Compare at each attainable probability, including the equality case.
  for (alpha in (1:5) / 6) {
    result <- apply(bank, 1, function(x) {
      a <- drm_sd_calibrate(1, 5, function(i) x[i], alpha = alpha)
      known <- sum(x == 1, na.rm = TRUE)
      p <- (1 + known + c(0, sum(is.na(x)))) / 6
      verdict <- if (p[1] > alpha) TRUE else if (p[2] <= alpha) FALSE else NA
      identical(a$include, verdict) && a$bounds[1] <= p[1] && a$bounds[2] >= p[2]
    })
    expect_true(all(result))
  }
})

test_that("profile improvement and malformed refits cannot count as non-exceedances", {
  expect_equal(drm_sd_lr(c(3, 3, 3, NA, Inf), c(2, 3 + 1e-9, 3.1, 1, 1)),
               c(2, 0, NA, NA, NA))
  expect_error(drm_sd_lr(1, c(1, 2)), "length")
  for (B in list(0, -1, 2.5, Inf, NA, c(1, 2), "39")) {
    expect_error(drm_sd_calibrate(1, B, identity), "B")
  }
  for (alpha in list(NA, 0, 1, .1:2, Inf)) {
    expect_error(drm_sd_calibrate(1, 39, identity, alpha), "alpha")
  }
  expect_error(drm_sd_calibrate(-1, 39, identity), "observed")
  expect_error(drm_sd_calibrate(1, 39, function(i) 1:2), "refit")
  expect_error(drm_sd_calibrate(1, 39, function(i) -1), "refit")
})

test_that("percentile decisions match closed type-1 intervals with incomplete draws", {
  targets <- c(0, .1, .25, .5, 1)
  for (B in c(19L, 39L, 40L, 41L, 79L, 80L, 81L)) {
    for (lost in c(0L, 1L, 3L, B)) {
      x <- rep(c(0, .25, .5, .25), length.out = B)
      x[seq_len(lost)] <- NA_real_
      q <- function(fill) {
        quantile(replace(x, is.na(x), fill), c(.025, .975), type = 1, names = FALSE)
      }
      lo <- q(0)
      hi <- q(Inf)
      full <- ifelse(targets < lo[1] | targets > hi[2], FALSE,
                     ifelse(targets >= hi[1] & targets <= lo[2], TRUE, NA))
      a <- drm_sd_percentile(targets, B, function(i) x[i])
      expect_identical(a$include, full)
      expect_lte(a$used, B)
    }
  }
  a <- drm_sd_percentile(c(.2, .5), 39, function(i) c(.2, .5)[i])
  expect_equal(a$used, 2)
  expect_true(all(a$include))
  expect_error(drm_sd_percentile(c(0, -1), 39, identity), "target")
  expect_error(drm_sd_percentile(.2, 39, function(i) -1), "refit")
})

test_that("paired Monte Carlo errors preserve denominators, pairing and unknowns", {
  x <- c(TRUE, TRUE, FALSE, NA)
  y <- c(TRUE, FALSE, TRUE, TRUE)
  a <- drm_sd_paired(x, y)
  expect_equal(a$available, 3L)
  expect_equal(a$attempted, 4L)
  expect_equal(a$lower, -.25)
  expect_equal(a$upper, 0)
  expect_equal(a$estimate, 0)
  expect_equal(a$mcse, sd(c(0, 1, -1)) / sqrt(3))
  expect_equal(drm_sd_paired(y, y)$mcse, 0)
  expect_true(is.na(drm_sd_paired(NA, TRUE)$estimate))
  expect_true(is.na(drm_sd_paired(TRUE, FALSE)$mcse))
  expect_error(drm_sd_paired(y, x[-1]), "paired")
  expect_error(drm_sd_paired(1:3, y), "paired")
})

test_that("at zero the concentrated likelihood matches TMB with the group removed", {
  set.seed(692903)
  g <- factor(rep(1:10, each = 10L))
  x <- rep(seq(-1, 1, length.out = 10), 10)
  y <- .5 * x + .1 * rnorm(10)[g] + exp(.3 * x) * rnorm(100)
  z <- drm_sd_zero_fit(y)
  expect_lt(z$score, 0)
  null <- drmTMB(bf(y ~ x, sigma ~ x), data = data.frame(x, y))
  expect_true(is_converged(null))
  expect_equal(z$ll, as.numeric(logLik(null)), tolerance = 1e-9)
  expect_lt(abs(z$ll - as.numeric(logLik(null))), 1e-6)
  expect_equal(names(coef(null)), c("mu", "sigma"))
  expect_lt(abs(coef(null)$mu[["x"]] - .5), .35)
  expect_lt(abs(coef(null)$sigma[["x"]] - .3), .35)
  for (u in c(1e-8, 1e8)) {
    changed <- drm_sd_zero_fit(u * y)
    expect_lt(abs(changed$ll + length(y) * log(u) - z$ll), 1e-8)
    expect_equal(changed$score, z$score, tolerance = 1e-6)
  }
  expect_gt(drm_sd_zero_fit(y + as.integer(g))$score, 0)
  expect_null(drm_sd_zero_fit(rep(1, 100)))
  expect_null(drm_sd_zero_fit(1 + 3 * x))
  expect_error(drm_sd_zero_fit(y[-1]), "groups")
  expect_error(drm_sd_zero_fit(c(NA_real_, y[-1])), "groups")
})

test_that("pairing preserves labels and unknown contrasts for every combination", {
  x <- c(a = FALSE, b = TRUE, c = NA)
  expect_error(drm_sd_paired(x, rev(x)), "paired")
  expect_error(drm_sd_paired(x[c(2, 2)], x[c(2, 2)]), "paired")
  expect_error(drm_sd_paired(matrix(x), x), "paired")
  for (a in x) for (b in x) {
    d <- drm_sd_paired(a, b)
    fill <- function(z) if (is.na(z)) c(FALSE, TRUE) else z
    possible <- outer(fill(a), fill(b), "-")
    expect_equal(c(d$lower, d$upper), range(possible))
  }
  expect_error(drm_sd_lr(1, 2, tol = -1), "tol")
  expect_error(drm_sd_calibrate(1, 39, identity, tol = Inf), "tol")
})

test_that("R reproduces direct Julia decisions and the first decisive draw", {
  bank <- read.csv(test_path("fixtures", "w69-sd-calibration", "reference.csv"))
  expect_identical(bank$id, seq_len(40))
  expect_identical(sort(unique(bank$groups)), c(10L, 30L))
  expect_identical(sort(unique(bank$truth)), c(0, .1, .5))
  expect_identical(table(bank$strict) |> as.integer(), c(20L, 20L))
  lr <- as.matrix(bank[paste0("lr", 1:39)])
  for (i in seq_len(nrow(bank))) {
    a <- drm_sd_calibrate(bank$observed[i], ncol(lr), function(k) lr[i, k])
    expect_identical(a$used, bank$decision_draw[i], info = paste("row", i))
    expect_identical(a$include, as.logical(bank$include[i]), info = paste("row", i))
    if (is.finite(bank$observed[i])) {
      # A prefix must already force the decision even if *all* unused
      # draws would reverse the apparent majority of the first draws.
      prefix <- lr[i, seq_len(a$used)]
      hits <- sum(prefix >= bank$observed[i] - 1e-6, na.rm = TRUE)
      unknown <- 39 - sum(is.finite(prefix))
      p <- if (bank$observed[i] <= 1e-6) c(1, 1) else (1 + hits + c(0, unknown)) / 40
      expect_equal(a$bounds, p)
    }
  }
  expect_equal(sum(bank$decision_draw[!bank$strict]), 333)
  expect_equal(sum(is.na(bank$include[bank$strict])), 13)
  expect_false(anyNA(bank$include[!bank$strict]))
})

test_that("incomplete fits remain in the denominator on the zero SD boundary", {
  # With 79 draws the lower percentile is the second order statistic.
  f <- function(i) if (i <= 2L) NA_real_ else .2
  a <- drm_sd_percentile(0, 79, f)
  expect_equal(a$used, 79L)
  expect_equal(a$failed, 2L)
  expect_true(is.na(a$include))
  b <- drm_sd_percentile(0, 79, function(i) if (i == 1L) NA_real_ else .2)
  expect_false(b$include)
  c <- drm_sd_percentile(0, 79, function(i) if (i <= 2L) 0 else stop("unused"))
  expect_true(c$include)
  expect_equal(c$used, 2L)
})

test_that("type-1 percentile ranks are stable at whole draw counts", {
  check <- function(alpha) {
    drm_sd_percentile(c(1, 2, 39, 40), 40, identity, alpha)$include
  }
  expect_identical(check(.05), c(TRUE, TRUE, TRUE, FALSE))
  expect_identical(check(1 - .95), check(.05))
  expect_identical(check(.05 + 1e-9), c(FALSE, TRUE, TRUE, FALSE))
  expect_identical(check(.05 - 1e-9), c(TRUE, TRUE, TRUE, TRUE))
})

test_that("a plus-one probability at alpha stays a rejection", {
  check <- function(alpha) drm_sd_calibrate(1, 9, function(i) 0, alpha)$include
  expect_false(check(.1))
  expect_false(check(1 - .9))
  expect_true(check(.1 - 1e-9))
})
