# One column per null SD. A failed fit stays in the planned denominator.
sd_sets <- function(grid = c(0, .1, .3, .55, .7), lr = c(0, 5, 4, 5, 1),
                    null = matrix(0, 39, 5), boot = seq(.01, .39, .01),
                    estimate = .2, se = .3, level = .95) {
  drmTMB:::drm_group_sd_intervals(grid, lr, null, boot, estimate, se, level)
}

test_that("a tied tail, a failed refit and a rejected gap give different sets", {
  null <- matrix(0, 39, 5)
  null[1, 2] <- 5                       # 2/40 = .05: reject at equality
  null[1:2, 3] <- c(4, NA)             # .05 or .075
  null[1:2, 5] <- c(1, 1 + 1e-10)     # both count
  out <- sd_sets(null = null)
  expect_equal(out$points$tail, c(39, 1, 1, 0, 2))
  expect_equal(out$points$failed, c(0, 0, 1, 0, 0))
  expect_equal(out$points$p_min, c(1, .05, .05, .025, .075))
  expect_equal(out$points$p_max, c(1, .05, .075, .025, .075))
  expect_identical(out$points$calibrated, c(TRUE, FALSE, NA, FALSE, TRUE))
  expect_identical(out$points$profile, c(TRUE, FALSE, FALSE, FALSE, TRUE))
  expect_equal(out$sets$calibrated$definite$lower, c(0, .7))
  expect_equal(out$sets$calibrated$possible$upper, c(0, .3, .7))
  expect_true(out$sets$calibrated$right_edge)
  expect_equal(out$sets$calibrated$span, c(definite = 0, possible = 0))
})

test_that("an unresolved point can join runs only in the possible set", {
  null <- matrix(1, 39, 5)
  null[1:2, 3] <- NA
  out <- sd_sets(lr = c(1, 1, 2, 1, 8), null = null)
  expect_identical(out$points$calibrated, c(TRUE, TRUE, NA, TRUE, FALSE))
  expect_equal(out$sets$calibrated$definite$upper, c(.1, .55))
  expect_equal(out$sets$calibrated$possible$upper, .55)
  expect_equal(out$sets$calibrated$span, c(definite = .1, possible = .55))
  expect_false(out$sets$calibrated$right_edge)
  expect_equal(out$sets$profile$span, c(definite = .55, possible = .55))
})

test_that("a better constrained fit is diagnosed, never counted as a tie", {
  null <- matrix(0, 39, 5)
  null[1:3, 1] <- c(-1e-11, -1e-3, Inf)
  out <- sd_sets(lr = c(-1e-11, -1e-3, NA, Inf, 10), null = null)
  expect_equal(out$points$lr, c(0, NA, NA, NA, 10))
  expect_identical(out$points$improved, c(FALSE, TRUE, FALSE, FALSE, FALSE))
  expect_equal(out$points$draw_improved, c(1, 0, 0, 0, 0))
  expect_equal(out$points$failed[1], 2)
  expect_equal(out$points$tail[1], 37)
  expect_true(all(is.na(out$points$p_min[2:4])))
  expect_identical(out$points$profile, c(TRUE, NA, NA, NA, FALSE))
  expect_identical(out$points$calibrated, c(TRUE, NA, NA, NA, FALSE))
})

