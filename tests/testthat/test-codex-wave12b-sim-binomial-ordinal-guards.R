wave12b_source <- function(env = parent.frame()) {
  paths <- c(
    'sim/R/sim_registry.R',
    'sim/R/sim_utils.R',
    'sim/R/sim_aggregate.R',
    'sim/dgp/sim_dgp_binomial_fixed_effect.R',
    'sim/fit/sim_summarise_binomial_fixed_effect.R',
    'sim/dgp/sim_dgp_ordinal_fixed_effect.R',
    'sim/fit/sim_summarise_ordinal_fixed_effect.R'
  )
  for (path in paths) {
    source(system.file(path, package = 'drmTMB', mustWork = TRUE), local = env)
  }
  invisible(env)
}

wave12b_bad_counts <- function() {
  list(NA_real_, NaN, Inf, -Inf, 0, -1, 2.5, TRUE, '4', numeric(),
       matrix(4), 2147483648, factor('4'))
}

wave12b_parity_data <- function() {
  data.frame(
    surface = rep('binomial_fixed_effect', 4L), encoding = 'binary',
    cell_id = c('a', 'a', 'b', 'b'), parameter = 'mu:x',
    drmtmb_glm_diff = c(-1, 3, NA_real_, Inf),
    drmtmb_glm_se_diff = c(NA_real_, -2, NA_real_, NaN),
    logLik_diff = c(0, -4, NA_real_, -Inf),
    AIC_diff = c(1, 2, NA_real_, NA_real_),
    BIC_diff = c(-2, 1, NaN, NA_real_), stringsAsFactors = FALSE
  )
}

# A tiny ordinary GLM supplies real stats generics without fitting drmTMB.
wave12b_glm <- function() {
  dat <- data.frame(x = rep(-2:2, each = 4L), y = rep(c(0, 1, 1, 0), 5L))
  stats::glm(y ~ x, data = dat, family = stats::binomial())
}

# The synthetic target must inherit from drmTMB for the production class
# guards, but its statistical methods must operate on the underlying GLM.
# Strip both fixture classes before redispatch, retaining any modifications
# to the current object so malformed and non-finite fits remain testable.
wave12b_underlying_fit <- function(object) {
  classes <- class(object)
  class(object) <- classes[!classes %in% c('wave12b_target', 'drmTMB')]
  object
}

coef.wave12b_target <- function(object, dpar = 'mu', ...) {
  if (!identical(dpar, 'mu')) stop('Unsupported fixture parameter.')
  stats::coef(wave12b_underlying_fit(object), ...)
}

AIC.wave12b_target <- function(object, ..., k = 2) {
  stats::AIC(wave12b_underlying_fit(object), ..., k = k)
}

BIC.wave12b_target <- function(object, ...) {
  stats::BIC(wave12b_underlying_fit(object), ...)
}

logLik.wave12b_target <- function(object, ...) {
  stats::logLik(wave12b_underlying_fit(object), ...)
}

nobs.wave12b_target <- function(object, ...) {
  stats::nobs(wave12b_underlying_fit(object), ...)
}

vcov.wave12b_target <- function(object, ...) {
  stats::vcov(wave12b_underlying_fit(object), ...)
}

summary.wave12b_target <- function(object, ...) {
  base::summary(wave12b_underlying_fit(object), ...)
}

