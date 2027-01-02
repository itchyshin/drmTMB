# One complete-data unlabelled `(1 + x | id)` block in `mu`, with and without
# coefficient-specific SD formulas, for Gamma, Student-t, beta, beta-binomial
# and zero-one-beta responses.

correlated_slope_families <- c(
  "gamma", "student", "beta", "beta_binomial", "zero_one_beta"
)

correlated_slope_family <- function(name) {
  switch(
    name,
    gamma = stats::Gamma(link = "log"),
    student = student(),
    beta = beta_family(),
    beta_binomial = beta_binomial(),
    zero_one_beta = zero_one_beta()
  )
}

correlated_slope_data <- function(
  name, n_group = 90L, n_each = 30L, rho = 0.45, seed = 20261228L
) {
  set.seed(seed)
  g <- rep(seq_len(n_group), each = n_each)
  x <- rep(seq(-1.3, 1.3, length.out = n_each), times = n_group)
  w_group <- sample(rep(c(-1, 1), length.out = n_group))
  z0 <- stats::rnorm(n_group)
  z1 <- stats::rnorm(n_group)
  sd1 <- exp(log(0.45) + 0.4 * w_group)
  eta <- 0.15 + 0.5 * x + 0.4 * z0[g] +
    (sd1 * (rho * z0 + sqrt(1 - rho^2) * z1))[g] * x
  n <- length(g)
  dat <- data.frame(x = x, w = w_group[g], id = factor(g))
  mu <- stats::plogis(eta)
  phi <- 1 / 0.25^2
  if (name == "gamma") {
    dat$y <- stats::rgamma(n, shape = 1 / 0.4^2, scale = exp(eta) * 0.4^2)
  } else if (name == "student") {
    dat$y <- eta + 0.35 * stats::rt(n, df = 8)
  } else if (name == "beta") {
    dat$y <- stats::rbeta(n, mu * phi, (1 - mu) * phi)
  } else if (name == "beta_binomial") {
    trials <- sample(20:35, n, replace = TRUE)
    dat$success <- stats::rbinom(
      n, trials, stats::rbeta(n, mu * phi, (1 - mu) * phi)
    )
    dat$failure <- trials - dat$success
  } else {
    dat$y <- stats::rbeta(n, mu * phi, (1 - mu) * phi)
    edge <- stats::runif(n) < 0.12
    dat$y[edge] <- as.numeric(stats::runif(sum(edge)) < 0.4)
  }
  dat
}

# `sd0` and `sd1` are the right-hand sides of the two SD formulas, or NULL.
correlated_slope_formula <- function(
  name, sd0 = NULL, sd1 = NULL, random = quote((1 + x | id))
) {
  lhs <- if (name == "beta_binomial") quote(cbind(success, failure)) else quote(y)
  parts <- list(
    quote(bf),
    call("~", lhs, call("+", quote(x), call("(", random[[2L]]))),
    quote(sigma ~ 1)
  )
  if (!is.null(sd0)) {
    parts <- c(parts, call("~", quote(sd(id, dpar = "mu", coef = "(Intercept)")), sd0))
  }
  if (!is.null(sd1)) {
    parts <- c(parts, call("~", quote(sd(id, dpar = "mu", coef = "x")), sd1))
  }
  eval(as.call(parts))
}

fit_correlated_slope <- function(name, dat, ...) {
  drmTMB(
    correlated_slope_formula(name, ...),
    family = correlated_slope_family(name), data = dat,
    control = drm_control(se = FALSE)
  )
}

# Response log density written from the documented parameterizations, without
# using any drmTMB internals.
correlated_slope_log_density <- function(name, dat, eta, par) {
  sigma <- exp(par$beta_sigma)
  mu <- stats::plogis(eta)
  phi <- 1 / sigma^2
  if (name == "gamma") {
    return(stats::dgamma(dat$y, shape = phi, scale = exp(eta) / phi, log = TRUE))
  }
  if (name == "student") {
    df <- 2 + exp(par$beta_nu)
    return(stats::dt((dat$y - eta) / sigma, df = df, log = TRUE) - log(sigma))
  }
  if (name == "beta") {
    return(stats::dbeta(dat$y, mu * phi, (1 - mu) * phi, log = TRUE))
  }
  if (name == "beta_binomial") {
    n <- dat$success + dat$failure
    return(
      lchoose(n, dat$success) +
        lbeta(dat$success + mu * phi, dat$failure + (1 - mu) * phi) -
        lbeta(mu * phi, (1 - mu) * phi)
    )
  }
  zoi <- stats::plogis(par$beta_zoi)
  coi <- stats::plogis(par$beta_coi)
  out <- numeric(nrow(dat))
  out[dat$y == 0] <- log(zoi) + log(1 - coi)
  out[dat$y == 1] <- log(zoi) + log(coi)
  inside <- dat$y > 0 & dat$y < 1
  out[inside] <- log(1 - zoi) + stats::dbeta(
    dat$y[inside], (mu * phi)[inside], ((1 - mu) * phi)[inside], log = TRUE
  )
  out
}

