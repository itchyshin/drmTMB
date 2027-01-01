source_wave14b_q1 <- function(env = parent.frame()) {
  paths <- c(
    "sim/R/sim_registry.R",
    "sim/R/sim_utils.R",
    "sim/R/sim_runner.R",
    "sim/R/sim_aggregate.R",
    "sim/R/sim_uncertainty.R",
    "sim/dgp/sim_dgp_count_structured_q1.R",
    "sim/fit/sim_summarise_count_structured_q1.R",
    "sim/dgp/sim_dgp_poisson_phylo_q1.R",
    "sim/fit/sim_summarise_poisson_phylo_q1.R",
    "sim/dgp/sim_dgp_nbinom2_phylo_q1.R",
    "sim/fit/sim_summarise_nbinom2_phylo_q1.R"
  )
  for (path in paths) {
    source(system.file(path, package = "drmTMB", mustWork = TRUE), local = env)
  }
  invisible(env)
}

wave14b_bad_argument <- function(fun, args, name, values, pattern = name) {
  for (value in values) {
    current <- args
    current[name] <- list(value)
    expect_error(
      do.call(fun, current),
      pattern,
      info = paste(name, paste(deparse(value), collapse = " "))
    )
  }
  invisible(NULL)
}

wave14b_bad_numbers <- function() {
  list(
    NULL, numeric(), "1", TRUE, list(1), NA_real_, NaN,
    Inf, -Inf, matrix(1), 1 + 1i
  )
}

wave14b_bad_scalars <- function() {
  c(wave14b_bad_numbers(), list(c(1, 2)))
}

wave14b_bad_counts <- function() {
  c(
    wave14b_bad_scalars(),
    list(0, -1, 1.5, .Machine$integer.max + 1)
  )
}

wave14b_cases <- function(env) {
  list(
    structured_poisson = list(
      dgp = env$phase18_dgp_count_structured_q1,
      summarise = env$phase18_summarise_count_structured_q1_fit,
      args = list(
        family = "poisson", structured_type = "animal",
        n_level = 4L, n_per_level = 3L, seed = 814L
      ),
      parameter = c("mu:(Intercept)", "mu:x", "sd:mu:animal(1 | id)")
    ),
    structured_nb2 = list(
      dgp = env$phase18_dgp_count_structured_q1,
      summarise = env$phase18_summarise_count_structured_q1_fit,
      args = list(
        family = "nbinom2", structured_type = "relmat",
        n_level = 4L, n_per_level = 3L, seed = 815L
      ),
      parameter = c(
        "mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z",
        "sd:mu:relmat(1 | id)"
      )
    ),
    poisson = list(
      dgp = env$phase18_dgp_poisson_phylo_q1,
      summarise = env$phase18_summarise_poisson_phylo_q1_fit,
      args = list(n_species = 4L, n_per_species = 3L, seed = 816L),
      parameter = c("mu:(Intercept)", "mu:x", "sd:mu:phylo(1 | species)")
    ),
    nb2 = list(
      dgp = env$phase18_dgp_nbinom2_phylo_q1,
      summarise = env$phase18_summarise_nbinom2_phylo_q1_fit,
      args = list(
        n_species = 4L, n_per_species = 3L,
        tree_shape = "mildly_uneven", seed = 817L
      ),
      parameter = c(
        "mu:(Intercept)", "mu:x", "sigma:(Intercept)", "sigma:z",
        "sd:mu:phylo(1 | species)", "comparator:sd:mu:(1 | species)"
      )
    )
  )
}

wave14b_mock_methods <- function(env) {
  # Keep S3 methods and diagnostic doubles in the sourced scripts' environment.
  env$coef.wave14b_q1_mock <- function(object, dpar, ...) {
    if (isTRUE(object$fail_coef)) {
      stop("coefficient extraction failed")
    }
    object[["coefficients"]][[dpar]]
  }
  env$nobs.wave14b_q1_mock <- function(object, ...) {
    if (isTRUE(object$fail_nobs)) {
      stop("nobs extraction failed")
    }
    object[["observations"]]
  }
  env$summary.wave14b_q1_mock <- function(object, ...) {
    if (isTRUE(object$fail_summary)) {
      stop("summary extraction failed")
    }
    list(coefficients = object[["coefficient_table"]])
  }
  env$profile_targets <- function(fit) {
    if (isTRUE(fit$fail_diagnostics)) {
      stop("targets unavailable")
    }
    fit[["targets"]]
  }
  env$check_drm <- function(fit) {
    if (isTRUE(fit$fail_diagnostics)) {
      stop("diagnostics unavailable")
    }
    fit[["diagnostics"]]
  }
  invisible(env)
}