# Explicit registration makes dispatch independent of the test environment
# from which the simulation helpers and their generics are called.
registerS3method('coef', 'wave12b_target', coef.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('AIC', 'wave12b_target', AIC.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('BIC', 'wave12b_target', BIC.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('logLik', 'wave12b_target', logLik.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('nobs', 'wave12b_target', nobs.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('vcov', 'wave12b_target', vcov.wave12b_target,
                 envir = asNamespace('stats'))
registerS3method('summary', 'wave12b_target', summary.wave12b_target,
                 envir = asNamespace('base'))

wave12b_target <- function(comparator, cuts = NULL) {
  target <- comparator
  class(target) <- c('wave12b_target', class(comparator), 'drmTMB')
  target$opt <- list(convergence = 0L)
  target$sdr <- list(pdHess = TRUE)
  if (!is.null(cuts)) target$ordinal <- list(cutpoints = cuts)
  target
}

test_that('wave12b binomial grids retain encodings, bands and coefficient alignment', {
  wave12b_source()
  grid <- phase18_binomial_fe_conditions()
  expect_identical(nrow(grid), 6L)
  expect_identical(names(grid), c('encoding', 'n', 'trial_min', 'trial_max', 'beta_mu_intercept', 'beta_mu_x'))
  expect_type(grid$n, 'integer')
  expect_type(grid$trial_min, 'integer')
  expect_true(all(is.na(grid$trial_max[grid$encoding == 'binary'])))
  expect_identical(phase18_binomial_fe_encoding(c('binary', 'binary'), TRUE), 'binary')
  paired <- phase18_binomial_fe_conditions('binary', c(10, 20), beta_mu_x = c(1, 2))
  expect_equal(paired$beta_mu_x, c(1, 2))
  expect_error(phase18_binomial_fe_conditions(trial_min = 1:2, trial_max = 3), 'same length')
  expect_error(phase18_binomial_fe_conditions(trial_min = 5, trial_max = 2), 'trial_min')
  expect_error(phase18_binomial_fe_conditions(beta_mu_intercept = 1:3), 'beta_mu_intercept')
  expect_error(phase18_binomial_fe_conditions(beta_mu_x = matrix(1)), 'beta_mu_x')
  expect_error(phase18_binomial_fe_conditions(beta_mu_x = Inf), 'beta_mu_x')
  expect_error(phase18_binomial_fe_conditions(beta_mu_intercept = FALSE), 'beta_mu_intercept')
  for (bad in wave12b_bad_counts()) {
    expect_error(phase18_binomial_fe_conditions(n = bad), 'n')
    expect_error(phase18_binomial_fe_conditions(trial_min = bad, trial_max = bad), 'trial_min')
    expect_error(phase18_binomial_fe_assert_trial_range(bad, 10), 'trial_min')
    expect_error(phase18_binomial_fe_assert_trial_range(1, bad), 'trial_max')
  }
  expect_true(phase18_binomial_fe_assert_trial_range(4, 4))
  expect_error(phase18_binomial_fe_assert_trial_range(1:2, 4), 'range')
  expect_error(phase18_binomial_fe_assert_trial_range(2, 1), 'range')
})

test_that('wave12b binomial draws are reproducible and singleton trial bands are exact', {
  wave12b_source()
  a <- phase18_dgp_binomial_fe(16L, seed = 41L)
  expect_identical(a, phase18_dgp_binomial_fe(16L, 'binary', seed = 41L))
  expect_true(all(a$y01 %in% 0:1))
  expect_equal(a$mu, stats::plogis(-0.20 + 0.60 * a$x))
  expect_identical(attr(a, 'truth')$encoding, 'binary')
  expect_identical(a, phase18_dgp_binomial_fe(16L, 'binary', trial_min = NA_integer_, trial_max = NA_integer_, seed = 41L))
  b <- phase18_dgp_binomial_fe(24, 'cbind', trial_min = 9, trial_max = 9, seed = 42L, cell_id = 'cell', replicate = 1L)
  expect_identical(b$trials, rep(9L, 24L))
  expect_equal(b$success + b$failure, b$trials)
  expect_equal(b$observed_prop, b$success / b$trials)
  expect_true(all(b$cell_id == 'cell' & b$replicate == 1L))
  expect_identical(attr(b, 'truth')$trial_min, 9)
  ranged <- phase18_dgp_binomial_fe(12, 'cbind', trial_min = 3L, trial_max = 7L, seed = 43L)
  expect_true(all(ranged$trials %in% 3:7))
  expect_identical(ranged, phase18_dgp_binomial_fe(12, 'cbind', trial_min = 3L, trial_max = 7L, seed = 43L))
  expect_error(phase18_dgp_binomial_fe(5, 'cbind', trial_min = 2.1), 'trial_min')
  expect_error(phase18_dgp_binomial_fe(5, 'binary', trial_max = Inf), 'trial_max')
  expect_error(phase18_dgp_binomial_fe(5, 'cbind', trial_min = NA_integer_, trial_max = NA_integer_), 'trial_min')
  for (bad in list(TRUE, c(1, Inf), c(1, NA_real_), matrix(1:2), c('1', '2'), 1, 1:3)) {
    expect_error(phase18_dgp_binomial_fe(5, beta_mu = bad), 'beta_mu')
  }
  expect_error(phase18_dgp_binomial_fe(5, beta_mu = c(a = 1, b = 2)), 'beta_mu')
})

test_that('wave12b encoding and ordinal pattern validation is scalar-aware', {
  wave12b_source()
  for (bad in list(NULL, character(), NA_character_, '', 'other', TRUE, matrix('binary'), c('binary', 'cbind'))) {
    expect_error(phase18_binomial_fe_encoding(bad), 'encoding')
  }
  for (bad in list(NULL, character(), NA_character_, '', 'other', TRUE, matrix('close'), c('close', 'balanced'))) {
    expect_error(phase18_ordinal_cutpoint_pattern(bad), 'cutpoint_pattern')
  }
  for (flag in list(NA, 1, 'yes', logical(), c(TRUE, FALSE), matrix(TRUE))) {
    expect_error(phase18_binomial_fe_encoding('binary', flag), 'several.ok')
    expect_error(phase18_ordinal_cutpoint_pattern('close', flag), 'several.ok')
  }
  expect_identical(phase18_ordinal_cutpoint_pattern(c('close', 'close'), TRUE), 'close')
  expect_error(phase18_dgp_binomial_fe(2, c('binary', 'cbind')), 'encoding')
  expect_error(phase18_dgp_ordinal_fe(2, cutpoint_pattern = c('balanced', 'close')), 'cutpoint_pattern')
})

test_that('wave12b both generators reject malformed counts, seeds and scalar metadata', {
  wave12b_source()
  for (fun in list(phase18_dgp_binomial_fe, phase18_dgp_ordinal_fe)) {
    expect_error(fun(), 'n')
    for (bad in c(wave12b_bad_counts(), list(1:2))) {
      expect_error(fun(bad), 'n')
    }
    for (bad in list(-1, 1.5, TRUE, Inf, -Inf, NaN, NA_integer_, '2', integer(), 1:2, matrix(2), 2147483648)) {
      expect_error(fun(3, seed = bad), 'seed')
    }
    for (bad in list(1, '', '  ', matrix('a'), c('a', 'b'), NA)) {
      expect_error(fun(3, cell_id = bad), 'cell_id')
    }
    for (bad in list(0, -1, NaN, Inf, TRUE, '2', 1.2, matrix(1), 1:2)) {
      expect_error(fun(3, replicate = bad), 'replicate')
    }
  }
})

test_that('wave12b ordinal grids and slopes are strictly validated', {
  wave12b_source()
  grid <- phase18_ordinal_fe_conditions()
  expect_identical(nrow(grid), 16L)
  expect_identical(names(grid), c('n', 'n_category', 'beta_mu_x', 'cutpoint_pattern'))
  expect_type(grid$n_category, 'integer')
  expect_equal(sort(unique(grid$beta_mu_x)), c(0, 0.75))
  for (bad in wave12b_bad_counts()) {
    expect_error(phase18_ordinal_fe_conditions(n = bad), 'n')
    expect_error(phase18_ordinal_fe_conditions(n_category = bad), 'n_category')
    expect_error(phase18_dgp_ordinal_fe(3, n_category = bad), 'n_category')
  }
  expect_error(phase18_ordinal_fe_conditions(n_category = 2), 'at least 3')
  expect_error(phase18_dgp_ordinal_fe(4, n_category = 2), 'at least 3')
  expect_error(phase18_dgp_ordinal_fe(4, n_category = 3:4), 'n_category')
  for (bad in list(NA_real_, NaN, Inf, -Inf, '1', TRUE, matrix(1), numeric())) {
    expect_error(phase18_ordinal_fe_conditions(beta_mu_x = bad), 'beta_mu_x')
    expect_error(phase18_ordinal_beta_mu(bad), 'beta_mu')
  }
  expect_identical(phase18_ordinal_beta_mu(0.25), c(x = 0.25))
  expect_identical(phase18_ordinal_beta_mu(c(x = 0)), c(x = 0))
  expect_error(phase18_ordinal_beta_mu(c(y = 1)), 'named')
  expect_error(phase18_ordinal_beta_mu(stats::setNames(1, NA_character_)), 'named')
  expect_error(phase18_ordinal_beta_mu(1:2), 'slope')
})

test_that('wave12b ordinal levels, cutpoints and probabilities handle boundary shapes', {
  wave12b_source()
  expect_identical(phase18_ordinal_levels(3), c('low', 'medium', 'high'))
  expect_identical(phase18_ordinal_levels(5L)[5L], 'very_high')
  expect_identical(phase18_ordinal_levels(2), c('level_1', 'level_2'))
  expect_identical(phase18_ordinal_levels(4), paste0('level_', 1:4))
  for (bad in list(1, 0, 2.5, NA_real_, Inf, '3', TRUE, matrix(3), 3:4)) {
    expect_error(phase18_ordinal_levels(bad), 'n_category')
    expect_error(phase18_ordinal_cutpoints(bad, 'close'), 'n_category')
  }
  cuts <- phase18_ordinal_cutpoints(3, 'balanced')
  expect_identical(names(cuts), c('low|medium', 'medium|high'))
  expect_equal(unname(cuts), stats::qlogis(c(1, 2) / 3))
  expect_equal(unname(phase18_ordinal_cutpoints(3, 'close')), c(-0.35, 0.35))
  expect_equal(unname(phase18_ordinal_cutpoints(2, 'balanced')), 0)
  expect_error(phase18_ordinal_cutpoints(3, 'unknown'), 'cutpoint_pattern')
  expect_error(phase18_ordinal_cutpoints(3), 'cutpoint_pattern')
  for (bad in list(1:3, c('a', 'b'), c('a', 'a', 'c'), c('a', NA, 'c'), c('a', '', 'c'), matrix(letters[1:3]))) {
    expect_error(phase18_ordinal_cutpoints(3, 'balanced', bad), 'levels')
  }
  expect_error(phase18_ordinal_cutpoints(4, 'close', c('a', 'b|c', 'a|b', 'c')), 'unique cutpoint')
  prob <- phase18_ordinal_probabilities(c(-1000, 0, 1000), cuts)
  expect_identical(dim(prob), c(3L, 3L))
  expect_equal(rowSums(prob), rep(1, 3))
  expect_equal(unname(prob[2, ]), rep(1 / 3, 3))
  expect_true(all(is.finite(prob) & prob >= 0 & prob <= 1))
  one <- phase18_ordinal_probabilities(0, 0)
  expect_identical(dim(one), c(1L, 2L))
  expect_equal(as.vector(one), c(0.5, 0.5))
  expect_identical(dim(phase18_ordinal_probabilities(1:3, 0)), c(3L, 2L))
  for (bad in list(numeric(), NA_real_, NaN, Inf, -Inf, TRUE, '0', matrix(0))) {
    expect_error(phase18_ordinal_probabilities(bad, cuts), 'eta_mu')
    expect_error(phase18_ordinal_probabilities(0, bad), 'cutpoints')
  }
  expect_error(phase18_ordinal_probabilities(0, c(0, 0)), 'strictly increasing')
  expect_error(phase18_ordinal_probabilities(0, c(1, -1)), 'strictly increasing')
})

test_that('wave12b ordinal draws preserve truth and the cumulative-logit formula', {
  wave12b_source()
  a <- phase18_dgp_ordinal_fe(12, seed = 81L)
  expect_identical(a, phase18_dgp_ordinal_fe(12, cutpoint_pattern = 'balanced', seed = 81L))
  expect_true(is.ordered(a$score))
  expect_identical(nlevels(a$score), 3L)
  expect_equal(a$eta_mu, 0.75 * a$x)
  truth <- attr(a, 'truth')
  expect_identical(truth$family, 'cumulative_logit')
  expect_equal(a$expected_score, as.vector(phase18_ordinal_probabilities(a$eta_mu, truth$cutpoints) %*% 1:3))
  b <- phase18_dgp_ordinal_fe(1L, 5L, 0, 'close', seed = 82L)
  expect_identical(nrow(b), 1L)
  expect_identical(nlevels(b$score), 5L)
  expect_equal(b$expected_score, 3)
})

test_that('wave12b summary truth objects reject malformed or inconsistent fields', {
  wave12b_source()
  bin <- attr(phase18_dgp_binomial_fe(5, seed = 51L), 'truth')
  ord <- attr(phase18_dgp_ordinal_fe(5, seed = 52L), 'truth')
  for (bad in list(NULL, TRUE, 1, 'truth', data.frame(), list(), list(surface = 'wrong'))) {
    expect_error(phase18_summarise_binomial_fe_fit(NULL, bad), 'truth')
    expect_error(phase18_summarise_ordinal_fe_fit(NULL, bad), 'truth')
  }
  expect_error(phase18_summarise_binomial_fe_fit(NULL), 'truth')
  expect_error(phase18_summarise_ordinal_fe_fit(NULL), 'truth')
  expect_error(phase18_summarise_binomial_fe_fit(NULL, ord), 'truth')
  expect_error(phase18_summarise_ordinal_fe_fit(NULL, bin), 'truth')
  for (bad in list(NA_character_, 'other', c('binary', 'cbind'), matrix('binary'), 1)) {
    altered <- bin
    altered$encoding <- bad
    expect_error(phase18_summarise_binomial_fe_fit(NULL, altered), 'encoding')
  }
  for (bad in list(NULL, 1:2, c(x = 1, x = 2), c('(Intercept)' = 1, x = Inf), matrix(1:2), TRUE)) {
    altered <- bin
    altered$beta_mu <- bad
    expect_error(phase18_summarise_binomial_fe_fit(NULL, altered), 'beta_mu')
  }
  altered <- bin
  altered$trial_min <- 1.2
  expect_error(phase18_summarise_binomial_fe_fit(NULL, altered), 'trial_min')
  altered <- bin
  altered$n <- TRUE
  expect_error(phase18_summarise_binomial_fe_fit(NULL, altered), 'truth')
  for (field in c('family', 'n_category', 'cutpoint_pattern', 'beta_mu', 'cutpoints')) {
    altered <- ord
    altered[[field]] <- NULL
    expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), field)
  }
  for (bad in list(c(a = 0, b = 0), c(a = 1, b = 0), c(a = -1, b = Inf), c(a = 0, a = 1), 1:2, matrix(1:2))) {
    altered <- ord
    altered$cutpoints <- bad
    expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), 'cutpoints')
  }
  altered <- ord
  altered$levels <- rev(ord$levels)
  expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), 'levels')
  altered <- ord
  altered$n <- 1.1
  expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), 'truth')
  altered <- ord
  altered$family <- 'cumulative_probit'
  expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), 'family')
  altered <- ord
  altered$beta_mu <- c(y = 0)
  expect_error(phase18_summarise_ordinal_fe_fit(NULL, altered), 'beta_mu')
})

