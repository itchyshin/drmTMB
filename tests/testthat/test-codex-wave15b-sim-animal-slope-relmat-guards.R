wave15b_sim_file <- function(path) {
  candidates <- c(
    file.path(c(getwd(), file.path(getwd(), '..'), file.path(getwd(), '..', '..')),
              'inst', 'sim', path),
    system.file('sim', path, package = 'drmTMB')
  )
  candidates <- candidates[nzchar(candidates) & file.exists(candidates)]
  if (!length(candidates)) stop('Cannot find simulation file: ', path)
  normalizePath(candidates[[1L]], mustWork = TRUE)
}

wave15b_sim_env <- function() {
  env <- new.env(parent = environment(wave15b_sim_env))
  paths <- c('R/sim_registry.R', 'R/sim_utils.R', 'R/sim_runner.R',
             'R/sim_uncertainty.R',
             'dgp/sim_dgp_animal_mu_slope.R',
             'fit/sim_summarise_animal_mu_slope.R',
             'dgp/sim_dgp_animal_relmat_q2.R',
             'fit/sim_summarise_animal_relmat_q2.R',
             'dgp/sim_dgp_animal_relmat_q4.R',
             'fit/sim_summarise_animal_relmat_q4.R')
  for (path in paths) sys.source(wave15b_sim_file(path), envir = env)
  env
}

wave15b_bad_call <- function(fun, args, name, bad) {
  for (value in bad) {
    call_args <- args
    call_args[name] <- list(value)
    expect_error(do.call(fun, call_args), info = paste('invalid', name, deparse(value)[1L]))
  }
}

wave15b_bad_counts <- list(NULL, numeric(), 0, -1, 2.5, NA_real_, NaN, Inf,
                            -Inf, TRUE, '4', c(3, 4), matrix(4), 2^31)
wave15b_bad_seeds <- list(numeric(), 1.5, NA_real_, NaN, Inf, -Inf, FALSE,
                          '1', 1:2, matrix(1), 2^31, -2^31)
wave15b_bad_numbers <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, TRUE,
                            '1', c(0.1, 0.2), matrix(0.2))

wave15b_cases <- function(e) {
  list(
    list(dgp = e$phase18_dgp_animal_mu_slope,
         args = list(n_id = 4L, n_each = 3L),
         summarise = e$phase18_summarise_animal_mu_slope_fit,
         rows = 5L, name = 'slope'),
    list(dgp = e$phase18_dgp_animal_relmat_q2,
         args = list(n_level = 4L, n_per_level = 3L),
         summarise = e$phase18_summarise_animal_relmat_q2_fit,
         rows = 10L, name = 'q2'),
    list(dgp = e$phase18_dgp_animal_relmat_q4,
         args = list(n_level = 4L, n_per_level = 3L),
         summarise = e$phase18_summarise_animal_relmat_q4_fit,
         rows = 19L, name = 'q4')
  )
}

wave15b_mock <- function(truth) {
  slope <- identical(truth[['surface']], 'animal_mu_slope')
  sd <- if (slope) truth[['sd']] else truth[['sd_struct']]
  cor <- if (slope) numeric() else if (length(sd) == 2L) c(pair = 0.35) else
    stats::setNames(c(0.35, 0.12, -0.08, 0.10, 0.18, 0.30), paste0('c', 1:6))
  structure(list(
    coefficients = c('(Intercept)' = 0.25, x = 0.45, z = 0.12),
    sdpars = list(mu = sd), corpars = list(animal = cor, relmat = cor),
    opt = list(convergence = 0L), sdr = list(pdHess = TRUE),
    residuals = rep(0, 12L), rho = -0.1,
    se = c(0.1, 0.2)
  ), class = 'wave15b_mock')
}

wave15b_install_mock_helpers <- function(e) {
  e$rho12 <- function(fit) fit[['rho']]
  e$summary <- function(object, ...) {
    if (!inherits(object, 'wave15b_mock')) return(base::summary(object, ...))
    list(coefficients = data.frame(
      std_error = rep(object[['se']], 2L),
      row.names = c('mu:(Intercept)', 'mu:x', 'mu1:(Intercept)', 'mu1:x')
    ))
  }
}