wave14b_mock_fit <- function(truth, parameter) {
  sd_parameter <- paste0("sd:mu:", names(truth$sd))
  diagnostic_type <- if (is.null(truth$structured_type)) {
    "phylo"
  } else {
    truth$structured_type
  }
  structure(
    list(
      coefficients = list(
        mu = truth$beta_mu,
        sigma = truth$beta_sigma
      ),
      sdpars = list(mu = truth$sd),
      opt = list(convergence = 0L),
      sdr = list(pdHess = TRUE),
      observations = 12L,
      coefficient_table = data.frame(
        std_error = rep(0.125, length(parameter)),
        row.names = parameter
      ),
      targets = data.frame(
        parm = sd_parameter,
        profile_ready = TRUE,
        tmb_parameter = "log_sd_phylo",
        stringsAsFactors = FALSE
      ),
      diagnostics = data.frame(
        check = c(
          paste0(diagnostic_type, "_mu_diagnostics"),
          "hessian_positive_definite",
          "random_effect_sd_boundary",
          "standard_errors_finite",
          "positive_scale"
        ),
        status = rep("ok", 5L),
        message = rep("available", 5L),
        stringsAsFactors = FALSE
      )
    ),
    class = c("wave14b_q1_mock", "drmTMB")
  )
}

test_that("Wave 14b condition grids reject malformed vectors without truncating", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  grids <- list(
    env$phase18_count_structured_q1_conditions,
    env$phase18_poisson_phylo_q1_conditions,
    env$phase18_nbinom2_phylo_q1_conditions
  )
  for (grid in grids) {
    fields <- names(formals(grid))
    numeric_fields <- setdiff(
      fields, c("family", "structured_type", "geometry", "tree_shape")
    )
    for (field in numeric_fields) {
      wave14b_bad_argument(
        grid, list(), field,
        c(wave14b_bad_numbers(), list(c(3, NA_real_), c(3, Inf)))
      )
    }
    for (field in intersect(
      fields, c("n_level", "n_per_level", "n_species", "n_per_species")
    )) {
      wave14b_bad_argument(
        grid, list(), field,
        list(0, -1, c(4, 2.5), .Machine$integer.max + 1)
      )
    }
    for (field in intersect(fields, c("mean_count", "sigma_baseline"))) {
      wave14b_bad_argument(grid, list(), field, list(0, -1, c(1, 0)))
    }
    for (field in intersect(fields, c("sd_structured", "sd_phylo"))) {
      wave14b_bad_argument(grid, list(), field, list(-1, c(0.25, -0.1)))
    }
    for (field in intersect(
      fields, c("family", "structured_type", "geometry", "tree_shape")
    )) {
      wave14b_bad_argument(
        grid, list(), field,
        list(NULL, character(), 1, TRUE, NA_character_, "", "bad", list("bad"))
      )
    }
    out <- grid()
    expect_s3_class(out, "data.frame")
    expect_gt(nrow(out), 0L)
    expect_false(anyNA(out))
  }

  structured <- env$phase18_count_structured_q1_conditions
  expect_error(structured(n_level = c(2L, 5L)), "n_level")
  expect_error(structured(family = c("poisson", "zip")), "family")
  expect_error(structured(structured_type = c("animal", "other")), "structured_type")
  expect_error(structured(geometry = c("ring", "bad")), "geometry")
  expect_error(structured(matrix_decay = c(0.2, 1)), "matrix_decay")
  expect_error(structured(matrix_decay = -0.01), "matrix_decay")
  expect_error(structured(family = "pois"), "family")

  for (grid in grids[2:3]) {
    expect_error(grid(n_species = c(1L, 4L)), "n_species")
    expect_error(grid(tree_shape = c("balanced", NA_character_)), "tree_shape")
    expect_error(grid(tree_shape = c("balanced", "ladder")), "tree_shape")
    expect_true(0 %in% grid()$sd_phylo)
  }

  followup <- env$phase18_count_structured_q1_followup_conditions
  wave14b_bad_argument(
    followup, list(), "condition_set",
    list(NULL, NA_character_, "", "s", "bad", 1, c("all", "stable"))
  )
  expect_equal(nrow(followup()), 24L)
  expect_equal(nrow(followup("stable")), 10L)
  expect_equal(nrow(followup("stable_watch")), 2L)
  expect_equal(nrow(followup("boundary_stress")), 12L)
})

