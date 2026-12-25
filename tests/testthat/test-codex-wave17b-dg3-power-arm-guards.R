# Lightweight DG3 harness tests. No family fit or TMB optimization is run.
.dg3w17 <- local({
  e <- new.env(parent = environment())
  sys.source(system.file("dg3-power-arm/harness.R", package = "drmTMB",
                         mustWork = TRUE), envir = e)
  sys.source(system.file("dg3-power-arm/families.R", package = "drmTMB",
                         mustWork = TRUE), envir = e)
  e
})

.dg3w17_tmp <- function(env = parent.frame()) {
  path <- tempfile("dg3-wave17-")
  dir.create(path)
  withr::defer(unlink(path, recursive = TRUE, force = TRUE), envir = env)
  path
}

.dg3w17_mock <- function() {
  # Separate enclosing environment for every test using residual mocks.
  e <- new.env(parent = .dg3w17)
  # Environment $ lookup does not inherit bindings from parent environments.
  # These helpers need direct bindings, but not a new enclosing environment.
  e$dg3_tsv_cols <- .dg3w17$dg3_tsv_cols
  e$dg3_summarize <- .dg3w17$dg3_summarize
  for (nm in c("dg3_fit_and_diagnose", ".dg3_diagnose_generated", "dg3_run_family")) {
    f <- .dg3w17[[nm]]
    environment(f) <- e
    e[[nm]] <- f
  }
  e$residuals <- function(object, type, seed, response) {
    if (!identical(type, "quantile")) stop("wrong residual type")
    if (is.function(object)) return(object(seed, response))
    object
  }
  e
}

.dg3w17_spec <- function() {
  dgp <- function(seed, n) stats::qnorm((seq_len(n) - 0.5) / n)
  fit <- function(dat) dat
  list(
    name = "mock_family", n = 40L,
    arm_a = list(dgp = dgp, fit = fit, response = NULL),
    mis_specs = list(
      list(name = "paired arm", dgp = dgp, fit_true = fit,
           fit_wrong = fit, response = 1L),
      list(name = "single arm", dgp = dgp, fit_true = NULL,
           fit_wrong = fit, response = NULL)
    )
  )
}

.dg3w17_result <- function(ok = TRUE, p = 0.01, error = NA_character_) {
  list(ok = ok, elapsed = 0.125, error = error, n = 40L,
       ks_stat = 0.1, ks_p = 0.2, chisq_stat = 3, chisq_p = 0.4,
       combined_p = p)
}

.dg3w17_bad_integer <- list(NULL, integer(), NA_integer_, NaN, Inf, -Inf,
                            1.5, "3", TRUE, c(1, 2), list(2), matrix(2),
                            .Machine$integer.max + 1)
.dg3w17_bad_path <- list(NULL, character(), NA_character_, "", "  ",
                         c("a", "b"), 1, FALSE, list("a"), matrix("a"))
.dg3w17_bad_alpha <- list(NULL, numeric(), NA_real_, NaN, Inf, -Inf, 0, 1,
                          -0.1, 1.1, "0.05", TRUE, c(0.1, 0.2), matrix(0.1))
.dg3w17_stat_names <- c("n", "ks_stat", "ks_p", "chisq_stat", "chisq_p", "combined_p")
.dg3w17_summary_names <- c("family", "arm", "role", "n_seed", "n_ok", "n_fail",
                             "rejection_rate")

test_that("DG3 mock environments expose shared helpers without leaking overrides", {
  a <- .dg3w17_mock()
  b <- .dg3w17_mock()
  expect_true(is.character(a$dg3_tsv_cols))
  expect_length(a$dg3_tsv_cols, 15L)
  expect_identical(a$dg3_tsv_cols, .dg3w17$dg3_tsv_cols)
  expect_true(is.function(a$dg3_summarize))
  expect_identical(a$dg3_summarize, .dg3w17$dg3_summarize)
  expect_identical(environment(a$dg3_run_family), a)
  expect_identical(environment(a$.dg3_diagnose_generated), a)
  expect_identical(environment(a$dg3_fit_and_diagnose), a)
  a$dg3_adequacy_stat <- function(r) stop("isolated override")
  expect_false(a$dg3_fit_and_diagnose(1:40, identity)$ok)
  expect_true(b$dg3_fit_and_diagnose(1:40, identity)$ok)
  expect_identical(.dg3w17$dg3_adequacy_stat(1:40)$n, 40L)
})

