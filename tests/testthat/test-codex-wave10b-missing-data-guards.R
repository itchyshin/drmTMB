wave10b_runner <- new.env(parent = baseenv())
sys.source(
  system.file("sim/R/sim_missing_response_g4g5.R", package = "drmTMB", mustWork = TRUE),
  envir = wave10b_runner
)

wave10b_control <- function() drmTMB:::miss_control(response = "include")

wave10b_biv <- function() {
  drmTMB:::new_drm_biv_missing_data(
    wave10b_control(), 1:4, 1:4,
    c(TRUE, TRUE, FALSE, FALSE), c(TRUE, FALSE, TRUE, FALSE)
  )
}

test_that("missing controls distinguish defaults from malformed explicit arguments", {
  ctl <- drmTMB:::miss_control()
  explicit_fail <- drmTMB:::drm_missing_explicit_predictor_fail
  expect_s3_class(ctl, "drm_missing_control")
  expect_identical(attr(ctl, "explicit"), c(response = FALSE, predictor = FALSE, engine = FALSE))
  expect_true(explicit_fail(ctl))
  expect_false(explicit_fail(wave10b_control()))
  expect_true(explicit_fail(drmTMB:::miss_control(predictor = "fail")))
  expect_false(explicit_fail(drmTMB:::miss_control(predictor = "model")))
  expect_false(explicit_fail(list(predictor = "fail")))
  expect_identical(drmTMB:::miss_control(response = "inc")$response, "include")
  for (x in list(NULL, NA_character_, character(), 1, TRUE, matrix("drop"), c("drop", "include"))) {
    expect_error(drmTMB:::miss_control(response = x))
  }
  for (x in list(NULL, NA_character_, character(), FALSE, c("fail", "model"))) {
    expect_error(drmTMB:::miss_control(predictor = x))
  }
  expect_error(drmTMB:::miss_control(response = "unknown"))
  expect_error(drmTMB:::miss_control(engine = "em"), "reserved")
  expect_error(drmTMB:::miss_control(engine = NA_character_))
  expect_error(drmTMB:::miss_control(engine = matrix("laplace")))
  attr(ctl, "explicit") <- c(response = FALSE, predictor = NA, engine = FALSE)
  expect_error(explicit_fail(ctl), "flags")
  attr(ctl, "explicit") <- NULL
  expect_true(explicit_fail(ctl))
})

test_that("predictor completeness checks nested values without treating responses as predictors", {
  validate <- drmTMB:::drm_validate_complete_predictors
  f <- drmTMB:::bf(y ~ x)
  d <- data.frame(y = c(NA_real_, 1), x = 1:2)
  expect_invisible(validate(f, d))
  expect_invisible(validate(f, d[FALSE, , drop = FALSE]))
  for (x in list(c(1, NA_real_), c(1, NaN), c(Inf, 2), c(-Inf, 1),
                 factor(c("a", NA)), c("a", NA_character_),
                 as.POSIXct(c(0, NA_real_), origin = "1970-01-01", tz = "UTC"),
                 matrix(c(1, 2, NA, 4), 2), matrix(c(1, 2, Inf, 4), 2),
                 list(1, c(2, NA_real_)), list(1, c(2, Inf)), list(1, NULL))) {
    d$x <- x
    expect_error(validate(f, d), "complete predictors")
  }
  for (x in list(factor(c("a", "b")), c("a", "b"), matrix(1:4, 2),
                 as.POSIXct(1:2, origin = "1970-01-01", tz = "UTC"), list(1, 2))) {
    d$x <- x
    expect_invisible(validate(f, d))
  }
  dup <- data.frame(y = 1:2, x = 1:2, z = 3:4)
  names(dup)[3] <- "x"
  expect_error(validate(f, dup), "duplicate")
  expect_invisible(validate(f, data.frame(y = 1:2)))
})

