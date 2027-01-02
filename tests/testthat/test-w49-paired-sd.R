# #2095. The live three-way check is tools/drmjl-parity/paired-sd.R.
# Keep the fixed Julia comparison runnable without a Julia installation.
paired_path <- testthat::test_path("fixtures", "drmjl-parity", "paired-sd")
source(file.path(paired_path, "refits.R"), local = TRUE)

test_that("SD profiles compare signed likelihoods and retain unresolved draws", {
  expect_equal(sd_lr(-10, -10 + 1e-10), 0)
  expect_equal(sd_lr(-10, -11), 2)
  expect_error(sd_lr(-10, -9.99), "improves")
  expect_error(sd_lr(-10, -Inf), "finite")
  expect_equal(sd_tail(1, c(0, 1, 2))$lower, .75)
  split <- sd_tail(1, c(rep(0, 18), NA_real_))
  expect_equal(c(split$lower, split$upper), c(.05, .10))
  expect_true(is.na(split$keep))
  expect_identical(split$failed, 1L)
  expect_true(sd_tail(0, rep(0, 19))$keep)
  expect_false(sd_tail(1, rep(0, 19))$keep)
  expect_error(sd_tail(1, numeric()), "draw")
  expect_equal(sd_runs(c(TRUE, TRUE, FALSE, TRUE, NA, TRUE)),
               c(1L, 1L, NA, 2L, NA, 3L))
})

test_that("R and direct Julia refit the same ten-group responses, including zero", {
  ref <- read.csv(file.path(paired_path, "julia.csv"))
  d <- sd_fixture()
  free <- sd_tmb(d)
  expect_identical(free$status, "converged")
  expect_gt(free$sd, 0)
  expect_lt(free$sd, .1)
  expect_equal(nrow(d), 100L)
  expect_equal(as.integer(table(d$g)), rep(10L, 10))
  observed <- ref[ref$draw == 0, ]
  expect_true(all(c(0, .1) %in% observed$target))
  expect_true(any(abs(observed$target - free$sd) < 1e-6))
  # Recreate the first matched draw under each constrained ML fit.
  for (i in seq_len(nrow(observed))) {
    row <- observed[i, ]
    fixed <- sd_constrain(d, free, row$target)
    expect_lt(abs(free$ll - row$ll), 1e-6)
    expect_lt(abs(fixed$ll - row$fixed), 1e-6)
    expect_lt(abs(free$sd - row$sd), 1e-6)
    expect_identical(free$status, row$status)
    expect_lt(max(abs(fixed$beta - unlist(row[c("mu0", "mu1", "sigma0", "sigma1")]))), 1e-6)
    if (abs(row$target - free$sd) < 1e-6) {
      expect_equal(sd_lr(free$ll, fixed$ll), 0)
      expect_equal(sd_lr(row$ll, row$fixed), 0)
    }
    if (row$target == 0) {
      expect_equal(fixed$sd, 0)
      expect_equal(fixed$ll, as.numeric(logLik(drmTMB(bf(y ~ x, sigma ~ x), data = d))),
                   tolerance = 1e-10)
    }
    boot <- ref[ref$draw == 1 & ref$target == row$target, ]
    expect_equal(nrow(boot), 1L)
    nd <- d
    fixed$beta <- unname(unlist(row[c("mu0", "mu1", "sigma0", "sigma1")]))
    nd$y <- sd_responses(d, fixed, 1L)[, 1L]
    b <- sd_tmb(nd)
    b0 <- sd_constrain(nd, b, row$target)
    expect_identical(b$status, boot$status)
    expect_lt(abs(b$ll - boot$ll), 1e-6)
    expect_lt(abs(b0$ll - boot$fixed), 1e-6)
    expect_lt(abs(sd_lr(b$ll, b0$ll) - sd_lr(boot$ll, boot$fixed)), 1e-6)
  }
  expect_error(sd_constrain(d, free, -.01), "nonnegative")
})

