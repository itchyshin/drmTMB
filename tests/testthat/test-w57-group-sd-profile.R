source(test_path("fixtures", "w57-group-sd", "cases.R"), local = TRUE)

test_that("fixed group SD refits match a reduced model and the unrestricted fit", {
  withr::local_preserve_seed()
  d <- subset(group_sd_cases(), case == "g10s5")
  f <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
  reduced <- drmTMB(bf(y ~ x, sigma ~ x), data = d)
  target <- c(0, .1, unname(f$sdpars$mu), .5)
  p <- drm_group_sd_profile(f, target)
  expect_equal(p$profile$sd, target)
  expect_equal(p$profile$logLik[1], as.numeric(logLik(reduced)), tolerance = 1e-8)
  expect_equal(p$profile$lr[3], 0, tolerance = 1e-7)
  expect_equal(p$mu[1, ], coef(reduced, "mu"), tolerance = 1e-5)
  expect_equal(p$sigma[1, ], coef(reduced, "sigma"), tolerance = 1e-5)
  expect_gt(abs(p$sigma[1, 2] - p$sigma[4, 2]), 1e-4)
})

test_that("the marginal objective and its scores agree with dense Gaussian algebra", {
  set.seed(17591)
  g <- sample(rep(seq_len(5), c(3, 6, 7, 1, 4)))
  x <- rnorm(length(g))
  d <- list(y = rnorm(length(g)), X = cbind(1, x), Z = cbind(1, x^2),
            group = match(g, unique(g)))
  dense <- function(theta) {
    V <- diag(exp(2 * drop(d$Z %*% theta[1:2]))) + theta[3] * outer(g, g, "==")
    R <- chol(V)
    whiten <- function(x) forwardsolve(t(R), x)
    m <- lm.fit(whiten(d$X), drop(whiten(d$y)))
    sum(log(diag(R))) + (sum(m$residuals^2) + length(g) * log(2 * pi)) / 2
  }
  for (v in c(0, 1e-15, .2, 4)) {
    theta <- c(-.5, .12, v)
    got <- drm_group_sd_eval(d, theta[1:2], v)
    expect_equal(got$nll, dense(theta), tolerance = 1e-12)
    delta <- diag(1e-6, 3)
    grad <- apply(delta, 2, function(h) (dense(theta + h) - dense(theta - h)) / 2e-6)
    expect_equal(unname(got$gradient), grad, tolerance = 1e-6)
  }
})

test_that("failed refits widen the plus-one tail bounds and ties count", {
  p <- drm_group_sd_tail(1, c(.2, 1, 1.2, NA_real_, .9), level = .5)
  expect_equal(p$lower, 3 / 6)
  expect_equal(p$upper, 4 / 6)
  expect_equal(p$unresolved, 1L)
  expect_identical(p$decision, "unresolved")
  expect_identical(drm_group_sd_tail(0, c(0, .1), .95)$decision, "include")
  expect_identical(drm_group_sd_tail(1, rep(0, 19), .95)$decision, "exclude")
})

test_that("inversion respects exact cutoffs, missing draws and the nonnegative LR", {
  expect_identical(drm_group_sd_tail(1, rep(0, 9), .9)$decision, "exclude")
  expect_identical(drm_group_sd_tail(1, c(rep(0, 18), NA), .9)$decision, "exclude")
  p <- drm_group_sd_tail(0, rep(NA_real_, 19), .95)
  expect_equal(p$lower, 1)
  expect_equal(p$upper, 1)
  expect_equal(p$unresolved, 19L)
  expect_error(drm_group_sd_lr(list(nll = 1), list(nll = .99)), "improved")
})

test_that("a local zero-variance minimum does not conceal a better interior fit", {
  # Most observations are in two groups with identical means. Two much
  # smaller groups have very different means, yielding a second minimum.
  group <- rep(1:4, c(100, 100, 2, 2))
  X <- matrix(1, length(group), 1L)
  d <- list(y = c(0, 0, 3, -3)[group] + c(-1, 1), group = group, X = X, Z = X)
  zero <- drm_group_sd_refit(d, 0, 0)
  expect_gt(zero$gradient[2], 0)
  free <- drm_group_sd_refit(d, zero$gamma, 0, free = TRUE)
  expect_gt(free$sd, 1)
  expect_lt(free$nll, drm_group_sd_eval(d, 0, 4)$nll)
  expect_gt(drm_group_sd_lr(free, zero), 12)
})

