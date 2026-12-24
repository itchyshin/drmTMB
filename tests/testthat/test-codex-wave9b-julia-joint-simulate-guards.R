# Pure-R bridge validation tests. No Julia installation or fitted model needed.

wave9b_finite_fixture <- function() {
  mu <- matrix(1, nrow = 3L, ncol = 1L,
               dimnames = list(NULL, '(Intercept)'))
  state <- matrix(1, nrow = 9L, ncol = 1L,
                  dimnames = list(NULL, '(Intercept)'))
  model <- list(
    family = 'ordinal', variable = 'x', levels = c('low', 'mid', 'high'),
    random = list(enabled = FALSE), structured = list(enabled = FALSE),
    x = c(1, NA_real_, 3), observed = c(TRUE, FALSE, TRUE),
    X_mu_state = state, X = mu
  )
  missing_data <- list(
    original_row = 1:3,
    observed_y = c(TRUE, TRUE, FALSE),
    predictors = list(x = list(original_row = 1:3))
  )
  list(
    spec = list(
      missing_predictor = model, missing_data = missing_data,
      y = c(2, 4, NA_real_), X = list(mu = mu, sigma = mu)
    ),
    mi_setup = list(variable = 'x'),
    response_drop = list(original_row = c(2L, 5L, 8L))
  )
}

wave9b_payload <- function(fixture) {
  drmTMB:::drm_julia_finite_joint_payload(
    fixture$spec, fixture$mi_setup, fixture$response_drop
  )
}

test_that('joint routing requires the exact predictor control field', {
  requested <- drmTMB:::drm_julia_joint_requested
  formula <- list(entries = list())
  expect_false(requested(formula, NULL, list(predictor_policy = 'model')))
  expect_false(requested(formula, NULL, list(predictor_extra = 'model')))
  expect_false(requested(formula, NULL, list(predictor = 'drop')))
  expect_false(requested(formula, NULL, list()))
  expect_false(requested(formula, NULL, NULL))
  expect_true(requested(formula, NULL, list(predictor = 'model')))
  expect_true(requested(formula, list(), NULL))
  expect_true(requested(
    list(entries = list(list(rhs = quote(1 + mi(x))))), NULL, NULL
  ))
})

test_that('finite payload rejects malformed family metadata consistently', {
  for (family in list(NULL, character(), NA_character_, '', 'gaussian',
                      c('ordinal', 'categorical'), factor('ordinal'), 1L)) {
    fixture <- wave9b_finite_fixture()
    fixture$spec$missing_predictor$family <- family
    expect_error(wave9b_payload(fixture), 'fixed-effect ordinal or categorical')
  }
  for (family in c('ordinal', 'categorical')) {
    fixture <- wave9b_finite_fixture()
    fixture$spec$missing_predictor$family <- family
    expect_identical(wave9b_payload(fixture)$payload$predictor, family)
  }
})

test_that('finite row mapping preserves order, integer type and dropped-row gaps', {
  map <- drmTMB:::drm_julia_finite_original_rows
  expect_identical(map(c(3, 1), c(2, 5, 8)), c(8L, 2L))
  expect_identical(map(integer(), 1:3), integer())
  expect_identical(map(1, .Machine$integer.max), .Machine$integer.max)
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_data$predictors$x$original_row <- c(3L, 1L)
  out <- wave9b_payload(fixture)
  expect_identical(out$payload$original_row, c(2L, 5L, 8L))
  expect_identical(out$spec$missing_data$original_row, c(2L, 5L, 8L))
  expect_identical(out$spec$missing_data$predictors$x$original_row, c(8L, 2L))
})

test_that('finite row mapping rejects unsafe R subscripts before indexing', {
  map <- drmTMB:::drm_julia_finite_original_rows
  bad_indices <- list(
    NULL, 0L, -1L, 4L, 1.5, NA_integer_, NaN, Inf, -Inf,
    c(1L, 1L), c(1, 2.5, 3), c(1, 2, 4), TRUE, '1',
    factor('1'), matrix(1L, 1L, 1L)
  )
  for (index in bad_indices) {
    expect_error(map(index, c(2L, 5L, 8L)), 'original row indices')
  }
  for (rows in list(NULL, c(1, 1, 3), c(0, 2, 3), c(-1, 2, 3),
                    c(1.5, 2, 3), c(NA, 2, 3), c(NaN, 2, 3),
                    c(Inf, 2, 3), c(1, 2, .Machine$integer.max + 1),
                    c('1', '2', '3'), factor(1:3), matrix(1:3))) {
    expect_error(map(1L, rows), 'original row indices')
  }
})

