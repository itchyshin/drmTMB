# Pure stored-prediction checks for the versioned ordinary Gaussian component
# payload. These tests never start Julia or fit a model.

conditional_component_fit <- function(rhs, data, mu, payload) {
  structure(
    list(
      formula = list(entries = list(
        list(dpar = "mu", rhs = rhs, structured = list()),
        list(dpar = "sigma", rhs = quote(1), structured = list())
      )),
      family = stats::gaussian(),
      model = list(model_type = "gaussian"),
      data = data,
      coefficients = list(
        mu = mu,
        sigma = c("(Intercept)" = -0.2)
      ),
      conditional_re = payload,
      engine = "julia"
    ),
    class = "drmTMB_julia"
  )
}

conditional_component_payload <- function(components, clamp = FALSE) {
  list(
    kind = "gaussian_mu_ordinary_components_v2",
    components = components,
    sigma_clamp_active = clamp
  )
}

test_that("stored scalar intercept and slope components add their validated modes", {
  data_i <- data.frame(y = 1:4, q = c(-2, -1, 1, 2), g = c("b", "a", "b", "a"))
  intercept <- conditional_component_fit(
    quote(q + (1 | g)),
    data_i,
    c("(Intercept)" = 0.5, q = 0.2),
    conditional_component_payload(list(list(
      kind = "scalar", group = "g", loading_source = "(Intercept)",
      levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L),
      loading = rep(1, 4), modes = c(0.6, -0.25)
    )))
  )
  expect_equal(
    predict(intercept, dpar = "mu", type = "link"),
    0.5 + 0.2 * data_i$q + c(0.6, -0.25, 0.6, -0.25)
  )

  data_s <- data.frame(y = 1:4, q = c(-1, 0, 1, 2), x = c(2, -1, 3, -2), g = c(2, 1, 2, 1))
  slope <- conditional_component_fit(
    quote(q + (0 + x | g)),
    data_s,
    c("(Intercept)" = 0.3, q = -0.1),
    conditional_component_payload(list(list(
      kind = "scalar", group = "g", loading_source = "x",
      levels = c(2, 1), gidx = c(1L, 2L, 1L, 2L),
      loading = data_s$x, modes = c(0.4, -0.5)
    )))
  )
  expect_equal(
    predict(slope, dpar = "mu", type = "link"),
    0.3 - 0.1 * data_s$q + data_s$x * c(0.4, -0.5, 0.4, -0.5)
  )
})

test_that("stored correlated intercept-slope modes use their declared column order", {
  data <- data.frame(y = 1:4, q = c(-2, -1, 1, 2), x = c(-1, 2, 0.5, -2), g = c("z", "y", "z", "y"))
  fit <- conditional_component_fit(
    quote(q + (1 + x | g)),
    data,
    c("(Intercept)" = 0.1, q = 0.3),
    conditional_component_payload(list(list(
      kind = "correlated", group = "g", loading_source = "x",
      levels = c("z", "y"), gidx = c(1L, 2L, 1L, 2L),
      loading = data$x,
      modes = rbind(c(0.5, -0.2), c(-0.3, 0.4))
    )))
  )
  random <- c(0.5 - 0.2 * data$x[[1L]], -0.3 + 0.4 * data$x[[2L]],
              0.5 - 0.2 * data$x[[3L]], -0.3 + 0.4 * data$x[[4L]])
  expect_equal(
    predict(fit, dpar = "mu", type = "link"),
    0.1 + 0.3 * data$q + random
  )
})

test_that("stored distinct-group scalar components add in formula order", {
  data <- data.frame(
    y = 1:4, q = c(-1, 0, 1, 2), x = c(2, -1, 3, -2),
    g = c("b", "a", "b", "a"), h = c(TRUE, FALSE, TRUE, FALSE)
  )
  fit <- conditional_component_fit(
    quote(q + (1 | g) + (0 + x | h)),
    data,
    c("(Intercept)" = 0.4, q = 0.1),
    conditional_component_payload(list(
      list(
        kind = "scalar", group = "g", loading_source = "(Intercept)",
        levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L),
        loading = rep(1, 4), modes = c(0.5, -0.2)
      ),
      list(
        kind = "scalar", group = "h", loading_source = "x",
        levels = c(TRUE, FALSE), gidx = c(1L, 2L, 1L, 2L),
        loading = data$x, modes = c(-0.3, 0.25)
      )
    ))
  )
  expected <- 0.4 + 0.1 * data$q + c(0.5, -0.2, 0.5, -0.2) +
    data$x * c(-0.3, 0.25, -0.3, 0.25)
  expect_equal(predict(fit, dpar = "mu", type = "response"), expected)
  expect_equal(
    predict(fit, newdata = data.frame(q = c(0, 1), x = c(3, -2), g = "a", h = TRUE), dpar = "mu", type = "link"),
    c(0.4, 0.5)
  )
})