test_that("TMB and Julia bridge profiles reproduce direct DRModels refits", {
  withr::local_preserve_seed()
  dat <- group_sd_cases()
  reference <- read.delim(test_path("fixtures", "w57-group-sd", "reference.tsv"))
  expect_identical(unique(reference$case), unique(dat$case))
  for (key in unique(dat$case)) {
    d <- dat[dat$case == key, ]
    ref <- reference[reference$case == key, ]
    expect_equal(ref$target, c(0, .1, .5, ref$sd[1]))
    expect_identical(ref$fixed_status, c("converged", rep("accepted", 3)))
    native <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
    bridge <- replay_group_sd_bridge(ref[1, ], native)
    original <- list(native, bridge)
    for (fit in original) {
      result <- drm_group_sd_profile(fit, ref$target)
      expect_identical(result$source_status, convergence_status(fit))
      expect_lt(abs(result$logLik - ref$free_ll[1]), 1e-6)
      expect_lt(max(abs(result$profile$logLik - ref$fixed_ll)), 1e-6)
      expect_lt(max(abs(result$profile$lr - 2 * (ref$free_ll - ref$fixed_ll))), 1e-6)
      expect_identical(result$profile$lr[4], 0)
      expect_lt(abs(result$estimate - ref$sd[1]), 1e-5)
      expect_identical(result$estimate == 0, ref$status[1] == "boundary")
      if (result$estimate == 0) expect_identical(result$profile$lr[1], 0)
    }
    expect_identical(drm_group_sd_profile(bridge, .1)$engine_status, ref$status[1])
    expect_identical(bridge$bridge$converged, ref$status[1] == "converged")
  }
})

test_that("calibration refits both models for each paired response", {
  withr::local_preserve_seed()
  d <- subset(group_sd_cases(), case == "g10s5")
  d$g <- factor(d$g, levels = c("unused", rev(unique(d$g))))
  f <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
  set.seed(5800)
  z <- matrix(rnorm(110 * 19), 110, 19)
  seed <- .Random.seed
  original <- f$opt$par
  p <- drm_group_sd_profile(f, c(.5, 0, .1), z)
  expect_identical(.Random.seed, seed)
  expect_identical(f$opt$par, original)
  expect_equal(p$profile$sd, c(.5, 0, .1))
  expect_equal(p$profile$lower, c(.35, .05, .05))
  expect_equal(p$profile$upper, p$profile$lower)
  expect_identical(p$profile$decision, c("include", "exclude", "exclude"))
  expect_true(all(p$profile$unresolved == 0))
  for (j in 1:3) {
    draw <- p$draws[[j]]
    expect_identical(draw$draw, 1:19)
    expect_true(all(is.na(draw$error)))
    expect_true(all(is.finite(draw$lr) & draw$lr >= 0))
    # Refit a draw through TMB itself. Random effects are integrated by
    # the TMB objective while the four regression coefficients are free.
    X <- cbind(1, d$x)
    g <- match(d$g, unique(d$g))
    target <- p$profile$sd[j]
    dd <- d
    dd$y <- drop(X %*% p$mu[j, ]) + exp(drop(X %*% p$sigma[j, ])) * z[1:100, 1] +
      target * z[100 + g, 1]
    mixed <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = dd)
    if (target == 0) {
      reduced <- drmTMB(bf(y ~ x, sigma ~ x), data = dd)
      nll <- -reduced$logLik
    } else {
      par <- mixed$opt$par
      fixed <- names(par) == "log_sd_mu"
      expect_equal(sum(fixed), 1L)
      par[fixed] <- log(target)
      objective <- function(theta) {
        par[!fixed] <- theta
        mixed$obj$fn(par)
      }
      opt <- nlminb(par[!fixed], objective, control = list(rel.tol = 1e-11))
      expect_equal(opt$convergence, 0L)
      nll <- opt$objective
    }
    expect_lt(abs(draw$lr[1] - 2 * (mixed$logLik + nll)), 1e-6)
  }
})

