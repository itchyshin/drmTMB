# ChickWeight reproduction of issue 1457: `Gamma()` and `student()` refused a
# correlated `(1 + time | chick)` block.

chickweight_1457_data <- function() {
  cw <- as.data.frame(datasets::ChickWeight)
  data.frame(
    weight = cw$weight,
    time = cw$Time / 10,
    diet = factor(paste0("d", cw$Diet)),
    chick = factor(paste0("c", as.character(cw$Chick)))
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