test_that("Wave 14b DGP guards reject invalid counts, metadata and coefficients", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  cases <- wave14b_cases(env)
  for (case in cases[c("structured_nb2", "poisson", "nb2")]) {
    fun <- case$dgp
    args <- case$args
    fields <- names(formals(fun))
    for (field in intersect(
      fields, c("n_level", "n_per_level", "n_species", "n_per_species")
    )) {
      wave14b_bad_argument(fun, args, field, wave14b_bad_counts())
      absent <- args
      absent[[field]] <- NULL
      expect_error(do.call(fun, absent), field)
    }
    for (field in intersect(fields, c("sd_structured", "sd_phylo"))) {
      wave14b_bad_argument(
        fun, args, field, c(wave14b_bad_scalars(), list(-0.1))
      )
    }
    for (field in intersect(fields, c("beta_mu", "beta_sigma"))) {
      wave14b_bad_argument(
        fun, args, field,
        list(
          NULL, numeric(), 1, 1:3, "1", TRUE, list(1, 2),
          c(NA_real_, 1), c(1, NaN), c(Inf, 0), c(0, -Inf),
          matrix(c(1, 2)), c(a = 1, b = 2),
          stats::setNames(c(0, 1), c("x", "x"))
        )
      )
    }
    wave14b_bad_argument(
      fun, args, "seed",
      list(
        numeric(), TRUE, "1", list(1), c(1, 2), NA_integer_, NaN,
        Inf, -Inf, -1, 1.5, .Machine$integer.max + 1, matrix(1)
      )
    )
    wave14b_bad_argument(
      fun, args, "cell_id",
      list(NULL, 1, TRUE, character(), "", "  ", c("a", "b"), matrix("x"))
    )
    wave14b_bad_argument(
      fun, args, "replicate",
      list(NULL, "1", TRUE, numeric(), c(1, 2), -1, 0, 1.5, NaN, Inf, matrix(1))
    )
    expect_error(
      do.call(fun, utils::modifyList(
        args, list(beta_mu = c("(Intercept)" = 1000, x = 0))
      )),
      "beta_mu"
    )
    if ("beta_sigma" %in% fields) {
      expect_error(
        do.call(fun, utils::modifyList(
          args, list(beta_sigma = c("(Intercept)" = 1000, z = 0))
        )),
        "beta_sigma"
      )
    }
  }
})

test_that("Wave 14b structured choices, decay and coordinate labels are strict", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  case <- wave14b_cases(env)$structured_nb2
  fun <- case$dgp
  args <- case$args

  for (field in c("family", "structured_type", "geometry")) {
    wave14b_bad_argument(
      fun, args, field,
      list(NULL, TRUE, 1, character(), NA_character_, "", "bad", c("a", "b"))
    )
  }
  expect_error(fun("pois", "animal", 4L, 2L), "family")
  expect_error(fun("poisson", "ani", 4L, 2L), "structured_type")
  expect_error(fun("poisson", "animal", 4L, 2L, geometry = "ri"), "geometry")
  expect_error(fun("poisson", "animal", 2L, 2L), "at least 3")
  expect_error(fun("poisson", "animal", 4L, .Machine$integer.max), "integer")
  wave14b_bad_argument(
    fun, args, "matrix_decay",
    c(wave14b_bad_scalars(), list(-0.1, 1, 1.1))
  )

  labels <- paste0("id_", 1:5)
  coords <- env$phase18_count_structured_q1_coords
  for (bad in list(
    NULL, 1:3, character(), c("a", "b"), c("a", "b", NA_character_),
    c("a", "", "b"), c("a", "a", "b"), matrix(labels)
  )) {
    expect_error(coords(bad, "ring"), "level_names")
  }
  for (geometry in c("ring", "stretched", "clustered")) {
    xy <- coords(labels, geometry)
    expect_identical(rownames(xy), labels)
    expect_identical(dim(xy), c(5L, 2L))
    expect_true(all(is.finite(as.matrix(xy))))
  }
  expect_error(coords(labels, NULL), "geometry")
  expect_error(coords(labels, "ri"), "geometry")
  expect_error(env$phase18_count_structured_q1_group("other"), "structured_type")
  structure_fun <- env$phase18_count_structured_q1_structure
  expect_error(structure_fun("bad", labels, "ring", 0.2), "structured_type")
  expect_error(structure_fun("animal", labels, NULL, 0.2), "geometry")
  expect_error(structure_fun("relmat", labels, "ring", 1), "matrix_decay")
  expect_error(structure_fun("animal", NULL, "ring", 0.2), "level_names")
  identity_structure <- structure_fun("relmat", labels, "ring", 0)
  expect_equal(unname(identity_structure$K), diag(5))
  expect_equal(unname(identity_structure$Q), diag(5))
})