test_that('wave15b scalar counts, seeds and simulation metadata are guarded', {
  e <- wave15b_sim_env()
  for (case in wave15b_cases(e)) {
    for (nm in names(case$args)) wave15b_bad_call(case$dgp, case$args, nm, wave15b_bad_counts)
    wave15b_bad_call(case$dgp, case$args, 'seed', wave15b_bad_seeds)
    wave15b_bad_call(case$dgp, case$args, 'cell_id',
                     list(NULL, '', '  ', 1, TRUE, character(), c('a', 'b'), matrix('a')))
    wave15b_bad_call(case$dgp, case$args, 'replicate',
                     list(NULL, NaN, Inf, 0, -1, 1.5, TRUE, '1', 1:2, matrix(1)))
    args <- c(case$args, list(seed = 104L, cell_id = 'test', replicate = 2L))
    dat <- do.call(case$dgp, args)
    expect_identical(dat, do.call(case$dgp, args))
    expect_equal(nrow(dat), 12L)
    expect_true(all(dat[['cell_id']] == 'test'))
    expect_true(all(dat[['replicate']] == 2L))
    expect_true(is.list(attr(dat, 'truth', exact = TRUE)))
  }
})

test_that('wave15b slope grids, cell data and pedigree labels are validated', {
  e <- wave15b_sim_env()
  grid <- e$phase18_animal_mu_slope_conditions
  dgp <- e$phase18_dgp_animal_mu_slope
  expect_equal(nrow(grid()), 4L)
  expect_equal(nrow(grid(n_id = c(3L, 4L), n_each = 2L)), 2L)
  for (nm in c('n_id', 'n_each')) {
    wave15b_bad_call(grid, list(), nm, list(numeric(), TRUE, 1.5, NA_real_, Inf, '5', 1))
  }
  for (nm in c('sigma', 'sd_intercept', 'sd_slope')) {
    wave15b_bad_call(grid, list(), nm, list(0, -1, TRUE, Inf, NaN, numeric()))
  }
  for (nm in c('beta_mu_intercept', 'beta_mu_x')) {
    wave15b_bad_call(grid, list(), nm, list(NA_real_, Inf, TRUE, 'bad', numeric()))
  }
  expect_error(grid(beta_mu_x = 1:3))
  expect_error(dgp(2L, 2L), 'n_id')
  expect_error(dgp(3L, 1L), 'n_each')
  args <- list(n_id = 4L, n_each = 3L)
  wave15b_bad_call(dgp, args, 'sigma', c(wave15b_bad_numbers, list(0, -1)))
  for (nm in c('beta_mu', 'sd')) {
    wave15b_bad_call(dgp, args, nm, list(NULL, 1, 1:3, c(1, Inf), c(1, NA_real_),
                                          c(TRUE, FALSE), c('a', 'b'), matrix(1:2)))
  }
  expect_error(dgp(4, 3, sd = c(0, 1)), 'sd')
  expect_error(dgp(4, 3, sd = c(1, -1)), 'sd')
  cell <- grid(4L, 3L)
  cell_dgp <- e$phase18_dgp_animal_mu_slope_cell
  expect_identical(cell_dgp(cell, 11L, 'a', 1L),
                   dgp(4L, 3L, seed = 11L, cell_id = 'a', replicate = 1L))
  for (bad in list(NULL, list(), cell[0L, , drop = FALSE], rbind(cell, cell),
                   cell[, -1L, drop = FALSE])) {
    expect_error(cell_dgp(bad, 1L, 'a', 1L))
  }
  for (nm in names(cell)) {
    bad <- cell
    bad[[nm]] <- TRUE
    expect_error(cell_dgp(bad, 1L, 'a', 1L))
  }
  bad <- cell
  bad[['beta_mu_x']] <- I(list(1:2))
  expect_error(cell_dgp(bad, 1L, 'a', 1L))
  for (ped in list(e$phase18_animal_mu_slope_pedigree,
                   e$phase18_animal_relmat_q2_pedigree,
                   e$phase18_animal_relmat_q4_pedigree)) {
    for (bad in list(NULL, 'a', c('a', 'a', 'b'), c('a', '', 'b'),
                     c('a', NA_character_, 'b'), c('a', ' ', 'b'),
                     c(1, 2, Inf), matrix(1:3), list('a', 'b', 'c'))) {
      expect_error(ped(bad), 'id_levels')
    }
    expect_named(ped(c('a', 'b', 'c')), c('id', 'dam', 'sire'))
  }
  expect_error(e$phase18_animal_mu_slope_pedigree(c('a', 'b')))
})