test_that("DG3 adequacy validates residuals and bin counts before calculation", {
  h <- .dg3w17
  for (x in c(.dg3w17_bad_integer, list(-2, 0, 1))) {
    expect_error(h$dg3_adequacy_stat(numeric(), x), "nbin")
  }
  for (x in list("1", character(), list(), list(1), TRUE, factor("a"), 1i)) {
    expect_error(h$dg3_adequacy_stat(x), "numeric")
  }
  for (x in list(NULL, numeric(), integer(), c(NA_real_, Inf, -Inf, NaN))) {
    z <- h$dg3_adequacy_stat(x)
    expect_identical(names(z), .dg3w17_stat_names)
    expect_identical(z$n, 0L)
    expect_true(all(vapply(z[-1L], identical, logical(1), NA_real_)))
  }
  z <- h$dg3_adequacy_stat(c(seq_len(19), NA_real_, Inf, -Inf))
  expect_identical(z$n, 19L)
  expect_true(all(is.na(unlist(z[-1L]))))
  expect_false(any(is.nan(unlist(z[-1L]))))
  expect_identical(h$dg3_adequacy_stat(1:20, 2)$n, 20L)
  expect_identical(h$dg3_adequacy_stat(1:20, 2), h$dg3_adequacy_stat(1:20, 2L))
})

test_that("DG3 adequacy preserves ordinary statistics and handles ties and underflow", {
  h <- .dg3w17
  r <- stats::qnorm((seq_len(100) - 0.5) / 100)
  expect_warning(z <- h$dg3_adequacy_stat(r), NA)
  ks <- stats::ks.test(r, "pnorm")
  counts <- tabulate(findInterval(stats::pnorm(r), seq(0, 1, length.out = 11),
                                  rightmost.closed = TRUE, all.inside = TRUE), 10L)
  chi <- stats::chisq.test(counts, p = rep(0.1, 10))
  expect_equal(z$ks_stat, unname(ks$statistic))
  expect_equal(z$ks_p, ks$p.value)
  expect_equal(z$chisq_stat, unname(chi$statistic))
  expect_equal(z$chisq_p, chi$p.value)
  expect_equal(z$combined_p, stats::pchisq(-2 * (log(ks$p.value) + log(chi$p.value)),
                                          4, lower.tail = FALSE))
  expect_identical(z, h$dg3_adequacy_stat(c(r, NA_real_, Inf, NaN, -Inf)))
  for (x in list(rep(0, 30), rep(1, 50), rep(c(-1, 1), 30),
                 rep(-1e100, 1000), rep(1e100, 1000))) {
    expect_warning(a <- h$dg3_adequacy_stat(x), NA)
    expect_true(all(is.finite(unlist(a))))
    expect_true(all(unlist(a[c("ks_p", "chisq_p", "combined_p")]) >= 0))
    expect_true(all(unlist(a[c("ks_p", "chisq_p", "combined_p")]) <= 1))
  }
  expect_identical(h$dg3_adequacy_stat(rep(100, 1000))$combined_p, 0)
  expect_warning(sparse <- h$dg3_adequacy_stat(rep(0, 30), .Machine$integer.max), NA)
  expect_equal(sparse$chisq_stat, 30 * (as.double(.Machine$integer.max) - 1))
  expect_identical(sparse$combined_p, 0)
  expect_warning(sparse2 <- h$dg3_adequacy_stat(c(rep(-100, 10), rep(100, 10)),
                                               1000001L), NA)
  expect_equal(sparse2$chisq_stat, 10 * 1000001 - 20)
})