test_that('wave12b fit helpers enforce classes and recover unavailable standard errors', {
  wave12b_source()
  comparator <- wave12b_glm()
  target <- wave12b_target(comparator)
  bundle <- list(target = target, glm = comparator)
  expect_identical(phase18_binomial_fe_target_fit(bundle), target)
  expect_identical(phase18_binomial_fe_target_fit(target), target)
  expect_identical(phase18_binomial_fe_glm_fit(bundle), comparator)
  for (bad in list(NULL, TRUE, data.frame(), list(), list(target = 1, glm = 1))) {
    expect_error(phase18_binomial_fe_target_fit(bad), 'fit')
    expect_error(phase18_binomial_fe_glm_fit(bad), 'glm')
    expect_error(phase18_binomial_fe_fixed_effect_se(bad, 'mu:x'), 'fit')
    expect_error(phase18_binomial_fe_glm_se(bad, 'mu:x'), 'fit')
    expect_error(phase18_ordinal_fe_fixed_effect_se(bad, 'mu:x'), 'fit')
  }
  for (bad in list(NULL, character(), NA_character_, '', 1, matrix('mu:x'))) {
    expect_error(phase18_binomial_fe_fixed_effect_se(target, bad), 'parameter')
    expect_error(phase18_binomial_fe_glm_se(comparator, bad), 'parameter')
    expect_error(phase18_ordinal_fe_fixed_effect_se(target, bad), 'parameter')
  }
  parameters <- c('mu:(Intercept)', 'mu:x', 'mu:missing')
  expected <- unname(summary(comparator)$coefficients[, 'Std. Error'])
  se <- phase18_binomial_fe_glm_se(comparator, parameters)
  expect_identical(names(se), parameters)
  expect_equal(unname(se[1:2]), expected)
  expect_true(is.na(se[3]))
  expect_true(all(is.na(phase18_binomial_fe_fixed_effect_se(target, parameters))))
  expect_true(all(is.na(phase18_ordinal_fe_fixed_effect_se(target, parameters))))
  # Local summary replacement exercises missing rows and malformed SE fields.
  summary <- function(object) object$mock_summary
  target$mock_summary <- list(coefficients = data.frame(
    std_error = c(0.2, Inf, -1, NaN), row.names = c('mu:x', 'mu:y', 'mu:z', 'mu:w')
  ))
  keys <- c('mu:x', 'mu:y', 'mu:z', 'mu:w', 'mu:absent')
  for (fun in list(phase18_binomial_fe_fixed_effect_se, phase18_ordinal_fe_fixed_effect_se)) {
    expect_equal(unname(fun(target, keys)), c(0.2, rep(NA_real_, 4)))
  }
  target$mock_summary$coefficients$std_error <- letters[1:4]
  expect_true(all(is.na(phase18_ordinal_fe_fixed_effect_se(target, keys))))
  expect_true(all(is.na(phase18_binomial_fe_fixed_effect_se(target, keys))))
  comparator$mock_summary <- list(coefficients = matrix(1, dimnames = list('x', 'Estimate')))
  expect_true(is.na(phase18_binomial_fe_glm_se(comparator, 'mu:x')))
  summary <- function(object) stop('unavailable')
  expect_true(is.na(phase18_binomial_fe_glm_se(comparator, 'mu:x')))
  expect_true(is.na(phase18_ordinal_fe_fixed_effect_se(target, 'mu:x')))
})

