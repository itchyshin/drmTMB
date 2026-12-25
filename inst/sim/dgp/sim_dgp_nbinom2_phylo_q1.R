phase18_nbinom2_phylo_q1_validate_numeric <- function(
  x,
  name,
  scalar = FALSE,
  whole = FALSE,
  minimum = -Inf,
  positive = FALSE
) {
  if (
    !is.numeric(x) || !is.null(dim(x)) || !length(x) ||
      (scalar && length(x) != 1L) || any(!is.finite(x))
  ) {
    stop(
      "`", name, "` must contain ",
      if (scalar) "one finite number." else "finite numeric values.",
      call. = FALSE
    )
  }
  if (whole && any(x != floor(x) | x > .Machine$integer.max)) {
    stop("`", name, "` must contain whole numbers in integer range.", call. = FALSE)
  }
  if (positive && any(x <= 0)) {
    stop("`", name, "` must be positive.", call. = FALSE)
  }
  if (any(x < minimum)) {
    stop(
      "`", name, "` must be ",
      if (minimum == 0) "non-negative." else paste0("at least ", minimum, "."),
      call. = FALSE
    )
  }
  invisible(x)
}

phase18_nbinom2_phylo_q1_conditions <- function(
  n_species = c(20L, 40L),
  n_per_species = c(4L, 8L),
  sd_phylo = c(0, 0.25, 0.60),
  mean_count = c(1.5, 4.0),
  sigma_baseline = c(0.45, 0.80),
  beta_mu_x = -0.20,
  beta_sigma_z = 0.15,
  tree_shape = c("balanced", "mildly_uneven")
) {
  number <- phase18_nbinom2_phylo_q1_validate_numeric
  number(n_species, "n_species", whole = TRUE, minimum = 2)
  number(n_per_species, "n_per_species", whole = TRUE, positive = TRUE)
  number(sd_phylo, "sd_phylo", minimum = 0)
  number(mean_count, "mean_count", positive = TRUE)
  number(sigma_baseline, "sigma_baseline", positive = TRUE)
  number(beta_mu_x, "beta_mu_x")
  number(beta_sigma_z, "beta_sigma_z")
  if (
    !is.character(tree_shape) || !is.null(dim(tree_shape)) ||
      !length(tree_shape) || anyNA(tree_shape) ||
      any(!tree_shape %in% c("balanced", "mildly_uneven"))
  ) {
    stop(
      "`tree_shape` must contain only \"balanced\" or \"mildly_uneven\".",
      call. = FALSE
    )
  }
  conditions <- expand.grid(
    n_species = as.integer(n_species),
    n_per_species = as.integer(n_per_species),
    sd_phylo = sd_phylo,
    mean_count = mean_count,
    sigma_baseline = sigma_baseline,
    beta_mu_x = beta_mu_x,
    beta_sigma_z = beta_sigma_z,
    tree_shape = tree_shape,
    KEEP.OUT.ATTRS = FALSE,
    stringsAsFactors = FALSE
  )
  conditions
}