test_that("DG3 fit arguments are checked before calling the fit function", {
  h <- .dg3w17_mock()
  for (fn in list(NULL, 1, "fit", list(), FALSE)) {
    expect_error(h$dg3_fit_and_diagnose(NULL, fn), "fit_fn")
  }
  calls <- 0L
  fn <- function(dat) { calls <<- calls + 1L; dat }
  for (x in c(.dg3w17_bad_integer[-1L], list(0, -1))) {
    expect_error(h$dg3_fit_and_diagnose(1:30, fn, response = x), "response")
  }
  for (x in .dg3w17_bad_integer[-1L]) {
    expect_error(h$dg3_fit_and_diagnose(1:30, fn, resid_seed = x), "resid_seed")
  }
  expect_identical(calls, 0L)
  fit <- function(dat) function(seed, response) {
    if (!identical(seed, -2L) || !identical(response, 2L)) stop("bad arguments")
    dat
  }
  z <- h$dg3_fit_and_diagnose(1:30, fit, response = 2L, resid_seed = -2L)
  expect_true(z$ok)
  expect_identical(z$n, 30L)
  expect_identical(z$error, NA_character_)
  expect_true(is.finite(z$elapsed) && z$elapsed >= 0)
  expect_identical(names(z), c("ok", "elapsed", "error", .dg3w17_stat_names))
  small <- h$dg3_fit_and_diagnose(1:3, identity, resid_seed = 0)
  expect_true(small$ok)
  expect_identical(small$combined_p, NA_real_)
  expect_identical(small$n, 3L)
})

test_that("DG3 model, residual and diagnostic failures become typed failed rows", {
  h <- .dg3w17_mock()
  cases <- list(
    function(dat) stop("fit\tfailed\r\nreason"),
    function(dat) warning("fit warning"),
    function(dat) function(seed, response) stop("bad residuals"),
    function(dat) NULL, function(dat) numeric(), function(dat) "oops",
    function(dat) list(1), function(dat) TRUE,
    function(dat) c(NA_real_, NaN, Inf, -Inf)
  )
  for (fn in cases) {
    expect_warning(z <- h$dg3_fit_and_diagnose(NULL, fn), NA)
    expect_false(z$ok)
    expect_true(is.character(z$error) && nzchar(z$error))
    expect_false(grepl("[\t\r\n]", z$error))
    expect_true(all(vapply(z[.dg3w17_stat_names], identical, logical(1), NA_real_)))
    expect_true(is.finite(z$elapsed))
  }
  expect_match(h$dg3_fit_and_diagnose(NULL, cases[[3L]])$error, "residuals:")
  expect_match(h$dg3_fit_and_diagnose(NULL, cases[[9L]])$error, "finite")
  h$dg3_adequacy_stat <- function(r) stop("diagnostic failed")
  z <- h$dg3_fit_and_diagnose(1:40, identity)
  expect_false(z$ok)
  expect_match(z$error, "adequacy:")
  expect_identical(z$n, NA_real_)
})

test_that("DG3 output helpers reject bad paths and invalid significance levels", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  row <- function(path, alpha = 0.05) {
    h$dg3_stream_row(path, "test", "A", "true", 1L, 40L, .dg3w17_result(), alpha)
  }
  for (path in .dg3w17_bad_path) {
    expect_error(h$dg3_write_header(path), "tsv")
    expect_error(row(path), "tsv")
    expect_error(h$dg3_heartbeat(path, "hi"), "log_file")
    expect_error(h$dg3_summarize(path), "tsv")
  }
  path <- file.path(root, "never", "bad.tsv")
  for (a in .dg3w17_bad_alpha) expect_error(row(path, a), "alpha")
  expect_false(file.exists(path))
  expect_error(h$dg3_write_header(root), "directory")
  expect_error(row(root), "directory")
  expect_error(h$dg3_heartbeat(root, "hi"), "directory")
  expect_error(h$dg3_summarize(root), "existing file")
  blocked <- file.path(root, "ordinary-file")
  writeLines("blocked", blocked)
  child <- file.path(blocked, "nested", "x.tsv")
  expect_error(h$dg3_write_header(child), "parent")
  expect_error(row(child), "parent")
  expect_error(h$dg3_heartbeat(child, "hi"), "parent")
  expect_error(h$dg3_heartbeat(file.path(root, "a.log"), NA_character_), "fmt")
  expect_error(h$dg3_heartbeat(file.path(root, "a.log"), c("a", "b")), "fmt")
  invalid_log <- file.path(root, "invalid-format", "run.log")
  expect_error(h$dg3_heartbeat(invalid_log, matrix("hi")), "fmt")
  expect_false(dir.exists(dirname(invalid_log)))
})