test_that("Wave 14b phylogenetic tree helpers validate shape and topology", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  for (family in c("poisson", "nbinom2")) {
    prefix <- paste0("phase18_", family, "_phylo_q1_")
    tree_fun <- env[[paste0(prefix, "tree")]]
    shape_fun <- env[[paste0(prefix, "tree_shape")]]
    correlation <- env[[paste0(prefix, "tip_correlation")]]
    dgp <- env[[paste0("phase18_dgp_", family, "_phylo_q1")]]

    for (bad in c(wave14b_bad_counts(), list(1L))) {
      expect_error(tree_fun(bad), "n_species")
    }
    for (bad in list(
      NULL, character(), NA_character_, TRUE, 1, "", "bal", "ladder",
      c("balanced", "mildly_uneven"), matrix("balanced")
    )) {
      expect_error(shape_fun(bad), "tree_shape")
      expect_error(tree_fun(4L, bad), "tree_shape")
      expect_error(dgp(4L, 2L, tree_shape = bad), "tree_shape")
    }
    expect_error(dgp(1L, 2L), "at least 2")
    expect_error(dgp(4L, .Machine$integer.max), "integer")
    expect_error(tree_fun(.Machine$integer.max), "node range")

    for (shape in c("balanced", "mildly_uneven")) {
      tree <- tree_fun(5L, shape)
      expect_s3_class(tree, "phylo")
      expect_equal(nrow(tree$edge), 8L)
      expect_equal(length(tree$edge.length), 8L)
      expect_true(all(tree$edge.length > 0))
      covariance <- correlation(tree)
      expect_equal(dim(covariance), c(5L, 5L))
      expect_equal(unname(diag(covariance)), rep(1, 5L))
      expect_equal(covariance, t(covariance))
    }

    for (bad in list(NULL, 1, list(), structure(list(), class = "phylo"))) {
      expect_error(correlation(bad), "tree")
    }
    tree <- tree_fun(4L)
    for (field in c("edge", "edge.length", "tip.label", "Nnode")) {
      broken <- tree
      broken[[field]] <- NULL
      expect_error(correlation(broken), "tree")
    }
    for (bad in list(-1, NA_real_, NaN, Inf)) {
      broken <- tree
      broken$edge.length[1L] <- bad
      expect_error(correlation(broken), "tree")
    }
    broken <- tree
    broken$tip.label[2L] <- broken$tip.label[1L]
    expect_error(correlation(broken), "tree")
    broken <- tree
    broken$edge[1L, 2L] <- 0L
    expect_error(correlation(broken), "tree")
    broken <- tree
    broken$edge[1L, 2L] <- broken$edge[2L, 2L]
    expect_error(correlation(broken), "tree")
  }
})

test_that("Wave 14b seeded DGP smoke calls preserve RNG and zero-SD boundaries", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  cases <- wave14b_cases(env)
  withr::local_seed(991L)
  for (case in cases) {
    before <- .Random.seed
    dat <- do.call(case$dgp, case$args)
    expect_identical(.Random.seed, before)
    again <- do.call(case$dgp, case$args)
    expect_identical(dat, again)
    expect_identical(.Random.seed, before)
    expect_equal(nrow(dat), 12L)
    expect_type(dat$count, "integer")
    expect_true(all(dat$count >= 0))
    expect_true(all(is.finite(dat$mu) & dat$mu > 0))
    expect_true(all(is.na(dat$cell_id)))
    expect_true(all(is.na(dat$replicate)))
    truth <- attr(dat, "truth")
    expect_named(truth$beta_mu, c("(Intercept)", "x"))

    args <- case$args
    sd_field <- if ("sd_structured" %in% names(formals(case$dgp))) {
      "sd_structured"
    } else {
      "sd_phylo"
    }
    args[[sd_field]] <- 0
    args$cell_id <- "wave14b"
    args$replicate <- 2L
    zero <- do.call(case$dgp, args)
    expect_equal(unname(attr(zero, "truth")$sd), 0)
    expect_equal(
      zero$eta_mu,
      unname(truth$beta_mu[["(Intercept)"]] + truth$beta_mu[["x"]] * zero$x)
    )
    expect_identical(unique(zero$cell_id), "wave14b")
    expect_identical(unique(zero$replicate), 2L)
    expect_identical(.Random.seed, before)

    args$seed <- NULL
    unseeded <- do.call(case$dgp, args)
    expect_equal(nrow(unseeded), 12L)
    expect_false(identical(.Random.seed, before))
  }
  spatial <- env$phase18_dgp_count_structured_q1(
    n_level = 6L, n_per_level = 2L, seed = 819L
  )
  expect_identical(attr(spatial, "truth")$family, "poisson")
  expect_identical(attr(spatial, "truth")$structured_type, "spatial")
  expect_equal(nrow(attr(spatial, "truth")$coords), 6L)
})

