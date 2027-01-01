# Direct upper-tail survival probability tests for exceedance() and
# fitted_distribution()$p(..., lower.tail = FALSE) (Refs #2225).

exceedance_balanced_tree_2225 <- function(n_tip = 8L) {
  edges <- matrix(integer(), ncol = 2L)
  edge_lengths <- numeric()
  next_node <- n_tip + 1L

  build <- function(tips) {
    if (length(tips) == 1L) {
      return(tips)
    }
    node <- next_node
    next_node <<- next_node + 1L
    mid <- length(tips) / 2L
    left <- build(tips[seq_len(mid)])
    right <- build(tips[seq.int(mid + 1L, length(tips))])
    edges <<- rbind(edges, c(node, left), c(node, right))
    edge_lengths <<- c(edge_lengths, 1, 1)
    node
  }

  build(seq_len(n_tip))
  structure(
    list(
      edge = edges,
      edge.length = edge_lengths,
      tip.label = paste0("sp_", seq_len(n_tip)),
      Nnode = n_tip - 1L
    ),
    class = "phylo"
  )
}

test_that("gaussian exceedance() preserves positive far upper tails and metadata (Refs #2225)", {
  data <- data.frame(y = stats::qnorm(stats::ppoints(40)))
  fit <- drmTMB(bf(y ~ 1, sigma ~ 1), family = gaussian(), data = data)
  p <- fitted_distribution(fit)$params

  # Exact issue #2225 reproduction: lower CDF rounds to 1 at mu + 9 * sigma.
  threshold <- p$mu[1] + 9 * p$sigma[1]
  expect_identical(stats::pnorm(threshold, p$mu[1], p$sigma[1]), 1)

  exc <- exceedance(fit, threshold)
  expected <- stats::pnorm(threshold, p$mu, p$sigma, lower.tail = FALSE)

  expect_true(all(exc > 0))
  expect_equal(as.numeric(exc) / expected, rep(1, nrow(p)), tolerance = 1e-12)
  expect_identical(attr(exc, "calibrated"), FALSE)
  expect_identical(attr(exc, "lower.tail"), FALSE)
  expect_equal(attr(exc, "threshold"), rep(threshold, nrow(p)))

  # Per-row thresholds preserve row-wise upper tails and threshold metadata.
  per_row <- p$mu + seq(8.5, 10.5, length.out = nrow(p)) * p$sigma
  exc_vec <- exceedance(fit, per_row)
  expected_vec <- stats::pnorm(per_row, p$mu, p$sigma, lower.tail = FALSE)

  expect_true(all(exc_vec > 0))
  expect_equal(as.numeric(exc_vec) / expected_vec, rep(1, nrow(p)), tolerance = 1e-12)
  expect_identical(attr(exc_vec, "calibrated"), FALSE)
  expect_identical(attr(exc_vec, "lower.tail"), FALSE)
  expect_equal(attr(exc_vec, "threshold"), per_row)

  # Lower-tail semantics remain unchanged.
  exc_lower <- exceedance(fit, per_row, lower.tail = TRUE)
  expect_equal(
    as.numeric(exc_lower),
    stats::pnorm(per_row, p$mu, p$sigma, lower.tail = TRUE),
    tolerance = 1e-12
  )
  expect_identical(attr(exc_lower, "lower.tail"), TRUE)
  expect_equal(attr(exc_lower, "threshold"), per_row)

  # Boundary thresholds (-Inf and Inf).
  expect_equal(as.numeric(exceedance(fit, -Inf)), rep(1, nrow(p)))
  expect_equal(as.numeric(exceedance(fit, Inf)), rep(0, nrow(p)))
  expect_equal(as.numeric(exceedance(fit, -Inf, lower.tail = TRUE)), rep(0, nrow(p)))
  expect_equal(as.numeric(exceedance(fit, Inf, lower.tail = TRUE)), rep(1, nrow(p)))

  # newdata route also preserves far upper tails.
  nd <- data.frame(y = c(0, 1))
  p_nd <- fitted_distribution(fit, newdata = nd)$params
  thr_nd <- p_nd$mu + c(9, 10) * p_nd$sigma
  exc_nd <- exceedance(fit, thr_nd, newdata = nd)
  expected_nd <- stats::pnorm(thr_nd, p_nd$mu, p_nd$sigma, lower.tail = FALSE)
  expect_true(all(exc_nd > 0))
  expect_equal(as.numeric(exc_nd) / expected_nd, c(1, 1), tolerance = 1e-12)
  expect_equal(attr(exc_nd, "threshold"), thr_nd)
})