test_that("DG3 streaming creates parents and maintains exact TSV width", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "nested", "more", "output.tsv")
  expect_silent(h$dg3_write_header(path))
  expect_true(file.exists(path))
  header <- paste(h$dg3_tsv_cols, collapse = "\t")
  expect_identical(readLines(path), header)
  h$dg3_write_header(path)
  expect_identical(readLines(path), header)
  empty <- file.path(root, "empty.tsv")
  file.create(empty)
  h$dg3_write_header(empty)
  expect_identical(readLines(empty), header)
  log <- file.path(root, "other", "nested", "run.log")
  expect_output(h$dg3_heartbeat(log, "seed=%d\n", 2L), "seed=2")
  expect_output(h$dg3_heartbeat(log, "done\n"), "done")
  expect_identical(readLines(log), c("seed=2", "done"))
  err <- "a\tb\rc\nd\r\n\"unterminated"
  h$dg3_stream_row(path, "fam", "A", "true", 1, 40, .dg3w17_result(FALSE, NA_real_, err))
  h$dg3_stream_row(path, "fam", "A", "true", 2, 40, .dg3w17_result(TRUE, 0.05))
  h$dg3_stream_row(path, "fam", "A", "true", 3, 40, .dg3w17_result(TRUE, 0.049))
  h$dg3_stream_row(path, "fam", "A", "true", 4, 40, .dg3w17_result(TRUE, Inf))
  h$dg3_stream_row(path, "fam", "A", "true", 5, 40, .dg3w17_result(TRUE, NaN))
  lines <- readLines(path)
  expect_length(lines, 6L)
  expect_identical(lines[1L], header)
  expect_true(all(nchar(lines) - nchar(gsub("\t", "", lines)) == 14L))
  expect_match(lines[2L], "a b c d  ", fixed = TRUE)
  d <- utils::read.delim(path, quote = "", stringsAsFactors = FALSE)
  expect_identical(names(d), h$dg3_tsv_cols)
  expect_identical(d$reject, c(NA, FALSE, TRUE, NA, NA))
  expect_identical(d$ok, c(FALSE, TRUE, TRUE, TRUE, TRUE))
  expect_true(all(is.na(d$combined_p[4:5])))
  expect_equal(h$dg3_summarize(path)$rejection_rate, 0.5)
  direct <- file.path(root, "direct", "out.tsv")
  h$dg3_stream_row(direct, "fa\tm", "A\na", "tr\rue", 1, 40, .dg3w17_result())
  expect_length(readLines(direct), 2L)
  expect_identical(h$dg3_summarize(direct)$family, "fa m")
  expect_identical(h$dg3_summarize(direct)$arm, "A a")
  expect_identical(h$dg3_summarize(direct)$role, "tr ue")
})

test_that("DG3 row schema failures cannot append partial records", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "rows.tsv")
  row <- function(res, family = "fam", arm = "A", role = "true", seed = 1, n = 40) {
    h$dg3_stream_row(path, family, arm, role, seed, n, res)
  }
  z <- .dg3w17_result()
  expect_error(row(NULL), "res")
  expect_error(row(list()), "required")
  expect_error(row(list(ok = TRUE)), "required")
  expect_error(row(as.data.frame(z, stringsAsFactors = FALSE)), "res")
  expect_error(row(c(z, list(ok = FALSE))), "unique")
  expect_error(row(c(z, list(combined_p = 0.99))), "unique")
  for (field in names(z)) {
    bad <- z
    bad[[field]] <- c(1, 2)
    expect_error(row(bad), "res")
  }
  for (bad in list(NA, 1, "TRUE", logical(), matrix(TRUE), matrix(FALSE))) {
    z2 <- z
    z2$ok <- bad
    expect_error(row(z2), "ok")
  }
  expect_error(row(z, family = ""), "family")
  expect_error(row(z, arm = NA_character_), "arm")
  expect_error(row(z, role = c("a", "b")), "role")
  expect_error(row(z, seed = Inf), "seed")
  expect_error(row(z, n = 0), "n")
  expect_false(file.exists(path))
})