test_that("percentile endpoints bracket every completion of failed draws", {
  # At 80%, type 1 uses the first and ninth order statistics of ten draws.
  out <- sd_sets(boot = c(NA, 1:9 / 10), level = .8)
  expect_equal(out$endpoints$percentile, c(lower_min = 0, lower_max = .1,
                                           upper_min = .8, upper_max = .9))
  expect_identical(out$points$percentile, c(NA, TRUE, TRUE, TRUE, TRUE))
  for (value in c(0, .01, .23, .75, 1, 200)) {
    complete <- sd_sets(boot = c(value, 1:9 / 10), level = .8)
    q <- quantile(c(value, 1:9 / 10), c(.1, .9), type = 1, names = FALSE)
    expect_equal(unname(complete$endpoints$percentile), rep(q, each = 2))
    known <- !is.na(out$points$percentile)
    expect_identical(complete$points$percentile[known], out$points$percentile[known])
  }
  none <- sd_sets(boot = rep(NA_real_, 39), estimate = 0, se = NA_real_)
  expect_true(all(is.na(none$points$wald)))
  expect_true(all(is.na(none$points$percentile)))
  expect_equal(nrow(none$sets$wald$definite), 0)
  expect_equal(none$sets$wald$possible$upper, .7)
  expect_equal(none$bootstrap_failed, 39)
  expect_true(all(is.na(sd_sets(se = 1e6)$points$wald)))
})

test_that("changing response units preserves every decision and scales spans", {
  a <- sd_sets()
  expect_equal(unname(a$endpoints$wald), .2 * exp(qnorm(c(.025, .975)) * .3))
  expect_equal(unname(a$endpoints$percentile), c(.01, .01, .39, .39))
  for (s in c(2^-35, 2^30)) {
    b <- sd_sets(grid = a$points$sd * s, boot = seq(.01, .39, .01) * s,
                 estimate = .2 * s)
    expect_identical(a$points[-1], b$points[-1])
    expect_equal(b$endpoints$wald / s, a$endpoints$wald)
    expect_equal(b$endpoints$percentile / s, a$endpoints$percentile)
    for (m in names(a$sets)) expect_equal(b$sets[[m]]$span / s, a$sets[[m]]$span)
  }
})

test_that("malformed calibration inputs cannot silently recycle", {
  expect_error(sd_sets(grid = c(.01, .1, .3, .55, .7)), "grid")
  expect_error(sd_sets(grid = c(0, .1, .1, .55, .7)), "grid")
  expect_error(sd_sets(grid = c(0, .1, .3, .55, Inf)), "grid")
  expect_error(sd_sets(null = matrix(1, 39, 4)), "column")
  expect_error(sd_sets(null = matrix(1, 0, 5)), "column")
  expect_error(sd_sets(lr = 0), "grid")
  expect_error(sd_sets(level = 1), "level")
  expect_error(sd_sets(boot = numeric()), "bootstrap")
  expect_error(sd_sets(boot = c(.1, -.01)), "bootstrap")
  expect_error(sd_sets(estimate = -1), "estimate")
  expect_error(sd_sets(se = c(1, 2)), "standard error")
})

sd_tools <- function() {
  dir <- test_path("..", "..", "tools", "drmjl-parity", "sd-intervals")
  skip_if_not(dir.exists(dir), "Parity runners are source-tree tools")
  env <- new.env(parent = environment())
  sys.source(file.path(dir, "refit.R"), envir = env)
  env
}

test_that("failed refits preserve row identity and valid parts of a pair", {
  env <- sd_tools()
  row <- data.frame(id = 123L, groups = 10L, sd = .1, as.list(setNames(
    numeric(100), paste0("y", 1:100))))
  env$sd_free <- function(...) stop("missing free fit")
  for (engine in c("tmb", "julia")) {
    expect_warning(fail <- env$sd_refit(row, engine), "123.*missing free fit")
    expect_identical(fail$id, 123L)
    expect_false(fail$converged)
    expect_true(is.na(fail$loglik))
  }
  env$sd_free <- function(...) list(loglik = 4, estimate = .2, unit = 1, converged = TRUE)
  env$sd_fixed <- function(...) stop("missing constraint")
  expect_warning(part <- env$sd_refit(row, "tmb"), "123.*missing constraint")
  expect_equal(part$loglik, 4)
  expect_true(part$converged)
  expect_false(part$accepted)
  expect_true(is.na(part$se_log))
  expect_true(is.na(part$constrained))
})