test_that("gaussian meta_V exceedance() uses total observation SD for far upper tails (Refs #2225)", {
  set.seed(20261228)
  n <- 30
  x <- stats::rnorm(n)
  V <- stats::runif(n, 0.05, 0.25)
  dat <- data.frame(
    y = 0.2 + 0.4 * x + stats::rnorm(n, sd = sqrt(V + 0.35^2)),
    x = x,
    V = V
  )
  fit <- drmTMB(bf(y ~ x + meta_V(V = V), sigma ~ 1), family = gaussian(), data = dat)
  fd <- fitted_distribution(fit)
  sd_total <- sqrt(fd$params$V_known + fd$params$sigma^2)
  thr <- fd$params$mu + 9.5 * sd_total

  exc <- exceedance(fit, thr)
  expected <- stats::pnorm(thr, fd$params$mu, sd_total, lower.tail = FALSE)
  expect_true(all(exc > 0))
  expect_equal(as.numeric(exc) / expected, rep(1, n), tolerance = 1e-12)
  expect_equal(attr(exc, "threshold"), thr)

  nd <- data.frame(x = c(-1, 1), V = c(0.1, 0.2))
  fd_nd <- fitted_distribution(fit, newdata = nd)
  sd_nd <- sqrt(fd_nd$params$V_known + fd_nd$params$sigma^2)
  thr_nd <- fd_nd$params$mu + c(9, 10) * sd_nd
  exc_nd <- exceedance(fit, thr_nd, newdata = nd)
  expected_nd <- stats::pnorm(thr_nd, fd_nd$params$mu, sd_nd, lower.tail = FALSE)
  expect_true(all(exc_nd > 0))
  expect_equal(as.numeric(exc_nd) / expected_nd, c(1, 1), tolerance = 1e-12)
  expect_equal(attr(exc_nd, "threshold"), thr_nd)
})