test_that('finite payload validates global, predictor and source row identities', {
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_data$original_row <- c(1, 2.5, 3)
  expect_error(wave9b_payload(fixture), 'original row indices')
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_data$predictors$x$original_row <- c(1L, 2L, 4L)
  expect_error(wave9b_payload(fixture), 'original row indices')
  fixture <- wave9b_finite_fixture()
  fixture$response_drop$original_row <- c(2, 5, 5)
  expect_error(wave9b_payload(fixture), 'original row indices')
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_data$original_row <- integer()
  expect_error(wave9b_payload(fixture), 'dimensions')
})

test_that('finite observed masks accept logical and binary numeric vectors only', {
  mask <- drmTMB:::drm_julia_finite_observed_mask
  expected <- c(TRUE, FALSE, TRUE)
  expect_identical(mask(expected), expected)
  expect_identical(mask(c(1L, 0L, 1L)), expected)
  expect_identical(mask(c(1, 0, 1)), expected)
  expect_identical(mask(logical()), logical())
  for (bad in list(NULL, c(TRUE, NA), c(1, NaN), c(0, Inf),
                   c(0, -Inf), c(1, 2), c(-1, 0), c(0.5, 1),
                   c('TRUE', 'FALSE'), factor(c('0', '1')),
                   matrix(c(0, 1)), list(TRUE, FALSE))) {
    expect_error(mask(bad), 'observed values or masks')
  }
})

test_that('finite payload checks both masks before coercion and preserves missing rows', {
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_data$observed_y <- c(1, 1, 0)
  fixture$spec$missing_predictor$observed <- c(1L, 0L, 1L)
  payload <- wave9b_payload(fixture)$payload
  expect_identical(payload$observed_y, c(TRUE, TRUE, FALSE))
  expect_identical(payload$observed_x, c(TRUE, FALSE, TRUE))
  expect_true(is.na(payload$y[3L]))
  expect_true(is.na(payload$x[2L]))
  for (bad in list(c(2, 1, 0), c(-1, 1, 0), c(Inf, 1, 0),
                   c('TRUE', 'TRUE', 'FALSE'), c(NA, 1, 0))) {
    f <- wave9b_finite_fixture()
    f$spec$missing_data$observed_y <- bad
    expect_error(wave9b_payload(f), 'observed values or masks')
    f <- wave9b_finite_fixture()
    f$spec$missing_predictor$observed <- bad
    expect_error(wave9b_payload(f), 'observed values or masks')
  }
  fixture$spec$missing_predictor$observed <- logical()
  expect_error(wave9b_payload(fixture), 'dimensions')
})

test_that('observed category codes are checked without integer overflow warnings', {
  for (bad in c(0, -1, 1.5, 4, NA_real_, NaN, Inf, -Inf,
                .Machine$integer.max + 1, 1e100)) {
    fixture <- wave9b_finite_fixture()
    fixture$spec$missing_predictor$x[1L] <- bad
    expect_warning(
      expect_error(wave9b_payload(fixture), 'observed values or masks'),
      NA
    )
  }
  fixture <- wave9b_finite_fixture()
  fixture$spec$missing_predictor$x[2L] <- 0
  expect_identical(wave9b_payload(fixture)$payload$x, c(1, 0, 3))
  fixture$spec$y[1L] <- Inf
  expect_error(wave9b_payload(fixture), 'observed values or masks')
})

test_that('ordinary and structured draws reject non-unit coefficient variances', {
  ordinary <- drmTMB:::drm_julia_draw_correlated_random_effects
  structured <- drmTMB:::drm_julia_draw_structured_correlated_effects
  sds <- matrix(c(1, 2, 3, 4), 2L)
  for (bad in list(diag(c(0.5, 1)), diag(c(1, 0.99)),
                   diag(c(1, 1.01)), matrix(c(0.8, 0.2, 0.2, 1), 2L))) {
    expect_error(ordinary(bad, sds), 'positive-definite correlation')
    expect_error(structured(bad, diag(2), sds), 'positive-definite coefficient')
  }
})

test_that('correlated draws explicitly reject nonnumeric and empty inputs', {
  ordinary <- drmTMB:::drm_julia_draw_correlated_random_effects
  structured <- drmTMB:::drm_julia_draw_structured_correlated_effects
  cor <- diag(2)
  sds <- matrix(1, 2L, 2L)
  for (bad in list(matrix('1', 2L, 2L), matrix(TRUE, 2L, 2L),
                   matrix(1 + 0i, 2L, 2L))) {
    expect_error(ordinary(bad, sds), 'positive-definite correlation')
    expect_error(ordinary(cor, bad), 'positive-definite correlation')
    expect_error(structured(bad, cor, sds), 'positive-definite coefficient')
    expect_error(structured(cor, bad, sds), 'positive-definite coefficient')
    expect_error(structured(cor, cor, bad), 'positive-definite coefficient')
  }
  empty_sd <- matrix(numeric(), 2L, 0L)
  empty_cov <- matrix(numeric(), 0L, 0L)
  expect_error(ordinary(cor, empty_sd), 'positive-definite correlation')
  expect_error(structured(cor, empty_cov, empty_sd), 'positive-definite coefficient')
  for (bad in c(0, -1, NA_real_, NaN, Inf)) {
    invalid_sd <- sds
    invalid_sd[1L] <- bad
    expect_error(ordinary(cor, invalid_sd), 'positive-definite correlation')
    expect_error(structured(cor, cor, invalid_sd), 'positive-definite coefficient')
  }
})