test_that("Wave 14b summaries validate fit, truth and optional arguments", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    truth <- attr(dat, "truth")
    fit <- wave14b_mock_fit(truth, case$parameter)
    fun <- case$summarise
    args <- list(fit = fit, truth = truth)

    wave14b_bad_argument(
      fun, args, "fit",
      list(NULL, 1, "fit", TRUE, list(), structure(1, class = "drmTMB"))
    )
    wave14b_bad_argument(
      fun, args, "truth",
      list(NULL, 1, list(), data.frame(x = 1), list(surface = "bad"))
    )
    for (field in intersect(
      names(truth),
      c(
        "beta_mu", "sd", "n_species", "n_per_species", "n_level",
        "n_per_level", "tree_shape", "geometry", "family", "group",
        "structured_type", "mean_count", "sigma_baseline", "matrix_decay",
        "comparator_sd"
      )
    )) {
      broken <- truth
      broken[[field]] <- NULL
      expect_error(fun(fit, broken), "truth")
    }
    if ("sigma:z" %in% case$parameter) {
      broken <- truth
      broken$beta_sigma <- NULL
      expect_error(fun(fit, broken), "truth")
    }
    broken <- truth
    broken$beta_mu[1L] <- Inf
    expect_error(fun(fit, broken), "truth")
    broken <- truth
    names(broken$sd) <- NULL
    expect_error(fun(fit, broken), "truth")
    broken <- truth
    broken$sd[] <- -1
    expect_error(fun(fit, broken), "truth")

    wave14b_bad_argument(
      fun, args, "profile_level",
      c(wave14b_bad_scalars(), list(0, 1, -0.1, 1.1))
    )
    wave14b_bad_argument(
      fun, args, "profile_args",
      list(NULL, 1, "bad", data.frame(x = 1), list(ystep = NA_real_),
           list(ystep = 0), list(ystep = Inf), list(ystep = c(1, 2)))
    )
    wave14b_bad_argument(
      fun, args, "profile_parameters",
      list(NULL, 1, TRUE, NA_character_, "", "  ", c("log_sd_phylo", NA_character_)),
      "parameters"
    )
    wave14b_bad_argument(
      fun, args, "warnings",
      list(NULL, 1, TRUE, NA_character_, list("bad"), matrix("bad"))
    )
    wave14b_bad_argument(
      fun, args, "elapsed",
      list(NULL, "1", -1, NaN, Inf, -Inf, c(1, 2), matrix(1))
    )
    wave14b_bad_argument(
      fun, args, "replicate",
      list(NULL, "1", 0, -1, 1.5, NaN, Inf, c(1, 2))
    )
    wave14b_bad_argument(
      fun, args, "cell_id",
      list(NULL, 1, "", " ", c("a", "b"), matrix("x"))
    )
  }
})

test_that("Wave 14b valid mock fits preserve parameter order, schema and types", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    truth <- attr(dat, "truth")
    fit <- wave14b_mock_fit(truth, case$parameter)
    is_nb_bundle <- identical(truth$surface, "nbinom2_phylo_q1")
    if (is_nb_bundle) {
      comparator <- fit
      comparator$sdpars$mu <- truth$comparator_sd
      fit <- list(target = fit, grouped_comparator = comparator)
    }
    out <- case$summarise(
      fit, dat, cell_id = "cell", replicate = 3L, elapsed = 0.25,
      warnings = c("first", "second")
    )
    expect_s3_class(out, "data.frame")
    expect_equal(nrow(out), length(case$parameter))
    expect_identical(out$parameter, case$parameter)
    expect_identical(unique(out$surface), truth$surface)
    expect_identical(unique(out$cell_id), "cell")
    expect_identical(unique(out$replicate), 3L)
    expect_identical(unique(out$warning_count), 2L)
    expect_identical(unique(out$warnings), "first | second")
    expect_identical(unique(out$elapsed), 0.25)
    expect_identical(unique(out$nobs), 12L)
    expect_type(out$estimate, "double")
    expect_type(out$std.error, "double")
    expect_type(out$error, "double")
    expect_type(out$pdHess, "logical")
    expect_type(out$converged, "logical")
    expect_true(all(out$pdHess))
    expect_true(all(out$converged))
    expect_equal(out$estimate, out$truth)
    expect_equal(out$error, rep(0, nrow(out)))
    target <- out$parameter_class != "grouped_comparator_sd"
    expect_equal(out$std.error[target], rep(0.125, sum(target)))
    expect_true(all(is.na(out$std.error[!target])))
    sd_row <- out$parameter_class %in% c("structured_sd", "phylo_sd")
    expect_identical(out$profile_target_status[sd_row], "ready")
    expect_identical(out$profile_target_parameter[sd_row], "log_sd_phylo")
    expect_identical(out$diagnostic_status[sd_row], "ok")
    expect_true(all(out$profile_target_status[!sd_row] == "unavailable"))
    expect_true(all(c(
      "profile.conf.low", "profile.conf.high", "profile.status",
      "profile.message", "diagnostic_status", "diagnostic_message"
    ) %in% names(out)))
    if (identical(truth$surface, "count_structured_q1")) {
      expect_true(all(out$fit_diagnostic_status == "ok"))
      expect_true(all(out$hessian_status == "ok"))
      expect_true(all(out$sd_boundary_status == "ok"))
    }
    if (is_nb_bundle) {
      expect_identical(out$comparator[!target], "ordinary_grouped")
      expect_true(all(out$comparator[target] == "phylo_q1"))
    }
  }
})