test_that('wave15b relmat mode, decay, coefficient and correlation guards work', {
  e <- wave15b_sim_env()
  args <- list(n_level = 4L, n_per_level = 3L)
  for (case in wave15b_cases(e)[2:3]) {
    dgp <- case$dgp
    wave15b_bad_call(dgp, args, 'surface',
                     list(NULL, '', 'a', 'bad', NA_character_, TRUE, c('animal', 'relmat')))
    wave15b_bad_call(dgp, args, 'matrix_argument',
                     list(NULL, '', 'p', 'bad', NA_character_, TRUE, c('precision', 'covariance')))
    expect_error(dgp(4, 3, 'relmat', 'pedigree'), 'pedigree')
    expect_error(dgp(1, 3, 'animal', 'pedigree'), 'n_level')
    wave15b_bad_call(dgp, args, 'matrix_decay', c(wave15b_bad_numbers, list(-0.1, 1, 2)))
    wave15b_bad_call(dgp, args, 'rho12', c(wave15b_bad_numbers, list(-1, 1, 2)))
    for (nm in c('beta_mu1', 'beta_mu2')) {
      wave15b_bad_call(dgp, args, nm, list(1, 1:3, c(1, Inf), c(1, NaN),
                                            c(TRUE, FALSE), matrix(1:2)))
    }
    for (mode in c('precision', 'covariance', 'pedigree')) {
      dat <- dgp(4L, 3L, matrix_argument = mode, seed = 42L)
      truth <- attr(dat, 'truth', exact = TRUE)
      expect_identical(truth[['matrix_argument']], mode)
      expect_equal(truth[['Q']], solve(truth[['K']]), tolerance = 1e-10)
      expect_equal(dat[['residual_covariance']],
                   dat[['rho12']] * dat[['sigma1']] * dat[['sigma2']])
    }
    expect_identical(attr(dgp(4, 3, 'relmat', 'covariance', seed = 12L), 'truth')$structured_surface,
                     'relmat')
  }
  q2 <- e$phase18_dgp_animal_relmat_q2
  for (nm in c('sd_struct', 'sigma')) {
    wave15b_bad_call(q2, args, nm, list(1, c(0, 1), c(-1, 1), c(Inf, 1),
                                       c(NaN, 1), matrix(1:2), c(TRUE, FALSE)))
  }
  wave15b_bad_call(q2, args, 'rho_struct', c(wave15b_bad_numbers, list(-1, 1, 2)))
  q4 <- e$phase18_dgp_animal_relmat_q4
  wave15b_bad_call(q4, args, 'matrix_jitter', c(wave15b_bad_numbers, list(-0.1)))
  wave15b_bad_call(q4, args, 'sd_struct', list(1:3, c(0, 1, 1, 1), c(-1, 1, 1, 1),
                                              c(Inf, 1, 1, 1), matrix(1:4), rep(TRUE, 4)))
  for (nm in c('beta_sigma1', 'beta_sigma2')) {
    wave15b_bad_call(q4, args, nm, list(1, 1:3, c(1, Inf), c(1, NA_real_), matrix(1:2)))
  }
  expect_equal(nrow(q4(4, 3, matrix_jitter = 0, matrix_decay = 0, seed = 2L)), 12L)
})

