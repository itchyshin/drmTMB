# Ordinary package checks replay direct DRModels.jl results without starting Julia.
source(testthat::test_path("fixtures", "w55-sd-parity", "paired.R"), local = TRUE)

test_that("paired LR calibration counts ties and bounds unresolved decisions", {
  expect_equal(sd_tail(1, c(1, 2, 0, 0))$lower, 3 / 5)
  expect_equal(sd_tail(1, rep(0, 19))$lower, 1 / 20)
  expect_false(sd_tail(1, rep(0, 19))$include)
  gap <- sd_tail(1, c(NA_real_, rep(0, 18)))
  expect_equal(c(gap$lower, gap$upper), c(.05, .1))
  expect_true(is.na(gap$include))
  expect_equal(gap$failed, 1L)
  expect_true(sd_tail(1, c(NA_real_, 2, rep(0, 17)))$include)
  expect_false(sd_tail(1, c(NA_real_, rep(0, 38)))$include)
  expect_error(sd_tail(NA_real_, c(1, 2)), "observed")
  expect_error(sd_tail(1, numeric()), "draw")
})

test_that("the SD comparison aligns keys and keeps failures on the original grid", {
  r <- data.frame(target = rep(c(0, .1), each = 2), draw = rep(0:1, 2),
                  loglik = -20, sd = .1, status = "converged",
                  fixed_loglik = c(-21, -20.01, -20, -21), fixed_status = "converged")
  j <- r[4:1, ]
  expect_equal(sd_compare(r, j)$lr, c(2, .02, 0, 2), tolerance = 1e-12)
  expect_error(sd_compare(r, j[-1, ]), "keys")
  expect_error(sd_compare(r, rbind(j, j[1, ])), "keys")
  # A constant shift can leave the LR unchanged while both log likelihoods drift.
  shifted <- transform(j, loglik = loglik + .01, fixed_loglik = fixed_loglik + .01)
  expect_error(sd_compare(r, shifted), "log likelihood")
  expect_error(sd_compare(r, transform(j, sd = .2)), "SD")
  expect_error(sd_compare(r, transform(j, fixed_loglik = -19)), "improved")
  tiny <- transform(j, fixed_loglik = loglik + 1e-10)
  expect_equal(sd_compare(tiny, tiny)$lr, rep(0, 4))
  j$fixed_status[1] <- "failed"
  j$fixed_loglik[1] <- NA_real_
  audit <- sd_compare(r, j)
  expect_identical(audit$status_match, c(TRUE, TRUE, TRUE, FALSE))
  expect_true(is.na(audit$lr[4]))
  expect_error(sd_compare(r, transform(r, loglik = Inf)), "non-finite")
})

test_that("fitted log-SD and exact zero are distinct constraints", {
  dat <- sd_example()
  fit <- sd_fit(dat)
  expect_identical(convergence_status(fit), "converged")
  estimate <- unname(fit$sdpars$mu["(1 | g)"])
  expect_gt(estimate, 0)
  expect_lt(estimate, .1)
  zero <- sd_constrain(fit, dat, 0)
  simple <- drmTMB(bf(y ~ x, sigma ~ x), data = dat, REML = FALSE)
  expect_equal(zero$loglik, as.numeric(logLik(simple)), tolerance = 1e-10)
  expect_equal(zero$par, unname(simple$opt$par), tolerance = 1e-8)
  expect_lt(abs(sd_constrain(fit, dat, estimate)$loglik - as.numeric(logLik(fit))), 5e-8)
  expect_error(sd_constrain(fit, dat, -1), "non-negative")
  expect_error(sd_constrain(fit, dat, Inf), "non-negative")
  expect_error(sd_constrain(simple, dat, .1), "log_sd_mu")
})

test_that("the bridge is checked independently and only supplies a zero constraint", {
  base <- data.frame(target = c(0, .1), draw = 0L, sd = .1, status = "converged",
                     loglik = -20, fixed_loglik = c(-21, -20), fixed_status = "converged")
  bridge <- base
  bridge$fixed_status[2] <- "unavailable"
  bridge$fixed_loglik[2] <- NA_real_
  expect_equal(sd_compare(base, base, bridge)$lr, c(2, 0))
  expect_error(sd_compare(base, base, transform(bridge, loglik = -21)), "bridge")
  expect_error(sd_compare(base, base, transform(bridge, fixed_loglik = -22)), "bridge")
  expect_error(sd_compare(base, base, bridge[2, ]), "keys")
  bridge$status[2] <- "failed"
  expect_true(is.na(sd_compare(base, base, bridge)$lr[2]))
})

test_that("calibration preserves disconnected points and gaps on the tested grid", {
  rows <- data.frame(target = rep(seq(0, .3, .1), each = 20), draw = rep(0:19, 4),
                     lr = c(1, rep(1, 19), 1, rep(0, 19), 1, NA, rep(0, 18),
                            1, rep(2, 19)))
  expect_identical(sd_invert(rows)$include, c(TRUE, FALSE, NA, TRUE))
  expect_error(sd_invert(rows[-2, ]), "draw")
  expect_error(sd_invert(rows[-1, ]), "draw")
})