test_that("empirical percentiles keep integer ranks and an optimum cannot be rejected", {
  a <- sd_sets(boot = 1:40, null = matrix(NA_real_, 39, 5))
  expect_equal(unname(a$endpoints$percentile), c(1, 1, 39, 39))
  expect_equal(a$points$p_min[1], 1)
  expect_equal(a$points$p_max[1], 1)
  expect_true(a$points$calibrated[1])
  expect_equal(a$points$failed[1], 39)
  expect_equal(a$points$tail[1], 0)
  expect_true(is.na(a$points$calibrated[2]))
})

test_that("row alignment catches duplicated, missing and misassigned refits", {
  env <- sd_tools()
  sys.source(test_path("..", "..", "tools", "drmjl-parity", "sd-intervals", "compare.R"),
             envir = env)
  ids <- data.frame(id = 1:3)
  expect_equal(env$sd_align(ids, ids[3:1, , drop = FALSE])$id, 1:3)
  expect_error(env$sd_align(ids, data.frame(id = c(1, 1, 3))), "ID")
  expect_error(env$sd_align(ids, data.frame(id = c(1, 2, 4))), "ID")
  grid <- c(0, .1, .3)
  full <- data.frame(sd = c(rep(grid, each = 40), rep(-1, 39)),
                     draw = c(rep(0:39, 3), 1:39), agreed = TRUE,
                     lr = 0, estimate = .1, se_log = .2)
  full$lr[1] <- 5
  full$lr[2] <- 6
  full$agreed[3] <- FALSE
  full$agreed[nrow(full)] <- FALSE
  a <- env$sd_comparison(full)
  expect_identical(a, env$sd_comparison(full[nrow(full):1, ]))
  expect_false(a$points$calibrated[1])
  expect_true(is.na(a$points$strict_calibrated[1]))
  expect_equal(a$stats$extra_unresolved[a$stats$method == "calibrated"], 1)
  expect_error(env$sd_comparison(full[-3, ]), "Incomplete")
  full$draw[2] <- 2L
  expect_error(env$sd_comparison(full), "duplicated")
})

sd_reference <- function() {
  ref <- read.csv(test_path("fixtures", "w65-sd-intervals", "reference.csv"),
                  colClasses = c(withheld = "character"))
  split(ref, ref$seed)
}

test_that("the six Julia examples replay without dropping disputed refits", {
  cases <- sd_reference()
  expect_length(cases, 6L)
  cells <- vapply(cases, function(d) paste(d$groups[1], d$truth[1]), "")
  expect_setequal(cells, as.vector(outer(c(10, 30), c(0, .1, .5), paste)))
  tails <- list(c(39, 20, 8, 5, 2, 0, 0), c(39, 11, 4, 0, 0, 0, 0),
                c(39, 31, 16, 1, 1, 0, 0), c(39, 3, 1, 0, 0, 0, 0),
                c(0, 0, 0, 17, 39, 26, 2, 0), c(0, 0, 0, 5, 39, 34, 0, 0))
  for (case in seq_along(cases)) {
    d <- cases[[case]]
    stats <- as.matrix(d[paste0("b", 1:39)])
    held <- strsplit(d$withheld, " ", fixed = TRUE)
    strict <- stats
    for (i in seq_along(held)) strict[i, as.integer(held[[i]])] <- NA_real_
    pct <- which(d$sd == -1)
    expect_length(pct, 1L)
    grid <- d$sd[-pct]
    lr <- 2 * (d$loglik - d$constrained)[-pct]
    expect_true(all(c(0, .1, .5) %in% grid))
    expect_lt(abs(lr[which.min(abs(grid - d$estimate[1]))]), 1e-6)
    expect_true(all(lr >= -1e-6))
    replay <- function(x) drmTMB:::drm_group_sd_intervals(
      grid, lr, t(x[-pct, ]), x[pct, ], d$estimate[1], d$se_log[1], tol = 1e-6)
    full <- replay(stats)
    uncertain <- replay(strict)
    expect_equal(full$points$tail, tails[[case]])
    expect_identical(full$points$calibrated, tails[[case]] >= 2)
    expect_equal(sum(is.na(uncertain$points$calibrated)), c(3, 0, 0, 2, 3, 3)[case])
    expect_equal(sum(is.na(uncertain$points$percentile)), c(5, 5, 5, 5, 4, 0)[case])
    expect_equal(full$points$failed, unname(rowSums(!is.finite(stats[-pct, ]))))
    expect_equal(full$bootstrap_failed, sum(!is.finite(stats[pct, ])))
    expect_equal(uncertain$bootstrap_failed, sum(!is.finite(strict[pct, ])))
    expect_identical(full$points$profile, lr <= qchisq(.95, df = 1))
    expect_identical(all(is.na(full$points$wald)), d$estimate[1] == 0)
    for (m in c("calibrated", "percentile")) {
      certain <- !is.na(uncertain$points[[m]])
      expect_identical(uncertain$points[[m]][certain], full$points[[m]][certain])
      expect_lte(uncertain$sets[[m]]$span[1], full$sets[[m]]$span[1])
      expect_gte(uncertain$sets[[m]]$span[2], full$sets[[m]]$span[2])
    }
    # Conditional on a valid observed LR, a nonnegative null draw always
    # counts at the optimum, even if the optimizer flags it as singular.
    expect_true(uncertain$points$calibrated[which.min(lr)])
  }
})

