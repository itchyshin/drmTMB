# check_drm() reads each structured SD from the block of its own endpoint.

scale_field_data <- function() {
  i <- seq_len(168)
  site <- (i - 1L) %% 8L + 1L
  x <- sin(i * 0.73)
  y <- 1.2 + 0.47 * x + 0.64 * cos(site) +
    exp(0.32 * cos(site) + 0.26 * sin(site)) *
      (0.25 * cos(i * 0.31) + 0.13 * sin(i * 1.13))
  data.frame(y, x, g = factor(site))
}

scale_field_tree <- function() {
  ape::read.tree(text = paste0(
    "(((1:0.4,2:0.4):0.3,(3:0.4,4:0.4):0.3):0.2,",
    "((5:0.4,6:0.4):0.3,(7:0.4,8:0.4):0.3):0.2);"
  ))
}

test_that("a scale-only phylogenetic field has a valid SD row", {
  d <- scale_field_data()
  tree <- scale_field_tree()
  fit <- drmTMB(bf(y ~ x, sigma ~ phylo(1 | g, tree = tree)), data = d)

  row <- check_drm(fit)
  row <- row[row$check == "phylo_mu_diagnostics", ]

  expect_identical(row$status, "ok")
  expect_match(row$value, "phylo_sd=0\\.")
  expect_no_match(row$value, "sd_ratio")
})

test_that("a shared mean and scale phylogenetic field has a valid SD row", {
  d <- scale_field_data()
  tree <- scale_field_tree()
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | p | g, tree = tree), sigma ~ phylo(1 | p | g, tree = tree)),
    data = d
  )

  row <- check_drm(fit)
  row <- row[row$check == "phylo_mu_diagnostics", ]

  expect_false(row$status == "error")
  expect_match(row$value, "n_coef=2")
})

test_that("scale-only spatial, animal and relatedness fields have a valid SD row", {
  d <- scale_field_data()
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  coords <- cbind(x = rep(1:4, times = 2), y = rep(1:2, each = 4))
  rownames(coords) <- levels(d$g)

  forms <- list(
    spatial_mu_diagnostics = bf(y ~ x, sigma ~ spatial(1 | g, coords = coords)),
    animal_mu_diagnostics = bf(y ~ x, sigma ~ animal(1 | g, A = K)),
    relmat_mu_diagnostics = bf(y ~ x, sigma ~ relmat(1 | g, K = K))
  )
  for (name in names(forms)) {
    row <- check_drm(drmTMB(forms[[name]], data = d))
    row <- row[row$check == name, ]

    expect_identical(nrow(row), 1L, info = name)
    expect_false(row$status == "error", info = name)
    expect_match(row$value, "_sd=[0-9]", info = name)
  }
})

# Constant residual SD, so a structured field on `sigma` has nothing to explain.
no_scale_variation_data <- function() {
  i <- seq_len(400)
  site <- (i - 1L) %% 8L + 1L
  x <- sin(i * 0.73)
  y <- 1 + 0.5 * x + cos(site) + 0.5 * stats::qnorm(((i * 37) %% 401) / 401)
  data.frame(y, x, g = factor(site))
}

scale_field_forms <- function(d, mean) {
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  coords <- cbind(x = rep(1:4, times = 2), y = rep(1:2, each = 4))
  rownames(coords) <- levels(d$g)
  tree <- scale_field_tree()
  list(
    phylo_mu_diagnostics = bf(mean, sigma ~ phylo(1 | g, tree = tree)),
    spatial_mu_diagnostics = bf(mean, sigma ~ spatial(1 | g, coords = coords)),
    animal_mu_diagnostics = bf(mean, sigma ~ animal(1 | g, A = K)),
    relmat_mu_diagnostics = bf(mean, sigma ~ relmat(1 | g, K = K))
  )
}

test_that("a collapsed SD of a field on sigma is a note, not ok", {
  d <- no_scale_variation_data()
  forms <- scale_field_forms(d, y ~ x + g)
  for (name in names(forms)) {
    fit <- drmTMB(forms[[name]], data = d)
    expect_lt(max(fit$sdpars$sigma), 0.05)

    row <- check_drm(fit)
    row <- row[row$check == name, ]

    expect_identical(row$status, "note", info = name)
    expect_match(row$message, "log-sigma scale is below 0.05", info = name)
    expect_no_match(row$message, "non-negligible", info = name)
  }
})

