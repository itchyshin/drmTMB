test_that("%||% replaces only NULL and forces the fallback only when needed", {
  coalesce <- get("%||%", asNamespace("drmTMB"), inherits = FALSE)
  values <- list(
    FALSE, 0, 0L, "", NA, NA_integer_, NA_real_, NA_character_, NaN,
    logical(), integer(), numeric(), character(), raw(), list(), list(NULL),
    factor(character()), matrix(numeric(), 0L, 2L)
  )
  for (x in values) {
    expect_identical(coalesce(x, stop("forced fallback")), x)
  }
  expect_null(coalesce(NULL, NULL))
  expect_identical(coalesce(NULL, FALSE), FALSE)
  expect_error(coalesce(NULL, stop("needed fallback")), "needed fallback")
  calls <- 0L
  expect_identical(coalesce(NULL, {
    calls <- calls + 1L
    calls
  }), 1L)
  expect_identical(calls, 1L)
})

test_that("the foreign method list matches NAMESPACE and local functions", {
  methods <- drmTMB:::.drmtmb_foreign_s3_methods
  expect_identical(methods, list(
    fixef = c("drmTMB", "drmTMB_julia", "drmTMB_julia_xfam"),
    ranef = "drmTMB"
  ))
  ns <- asNamespace("drmTMB")
  path <- system.file("NAMESPACE", package = "drmTMB", mustWork = TRUE)
  lines <- gsub("[[:space:]]", "", readLines(path, warn = FALSE))
  entries <- grep("^S3method\\((nlme::)?(fixef|ranef),", lines, value = TRUE)
  entries <- sub("nlme::", "", entries, fixed = TRUE)
  expected <- character()
  for (generic in names(methods)) {
    expect_identical(get(generic, ns), getExportedValue("nlme", generic))
    for (class in methods[[generic]]) {
      expected <- c(expected, sprintf("S3method(%s,%s)", generic, class))
      method <- get(paste(generic, class, sep = "."), ns, inherits = FALSE)
      expect_true(is.function(method))
    }
  }
  expect_identical(sort(entries), sort(expected))
})

test_that("nlme resolves all methods on load and after repeated registration", {
  register <- drmTMB:::register_foreign_s3_methods
  methods <- drmTMB:::.drmtmb_foreign_s3_methods
  check_lookup <- function() {
    for (generic in names(methods)) {
      for (class in methods[[generic]]) {
        name <- paste(generic, class, sep = ".")
        expect_identical(
          utils::getS3method(generic, class, envir = asNamespace("nlme")),
          get(name, asNamespace("drmTMB"), inherits = FALSE)
        )
      }
    }
  }
  check_lookup()
  success <- list(value = TRUE, visible = FALSE)
  expect_identical(withVisible(register(dry_run = TRUE)), success)
  for (i in seq_len(2L)) {
    expect_identical(withVisible(register()), success)
    check_lookup()
  }
})

test_that("dry runs and incomplete namespaces do not install invalid methods", {
  # Redirect a local copy to isolated bindings without modifying loaded packages.
  register <- drmTMB:::register_foreign_s3_methods
  mocks <- new.env(parent = environment(register))
  environment(register) <- mocks
  failure <- list(value = FALSE, visible = FALSE)
  mocks$requireNamespace <- function(...) FALSE
  mocks$asNamespace <- function(...) stop("unavailable namespace")
  expect_identical(withVisible(register()), failure)

  parent <- new.env(parent = emptyenv())
  parent$fixef.drmTMB <- identity
  local_ns <- new.env(parent = parent)
  local_ns$ranef.drmTMB <- identity
  local_ns$fixef.drmTMB_julia <- 42
  target <- new.env(parent = emptyenv())
  mocks$requireNamespace <- function(...) TRUE
  mocks$asNamespace <- function(pkg) if (pkg == "nlme") target else local_ns
  mocks$registerS3method <- function(generic, class, method, envir) {
    assign(paste(generic, class, sep = "."), method, envir = envir)
  }
  expect_identical(withVisible(register(dry_run = TRUE)), failure)
  expect_length(ls(target), 0L)
  expect_identical(withVisible(register()), failure)
  expect_identical(ls(target), "ranef.drmTMB")
  expect_identical(target$ranef.drmTMB, identity)
})

test_that("optional emmeans hooks cannot block nlme when absent", {
  on_load <- drmTMB:::.onLoad
  mocks <- new.env(parent = environment(on_load))
  environment(on_load) <- mocks
  emm <- new.env(parent = emptyenv())
  mocks$asNamespace <- function(pkg) emm
  mocks$register_foreign_s3_methods <- function() TRUE
  mocks$requireNamespace <- function(...) FALSE
  expect_true(on_load(NULL, "drmTMB"))
  mocks$requireNamespace <- function(...) TRUE
  expect_true(on_load(NULL, "drmTMB"))
  emm$.emm_register <- function(...) emm$args <- list(...)
  expect_true(on_load(NULL, "drmTMB"))
  expect_identical(emm$args, list("drmTMB", "drmTMB"))
})