test_that("DG3 registry and individual family contracts validate without fitting", {
  h <- .dg3w17
  registry <- h$dg3_registry_all
  expect_true(is.list(registry))
  expect_gt(length(registry), 0L)
  expect_length(names(registry), length(registry))
  expect_false(anyNA(names(registry)))
  expect_identical(anyDuplicated(names(registry)), 0L)
  expect_true(all(nzchar(trimws(names(registry)))))
  expect_true(h$dg3_validate_registry(registry))
  expect_true(h$dg3_validate_registry())
  expect_true(all(vapply(registry, h$dg3_validate_spec, logical(1))))
  expect_true(all(vapply(registry, function(s) is.function(s$arm_a$dgp), logical(1))))
  expect_true(all(vapply(registry, function(s) length(s$mis_specs) >= 1L, logical(1))))
  s <- .dg3w17_spec()
  expect_true(h$dg3_validate_spec(s))
  expect_true(h$dg3_validate_registry(list(mock_family = s)))
  for (bad in list(NULL, list(), 1, "x", data.frame(x = 1))) {
    expect_error(h$dg3_validate_registry(bad), "registry")
  }
  expect_error(h$dg3_validate_registry(list(s)), "names")
  expect_error(h$dg3_validate_registry(setNames(list(s), "")), "names")
  expect_error(h$dg3_validate_registry(setNames(list(s), NA_character_)), "names")
  expect_error(h$dg3_validate_registry(setNames(list(s, s), c("a", "a"))), "unique")
  expect_error(h$dg3_validate_registry(list(a = s, b = s)), "unique")
  expect_error(h$dg3_validate_registry(list(broken = list())), "broken")
  s$mis_specs[[2L]]$fit_true <- NULL
  s$arm_a$response <- NULL
  expect_true(h$dg3_validate_spec(s))
})

test_that("DG3 spec guards cover malformed nested entries and exact field names", {
  h <- .dg3w17
  s <- .dg3w17_spec()
  for (bad in list(NULL, 1, "x", data.frame(x = 1))) {
    expect_error(h$dg3_validate_spec(bad), "spec")
  }
  for (bad in c(.dg3w17_bad_path, list("../escape", "sub/name", "sub\\name", ".", "..", "a\nb"))) {
    x <- s
    x$name <- bad
    expect_error(h$dg3_validate_spec(x), "name")
  }
  for (bad in c(.dg3w17_bad_integer, list(0, -1))) {
    x <- s
    x$n <- bad
    expect_error(h$dg3_validate_spec(x), "spec\\$n")
  }
  for (bad in list(NULL, 1, "x", data.frame(x = 1))) {
    x <- s
    x$arm_a <- bad
    expect_error(h$dg3_validate_spec(x), "arm_a")
    x <- s
    x$mis_specs <- bad
    expect_error(h$dg3_validate_spec(x), "mis_specs")
  }
  x <- s
  x$mis_specs <- list()
  expect_error(h$dg3_validate_spec(x), "non-empty")
  for (field in c("dgp", "fit", "response")) {
    x <- s
    x$arm_a[[field]] <- "invalid"
    expect_error(h$dg3_validate_spec(x), field)
  }
  for (field in c("name", "dgp", "fit_wrong", "fit_true", "response")) {
    x <- s
    x$mis_specs[[2L]][[field]] <- FALSE
    expect_error(h$dg3_validate_spec(x), field)
  }
  x <- s
  x$mis_specs[[1L]]$name <- "bad\tlabel"
  expect_error(h$dg3_validate_spec(x), "name")
  x <- s
  x$mis_specs[1L] <- list(NULL)
  expect_error(h$dg3_validate_spec(x), "mis_specs")
  x <- s
  x$arm_a$fit <- NULL
  x$arm_a$fit_extra <- identity
  expect_error(h$dg3_validate_spec(x), "fit")
  x <- s
  x$mis_specs[[1L]]$response <- 0
  expect_error(h$dg3_validate_spec(x), "response")
})