test_that("Wave 14b missing SDR and malformed Hessian flags are always logical", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    fit <- wave14b_mock_fit(attr(dat, "truth"), case$parameter)
    reference <- case$summarise(fit, dat)
    for (sdr in list(
      NULL, list(), list(pdHess = NULL), list(pdHess = NA),
      list(pdHess = NA_real_), list(pdHess = NaN), list(pdHess = Inf),
      list(pdHess = logical()), list(pdHess = c(TRUE, FALSE)),
      list(pdHess = FALSE), list(pdHess = TRUE), 1, "invalid"
    )) {
      partial <- fit
      partial["sdr"] <- list(sdr)
      out <- case$summarise(partial, dat)
      expected <- is.list(sdr) && isTRUE(sdr[["pdHess"]])
      expect_identical(out$pdHess, rep(expected, nrow(out)))
      expect_false(anyNA(out$pdHess))
      expect_identical(names(out), names(reference))
      expect_identical(out$parameter, reference$parameter)
      expect_identical(out$estimate, reference$estimate)
    }
    for (opt in list(
      NULL, list(), list(convergence = NA_integer_), list(convergence = Inf),
      list(convergence = c(0, 1)), list(convergence = 1L), "invalid"
    )) {
      partial <- fit
      partial["opt"] <- list(opt)
      out <- case$summarise(partial, dat)
      expect_identical(out$converged, rep(FALSE, nrow(out)))
    }
  }
})

test_that("Wave 14b empty and partial fits retain every truth-defined row", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    truth <- attr(dat, "truth")
    fit <- wave14b_mock_fit(truth, case$parameter)
    reference <- case$summarise(fit, dat)
    empty <- structure(list(), class = c("wave14b_q1_mock", "drmTMB"))
    out <- case$summarise(empty, dat)
    expect_identical(names(out), names(reference))
    expect_identical(out$parameter, case$parameter)
    expect_identical(out$parameter_class, reference$parameter_class)
    expect_identical(out$truth, reference$truth)
    for (field in c("estimate", "std.error", "error", "nobs")) {
      expect_identical(out[[field]], rep(NA_real_, nrow(out)))
    }
    expect_identical(out$converged, rep(FALSE, nrow(out)))
    expect_identical(out$pdHess, rep(FALSE, nrow(out)))
    expect_true(all(out$profile_target_status == "unavailable"))
    expect_true(all(is.na(out$diagnostic_status)))

    # An actual drmTMB-class shell exercises the package's failing methods.
    shell <- structure(list(), class = "drmTMB")
    shell_out <- suppressWarnings(case$summarise(shell, dat))
    expect_identical(shell_out$parameter, case$parameter)
    expect_identical(names(shell_out), names(reference))
    expect_true(all(is.na(shell_out$estimate)))
    expect_false(any(shell_out$pdHess))

    partial <- fit
    partial$coefficients$mu <- c(x = 0.4)
    partial$coefficients$sigma <- NULL
    partial$sdpars <- NULL
    partial$coefficient_table <- data.frame(
      std_error = 0.2, row.names = "mu:x"
    )
    partial$observations <- Inf
    out <- case$summarise(partial, truth)
    expect_identical(out$parameter, case$parameter)
    expect_identical(out$estimate[2L], 0.4)
    expect_identical(out$std.error[2L], 0.2)
    expect_true(all(is.na(out$estimate[-2L])))
    expect_true(all(is.na(out$std.error[-2L])))
    expect_true(all(is.na(out$nobs)))

    partial <- fit
    partial$fail_coef <- TRUE
    partial$fail_nobs <- TRUE
    partial$fail_summary <- TRUE
    partial$fail_diagnostics <- TRUE
    partial$sdpars <- "invalid"
    out <- case$summarise(partial, dat)
    expect_true(all(is.na(out$estimate)))
    expect_true(all(is.na(out$std.error)))
    expect_true(all(is.na(out$nobs)))
    expect_true(all(out$profile_target_status == "unavailable"))
    expect_identical(names(out), names(reference))
  }
})

test_that("Wave 14b non-finite estimates and summary SEs become NA_real_", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    fit <- wave14b_mock_fit(attr(dat, "truth"), case$parameter)
    for (bad in list(NA_real_, NaN, Inf, -Inf)) {
      partial <- fit
      partial$coefficients$mu[1L] <- bad
      if (!is.null(partial$coefficients$sigma)) {
        partial$coefficients$sigma[1L] <- bad
      }
      partial$sdpars$mu[] <- bad
      partial$coefficient_table$std_error[] <- bad
      partial$coefficient_table$std_error[2L] <- 0.3
      partial$observations <- bad
      out <- case$summarise(partial, dat)
      invalid <- out$parameter %in% c("mu:(Intercept)", "sigma:(Intercept)") |
        out$parameter_class %in% c("structured_sd", "phylo_sd")
      expect_identical(out$estimate[invalid], rep(NA_real_, sum(invalid)))
      expect_identical(out$error[invalid], rep(NA_real_, sum(invalid)))
      expect_true(is.finite(out$estimate[2L]))
      expect_identical(out$std.error[2L], 0.3)
      expect_identical(out$std.error[-2L], rep(NA_real_, nrow(out) - 1L))
      expect_identical(out$nobs, rep(NA_real_, nrow(out)))
      expect_false(any(is.nan(out$estimate)))
      expect_false(any(is.nan(out$std.error)))
      expect_false(any(is.infinite(out$error)))
    }

    for (table in list(
      NULL, list(), 1, data.frame(other = 1),
      data.frame(std_error = "invalid", row.names = "mu:x"),
      data.frame(std_error = I(list(1)), row.names = "mu:x"),
      matrix(0.2, ncol = 1L, dimnames = list(NULL, "std_error"))
    )) {
      partial <- fit
      partial["coefficient_table"] <- list(table)
      out <- case$summarise(partial, dat)
      expect_identical(out$std.error, rep(NA_real_, nrow(out)))
    }
    partial <- fit
    partial$coefficient_table <- matrix(
      c(Inf, 0.18), ncol = 1L,
      dimnames = list(c("mu:x", "mu:(Intercept)"), "std_error")
    )
    out <- case$summarise(partial, dat)
    expect_identical(out$std.error[1L], 0.18)
    expect_identical(out$std.error[2L], NA_real_)
  }
})

