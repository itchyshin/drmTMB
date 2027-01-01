# Regression tests for R-side Julia bridge helpers. No Julia runtime needed.

wave7b_two_joint_fixture <- function() {
  n <- 4L
  rows <- seq_len(n)
  intercept <- matrix(
    rep(1, n), ncol = 1L,
    dimnames = list(NULL, "(Intercept)")
  )
  predictor <- function(variable, column, values, observed) {
    list(
      enabled = TRUE,
      family = "gaussian",
      variable = variable,
      random = list(enabled = FALSE),
      structured = list(enabled = FALSE),
      X = intercept,
      x = values,
      observed = observed,
      mu_col = column,
      model_column = variable
    )
  }
  first <- predictor(
    "a", 2L, c(10, 0, 30, 40),
    c(TRUE, FALSE, TRUE, TRUE)
  )
  second <- predictor(
    "b", 3L, c(0, 20, 0, 80),
    c(FALSE, TRUE, FALSE, TRUE)
  )
  spec <- list(
    y = c(1, 3, 5, 7),
    X = list(
      mu = cbind(`(Intercept)` = rep(1, n), a = first$x, b = second$x),
      sigma = intercept
    ),
    missing_predictor = first,
    missing_predictor2 = second,
    missing_data = list(
      observed_y = rep(TRUE, n),
      original_row = rows,
      predictors = list(
        a = list(original_row = rows),
        b = list(original_row = rows)
      )
    )
  )
  list(
    spec = spec,
    mi_setup = list(variable = c("a", "b")),
    response_drop = list(original_row = c(1L, 3L, 6L, 8L))
  )
}

wave7b_prepare_two <- function(fixture) {
  drmTMB:::drm_julia_two_joint_payload(
    fixture$spec, fixture$mi_setup, fixture$response_drop
  )
}

wave7b_error_message <- function(expr) {
  condition <- tryCatch(force(expr), error = function(e) e)
  expect_true(inherits(condition, "error"))
  if (!inherits(condition, "error")) return("")
  conditionMessage(condition)
}

test_that("two-predictor payload rejects silently recyclable value vectors", {
  for (model_name in c("missing_predictor", "missing_predictor2")) {
    for (short_length in c(1L, 2L)) {
      fixture <- wave7b_two_joint_fixture()
      original <- fixture$spec[[model_name]]$x
      fixture$spec[[model_name]]$x <- original[seq_len(short_length)]
      # Both lengths divide four, so cbind alone would silently recycle.
      expect_error(
        wave7b_prepare_two(fixture),
        "two-predictor Julia payload row mismatch",
        fixed = TRUE
      )
    }
  }
})

test_that("two-predictor payload rejects silently recyclable observation masks", {
  for (model_name in c("missing_predictor", "missing_predictor2")) {
    for (short_length in c(1L, 2L)) {
      fixture <- wave7b_two_joint_fixture()
      original <- fixture$spec[[model_name]]$observed
      fixture$spec[[model_name]]$observed <- original[seq_len(short_length)]
      expect_error(
        wave7b_prepare_two(fixture),
        "two-predictor Julia payload row mismatch",
        fixed = TRUE
      )
    }
  }
})

test_that("two-predictor payload rejects jointly shortened values and masks", {
  fixture <- wave7b_two_joint_fixture()
  fixture$spec$missing_predictor2$x <- c(9, 11)
  fixture$spec$missing_predictor2$observed <- c(TRUE, FALSE)
  expect_error(
    wave7b_prepare_two(fixture),
    "two-predictor Julia payload row mismatch",
    fixed = TRUE
  )
})

test_that("valid joint payload preserves distinct predictor rows and masks", {
  fixture <- wave7b_two_joint_fixture()
  prepared <- wave7b_prepare_two(fixture)
  p <- prepared$payload
  expect_identical(p$schema, "joint_missing_two_gaussian_v1")
  expect_identical(p$variable, c("a", "b"))
  expect_identical(p$mu_col, c(2L, 3L))
  expect_identical(dim(p$x), c(4L, 2L))
  expect_identical(dim(p$observed_x), c(4L, 2L))
  expect_identical(p$x[, 1L], c(10, 0, 30, 40))
  expect_identical(p$x[, 2L], c(0, 20, 0, 80))
  expect_identical(p$observed_x[, 1L], c(TRUE, FALSE, TRUE, TRUE))
  expect_identical(p$observed_x[, 2L], c(FALSE, TRUE, FALSE, TRUE))
  expect_identical(p$original_row, c(1L, 3L, 6L, 8L))
  expect_identical(
    prepared$spec$missing_data$predictors$a$original_row,
    p$original_row
  )
  expect_identical(
    prepared$spec$missing_data$predictors$b$original_row,
    p$original_row
  )
})

