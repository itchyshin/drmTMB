# refs #1882: stats::update.default() calls update(formula(fit), formula.), which
# breaks when formula. is a drm_formula object passed positionally.

test_that("update(fit, bf(...)) refits univariate, bivariate, and meta_V models", {
  skip_on_cran()
  ctl <- drm_control(parallel = "none", se = FALSE)

  set.seed(1)
  d <- data.frame(y = rnorm(20), x = rnorm(20))
  fit <- drmTMB(bf(y ~ x), family = gaussian(), data = d, control = ctl)
  same <- update(fit, bf(y ~ x))
  expect_equal(same$opt$convergence, fit$opt$convergence)
  expect_equal(unname(coef(same)), unname(coef(fit)), tolerance = 1e-6)

  reduced <- update(fit, bf(y ~ 1))
  expect_lt(as.numeric(logLik(reduced)), as.numeric(logLik(fit)))

  set.seed(2)
  d2 <- data.frame(y1 = rnorm(20), y2 = rnorm(20))
  fit_b <- drmTMB(
    bf(mu1 = y1 ~ 1, mu2 = y2 ~ 1, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
    family = biv_gaussian(),
    data = d2,
    control = ctl
  )
  again_b <- update(
    fit_b,
    bf(mu1 = y1 ~ 1, mu2 = y2 ~ 1, sigma1 = ~1, sigma2 = ~1, rho12 = ~1)
  )
  expect_equal(again_b$opt$convergence, fit_b$opt$convergence)

  set.seed(3)
  d3 <- data.frame(yi = rnorm(20), x = rnorm(20), vi = rep(0.03, 20))
  fit_m <- drmTMB(
    bf(yi ~ x + meta_V(V = vi), sigma ~ 1),
    family = gaussian(),
    data = d3,
    control = ctl
  )
  changed_m <- update(fit_m, bf(yi ~ 1 + meta_V(V = vi), sigma ~ 1))
  expect_equal(changed_m$opt$convergence, 0L)

  expect_error(
    update(fit, . ~ . + x),
    "bf\\(\\)"
  )
})
test_that("update() evaluates the stored call where update() is called", {
  skip_on_cran()
  ctl <- drm_control(parallel = "none", se = FALSE)
  set.seed(4)
  d <- data.frame(y = rnorm(30), x = rnorm(30))

  # Data local to a function, which the formula's scope cannot see.
  fit <- drmTMB(bf(y ~ x), family = gaussian(), data = d, control = ctl)
  refit_on_local <- function(object) {
    local_d <- d[1:25, ]
    update(object, data = local_d)
  }
  expect_identical(nobs(refit_on_local(fit)), 25L)

  # bf() built in another scope, which holds same-named objects.
  build <- function() {
    d <- data.frame(y = rnorm(12), x = rnorm(12))
    local_d <- d
    bf(y ~ x)
  }
  form <- build()
  fit_built <- drmTMB(form, family = gaussian(), data = d, control = ctl)
  expect_identical(nobs(update(fit_built)), 30L)
  expect_identical(nobs(refit_on_local(fit_built)), 25L)
  local_d <- d[1:20, ]
  expect_identical(nobs(update(fit_built, data = local_d)), 20L)
})

test_that("update() on a Julia-engine fit evaluates where it is called", {
  # A stand-in object: replaying the call needs no Julia.
  fit <- structure(
    list(call = quote(list(data = d)), formula = list(env = baseenv())),
    class = "drmTMB_julia"
  )
  refit <- function(object) {
    d <- "caller data"
    update(object)
  }
  expect_identical(refit(fit), list(data = "caller data"))
  expect_error(update(fit, bf(y ~ 1)), "not implemented")
})

test_that("update() replaces the sigma formula as well as the mean formula", {
  set.seed(4)
  x <- rep(0:1, each = 20)
  dat <- data.frame(x = x, y = rnorm(length(x), sd = 1 + 2 * x))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  updated <- update(fit, bf(y ~ 1, sigma ~ x))
  direct <- drmTMB(bf(y ~ 1, sigma ~ x), family = gaussian(), data = dat)
  expect_identical(names(coef(updated)$sigma), c("(Intercept)", "x"))
  expect_equal(
    as.numeric(logLik(updated)), as.numeric(logLik(direct)), tolerance = 1e-8
  )
})

test_that("update() replaces other arguments and can return the call", {
  set.seed(2)
  dat <- data.frame(y = rnorm(30), x = rnorm(30))
  dat2 <- dat[1:20, ]
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  expect_equal(nobs(update(fit, data = dat2)), 20L)
  cl <- update(fit, REML = TRUE, evaluate = FALSE)
  expect_true(is.call(cl))
  expect_true(isTRUE(cl$REML))
  expect_identical(cl[[1]], quote(drmTMB))
})

test_that("update() refuses unnamed and repeated arguments", {
  set.seed(3)
  dat <- data.frame(y = rnorm(20), x = rnorm(20))
  fit <- drmTMB(bf(y ~ x, sigma ~ 1), family = gaussian(), data = dat)
  expect_error(update(fit, bf(y ~ 1), 5), "must be named")
  expect_error(update(fit, bf(y ~ 1), 5, REML = TRUE), "must be named")
  expect_error(
    update(fit, data = dat, data = dat[1:10, ]), "unique names"
  )
  fit$call <- NULL
  expect_error(update(fit, bf(y ~ 1)), "stores its original")
})

test_that("update() works again on a refit whose data lived in a function", {
  skip_on_cran()
  fit <- drmTMB(
    bf(mpg ~ wt),
    data = mtcars,
    control = drm_control(parallel = "none", se = FALSE)
  )
  refit <- local({
    replacement <- mtcars[1:20, ]
    update(fit, data = replacement)
  })
  expect_identical(nobs(refit), 20L)
  expect_false(exists("replacement"))
  # Was: object 'replacement' not found.
  expect_identical(nobs(update(refit)), 20L)
  expect_identical(nobs(update(update(refit), REML = TRUE)), 20L)
  expect_identical(update(refit)$call, refit$call)
  # The stored call still names the data; it is not replaced by its value.
  expect_identical(refit$call$data, quote(replacement))

  # The same when the formula is a variable made elsewhere.
  form <- bf(mpg ~ wt)
  fit_form <- drmTMB(
    form, data = mtcars, control = drm_control(parallel = "none", se = FALSE)
  )
  refit_in_function <- function(object) {
    local_data <- mtcars[1:25, ]
    update(object, data = local_data)
  }
  expect_identical(nobs(update(refit_in_function(fit_form))), 25L)
})

test_that("update() finds objects that live where the fit was made", {
  skip_on_cran()
  fit <- local({
    fit_data <- mtcars
    fit_control <- drm_control(parallel = "none", se = FALSE)
    drmTMB(bf(mpg ~ I(wt^2)), data = fit_data, control = fit_control)
  })
  expect_false(exists("fit_control"))
  expect_false(exists("fit_data"))
  # Was: object 'fit_control' not found.
  expect_identical(nobs(update(fit)), nrow(mtcars))
  dat <- mtcars[1:20, ]
  refit <- update(fit, data = dat)
  expect_identical(nobs(refit), 20L)
  expect_null(refit$sdr)
  reference <- drmTMB(
    bf(mpg ~ I(wt^2)),
    data = dat,
    control = drm_control(parallel = "none", se = FALSE)
  )
  expect_equal(coef(refit), coef(reference), tolerance = 1e-6)
  # DRModels.jl ffe6b6f33, Julia 1.12.6: the same 20 rows with a precomputed
  # wt^2 column in the Gaussian location formula.
  expect_lt(abs(as.numeric(logLik(refit)) - (-53.54971013443884)), 1e-6)
  expect_identical(nobs(update(refit)), 20L)

  # The caller still wins when it holds an object of the same name, and a
  # name given to update() is never taken from where the fit was made.
  fit_data <- mtcars[1:12, ]
  expect_identical(nobs(update(fit)), 12L)
  rm(fit_data)
  expect_error(update(fit, data = fit_data), "fit_data")
  replay <- update(fit, data = stop("data was forced"), evaluate = FALSE)
  expect_identical(replay$data, quote(stop("data was forced")))
})

test_that("update() with replacement data matches the DRModels.jl reference", {
  # refs #2046: the reference check from that pull request, kept with the
  # base R rule that the stored call is evaluated where update() is called.
  skip_on_cran()
  ctl <- drm_control(parallel = "none", se = FALSE)
  fit <- drmTMB(bf(mpg ~ I(wt^2)), data = mtcars, control = ctl)
  dat <- mtcars[1:20, ]
  refit <- update(fit, data = dat)
  reference <- drmTMB(bf(mpg ~ I(wt^2)), data = dat, control = ctl)

  expect_identical(nobs(refit), nrow(dat))
  expect_equal(coef(refit), coef(reference), tolerance = 1e-6)
  expect_equal(logLik(refit), logLik(reference), tolerance = 1e-6)
  # DRModels.jl ffe6b6f33, Julia 1.12.6: update() with the same 20 rows
  # and a precomputed wt^2 column in the Gaussian location formula.
  expect_lt(abs(as.numeric(logLik(refit)) - (-53.54971013443884)), 1e-8)
  expect_identical(nobs(update(fit)), nrow(mtcars))
})

test_that("update() finds data named like a function, such as data or df", {
  skip_on_cran()
  # `data` and `df` are functions on the search path; update() used to stop
  # with "`data` must be a data frame".
  wrapper <- function(data) drmTMB(bf(mpg ~ wt), data = data)
  fit <- wrapper(mtcars)
  expect_identical(nobs(update(fit)), 32L)
  expect_identical(nobs(update(fit, data = mtcars[1:15, ])), 15L)
  fit_df <- local({
    df <- mtcars[1:20, ]
    drmTMB(bf(mpg ~ wt), data = df)
  })
  expect_identical(nobs(update(fit_df)), 20L)
  refit <- local({
    df <- mtcars[1:18, ]
    update(fit, data = df)
  })
  expect_identical(nobs(update(refit)), 18L)
  refit <- (function(object, data) update(object, data = data))(
    fit, mtcars[1:17, ]
  )
  expect_identical(nobs(update(refit)), 17L)
  # A function that makes the data and lives in the wrapper.
  wrapper <- function(data) {
    first <- function(d) d[1:19, ]
    drmTMB(bf(mpg ~ wt), data = first(data))
  }
  expect_identical(nobs(update(wrapper(mtcars))), 19L)
})

test_that("update() ignores an argument that was not supplied", {
  skip_on_cran()
  wrapper <- function(dat, wt) drmTMB(bf(mpg ~ wt), data = dat)
  fit <- wrapper(mtcars)
  expect_identical(nobs(update(fit)), 32L)
  expect_identical(nobs(update(fit, data = mtcars[1:15, ])), 15L)
  # The same when the caller of update() has such an argument.
  caller <- function(object, dat) nobs(update(object))
  expect_identical(caller(fit), 32L)
})

test_that("update() never takes data that changed after the fit", {
  skip_on_cran()
  set.seed(1)
  d_all <- data.frame(g = rep(letters[1:4], each = 25), x = rnorm(100))
  d_all$y <- rep(c(0, 5, 10, 20), each = 25) + d_all$x + rnorm(100)
  by_group <- split(d_all, d_all$g)
  # A loop: the name of the data ends up as the last group.
  fit_groups <- function(groups) {
    out <- list()
    for (name in names(groups)) {
      one_group <- groups[[name]]
      out[[name]] <- drmTMB(bf(y ~ x), data = one_group)
    }
    out
  }
  fits <- fit_groups(by_group)
  for (name in names(fits)) {
    expect_equal(coef(update(fits[[name]])), coef(fits[[name]]), info = name)
    expect_equal(
      coef(update(update(fits[[name]], REML = TRUE), REML = FALSE)),
      coef(fits[[name]]),
      info = name
    )
  }
  # The data are changed in the same function after the fit.
  fit_then_change <- function(data_here) {
    fit <- drmTMB(bf(y ~ x), data = data_here)
    data_here <- data_here[1:30, ]
    fit
  }
  expect_identical(nobs(update(fit_then_change(d_all))), 100L)
  # The formula comes from a function that has other data of the same name.
  make_formula <- function(d_one) {
    force(d_one)
    bf(y ~ x)
  }
  form <- make_formula(d_all)
  fits <- lapply(by_group, function(d_one) drmTMB(form, data = d_one))
  expect_equal(coef(update(fits$a)), coef(fits$a))
  # Weights and a control object follow the same rule.
  fit_weights <- function(data_here, w) {
    ctl <- drm_control(se = FALSE)
    fit <- drmTMB(bf(y ~ x), data = data_here, weights = w, control = ctl)
    w <- rep(1, length(w))
    ctl <- drm_control()
    fit
  }
  fit <- fit_weights(by_group$a, rep(c(1, 3), length.out = 25))
  refit <- update(fit)
  expect_equal(logLik(refit), logLik(fit))
  expect_null(refit$sdr)
  # So does a matrix that the formula names.
  fit_relmat <- function(data_here, K) {
    dimnames(K) <- list(letters[1:4], letters[1:4])
    fit <- drmTMB(bf(y ~ x + relmat(1 | g, K = K)), data = data_here)
    K[] <- NA_real_
    fit
  }
  fit <- suppressWarnings(fit_relmat(d_all, diag(4) + 0.3))
  expect_equal(
    suppressWarnings(as.numeric(logLik(update(fit)))),
    suppressWarnings(as.numeric(logLik(fit))),
    tolerance = 1e-6
  )
})

test_that("update() stops when the fit does not store data it cannot see", {
  skip_on_cran()
  fit_slim <- function(data_here) {
    drmTMB(
      bf(mpg ~ wt), data = data_here, control = drm_control(keep_data = FALSE)
    )
  }
  fit <- fit_slim(mtcars)
  expect_error(update(fit), "data_here", class = "drmTMB_update_object_not_found")
  expect_identical(nobs(update(fit, data = mtcars[1:20, ])), 20L)
})

test_that("update() does not pair stored row values with other data", {
  skip_on_cran()
  set.seed(1)
  d_all <- data.frame(x = rnorm(60), w = rep(c(0.2, 5), 30))
  d_all$y <- d_all$x + rnorm(60) / sqrt(d_all$w)
  boot <- d_all[sample(60, 60, TRUE), ]
  unmatched <- "drmTMB_update_rows_unmatched"
  fit_w <- function(d_here) drmTMB(bf(y ~ x), data = d_here, weights = d_here$w)
  fit <- fit_w(d_all)
  expect_error(update(fit, data = boot), "weights", class = unmatched)
  expect_equal(
    coef(update(fit, data = boot, weights = boot$w)), coef(fit_w(boot))
  )
  # The same rows, with one more column, are not other data.
  expect_equal(coef(update(fit, data = cbind(d_all, z = 1))), coef(fit))
  # Weights that are a column follow the data.
  fit_column <- (function(d_here) drmTMB(bf(y ~ x), data = d_here, weights = w))(d_all)
  expect_equal(coef(update(fit_column, data = boot)), coef(fit_w(boot)))

  # `d_here` is now seen from here, but the weights are not.
  fit_vector <- function(d_here, w_here) {
    drmTMB(bf(y ~ x), data = d_here, weights = w_here)
  }
  fit <- fit_vector(d_all, d_all$w)
  d_here <- boot
  expect_error(update(fit), class = unmatched)
  expect_error(update(fit, bf(y ~ 1)), class = unmatched)
  rm(d_here)
  # And the other way round.
  w_here <- rev(d_all$w)
  expect_error(update(fit), "weights", class = unmatched)
  expect_error(update(fit, bf(y ~ 1)), class = unmatched)
  w_here <- d_all$w
  expect_equal(coef(update(fit)), coef(fit))
})

test_that("update() does not pair a stored V or coordinates with other data", {
  skip_on_cran()
  set.seed(3)
  d_all <- data.frame(x = rnorm(60), v0 = rep(c(0.05, 9), 30))
  d_all$y <- d_all$x + rnorm(60, sd = sqrt(d_all$v0 + 0.1))
  turned <- d_all[c(2:60, 1), ]
  unmatched <- "drmTMB_update_rows_unmatched"
  fit_v <- function(d_here, as_matrix = FALSE) {
    V_here <- if (as_matrix) diag(d_here$v0) + 0.01 else d_here$v0
    drmTMB(bf(y ~ x + meta_V(V = V_here)), data = d_here)
  }
  for (as_matrix in c(FALSE, TRUE)) {
    fit <- fit_v(d_all, as_matrix)
    expect_error(update(fit, data = turned), "V_here", class = unmatched)
    expect_equal(coef(update(fit)), coef(fit))
  }
  # The formula is held in the call as a value after an earlier update().
  fit <- (function(d_here) {
    V_late <- d_here$v0
    fit <- drmTMB(bf(y ~ x), data = d_here)
    fit <- update(fit, bf(y ~ x + meta_V(V = V_late)))
    V_late <- rev(V_late) * 2
    fit
  })(d_all)
  expect_equal(coef(update(fit)), coef(fit))
  expect_error(update(fit, data = turned), "V_late", class = unmatched)
  # Stored data next to another V of that name.
  fit <- fit_v(d_all)
  V_here <- turned$v0
  expect_error(update(fit), class = unmatched)
  expect_error(update(fit, bf(y ~ 1 + meta_V(V = V_here))), class = unmatched)
  V_here <- d_all$v0
  expect_equal(coef(update(fit)), coef(fit))

  # A relatedness matrix goes by label; coordinates only when they are named.
  ids <- letters[1:6]
  d_id <- data.frame(id = rep(ids, 10), x = rnorm(60))
  d_id$y <- d_id$x + rnorm(6)[match(d_id$id, ids)] + rnorm(60, sd = 0.5)
  other <- d_id[c(2:60, 1), ]
  fit_id <- function(d_here, kind) {
    K_here <- diag(6) + 0.2
    dimnames(K_here) <- list(ids, ids)
    xy <- matrix(c(1:6, 2, 5, 1, 6, 3, 4), 6, dimnames = list(ids, NULL))
    if (kind == "unnamed") rownames(xy) <- NULL
    if (kind == "rows") xy <- xy[d_here$id, ]
    form <- if (kind == "relmat") {
      bf(y ~ x + relmat(1 | id, K = K_here))
    } else {
      bf(y ~ x + spatial(1 | id, coords = xy))
    }
    suppressWarnings(drmTMB(form, data = d_here))
  }
  for (kind in c("relmat", "named")) {
    refit <- suppressWarnings(update(fit_id(d_id, kind), data = other))
    expect_equal(
      as.numeric(suppressWarnings(logLik(refit))),
      as.numeric(suppressWarnings(logLik(fit_id(other, kind)))),
      tolerance = 1e-6, info = kind
    )
  }
  for (kind in c("unnamed", "rows")) {
    expect_error(
      update(fit_id(d_id, kind), data = other), "xy", class = unmatched, info = kind
    )
  }
})

test_that("update() finds data built from a name that is also a column", {
  skip_on_cran()
  set.seed(2)
  d_all <- data.frame(g = rep(c("a", "b"), each = 20), x = rnorm(40))
  d_all$y <- d_all$x + rnorm(40) + 5 * (d_all$g == "b")
  parts <- split(d_all, d_all$g)
  # The data can be seen from here, the loop variable cannot.
  fits <- (function() {
    out <- list()
    for (g in c("a", "b")) {
      out[[g]] <- drmTMB(bf(y ~ x), data = d_all[d_all$g == g, ])
    }
    out
  })()
  expect_equal(coef(update(fits$a)), coef(fits$a))
  fits <- (function() {
    out <- list()
    for (x in names(parts)) out[[x]] <- drmTMB(bf(y ~ x), data = parts[[x]])
    out
  })()
  expect_equal(coef(update(fits$a)), coef(fits$a))
})
