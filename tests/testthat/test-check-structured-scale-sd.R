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

# Every group has the same share of boundary (or zero) responses, so a field
# on `zoi`, `coi` or `hu` has nothing to explain.
no_group_variation_data <- function() {
  i <- seq_len(640)
  site <- (i - 1L) %% 8L + 1L
  k <- (i - 1L) %/% 8L
  x <- sin(i * 0.73)
  prop <- stats::plogis(0.3 + 0.5 * x + 0.5 * stats::qnorm(((i * 37) %% 641) / 641))
  zo <- ifelse(k %% 4L == 0L, as.numeric(k %% 8L == 0L), prop)
  count <- ifelse(k %% 4L == 0L, 0, 1 + (k * 7L) %% 5L)
  data.frame(x, zo, count, g = factor(site))
}

test_that("a collapsed SD of a field on zoi, coi or hu is a note", {
  d <- no_group_variation_data()
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  cases <- list(
    zoi = list(bf(zo ~ x, zoi ~ relmat(1 | g, K = K)), zero_one_beta()),
    coi = list(bf(zo ~ x, coi ~ relmat(1 | g, K = K)), zero_one_beta()),
    hu = list(
      bf(count ~ x, sigma ~ 1, hu ~ relmat(1 | g, K = K)),
      truncated_nbinom2()
    )
  )
  for (dpar in names(cases)) {
    fit <- drmTMB(cases[[dpar]][[1L]], family = cases[[dpar]][[2L]], data = d)
    expect_lt(max(unlist(fit$sdpars)), 0.05)

    row <- check_drm(fit)
    row <- row[row$check == "relmat_mu_diagnostics", ]

    expect_identical(row$status, "note", info = dpar)
    expect_match(
      row$message,
      paste0("link scale of `", dpar, "` is below 0.05"),
      info = dpar
    )
  }
})

test_that("a pooled direct-SD surface row counts groups, not SD values", {
  d <- scale_field_data()
  d$w <- cos(2 * as.integer(d$g))
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  coords <- cbind(x = rep(1:4, times = 2), y = rep(1:2, each = 4))
  rownames(coords) <- levels(d$g)
  tree <- scale_field_tree()

  forms <- list(
    phylo = bf(
      y ~ x + phylo(1 + x | g, tree = tree),
      sd(g, level = "phylogenetic", dpar = "mu", coef = "(Intercept)") ~ w,
      sd(g, level = "phylogenetic", dpar = "mu", coef = "x") ~ w,
      sigma ~ 1
    ),
    spatial = bf(
      y ~ x + spatial(1 + x | g, coords = coords),
      sd(g, level = "spatial", dpar = "mu", coef = "(Intercept)") ~ w,
      sd(g, level = "spatial", dpar = "mu", coef = "x") ~ w,
      sigma ~ 1
    ),
    animal = bf(
      y ~ x + animal(1 + x | g, A = K),
      sd(g, level = "animal", dpar = "mu", coef = "(Intercept)") ~ w,
      sd(g, level = "animal", dpar = "mu", coef = "x") ~ w,
      sigma ~ 1
    ),
    relmat = bf(
      y ~ x + relmat(1 + x | g, K = K),
      sd(g, level = "relmat", dpar = "mu", coef = "(Intercept)") ~ w,
      sd(g, level = "relmat", dpar = "mu", coef = "x") ~ w,
      sigma ~ 1
    )
  )
  for (type in names(forms)) {
    row <- check_drm(drmTMB(forms[[type]], data = d))
    row <- row[row$check == paste0(type, "_mu_diagnostics"), ]
    label <- if (type %in% c("animal", "relmat")) "structured" else type

    expect_match(
      row$value,
      paste0("n_group=8; n_surface=2; pooled_", label, "_sd_range=\\["),
      info = type
    )
    expect_match(row$value, paste0("pooled_median_", label, "_sd="), info = type)
    # Both coefficients have a surface, so no scalar SD joins them.
    expect_no_match(row$value, "n_scalar_sd", info = type)
  }
})

