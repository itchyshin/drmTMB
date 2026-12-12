tmb_data_sd_fixture <- function() {
  withr::with_seed(1907L, {
    n_groups <- 48L
    group <- factor(rep(seq_len(n_groups), each = 12L))
    z_group <- rep(c(-1, 1), each = n_groups / 2L)
    z <- z_group[group]
    x <- rep(seq(-1, 1, length.out = 12L), n_groups)
    b <- stats::rnorm(n_groups, sd = exp(-0.35 + 0.4 * z_group))
    eta <- 0.25 + 0.45 * x + b[group]
    p <- stats::plogis(eta)
    n <- length(x)
    rate <- exp(0.6 + eta)
    y_beta <- stats::rbeta(n, 18 * p, 18 * (1 - p))
    y_zoi <- y_beta
    mass <- stats::runif(n)
    y_zoi[mass < 0.12] <- 0
    y_zoi[mass >= 0.12 & mass < 0.23] <- 1
    y_binom <- stats::rbinom(n, 8L, p)
    y_ord <- cut(
      eta + stats::rlogis(n), c(-Inf, -0.8, 0.35, 1.3, Inf),
      ordered_result = TRUE
    )
    y_pois <- stats::rpois(n, rate)
    y_nb <- stats::rnbinom(n, mu = rate, size = 4)
    prob_zero <- stats::dnbinom(0, mu = rate, size = 4)
    y_trunc_nb <- stats::qnbinom(
      stats::runif(n, min = prob_zero, max = 1), mu = rate, size = 4
    )
    data <- data.frame(
      x, z, group, y_beta, y_zoi, y_binom, y_ord, y_pois, y_nb,
      y_trunc_nb, failures = 8L - y_binom
    )
    cases <- list(
      beta = list(bf(y_beta ~ x + (1 | group), sd(group) ~ z), beta_family()),
      zero_one_beta = list(
        bf(y_zoi ~ x + (1 | group), sd(group) ~ z), zero_one_beta()
      ),
      binomial = list(
        bf(cbind(y_binom, failures) ~ x + (1 | group), sd(group) ~ z),
        binomial()
      ),
      cumulative_logit = list(
        bf(y_ord ~ x + (1 | group), sd(group) ~ z), cumulative_logit()
      ),
      poisson = list(bf(y_pois ~ x + (1 | group), sd(group) ~ z), poisson()),
      nbinom2 = list(bf(y_nb ~ x + (1 | group), sd(group) ~ z), nbinom2()),
      truncated_nbinom2 = list(
        bf(y_trunc_nb ~ x + (1 | group), sd(group) ~ z), truncated_nbinom2()
      )
    )
    list(data = data, cases = cases)
  })
}

tmb_data_sd_summary <- function(fit) {
  list(
    logLik = as.numeric(logLik(fit)),
    fixed = fixef(fit),
    log_sd = coef(fit, dpar = "sd(group)")
  )
}
