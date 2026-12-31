# REML = TRUE for every one-response family (#1742). One mechanism: the mean
# coefficients join TMB's `random` set, which is how glmmTMB(REML = TRUE) builds
# its joint-Laplace restricted likelihood, so glmmTMB is the external check.

reml_family_data <- function(n_group = 20L, n_each = 8L, seed = 1742L) {
  set.seed(seed)
  n <- n_group * n_each
  g <- factor(rep(seq_len(n_group), each = n_each))
  x <- stats::rnorm(n)
  u <- stats::rnorm(n_group, 0, 0.7)[g]
  slope <- stats::rnorm(n_group, 0, 0.5)[g]
  mu <- exp(0.8 + 0.4 * x + u)
  p <- stats::plogis(-0.2 + 0.5 * x + u)
  positive <- function(draw) {
    y <- draw()
    while (any(zero <- y == 0)) y[zero] <- draw()[zero]
    y
  }
  d <- data.frame(g, x)
  d$h <- factor(rep(seq_len(n_each), times = n_group))
  d$exposure <- 1 + (seq_len(n) %% 3L)
  d$pois <- stats::rpois(n, mu)
  d$pois_slope <- stats::rpois(n, mu * exp(slope * x))
  d$nb <- stats::rnbinom(n, mu = mu, size = 2.5)
  d$gam <- stats::rgamma(n, 4, 4 / mu)
  d$prop <- pmin(pmax(stats::rbeta(n, 8 * p, 8 * (1 - p)), 1e-6), 1 - 1e-6)
  d$lnorm <- mu * exp(stats::rnorm(n, 0, 0.5))
  d$heavy <- log(mu) + 0.6 * stats::rt(n, 6)
  d$bin <- stats::rbinom(n, 1L, p)
  d$bin_slope <- stats::rbinom(n, 1L, stats::plogis(stats::qlogis(p) + slope * x))
  d$success <- stats::rbinom(n, 8L, stats::rbeta(n, 6 * p, 6 * (1 - p)))
  d$failure <- 8L - d$success
  d$nb_pos <- positive(function() stats::rnbinom(n, mu = mu, size = 2.5))
  d$pois_zi <- d$pois * stats::rbinom(n, 1L, 0.75)
  d$nb_zi <- d$nb * stats::rbinom(n, 1L, 0.75)
  d$nb_hu <- d$nb_pos * stats::rbinom(n, 1L, 0.7)
  jumps <- stats::rpois(n, 1.5 * sqrt(mu))
  d$tw <- ifelse(jumps == 0, 0, stats::rgamma(n, pmax(jumps, 1), 1.5 / sqrt(mu)))
  d$score <- cut(
    stats::qlogis(p) + stats::rlogis(n), c(-Inf, -1, 0, 1, Inf),
    ordered_result = TRUE
  )
  d$binary_score <- factor(d$bin, levels = 0:1, ordered = TRUE)
  d$prop01 <- ifelse(stats::runif(n) < 0.1, stats::rbinom(n, 1L, 0.5), d$prop)
  d$skewed <- log(mu) + 0.6 * abs(stats::rnorm(n)) + 0.3 * stats::rnorm(n)
  d
}

reml_sd <- function(fit) {
  sort(unname(exp(fit$opt$par[names(fit$opt$par) == "log_sd_mu"])))
}

