# refs #1741: REML + miss_control(response = "include") fits the bivariate Gaussian
# model with location fixed effects or one matching (1 | p | g) pair. Structured
# location, univariate and missing-predictor models stay refused.

test_that("REML response include refuses structured location with a named error", {
  skip_on_cran()
  set.seed(1741L)
  n <- 24L
  labels <- paste0("id", seq_len(n))
  K <- outer(seq_len(n), seq_len(n), function(i, j) 0.35^abs(i - j))
  diag(K) <- diag(K) + 0.15
  dimnames(K) <- list(labels, labels)
  dat <- data.frame(
    y = stats::rnorm(n) + 0.3,
    x = stats::rnorm(n),
    id = factor(labels, levels = labels)
  )
  dat$y[[3L]] <- NA_real_
  coords <- cbind(e = stats::runif(n), n = stats::runif(n))
  rownames(coords) <- labels
  tree <- structure(
    list(
      edge = cbind(n + 1L, seq_len(n)),
      edge.length = rep(1, n),
      Nnode = 1L,
      tip.label = labels
    ),
    class = "phylo"
  )
  formulas <- list(
    relmat = bf(y ~ x + relmat(1 | id, K = K)),
    animal = bf(y ~ x + animal(1 | id, A = K)),
    spatial = bf(y ~ x + spatial(1 | id, coords = coords)),
    phylo = bf(y ~ x + phylo(1 | id, tree = tree))
  )
  for (provider in names(formulas)) {
    expect_error(
      drmTMB(
        formulas[[provider]],
        family = gaussian(),
        data = dat,
        REML = TRUE,
        missing = miss_control(response = "include")
      ),
      class = "drmTMB_reml_structured_missing_response_unsupported",
      info = provider
    )
  }
})

test_that("a missing predictor alone keeps the generic missing-data message", {
  skip_on_cran()
  set.seed(1741L)
  n <- 24L
  labels <- paste0("id", seq_len(n))
  K <- outer(seq_len(n), seq_len(n), function(i, j) 0.35^abs(i - j))
  dimnames(K) <- list(labels, labels)
  dat <- data.frame(
    y = stats::rnorm(n),
    x = stats::rnorm(n),
    id = factor(labels, levels = labels)
  )
  dat$x[[3L]] <- NA_real_
  err <- expect_error(
    drmTMB(
      bf(y ~ x + relmat(1 | id, K = K)),
      family = gaussian(),
      data = dat,
      REML = TRUE,
      missing = miss_control(response = "include")
    ),
    "missing-data engine"
  )
  expect_false(
    inherits(err, "drmTMB_reml_structured_missing_response_unsupported")
  )
})

# The data of issue #1741: 100 rows, 20 groups, y1 missing in six rows.
reml_1741_data <- function() {
  set.seed(1)
  G <- 20L
  n <- 100L
  g <- factor(sample(rep(seq_len(G), length.out = n)))
  x1 <- stats::rnorm(n)
  x2 <- stats::rnorm(n)
  u <- matrix(stats::rnorm(2 * G, sd = 0.7), G, 2)
  e1 <- stats::rnorm(n)
  e2 <- 0.4 * e1 + sqrt(1 - 0.16) * stats::rnorm(n)
  y1 <- 1 + 0.5 * x1 + u[g, 1L] + e1
  y2 <- -1 + 0.8 * x2 + u[g, 2L] + e2
  y1[c(3L, 17L, 41L, 58L, 77L, 90L)] <- NA_real_
  data.frame(y1, y2, x1, x2, g)
}

reml_1741_grouped <- function() {
  bf(
    mu1 = y1 ~ x1 + (1 | p | g),
    mu2 = y2 ~ x2 + (1 | p | g),
    sigma1 = ~1,
    sigma2 = ~1,
    rho12 = ~1
  )
}

reml_1741_fixed <- function() {
  bf(mu1 = y1 ~ x1, mu2 = y2 ~ x2, sigma1 = ~1, sigma2 = ~1, rho12 = ~1)
}

reml_1741_fit <- function(formula, data, ...) {
  drmTMB(
    formula,
    family = biv_gaussian(),
    data = data,
    REML = TRUE,
    missing = miss_control(response = "include"),
    ...
  )
}

