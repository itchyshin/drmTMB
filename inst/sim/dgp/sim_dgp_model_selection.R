phase18_ms_number <- function(x, name, positive = FALSE, whole = FALSE) {
  ok <- is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    length(x) == 1L && is.finite(x)
  if (ok && positive) ok <- x > 0
  if (ok && whole) ok <- x == trunc(x) && x <= .Machine$integer.max
  if (!ok) {
    requirement <- if (whole) {
      "one positive whole number within the integer range"
    } else if (positive) {
      "one positive finite number"
    } else {
      "one finite number"
    }
    stop("`", name, "` must be ", requirement, ".", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_na_number <- function(x) {
  is.numeric(x) && !is.object(x) && is.null(dim(x)) &&
    length(x) == 1L && is.na(x) && !is.nan(x)
}

phase18_ms_spec <- function() {
  data.frame(
    scenario = c("normal_tail", "heavy_tail", "nb2_counts", "extra_zeros",
                 "constant_sigma", "sigma_signal"),
    candidate_set = c("gaussian_student", "gaussian_student", "nb2_zinb2",
                      "nb2_zinb2", "sigma_formula", "sigma_formula"),
    selection_target = c("Gaussian", "Student-t", "NB2", "ZINB2",
                         "sigma ~ 1", "sigma ~ x"),
    response_family = c("gaussian", "student", "nbinom2", "zinb2",
                        "gaussian", "gaussian"),
    stringsAsFactors = FALSE
  )
}

phase18_ms_validate_spec <- function(scenario, candidate_set, selection_target,
                                     response_family) {
  values <- list(scenario = scenario, candidate_set = candidate_set,
                 selection_target = selection_target,
                 response_family = response_family)
  spec <- phase18_ms_spec()
  for (key in names(values)) {
    value <- values[[key]]
    if (!is.character(value) || !is.null(dim(value)) || length(value) != 1L ||
        is.na(value) || !nzchar(trimws(value)) || !value %in% spec[[key]]) {
      if (key == "candidate_set") {
        stop("Unknown model-selection candidate set. Check `candidate_set`.",
             call. = FALSE)
      }
      stop("Invalid model-selection `", key, "`.", call. = FALSE)
    }
  }
  index <- match(scenario, spec$scenario)
  for (key in names(values)[-1L]) {
    if (values[[key]] != spec[[key]][index]) {
      stop("`", key, "` is inconsistent with `scenario`.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

phase18_ms_validate_nu <- function(x, inactive = FALSE) {
  if (inactive && phase18_ms_na_number(x)) return(invisible(x))
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) ||
      length(x) != 1L || is.na(x) || x <= 2) {
    stop("`student_nu` must be above 2 or `Inf`.", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_validate_zi <- function(x) {
  phase18_ms_number(x, "zi_prob")
  if (x < 0 || x >= 1) {
    stop("`zi_prob` must be in [0, 1).", call. = FALSE)
  }
  invisible(x)
}

phase18_ms_validate_metadata <- function(seed, cell_id, replicate) {
  if (!is.null(seed)) phase18_ms_number(seed, "seed", TRUE, TRUE)
  if (!is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L ||
      (!is.na(cell_id) && !nzchar(trimws(cell_id)))) {
    stop("`cell_id` must be one non-empty character string or NA_character_.",
         call. = FALSE)
  }
  if (!phase18_ms_na_number(replicate)) {
    phase18_ms_number(replicate, "replicate", TRUE, TRUE)
  }
  invisible(TRUE)
}

phase18_ms_pair <- function(x, name, inactive = FALSE) {
  if (!is.numeric(x) || is.object(x) || !is.null(dim(x)) || length(x) != 2L) {
    stop("`", name, "` must be a numeric pair.", call. = FALSE)
  }
  if (!is.null(names(x)) &&
      (anyNA(names(x)) || anyDuplicated(names(x)) ||
       !setequal(names(x), c("(Intercept)", "x")))) {
    stop("`", name, "` must have names `(Intercept)` and `x`.", call. = FALSE)
  }
  if (inactive && all(is.na(x) & !is.nan(x))) {
    return(c("(Intercept)" = NA_real_, x = NA_real_))
  }
  if (any(!is.finite(x))) {
    stop("`", name, "` must contain finite coefficients.", call. = FALSE)
  }
  phase18_named_pair(x, c("(Intercept)", "x"), name)
}

phase18_model_selection_conditions <- function(
    n_continuous = 140L,
    n_count = 160L,
    beta_mu_intercept = 0.25,
    beta_mu_x = 0.60,
    beta_sigma_intercept = -0.35,
    sigma_slope = 0.45,
    student_nu = 5,
    count_intercept = log(2.6),
    count_slope = 0.45,
    count_sigma = 0.70,
    zi_prob = 0.28) {
  phase18_ms_number(n_continuous, "n_continuous", TRUE, TRUE)
  phase18_ms_number(n_count, "n_count", TRUE, TRUE)
  phase18_ms_number(beta_mu_intercept, "beta_mu_intercept")
  phase18_ms_number(beta_mu_x, "beta_mu_x")
  phase18_ms_number(beta_sigma_intercept, "beta_sigma_intercept")
  phase18_ms_number(sigma_slope, "sigma_slope")
  phase18_ms_validate_nu(student_nu)
  if (!is.finite(student_nu)) {
    stop("`student_nu` must be finite for the heavy-tail condition.",
         call. = FALSE)
  }
  phase18_ms_number(count_intercept, "count_intercept")
  phase18_ms_number(count_slope, "count_slope")
  phase18_ms_number(count_sigma, "count_sigma", TRUE)
  phase18_ms_validate_zi(zi_prob)

  spec <- phase18_ms_spec()
  rows <- lapply(seq_len(nrow(spec)), function(i) {
    continuous <- spec$candidate_set[i] != "nb2_zinb2"
    phase18_model_selection_condition_row(
      scenario = spec$scenario[i],
      candidate_set = spec$candidate_set[i],
      selection_target = spec$selection_target[i],
      response_family = spec$response_family[i],
      n = if (continuous) n_continuous else n_count,
      beta_mu_intercept = if (continuous) beta_mu_intercept else NA_real_,
      beta_mu_x = if (continuous) beta_mu_x else NA_real_,
      beta_sigma_intercept = if (continuous) beta_sigma_intercept else NA_real_,
      sigma_slope = if (!continuous) NA_real_ else if (i == 6L) sigma_slope else 0,
      student_nu = if (!continuous) NA_real_ else if (i == 2L) student_nu else Inf,
      count_intercept = if (continuous) NA_real_ else count_intercept,
      count_slope = if (continuous) NA_real_ else count_slope,
      count_sigma = if (continuous) NA_real_ else count_sigma,
      zi_prob = if (i == 4L) zi_prob else 0
    )
  })
  out <- do.call(rbind, rows)
  out$cell_id <- sprintf("model_selection_%03d", seq_len(nrow(out)))
  out <- out[c("cell_id", setdiff(names(out), "cell_id"))]
  row.names(out) <- NULL
  out
}

phase18_model_selection_condition_row <- function(
    scenario,
    candidate_set,
    selection_target,
    response_family,
    n,
    beta_mu_intercept,
    beta_mu_x,
    beta_sigma_intercept,
    sigma_slope,
    student_nu,
    count_intercept,
    count_slope,
    count_sigma,
    zi_prob) {
  phase18_ms_validate_spec(scenario, candidate_set, selection_target,
                           response_family)
  phase18_ms_number(n, "n", TRUE, TRUE)
  continuous <- candidate_set != "nb2_zinb2"
  continuous_values <- list(beta_mu_intercept = beta_mu_intercept,
                            beta_mu_x = beta_mu_x,
                            beta_sigma_intercept = beta_sigma_intercept,
                            sigma_slope = sigma_slope)
  count_values <- list(count_intercept = count_intercept,
                       count_slope = count_slope, count_sigma = count_sigma)
  for (key in names(continuous_values)) {
    value <- continuous_values[[key]]
    if (continuous || !phase18_ms_na_number(value)) {
      phase18_ms_number(value, key)
    }
  }
  for (key in names(count_values)) {
    value <- count_values[[key]]
    if (!continuous || !phase18_ms_na_number(value)) {
      phase18_ms_number(value, key, positive = key == "count_sigma")
    }
  }
  phase18_ms_validate_nu(student_nu, inactive = !continuous)
  if (response_family == "student" && !is.finite(student_nu)) {
    stop("`student_nu` must be finite for a Student-t response.", call. = FALSE)
  }
  phase18_ms_validate_zi(zi_prob)
  data.frame(
    scenario = scenario,
    candidate_set = candidate_set,
    selection_target = selection_target,
    response_family = response_family,
    n = as.integer(n),
    beta_mu_intercept = beta_mu_intercept,
    beta_mu_x = beta_mu_x,
    beta_sigma_intercept = beta_sigma_intercept,
    sigma_slope = sigma_slope,
    student_nu = student_nu,
    count_intercept = count_intercept,
    count_slope = count_slope,
    count_sigma = count_sigma,
    zi_prob = zi_prob,
    stringsAsFactors = FALSE
  )
}

phase18_dgp_model_selection_cell <- function(cell, seed, cell_id, replicate) {
  if (!is.data.frame(cell) || nrow(cell) != 1L) {
    stop("`cell` must be a one-row data frame.", call. = FALSE)
  }
  required <- names(formals(phase18_model_selection_condition_row))
  missing_columns <- setdiff(required, names(cell))
  if (length(missing_columns)) {
    stop("`cell` must contain ", paste(missing_columns, collapse = ", "),
         ".", call. = FALSE)
  }
  # Registry cells can legitimately have two cell_id columns. Only columns
  # actually read from the condition must be unambiguous.
  ambiguous <- required[vapply(required, function(key) {
    sum(names(cell) == key, na.rm = TRUE) != 1L
  }, logical(1L))]
  if (length(ambiguous)) {
    stop("`cell` has ambiguous required columns: ",
         paste(ambiguous, collapse = ", "), ".", call. = FALSE)
  }
  values <- lapply(required, function(key) {
    value <- cell[[key]]
    if (!is.atomic(value) || !is.null(dim(value)) || length(value) != 1L) {
      stop("`cell$", key, "` must be a scalar column.", call. = FALSE)
    }
    value[[1L]]
  })
  names(values) <- required
  # Validate individual fields before c() can coerce logical or character data.
  checked <- do.call(phase18_model_selection_condition_row, values)
  phase18_dgp_model_selection(
    scenario = checked$scenario[[1L]],
    candidate_set = checked$candidate_set[[1L]],
    selection_target = checked$selection_target[[1L]],
    response_family = checked$response_family[[1L]],
    n = values$n,
    beta_mu = c("(Intercept)" = values$beta_mu_intercept, x = values$beta_mu_x),
    beta_sigma = c("(Intercept)" = values$beta_sigma_intercept,
                   x = values$sigma_slope),
    student_nu = values$student_nu,
    count_beta = c("(Intercept)" = values$count_intercept, x = values$count_slope),
    count_sigma = values$count_sigma,
    zi_prob = values$zi_prob,
    seed = seed,
    cell_id = cell_id,
    replicate = replicate
  )
}

phase18_dgp_model_selection <- function(
    scenario,
    candidate_set,
    selection_target,
    response_family,
    n,
    beta_mu = c("(Intercept)" = 0.25, x = 0.60),
    beta_sigma = c("(Intercept)" = -0.35, x = 0),
    student_nu = Inf,
    count_beta = c("(Intercept)" = log(2.6), x = 0.45),
    count_sigma = 0.70,
    zi_prob = 0,
    seed = NULL,
    cell_id = NA_character_,
    replicate = NA_integer_) {
  phase18_ms_number(n, "n", TRUE, TRUE)
  phase18_ms_validate_spec(scenario, candidate_set, selection_target,
                           response_family)
  phase18_ms_validate_metadata(seed, cell_id, replicate)
  continuous_set <- candidate_set %in% c("gaussian_student", "sigma_formula")
  count_set <- candidate_set == "nb2_zinb2"
  beta_mu <- phase18_ms_pair(beta_mu, "beta_mu", inactive = count_set)
  beta_sigma <- phase18_ms_pair(beta_sigma, "beta_sigma", inactive = count_set)
  count_beta <- phase18_ms_pair(count_beta, "count_beta", inactive = continuous_set)
  phase18_ms_validate_nu(student_nu, inactive = count_set)
  if (response_family == "student" && !is.finite(student_nu)) {
    stop("`student_nu` must be finite for a Student-t response.", call. = FALSE)
  }
  if (count_set || !phase18_ms_na_number(count_sigma)) {
    phase18_ms_number(count_sigma, "count_sigma", TRUE)
  }
  phase18_ms_validate_zi(zi_prob)
  if (count_set) {
    size <- 1 / count_sigma^2
    if (!is.finite(size) || size <= 0) {
      stop("`count_sigma` must yield a positive finite negative-binomial size.",
           call. = FALSE)
    }
    beta_mu <- c("(Intercept)" = NA_real_, x = NA_real_)
    beta_sigma <- c("(Intercept)" = NA_real_, x = NA_real_)
    student_nu <- NA_real_
  } else {
    count_beta <- c("(Intercept)" = NA_real_, x = NA_real_)
    count_sigma <- NA_real_
    zi_prob <- 0
  }

  draw <- function() {
    x <- stats::rnorm(n)
    dat <- data.frame(x = x, cell_id = cell_id, replicate = replicate,
                      stringsAsFactors = FALSE)
    if (continuous_set) {
      eta_mu <- unname(beta_mu[["(Intercept)"]] + beta_mu[["x"]] * x)
      eta_sigma <- unname(beta_sigma[["(Intercept)"]] + beta_sigma[["x"]] * x)
      sigma <- exp(eta_sigma)
      if (any(!is.finite(eta_mu))) {
        stop("`beta_mu` produced a non-finite mean.", call. = FALSE)
      }
      if (any(!is.finite(sigma) | sigma <= 0)) {
        stop("`beta_sigma` must yield positive finite standard deviations.",
             call. = FALSE)
      }
      if (response_family == "student") {
        y <- eta_mu + sigma * stats::rt(n, df = student_nu)
      } else {
        y <- stats::rnorm(n, mean = eta_mu, sd = sigma)
      }
      if (any(!is.finite(y))) {
        stop("Generated responses must be finite.", call. = FALSE)
      }
      dat$y <- y
      dat$mu <- eta_mu
      dat$sigma <- sigma
    } else {
      eta_mu <- unname(count_beta[["(Intercept)"]] + count_beta[["x"]] * x)
      mu <- exp(eta_mu)
      if (any(!is.finite(mu) | mu <= 0)) {
        stop("`count_beta` must yield positive finite count means.", call. = FALSE)
      }
      count <- stats::rnbinom(n, size = size, mu = mu)
      if (any(!is.finite(count) | count < 0 | count > .Machine$integer.max)) {
        stop("Generated counts must be finite and within the integer range.",
             call. = FALSE)
      }
      count <- as.integer(count)
      structural_zero <- stats::runif(n) < zi_prob
      count[structural_zero] <- 0L
      dat$count <- count
      dat$mu <- mu
      dat$sigma <- count_sigma
      dat$structural_zero <- structural_zero
    }
    attr(dat, "truth") <- list(
      surface = "model_selection",
      scenario = scenario,
      candidate_set = candidate_set,
      selection_target = selection_target,
      response_family = response_family,
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      student_nu = student_nu,
      count_beta = count_beta,
      count_sigma = count_sigma,
      zi_prob = zi_prob,
      n = n
    )
    dat
  }
  if (is.null(seed)) draw() else phase18_with_seed(seed, draw)
}