test_that("component admission refuses unrecoverable ordinary shapes", {
  data <- data.frame(y = 1:4, x = 1:4, z = 4:1, g = c("a", "b", "a", "b"), h = c("u", "v", "u", "v"))
  base <- list(entries = list(
    list(dpar = "mu", rhs = quote(x + (1 | g)), structured = list()),
    list(dpar = "sigma", rhs = quote(1), structured = list())
  ))
  expect_equal(
    drm_julia_conditional_gaussian_components_spec(base, "gaussian"),
    list(dpar = "mu", components = list(list(kind = "scalar", group = "g", loading_source = "(Intercept)")))
  )

  repeated <- base
  repeated$entries[[1L]]$rhs <- quote(x + (1 | g) + (0 + x | g))
  expect_null(drm_julia_conditional_gaussian_components_spec(repeated, "gaussian"))

  multicorr <- base
  multicorr$entries[[1L]]$rhs <- quote(x + (1 + x | g) + (1 + z | h))
  expect_null(drm_julia_conditional_gaussian_components_spec(multicorr, "gaussian"))

  wider <- base
  wider$entries[[1L]]$rhs <- quote(x + (1 + x + z | g))
  expect_null(drm_julia_conditional_gaussian_components_spec(wider, "gaussian"))
})

test_that("component admission validates slope payload columns before Julia setup", {
  spec <- list(dpar = "mu", components = list(
    list(kind = "scalar", group = "g", loading_source = "x")
  ))
  expect_error(
    drm_julia_validate_conditional_gaussian_components_data(
      spec, data.frame(g = c("a", "b"), x = factor(c("low", "high")))
    ),
    "finite numeric random-slope"
  )
  expect_error(
    drm_julia_validate_conditional_gaussian_components_data(
      spec, data.frame(g = c("a", NA_character_), x = c(1, 2))
    ),
    "non-missing grouping"
  )
  expect_invisible(
    drm_julia_validate_conditional_gaussian_components_data(
      spec, data.frame(g = c("a", "b"), x = c(1, 2))
    )
  )
})