# Restricted log-likelihood of the observed entries, computed densely from the
# formula in the issue, with the GLS mean coefficients.
reml_1741_dense <- function(data, sigma, rho, Sigma_g = matrix(0, 2L, 2L)) {
  n <- nrow(data)
  observed <- !is.na(c(data$y1, data$y2))
  X <- rbind(
    cbind(1, data$x1, 0, 0),
    cbind(0, 0, 1, data$x2)
  )[observed, ]
  y <- c(data$y1, data$y2)[observed]
  R <- diag(sigma) %*% matrix(c(1, rho, rho, 1), 2L) %*% diag(sigma)
  same_group <- outer(data$g, data$g, "==") + 0
  V <- (kronecker(R, diag(n)) + kronecker(Sigma_g, same_group))[observed, observed]
  Vi <- solve(V)
  A <- crossprod(X, Vi %*% X)
  beta <- solve(A, crossprod(X, Vi %*% y))
  r <- y - X %*% beta
  list(
    logLik = as.numeric(
      -(length(y) - ncol(X)) / 2 * log(2 * pi) -
        determinant(V)$modulus / 2 - determinant(A)$modulus / 2 -
        crossprod(r, Vi %*% r) / 2
    ),
    beta = as.numeric(beta)
  )
}

test_that("bivariate (1 | p | g) REML keeps rows with one response (#1741)", {
  d <- reml_1741_data()
  fit <- reml_1741_fit(reml_1741_grouped(), d)
  expect_identical(fit$estimator, "REML")
  expect_identical(convergence_status(fit), "converged")
  expect_equal(nobs(fit), 100L)
  # DRModels.jl and nlme::lme (one row per observed entry) both give this value.
  expect_lt(abs(as.numeric(logLik(fit)) - -309.5849017), 1e-6)
  beta <- c(coef(fit)$mu1, coef(fit)$mu2)
  expect_equal(
    unname(beta), c(1.13265, 0.72802, -0.81286, 0.84650), tolerance = 1e-4
  )

  sd_g <- unname(fit$sdpars$mu)
  cor_g <- unname(unlist(fit$corpars))
  dense <- reml_1741_dense(
    d,
    sigma = c(sigma(fit)$sigma1[[1L]], sigma(fit)$sigma2[[1L]]),
    rho = rho12(fit)[[1L]],
    Sigma_g = diag(sd_g) %*% matrix(c(1, cor_g, cor_g, 1), 2L) %*% diag(sd_g)
  )
  expect_lt(abs(as.numeric(logLik(fit)) - dense$logLik), 1e-7)
  expect_equal(unname(beta), dense$beta, tolerance = 1e-6)
})

test_that("fixed-effect bivariate REML keeps rows with one response (#1741)", {
  d <- reml_1741_data()
  d$y2[c(5L, 22L, 58L)] <- NA_real_ # row 58 has neither response
  fit <- reml_1741_fit(reml_1741_fixed(), d)
  expect_identical(fit$estimator, "REML")
  expect_identical(convergence_status(fit), "converged")
  negative <- function(par) {
    -reml_1741_dense(d, sigma = exp(par[1:2]), rho = tanh(par[[3L]]))$logLik
  }
  sigma_hat <- c(sigma(fit)$sigma1[[1L]], sigma(fit)$sigma2[[1L]])
  at_fit <- reml_1741_dense(d, sigma = sigma_hat, rho = rho12(fit)[[1L]])
  expect_lt(abs(as.numeric(logLik(fit)) - at_fit$logLik), 1e-7)
  expect_equal(
    unname(c(coef(fit)$mu1, coef(fit)$mu2)), at_fit$beta, tolerance = 1e-6
  )
  # The fit is at the maximum of the dense criterion.
  best <- stats::optim(
    c(log(sigma_hat), atanh(rho12(fit)[[1L]])) + 0.1, negative, method = "BFGS",
    control = list(reltol = 1e-14)
  )
  expect_lt(abs(-best$value - as.numeric(logLik(fit))), 1e-7)
})

test_that("complete pairs give the same REML fit under both policies (#1741)", {
  d <- stats::na.omit(reml_1741_data())
  kept <- reml_1741_fit(reml_1741_grouped(), d)
  dropped <- drmTMB(
    reml_1741_grouped(), family = biv_gaussian(), data = d, REML = TRUE
  )
  expect_equal(as.numeric(logLik(kept)), as.numeric(logLik(dropped)))
  expect_equal(coef(kept), coef(dropped))
})

test_that("a mean design that loses rank among the observed rows is named (#1741)", {
  d <- reml_1741_data()
  d$level <- factor(rep(c("a", "b"), length.out = 100L))
  # Level "b" occurs only in rows whose y1 is missing.
  d$y1[d$level == "b"] <- NA_real_
  formula <- bf(
    mu1 = y1 ~ x1 + level, mu2 = y2 ~ x2, sigma1 = ~1, sigma2 = ~1, rho12 = ~1
  )
  err <- expect_error(
    reml_1741_fit(formula, d),
    class = "drmTMB_reml_observed_design_rank_deficient"
  )
  expect_match(conditionMessage(err), "levelb", fixed = TRUE)
  expect_match(conditionMessage(err), "mu1", fixed = TRUE)
  expect_match(
    gsub("\\s+", " ", conditionMessage(err)), "do not determine", fixed = TRUE
  )

  # The same level is observed, but only in rows with weight 0.
  d <- reml_1741_data()
  d$level <- factor(rep(c("a", "b"), length.out = 100L))
  expect_error(
    reml_1741_fit(formula, d, weights = as.numeric(d$level == "a")),
    class = "drmTMB_reml_observed_design_rank_deficient"
  )

  # More columns than observed entries, in the other response.
  d <- reml_1741_data()
  d$y2[-(1:3)] <- NA_real_
  d$z1 <- d$x1^2
  d$z2 <- d$x1^3
  expect_error(
    suppressWarnings(reml_1741_fit(
      bf(
        mu1 = y1 ~ x1, mu2 = y2 ~ x2 + z1 + z2,
        sigma1 = ~1, sigma2 = ~1, rho12 = ~1
      ),
      d
    )),
    class = "drmTMB_reml_observed_design_rank_deficient"
  )
})