test_that('wave12b summaries retain columns and guard fit metadata without heavy fitting', {
  wave12b_source()
  comparator <- wave12b_glm()
  bin <- phase18_dgp_binomial_fe(20L, seed = 61L)
  ord <- phase18_dgp_ordinal_fe(20L, seed = 62L)
  target <- wave12b_target(comparator, attr(ord, 'truth')$cutpoints)
  expect_identical(stats::coef(target, dpar = 'mu'), stats::coef(comparator))
  expect_identical(stats::AIC(target), stats::AIC(comparator))
  expect_identical(stats::BIC(target), stats::BIC(comparator))
  expect_identical(stats::logLik(target), stats::logLik(comparator))
  expect_identical(stats::nobs(target), stats::nobs(comparator))
  expect_identical(stats::vcov(target), stats::vcov(comparator))
  expect_identical(base::summary(target), base::summary(comparator))
  bundle <- list(target = target, glm = comparator)
  b <- phase18_summarise_binomial_fe_fit(bundle, bin, warnings = c('a', 'b'))
  expect_identical(nrow(b), 2L)
  expect_identical(b$parameter, c('mu:(Intercept)', 'mu:x'))
  expect_equal(b$drmtmb_glm_diff, c(0, 0))
  expect_equal(b$logLik_diff, c(0, 0))
  expect_true(all(b$converged & b$pdHess))
  expect_true(all(b$warnings == 'a | b' & b$warning_count == 2L))
  expect_true(all(b$mean_trials == 1))
  expect_type(b$replicate, 'integer')
  expect_type(b$elapsed, 'double')
  o <- phase18_summarise_ordinal_fe_fit(target, ord, cell_id = 'a', replicate = 1L)
  expect_identical(o$parameter_class, c('fixef', 'cutpoint', 'cutpoint'))
  expect_identical(o$parameter, c('mu:x', 'cutpoint:low|medium', 'cutpoint:medium|high'))
  expect_true(all(o$cutpoints_ordered))
  expect_true(all(is.na(o$std.error[2:3])))
  expect_equal(o$error[2:3], c(0, 0))
  expect_true(all(o$nobs == 20L))
  expect_error(phase18_summarise_binomial_fe_fit(target, bin), 'glm')
  expect_error(phase18_summarise_ordinal_fe_fit(comparator, ord), 'fit')
  expect_error(phase18_summarise_ordinal_fe_fit(wave12b_target(comparator), ord), 'ordinal')
  expect_error(phase18_summarise_binomial_fe_fit(truth = bin), 'fit')
  expect_error(phase18_summarise_ordinal_fe_fit(truth = ord), 'fit')
  for (args in list(list(cell_id = 1), list(replicate = 0), list(elapsed = -1),
                    list(elapsed = Inf), list(elapsed = NaN), list(elapsed = TRUE),
                    list(warnings = NA_character_), list(warnings = matrix('x')))) {
    expect_error(do.call(phase18_summarise_binomial_fe_fit, c(list(bundle, bin), args)), names(args))
    expect_error(do.call(phase18_summarise_ordinal_fe_fit, c(list(target, ord), args)), names(args))
  }
  bad <- bundle
  bad$glm$family$link <- 'probit'
  expect_error(phase18_summarise_binomial_fe_fit(bad, bin), 'logit')
  bad <- bundle
  bad$glm$family$family <- 'poisson'
  expect_error(phase18_summarise_binomial_fe_fit(bad, bin), 'binomial')
  bad <- bundle
  bad$glm$prior.weights[1] <- 1.5
  expect_error(phase18_summarise_binomial_fe_fit(bad, bin), 'trials')
  for (value in list(Inf, NA_real_, 1.5, TRUE, 1:2)) {
    bad <- target
    bad$opt$convergence <- value
    expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'convergence')
    expect_error(phase18_summarise_binomial_fe_fit(list(target = bad, glm = comparator), bin), 'convergence')
  }
  bad <- target
  bad$sdr$pdHess <- 1L
  expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'pdHess')
  expect_error(phase18_summarise_binomial_fe_fit(list(target = bad, glm = comparator), bin), 'pdHess')
  bad <- target
  bad$ordinal$cutpoints[] <- 0
  expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'cutpoints')
  bad$ordinal$cutpoints <- rev(target$ordinal$cutpoints)
  expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'cutpoints')
  bad$ordinal$cutpoints <- unname(target$ordinal$cutpoints)
  expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'cutpoints')
  bad <- target
  bad$coefficients <- c(other = 1)
  expect_error(phase18_summarise_ordinal_fe_fit(bad, ord), 'estimate')
  expect_error(phase18_summarise_binomial_fe_fit(list(target = bad, glm = comparator), bin), 'estimate')
  bad <- target
  bad$coefficients['x'] <- Inf
  bad$opt$convergence <- 1L
  bad$sdr <- NULL
  failed <- phase18_summarise_ordinal_fe_fit(bad, ord)
  expect_true(is.na(failed$estimate[1L]))
  expect_false(any(failed$converged))
  expect_false(any(failed$pdHess))
  failed_bin <- phase18_summarise_binomial_fe_fit(list(target = bad, glm = comparator), bin)
  expect_true(is.na(failed_bin$estimate[2L]))
  expect_true(is.na(failed_bin$drmtmb_glm_diff[2L]))
})