test_that("sentinel option rejects non-scalar and non-finite values", {
  old <- options(drmTMB.missing_response_sentinel = -17L)
  on.exit(options(old), add = TRUE)
  expect_identical(drmTMB:::drm_missing_response_sentinel(), -17)
  for (x in list(NA_real_, NaN, Inf, -Inf, numeric(), c(1, 2), "0", matrix(1))) {
    options(drmTMB.missing_response_sentinel = x)
    expect_error(drmTMB:::drm_missing_response_sentinel(), "sentinel")
  }
})

test_that("missing-data constructors enforce aligned rows and coherent counts", {
  make <- drmTMB:::new_drm_missing_data
  biv <- drmTMB:::new_drm_biv_missing_data
  ctl <- wave10b_control()
  md <- make(ctl, c(2L, 5L), 1:2, c(TRUE, FALSE), response_sentinel = -4)
  expect_s3_class(md, "drm_missing_data")
  expect_identical(md$original_row, c(2L, 5L))
  expect_identical(md$counts, list(retained_rows = 2L, observed_response = 1L,
                                  missing_response = 1L, likelihood_rows = 1L))
  expect_identical(make(ctl, 1:2, 1:2, c(1L, 0L))$observed_y, c(TRUE, FALSE))
  empty <- make(ctl, integer(), integer(), logical())
  expect_identical(empty$counts$likelihood_rows, 0L)
  for (mask in list(c(TRUE, NA), c(1, NaN), c(1, Inf), c(1, 2), c(-1, 0),
                    c("TRUE", "FALSE"), matrix(c(TRUE, FALSE)), list(TRUE, FALSE))) {
    expect_error(make(ctl, 1:2, 1:2, mask))
    expect_error(biv(ctl, 1:2, 1:2, c(TRUE, FALSE), mask))
  }
  for (index in list(1L, c(1, NA), c(1, Inf), c(0, 2), c(1, 1.5), c(1, 2^31))) {
    expect_error(make(ctl, index, 1:2, c(TRUE, FALSE)))
    expect_error(make(ctl, 1:2, index, c(TRUE, FALSE)))
  }
  expect_error(make(ctl, 1:2, 1:2, c(TRUE, FALSE), Inf), "sentinel")
  expect_error(biv(ctl, 1:2, 1:2, TRUE, c(TRUE, FALSE)), "different lengths")
  expect_error(biv(ctl, 1L, 1:2, c(TRUE, FALSE), c(TRUE, FALSE)), "row indices")
  b <- wave10b_biv()
  expect_identical(b$response_pattern, c("both_observed", "y1_observed", "y2_observed", "both_missing"))
  expect_identical(b$counts$complete_response, 1L)
  expect_identical(b$counts$likelihood_rows, 3L)
  expect_identical(b$counts$both_missing, 1L)
  expect_identical(dim(b$observed_y), c(4L, 2L))
})