test_that("Wave 14b profile bounds are finite or NA and failures retain schema", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  real_intervals <- env$phase18_profile_interval_columns
  env$phase18_profile_interval_columns <- function(
    out, fit, parameters, conf.level, interval_scale, profile_args
  ) {
    result <- real_intervals(
      out,
      fit = fit,
      parameters = character(),
      conf.level = conf.level,
      interval_scale = interval_scale,
      profile_args = profile_args
    )
    if (length(parameters)) {
      if (isTRUE(fit$fail_profile)) {
        stop("mock profile failed")
      }
      result$profile.conf.low <- rep_len(c(-Inf, NaN, 0.12), nrow(result))
      result$profile.conf.high <- rep_len(c(Inf, 0.81, NA_real_), nrow(result))
    }
    result
  }
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    fit <- wave14b_mock_fit(attr(dat, "truth"), case$parameter)
    out <- case$summarise(fit, dat, profile_parameters = "log_sd_phylo")
    expect_identical(out$profile.conf.low[1:3], c(NA_real_, NA_real_, 0.12))
    expect_identical(out$profile.conf.high[1:3], c(NA_real_, 0.81, NA_real_))
    expect_false(any(is.infinite(out$profile.conf.low)))
    expect_false(any(is.infinite(out$profile.conf.high)))
    expect_false(any(is.nan(out$profile.conf.low)))

    fit$fail_profile <- TRUE
    failed <- case$summarise(fit, dat, profile_parameters = "log_sd_phylo")
    expect_identical(names(failed), names(out))
    expect_identical(failed$parameter, out$parameter)
    sd_row <- failed$parameter_class %in% c("structured_sd", "phylo_sd")
    expect_identical(failed$profile.status[sd_row], "failed")
    expect_match(failed$profile.message[sd_row], "mock profile failed")
    expect_true(all(is.na(failed$profile.conf.low)))
    expect_true(all(is.na(failed$profile.conf.high)))
  }
})

test_that("Wave 14b target and diagnostic tables tolerate missing fields", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  for (case in wave14b_cases(env)) {
    dat <- do.call(case$dgp, case$args)
    fit <- wave14b_mock_fit(attr(dat, "truth"), case$parameter)
    for (field in c("parm", "profile_ready", "tmb_parameter")) {
      partial <- fit
      partial$targets[[field]] <- NULL
      out <- case$summarise(partial, dat)
      expect_true(all(out$profile_target_status == "unavailable"))
      expect_true(all(is.na(out$profile_target_parameter)))
    }
    partial <- fit
    partial$targets$profile_ready <- NA
    out <- case$summarise(partial, dat)
    expect_true(all(out$profile_target_status == "unavailable"))
    partial$targets$profile_ready <- FALSE
    out <- case$summarise(partial, dat)
    sd_row <- out$parameter_class %in% c("structured_sd", "phylo_sd")
    expect_identical(out$profile_target_status[sd_row], "not_ready")

    for (field in c("check", "status", "message")) {
      partial <- fit
      partial$diagnostics[[field]] <- NULL
      out <- case$summarise(partial, dat)
      expect_true(all(is.na(out$diagnostic_status)))
    }
    partial <- fit
    partial$diagnostics <- NULL
    partial$targets <- NULL
    out <- case$summarise(partial, dat)
    expect_true(all(is.na(out$diagnostic_status)))
    expect_true(all(out$profile_target_status == "unavailable"))
  }

  rollup <- env$phase18_count_structured_q1_diagnostic_rollup
  expect_identical(rollup(NULL), "unavailable")
  expect_identical(rollup(NA_character_), "unavailable")
  expect_identical(rollup(c("ok", "note")), "note")
  expect_identical(rollup(c("note", "warning")), "warning")
  expect_identical(rollup(c("warning", "error")), "error")
  expect_identical(rollup("ok"), "ok")
  missing_row <- env$phase18_count_structured_q1_diagnostic_row(
    data.frame(check = NA_character_, status = "ok", message = "unused"),
    "hessian_positive_definite"
  )
  expect_identical(missing_row$status, "missing")
  expect_match(
    env$phase18_count_structured_q1_diagnostic_message(NULL),
    "unavailable"
  )
})