test_that('wave12b parity aggregates finite differences and retains failed and missing groups', {
  wave12b_source()
  dat <- wave12b_parity_data()
  out <- phase18_binomial_fe_comparator_parity(dat)
  expect_identical(nrow(out), 2L)
  expect_identical(out$n_replicate, c(2L, 2L))
  expect_identical(out$artifact_grain, rep('aggregate', 2L))
  expect_identical(out$comparator, rep('stats::glm', 2L))
  expect_equal(out$max_abs_coef_diff, c(3, NA_real_))
  expect_equal(out$mean_abs_coef_diff, c(2, NA_real_))
  expect_equal(out$max_abs_se_diff, c(2, NA_real_))
  expect_equal(out$max_abs_logLik_diff, c(4, NA_real_))
  expect_equal(out$max_abs_AIC_diff, c(2, NA_real_))
  expect_equal(out$max_abs_BIC_diff, c(2, NA_real_))
  expect_false(any(vapply(out, function(x) is.numeric(x) && any(is.infinite(x)), logical(1))))
  pooled <- phase18_binomial_fe_comparator_parity(dat, 'parameter')
  expect_identical(pooled$n_replicate, 4L)
  expect_equal(pooled$mean_abs_coef_diff, 2)
  dat$cell_id <- NA_character_
  missing_group <- phase18_binomial_fe_comparator_parity(dat)
  expect_identical(nrow(missing_group), 1L)
  expect_true(is.na(missing_group$cell_id))
  expect_identical(missing_group$n_replicate, 4L)
  dat$drmtmb_glm_se_diff <- NA
  expect_true(is.na(phase18_binomial_fe_comparator_parity(dat)$max_abs_se_diff))
  duplicate <- data.frame(dat, cell_id = 'registry', check.names = FALSE)
  expect_identical(phase18_binomial_fe_comparator_parity(duplicate), phase18_binomial_fe_comparator_parity(dat))
  empty <- phase18_binomial_fe_comparator_parity(dat[0, ])
  expect_s3_class(empty, 'data.frame')
  expect_identical(nrow(empty), 0L)
  expect_identical(names(empty), names(out))
  expect_type(empty$n_replicate, 'integer')
  expect_type(empty$max_abs_coef_diff, 'double')
  expect_type(empty$artifact_grain, 'character')
  dat$cell_id <- c('a.b', 'a', 'a.b', 'a')
  dat$parameter <- c('c', 'b.c', 'c', 'b.c')
  expect_identical(nrow(phase18_binomial_fe_comparator_parity(dat)), 2L)
})

