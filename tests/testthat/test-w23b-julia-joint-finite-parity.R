# Three retained rows, one missing predictor, and a nonidentity response row map.
w23b_inputs <- function(kind = "ordinal") {
  mu <- cbind(one = rep(1, 3), score = c(1, 2, 3))
  model <- list(
    variable = "x", family = kind, levels = c("a", "b", "c"),
    x = c(1, 1.7, 3), observed = c(1L, 0L, 1L),
    X = if (kind == "ordinal") matrix(numeric(), 3, 0) else cbind(one = rep(1, 3)),
    X_mu_state = cbind(one = rep(1, 9), score = rep(1:3, 3))
  )
  spec <- list(
    y = c(1, NA_real_, 3), X = list(mu = mu, sigma = cbind(one = rep(1, 3))),
    missing_predictor = model,
    missing_data = list(original_row = 1:3, observed_y = c(TRUE, FALSE, TRUE),
                        predictors = list(x = list(original_row = 2L)))
  )
  list(spec = spec, mi_setup = list(variable = "x"),
       response_drop = list(original_row = c(2L, 4L, 7L)))
}

w23b_prepare <- function(inputs) do.call(drm_julia_finite_joint_payload, inputs)

w23b_result <- function(kind = "ordinal") {
  prepared <- w23b_prepare(w23b_inputs(kind))
  p <- prepared$payload
  ord <- kind == "ordinal"
  blocks <- c("mu", "mu", "sigma", rep(if (ord) "rawcut_x" else "mi_x", 2))
  terms <- c("one", "score", "one", if (ord) c("cut1", "log_spacing2") else c("b:one", "c:one"))
  nm <- paste0(blocks, "_", terms)
  se <- c(NA_real_, if (ord) sqrt(.25) else NaN, NA_real_)
  result <- list(
    schema = "joint_missing_finite_result_v1", coefficient_blocks = blocks,
    coefficient_terms = terms, coef_names = nm, coefficients = c(1, 2, 3, 0, 0),
    vcov = diag(5), vcov_names = nm, covariance_status = "observed_information_inverse",
    original_row = p$original_row, observed_y = p$observed_y, observed_x = p$observed_x,
    predictor_levels = p$levels, conditional_probabilities = rbind(c(1, 0, 0), c(.5, .5, 0), c(0, 0, 1)),
    ordinal = if (ord) list(labels = c("a|b", "b|c"), cutpoints = c(0, 1), theta_raw = c(0, 0)),
    imputation = list(
      variable = rep("x", 3), original_row = p$original_row, model_row = 1:3,
      observed = p$observed_x, estimate = c(1, if (ord) 1.5 else 1, 3),
      std_error = se, se_available = is.finite(se),
      source = c("observed", if (ord) "conditional_expected_score" else "conditional_modal_category", "observed"),
      uncertainty_status = c("ok", if (ord) "ok" else "route_conditional_se_unavailable", "ok")
    )
  )
  list(result = result, prepared = prepared)
}

w23b_contract <- function(f) drm_julia_finite_joint_contract(f$result, f$prepared)

# Apply one mutation at a time and require a cli diagnostic, not a base R error.
w23b_reject <- function(input, check, changes) {
  for (change in as.list(changes)) {
    x <- input
    eval(change, envir = environment())
    expect_error(check(x), class = "rlang_error", info = deparse1(change))
  }
}

test_that("finite preparation remaps rows and preserves masked values and design order", {
  for (kind in c("ordinal", "categorical")) {
    f <- w23b_result(kind)
    p <- f$prepared$payload
    expect_identical(p$original_row, c(2L, 4L, 7L))
    expect_identical(f$prepared$spec$missing_data$predictors$x$original_row, 4L)
    expect_identical(p$observed_x, c(TRUE, FALSE, TRUE))
    expect_identical(p$x, c(1, 1.7, 3))
    expect_identical(p$state_layout, "row_then_state")
    expect_identical(p$predictor_names, if (kind == "ordinal") character() else "one")
    out <- w23b_contract(f)
    expect_identical(out$raw_names, f$result$coef_names)
    expect_identical(dimnames(out$raw_vcov), rep(list(out$raw_names), 2))
    expect_equal(out$imputation$estimate[2], if (kind == "ordinal") 1.5 else 1)
  }
  a <- w23b_inputs()
  a$spec$missing_predictor$X <- cbind(z = -1:1)
  a$spec$X$mu[1, 1] <- 1e8
  a$spec$missing_predictor$X_mu_state[1, 1] <- 1e8 + 1e-5
  expect_identical(w23b_prepare(a)$payload$predictor_names, "z")
})