# formula and family for drmTMB; formula, family and extras for glmmTMB.
reml_family_cases <- function() {
  glmm <- function(name) getExportedValue("glmmTMB", name)()
  list(
    poisson = list(bf(pois ~ x + (1 | g)), stats::poisson(),
      pois ~ x + (1 | g), stats::poisson()),
    poisson_two_terms = list(bf(pois_slope ~ x + (1 | g) + (0 + x | g)), stats::poisson(),
      pois_slope ~ x + (1 | g) + (0 + x | g), stats::poisson()),
    poisson_correlated = list(bf(pois_slope ~ x + (1 + x | g)), stats::poisson(),
      pois_slope ~ x + (1 + x | g), stats::poisson()),
    zi_poisson = list(bf(pois_zi ~ x + (1 | g), zi ~ 1), stats::poisson(),
      pois_zi ~ x + (1 | g), stats::poisson(), list(ziformula = ~1)),
    poisson_offset_crossed = list(
      bf(pois ~ x + offset(log(exposure)) + (1 | g) + (1 | h)), stats::poisson(),
      pois ~ x + offset(log(exposure)) + (1 | g) + (1 | h), stats::poisson()),
    binomial_probit = list(bf(bin ~ x + (1 | g)), stats::binomial("probit"),
      bin ~ x + (1 | g), stats::binomial("probit")),
    binomial_two_terms = list(bf(bin_slope ~ x + (1 | g) + (0 + x | g)), stats::binomial(),
      bin_slope ~ x + (1 | g) + (0 + x | g), stats::binomial()),
    binomial_correlated = list(bf(bin_slope ~ x + (1 + x | g)), stats::binomial(),
      bin_slope ~ x + (1 + x | g), stats::binomial()),
    nbinom2 = list(bf(nb ~ x + (1 | g), sigma ~ 1), nbinom2(),
      nb ~ x + (1 | g), glmm("nbinom2")),
    nbinom2_sigma_x = list(bf(nb ~ x + (1 | g), sigma ~ x), nbinom2(),
      nb ~ x + (1 | g), glmm("nbinom2"), list(dispformula = ~x)),
    zi_nbinom2 = list(bf(nb_zi ~ x + (1 | g), sigma ~ 1, zi ~ 1), nbinom2(),
      nb_zi ~ x + (1 | g), glmm("nbinom2"), list(ziformula = ~1)),
    truncated_nbinom2 = list(bf(nb_pos ~ x + (1 | g), sigma ~ 1), truncated_nbinom2(),
      nb_pos ~ x + (1 | g), glmm("truncated_nbinom2")),
    hurdle_nbinom2 = list(bf(nb_hu ~ x + (1 | g), sigma ~ 1, hu ~ 1), truncated_nbinom2(),
      nb_hu ~ x + (1 | g), glmm("truncated_nbinom2"), list(ziformula = ~1)),
    gamma = list(bf(gam ~ x + (1 | g), sigma ~ 1), stats::Gamma("log"),
      gam ~ x + (1 | g), stats::Gamma("log")),
    beta = list(bf(prop ~ x + (1 | g), sigma ~ 1), beta_family(),
      prop ~ x + (1 | g), glmm("beta_family")),
    beta_binomial = list(bf(cbind(success, failure) ~ x + (1 | g), sigma ~ 1), beta_binomial(),
      cbind(success, failure) ~ x + (1 | g), glmm("betabinomial")),
    lognormal = list(bf(lnorm ~ x + (1 | g), sigma ~ 1), lognormal(),
      log(lnorm) ~ x + (1 | g), stats::gaussian()),
    student = list(bf(heavy ~ x + (1 | g), sigma ~ 1, nu ~ 1), student(),
      heavy ~ x + (1 | g), glmm("t_family")),
    tweedie = list(bf(tw ~ x + (1 | g), sigma ~ 1), tweedie(),
      tw ~ x + (1 | g), glmm("tweedie"))
  )
}

test_that("REML matches glmmTMB(REML = TRUE) in every shared family", {
  skip_if_not_installed("glmmTMB")
  dat <- reml_family_data()
  cases <- reml_family_cases()
  for (name in names(cases)) {
    case <- cases[[name]]
    fit <- suppressWarnings(drmTMB(case[[1L]], family = case[[2L]], data = dat, REML = TRUE))
    twin <- suppressWarnings(do.call(glmmTMB::glmmTMB, c(
      list(case[[3L]], family = case[[4L]], data = dat, REML = TRUE),
      if (length(case) > 4L) case[[5L]]
    )))
    twin_sd <- sort(unname(unlist(lapply(
      glmmTMB::VarCorr(twin)$cond, attr, "stddev"
    ))))
    # glmmTMB fits log(y), so the lognormal density adds its Jacobian.
    twin_loglik <- -twin$fit$objective -
      if (name == "lognormal") sum(log(dat$lnorm)) else 0

    expect_identical(fit$opt$convergence, 0L, info = name)
    expect_identical(fit$estimator, "REML", info = name)
    expect_equal(-fit$opt$objective, twin_loglik, tolerance = 1e-6, info = name)
    expect_equal(reml_sd(fit), twin_sd, tolerance = 1e-3, info = name)
    expect_equal(
      unname(coef(fit, "mu")), unname(glmmTMB::fixef(twin)$cond),
      tolerance = 1e-3, info = name
    )
  }
})

