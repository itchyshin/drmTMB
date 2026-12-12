# Reference fits from origin/main at 8d950ba76517d6edf189fdf96404626fcf546e21.
test_that("modeled random-effect SD fits match main's TMB results", {
  fixture <- tmb_data_sd_fixture()
  reference <- readRDS(test_path("tmb-data-sd-main.rds"))
  expect_identical(names(fixture$cases), names(reference))

  for (family in names(fixture$cases)) {
    case <- fixture$cases[[family]]
    core <- capture_tmb_data_core(
      list(formula = case[[1L]], family = case[[2L]], model_type = family),
      fixture$data
    )
    # TMB indexes this design with zero-based group rows. A bad design must
    # fail here before native code can index a dummy matrix out of bounds.
    valid_sd <- identical(core$has_sd_mu_model, 1L) &&
      identical(dim(core$X_sd_mu), c(nlevels(fixture$data$group), 2L)) &&
      all(core$mu_re_sd_row >= 0L & core$mu_re_sd_row < nrow(core$X_sd_mu))
    expect_true(valid_sd, info = family)
    if (valid_sd) {
      fit <- drmTMB(case[[1L]], data = fixture$data, family = case[[2L]])
      values <- tmb_data_sd_summary(fit)
      expect_equal(values$logLik, reference[[family]]$logLik,
                   tolerance = 1e-6, info = family)
      expect_equal(values$fixed, reference[[family]]$fixed,
                   tolerance = 1e-5, info = family)
      expect_equal(values$log_sd, reference[[family]]$log_sd,
                   tolerance = 1e-5, info = family)
    }
  }
})