test_that("Wave 14b NB2 bundles handle independently failed comparators", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  case <- wave14b_cases(env)$nb2
  dat <- do.call(case$dgp, case$args)
  truth <- attr(dat, "truth")
  target <- wave14b_mock_fit(truth, case$parameter)
  comparator <- target
  comparator$sdpars$mu <- truth$comparator_sd
  fun <- case$summarise

  expect_identical(env$phase18_nbinom2_phylo_q1_target_fit(target), target)
  expect_identical(
    env$phase18_nbinom2_phylo_q1_target_fit(list(target = target)), target
  )
  expect_error(fun(list(target = NULL), dat), "fit")
  expect_error(fun(list(target = 1), dat), "fit")
  expect_error(fun(list(grouped_comparator = comparator), dat), "fit")
  expect_null(env$phase18_nbinom2_phylo_q1_comparator_fit(NULL))
  expect_null(env$phase18_nbinom2_phylo_q1_comparator_fit(list()))

  for (bad in list(NULL, 1, list(), "bad")) {
    out <- fun(list(target = target, grouped_comparator = bad), dat)
    expect_identical(out$estimate[6L], NA_real_)
    expect_identical(out$std.error[6L], NA_real_)
    expect_identical(out$parameter, case$parameter)
    expect_true(all(out$pdHess[1:5]))
  }
  for (sdr in list(NULL, list(), list(pdHess = NA), list(pdHess = FALSE),
                   list(pdHess = TRUE))) {
    partial <- comparator
    partial["sdr"] <- list(sdr)
    partial$opt <- NULL
    partial$sdpars$mu[] <- Inf
    out <- fun(list(target = target, grouped_comparator = partial), dat)
    expect_identical(out$pdHess[1:5], rep(TRUE, 5L))
    expect_identical(out$pdHess[6L], isTRUE(sdr[["pdHess"]]))
    expect_false(out$converged[6L])
    expect_identical(out$estimate[6L], NA_real_)
    expect_identical(out$error[6L], NA_real_)
    expect_true(all(is.finite(out$estimate[1:5])))
  }

  partial_target <- target
  partial_target$sdr <- NULL
  partial_target$opt <- NULL
  partial_target$sdpars <- NULL
  out <- fun(
    list(target = partial_target, grouped_comparator = comparator), dat
  )
  expect_identical(out$pdHess, c(rep(FALSE, 5L), TRUE))
  expect_identical(out$converged, c(rep(FALSE, 5L), TRUE))
  expect_identical(out$estimate[5L], NA_real_)
  expect_equal(out$estimate[6L], unname(truth$comparator_sd))
  expect_identical(out$std.error[6L], NA_real_)
})

test_that("Wave 14b profile maps and SE helpers reject malformed selectors", {
  env <- source_wave14b_q1(new.env(parent = environment()))
  wave14b_mock_methods(env)
  cases <- wave14b_cases(env)
  for (case in cases) {
    dat <- do.call(case$dgp, case$args)
    truth <- attr(dat, "truth")
    fit <- wave14b_mock_fit(truth, case$parameter)
    prefix <- paste0("phase18_", truth$surface, "_")
    map <- env[[paste0(prefix, "profile_parameter_map")]]
    se <- env[[paste0(prefix, "std_error")]]
    map_args <- if (identical(truth$surface, "count_structured_q1")) {
      list(truth = truth)
    } else {
      list()
    }
    expect_identical(do.call(map, map_args), character())
    public <- paste0("sd:mu:", names(truth$sd))
    map_args$parameters <- c("log_sd_phylo", public, "log_sd_phylo")
    expect_identical(do.call(map, map_args), stats::setNames(public, public))
    map_args$parameters <- "unrelated_parameter"
    expect_length(do.call(map, map_args), 0L)
    wave14b_bad_argument(
      map, map_args, "parameters",
      list(NULL, 1, TRUE, "", " ", NA_character_, c("log_sd_phylo", NA_character_))
    )
    se_args <- list(fit = fit, parameter = case$parameter)
    if (identical(truth$surface, "nbinom2_phylo_q1")) {
      se_args$target_row <- seq_along(case$parameter) != 6L
      wave14b_bad_argument(
        se, se_args, "target_row",
        list(NULL, 1:6, TRUE, rep(NA, 6L), matrix(TRUE, nrow = 6L))
      )
    }
    wave14b_bad_argument(
      se, se_args, "parameter",
      list(NULL, TRUE, NA_character_, "", matrix("mu:x"))
    )
    values <- do.call(se, se_args)
    expect_identical(names(values), case$parameter)
    expect_type(values, "double")
  }
  expect_error(
    env$phase18_count_structured_q1_profile_parameter_map(NULL),
    "truth"
  )
})