test_that("ordinary and phylogenetic bivariate Gaussian corpair exceedance() preserve far upper tails (Refs #2225)", {
  set.seed(20261229)
  n_id <- 12L
  n_each <- 4L
  id <- factor(rep(seq_len(n_id), each = n_each))
  n <- length(id)
  x <- stats::rnorm(n)
  eco_id <- stats::rnorm(n_id)
  eco <- eco_id[id]
  rho_g <- 0.8 * tanh(0.3 + 0.8 * eco_id)
  u1 <- stats::rnorm(n_id)
  u2 <- rho_g * u1 + sqrt(1 - rho_g^2) * stats::rnorm(n_id)
  e1 <- stats::rnorm(n)
  e2 <- 0.1 * e1 + sqrt(1 - 0.1^2) * stats::rnorm(n)
  dat_grp <- data.frame(
    id = id,
    x = x,
    ecology = eco,
    y1 = 0.2 + 0.4 * x + 0.5 * u1[id] + 0.3 * e1,
    y2 = -0.1 - 0.3 * x + 0.5 * u2[id] + 0.35 * e2
  )

  fit_grp <- drmTMB(
    bf(
      mu1 = y1 ~ x + (1 | p | id),
      mu2 = y2 ~ x + (1 | p | id),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      corpair(id, level = "group", block = "p", from = "mu1", to = "mu2") ~ ecology
    ),
    family = biv_gaussian(),
    data = dat_grp
  )

  for (resp in 1:2) {
    p <- fitted_distribution(fit_grp, response = resp)$params
    thr <- p$mu + 9 * p$sigma
    exc <- exceedance(fit_grp, thr, response = resp)
    expected <- stats::pnorm(thr, p$mu, p$sigma, lower.tail = FALSE)
    expect_true(all(exc > 0))
    expect_equal(as.numeric(exc) / expected, rep(1, nrow(p)), tolerance = 1e-12)
    expect_identical(attr(exc, "calibrated"), FALSE)
    expect_identical(attr(exc, "lower.tail"), FALSE)
    expect_equal(attr(exc, "threshold"), thr)
  }

  # Phylogenetic bivariate Gaussian corpair route.
  set.seed(20261230)
  n_tip <- 8L
  tree <- exceedance_balanced_tree_2225(n_tip)
  A <- drmTMB:::drm_phylo_tip_covariance(tree)
  z_sp <- seq(-1, 1, length.out = n_tip)
  rho_p <- 0.8 * tanh(0.2 + 0.8 * z_sp)
  c_load <- sqrt((1 + rho_p) / 2)
  d_load <- sqrt((1 - rho_p) / 2)
  z1 <- as.vector(t(chol(A)) %*% stats::rnorm(n_tip))
  z2 <- as.vector(t(chol(A)) %*% stats::rnorm(n_tip))
  ph1 <- 0.5 * (c_load * z1 + d_load * z2)
  ph2 <- 0.5 * (c_load * z1 - d_load * z2)
  names(ph1) <- tree$tip.label
  names(ph2) <- tree$tip.label
  names(z_sp) <- tree$tip.label
  sp <- rep(tree$tip.label, each = 4L)
  xp <- stats::rnorm(length(sp))
  ep1 <- stats::rnorm(length(sp))
  ep2 <- 0.1 * ep1 + sqrt(1 - 0.1^2) * stats::rnorm(length(sp))
  dat_phylo <- data.frame(
    y1 = 0.2 + 0.3 * xp + ph1[sp] + 0.25 * ep1,
    y2 = -0.1 - 0.2 * xp + ph2[sp] + 0.25 * ep2,
    x = xp,
    species = sp,
    z_species = z_sp[sp]
  )

  fit_phylo <- drmTMB(
    bf(
      mu1 = y1 ~ x + phylo(1 | p | species, tree = tree),
      mu2 = y2 ~ x + phylo(1 | p | species, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      corpair(species, level = "phylogenetic", block = "p", from = "mu1", to = "mu2") ~ z_species
    ),
    family = biv_gaussian(),
    data = dat_phylo
  )

  for (resp in 1:2) {
    p <- fitted_distribution(fit_phylo, response = resp)$params
    thr <- p$mu + 9 * p$sigma
    exc <- exceedance(fit_phylo, thr, response = resp)
    expected <- stats::pnorm(thr, p$mu, p$sigma, lower.tail = FALSE)
    expect_true(all(exc > 0))
    expect_equal(as.numeric(exc) / expected, rep(1, nrow(p)), tolerance = 1e-12)
    expect_identical(attr(exc, "calibrated"), FALSE)
    expect_identical(attr(exc, "lower.tail"), FALSE)
    expect_equal(attr(exc, "threshold"), thr)
  }
})

test_that("other continuous atom-free families preserve positive far upper tails (Refs #2225)", {
  # Direct registry checks where lower-tail CDF rounds to 1.
  dpq_ln <- drmTMB:::drm_family_dpq_lognormal()
  p_ln <- data.frame(mu = 0.2, sigma = 0.5)
  thr_ln <- exp(p_ln$mu + 9 * p_ln$sigma)
  expect_identical(stats::plnorm(thr_ln, p_ln$mu, p_ln$sigma), 1)
  res_ln <- dpq_ln$p(thr_ln, p_ln, lower.tail = FALSE)
  exp_ln <- stats::plnorm(thr_ln, p_ln$mu, p_ln$sigma, lower.tail = FALSE)
  expect_gt(res_ln, 0)
  expect_equal(res_ln / exp_ln, 1, tolerance = 1e-12)

  dpq_st <- drmTMB:::drm_family_dpq_student()
  p_st <- data.frame(mu = 0, sigma = 1, nu = 50)
  thr_st <- 20
  expect_identical(stats::pt(thr_st, df = p_st$nu), 1)
  res_st <- dpq_st$p(thr_st, p_st, lower.tail = FALSE)
  exp_st <- stats::pt(thr_st, df = p_st$nu, lower.tail = FALSE)
  expect_gt(res_st, 0)
  expect_equal(res_st / exp_st, 1, tolerance = 1e-12)

  dpq_ga <- drmTMB:::drm_family_dpq_gamma()
  p_ga <- data.frame(mu = 2, sigma = 0.5)
  nat_ga <- drmTMB:::drm_gamma_shape_scale(p_ga$mu, p_ga$sigma)
  thr_ga <- 30
  expect_identical(stats::pgamma(thr_ga, shape = nat_ga$shape, scale = nat_ga$scale), 1)
  res_ga <- dpq_ga$p(thr_ga, p_ga, lower.tail = FALSE)
  exp_ga <- stats::pgamma(thr_ga, shape = nat_ga$shape, scale = nat_ga$scale, lower.tail = FALSE)
  expect_gt(res_ga, 0)
  expect_equal(res_ga / exp_ga, 1, tolerance = 1e-12)

  dpq_be <- drmTMB:::drm_family_dpq_beta()
  p_be <- data.frame(mu = 0.5, sigma = 0.2)
  nat_be <- drmTMB:::drm_beta_shapes(p_be$mu, p_be$sigma)
  thr_be <- 0.99
  expect_identical(stats::pbeta(thr_be, shape1 = nat_be$shape1, shape2 = nat_be$shape2), 1)
  res_be <- dpq_be$p(thr_be, p_be, lower.tail = FALSE)
  exp_be <- stats::pbeta(thr_be, shape1 = nat_be$shape1, shape2 = nat_be$shape2, lower.tail = FALSE)
  expect_gt(res_be, 0)
  expect_equal(res_be / exp_be, 1, tolerance = 1e-12)

  # End-to-end lognormal exceedance() fit check and fd$p() lower.tail validation.
  set.seed(20261231)
  dat_ln <- data.frame(y = stats::rlnorm(30, meanlog = 0.2, sdlog = 0.4))
  fit_ln <- drmTMB(bf(y ~ 1, sigma ~ 1), family = lognormal(), data = dat_ln)
  fd_ln <- fitted_distribution(fit_ln)
  thr_fit <- exp(fd_ln$params$mu[1] + 9 * fd_ln$params$sigma[1])
  exc_ln <- exceedance(fit_ln, thr_fit)
  expected_ln <- stats::plnorm(
    thr_fit,
    meanlog = fd_ln$params$mu,
    sdlog = fd_ln$params$sigma,
    lower.tail = FALSE
  )
  expect_true(all(exc_ln > 0))
  expect_equal(as.numeric(exc_ln) / expected_ln, rep(1, nrow(fd_ln$params)), tolerance = 1e-12)
  expect_error(fd_ln$p(1, lower.tail = NA), "TRUE or FALSE")

  # Discrete fallback preserves 1 - F(threshold) semantics.
  set.seed(20261232)
  dat_p <- data.frame(y = stats::rpois(30, lambda = 3))
  fit_p <- drmTMB(bf(y ~ 1), family = poisson(), data = dat_p)
  fd_p <- fitted_distribution(fit_p)
  expect_equal(
    as.numeric(exceedance(fit_p, 2)),
    1 - fd_p$p(rep(2, nrow(dat_p))),
    tolerance = 1e-12
  )
  expect_equal(
    as.numeric(exceedance(fit_p, 2, lower.tail = TRUE)),
    fd_p$p(rep(2, nrow(dat_p))),
    tolerance = 1e-12
  )
})