test_that("DG3 ordinal input guards precede RNG use and preserve ordered draws", {
  h <- .dg3w17
  withr::local_seed(19L)
  before <- .Random.seed
  for (bad in .dg3w17_bad_integer) {
    expect_error(h$dg3_ordinal_po_data(bad, 3L), "seed")
  }
  for (bad in c(.dg3w17_bad_integer, list(-1, 0))) {
    expect_error(h$dg3_ordinal_po_data(1L, bad), "n")
  }
  expect_identical(.Random.seed, before)
  a <- h$dg3_ordinal_po_data(11L, 20L)
  b <- h$dg3_ordinal_po_data(11, 20)
  expect_identical(a, b)
  expect_identical(names(a), c("x", "score"))
  expect_identical(nrow(a), 20L)
  expect_true(is.ordered(a$score))
  expect_identical(levels(a$score), c("low", "medium", "high"))
  expect_true(all(is.finite(a$x)))
  expect_false(anyNA(a$score))
  expect_identical(nrow(h$dg3_ordinal_po_data(0L, 1L)), 1L)
  expect_identical(nrow(h$dg3_ordinal_po_data(-1L, 2L)), 2L)
})

test_that("DG3 runner rejects malformed inputs before creating outputs", {
  h <- .dg3w17_mock()
  s <- .dg3w17_spec()
  root <- .dg3w17_tmp()
  out <- file.path(root, "not-created")
  bad_seeds <- list(NULL, numeric(), NA_integer_, NaN, Inf, -Inf, 1.5, "1", TRUE,
                    list(1), matrix(1:2), c(1, NA), c(1, Inf), c(1, 2.5),
                    .Machine$integer.max + 1)
  for (bad in bad_seeds) expect_error(h$dg3_run_family(s, bad, out), "seeds")
  for (bad in .dg3w17_bad_path) expect_error(h$dg3_run_family(s, 1, bad), "out_dir")
  for (bad in .dg3w17_bad_alpha) expect_error(h$dg3_run_family(s, 1, out, bad), "alpha")
  expect_error(h$dg3_run_family(list(), 1, out), "name")
  bad <- s
  bad$mis_specs[[2L]]$fit_wrong <- NULL
  expect_error(h$dg3_run_family(bad, 1, out), "fit_wrong")
  expect_false(dir.exists(out))
  blocked <- file.path(root, "blocked")
  writeLines("not a directory", blocked)
  expect_error(h$dg3_run_family(s, 1, blocked), "out_dir")
})

test_that("DG3 runner checks both output destinations before writing either file", {
  h <- .dg3w17_mock()
  s <- .dg3w17_spec()
  root <- .dg3w17_tmp()
  tsv <- file.path(root, "mock_family.tsv")
  log_file <- file.path(root, "mock_family.log")
  calls <- 0L
  s$arm_a$dgp <- function(seed, n) {
    calls <<- calls + 1L
    numeric(n)
  }
  dir.create(log_file)
  expect_error(h$dg3_run_family(s, 1L, root), "log_file.*directory")
  expect_false(file.exists(tsv))
  expect_identical(calls, 0L)
  file.create(tsv)
  expect_error(h$dg3_run_family(s, 1L, root), "log_file.*directory")
  expect_equal(file.size(tsv), 0)
  unlink(log_file, recursive = TRUE)
  unlink(tsv)
  dir.create(tsv)
  expect_error(h$dg3_run_family(s, 1L, root), "tsv.*directory")
  expect_false(file.exists(log_file))
  expect_identical(calls, 0L)
})