test_that("a row with weight 0 does not enter the partial-pair REML fit (#1741)", {
  d <- reml_1741_data()
  weight <- rep(1, 100L)
  weight[c(1L, 3L, 50L)] <- 0
  weighted <- reml_1741_fit(reml_1741_grouped(), d, weights = weight)
  removed <- reml_1741_fit(reml_1741_grouped(), d[weight > 0, ])
  expect_equal(
    as.numeric(logLik(weighted)), as.numeric(logLik(removed)), tolerance = 1e-8
  )
  expect_equal(coef(weighted), coef(removed), tolerance = 1e-5)
})

test_that("other bivariate shapes with a missing response stay refused (#1741)", {
  d <- reml_1741_data()
  refused <- list(
    scale_predictor = bf(
      mu1 = y1 ~ x1, mu2 = y2 ~ x2, sigma1 = ~x1, sigma2 = ~1, rho12 = ~1
    ),
    correlation_predictor = bf(
      mu1 = y1 ~ x1, mu2 = y2 ~ x2, sigma1 = ~1, sigma2 = ~1, rho12 = ~x1
    ),
    slopes = bf(
      mu1 = y1 ~ x1 + (0 + x1 | p | g), mu2 = y2 ~ x2 + (0 + x1 | p | g),
      sigma1 = ~1, sigma2 = ~1, rho12 = ~1
    ),
    correlated_block = bf(
      mu1 = y1 ~ x1 + (1 + x1 | p | g), mu2 = y2 ~ x2 + (1 + x1 | p | g),
      sigma1 = ~1, sigma2 = ~1, rho12 = ~1
    ),
    scale_random = bf(
      mu1 = y1 ~ x1, mu2 = y2 ~ x2,
      sigma1 = ~ 1 + (1 | s | g), sigma2 = ~ 1 + (1 | s | g), rho12 = ~1
    )
  )
  for (shape in names(refused)) {
    expect_error(
      reml_1741_fit(refused[[shape]], d),
      class = "drmTMB_reml_missing_response_unsupported",
      info = shape
    )
  }
  # An unmatched (1 | p | g) has no bivariate route at all, under ML or REML.
  expect_error(
    reml_1741_fit(
      bf(
        mu1 = y1 ~ x1 + (1 | p | g), mu2 = y2 ~ x2,
        sigma1 = ~1, sigma2 = ~1, rho12 = ~1
      ),
      d
    ),
    "without a supported partner"
  )
  # A missing predictor is not a missing response.
  d$x2[[8L]] <- NA_real_
  expect_error(
    reml_1741_fit(reml_1741_grouped(), d),
    "missing-data engine"
  )
})

test_that("univariate Gaussian REML still refuses response include with missing y", {
  skip_on_cran()
  set.seed(1)
  n <- 40L
  dat <- data.frame(
    id = rep(paste0("g", seq_len(5L)), each = 8L),
    x = stats::rnorm(n),
    y = stats::rnorm(n)
  )
  dat$y[[3L]] <- NA_real_
  expect_error(
    drmTMB(
      bf(y ~ x + (1 | id)),
      family = gaussian(),
      data = dat,
      REML = TRUE,
      missing = miss_control(response = "include")
    ),
    "missing-data engine"
  )
})

test_that("bivariate REML still refuses miss_control(predictor = model)", {
  skip_on_cran()
  set.seed(2)
  n <- 30L
  d <- data.frame(
    y1 = stats::rnorm(n),
    y2 = stats::rnorm(n),
    x = stats::rnorm(n),
    z = stats::rnorm(n)
  )
  d$z[[4L]] <- NA_real_
  expect_error(
    drmTMB(
      bf(mu1 = y1 ~ x + mi(z), mu2 = y2 ~ x, sigma1 = ~1, sigma2 = ~1, rho12 = ~1),
      family = biv_gaussian(),
      data = d,
      REML = TRUE,
      missing = miss_control(predictor = "model")
    ),
    "missing-data engine"
  )
})
