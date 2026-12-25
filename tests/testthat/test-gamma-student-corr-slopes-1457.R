chickweight_1457_data <- function() {
  cw <- as.data.frame(datasets::ChickWeight)
  data.frame(
    weight = cw$weight,
    time = cw$Time / 10,
    diet = factor(paste0("d", cw$Diet)),
    chick = factor(paste0("c", as.character(cw$Chick)))
  )
}

gamma_student_q2_data <- function(
  family = c("gamma", "student"),
  n_group = 48L,
  n_each = 12L,
  sd_intercept = 0.55,
  sd_slope = 0.35,
  rho = 0.40,
  seed = 20261225L
) {
  family <- match.arg(family)
  set.seed(seed)
  id <- factor(rep(seq_len(n_group), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  z_intercept <- stats::rnorm(n_group)
  z_slope <- stats::rnorm(n_group)
  u_intercept <- sd_intercept * z_intercept
  u_slope <- sd_slope * (rho * z_intercept + sqrt(1 - rho^2) * z_slope)
  eta <- 0.20 + 0.55 * x + u_intercept[id] + u_slope[id] * x
  y <- if (identical(family, "gamma")) {
    mu <- exp(eta)
    sigma <- 0.35
    stats::rgamma(n, shape = 1 / sigma^2, scale = mu * sigma^2)
  } else {
    eta + stats::rt(n, df = 6) * 0.45
  }
  list(
    data = data.frame(y = y, x = x, id = id),
    truth = c(`(Intercept)` = sd_intercept, x = sd_slope, rho = rho)
  )
}

test_that("Gamma and Student admit the ChickWeight correlated slope from issue 1457", {
  d <- chickweight_1457_data()
  gamma_fit <- drmTMB(
    bf(weight ~ time * diet + (1 + time | chick), sigma ~ diet),
    family = stats::Gamma(link = "log"),
    data = d
  )
  student_fit <- drmTMB(
    bf(weight ~ time + diet + (1 + time | chick), sigma ~ time + diet),
    family = student(),
    data = d
  )
  expect_equal(gamma_fit$opt$convergence, 0L)
  expect_equal(student_fit$opt$convergence, 0L)
  expect_equal(gamma_fit$model$random$mu$n_terms, 2L)
  expect_equal(gamma_fit$model$random$mu$n_cors, 1L)
  expect_equal(student_fit$model$random$mu$n_terms, 2L)
  expect_equal(student_fit$model$random$mu$n_cors, 1L)
  expect_named(gamma_fit$corpars$mu, "cor((Intercept),time | chick)")
  expect_named(student_fit$corpars$mu, "cor((Intercept),time | chick)")
  expect_true(is.finite(as.numeric(logLik(gamma_fit))))
  expect_true(is.finite(as.numeric(logLik(student_fit))))

  gamma_indep <- drmTMB(
    bf(weight ~ time * diet + (1 | chick) + (0 + time | chick), sigma ~ diet),
    family = stats::Gamma(link = "log"),
    data = d
  )
  expect_gt(as.numeric(logLik(gamma_fit)), as.numeric(logLik(gamma_indep)))
})

test_that("Gamma q2 parser reports the design-17 correlation map", {
  sim <- gamma_student_q2_data("gamma", n_group = 12L, n_each = 8L, seed = 20261226L)
  fit <- drmTMB(
    bf(y ~ x + (1 + x | id), sigma ~ 1),
    family = stats::Gamma(link = "log"),
    data = sim$data,
    control = drm_control(se = FALSE)
  )
  expect_equal(fit$model$random$mu$n_terms, 2L)
  expect_equal(fit$model$random$mu$n_cors, 1L)
  expect_named(fit$corpars$mu, "cor((Intercept),x | id)")
  raw_par <- selected_tmb_par_list(fit)
  expect_equal(
    unname(fit$corpars$mu),
    0.99999999 * tanh(unname(raw_par$eta_cor_mu)),
    tolerance = 1e-12
  )
  report <- fit$obj$report()
  expect_true(all(c("eta_cor_mu", "rho_mu_re") %in% names(report)))
  expect_false("logsech_mu_re" %in% names(report))
})

test_that("Student q2 parser reports the design-17 correlation map", {
  sim <- gamma_student_q2_data("student", n_group = 12L, n_each = 8L, seed = 20261227L)
  fit <- drmTMB(
    bf(y ~ x + (1 + x | id), sigma ~ 1, nu ~ 1),
    family = student(),
    data = sim$data,
    control = drm_control(se = FALSE)
  )
  expect_equal(fit$model$random$mu$n_terms, 2L)
  expect_equal(fit$model$random$mu$n_cors, 1L)
  expect_named(fit$corpars$mu, "cor((Intercept),x | id)")
  raw_par <- selected_tmb_par_list(fit)
  expect_equal(
    unname(fit$corpars$mu),
    0.99999999 * tanh(unname(raw_par$eta_cor_mu)),
    tolerance = 1e-12
  )
  report <- fit$obj$report()
  expect_true(all(c("eta_cor_mu", "rho_mu_re") %in% names(report)))
  expect_false("logsech_mu_re" %in% names(report))
})

test_that("Gamma q2 ML recovers a correlated random intercept and slope", {
  sim <- gamma_student_q2_data("gamma", seed = 20261225L)
  fit <- drmTMB(
    bf(y ~ x + (1 + x | id), sigma ~ 1),
    family = stats::Gamma(link = "log"),
    data = sim$data
  )
  expect_equal(fit$opt$convergence, 0L)
  expect_equal(
    names(fit$sdpars$mu),
    c("(1 + x | id):(Intercept)", "(1 + x | id):x")
  )
  sd0 <- unname(fit$sdpars$mu[["(1 + x | id):(Intercept)"]])
  sd1 <- unname(fit$sdpars$mu[["(1 + x | id):x"]])
  rho_re <- unname(fit$corpars$mu[["cor((Intercept),x | id)"]])
  expect_lt(abs(sd0 - sim$truth[["(Intercept)"]]), 0.30)
  expect_lt(abs(sd1 - sim$truth[["x"]]), 0.30)
  expect_lt(abs(rho_re - sim$truth[["rho"]]), 0.30)
})

test_that("Student q2 ML recovers a correlated random intercept and slope", {
  sim <- gamma_student_q2_data("student", seed = 20261228L)
  fit <- drmTMB(
    bf(y ~ x + (1 + x | id), sigma ~ 1, nu ~ 1),
    family = student(),
    data = sim$data
  )
  expect_equal(fit$opt$convergence, 0L)
  expect_equal(
    names(fit$sdpars$mu),
    c("(1 + x | id):(Intercept)", "(1 + x | id):x")
  )
  sd0 <- unname(fit$sdpars$mu[["(1 + x | id):(Intercept)"]])
  sd1 <- unname(fit$sdpars$mu[["(1 + x | id):x"]])
  rho_re <- unname(fit$corpars$mu[["cor((Intercept),x | id)"]])
  expect_lt(abs(sd0 - sim$truth[["(Intercept)"]]), 0.30)
  expect_lt(abs(sd1 - sim$truth[["x"]]), 0.30)
  expect_lt(abs(rho_re - sim$truth[["rho"]]), 0.30)
})

test_that("Gamma and Student q2 rejection matrix stays closed", {
  gamma_sim <- gamma_student_q2_data("gamma", n_group = 10L, n_each = 8L, seed = 20261229L)
  student_sim <- gamma_student_q2_data("student", n_group = 10L, n_each = 8L, seed = 20261230L)
  gamma_q2 <- bf(y ~ x + (1 + x | id), sigma ~ 1)
  student_q2 <- bf(y ~ x + (1 + x | id), sigma ~ 1, nu ~ 1)

  expect_error(
    drmTMB(
      bf(y ~ x + (1 + x | p | id), sigma ~ 1),
      family = stats::Gamma(link = "log"),
      data = gamma_sim$data
    ),
    "Only independent"
  )
  expect_error(
    drmTMB(
      bf(y ~ x + (1 | id) + (1 + x | id), sigma ~ 1),
      family = stats::Gamma(link = "log"),
      data = gamma_sim$data
    ),
    "Only independent"
  )
  expect_error(
    drmTMB(
      bf(y ~ x + (1 + x | p | id), sigma ~ 1, nu ~ 1),
      family = student(),
      data = student_sim$data
    ),
    "Only independent"
  )
  expect_error(
    drmTMB(
      bf(y ~ x + (1 | id) + (1 + x | id), sigma ~ 1, nu ~ 1),
      family = student(),
      data = student_sim$data
    ),
    "Only independent"
  )

  gamma_missing <- gamma_sim$data
  gamma_missing$y[[1L]] <- NA_real_
  expect_error(
    drmTMB(
      gamma_q2,
      family = stats::Gamma(link = "log"),
      data = gamma_missing,
      missing = miss_control(response = "include")
    ),
    "missing-response integration",
    fixed = TRUE
  )
  student_missing <- student_sim$data
  student_missing$y[[1L]] <- NA_real_
  expect_error(
    drmTMB(
      student_q2,
      family = student(),
      data = student_missing,
      missing = miss_control(response = "include")
    ),
    "missing-response integration",
    fixed = TRUE
  )

  gamma_const <- gamma_sim$data
  gamma_const$x <- as.numeric(gamma_const$id)
  expect_error(
    drmTMB(gamma_q2, family = stats::Gamma(link = "log"), data = gamma_const),
    "need within-group variation in the slope predictor",
    fixed = TRUE
  )
  student_const <- student_sim$data
  student_const$x <- as.numeric(student_const$id)
  expect_error(
    drmTMB(student_q2, family = student(), data = student_const),
    "need within-group variation in the slope predictor",
    fixed = TRUE
  )
})
