test_that("degenerate fit with optimizer code 0 warns at fit time (#1996)", {
  set.seed(20261016)
  x <- rnorm(50)
  d <- data.frame(y = as.integer(x > 0), x = x)
  expect_warning(
    fit <- drmTMB(bf(y ~ x), family = binomial(), data = d),
    class = "drmTMB_degenerate_status_warning"
  )
  expect_identical(convergence_status(fit), "degenerate")
  expect_identical(as.integer(fit$opt$convergence), 0L)
  expect_false(is_converged(fit))
})

test_that("converged Gaussian fit does not emit degenerate status warning (#1996)", {
  set.seed(1996)
  d <- data.frame(y = rnorm(30), x = rnorm(30))
  expect_no_warning(
    fit <- drmTMB(
      bf(y ~ x, sigma ~ 1),
      family = gaussian(),
      data = d
    )
  )
  expect_true(is_converged(fit))
})

# cli 3.6 formats bullets before the condition is built, so `cnd$body` is
# NULL and the message is one string. An `i` name is the info-bullet prefix.
degenerate_status_bullets <- function(cnd) {
  lines <- strsplit(conditionMessage(cnd), "\n", fixed = TRUE)[[1L]]
  lines <- lines[nzchar(lines)]
  info <- paste0(cli::symbol$info, " ")
  named_i <- startsWith(lines, info)
  text <- lines
  text[named_i] <- substring(lines[named_i], nchar(info) + 1L)
  stats::setNames(text, ifelse(named_i, "i", ""))
}

test_that("degenerate-status geometry hint keeps its info bullet name (#1996)", {
  withr::local_options(cli.condition_width = Inf)
  set.seed(20261016)
  x <- rnorm(50)
  d <- data.frame(y = as.integer(x > 0), x = x)
  captured <- NULL
  expect_warning(
    fit <- withCallingHandlers(
      drmTMB(bf(y ~ x), family = binomial(), data = d),
      drmTMB_degenerate_status_warning = function(w) {
        captured <<- w
      }
    ),
    class = "drmTMB_degenerate_status_warning"
  )
  bullets <- degenerate_status_bullets(captured)
  geometry <- paste(
    "Binomial / Bernoulli fixed-effect design has (quasi-)complete separation;",
    "the maximum-likelihood estimate does not exist."
  )
  expect_identical(names(bullets), c("", "i", "i"))
  expect_identical(unname(bullets[names(bullets) == "i"])[[1L]], geometry)
  expect_true(all(names(bullets)[-1L] == "i"))

  local_mocked_bindings(
    drm_degenerate_status_geometry_hint = function(fit) NULL,
    .package = "drmTMB"
  )
  bare <- NULL
  expect_warning(
    withCallingHandlers(
      drmTMB:::drm_warn_if_degenerate_status(fit),
      drmTMB_degenerate_status_warning = function(w) {
        bare <<- w
      }
    ),
    class = "drmTMB_degenerate_status_warning"
  )
  bare_bullets <- degenerate_status_bullets(bare)
  expect_length(bare_bullets, 2L)
  expect_identical(names(bare_bullets), c("", "i"))
  expect_identical(bare_bullets[[1L]], bullets[[1L]])
  expect_identical(
    bare_bullets[[2L]],
    unname(bullets[names(bullets) == "i"])[[2L]]
  )
  expect_match(
    bare_bullets[[2L]],
    "Treat the estimates and standard errors with caution",
    fixed = TRUE
  )
})

test_that("bootstrap replicates of a degenerate fit do not repeat the warning (#1996)", {
  set.seed(1996)
  d <- data.frame(y = rnorm(40), x = rnorm(40))
  d$x2 <- 2 * d$x
  expect_warning(
    fit <- drmTMB(bf(y ~ x + x2, sigma ~ 1), family = gaussian(), data = d),
    class = "drmTMB_degenerate_status_warning"
  )
  replicate_warnings <- 0L
  ci <- withCallingHandlers(
    suppressMessages(confint(fit, method = "bootstrap", R = 4, seed = 1)),
    drmTMB_degenerate_status_warning = function(w) {
      replicate_warnings <<- replicate_warnings + 1L
      invokeRestart("muffleWarning")
    },
    warning = function(w) invokeRestart("muffleWarning")
  )
  expect_identical(replicate_warnings, 0L)
})
