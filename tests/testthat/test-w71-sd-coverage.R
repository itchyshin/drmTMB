# The first and last two accepted points are separate components.
w71_grid <- c(0, .1, .25, .4, .7, 1)
w71_attempts <- data.frame(groups = 10L, truth = .1, replicate = 1:3, elapsed = c(1, 2, 6))
w71_points <- function() {
  one <- data.frame(
    groups = 10L, truth = .1, replicate = 1L, sd = w71_grid,
    calibrated = c(TRUE, TRUE, FALSE, FALSE, TRUE, TRUE),
    profile = c(FALSE, FALSE, TRUE, TRUE, TRUE, FALSE),
    percentile = FALSE, wald = NA
  )
  two <- transform(one, replicate = 2L, calibrated = !calibrated,
                   profile = !profile, wald = sd == 0)
  three <- transform(one, replicate = 3L, calibrated = c(FALSE, NA, TRUE, NA, TRUE, FALSE))
  rbind(one, two, three)
}

test_that("SD length sums connected runs and distinguishes empty from unavailable", {
  out <- sd_coverage_summary(w71_attempts, w71_points(), w71_grid)
  a <- subset(out$by_attempt, replicate == 1)
  z <- subset(a, method == "calibrated")
  expect_equal(z$components, 2)
  expect_true(z$right_edge)
  expect_equal(z$length, .4)
  expect_true(z$coverage)
  expect_true(z$zero)
  expect_equal(subset(a, method == "profile")$length, .45)
  expect_equal(subset(a, method == "percentile")$length, 0)
  expect_equal(subset(a, method == "percentile")$components, 0)
  expect_true(is.na(subset(a, method == "wald")$length))
  singleton <- subset(out$by_attempt, replicate == 2 & method == "wald")
  expect_equal(singleton$length, 0)
  expect_true(singleton$zero)
  expect_false(singleton$coverage)
  expect_equal(singleton$components, 1)
})

test_that("unresolved decisions retain the attempted denominator for each metric", {
  out <- sd_coverage_summary(w71_attempts, w71_points(), w71_grid)
  z <- subset(out$by_attempt, replicate == 3 & method == "calibrated")
  expect_equal(z$unresolved, 2)
  expect_true(is.na(z$coverage))
  expect_false(z$zero)
  expect_true(is.na(z$length))
  expect_equal(z$length_min, 0)
  expect_equal(z$length_max, .6)
  a <- subset(out$methods, method == "calibrated")
  cov <- subset(a, metric == "coverage")
  expect_equal(cov$attempted, 3)
  expect_equal(cov$resolved, 2)
  expect_equal(cov$estimate, .5)
  expect_equal(cov$mcse, .5)
  expect_equal(cov$lower, 1/3)
  expect_equal(cov$upper, 2/3)
  expect_equal(subset(a, metric == "zero")$resolved, 3)
  expect_equal(subset(a, metric == "available")$estimate, 2/3)
  expect_equal(subset(a, metric == "length")$upper, (.4 + .15 + .6)/3)
  expect_equal(out$timing$seconds, 9)
  expect_equal(out$timing$timed, 3)
})

test_that("paired differences use matched replicates and bound asymmetric failures", {
  out <- sd_coverage_summary(w71_attempts, w71_points(), w71_grid)
  p <- subset(out$paired, method == "calibrated" & reference == "profile")
  cov <- subset(p, metric == "coverage")
  # Within-dataset differences are +1, -1, and [0, 1].
  expect_equal(cov$resolved, 2)
  expect_equal(cov$estimate, 0)
  expect_equal(cov$mcse, 1)
  expect_equal(cov$lower, 0)
  expect_equal(cov$upper, 1/3)
  len <- subset(p, metric == "length")
  expect_equal(len$estimate, mean(c(.4 - .45, .15 - .1)))
  expect_equal(len$mcse, .05)
  expect_equal(len$lower, -.45/3)
  expect_equal(len$upper, .15/3)
  z <- subset(out$paired, method == "calibrated" & reference == "wald" &
                metric == "coverage")
  expect_equal(z$resolved, 1)
  expect_true(is.na(z$mcse))
  expect_equal(nrow(subset(out$paired, metric == "coverage")), 6)
})