for (name in correlated_slope_families) {
  test_that(paste(name, "correlated slope joint likelihood matches an R oracle"), {
    dat <- correlated_slope_data(name, n_group = 8L, n_each = 7L)
    fit <- fit_correlated_slope(name, dat, sd0 = quote(w), sd1 = quote(w))
    full <- fit$obj$env$last.par
    set.seed(4)
    full[] <- stats::rnorm(length(full), sd = 0.4)
    full[names(full) == "eta_cor_mu"] <- 0.7
    block <- function(par) unname(full[names(full) == par])
    n_group <- nlevels(dat$id)
    g <- as.integer(dat$id)
    w <- dat$w[!duplicated(g)]
    z <- matrix(block("u_mu"), nrow = n_group)
    expect_identical(ncol(z), 2L)
    a <- block("beta_sd_mu")
    expect_length(a, 4L)
    joint <- function(rho) {
      b0 <- exp(a[1L] + a[2L] * w) * z[, 1L]
      b1 <- exp(a[3L] + a[4L] * w) * (rho * z[, 1L] + sqrt(1 - rho^2) * z[, 2L])
      beta <- block("beta_mu")
      eta <- beta[1L] + beta[2L] * dat$x + b0[g] + b1[g] * dat$x
      par <- lapply(
        stats::setNames(nm = c("beta_sigma", "beta_nu", "beta_zoi", "beta_coi")),
        block
      )
      -sum(correlated_slope_log_density(name, dat, eta, par)) -
        sum(stats::dnorm(z, log = TRUE))
    }
    native <- as.numeric(fit$obj$env$f(full))
    expect_equal(native, joint(0.99999999 * tanh(0.7)), tolerance = 1e-8)
    # The comparison must be able to see a dropped or sign-flipped correlation.
    expect_gt(abs(native - joint(0)), 1e-3)
    expect_gt(abs(native - joint(-tanh(0.7))), 1e-3)
  })

  test_that(paste(name, "correlated slope SD regression recovers and predicts"), {
    dat <- correlated_slope_data(name)
    fit <- fit_correlated_slope(name, dat, sd1 = quote(w))
    target <- 'sd(id, dpar = "mu", coef = "x")'
    expect_true(is_converged(fit))
    expect_identical(fit$model$random$mu$n_cors, 1L)
    expect_lt(abs(coef(fit, "mu")[["x"]] - 0.5), 0.2)
    expect_lt(abs(fit$sdpars$mu[["(1 + x | id):(Intercept)"]] - 0.4), 0.12)
    expect_lt(abs(coef(fit, target)[["(Intercept)"]] - log(0.45)), 0.3)
    expect_lt(abs(coef(fit, target)[["w"]] - 0.4), 0.25)
    expect_lt(abs(fit$corpars$mu[["cor((Intercept),x | id)"]] - 0.45), 0.3)

    predicted <- predict(fit, dpar = target, newdata = data.frame(w = c(-1, 1)))
    expect_equal(
      unname(predicted),
      exp(coef(fit, target)[["(Intercept)"]] +
        c(-1, 1) * coef(fit, target)[["w"]]),
      tolerance = 1e-10
    )
    pairs <- corpairs(fit)
    expect_true(any(abs(
      pairs$estimate - fit$corpars$mu[["cor((Intercept),x | id)"]]
    ) < 1e-10))

    # New random effects drawn by simulate() must carry the fitted correlation.
    # Checked through per-group least squares where the link scale is available.
    draws <- as.data.frame(simulate(fit, nsim = 30L, seed = 5L, re.form = NA))
    expect_identical(nrow(draws), nrow(dat))
    if (name %in% c("gamma", "student")) {
      rows <- split(seq_len(nrow(dat)), dat$id)
      high <- dat$w[!duplicated(dat$id)] > 0
      lines <- do.call(rbind, lapply(draws, function(y) {
        if (name == "gamma") y <- log(y)
        t(vapply(rows[high], function(i) {
          stats::lm.fit(cbind(1, dat$x[i]), y[i])$coefficients
        }, numeric(2)))
      }))
      expect_gt(stats::cor(lines[, 1L], lines[, 2L]), 0.2)
    }
  })

  test_that(paste(name, "constant SD formulas reproduce the ordinary block"), {
    dat <- correlated_slope_data(name, n_group = 40L, n_each = 16L)
    ordinary <- fit_correlated_slope(name, dat)
    constant <- fit_correlated_slope(name, dat, sd0 = 1, sd1 = 1)
    independent <- drmTMB(
      if (name == "beta_binomial") {
        bf(cbind(success, failure) ~ x + (1 | id) + (0 + x | id), sigma ~ 1)
      } else {
        bf(y ~ x + (1 | id) + (0 + x | id), sigma ~ 1)
      },
      family = correlated_slope_family(name), data = dat,
      control = drm_control(se = FALSE)
    )
    expect_true(is_converged(ordinary))
    expect_equal(
      as.numeric(logLik(constant)), as.numeric(logLik(ordinary)),
      tolerance = 1e-6
    )
    # The independent model is nested in the correlated one (rho = 0).
    expect_gte(
      as.numeric(logLik(ordinary)), as.numeric(logLik(independent)) - 1e-4
    )
  })

  test_that(paste(name, "correlated slope boundaries stay closed"), {
    dat <- correlated_slope_data(name, n_group = 10L, n_each = 8L)
    dat$h <- factor(rep(1:4, length.out = nrow(dat)))
    dat$x2 <- dat$x^2
    response <- if (name == "beta_binomial") "cbind(success, failure)" else "y"
    attempt <- function(rhs, data = dat, sigma = "1", ...) {
      drmTMB(
        eval(parse(text = paste0(
          "bf(", response, " ~ ", rhs, ", sigma ~ ", sigma, ")"
        ))),
        family = correlated_slope_family(name), data = data, ...
      )
    }
    expect_error(attempt("x + (1 + x | p | id)"), "Only independent")
    expect_error(attempt("x + (1 + x + x2 | id)"), "Only independent")
    expect_error(attempt("x + (1 + x | id) + (1 | h)"), "Only independent")
    # REML is open for this block since #1742 (values: test-reml-all-families.R).
    expect_identical(
      suppressWarnings(attempt("x + (1 + x | id)", REML = TRUE))$estimator, "REML"
    )
    expect_error(attempt("x + (1 + x | id)", sigma = "1 + (1 | h)"))
    K <- diag(nlevels(dat$id))
    dimnames(K) <- list(levels(dat$id), levels(dat$id))
    dat$line <- dat$id
    parse_formula <- function(text) eval(parse(text = text))
    expect_error(
      drmTMB(
        parse_formula(paste0(
          "bf(", response, " ~ x + (1 + x | id) + relmat(1 | line, K = K), ",
          "sigma ~ 1)"
        )),
        family = correlated_slope_family(name), data = dat
      )
    )
    if (name == "zero_one_beta") {
      for (atom in c("zoi", "coi")) {
        expect_error(drmTMB(
          parse_formula(paste0(
            "bf(y ~ x + (1 + x | id), sigma ~ 1, ", atom, " ~ 1 + (1 | h))"
          )),
          family = zero_one_beta(), data = dat
        ))
      }
    }
    group_constant <- transform(dat, x = as.numeric(id))
    expect_error(
      attempt("x + (1 + x | id)", data = group_constant),
      "within-group variation in the slope predictor"
    )
    missing_y <- dat
    missing_y[[if (name == "beta_binomial") "success" else "y"]][1L] <- NA
    expect_error(
      attempt(
        "x + (1 + x | id)", data = missing_y,
        missing = miss_control(response = "include")
      ),
      "missing-response integration"
    )
    expect_error(
      fit_correlated_slope(name, transform(dat, w = x), sd1 = quote(w)),
      "varies within|constant within"
    )
  })
}