test_that("finite preparation rejects invalid identifiers, masks, codes and row maps before coercion", {
  w23b_reject(w23b_inputs(), w23b_prepare, expression(
    x$spec <- NULL,
    x$spec$missing_predictor$family <- c("ordinal", "categorical"),
    x$spec$missing_predictor$family <- NA_character_,
    x$spec$missing_predictor$random <- TRUE,
    x$spec$missing_predictor$random <- list(enabled = TRUE),
    x$spec$missing_predictor$structured <- list(enabled = TRUE),
    x$mi_setup$variable <- "z",
    x$spec$missing_predictor$variable <- x$mi_setup$variable <- "",
    x$spec$missing_predictor$levels <- c("a", "b"),
    x$spec$missing_predictor$levels[1] <- NA_character_,
    x$spec$missing_predictor$levels[1] <- "b",
    x$spec$missing_predictor$levels[1] <- "",
    x$spec$missing_predictor$levels <- 1:3,
    x$response_drop$original_row[1] <- 0,
    x$response_drop$original_row[1] <- 4,
    x$response_drop$original_row[1] <- 2^32,
    x$spec$missing_data$original_row[1] <- 1.5,
    x$spec$missing_data$original_row[1] <- NA_integer_,
    x$spec$missing_data$original_row <- integer(),
    x$spec$missing_data$predictors$x$original_row <- 4L,
    x$spec$missing_data$predictors$x <- FALSE,
    x$spec$missing_data$observed_y <- c(TRUE, NA, TRUE),
    x$spec$missing_predictor$observed[2] <- 2,
    x$spec$missing_predictor$observed <- "TRUE",
    x$spec$missing_predictor$observed <- matrix(1L, 3),
    x$spec$missing_predictor$observed <- TRUE,
    x$spec$missing_predictor$x <- 1:2,
    x$spec$missing_predictor$x <- matrix(1:3),
    x$spec$missing_predictor$x <- as.character(1:3),
    x$spec$missing_predictor$x[1] <- 1.5,
    x$spec$missing_predictor$x[1] <- NA_real_,
    x$spec$missing_predictor$x[1] <- Inf,
    x$spec$missing_predictor$x[1] <- 4,
    x$spec$y <- matrix(1:3),
    x$spec$y <- 1:2,
    x$spec$y[1] <- Inf
  ))
})

test_that("design widths, names, state order and intercept rules match Julia", {
  w23b_reject(w23b_inputs(), w23b_prepare, expression(
    x$spec$X$sigma <- 1:3,
    x$spec$X$sigma <- matrix(1, 3),
    x$spec$X$sigma <- cbind(one = 1:2),
    x$spec$X$sigma <- matrix(numeric(), 3, 0),
    x$spec$X$sigma[1] <- "1",
    x$spec$X$mu[2, 1] <- NaN,
    colnames(x$spec$X$mu) <- colnames(x$spec$missing_predictor$X_mu_state) <- c("a", "a"),
    colnames(x$spec$X$sigma) <- "",
    colnames(x$spec$missing_predictor$X_mu_state) <- c("score", "one"),
    x$spec$missing_predictor$X_mu_state <- x$spec$X$mu,
    x$spec$missing_predictor$X_mu_state[4, 1] <- Inf,
    x$spec$missing_predictor$X_mu_state[1, 2] <- 2,
    x$spec$missing_predictor$X <- cbind(z = rep(1, 3)),
    x$spec$missing_predictor$X <- cbind(a = c(1, 0, 1), b = c(0, 1, 0)),
    x$spec$missing_predictor$X <- cbind(z = c(0, NA, 1)),
    x$spec$missing_predictor$X <- matrix(1:3)
  ))
  w23b_reject(w23b_inputs("categorical"), w23b_prepare, expression(
    x$spec$missing_predictor$X <- matrix(numeric(), 3, 0)
  ))
})

test_that("finite contracts validate both schemas and raw coefficient and covariance axes", {
  w23b_reject(w23b_result(), w23b_contract, expression(
    x$prepared$payload$schema <- "joint_missing_v1",
    x$prepared$payload$predictor <- NULL,
    x$prepared$payload$levels[1] <- "b",
    x$prepared$payload$state_layout <- "state_then_row",
    x$prepared$payload$options <- list(other = 1),
    x$prepared$payload$options$g_tol <- 0,
    x$prepared$payload$options$g_tol <- Inf,
    x$prepared$payload$X_mu <- NULL,
    x$prepared$payload$extra <- 1,
    x$prepared$payload$mu_names <- "one",
    x$result$schema <- "joint_missing_result_v1",
    x$result <- c(x$result, list(schema = x$result$schema)),
    x$result$coefficient_terms <- NULL,
    x$result$coefficient_blocks <- rev(x$result$coefficient_blocks),
    x$result$coefficient_terms <- rev(x$result$coefficient_terms),
    x$result$coef_names <- rev(x$result$coef_names),
    x$result$coefficients <- matrix(1:5),
    x$result$coefficients <- 1:4,
    x$result$coefficients <- as.character(1:5),
    x$result$coefficients[2] <- NaN,
    names(x$result$coefficients) <- rev(x$result$coef_names),
    x$result$vcov <- matrix(1:25, 1),
    x$result$vcov <- array(diag(5), c(5, 5, 1)),
    x$result$vcov <- matrix("1", 5, 5),
    x$result$vcov[1, 2] <- .1,
    { x$result$vcov[1, 1] <- 1e15; x$result$vcov[2, 3] <- .1 },
    x$result$vcov[1, 1] <- -1,
    x$result$vcov[2, 2] <- NA_real_,
    x$result$vcov[1, 1] <- Inf,
    x$result$vcov_names <- rev(x$result$vcov_names),
    rownames(x$result$vcov) <- rev(x$result$coef_names),
    colnames(x$result$vcov) <- rev(x$result$coef_names),
    x$result$covariance_status <- "unknown"
  ))
})