test_that("one-row joint payload retains two predictor columns", {
  fixture <- wave7b_two_joint_fixture()
  spec <- fixture$spec
  spec$y <- spec$y[1L]
  spec$X <- lapply(spec$X, function(x) x[1L, , drop = FALSE])
  spec$missing_data$observed_y <- TRUE
  spec$missing_data$original_row <- 1L
  for (name in names(spec$missing_data$predictors)) {
    spec$missing_data$predictors[[name]]$original_row <- 1L
  }
  for (name in c("missing_predictor", "missing_predictor2")) {
    spec[[name]]$x <- spec[[name]]$x[1L]
    spec[[name]]$observed <- spec[[name]]$observed[1L]
    spec[[name]]$X <- spec[[name]]$X[1L, , drop = FALSE]
  }
  fixture$spec <- spec
  p <- wave7b_prepare_two(fixture)$payload
  expect_identical(dim(p$x), c(1L, 2L))
  expect_identical(dim(p$observed_x), c(1L, 2L))
  expect_identical(as.numeric(p$x), c(10, 0))
  expect_identical(as.logical(p$observed_x), c(TRUE, FALSE))
})

test_that("named family strings retain restricted predictor declarations", {
  lookup <- drmTMB:::drm_julia_family_predictor_dpars
  family_keys <- c(
    continuous = "tweedie",
    heavy_tail = "biv_student",
    positive = "biv_lognormal"
  )
  # Single-bracket indexing intentionally preserves the names attribute.
  expect_identical(lookup(family_keys["continuous"]), c("mu", "sigma"))
  expect_identical(lookup(family_keys["heavy_tail"]), c("mu1", "mu2"))
  expect_identical(lookup(family_keys["positive"]), c("mu1", "mu2"))
  expect_false("nu" %in% lookup(family_keys["continuous"]))
  expect_false("sigma1" %in% lookup(family_keys["heavy_tail"]))
  expect_false("rho12" %in% lookup(family_keys["positive"]))
})

test_that("named and unnamed lookups agree for every registered family", {
  registry <- drmTMB:::drm_julia_family_registry()
  lookup <- drmTMB:::drm_julia_family_predictor_dpars
  for (row in registry) {
    named_family <- stats::setNames(row$family, "selected_family")
    expect_identical(lookup(named_family), row$predictor_dpars)
    expect_identical(lookup(named_family), lookup(row$family))
  }
  expect_identical(lookup(c(selected = "poisson")), "*")
  expect_identical(
    lookup(c(selected = "biv_gaussian")),
    c("mu1", "mu2", "sigma1", "sigma2", "rho12")
  )
})

test_that("registry lookup remains exact rather than guessing family names", {
  lookup <- drmTMB:::drm_julia_family_predictor_dpars
  expect_null(lookup(c(selected = "not_a_registered_family")))
  expect_null(lookup(c(selected = "TWEEDIE")))
  expect_null(lookup(c(selected = "tweedie ")))
  expect_null(lookup(NA_character_))
  expect_null(lookup(character()))
  expect_null(lookup(c("tweedie", "poisson")))
  expect_null(lookup(NULL))
})

test_that("coefficient mismatch reports preserve literal braces on both sides", {
  check_labels <- drmTMB:::drm_julia_bridge_check_coef_labels
  payload <- list(coef_labels = list(mu = "expected{1+1}"))
  msg <- wave7b_error_message(
    check_labels("mu_returned{2+2}", payload)
  )
  expect_true(grepl("DRM.jl returned coefficient names", msg, fixed = TRUE))
  expect_true(grepl("expected{1+1}", msg, fixed = TRUE))
  expect_true(grepl("returned{2+2}", msg, fixed = TRUE))
  expect_false(grepl("expected2", msg, fixed = TRUE))
  expect_false(grepl("returned4", msg, fixed = TRUE))
})

test_that("coefficient labels cannot replace bridge errors with cli evaluation errors", {
  check_labels <- drmTMB:::drm_julia_bridge_check_coef_labels
  literal <- "x{wave7b_nonexistent_label_binding_87239}"
  payload <- list(coef_labels = list(mu = literal))
  msg <- wave7b_error_message(check_labels("mu_other", payload))
  expect_true(grepl("DRM.jl returned coefficient names", msg, fixed = TRUE))
  expect_true(grepl(literal, msg, fixed = TRUE))
  expect_false(grepl("Failed to evaluate glue component", msg, fixed = TRUE))
})