test_that("unsupported fits, broken inputs and failed draws are never silently reused", {
  withr::local_preserve_seed()
  d <- subset(group_sd_cases(), case == "g10s5")
  f <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
  for (s in list(NA_real_, -.01, Inf, 1e200, c(.1, .1), matrix(.1), numeric())) {
    expect_error(drm_group_sd_profile(f, s), "nonnegative")
  }
  for (level in list(0, 1, c(.9, .95), NA_real_)) {
    expect_error(drm_group_sd_profile(f, .1, level = level), "confidence level")
  }
  for (z in list(matrix(0, 109, 2), matrix(NA_real_, 110, 2), matrix(0, 110, 0))) {
    expect_error(drm_group_sd_profile(f, .1, z), "innovations")
  }
  fixed <- drmTMB(bf(y ~ x, sigma ~ x), data = d)
  expect_error(drm_group_sd_profile(fixed, .1), "random intercept")
  reml <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d, REML = TRUE)
  expect_error(drm_group_sd_profile(reml, .1), "Gaussian ML")
  damaged <- f
  damaged$model$weights[1] <- 2
  expect_error(drm_group_sd_profile(damaged, .1), "unweighted")
  damaged <- f
  damaged$logLik <- f$logLik + .01
  expect_error(drm_group_sd_profile(damaged, .1), "reproduce")
  damaged <- f
  damaged$coefficients$mu[2] <- f$coefficients$mu[2] + .1
  expect_error(drm_group_sd_profile(damaged, .1), "reproduce")
  damaged <- f
  damaged$data <- NULL
  expect_error(drm_group_sd_profile(damaged, .1), "training rows")
  damaged <- f
  damaged$control$logsigma_clamp <- c(-.01, .01)
  expect_error(drm_group_sd_profile(damaged, .1), "clamp")
  # A response exactly on its mean has no finite residual-scale MLE.
  set.seed(5701)
  z <- cbind(rnorm(110), 0, rnorm(110))
  p <- drm_group_sd_profile(f, .1, z)
  expect_identical(which(is.na(p$draws[[1]]$lr)), 2L)
  expect_true(nzchar(p$draws[[1]]$error[2]))
  expect_equal(p$profile$unresolved, 1L)
  expect_equal(p$profile$upper - p$profile$lower, 1 / 4)
})

test_that("a verified variance boundary preserves the incoming Julia status", {
  withr::local_preserve_seed()
  d <- subset(group_sd_cases(), case == "g10s0")
  native <- drmTMB(bf(y ~ x + (1 | g), sigma ~ x), data = d)
  ref <- read.delim(test_path("fixtures", "w57-group-sd", "reference.tsv"))
  bridge <- replay_group_sd_bridge(ref[1, ], native)
  p <- drm_group_sd_profile(bridge, 0)
  expect_identical(p$engine_status, "boundary")
  expect_identical(p$source_status, convergence_status(bridge))
  expect_identical(p$estimate, 0)
  expect_false(is_converged(bridge))
  bridge$bridge$convergence_status <- "not_converged"
  expect_error(drm_group_sd_profile(bridge, 0), "did not converge")
  bridge$fit_failed <- TRUE
  expect_error(drm_group_sd_profile(bridge, 0), "Gaussian ML")
  expect_error(drm_group_sd_eval(list(), 0, -1), "Invalid group variance")
})

test_that("irregular group sizes and row order leave the same marginal profile", {
  withr::local_preserve_seed()
  d <- subset(group_sd_cases(), case == "g30s5")
  d <- d[-c(1:9, 100:103, 289), ]
  d$g <- factor(d$g)
  swapped <- d[rev(seq_len(nrow(d))), ]
  swapped$g <- factor(swapped$g, levels = rev(levels(d$g)))
  base <- drmTMB(bf(y ~ x + (1 | g)), data = d)
  other <- drmTMB(bf(y ~ x + (1 | g)), data = swapped)
  a <- drm_group_sd_profile(base, c(0, .1, .5))
  b <- drm_group_sd_profile(other, c(0, .1, .5))
  expect_lt(max(abs(a$profile$logLik - b$profile$logLik)), 1e-6)
  expect_lt(max(abs(a$profile$lr - b$profile$lr)), 1e-6)
  expect_lt(abs(a$estimate - b$estimate), 1e-6)
})