test_that("TMB observation indicators respect dimensions, missing masks and empty responses", {
  y <- drmTMB:::drm_tmb_observed_y
  y1 <- drmTMB:::drm_tmb_observed_y1
  y2 <- drmTMB:::drm_tmb_observed_y2
  expect_identical(y(list(y = 1:3)), rep(1L, 3))
  expect_identical(y(list(y = matrix(1:6, 3))), rep(1L, 3))
  expect_identical(y(list(y = numeric())), integer())
  expect_identical(y(list()), integer())
  expect_identical(y(list(model_type = NULL, y = 1:2)), c(1L, 1L))
  expect_identical(y(list(y = 1:2, missing_data = list(observed_y = NULL))), c(1L, 1L))
  expect_identical(y(list(y = 1:2, missing_data = list(observed_y = c(TRUE, FALSE)))), c(1L, 0L))
  expect_identical(y1(list()), 1L)
  expect_identical(y2(list()), 1L)
  expect_identical(y1(list(y = 1:3)), rep(1L, 3))
  expect_identical(y2(list(y = 1:3)), rep(1L, 3))
  spec <- list(model_type = "biv_gaussian", y1 = 1:4, y2 = 5:8, missing_data = wave10b_biv())
  expect_identical(y(spec), as.integer(spec$missing_data$observed_y))
  expect_identical(y1(spec), c(1L, 1L, 0L, 0L))
  expect_identical(y2(spec), c(1L, 0L, 1L, 0L))
  spec$missing_data <- NULL
  for (type in c("biv_gaussian", "biv_lognormal", "biv_student")) {
    spec$model_type <- type
    expect_identical(y(spec), rep(1L, 4))
    expect_identical(y1(spec), rep(1L, 4))
    expect_identical(y2(spec), rep(1L, 4))
  }
  for (mask in list(TRUE, logical(), c(TRUE, NA), c(1L, 3L))) {
    expect_error(y(list(y = 1:2, missing_data = list(observed_y = mask))))
    expect_error(y1(list(y1 = 1:2, missing_data = list(observed_y1 = mask))))
    expect_error(y2(list(y2 = 1:2, missing_data = list(observed_y2 = mask))))
  }
})

test_that("univariate response and zero-weight masking preserve integer draws and matrix rows", {
  mask <- drmTMB:::drm_mask_missing_response_values
  zero <- drmTMB:::drm_mask_zero_weight_values
  both <- drmTMB:::drm_mask_missing_and_zero_weight_values
  obj <- list(missing_data = list(response_policy = "include", observed_y = c(TRUE, FALSE, TRUE)),
              model = list(weights = c(1, 1, 0)))
  expect_null(mask(obj, NULL))
  expect_null(zero(obj, NULL))
  expect_null(both(obj, NULL))
  expect_identical(mask(obj, 1:3), c(1L, NA_integer_, 3L))
  expect_identical(zero(obj, 1:3), c(1L, 2L, NA_integer_))
  expect_identical(both(obj, 1:3), c(1L, NA_integer_, NA_integer_))
  mat <- matrix(1:6, 3, dimnames = list(NULL, c("a", "b")))
  expected <- mat
  expected[2:3, ] <- NA
  expect_identical(both(obj, mat), expected)
  expect_identical(both(obj, as.data.frame(mat)), as.data.frame(expected))
  expect_identical(mask(list(), 1:3), 1:3)
  expect_identical(zero(list(), 1:3), 1:3)
  expect_error(mask(obj, 1:2), "length mismatch")
  expect_error(mask(obj, matrix(1:6, 2)), "length mismatch")
  expect_error(zero(obj, 1:2), "length mismatch")
  expect_error(zero(obj, matrix(1:6, 2)), "length mismatch")
  obj$model$weights <- c(1, 1)
  expect_error(zero(obj, 1:3), "length mismatch")
  for (weights in list(c(1, NA, 0), c(1, Inf, 1), c(1, -1, 0), c(1, NaN, 1),
                       c("1", "0", "1"), matrix(1:3))) {
    obj$model$weights <- weights
    expect_error(zero(obj, 1:3), "weights")
  }
  obj$missing_data$observed_y <- c(TRUE, NA, TRUE)
  expect_error(mask(obj, 1:3), "mask")
  obj$missing_data$observed_y <- logical()
  obj$model$weights <- numeric()
  expect_identical(both(obj, integer()), integer())
  empty <- data.frame(draw = integer(), other = numeric())
  expect_identical(both(obj, empty), empty)
  obj$missing_data$observed_y <- NULL
  obj$model$weights <- NULL
  expect_identical(both(obj, 1:3), 1:3)
  obj$model$weights <- c(0.5, 0, 2.5)
  expect_identical(zero(obj, 1:3), c(1L, NA_integer_, 3L))
})