phase18_dgp_nbinom2_phylo_q1 <- function(
  n_species,
  n_per_species,
  beta_mu = c("(Intercept)" = log(2.5), x = -0.20),
  beta_sigma = c("(Intercept)" = log(0.55), z = 0.15),
  sd_phylo = 0.35,
  tree_shape = "balanced",
  seed = NULL,
  cell_id = NA_character_,
  replicate = NA_integer_
) {
  if (missing(n_species)) {
    stop("`n_species` is required.", call. = FALSE)
  }
  if (missing(n_per_species)) {
    stop("`n_per_species` is required.", call. = FALSE)
  }
  number <- phase18_nbinom2_phylo_q1_validate_numeric
  number(n_species, "n_species", scalar = TRUE, whole = TRUE, minimum = 2)
  number(
    n_per_species, "n_per_species",
    scalar = TRUE, whole = TRUE, positive = TRUE
  )
  if (as.double(n_species) * n_per_species > .Machine$integer.max) {
    stop("`n_species` times `n_per_species` exceeds integer range.", call. = FALSE)
  }
  pair <- function(x, labels, name) {
    number(x, name)
    if (
      length(x) != 2L ||
        (!is.null(names(x)) && !setequal(names(x), labels))
    ) {
      stop(
        "`", name, "` must contain two coefficients for ",
        paste(labels, collapse = " and "), ".",
        call. = FALSE
      )
    }
    phase18_named_pair(x, labels, name)
  }
  beta_mu <- pair(beta_mu, c("(Intercept)", "x"), "beta_mu")
  beta_sigma <- pair(beta_sigma, c("(Intercept)", "z"), "beta_sigma")
  phase18_assert_nonnegative_number(sd_phylo, "sd_phylo")
  tree_shape <- phase18_nbinom2_phylo_q1_tree_shape(tree_shape)
  if (!is.null(seed)) {
    number(seed, "seed", scalar = TRUE, whole = TRUE, minimum = 0)
  }
  if (
    !is.character(cell_id) || !is.null(dim(cell_id)) ||
      length(cell_id) != 1L || (!is.na(cell_id) && !nzchar(trimws(cell_id)))
  ) {
    stop("`cell_id` must be one non-empty string or NA_character_.", call. = FALSE)
  }
  if (!identical(replicate, NA_integer_) && !identical(replicate, NA_real_)) {
    number(replicate, "replicate", scalar = TRUE, whole = TRUE, positive = TRUE)
  }

  draw <- function() {
    tree <- phase18_nbinom2_phylo_q1_tree(n_species, tree_shape)
    covariance <- phase18_nbinom2_phylo_q1_tip_correlation(tree)
    phylo_effect <- as.vector(
      (t(chol(covariance)) %*% stats::rnorm(n_species)) * sd_phylo
    )
    names(phylo_effect) <- tree$tip.label

    species <- factor(
      rep(tree$tip.label, each = n_per_species),
      levels = tree$tip.label
    )
    x <- rep(seq(-1, 1, length.out = n_per_species), times = n_species)
    z <- rep(seq(-0.8, 0.8, length.out = n_per_species), times = n_species)
    eta_mu <- unname(
      beta_mu[["(Intercept)"]] +
        beta_mu[["x"]] * x +
        phylo_effect[as.character(species)]
    )
    eta_sigma <- unname(
      beta_sigma[["(Intercept)"]] +
        beta_sigma[["z"]] * z
    )
    mu <- exp(eta_mu)
    sigma <- exp(eta_sigma)
    if (any(!is.finite(mu) | mu <= 0)) {
      stop("`beta_mu` and `sd_phylo` imply invalid means.", call. = FALSE)
    }
    if (any(!is.finite(sigma) | sigma <= 0)) {
      stop("`beta_sigma` implies invalid scales.", call. = FALSE)
    }
    size <- 1 / sigma^2
    if (any(!is.finite(size) | size <= 0)) {
      stop("`beta_sigma` implies invalid NB2 sizes.", call. = FALSE)
    }
    count <- as.integer(stats::rnbinom(length(mu), size = size, mu = mu))
    if (any(!is.finite(count))) {
      stop("Generated counts are outside the supported range.", call. = FALSE)
    }

    dat <- data.frame(
      count = count,
      x = x,
      z = z,
      species = species,
      eta_mu = eta_mu,
      eta_sigma = eta_sigma,
      mu = mu,
      sigma = sigma,
      cell_id = cell_id,
      replicate = replicate,
      stringsAsFactors = FALSE
    )
    attr(dat, "truth") <- list(
      surface = "nbinom2_phylo_q1",
      beta_mu = beta_mu,
      beta_sigma = beta_sigma,
      sd = stats::setNames(sd_phylo, "phylo(1 | species)"),
      comparator_sd = stats::setNames(sd_phylo, "(1 | species)"),
      tree = tree,
      tree_shape = tree_shape,
      n_species = n_species,
      n_per_species = n_per_species,
      mean_count = exp(beta_mu[["(Intercept)"]]),
      sigma_baseline = exp(beta_sigma[["(Intercept)"]])
    )
    dat
  }

  if (is.null(seed)) {
    draw()
  } else {
    phase18_with_seed(seed, draw)
  }
}

phase18_nbinom2_phylo_q1_tree <- function(n_species, tree_shape = "balanced") {
  if (missing(n_species)) {
    stop("`n_species` is required.", call. = FALSE)
  }
  phase18_nbinom2_phylo_q1_validate_numeric(
    n_species, "n_species", scalar = TRUE, whole = TRUE, minimum = 2
  )
  if (n_species > floor(.Machine$integer.max / 2)) {
    stop("`n_species` exceeds the supported tree node range.", call. = FALSE)
  }
  tree_shape <- phase18_nbinom2_phylo_q1_tree_shape(tree_shape)

  edges <- matrix(integer(), ncol = 2L)
  edge_lengths <- numeric()
  next_node <- n_species + 1L

  split_index <- function(n_tip) {
    if (identical(tree_shape, "balanced")) {
      return(floor(n_tip / 2L))
    }
    max(1L, min(n_tip - 1L, floor(n_tip / 3L)))
  }

  build <- function(tips) {
    if (length(tips) == 1L) {
      return(list(node = tips, height = 0))
    }
    node <- next_node
    next_node <<- next_node + 1L
    mid <- split_index(length(tips))
    left <- build(tips[seq_len(mid)])
    right <- build(tips[seq.int(mid + 1L, length(tips))])
    height <- max(left$height, right$height) + 1
    edges <<- rbind(edges, c(node, left$node), c(node, right$node))
    edge_lengths <<- c(
      edge_lengths,
      height - left$height,
      height - right$height
    )
    list(node = node, height = height)
  }

  build(seq_len(n_species))
  structure(
    list(
      edge = edges,
      edge.length = edge_lengths,
      tip.label = paste0("sp_", seq_len(n_species)),
      Nnode = n_species - 1L
    ),
    class = "phylo"
  )
}