test_that("ordinal REML integrates the thresholds: two levels equal binomial REML", {
  dat <- reml_family_data()
  ordinal <- drmTMB(bf(binary_score ~ x + (1 | g)), cumulative_logit(), dat, REML = TRUE)
  binary <- drmTMB(bf(bin ~ x + (1 | g)), stats::binomial(), dat, REML = TRUE)

  expect_true(all(c("beta_mu", "theta_ord") %in% ordinal$model$tmb_random_names))
  expect_equal(ordinal$opt$objective, binary$opt$objective, tolerance = 1e-8)
  expect_equal(reml_sd(ordinal), reml_sd(binary), tolerance = 1e-5)
  # The single cutpoint is minus the binomial intercept.
  expect_equal(
    unname(ordinal$ordinal$cutpoints), -unname(coef(binary, "mu")[["(Intercept)"]]),
    tolerance = 1e-4
  )
  expect_equal(attr(logLik(ordinal), "df"), attr(logLik(binary), "df"))
})

# glmmTMB::ordinal() leaves the thresholds out of its REML, so it is no twin.
test_that("REML fits of families without a glmmTMB twin raise the group SD", {
  dat <- reml_family_data()
  cases <- list(
    ordinal = list(bf(score ~ x + (1 | g)), cumulative_logit()),
    zero_one_beta = list(bf(prop01 ~ x + (1 | g), sigma ~ 1), zero_one_beta()),
    skew_normal = list(bf(skewed ~ x + (1 | g), sigma ~ 1, nu ~ 1), skew_normal())
  )
  for (name in names(cases)) {
    case <- cases[[name]]
    ml <- suppressWarnings(drmTMB(case[[1L]], case[[2L]], dat))
    reml <- suppressWarnings(drmTMB(case[[1L]], case[[2L]], dat, REML = TRUE))
    expect_identical(reml$opt$convergence, 0L, info = name)
    expect_gt(reml_sd(reml), reml_sd(ml))
    # The mean coefficients still count as parameters.
    expect_equal(attr(logLik(reml), "df"), attr(logLik(ml), "df"), info = name)
  }
})

# The labelling simulation (docs/dev-log/simulation-artifacts/2026-12-31-reml-label-plan)
# covers one random intercept, 10 or 25 groups and constant other parameters.
reml_labels <- function(fit) {
  text <- function(x) paste(cli::cli_fmt(utils::capture.output(print(x))), collapse = " ")
  c(print = text(fit), summary = text(summary(fit)))
}
expect_reml_label <- function(fit, experimental, info = NULL) {
  labels <- suppressWarnings(reml_labels(fit))
  if (experimental) {
    expect_match(labels[["print"]], "(approximate, experimental)", fixed = TRUE, info = info)
    expect_match(labels[["summary"]], "approximate and experimental", fixed = TRUE, info = info)
  } else {
    expect_match(labels[["print"]], "REML (approximate)", fixed = TRUE, info = info)
    expect_match(labels[["summary"]], "adjusted profile; approximate)", fixed = TRUE, info = info)
  }
}
reml_quick <- function(formula, family, data) {
  suppressWarnings(drmTMB(formula, family, data, REML = TRUE, control = drm_control(se = FALSE)))
}