test_that("large-group nuisance fits pass the score check at the two difficult draws", {
  env <- sd_tools()
  # Both BFGS retries stopped on relative objective change before the gradient
  # criterion. Regenerate the actual draws from their constrained fits.
  cases <- sd_reference()
  for (i in c(2, 6)) {
    ref <- cases[[i]]
    candidate <- if (i == 2) 1.1 else .2
    draw <- if (i == 2) 10L else 20L
    block <- env$sd_cases(30L, ref$truth[1], ref$seed[1], 39L)
    row <- block[block$sd == candidate & block$draw == draw, ]
    expect_equal(nrow(row), 1L)
    row$id <- draw
    fit <- env$sd_refit(row, "tmb")
    expect_true(fit$accepted)
    target <- ref[[paste0("b", draw)]][ref$sd == candidate]
    expect_lt(abs(2 * (fit$loglik - fit$constrained) - target), 1e-6)
  }
})

test_that("native ML matches direct Julia on all observed SD constraints and unit changes", {
  env <- sd_tools()
  for (ref in sd_reference()) {
    grid <- ref[ref$sd >= 0, ]
    d <- env$sd_data(grid$groups[1], grid$truth[1], grid$seed[1])
    for (s in c(1, 2^-20)) {
      scaled <- transform(d, y = y * s)
      m <- env$sd_free(scaled)
      adjustment <- nrow(d) * log(s)
      expect_lt(abs(m$loglik + adjustment - grid$loglik[1]), 1e-6)
      null <- env$sd_fixed(m, 0)
      expect_identical(env$sd_at_zero(m, null), grid$estimate[1] == 0)
      if (grid$estimate[1] > 0) {
        expect_true(m$converged)
        expect_lt(abs(m$estimate / s - grid$estimate[1]), 1e-5)
        se <- sqrt(m$fit$sdr$cov.fixed["log_sd_mu", "log_sd_mu"])
        expect_lt(abs(se - grid$se_log[1]), 1e-4)
      }
      fixed <- vapply(grid$sd, function(target) {
        reduced <- if (target == 0) null else env$sd_fixed(m, target * s)
        expect_true(reduced$accepted)
        reduced$loglik
      }, numeric(1))
      expect_lt(max(abs(fixed + adjustment - grid$constrained)), 1e-6)
      expect_lt(max(abs(2 * (m$loglik - fixed) -
                          2 * (grid$loglik - grid$constrained))), 1e-6)
    }
  }
})