test_that("a small fitted SD alone cannot justify a zero likelihood ratio", {
  b <- data.frame(target = 0, draw = 1, status = "boundary", sd = 1e-5,
                  loglik = -10, fixed_loglik = -10 - 1e-9, fixed_status = "converged",
                  zero_loglik = -10 - 1e-9, zero_score = -1)
  expect_equal(sd_lr(b), 0)
  expect_true(is.na(sd_lr(transform(b, zero_score = 1))))
  expect_true(is.na(sd_lr(transform(b, zero_loglik = -11))))
  expect_true(is.na(sd_lr(transform(b, zero_loglik = NA_real_))))
  expect_true(is.na(sd_lr(transform(b, sd = .1))))
  bridge <- transform(b, status = "not_converged", wire = "boundary")
  expect_true(is.na(sd_compare(b, b, bridge)$lr))
  expect_error(sd_compare(b, b, transform(bridge, loglik = -11)), "bridge")
})

test_that("invalid boundary evidence and missing statuses leave gaps", {
  b <- data.frame(target = .1, draw = 1, status = "boundary", sd = 1e-5,
                  loglik = -10, fixed_loglik = -11, fixed_status = "converged",
                  zero_loglik = -10, zero_score = -1)
  expect_true(is.na(sd_compare(transform(b, zero_score = 1), b)$lr))
  expect_true(is.na(sd_compare(b, b, transform(b, status = NA_character_))$lr))
  expect_error(sd_compare(b, b, transform(b, sd = -1e-5)), "bridge")
  fixed_failed <- transform(b, fixed_status = "failed", fixed_loglik = NA_real_)
  expect_identical(sd_percentile(sd_compare(b, fixed_failed), .1), c(0, 0))
  failed <- transform(b, status = "failed")
  expect_true(all(is.na(sd_percentile(sd_compare(b, failed), .1))))
})

test_that("native profiles and shared draws replay the direct Julia fit (#2095)", {
  ref <- read.delim(testthat::test_path("fixtures", "w55-sd-parity", "reference.tsv"))
  dat <- sd_example()
  fit <- sd_fit(dat)
  draws <- sd_responses(dat, fit, c(0, .1, .6), 2L)
  expect_equal(nrow(ref), 14L)
  expect_equal(sum(ref$draw == 0), 8L)
  expect_equal(sum(ref$status == "boundary"), 2L)
  expect_equal(unname(draws[draws[, 2] == 0, -(1:2)]),
               matrix(dat$y, nrow = 3L, ncol = nrow(dat), byrow = TRUE))
  native <- lapply(seq_len(nrow(ref)), function(i) {
    target <- ref$target[i]
    draw <- ref$draw[i]
    if (draw > 0) {
      dat$y <- draws[draws[, 1] == target & draws[, 2] == draw, -(1:2)]
    }
    data.frame(target, draw, sd_refit(dat, target))
  })
  paired <- sd_compare(do.call(rbind, native), ref)
  expect_true(all(paired$status_match))
  expect_true(all(is.finite(paired$lr)))
  expect_lt(max(abs(paired$lr - paired$lr_jl)), 2e-6)
  b <- paired$status == "boundary"
  expect_equal(paired$estimate[b], c(0, 0))
  expect_lt(max(abs(paired$zero_score[b] - paired$zero_score_jl[b])), 1e-5)

  obs <- paired[paired$draw == 0, ]
  mle <- which.min(abs(obs$target - obs$sd_jl))
  expect_lt(abs(obs$target[mle] - obs$sd[mle]), 1e-6)
  expect_lt(obs$lr[mle], 1e-7)
  expect_gt(obs$lr[obs$target == 0], obs$lr[obs$target == .1])
  parm <- "sd:mu:(1 | g)"
  expect_warning(ci <- confint(fit, parm = parm, method = "profile"), "boundary")
  expect_true(ci$profile.boundary)
  expect_equal(ci$lower, 0)
  expect_identical(obs$target <= ci$upper, obs$lr_jl <= qchisq(.95, 1))

  expect_warning(wald <- confint(fit, parm = parm, method = "wald"), "boundary")
  expect_identical(wald$conf.status, "wald_at_boundary")
  se <- sd_wald_check(fit)
  expect_lt(abs(se[["refined"]] - obs$log_sd_se[mle]), 1e-6)
  expect_lt(abs(sd_wald_check(fit, .0005)[["refined"]] - se[["refined"]]), 1e-6)
  expected <- obs$sd[mle] * exp(qnorm(c(.025, .975)) * se[["coarse"]])
  expect_equal(c(wald$lower, wald$upper), expected, tolerance = 1e-7)
})

test_that("the reference does not depend on the calling session's random generator", {
  expected <- sd_example()
  withr::local_seed(42, .rng_kind = "L'Ecuyer-CMRG", .rng_normal_kind = "Box-Muller")
  kind <- RNGkind()
  expect_identical(sd_example(), expected)
  expect_identical(RNGkind(), kind)
})