test_that('wave15b condition grids reject invalid entries before coercion', {
  e <- wave15b_sim_env()
  for (grid in list(e$phase18_animal_relmat_q2_conditions,
                    e$phase18_animal_relmat_q4_conditions)) {
    expect_equal(nrow(grid()), 5L)
    expect_equal(nrow(grid(matrix_argument = 'precision', n_level = c(3, 4))), 4L)
    expect_error(grid(structured_surface = 'relmat', matrix_argument = 'pedigree'))
    expect_error(grid(structured_surface = c('animal', 'bad')))
    expect_error(grid(matrix_argument = c('precision', NA_character_)))
    expect_error(grid(structured_surface = character()))
    expect_error(grid(matrix_argument = TRUE))
    expect_error(grid(n_level = 1L, matrix_argument = 'pedigree'))
    for (nm in c('n_level', 'n_per_level')) {
      wave15b_bad_call(grid, list(), nm, list(c(3, 1.5), numeric(), TRUE, Inf, NA_real_, 0, '4'))
    }
    wave15b_bad_call(grid, list(), 'matrix_decay', list(-0.1, 1, Inf, TRUE, c(0.2, NA_real_)))
    wave15b_bad_call(grid, list(), 'rho12', list(-1, 1, Inf, TRUE, c(0.2, NA_real_)))
    for (nm in grep('^beta_', names(formals(grid)), value = TRUE)) {
      wave15b_bad_call(grid, list(), nm, list(Inf, NA_real_, TRUE, 'bad', numeric()))
    }
    for (nm in grep('^sd_|^sigma[12]$', names(formals(grid)), value = TRUE)) {
      wave15b_bad_call(grid, list(), nm, list(0, -1, Inf, TRUE, c(0.1, NA_real_)))
    }
  }
  expect_error(e$phase18_animal_relmat_q2_conditions(rho_struct = 1))
  expect_error(e$phase18_animal_relmat_q4_conditions(matrix_jitter = -1))
  expect_error(e$phase18_animal_relmat_q4_conditions(matrix_jitter = Inf))
  expect_error(e$phase18_animal_relmat_q4_conditions(cor_mu1_mu2 = 0.95,
      cor_mu1_sigma1 = 0.95, cor_mu2_sigma1 = -0.95), 'positive definite')
})

test_that('wave15b q4 correlation matrices require finite symmetric positive definite input', {
  e <- wave15b_sim_env()
  make <- e$phase18_animal_relmat_q4_cor_matrix
  validate <- e$phase18_animal_relmat_q4_validate_cor
  for (nm in names(formals(make))) {
    wave15b_bad_call(make, list(), nm, c(wave15b_bad_numbers, list(-1, 1, 1.1)))
    wave15b_bad_call(e$phase18_animal_relmat_q4_conditions, list(), nm,
                     list(-1, 1, Inf, TRUE, NA_real_))
  }
  good <- make()
  expect_identical(validate(good), good)
  expect_identical(validate(good[4:1, 4:1]), good)
  expect_equal(length(e$phase18_animal_relmat_q4_cor_vector(good)), 6L)
  bad <- list(NULL, 1:16, diag(3), matrix(TRUE, 4, 4), as.data.frame(good))
  for (value in c(NA_real_, NaN, Inf)) {
    x <- good
    x[1, 2] <- value
    bad <- c(bad, list(x))
  }
  x <- good
  x[1, 2] <- 0.8
  bad <- c(bad, list(x))
  x <- good
  x[1, 1] <- 2
  bad <- c(bad, list(x))
  x <- good
  x[1, 2] <- x[2, 1] <- 1
  bad <- c(bad, list(x))
  x <- matrix(-0.5, 4, 4)
  diag(x) <- 1
  bad <- c(bad, list(x))
  for (x in bad) {
    expect_error(validate(x), 'cor_struct')
    expect_error(e$phase18_dgp_animal_relmat_q4(4, 3, cor_struct = x), 'cor_struct')
  }
})

test_that('wave15b failed fits retain the complete parameter schema and clean missing values', {
  e <- wave15b_sim_env()
  for (case in wave15b_cases(e)) {
    dat <- do.call(case$dgp, c(case$args, list(seed = 555L)))
    truth <- attr(dat, 'truth', exact = TRUE)
    for (fit in list(NULL, structure('failed', class = 'try-error'), simpleError('bad fit'),
                     FALSE, 'failed', 12, data.frame(x = 1), list(),
                     list(failed = TRUE), list(status = 'failed'),
                     list(sdpars = 1, corpars = TRUE, opt = 'bad', sdr = 'bad'))) {
      out <- case$summarise(fit, truth, cell_id = 'failed', replicate = 1L,
                            elapsed = 0, warnings = c('first', 'second'))
      expect_equal(nrow(out), case$rows)
      expect_true(all(is.finite(out[['truth']])))
      expect_true(all(is.na(out[['estimate']])))
      expect_true(all(is.na(out[['std.error']])))
      expect_true(all(is.na(out[['error']])))
      expect_type(out[['estimate']], 'double')
      expect_type(out[['pdHess']], 'logical')
      expect_false(any(out[['pdHess']]))
      expect_false(any(out[['converged']]))
      expect_true(all(out[['warning_count']] == 2L))
      expect_true(all(out[['warnings']] == 'first | second'))
      expect_equal(length(unique(out[['parameter']])), case$rows)
    }
    expect_identical(case$summarise(NULL, dat), case$summarise(NULL, truth))
  }
})