test_that('wave12b parity reports malformed data, columns and group selectors', {
  wave12b_source()
  dat <- wave12b_parity_data()
  fun <- phase18_binomial_fe_comparator_parity
  expect_error(fun(NULL), 'data.frame')
  expect_error(fun(list()), 'data.frame')
  expect_error(fun(data.frame()), 'required columns')
  for (key in c('parameter', 'drmtmb_glm_diff', 'drmtmb_glm_se_diff', 'logLik_diff', 'AIC_diff', 'BIC_diff')) {
    expect_error(fun(dat[setdiff(names(dat), key)]), key)
  }
  for (bad in list(character(), TRUE, NA_character_, '', matrix('cell_id'), c('cell_id', 'cell_id'), 'unknown')) {
    expect_error(fun(dat, bad), 'by')
  }
  for (bad in list(letters[1:4], rep(TRUE, 4), factor(letters[1:4]), I(matrix(1:4, ncol = 1)), as.list(1:4))) {
    altered <- dat
    altered$AIC_diff <- bad
    expect_error(fun(altered), 'AIC_diff')
  }
  altered <- dat
  altered$parameter[1L] <- NA_character_
  expect_error(fun(altered), 'parameter')
  altered$parameter <- 1:4
  expect_error(fun(altered), 'parameter')
  altered <- dat
  altered$cell_id <- as.list(letters[1:4])
  expect_error(fun(altered), 'group column')
  duplicate <- data.frame(dat, BIC_diff = 0, check.names = FALSE)
  expect_error(fun(duplicate), 'ambiguous')
})