test_that("DG3 runner streams paired and single arms through independent DGP failures", {
  h <- .dg3w17_mock()
  s <- .dg3w17_spec()
  root <- .dg3w17_tmp()
  out <- file.path(root, "deep", "run")
  normal <- s$arm_a$dgp
  paired_calls <- 0L
  paired_fits <- 0L
  s$arm_a$dgp <- function(seed, n) {
    if (seed == 1) stop("arm A\tdgp\nfailed")
    normal(seed, n)
  }
  s$mis_specs[[1L]]$dgp <- function(seed, n) {
    paired_calls <<- paired_calls + 1L
    if (seed == 2) stop("paired\r\nDGP error")
    normal(seed, n)
  }
  paired_fit <- function(dat) {
    paired_fits <<- paired_fits + 1L
    dat
  }
  s$mis_specs[[1L]]$fit_true <- paired_fit
  s$mis_specs[[1L]]$fit_wrong <- paired_fit
  s$mis_specs[[2L]]$dgp <- function(seed, n) {
    if (seed == 3) stop("single failure")
    normal(seed, n)
  }
  expect_warning(output <- capture.output(path <- h$dg3_run_family(s, 1:3, out)), NA)
  expect_identical(path, file.path(out, "mock_family.tsv"))
  expect_true(any(grepl("start", output)))
  expect_true(any(grepl("done", output)))
  expect_true(file.exists(file.path(out, "mock_family.log")))
  expect_identical(paired_calls, 3L)
  expect_identical(paired_fits, 4L)
  d <- utils::read.delim(path, quote = "", stringsAsFactors = FALSE)
  expect_identical(names(d), h$dg3_tsv_cols)
  expect_identical(nrow(d), 12L)
  expect_identical(d$seed, rep(1:3, each = 4L))
  expect_identical(d$arm, rep(c("A", "paired arm", "paired arm", "single arm"), 3))
  expect_identical(d$role, rep(c("true", "true", "wrong", "wrong"), 3))
  expect_identical(which(!d$ok), c(1L, 6L, 7L, 12L))
  expect_true(all(is.na(d$reject[!d$ok])))
  expect_true(all(is.na(d$n_resid[!d$ok])))
  expect_true(all(grepl("dgp:", d$error[!d$ok])))
  expect_true(all(d$n_resid[d$ok] == 40L))
  expect_true(all(is.finite(d$combined_p[d$ok])))
  expect_identical(d$reject[d$ok], rep(FALSE, 8L))
  expect_length(readLines(path), 13L)
  summary <- h$dg3_summarize(path)
  expect_identical(nrow(summary), 4L)
  expect_true(all(summary$n_seed == 3L))
  expect_true(all(summary$n_fail == 1L))
  expect_true(all(summary$n_ok == 2L))
  expect_identical(summary$rejection_rate, rep(0, 4L))
  capture.output(h$dg3_run_family(s, c(-1, 0), out))
  expect_length(readLines(path), 21L)
  expect_identical(sum(readLines(path) == paste(h$dg3_tsv_cols, collapse = "\t")), 1L)
})

test_that("DG3 runner continues after fit and residual errors on the same dataset", {
  h <- .dg3w17_mock()
  s <- .dg3w17_spec()
  root <- .dg3w17_tmp()
  s$arm_a$fit <- function(dat) stop("fit failed")
  s$mis_specs[[1L]]$fit_true <- function(dat) function(seed, response) stop("resid error")
  s$mis_specs[[2L]]$fit_wrong <- function(dat) numeric()
  capture.output(path <- h$dg3_run_family(s, 1L, root))
  d <- utils::read.delim(path, quote = "", stringsAsFactors = FALSE)
  expect_identical(d$ok, c(FALSE, FALSE, TRUE, FALSE))
  expect_match(d$error[1L], "fit failed")
  expect_match(d$error[2L], "residuals:")
  expect_match(d$error[4L], "numeric")
  z <- h$dg3_summarize(path)
  expect_identical(nrow(z), 4L)
  expect_identical(sum(z$n_ok == 0L), 3L)
  expect_identical(sum(z$n_ok == 1L), 1L)
  expect_identical(z$rejection_rate[z$n_ok == 0L], rep(NA_real_, 3L))
  expect_identical(z$rejection_rate[z$n_ok == 1L], 0)
  expect_false(any(is.nan(z$rejection_rate)))
})

test_that("DG3 summary rejects missing files, missing columns and malformed flags", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "summary.tsv")
  expect_error(h$dg3_summarize(path), "existing file")
  file.create(path)
  expect_error(h$dg3_summarize(path), "Cannot read TSV")
  required <- c("family", "arm", "role", "ok", "reject")
  for (field in required) {
    writeLines(paste(setdiff(required, field), collapse = "\t"), path)
    expect_error(h$dg3_summarize(path), field)
  }
  writeLines(paste(c(required, "ok"), collapse = "\t"), path)
  expect_error(h$dg3_summarize(path), "unique")
  header <- paste(required, collapse = "\t")
  for (field in c("ok", "reject")) {
    values <- c(family = "fam", arm = "A", role = "true", ok = "TRUE", reject = "FALSE")
    values[field] <- "maybe"
    writeLines(c(header, paste(values, collapse = "\t")), path)
    expect_error(h$dg3_summarize(path), field)
  }
  for (field in c("family", "arm", "role")) {
    values <- c(family = "fam", arm = "A", role = "true", ok = "TRUE", reject = "FALSE")
    values[field] <- "  "
    writeLines(c(header, paste(values, collapse = "\t")), path)
    expect_error(h$dg3_summarize(path), field)
  }
})