test_that('wave15b partial mocks retain finite estimates and handle Hessian and SE failures', {
  e <- wave15b_sim_env()
  wave15b_install_mock_helpers(e)
  for (case in wave15b_cases(e)) {
    dat <- do.call(case$dgp, c(case$args, list(seed = 25L)))
    truth <- attr(dat, 'truth', exact = TRUE)
    fit <- wave15b_mock(truth)
    out <- case$summarise(fit, truth)
    expect_equal(nrow(out), case$rows)
    expect_true(all(out[['converged']]))
    expect_true(all(out[['pdHess']]))
    expect_equal(out[['estimate']][1:2], c(0.25, 0.45))
    expect_equal(out[['std.error']][1:2], c(0.1, 0.2))
    expect_equal(out[['error']][1:2], out[['estimate']][1:2] - out[['truth']][1:2])
    for (sdr in list(NULL, list(), list(pdHess = NULL), list(pdHess = NA),
                     list(pdHess = c(TRUE, FALSE)), list(pdHess = FALSE))) {
      fit['sdr'] <- list(sdr)
      partial <- case$summarise(fit, dat)
      expect_false(any(partial[['pdHess']]))
      expect_false(anyNA(partial[['pdHess']]))
      expect_equal(partial[['estimate']], out[['estimate']])
    }
    fit[['coefficients']][1:2] <- c(Inf, NaN)
    fit[['se']] <- c(-Inf, NaN)
    fit[['sdpars']][['mu']][1L] <- Inf
    fit[['rho']] <- -Inf
    if (case$name != 'slope') fit[['corpars']][['animal']][1L] <- NaN
    dirty <- case$summarise(fit, truth)
    for (nm in c('estimate', 'std.error', 'error')) {
      x <- dirty[[nm]]
      expect_false(any(is.infinite(x) | is.nan(x)))
      expect_true(all(is.na(x[1:2])))
    }
    fit[['sdpars']] <- NULL
    fit[['corpars']] <- NULL
    fit[['opt']] <- NULL
    partial <- case$summarise(fit, truth)
    expect_equal(nrow(partial), case$rows)
    expect_false(any(partial[['converged']]))
  }
})

test_that('wave15b summariser truth and metadata validation fails before extraction', {
  e <- wave15b_sim_env()
  for (case in wave15b_cases(e)) {
    dat <- do.call(case$dgp, c(case$args, list(seed = 37L)))
    truth <- attr(dat, 'truth', exact = TRUE)
    fun <- case$summarise
    for (bad in list(NULL, FALSE, 'bad', list(), data.frame(x = 1),
                     list(surface = 'other'), list(surface = truth[['surface']]))) {
      expect_error(fun(NULL, bad))
    }
    fields <- if (case$name == 'slope') c('beta_mu', 'sd', 'sigma') else
      c('beta_mu1', 'beta_mu2', 'sd_struct', 'rho12', 'structured_surface', 'matrix_argument')
    if (case$name == 'q2') fields <- c(fields, 'sigma', 'rho_struct')
    if (case$name == 'q4') fields <- c(fields, 'beta_sigma1', 'beta_sigma2', 'cor_struct')
    for (nm in fields) {
      bad <- truth
      bad[[nm]] <- NULL
      expect_error(fun(NULL, bad))
      bad <- truth
      bad[[nm]] <- Inf
      expect_error(fun(NULL, bad))
    }
    sd_name <- if (case$name == 'slope') 'sd' else 'sd_struct'
    bad <- truth
    bad[[sd_name]][1L] <- 0
    expect_error(fun(NULL, bad))
    beta_name <- if (case$name == 'slope') 'beta_mu' else 'beta_mu1'
    bad <- truth
    bad[[beta_name]] <- unname(bad[[beta_name]])
    expect_error(fun(NULL, bad))
    bad <- truth
    bad[[beta_name]][1L] <- NaN
    expect_error(fun(NULL, bad))
    args <- list(fit = NULL, truth = truth)
    wave15b_bad_call(fun, args, 'cell_id', list('', ' ', TRUE, 1, c('a', 'b'), NULL))
    wave15b_bad_call(fun, args, 'replicate', list(0, -1, 1.1, TRUE, '1', Inf, NaN, 1:2))
    wave15b_bad_call(fun, args, 'elapsed', list(-1, TRUE, '1', Inf, NaN, 1:2, NULL))
    wave15b_bad_call(fun, args, 'warnings', list(TRUE, 1, NA_character_, list('bad'), matrix('bad')))
    if (case$name != 'slope') {
      bad <- truth
      bad[['structured_surface']] <- 'relmat'
      bad[['matrix_argument']] <- 'pedigree'
      expect_error(fun(NULL, bad))
      bad <- truth
      bad[['rho12']] <- 1
      expect_error(fun(NULL, bad))
      wave15b_bad_call(fun, args, 'profile_level', c(wave15b_bad_numbers, list(0, 1, -1)))
      wave15b_bad_call(fun, args, 'profile_parameters',
                       list(NULL, TRUE, 1, '', ' ', NA_character_, matrix('rho12')))
      wave15b_bad_call(fun, args, 'profile_args',
                       list(NULL, TRUE, 1, list(1), list(ystep = NA_real_),
                            list(ystep = 0), list(ystep = Inf), list(ystep = TRUE)))
    }
  }
})

