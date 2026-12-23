# Issue #2063: simulate(nsim > 1) on one-row data returns a 1 x nsim data frame.

test_that("native simulate() keeps one column per simulation for one-row data", {
  one_row <- list(
    gaussian = list(y = 3, family = stats::gaussian()),
    student = list(y = 3, family = student()),
    lognormal = list(y = 3, family = lognormal()),
    gamma = list(y = 3, family = stats::Gamma(link = "log")),
    beta = list(y = 0.4, family = beta_family()),
    poisson = list(y = 3, family = stats::poisson()),
    nbinom2 = list(y = 3, family = nbinom2())
  )
  for (name in names(one_row)) {
    case <- one_row[[name]]
    fit <- suppressWarnings(drmTMB(
      bf(y ~ 1), family = case$family, data = data.frame(y = case$y),
      control = drm_control(se = FALSE)
    ))
    sims <- suppressWarnings(simulate(fit, nsim = 3, seed = 1))
    expect_s3_class(sims, "data.frame")
    expect_identical(dim(sims), c(1L, 3L), info = name)
    expect_named(sims, c("sim_1", "sim_2", "sim_3"))
    expect_identical(
      dim(suppressWarnings(simulate(fit, nsim = 1, seed = 1))), c(1L, 1L),
      info = name
    )
  }
})

test_that("one-row draws match the same random numbers drawn directly", {
  fit <- suppressWarnings(drmTMB(
    bf(y ~ 1), family = stats::poisson(), data = data.frame(y = 3)
  ))
  sims <- simulate(fit, nsim = 4, seed = 11)
  set.seed(11)
  expect_equal(
    unname(unlist(sims)),
    stats::rpois(4, lambda = unname(predict(fit, dpar = "mu")))
  )
})

# Constructed Julia-engine fits: these do not call Julia.
one_row_julia_fit <- function(model_type, family, formula) {
  structure(
    list(
      formula = formula,
      data = data.frame(y = 1, x = 0.5, id = factor("a1"), z = 0.2),
      coefficients = list(
        mu = c(`(Intercept)` = 0.2, x = 0.15),
        sigma = c(`(Intercept)` = log(0.4)),
        sd = c(`(Intercept)` = log(0.42), z = 0.35)
      ),
      family = family,
      model = list(model_type = model_type, trials = 1),
      sd_regression_offsets = numeric()
    ),
    class = "drmTMB_julia"
  )
}

test_that("Julia Gamma and NB2 animal routes return 1 x nsim for one-row data", {
  A <- matrix(1, 1L, 1L, dimnames = list("a1", "a1"))
  form <- bf(
    y ~ x + animal(1 | id, A = A),
    sigma ~ 1,
    sd(id, level = "animal") ~ z
  )
  parsed <- parse_sd_lhs(Filter(
    function(entry) !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs),
    form$entries
  )[[1L]]$lhs)

  gamma_fit <- one_row_julia_fit("gamma", stats::Gamma(link = "log"), form)
  gamma_sims <- drm_julia_simulate_gamma_animal_sd(
    gamma_fit,
    spec = list(
      groups = "a1", group_index = 1L, covariance = A,
      components = list(list(target = parsed, loading = 1))
    ),
    nsim = 3L, seed = 1L, marginal = TRUE
  )
  expect_identical(dim(gamma_sims), c(1L, 3L))
  expect_named(gamma_sims, c("sim_1", "sim_2", "sim_3"))

  nb2_fit <- one_row_julia_fit("nbinom2", nbinom2(), form)
  nb2_sims <- drm_julia_simulate_nbinom2_animal_sd_slope(
    nb2_fit,
    spec = list(
      groups = "a1", group_index = 1L, covariance = A, loading = 1,
      target = parsed
    ),
    nsim = 3L, seed = 1L, marginal = TRUE
  )
  expect_identical(dim(nb2_sims), c(1L, 3L))
  expect_named(nb2_sims, c("sim_1", "sim_2", "sim_3"))
})

test_that("the Julia Binomial SD route returns 1 x nsim for one-row data", {
  form <- bf(y ~ x + (1 | id), sd(id) ~ z)
  parsed <- parse_sd_lhs(Filter(
    function(entry) !is.null(entry$lhs) && is_random_scale_lhs(entry$lhs),
    form$entries
  )[[1L]]$lhs)
  fit <- one_row_julia_fit("binomial", stats::binomial(), form)
  local_mocked_bindings(
    drm_julia_binomial_sd_simulation_spec = function(object) {
      list(components = list(list(group = "id", target = parsed)))
    }
  )
  sims <- simulate(fit, nsim = 3L, seed = 1L)
  expect_identical(dim(sims), c(1L, 3L))
  expect_named(sims, c("sim_1", "sim_2", "sim_3"))
})