test_that("a pooled bivariate direct-SD surface row counts groups", {
  d <- scale_field_data()
  d$y2 <- -0.2 + 0.3 * d$x + 0.5 * cos(as.integer(d$g)) +
    0.4 * sin(seq_len(nrow(d)) * 1.7)
  d$w <- cos(2 * as.integer(d$g))
  tree <- scale_field_tree()
  fit <- drmTMB(
    bf(
      mu1 = y ~ x + phylo(1 | p | g, tree = tree),
      mu2 = y2 ~ x + phylo(1 | p | g, tree = tree),
      sigma1 = ~1,
      sigma2 = ~1,
      rho12 = ~1,
      sd_phylo1(g) ~ w,
      sd_phylo2(g) ~ w
    ),
    family = c(gaussian(), gaussian()),
    data = d
  )
  row <- check_drm(fit)
  row <- row[row$check == "phylo_mu_diagnostics", ]

  expect_match(row$value, "n_group=8; n_surface=2; pooled_phylo_sd_range=\\[")
})

test_that("a bivariate row with one surface keeps the other response's SD", {
  d <- scale_field_data()
  d$w <- cos(2 * as.integer(d$g))
  # No variation between groups, so the field with a scalar SD collapses.
  flat <- 0.5 * sin(seq_len(nrow(d)) * 1.7)
  d$flat <- -0.2 + 0.3 * d$x + flat - stats::ave(flat, d$g)
  K <- 0.5^abs(outer(1:8, 1:8, "-"))
  dimnames(K) <- list(levels(d$g), levels(d$g))
  coords <- cbind(x = rep(1:4, times = 2), y = rep(1:2, each = 4))
  rownames(coords) <- levels(d$g)
  tree <- scale_field_tree()
  fields <- list(
    phylo = quote(phylo(1 | p | g, tree = tree)),
    spatial = quote(spatial(1 | p | g, coords = coords)),
    animal = quote(animal(1 | p | g, A = K)),
    relmat = quote(relmat(1 | p | g, K = K))
  )
  # The response with the surface, then the one with only a scalar SD.
  layouts <- list(
    c(surface = "sd_phylo1", mu1 = "y", mu2 = "flat", scalar = "mu2"),
    c(surface = "sd_phylo2", mu1 = "flat", mu2 = "y", scalar = "mu1")
  )
  env <- environment()
  for (type in names(fields)) {
    for (layout in layouts) {
      info <- paste(type, layout[["surface"]])
      mean_formula <- function(response) {
        rhs <- call("+", quote(x), fields[[type]])
        eval(call("~", as.name(response), rhs), env)
      }
      surface <- str2lang(paste0(layout[["surface"]], "(g) ~ w"))
      form <- eval(
        call(
          "bf",
          mu1 = mean_formula(layout[["mu1"]]),
          mu2 = mean_formula(layout[["mu2"]]),
          sigma1 = quote(~1),
          sigma2 = quote(~1),
          rho12 = quote(~1),
          surface
        ),
        env
      )
      fit <- drmTMB(form, family = c(gaussian(), gaussian()), data = d)
      scalar <- fit$sdpars$mu[startsWith(
        names(fit$sdpars$mu),
        paste0(layout[["scalar"]], ":")
      )]
      expect_length(scalar, 1L)
      expect_lt(unname(scalar), 0.05)

      row <- check_drm(fit)
      row <- row[row$check == paste0(type, "_mu_diagnostics"), ]
      label <- if (type %in% c("animal", "relmat")) "structured" else type

      expect_identical(row$status, "note", info = info)
      expect_match(
        row$value,
        paste0(
          "n_group=8; n_surface=1; n_scalar_sd=1; pooled_",
          label,
          "_sd_range=[",
          format_check_number(unname(scalar)),
          ","
        ),
        fixed = TRUE,
        info = info
      )
      ratio <- as.numeric(sub(".*min_sd_ratio=", "", row$value))
      expect_lt(ratio, 0.05)
    }
  }
})