test_that("multiple coefficient mismatch bullets retain their own literal text", {
  check_labels <- drmTMB:::drm_julia_bridge_check_coef_labels
  payload <- list(coef_labels = list(
    mu = "mean{1+2}",
    sigma = "scale{3+4}"
  ))
  msg <- wave7b_error_message(
    check_labels(c("mu_wrong{5+6}", "sigma_other{7+8}"), payload)
  )
  for (literal in c("mean{1+2}", "scale{3+4}", "wrong{5+6}", "other{7+8}")) {
    expect_true(grepl(literal, msg, fixed = TRUE))
  }
  expect_true(grepl("mu: drmTMB expects", msg, fixed = TRUE))
  expect_true(grepl("sigma: drmTMB expects", msg, fixed = TRUE))
})

test_that("matching coefficient labels with braces remain valid", {
  check_labels <- drmTMB:::drm_julia_bridge_check_coef_labels
  terms <- c("(Intercept)", "x{1+1}", "a[b].c")
  payload <- list(coef_labels = list(mu = terms))
  expect_null(check_labels(paste0("mu_", terms), payload))
  expect_null(check_labels("mu_x{1+1}", list()))
})

wave7b_ordinal_fixture <- function(level_names, echoed_labels) {
  response <- ordered(
    rep(level_names, each = 2L),
    levels = level_names
  )
  list(
    data = data.frame(y = response),
    formula = list(entries = list(list(dpar = "mu", response = "y"))),
    coefficients = list(
      mu = c(x = 0.25),
      cutpoints = stats::setNames(c(-0.5, log(1.5)), echoed_labels)
    )
  )
}

test_that("ordinal mismatch preserves literal expressions in levels and echoes", {
  out <- wave7b_ordinal_fixture(
    c("low{1+1}", "middle", "high"),
    c("wrong{2+2}|middle", "middle|high")
  )
  msg <- wave7b_error_message(
    drmTMB:::drm_julia_cumulative_logit_ordinal_slot(out)
  )
  expect_true(grepl("DRM.jl returned cutpoint labels", msg, fixed = TRUE))
  expect_true(grepl("low{1+1}|middle", msg, fixed = TRUE))
  expect_true(grepl("wrong{2+2}|middle", msg, fixed = TRUE))
  expect_false(grepl("low2|middle", msg, fixed = TRUE))
  expect_false(grepl("wrong4|middle", msg, fixed = TRUE))
})

test_that("ordinal labels with unknown brace expressions keep the intended error", {
  level <- "low{wave7b_unknown_ordinal_binding_92813}"
  out <- wave7b_ordinal_fixture(
    c(level, "middle", "high"),
    c("different|middle", "middle|high")
  )
  msg <- wave7b_error_message(
    drmTMB:::drm_julia_cumulative_logit_ordinal_slot(out)
  )
  expect_true(grepl("DRM.jl returned cutpoint labels", msg, fixed = TRUE))
  expect_true(grepl(paste0(level, "|middle"), msg, fixed = TRUE))
  expect_false(grepl("Failed to evaluate glue component", msg, fixed = TRUE))
})

test_that("correct ordinal echoes preserve brace labels and cutpoint values", {
  levels <- c("low{1+1}", "middle", "high")
  labels <- c("low{1+1}|middle", "middle|high")
  out <- wave7b_ordinal_fixture(levels, labels)
  coefficient_names <- c("mu_x", paste0("cutpoints_", labels))
  out$coef_vector <- stats::setNames(c(0.25, -0.5, log(1.5)), coefficient_names)
  out$vcov <- diag(3L)
  dimnames(out$vcov) <- list(coefficient_names, coefficient_names)
  out$model <- list(dpars = c("mu", "cutpoints"))
  out$uncertainty <- list(finite_dpars = c("mu", "cutpoints"))
  fit <- drmTMB:::drm_julia_cumulative_logit_ordinal_slot(out)
  expect_identical(names(fit$ordinal$cutpoints), labels)
  expect_identical(names(fit$ordinal$theta_raw), labels)
  expect_equal(unname(fit$ordinal$cutpoints), c(-0.5, 1))
  expect_equal(unname(fit$ordinal$theta_raw), c(-0.5, log(1.5)))
  expect_identical(names(fit$coefficients), "mu")
  expect_identical(names(fit$coef_vector), "mu_x")
  expect_identical(dim(fit$vcov), c(1L, 1L))
  expect_identical(fit$model$dpars, "mu")
  expect_identical(fit$uncertainty$finite_dpars, "mu")
})