test_that("failed information matrices retain explicit unavailable uncertainty", {
  for (status in c("hessian_unavailable", "hessian_not_positive_definite")) {
    f <- w23b_result()
    f$result$covariance_status <- status
    f$result$vcov[] <- NaN
    f$result$imputation$uncertainty_status[] <- if (status == "hessian_unavailable") {
      "sdreport_failed"
    } else "sdreport_non_pd_hessian"
    f$result$imputation$std_error[] <- NaN
    f$result$imputation$se_available[] <- FALSE
    expect_true(all(is.na(w23b_contract(f)$raw_vcov)))
    w23b_reject(f, w23b_contract, expression(
      x$result$vcov[1, 1] <- 1,
      x$result$imputation$uncertainty_status[1] <- "ok",
      x$result$imputation$std_error[1] <- Inf
    ))
  }
})

test_that("posterior rows, cutpoints, and imputation metadata must agree", {
  w23b_reject(w23b_result(), w23b_contract, expression(
    x$result$original_row <- rev(x$result$original_row),
    x$result$observed_x <- matrix(x$result$observed_x),
    x$result$observed_y[1] <- FALSE,
    x$result$conditional_probabilities <- diag(2),
    x$result$conditional_probabilities <- matrix("0", 3, 3),
    x$result$conditional_probabilities[2, 2] <- NaN,
    x$result$conditional_probabilities[2, ] <- c(-.1, .6, .5),
    x$result$conditional_probabilities[2, 1] <- .6,
    x$result$conditional_probabilities[1, ] <- c(0, 1, 0),
    x$result$predictor_levels <- rev(x$result$predictor_levels),
    colnames(x$result$conditional_probabilities) <- rev(x$result$predictor_levels),
    x$result$ordinal <- NULL,
    x$result$ordinal$labels <- rev(x$result$ordinal$labels),
    x$result$ordinal$theta_raw[1] <- NA_real_,
    x$result$ordinal$theta_raw <- matrix(c(0, 0)),
    x$result$ordinal$theta_raw <- c("0", "0"),
    x$result$ordinal$theta_raw[2] <- 1,
    x$result$ordinal$cutpoints <- 0,
    x$result$ordinal$cutpoints <- c(0, Inf),
    x$result$ordinal$cutpoints <- c(0, 2),
    x$result$coefficients[5] <- 1000,
    x$result$imputation$original_row[1] <- 1L,
    x$result$imputation$model_row <- 3:1,
    x$result$imputation$observed[1] <- FALSE,
    x$result$imputation$source[2] <- "observed",
    x$result$imputation$estimate <- matrix(x$result$imputation$estimate),
    x$result$imputation$estimate[2] <- 2,
    x$result$imputation$std_error[2] <- .4,
    x$result$imputation$se_available[2] <- FALSE,
    x$result$imputation$uncertainty_status[1] <- "sdreport_failed",
    x$result$imputation <- c(x$result$imputation, list(observed = x$result$observed_x))
  ))
  w23b_reject(w23b_result("categorical"), w23b_contract, expression(
    x$result$ordinal <- list(),
    x$result$imputation$estimate[2] <- 2,
    x$result$imputation$std_error[1] <- -Inf,
    x$result$imputation$uncertainty_status[1] <- "route_conditional_se_unavailable"
  ))
})

test_that("prediction recodes by fitted labels, guarding flags and missing placeholders", {
  args <- list(data = data.frame(x = factor(c("c", NA, "a"), levels = c("c", "a"))),
               variable = "x", levels = c("a", "b", "c"), ordered = TRUE, allow_missing = TRUE)
  convert <- function(a) do.call(drm_julia_finite_factor_data, a)
  got <- convert(args)
  expect_identical(got$x, ordered(c("c", "a", "a"), levels = args$levels))
  expect_true(is.na(args$data$x[2]))
  single <- args
  single$data <- data.frame(x = I(matrix(c("c", NA, "a"), ncol = 1L)))
  expect_identical(convert(single)$x, got$x)
  w23b_reject(args, convert, expression(
    x$data <- list(x = "a"),
    x$data <- data.frame(y = "a"),
    x$data <- data.frame(x = "a", x = "b", check.names = FALSE),
    x$data <- data.frame(x = I(matrix("a", 2, 2))),
    x$data <- data.frame(x = "other"),
    x$variable <- NA_character_,
    x$variable <- c("x", "y"),
    x$ordered <- NA,
    x$ordered <- 1L,
    x$allow_missing <- c(TRUE, FALSE),
    x$allow_missing <- FALSE,
    x$levels <- c("a", "c"),
    x$levels[2] <- "a",
    x$levels[2] <- NA_character_,
    x$levels[2] <- "",
    x$levels <- 1:3
  ))
})