test_that("untried candidates and absent datasets cannot disappear", {
  p <- w71_points()
  one <- subset(p, replicate == 1 & sd != .7)
  a <- sd_coverage_summary(w71_attempts, one, w71_grid)
  z <- subset(a$by_attempt, method == "calibrated")
  expect_equal(z$unresolved, c(1, 6, 6))
  expect_equal(z$coverage, c(TRUE, NA, NA))
  expect_equal(z$length_min, c(.1, 0, 0))
  expect_equal(z$length_max, c(.4, 1, 1))
  expect_true(all(is.na(z$length)))
  expect_equal(subset(a$methods, metric == "available")$estimate, rep(0, 4))
  empty <- sd_coverage_summary(w71_attempts[1, 1:3], p[0, ], w71_grid)
  expect_true(all(is.na(empty$by_attempt$coverage)))
  expect_true(all(is.na(empty$methods$mcse)))
  expect_equal(empty$timing$timed, 0)
  expect_true(is.na(empty$timing$seconds))
  expect_equal(subset(empty$paired, metric == "coverage")$lower, rep(-1, 6))
  expect_equal(subset(empty$paired, metric == "coverage")$upper, rep(1, 6))
})

test_that("a reused replicate ID cannot pair different group counts or truths", {
  attempts <- rbind(w71_attempts, transform(w71_attempts, groups = 30L),
                    transform(w71_attempts, truth = 0, elapsed = c(0, NA, 1)))
  p <- w71_points()
  pts <- rbind(p, transform(p, groups = 30L, calibrated = FALSE),
               transform(p, truth = 0))
  a <- sd_coverage_summary(attempts, pts, w71_grid)
  b <- sd_coverage_summary(attempts, pts[nrow(pts):1, ], w71_grid)
  expect_identical(a, b)
  expect_equal(nrow(a$by_attempt), 36)
  expect_equal(nrow(a$methods), 60)
  expect_equal(nrow(a$paired), 90)
  at_zero <- subset(a$by_attempt, truth == 0)
  expect_identical(at_zero$coverage, at_zero$zero)
  expect_equal(subset(a$methods, groups == 30 & metric == "coverage" &
                        method == "calibrated")$estimate, 0)
  expect_equal(subset(a$timing, truth == 0)$seconds, 1)
  expect_equal(subset(a$timing, truth == 0)$timed, 2)
})

test_that("only genuine numeric SD matches qualify for direct coverage", {
  a <- w71_attempts[1, ]
  p <- w71_points()[1:6, ]
  near <- .1 + .Machine$double.eps
  grid <- sort(c(w71_grid, near))
  d <- sd_coverage_summary(rbind(a, transform(a, truth = near)),
                           rbind(p, transform(p, truth = near)), grid)
  expect_equal(subset(d$by_attempt, method == "calibrated")$coverage, c(TRUE, NA))
  expect_equal(nrow(d$timing), 2)
  expect_error(sd_coverage_summary(a, p, w71_grid[-2]), "truth")
})

test_that("malformed data cannot change denominators or invent coverage", {
  a <- w71_attempts
  p <- w71_points()
  check <- function(x = a, y = p, grid = w71_grid) sd_coverage_summary(x, y, grid)
  expect_error(check(rbind(a, a[1L, ])), "exactly once")
  expect_error(check(a[0, ]), "exactly once")
  expect_error(check(y = rbind(p, p[1L, ])), "one decision")
  expect_error(check(y = transform(p, replicate = 4)), "registered")
  expect_error(check(y = transform(p, sd = .12)), "grid")
  expect_error(check(y = transform(p, sd = NaN)), "grid")
  expect_error(check(y = transform(p, calibrated = as.integer(calibrated))), "logical")
  expect_error(check(y = p[, -5]), "columns")
  expect_error(check(transform(a, groups = 2.5)), "integer")
  expect_error(check(transform(a, replicate = Inf)), "integer")
  expect_error(check(transform(a, elapsed = -1)), "seconds")
  expect_error(check(transform(a, elapsed = NaN)), "seconds")
  for (bad in list(c(0, 0, .1), 0, c(0, NA), c(0, Inf), .1:1, c(.1, 0))) {
    expect_error(check(grid = bad), "increasing")
  }
})