test_that('correlated draws preserve coefficient SDs and raw structured covariance', {
  ordinary <- drmTMB:::drm_julia_draw_correlated_random_effects
  structured <- drmTMB:::drm_julia_draw_structured_correlated_effects
  cor <- matrix(c(1, 0.25, 0.25, 1), 2L)
  covariance <- matrix(c(4, 0.5, 0.5, 9), 2L)
  sds <- matrix(c(1, 2, 3, 4), 2L)
  set.seed(9081)
  z <- matrix(stats::rnorm(4L), 2L)
  set.seed(9081)
  expect_equal(ordinary(cor, sds), (t(chol(cor)) %*% z) * sds)
  set.seed(9081)
  expect_equal(structured(cor, covariance, sds),
               (t(chol(cor)) %*% z %*% chol(covariance)) * sds)
  expect_identical(dim(structured(cor, matrix(4, 1L, 1L),
                                  matrix(c(1, 2), 2L, 1L))), c(2L, 1L))
  near_unit <- diag(c(1 - 1e-14, 1))
  expect_identical(dim(ordinary(near_unit, sds)), c(2L, 2L))
})

test_that('group SD alignment rejects ambiguous or missing fitted labels', {
  align <- drmTMB:::drm_julia_align_group_sd
  for (groups in list(character(), c('a', 'a'), c('a', NA_character_),
                      c('a', ''), factor(c('a', 'a')))) {
    values <- rep(1, length(groups))
    expect_error(align(values, groups, 'sd', 'id'), 'fitted group labels')
    names(values) <- as.character(groups)
    expect_error(align(values, groups, 'sd', 'id'), 'fitted group labels')
  }
  expect_error(align(c(a = 1, a = 2), c('a', 'b'), 'sd', 'id'),
               'do not match')
  expect_error(align(c(a = 1, 'sd:a' = 2), c('a', 'b'), 'sd', 'id'),
               'do not match')
  expect_error(align(stats::setNames(c(1, 2), c('a', NA_character_)),
                     c('a', 'b'), 'sd', 'id'), 'do not match')
})

test_that('group SD alignment uses labels rather than factor codes', {
  align <- drmTMB:::drm_julia_align_group_sd
  groups <- factor(c('b', 'a'), levels = c('b', 'a'))
  expect_identical(align(c(a = 1, b = 2), groups, 'sd', 'id'), c(2, 1))
  expect_identical(align(c('sd:a' = 1, 'sd:b' = 2), groups, 'sd', 'id'),
                   c(2, 1))
  expect_identical(align(c(a = 1, 'sd:b' = 2), groups, 'sd', 'id'), c(2, 1))
  expect_identical(align(c(3, 4), groups, 'sd', 'id'), c(3, 4))
  expect_identical(align(c('1' = 3, '2' = 4), c(2L, 1L), 'sd', 'id'),
                   c(4, 3))
  expect_identical(align(c('sd:a' = 7, b = 8), c('b', 'sd:a'), 'sd', 'id'),
                   c(8, 7))
})

test_that('animal q2 validates grouping data before parsing SD targets', {
  component <- drmTMB:::drm_julia_binomial_animal_q2_sd_component
  term <- list(group = 'id', coef_names = c('(Intercept)', 'x'), variables = 'x')
  for (data in list(NULL, list(id = c('a', 'b')), data.frame(x = 1:2),
                    data.frame(id = c('a', NA_character_)),
                    data.frame(id = factor(c('a', NA_character_))))) {
    expect_error(component(list(data = data), term), 'complete stored grouping')
  }
  object <- list(data = data.frame(id = c('a', 'b'), x = 1:2),
                 formula = list(entries = list()))
  for (group in list(NULL, character(), c('id', 'x'), NA_character_)) {
    bad_term <- term
    bad_term$group <- group
    expect_error(component(object, bad_term), 'complete stored grouping')
  }
  # Complete groups must pass the new guard and reach existing target checks.
  expect_error(component(object, term), 'matching animal SD target')
})