test_that("refits pair by SD and draw, with distinct public and transported statuses", {
  x <- expand.grid(draw = 0:2, target = c(0, .1), engine = c("TMB", "Julia", "bridge"),
                   stringsAsFactors = FALSE)
  x$ll <- -10
  x$fixed <- -11
  x$lr <- 2
  x$mu0 <- x$mu1 <- x$sigma0 <- x$sigma1 <- 0
  x$sd <- .12
  x$score <- -1
  x$zero_ll <- x$ll
  x$status <- x$transport <- "converged"
  x$status[x$draw == 2] <- x$transport[x$draw == 2] <- "boundary"
  x$status[x$draw == 2 & x$engine == "bridge"] <- "not_converged"
  paired <- sd_compare(x[nrow(x):1, ], c(0, .1), 2L)
  expect_true(all(paired$usable & paired$bridge_match))
  expect_identical(which(!paired$status_match), c(3L, 6L))
  expect_identical(paired$transport, paired$julia)
  expect_error(sd_compare(x[-1, ], c(0, .1), 2L), "key")
  expect_error(sd_compare(rbind(x, x[1, ]), c(0, .1), 2L), "key")

  damaged <- x
  damaged$sigma1[1] <- 1
  expect_false(sd_compare(damaged, c(0, .1), 2L)$usable[1])
  x$ll[2] <- -9
  x$status[6] <- "failed"
  pairs <- sd_compare(x, c(0, .1), 2L)
  expect_identical(which(!pairs$usable), c(2L, 6L))
  expect_equal(sd_calibrate(pairs, "r_lr")$failed, c(1L, 1L))
  expect_equal(sd_calibrate(pairs, "j_lr")$lower, c(2/3, 2/3))
  expect_equal(sd_calibrate(pairs, "j_lr")$upper, c(1, 1))
  x$ll[1] <- -8
  expect_error(sd_calibrate(sd_compare(x, c(0, .1), 2L), "r_lr"), "observed")
})

test_that("only verified boundary optima enter the SD distribution as zero", {
  d <- sd_fixture()
  zero <- sd_constrain(d, NULL, 0)
  Y <- sd_responses(d, zero, 1L)
  d$y <- Y[, 1L]
  z <- sd_constrain(d, NULL, 0)
  # Independent dense log likelihood on the right of the zero variance.
  X <- cbind(1, d$x)
  residual <- matrix(d$y - drop(X %*% z$beta[1:2]), ncol = 10L)
  variance <- exp(2 * drop(X[1:10, ] %*% z$beta[3:4]))
  ll <- function(v) {
    L <- chol(diag(variance) + v)
    -10 * sum(log(diag(L))) - sum(forwardsolve(t(L), residual)^2) / 2
  }
  expect_equal(sd_zero_score(d, z$beta), (ll(1e-7) - ll(0)) / 1e-7, tolerance = 1e-5)
  expect_lt(sd_zero_score(d, z$beta), 0)
  expect_gt(sd_zero_score(sd_fixture(), zero$beta), 0)
  x <- data.frame(engine = c("TMB", "Julia", "bridge"), target = 0, draw = 0L,
                  status = "boundary", transport = "boundary", sd = c(1e-5, 1e-9, 1e-9),
                  ll = z$ll, fixed = z$ll, lr = 0, zero_ll = z$ll,
                  mu0 = 0, mu1 = 0, sigma0 = 0, sigma1 = 0,
                  score = sd_zero_score(d, z$beta))
  p <- sd_compare(x, 0, 0L)
  expect_equal(c(p$tmb_sd, p$julia_sd), c(0, 0))
  expect_false(sd_compare(transform(x, score = 1), 0, 0L)$usable)
  expect_false(sd_compare(transform(x, zero_ll = ll - .001), 0, 0L)$usable)
  x$sd[1] <- NA_real_
  expect_false(sd_compare(x, 0, 0L)$usable)
  expect_equal(sd_percentile(c(rep(0, 25), 1:14))[1], 0)
  # For B=39 the upper type 8 position is 38 + 41/60.
  expect_equal(sd_percentile(1:39), c(1 + 19/60, 38 + 41/60))
  expect_error(sd_percentile(c(0, NA_real_, .1)), "every planned")
})