test_that("bivariate masks validate both margins and mask simulation columns independently", {
  mask <- drmTMB:::drm_mask_biv_missing_response_values
  sim_mask <- drmTMB:::drm_mask_biv_simulate_data_frame
  obj <- list(missing_data = wave10b_biv())
  x <- matrix(1:12, 4)
  expected <- x
  expected[3:4, 1] <- NA
  expected[c(2, 4), 2] <- NA
  expect_identical(mask(obj, x), expected)
  expect_identical(mask(obj, 1:4), 1:4)
  expect_identical(mask(obj, x[, 1, drop = FALSE]), x[, 1, drop = FALSE])
  sims <- data.frame(sim_1_y1 = 1:4, sim_1_y2 = 5:8, sim_2_y1 = 9:12,
                     sim_2_y2 = 13:16, metadata = 21:24)
  out <- sim_mask(obj, sims)
  expect_identical(out$sim_1_y1, expected[, 1])
  expect_identical(out$sim_1_y2, expected[, 2])
  expect_identical(is.na(out$sim_2_y1), c(FALSE, FALSE, TRUE, TRUE))
  expect_identical(is.na(out$sim_2_y2), c(FALSE, TRUE, FALSE, TRUE))
  expect_identical(out$metadata, sims$metadata)
  expect_identical(sim_mask(obj, sims["metadata"]), sims["metadata"])
  expect_identical(sim_mask(obj, sims["sim_1_y1"]), out["sim_1_y1"])
  expect_identical(sim_mask(obj, sims["sim_1_y2"]), out["sim_1_y2"])
  dup <- sims
  names(dup)[3] <- "sim_1_y1"
  expect_error(sim_mask(obj, dup), "duplicate")
  obj$missing_data$observed_y2 <- TRUE
  expect_error(mask(obj, x), "row mismatch")
  expect_error(sim_mask(obj, sims), "row mismatch")
  obj$missing_data$observed_y2 <- c(TRUE, NA, TRUE, FALSE)
  expect_error(mask(obj, x), "mask")
  obj$missing_data$response_policy <- "drop"
  expect_identical(sim_mask(obj, sims), sims)
})