test_that("an ok field on sigma claims no ratio to the residual SD", {
  d <- scale_field_data()
  forms <- scale_field_forms(d, y ~ x)
  for (name in names(forms)) {
    row <- check_drm(drmTMB(forms[[name]], data = d))
    row <- row[row$check == name, ]

    expect_identical(row$status, "ok", info = name)
    expect_match(row$message, "finite positive fitted SD", info = name)
    expect_no_match(row$message, "residual scale", info = name)
  }
})

test_that("a collapsed scale SD in a shared mean and scale field is a note", {
  d <- no_scale_variation_data()
  tree <- scale_field_tree()
  fit <- drmTMB(
    bf(y ~ x + phylo(1 | p | g, tree = tree), sigma ~ phylo(1 | p | g, tree = tree)),
    data = d
  )
  expect_lt(max(fit$sdpars$sigma), 0.05)

  row <- check_drm(fit)
  row <- row[row$check == "phylo_mu_diagnostics", ]

  expect_identical(row$status, "note")
  expect_match(row$message, "log-sigma scale is below 0.05")
})

# A direct-SD surface has one SD per group and no scalar SD.
surface_form <- function(type, mean, dpar, d) {
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  coords <- cbind(x = rep(1:4, times = 2), y = rep(1:2, each = 4))
  rownames(coords) <- levels(d$g)
  tree <- scale_field_tree()
  field <- switch(
    type,
    phylo = quote(phylo(1 | g, tree = tree)),
    spatial = quote(spatial(1 | g, coords = coords)),
    animal = quote(animal(1 | g, A = K)),
    relmat = quote(relmat(1 | g, K = K))
  )
  level <- if (type == "phylo") "phylogenetic" else type
  surface <- if (dpar == "mu") {
    bquote(sd(g, level = .(level)) ~ w)
  } else {
    bquote(sd(g, level = .(level), dpar = "sigma") ~ w)
  }
  env <- environment()
  if (dpar == "mu") {
    mean_formula <- eval(call("~", quote(y), call("+", mean[[3L]], field)), env)
    eval(call("bf", mean_formula, surface, quote(sigma ~ 1)), env)
  } else {
    scale_formula <- eval(call("~", quote(sigma), field), env)
    eval(call("bf", mean, scale_formula, surface), env)
  }
}

surface_row <- function(type, mean, dpar, d) {
  d$w <- cos(2 * as.integer(d$g))
  fit <- drmTMB(surface_form(type, mean, dpar, d), data = d)
  row <- check_drm(fit)
  list(fit = fit, row = row[row$check == paste0(type, "_mu_diagnostics"), ])
}

test_that("check_drm() summarises a direct-SD surface of a location field", {
  d <- scale_field_data()
  for (type in c("phylo", "spatial", "animal", "relmat")) {
    row <- surface_row(type, y ~ x, "mu", d)$row

    expect_identical(nrow(row), 1L, info = type)
    expect_false(row$status == "error", info = type)
    expect_match(row$value, "n_group=8; [a-z]+_sd_range=\\[", info = type)
    expect_match(row$value, "min_sd_ratio=[0-9]", info = type)
  }
})

test_that("a direct-SD surface on sigma is not compared with the residual SD", {
  d <- scale_field_data()
  for (type in c("phylo", "spatial", "animal", "relmat")) {
    row <- surface_row(type, y ~ x, "sigma", d)$row

    expect_identical(nrow(row), 1L, info = type)
    expect_false(row$status == "error", info = type)
    expect_match(row$value, "n_group=8; [a-z]+_sd_range=\\[", info = type)
    expect_no_match(row$value, "sd_ratio", info = type)
    expect_no_match(row$message, "residual scale", info = type)
  }
})

test_that("a collapsed direct-SD surface on sigma is a note", {
  d <- no_scale_variation_data()
  for (type in c("phylo", "spatial", "animal", "relmat")) {
    out <- surface_row(type, y ~ x + g, "sigma", d)
    sds <- unlist(out$fit$sdpars[grepl("^sd", names(out$fit$sdpars))])
    expect_lt(min(sds), 0.05)

    expect_identical(out$row$status, "note", info = type)
    expect_match(out$row$message, "log-sigma scale is below 0.05", info = type)
  }
})