phase18_nbinom2_phylo_q1_tip_correlation <- function(tree) {
  if (missing(tree) || !is.list(tree) || !inherits(tree, "phylo")) {
    stop("`tree` must be a phylo object.", call. = FALSE)
  }
  tips <- tree[["tip.label"]]
  edges <- tree[["edge"]]
  lengths <- tree[["edge.length"]]
  nodes <- tree[["Nnode"]]
  if (
    !is.character(tips) || !is.null(dim(tips)) || length(tips) < 2L ||
      anyNA(tips) || any(!nzchar(trimws(tips))) || anyDuplicated(tips) > 0L ||
      !is.matrix(edges) || !is.numeric(edges) || ncol(edges) != 2L ||
      nrow(edges) == 0L || any(!is.finite(edges)) ||
      any(edges < 1 | edges != floor(edges)) ||
      !is.numeric(lengths) || !is.null(dim(lengths)) ||
      length(lengths) != nrow(edges) || any(!is.finite(lengths)) ||
      any(lengths < 0) || !is.numeric(nodes) || !is.null(dim(nodes)) ||
      length(nodes) != 1L || !is.finite(nodes) ||
      nodes < 1 || nodes != floor(nodes) ||
      nrow(edges) != length(tips) + nodes - 1 ||
      any(edges > length(tips) + nodes) ||
      any(edges[, 1L] <= length(tips)) ||
      anyDuplicated(edges[, 2L]) > 0L ||
      !all(seq_along(tips) %in% edges[, 2L])
  ) {
    stop("`tree` has invalid tips, nodes, edges or branch lengths.", call. = FALSE)
  }
  root <- setdiff(unique(edges[, 1L]), edges[, 2L])
  if (length(root) != 1L) {
    stop("`tree` must have one root.", call. = FALSE)
  }
  reached <- root
  repeat {
    children <- edges[edges[, 1L] %in% reached, 2L]
    expanded <- unique(c(reached, children))
    if (length(expanded) == length(reached)) {
      break
    }
    reached <- expanded
  }
  if (length(reached) != length(tips) + nodes) {
    stop("`tree` must be connected and acyclic.", call. = FALSE)
  }
  covariance <- tryCatch(
    drmTMB:::drm_phylo_tip_covariance(tree),
    error = function(e) {
      stop("Invalid `tree`: ", conditionMessage(e), call. = FALSE)
    }
  )
  if (
    !is.matrix(covariance) || !is.numeric(covariance) ||
      !all(dim(covariance) == length(tips)) ||
      any(!is.finite(covariance)) || any(diag(covariance) <= 0)
  ) {
    stop("`tree` must imply finite, positive tip variances.", call. = FALSE)
  }
  diag_sd <- sqrt(diag(covariance))
  correlation <- covariance / outer(diag_sd, diag_sd)
  if (any(!is.finite(correlation))) {
    stop("`tree` implies non-finite tip correlations.", call. = FALSE)
  }
  correlation
}

phase18_nbinom2_phylo_q1_tree_shape <- function(tree_shape) {
  ok <- c("balanced", "mildly_uneven")
  if (
    missing(tree_shape) || !is.character(tree_shape) ||
      !is.null(dim(tree_shape)) || length(tree_shape) != 1L ||
      is.na(tree_shape) || !tree_shape %in% ok
  ) {
    stop(
      "`tree_shape` must be \"balanced\" or \"mildly_uneven\".",
      call. = FALSE
    )
  }
  tree_shape
}

phase18_assert_nonnegative_number <- function(x, name) {
  ok <- is.numeric(x) &&
    is.null(dim(x)) &&
    length(x) == 1L &&
    is.finite(x) &&
    x >= 0
  if (!ok) {
    stop("`", name, "` must be one non-negative finite number.", call. = FALSE)
  }
  invisible(x)
}