test_that("component payload validation refuses altered maps, loadings, and mode shapes", {
  data <- data.frame(y = 1:4, q = 1:4, x = c(2, -1, 3, -2), g = c("b", "a", "b", "a"))
  payload <- conditional_component_payload(list(list(
    kind = "correlated", group = "g", loading_source = "x",
    levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L), loading = data$x,
    modes = rbind(c(0.1, 0.2), c(-0.1, -0.2))
  )))
  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)

  fit$conditional_re$components[[1L]]$loading[[1L]] <- 99
  expect_error(predict(fit, dpar = "mu", type = "link"), "loading|payload")

  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re$components[[1L]]$modes <- c(0.1, -0.1)
  expect_error(predict(fit, dpar = "mu", type = "link"), "mode|payload")

  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re$components[[1L]]$levels <- c("a", "b")
  expect_error(predict(fit, dpar = "mu", type = "link"), "first-seen group levels")

  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re$components[[1L]]$gidx <- c(1L, 1L, 2L, 2L)
  expect_error(predict(fit, dpar = "mu", type = "link"), "group map")

  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re$components[[1L]]$modes[1L, 1L] <- NA_real_
  expect_error(predict(fit, dpar = "mu", type = "link"), "mode")

  fit <- conditional_component_fit(quote(q + (1 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re$kind <- "unrecognized_payload"
  expect_error(predict(fit, dpar = "mu", type = "link"), "ordinary Gaussian component payload")

  fit <- conditional_component_fit(quote(q + (0 + x | g)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$conditional_re <- list(kind = "gaussian_mu_random_intercept_v1", group = "g", levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L), blup = c(0.1, -0.1))
  expect_error(predict(fit, dpar = "mu", type = "link"), "v1 payload.*cannot validate")
})

test_that("stored multi-component sigma follows the DRM clamp after payload validation", {
  data <- data.frame(y = 1:4, q = c(-1, 0, 1, 2), x = c(2, -1, 3, -2), g = c("b", "a", "b", "a"), h = c("u", "v", "u", "v"))
  payload <- conditional_component_payload(list(
    list(kind = "scalar", group = "g", loading_source = "(Intercept)", levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L), loading = rep(1, 4), modes = c(0.1, -0.1)),
    list(kind = "scalar", group = "h", loading_source = "x", levels = c("u", "v"), gidx = c(1L, 2L, 1L, 2L), loading = data$x, modes = c(0.2, -0.2))
  ), clamp = TRUE)
  fit <- conditional_component_fit(quote(q + (1 | g) + (0 + x | h)), data, c("(Intercept)" = 0, q = 0), payload)
  fit$coefficients$sigma <- c("(Intercept)" = 31)
  expect_equal(predict(fit, dpar = "sigma", type = "link"), rep(30, nrow(data)))
  expect_equal(predict(fit, dpar = "sigma", type = "response"), rep(exp(30), nrow(data)))
  expect_equal(
    predict(fit, newdata = data, dpar = "sigma", type = "response"),
    rep(exp(31), nrow(data))
  )

  fit$coefficients$sigma <- c("(Intercept)" = -31)
  expect_equal(predict(fit, dpar = "sigma", type = "link"), rep(-30, nrow(data)))
  expect_equal(predict(fit, dpar = "sigma", type = "response"), rep(exp(-30), nrow(data)))

  fit$coefficients$sigma <- c("(Intercept)" = -0.2)
  fit$conditional_re$sigma_clamp_active <- FALSE
  expect_equal(predict(fit, dpar = "sigma", type = "link"), rep(-0.2, nrow(data)))
  expect_equal(predict(fit, dpar = "sigma", type = "response"), rep(exp(-0.2), nrow(data)))

  default_sigma <- fit
  default_sigma$formula$entries <- default_sigma$formula$entries[1L]
  expect_equal(predict(default_sigma, dpar = "sigma", type = "link"), rep(-0.2, nrow(data)))
})

test_that("a plain sd(g) ~ x entry keeps the conditional payload in use (#1757)", {
  data <- data.frame(y = 1:4, x = c(-1, 0, 1, 2), zg = c(1, 2, 1, 2), g = c("b", "a", "b", "a"))
  fit <- conditional_component_fit(
    quote(x + (1 | g)), data,
    c("(Intercept)" = 0.5, x = 0.2),
    conditional_component_payload(list(list(
      kind = "scalar", group = "g", loading_source = "(Intercept)",
      levels = c("b", "a"), gidx = c(1L, 2L, 1L, 2L),
      loading = rep(1, 4), modes = c(0.6, -0.25)
    )))
  )
  sd_entry <- drm_formula(y ~ x + (1 | g), sd(g) ~ zg)$entries[[2L]]
  fit$formula$entries <- c(fit$formula$entries[1L], list(sd_entry))
  fixed_only <- 0.5 + 0.2 * data$x
  conditional <- fixed_only + c(0.6, -0.25, 0.6, -0.25)
  fit$fitted <- fixed_only
  fit$residuals <- data$y - fixed_only

  expect_false(is.null(drm_julia_conditional_gaussian_components_spec(fit$formula, "gaussian")))
  expect_equal(unname(fitted(fit)), conditional)
  expect_equal(unname(predict(fit, dpar = "mu")), conditional)
  expect_equal(unname(residuals(fit)), data$y - conditional)

  # An sd() entry for a group with no mean random effect is not admitted.
  other <- drm_formula(y ~ x + (1 | g), sd(h) ~ zg)$entries[[2L]]
  fit$formula$entries <- c(fit$formula$entries[1L], list(other))
  expect_null(drm_julia_conditional_gaussian_components_spec(fit$formula, "gaussian"))

  # Nor is one beside a second random effect or a random slope: DRM.jl returns
  # no conditional modes there, so requesting them would stop the fit.
  for (form in list(
    drm_formula(y ~ x + (1 | g) + (1 | h), sd(g) ~ zg),
    drm_formula(y ~ x + (0 + x | g), sd(g) ~ zg),
    drm_formula(y ~ x + (1 + x | g), sd(g) ~ zg)
  )) {
    expect_null(drm_julia_conditional_gaussian_components_spec(form, "gaussian"))
  }
})

# Live: the same sd(g) ~ x fit on both engines. fitted(), residuals() and
# predict() must use the exported conditional modes and so agree with TMB;
# newdata stays population-level on both engines; native refuses unseen levels.
test_that("live: sd(g) ~ x fit gives TMB-equal fitted, residuals and predict (#1757)", {
  skip_if_not_installed("JuliaCall")
  drm_skip_live_julia()
  jl_path <- drm_test_drmjl_path("DRM_JL_PATH")
  skip_if(!nzchar(jl_path) || !dir.exists(jl_path), "DRM_JL_PATH not available")
  drm_test_local_drmjl_path(jl_path)
  drm_test_local_julia_home()

  set.seed(202610241)
  groups <- 80L
  repeats <- 12L
  id_index <- rep(seq_len(groups), each = repeats)
  id <- factor(id_index)
  z_group <- rep(c(-1, 1), each = groups / 2L)
  z <- z_group[id_index]
  x <- stats::rnorm(length(id))
  b <- exp(-0.55 + 0.4 * z_group) * stats::rnorm(groups)
  y <- 0.35 + 0.3 * x + b[id_index] + 0.45 * stats::rnorm(length(id))
  dat <- data.frame(y, x, z, id)
  form <- bf(y ~ x + (1 | id), sigma ~ 1, sd(id) ~ z)

  fit_tmb <- drmTMB(form, family = gaussian(), data = dat, engine = "tmb")
  fit_julia <- drmTMB(form, family = gaussian(), data = dat, engine = "julia")
  expect_true(is_converged(fit_tmb))
  expect_true(is_converged(fit_julia))

  # conditional, not the fixed-effects-only fit stored on the bridge object
  # (that value was 2.2 away from TMB before the fix)
  expect_gt(max(abs(fit_julia$fitted - as.numeric(fitted(fit_tmb)))), 0.5)
  expect_equal(as.numeric(fitted(fit_julia)), as.numeric(fitted(fit_tmb)),
               tolerance = 1e-4)
  expect_equal(as.numeric(residuals(fit_julia)), as.numeric(residuals(fit_tmb)),
               tolerance = 1e-4)
  expect_equal(as.numeric(predict(fit_julia, dpar = "mu")),
               as.numeric(predict(fit_tmb, dpar = "mu")), tolerance = 1e-4)

  # newdata path: seen levels, population-level on both engines
  seen <- dat[c(1L, 13L, 500L), ]
  expect_equal(as.numeric(predict(fit_julia, newdata = seen, dpar = "mu")),
               as.numeric(predict(fit_tmb, newdata = seen, dpar = "mu")),
               tolerance = 1e-4)
  # unseen-level path: a level absent from training, and a seen level
  unseen <- data.frame(
    x = c(0.2, -0.5), z = c(1, -1),
    id = factor(c("new", "1"), levels = c(levels(id), "new"))
  )
  # Both engines refuse the unseen level (#1898, DRModels.jl#1564) and agree
  # when the grouping column is left out.
  for (fit in list(fit_tmb, fit_julia)) {
    expect_error(predict(fit, newdata = unseen, dpar = "mu"),
                 class = "drmTMB_newdata_group_level")
  }
  expect_equal(as.numeric(predict(fit_julia, newdata = unseen[c("x", "z")],
                                  dpar = "mu")),
               as.numeric(predict(fit_tmb, newdata = unseen[c("x", "z")],
                                  dpar = "mu")),
               tolerance = 1e-4)

  # Factor and transformed predictors keep their base-R coefficient names on
  # the conditional entry, as they did on the ordinary bridge entry.
  dat$f <- factor(rep(c("a", "b", "c", "a"), length.out = groups)[id_index])
  form <- bf(y ~ x + I(x^2) + (1 | id), sigma ~ f, sd(id) ~ f)
  fit_tmb <- drmTMB(form, family = gaussian(), data = dat, engine = "tmb")
  fit_julia <- drmTMB(form, family = gaussian(), data = dat, engine = "julia")
  expect_identical(names(fit_julia$coefficients$mu), c("(Intercept)", "x", "I(x^2)"))
  expect_identical(names(fit_julia$coefficients$sigma), c("(Intercept)", "fb", "fc"))
  expect_identical(names(fit_julia$coefficients$sd), c("(Intercept)", "fb", "fc"))
  expect_equal(as.numeric(fitted(fit_julia)), as.numeric(fitted(fit_tmb)),
               tolerance = 1e-4)
})