test_that("weak correlation warnings reject invalid counts and avoid integer overflow", {
  warn <- drmTMB:::drm_warn_weak_biv_rho12_identifiability
  expect_false(warn(3L, 1L))
  expect_false(warn(5L, 3L))
  expect_warning(result <- warn(2L, 1L), "weakly identified")
  expect_true(result)
  expect_warning(warn(0L, 0L), "weakly identified")
  # Capture every warning so a secondary integer-coercion warning cannot
  # pass unnoticed alongside the intended identifiability warning.
  for (counts in list(c(0, .Machine$integer.max),
                      c(1, .Machine$integer.max - 1),
                      c(2^31, 2^31), c(2^54, 2^54))) {
    messages <- character()
    result <- withCallingHandlers(
      warn(counts[1], counts[2]),
      warning = function(w) {
        messages <<- c(messages, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    expect_true(result)
    expect_length(messages, 1L)
    expect_match(messages, "weakly identified")
    expect_match(messages, sprintf("%.0f", counts[2]), fixed = TRUE)
  }
  expect_false(warn(as.double(.Machine$integer.max) + 2, .Machine$integer.max))
  expect_false(warn(2^54 + 4, 2^54))
  for (bad in list(NULL, NA_real_, NaN, Inf, -1, 0.5, numeric(), 1:2, TRUE, "1")) {
    expect_error(warn(bad, 1L), "counts")
    expect_error(warn(3L, bad), "counts")
  }
})

test_that("simulation design option is a strict logical scalar", {
  runner <- wave10b_runner
  old <- options(drmTMB.mr_g4g5_centre_random_effects = NULL)
  on.exit(options(old), add = TRUE)
  expect_true(runner$.mr_centre_random_effects())
  options(drmTMB.mr_g4g5_centre_random_effects = FALSE)
  expect_false(runner$.mr_centre_random_effects())
  expect_identical(runner$.mr_design_state(), "centre_random_effects=FALSE")
  for (x in list(NA, logical(), c(TRUE, FALSE), 1, Inf, "TRUE", matrix(TRUE))) {
    options(drmTMB.mr_g4g5_centre_random_effects = x)
    expect_error(runner$.mr_centre_random_effects(), "TRUE or FALSE")
  }
})

test_that("skew-normal conversion keeps ordinary arithmetic and handles huge finite shapes", {
  convert <- wave10b_runner$.mr_skew_normal_public_to_native
  mu <- c(-1, 0, 1)
  nu <- c(-2, 0, 2)
  delta <- nu / sqrt(1 + nu^2)
  shift <- delta * sqrt(2 / pi)
  omega <- 2 / sqrt(1 - shift^2)
  expect_identical(convert(mu, 2, nu), data.frame(xi = mu - omega * shift,
                                                   omega = omega, alpha = nu, delta = delta))
  huge <- convert(0, 1, c(-.Machine$double.xmax, .Machine$double.xmax))
  expect_identical(huge$delta, c(-1, 1))
  expect_true(all(is.finite(as.matrix(huge))))
  expect_equal(huge$xi[1], -huge$xi[2])
  for (bad in list(NA_real_, NaN, Inf, -Inf, numeric(), "1")) {
    expect_error(convert(bad, 1, 0))
    expect_error(convert(0, bad, 0))
    expect_error(convert(0, 1, bad))
  }
  expect_error(convert(0, 0, 1), "sigma")
  expect_error(convert(0, -1, 1), "sigma")
  expect_error(convert(1:2, 1:3, 0), "lengths")
  expect_error(convert(0, .Machine$double.xmax, 10), "finite numeric range")
})

test_that("manifest validation rejects malformed route metadata and seeds", {
  runner <- wave10b_runner
  validate <- runner$mr_g4g5_validate_manifest
  manifest <- runner$mr_g4g5_route_manifest()
  expect_identical(validate(), manifest)
  expect_identical(validate(manifest), manifest)
  expect_error(validate(manifest[-1]), "required")
  expect_error(validate(manifest[-1, ]), "18 unique")
  for (field in names(manifest)) {
    bad <- manifest
    bad[[field]][1] <- NA
    expect_error(validate(bad))
  }
  bad <- manifest
  bad$route_id[2] <- bad$route_id[1]
  expect_error(validate(bad), "18 unique")
  bad <- manifest
  bad$route_id[1] <- "  "
  expect_error(validate(bad), "18 unique")
  bad <- manifest
  bad$extra <- bad$route_id
  names(bad)[ncol(bad)] <- "route_id"
  expect_error(validate(bad), "required")
  for (seed in list(Inf, NaN, 1.5, 2^31, "abc")) {
    bad <- manifest
    bad$g3_mask_seed[1] <- seed
    expect_error(validate(bad), "mask seed")
  }
  for (size in c("", "0", "-10", "12_id_x_0", "Inf", "1.5")) {
    bad <- manifest
    bad$base_information[1] <- size
    expect_error(validate(bad), "size")
  }
})

test_that("MCAR masks are reproducible, group-local and preserve caller RNG state", {
  mask <- wave10b_runner$mr_g4g5_mask_mcar
  had_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (had_seed) old_seed <- get(".Random.seed", envir = .GlobalEnv)
  on.exit({
    if (had_seed) {
      assign(".Random.seed", old_seed, envir = .GlobalEnv)
    } else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)) {
      rm(".Random.seed", envir = .GlobalEnv)
    }
  }, add = TRUE)
  d <- data.frame(y = as.double(1:12), g = rep(1:3, each = 4))
  set.seed(321)
  expected <- sample.int(12, 3)
  set.seed(99)
  before <- .Random.seed
  out <- mask(d, "y", 321)
  expect_identical(.Random.seed, before)
  expect_identical(which(is.na(out$y)), sort(expected))
  expect_identical(out, mask(d, "y", 321))
  grouped <- mask(d, "y", 321, group = "g")
  expect_identical(.Random.seed, before)
  expect_identical(as.integer(tapply(is.na(grouped$y), grouped$g, sum)), rep(1L, 3))
  expect_identical(grouped$g, d$g)
  for (response in list(1:12, rep(c(TRUE, FALSE), 6), factor(rep(letters[1:3], 4)))) {
    typed <- data.frame(y = response, g = d$g)
    masked <- mask(typed, "y", 321)
    expected_response <- response
    expected_response[expected] <- NA
    expect_identical(masked$y, expected_response)
    expect_identical(typed$y, response)
    expect_identical(.Random.seed, before)
  }
  expect_error(mask(data.frame(y = as.raw(1:12)), "y", 321), "response")
  expect_identical(.Random.seed, before)
  expect_identical(mask(d[FALSE, ], "y", 1), d[FALSE, ])
  expect_identical(mask(d[1, , drop = FALSE], "y", 1), d[1, , drop = FALSE])
  singletons <- data.frame(y = 1:6, g = 1:6)
  expect_identical(mask(singletons, "y", 1, group = "g"), singletons)
  for (fraction in list(NA_real_, NaN, Inf, -Inf, -1, 0, 1, 2, numeric(), c(0.1, 0.2), "0.5")) {
    expect_error(mask(d, "y", 1, fraction), "fraction")
  }
  for (seed in list(NULL, NA_real_, NaN, Inf, 1.5, 2^31, 1:2, "123")) {
    expect_error(mask(d, "y", seed), "seed")
  }
  expect_error(mask(d, NA_character_, 1), "response")
  expect_error(mask(d, "absent", 1), "response")
  expect_error(mask(d, "y", 1, group = "absent"), "group")
  expect_error(mask(d, "y", 1, group = c("g", "y")), "group")
  d$g[1] <- NA
  expect_error(mask(d, "y", 1, group = "g"), "group")
  expect_identical(.Random.seed, before)
  rm(".Random.seed", envir = .GlobalEnv)
  invisible(mask(d, "y", 123))
  expect_false(exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
})

test_that("group counts are positive, divisible by four in total and overflow-safe", {
  count <- wave10b_runner$mr_g4g5_group_count
  expect_identical(count(36L, 12L, 1), 36L)
  expect_identical(count(3L, 2L, 1), 4L)
  expect_identical(count(5L, 3L, 1), 8L)
  expect_identical(count(10, 4, 0.5), 5L)
  expect_identical(count(100000L, 100000L, 1), 100000L)
  expect_identical(count(.Machine$integer.max, 4L, 1), .Machine$integer.max)
  expect_error(count(.Machine$integer.max, 1L, 1), "range")
  expect_error(count(10, 4, .Machine$double.xmax), "range")
  expect_error(count(1, 4, 0.01), "range")
  for (bad in list(NULL, NA_real_, NaN, Inf, -Inf, 0, -1, numeric(), 1:2, TRUE, "2")) {
    expect_error(count(bad, 4, 1))
    expect_error(count(4, bad, 1))
    expect_error(count(4, 4, bad))
  }
  expect_error(count(1.5, 4, 1))
  expect_error(count(4, 1.5, 1))
})

test_that("the response structure determines whether a paired mask is valid", {
  mask <- matrix(c(TRUE, FALSE, FALSE, TRUE), 2L)
  md <- list(observed_y = mask)
  indicator <- drmTMB:::drm_tmb_observed_y
  expect_error(indicator(list(y = 1:2, missing_data = md)), "response mask")
  expect_error(indicator(list(y = matrix(1:4, 2), missing_data = md)), "response mask")
  expect_identical(indicator(list(y1 = 1:2, y2 = 3:4, missing_data = md)),
                   as.integer(mask))
})