test_that("REML fits of the simulated model shapes are approximate, not experimental", {
  dat <- reml_family_data()
  tested <- list(
    poisson = list(bf(pois ~ x + (1 | g)), stats::poisson()),
    nbinom2 = list(bf(nb ~ x + (1 | g), sigma ~ 1), nbinom2()),
    truncated = list(bf(nb_pos ~ x + (1 | g), sigma ~ 1), truncated_nbinom2()),
    hurdle = list(bf(nb_hu ~ x + (1 | g), sigma ~ 1, hu ~ 1), truncated_nbinom2()),
    gamma = list(bf(gam ~ x + (1 | g), sigma ~ 1), stats::Gamma(link = "log")),
    beta = list(bf(prop ~ x + (1 | g), sigma ~ 1), beta_family()),
    zero_one_beta = list(bf(prop01 ~ x + (1 | g), sigma ~ 1), zero_one_beta()),
    beta_binomial = list(bf(cbind(success, failure) ~ x + (1 | g), sigma ~ 1), beta_binomial()),
    binomial = list(bf(cbind(success, failure) ~ x + (1 | g)), stats::binomial()),
    lognormal = list(bf(lnorm ~ x + (1 | g), sigma ~ 1), lognormal()),
    student = list(bf(heavy ~ x + (1 | g), sigma ~ 1, nu ~ 1), student()),
    skew_normal = list(bf(skewed ~ x + (1 | g), sigma ~ 1, nu ~ 1), skew_normal()),
    tweedie = list(bf(tw ~ x + (1 | g), sigma ~ 1), tweedie()),
    no_slope = list(bf(pois ~ 1 + (1 | g)), stats::poisson()),
    dummies = list(bf(pois ~ 0 + arm + (1 | g)), stats::poisson()),
    offset = list(bf(pois ~ x + offset(log(exposure)) + (1 | g)), stats::poisson()),
    two_between = list(bf(pois ~ x + b1 + b2 + (1 | g)), stats::poisson()),
    five_slopes = list(bf(pois ~ poly(x, 3) + b1 + b2 + (1 | g)), stats::poisson())
  )
  dat$arm <- factor(rep(c("a", "b"), length.out = nrow(dat)))
  dat[c("b1", "b2")] <- matrix(stats::rnorm(40), 20)[dat$g, ]
  for (name in names(tested)) {
    fit <- reml_quick(tested[[name]][[1L]], tested[[name]][[2L]], dat)
    expect_false(fit$estimator_exact, info = name)
    expect_reml_label(fit, experimental = FALSE, info = name)
  }
  zero_inflated <- list(
    zi_poisson = list(bf(pois_zi ~ x + (1 | g), zi ~ 1), stats::poisson()),
    zi_nbinom2 = list(bf(nb_zi ~ x + (1 | g), sigma ~ 1, zi ~ 1), nbinom2())
  )
  larger <- reml_family_data(n_each = 20L)
  for (name in names(zero_inflated)) {
    case <- zero_inflated[[name]]
    fit <- reml_quick(case[[1L]], case[[2L]], larger)
    expect_reml_label(fit, experimental = FALSE, info = name)
    fit <- reml_quick(case[[1L]], case[[2L]], dat)
    expect_reml_label(fit, experimental = TRUE, info = paste(name, "with 8 rows per group"))
  }
  smallest <- dat[as.integer(dat$g) <= 10L & as.integer(dat$h) <= 5L, ]
  fit <- reml_quick(bf(pois ~ x + (1 | g)), stats::poisson(), smallest)
  expect_reml_label(fit, experimental = FALSE, info = "10 groups of 5 rows")
  gaussian <- reml_quick(bf(heavy ~ x + (1 | g)), stats::gaussian(), dat)
  expect_no_match(reml_labels(gaussian), "approximate|experimental")
  ml <- drmTMB(bf(pois ~ x + (1 | g)), stats::poisson(), dat)
  expect_no_match(reml_labels(ml), "approximate|experimental")
})