test_that("an uncertain singleton changes topology but cannot contribute length", {
  a <- w71_attempts[1, ]
  p <- subset(w71_points(), replicate == 1)
  p$profile <- c(FALSE, NA, FALSE, TRUE, TRUE, FALSE)
  p$calibrated <- c(TRUE, NA, TRUE, FALSE, FALSE, FALSE)
  out <- sd_coverage_summary(a, p, w71_grid)
  z <- subset(out$by_attempt, method == "profile")
  expect_false(z$available)
  expect_true(is.na(z$components))
  expect_equal(z$length, .3)
  expect_equal(subset(out$methods, method == "profile" & metric == "length")$resolved, 1)
  expect_true(is.na(subset(out$by_attempt, method == "calibrated")$components))
  expect_true(is.na(subset(out$by_attempt, method == "calibrated")$length))
})

test_that("R agrees with exhaustive Julia completion of the paired SD pilots", {
  read_fixture <- function(name) {
    read.csv(test_path("fixtures", "w71-sd-coverage", name))
  }
  points <- read_fixture("points.csv")
  ref <- read_fixture("reference.csv")
  attempts <- unique(points[c("groups", "truth", "replicate", "elapsed")])
  grid <- c(0, .1, .2, .35, .5, .75, 1.1)
  expect_equal(nrow(attempts), 18)
  expect_equal(nrow(points), 126)
  expect_equal(nrow(ref), 300)

  out <- sd_coverage_summary(attempts, points, grid)
  rows <- rbind(out$methods, out$paired)
  canonical <- function(x) {
    x <- x[with(x, order(groups, truth, method, reference, metric)), ]
    rownames(x) <- NULL
    x
  }
  expect_equal(canonical(rows), canonical(ref), tolerance = 1e-12)
  expect_equal(out$timing$timed, rep(2, 6))
  expect_equal(sum(out$timing$seconds), 232.157)
  # Check the denominator that would otherwise make both methods look
  # equally reliable when all *resolved* decisions cover the truth.
  z <- subset(out$paired, groups == 30 & truth == .1 & method == "calibrated" &
                reference == "profile" & metric == "coverage")
  expect_equal(z$resolved, 1)
  expect_equal(z$estimate, 0)
  expect_equal(z$lower, -2/3)
  expect_equal(z$upper, 0)
  expect_true(is.na(z$mcse))
})

test_that("length bounds are sharp for every partial mask on an irregular grid", {
  grid <- c(0, .03, .1, .65, 1)
  masks <- function(states) {
    as.matrix(expand.grid(rep(list(states), length(grid))))
  }
  partial <- masks(c(FALSE, TRUE, NA))
  complete <- masks(c(FALSE, TRUE))
  # Independent calculation from widths of runs, including singletons.
  widths <- apply(complete, 1, function(x) {
    runs <- rle(x)
    ends <- cumsum(runs$lengths)
    starts <- ends - runs$lengths + 1L
    sum((grid[ends] - grid[starts])[runs$values])
  })
  bounds <- apply(partial, 1, function(mask) {
    agree <- apply(complete, 1, function(x) all(is.na(mask) | mask == x))
    range(widths[agree])
  })
  a <- data.frame(groups = 10, truth = .1, replicate = seq_len(nrow(partial)))
  p <- a[rep(seq_len(nrow(a)), each = length(grid)), ]
  p$sd <- grid
  p$calibrated <- as.vector(t(partial))
  p$profile <- p$percentile <- p$wald <- FALSE
  z <- subset(sd_coverage_summary(a, p, grid)$by_attempt, method == "calibrated")
  expect_equal(z$length_min, bounds[1, ])
  expect_equal(z$length_max, bounds[2, ])
  expect_identical(is.na(z$length), bounds[1, ] != bounds[2, ])
})

test_that("two endpoint decisions suffice on the smallest registered grid", {
  a <- data.frame(groups = 10, truth = 0, replicate = 1, elapsed = NA)
  p <- data.frame(a[1:3], sd = c(0, .25), profile = TRUE, wald = FALSE,
                  percentile = c(NA, TRUE), calibrated = NA)
  out <- sd_coverage_summary(a, p, c(0, .25))
  expect_equal(out$timing$timed, 0)
  expect_equal(subset(out$by_attempt, method == "profile")$length, .25)
  z <- subset(out$paired, method == "percentile" & reference == "wald" &
                metric == "length")
  expect_equal(z$lower, 0)
  expect_equal(z$upper, .25)
  expect_true(is.na(z$estimate))
})