test_that("DG3 empty summaries have stable column order and storage types", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "zero.tsv")
  h$dg3_write_header(path)
  expect_warning(z <- h$dg3_summarize(path), NA)
  expect_s3_class(z, "data.frame")
  expect_identical(names(z), .dg3w17_summary_names)
  expect_identical(nrow(z), 0L)
  expect_identical(unname(vapply(z, typeof, character(1))),
                   c("character", "character", "character", "integer", "integer",
                     "integer", "double"))
  expect_identical(row.names(z), character())
  writeLines("family\tarm\trole\tok\treject", path)
  expect_identical(h$dg3_summarize(path), z)
})

test_that("DG3 summary excludes failed and unknown-status rejection decisions", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "status.tsv")
  writeLines(c(
    "family\tarm\trole\tok\treject",
    "fam\tA\ttrue\tTRUE\tFALSE",
    "fam\tA\ttrue\tTRUE\tNA",
    "fam\tA\ttrue\tFALSE\tTRUE",
    "fam\tA\ttrue\tNA\tTRUE",
    "fam\tB\twrong\tFALSE\tTRUE",
    "fam\tB\twrong\tNA\tFALSE"
  ), path)
  expect_warning(z <- h$dg3_summarize(path), NA)
  expect_identical(z$arm, c("A", "B"))
  expect_identical(z$n_seed, c(4L, 2L))
  expect_identical(z$n_ok, c(2L, 0L))
  expect_identical(z$n_fail, c(1L, 1L))
  expect_identical(z$rejection_rate, c(0, NA_real_))
  expect_false(any(is.nan(z$rejection_rate)))
})

test_that("DG3 grouping cannot collide on spaces and preserves missing decisions", {
  h <- .dg3w17
  root <- .dg3w17_tmp()
  path <- file.path(root, "groups.tsv")
  header <- "family\tarm\trole\tok\treject"
  rows <- c(
    "fam\tleft right\twrong\tTRUE\tTRUE",
    "fam\tleft\tright wrong\tFALSE\tNA",
    "fam\tleft right\twrong\tTRUE\tFALSE",
    "fam\tleft\tright wrong\tFALSE\tNA",
    "other\tleft right\twrong\t1\t1",
    "001\tA\ttrue\t0\tNA",
    "NA\tA\ttrue\tT\tF",
    "fam\tB\ttrue\tNA\tNA"
  )
  writeLines(c(header, rows), path)
  expect_warning(z <- h$dg3_summarize(path), NA)
  expect_identical(names(z), .dg3w17_summary_names)
  expect_identical(nrow(z), 6L)
  expect_identical(row.names(z), as.character(seq_len(nrow(z))))
  expect_identical(order(z$arm, z$role, z$family), seq_len(nrow(z)))
  expect_false(any(is.nan(z$rejection_rate)))
  expect_true(all(c("001", "NA") %in% z$family))
  a <- z[z$family == "fam" & z$arm == "left right", , drop = FALSE]
  b <- z[z$family == "fam" & z$arm == "left", , drop = FALSE]
  expect_identical(a$n_seed, 2L)
  expect_identical(a$n_ok, 2L)
  expect_identical(a$n_fail, 0L)
  expect_identical(a$rejection_rate, 0.5)
  expect_identical(b$n_seed, 2L)
  expect_identical(b$n_fail, 2L)
  expect_identical(b$rejection_rate, NA_real_)
  expect_identical(z$rejection_rate[z$family == "other"], 1)
  expect_identical(z$rejection_rate[z$family == "NA"], 0)
  expect_identical(z$n_ok[z$arm == "B"], 0L)
  expect_identical(z$n_fail[z$arm == "B"], 0L)
  writeLines(c(header, rev(rows)), path)
  expect_identical(h$dg3_summarize(path), z)
  writeLines(c(header, rows[1L]), path)
  single <- h$dg3_summarize(path)
  expect_identical(nrow(single), 1L)
  expect_identical(single$n_seed, 1L)
  expect_identical(single$rejection_rate, 1)
  expect_identical(row.names(single), "1")
})