test_that("failed and untested REML model shapes stay experimental", {
  dat <- reml_family_data()
  dat[c("b1", "b2", "b3")] <- matrix(stats::rnorm(60), 20)[dat$g, ]
  dat$arm <- factor(rep(c("a", "b"), length.out = nrow(dat)))
  few <- dat[as.integer(dat$g) <= 9L, ]
  few$g <- droplevels(few$g)
  mixed <- dat
  mixed$failure[1L] <- max(0, 7 - mixed$success[1L])
  mixed$success[1L] <- 7 - mixed$failure[1L]
  other <- list(
    yes_no = list(bf(bin ~ x + (1 | g)), stats::binomial(), dat),
    ordinal = list(bf(score ~ x + (1 | g)), cumulative_logit(), dat),
    probit = list(bf(cbind(success, failure) ~ x + (1 | g)), stats::binomial("probit"), dat),
    cloglog = list(bf(cbind(success, failure) ~ x + (1 | g)), stats::binomial("cloglog"), dat),
    seven_trials = list(bf(cbind(success, failure) ~ x + (1 | g)), stats::binomial(), mixed),
    slope = list(bf(pois_slope ~ x + (0 + x | g)), stats::poisson(), dat),
    correlated_slope = list(bf(pois_slope ~ x + (1 + x | g)), stats::poisson(), dat),
    two_terms = list(bf(pois ~ x + (1 | g) + (1 | h)), stats::poisson(), dat),
    sigma_predictor = list(bf(nb ~ x + (1 | g), sigma ~ x), nbinom2(), dat),
    zi_predictor = list(bf(pois_zi ~ x + (1 | g), zi ~ x), stats::poisson(), reml_family_data(n_each = 20L)),
    nine_groups = list(bf(pois ~ x + (1 | g)), stats::poisson(), few),
    three_between = list(bf(pois ~ x + b1 + b2 + b3 + (1 | g)), stats::poisson(), dat),
    poly_between = list(bf(pois ~ poly(b1, 3) + (1 | g)), stats::poisson(), dat),
    hidden_between = list(bf(pois ~ 0 + arm + b1 + b2 + b3 + (1 | g)), stats::poisson(), dat),
    no_mean = list(bf(pois ~ 0 + (1 | g)), stats::poisson(), dat),
    six_slopes = list(bf(pois ~ poly(x, 6) + (1 | g)), stats::poisson(), dat),
    no_intercept = list(bf(pois ~ 0 + x + (1 | g)), stats::poisson(), dat),
    four_rows = list(bf(pois ~ x + (1 | g)), stats::poisson(), dat[as.integer(dat$h) <= 4L, ])
  )
  for (name in names(other)) {
    case <- other[[name]]
    expect_reml_label(reml_quick(case[[1L]], case[[2L]], case[[3L]]), experimental = TRUE, info = name)
  }
  dat$twice <- 1 + (seq_len(nrow(dat)) %% 2L)
  weighted <- suppressWarnings(drmTMB(
    bf(pois ~ x + (1 | g)), stats::poisson(), dat, weights = twice, REML = TRUE,
    control = drm_control(se = FALSE)
  ))
  expect_reml_label(weighted, experimental = TRUE, info = "weights")
  # The simulation used the native engine only.
  julia <- reml_quick(bf(pois ~ x + (1 | g)), stats::poisson(), dat)
  expect_no_match(drm_reml_status_detail(julia), "experimental")
  class(julia) <- "drmTMB_julia"
  expect_match(drm_reml_status_detail(julia), "experimental")
  julia$model$model_type <- "gaussian"
  expect_identical(drm_reml_status_detail(julia), "")
  # A summary saved before the label existed still prints.
  old <- summary(weighted)
  old$estimator_status <- NULL
  old_text <- paste(cli::cli_fmt(utils::capture.output(print(old))), collapse = " ")
  expect_match(old_text, "adjusted profile)", fixed = TRUE)
})

test_that("unsupported non-Gaussian REML models are refused by name", {
  dat <- reml_family_data()
  K <- diag(nlevels(dat$g))
  dimnames(K) <- list(levels(dat$g), levels(dat$g))
  reml <- function(...) drmTMB(..., data = dat, REML = TRUE)
  needs_effect <- "requires at least one ordinary `mu` random effect"

  expect_error(reml(bf(pois ~ x), stats::poisson()), needs_effect, fixed = TRUE)
  expect_error(reml(bf(nb ~ x, sigma ~ 1), nbinom2()), needs_effect, fixed = TRUE)
  expect_error(
    reml(bf(pois ~ x + relmat(1 | g, K = K)), stats::poisson()),
    "structured effects is implemented for Gaussian models only"
  )
  expect_error(
    reml(bf(nb_pos ~ x), truncated_poisson()), "accepts no random effects"
  )
  expect_error(
    reml(bf(gam ~ x + (1 | g), sigma ~ 1, sd(g) ~ 1), stats::Gamma("log")),
    "direct ordinary random-effect scale"
  )
  dat$arm <- factor(rep(c("a", "b"), length.out = nrow(dat)))
  expect_error(
    reml(bf(score ~ 0 + arm + (1 | g)), cumulative_logit()),
    "aliased with the ordinal thresholds"
  )
  expect_error(
    reml(bf(nb ~ x, sigma ~ 1 + (1 | g)), nbinom2()),
    "random effects in the `mu` formula only", fixed = TRUE
  )
  expect_error(
    reml(
      bf(mu1 = lnorm ~ x, mu2 = gam ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      biv_lognormal()
    ),
    "non-Gaussian two-response models"
  )
})