test_that('wave15b profile maps and derived profiles tolerate absent fit components', {
  e <- wave15b_sim_env()
  for (map in list(e$phase18_animal_relmat_q2_profile_parameter_map,
                   e$phase18_animal_relmat_q4_profile_parameter_map)) {
    expect_length(map(NULL, 'animal'), 0L)
    expect_equal(unname(map(NULL, 'animal', 'rho12')), 'rho12')
    expect_length(map(list(), 'relmat', 'relmat:sd1'), 0L)
    expect_error(map(NULL, NA_character_))
    expect_error(map(NULL, c('animal', 'relmat')))
    expect_error(map(NULL, 'animal', NA_character_))
    expect_error(map(NULL, 'animal', ''))
  }
  fit <- list(sdpars = list(mu = c(a = 0.1, b = 0.2)),
              corpars = list(animal = c(pair = 0.3)))
  expect_equal(e$phase18_animal_relmat_q2_profile_parameter_map(
    fit, 'animal', c('animal:sd1', 'animal:cor', 'rho12')),
    c('animal:sd1' = 'sd:mu:a', 'animal:cor' = 'cor:animal:pair', rho12 = 'rho12'))
  expect_equal(e$phase18_animal_relmat_q4_profile_parameter_map(
    fit, 'animal', 'animal:sd_mu1'), c('animal:sd_mu1' = 'sd:mu:a'))
  dat <- e$phase18_dgp_animal_relmat_q4(4L, 3L, seed = 123L)
  out <- e$phase18_summarise_animal_relmat_q4_fit(
    NULL, dat, profile_parameters = c('animal:cor_mu1_mu2', 'rho12'))
  row <- out[['parameter']] == 'animal:cor_mu1_mu2'
  expect_identical(out[['profile.status']][row], 'derived_interval_unavailable')
  expect_error(e$phase18_animal_relmat_q4_mark_derived_profiles(NULL, 'animal', 'rho12'))
  for (se in list(e$phase18_animal_mu_slope_std_error,
                  e$phase18_animal_relmat_q2_fixed_effect_se,
                  e$phase18_animal_relmat_q4_fixed_effect_se)) {
    expect_error(se(NULL, NA_character_))
    expect_error(se(NULL, ''))
    expect_identical(se(NULL, 'a'), c(a = NA_real_))
  }
})

test_that('wave15b non-finite profile endpoints are cleaned without changing finite endpoints', {
  e <- wave15b_sim_env()
  e$phase18_profile_interval_columns <- function(out, fit, parameters, conf.level,
                                                 interval_scale, profile_args) {
    out[['profile.lower']] <- rep(Inf, nrow(out))
    out[['profile.upper']] <- rep(NaN, nrow(out))
    out[['profile.lower']][1L] <- 0
    out[['profile.upper']][1L] <- 1
    out
  }
  for (case in wave15b_cases(e)[2:3]) {
    dat <- do.call(case$dgp, c(case$args, list(seed = 77L)))
    out <- case$summarise(NULL, dat)
    expect_identical(out[['profile.lower']][1L], 0)
    expect_identical(out[['profile.upper']][1L], 1)
    expect_true(all(is.na(out[['profile.lower']][-1L])))
    expect_true(all(is.na(out[['profile.upper']][-1L])))
    expect_false(any(is.nan(out[['profile.upper']])))
  }
})
