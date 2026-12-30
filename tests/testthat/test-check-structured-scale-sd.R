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
