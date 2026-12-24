# Fast regression tests. No model fits, Julia, or external commands required.

# Override lookups in a private copy without modifying the package namespace.
wave9b_local_function <- function(fun, bindings) {
  environment(fun) <- list2env(bindings, parent = environment(fun))
  fun
}

wave9b_provenance <- function(path) {
  force(path)
  fun <- wave9b_local_function(
    drmTMB::drm_provenance,
    list(system.file = function(...) path)
  )
  fun()
}

wave9b_baked <- function(lines) {
  path <- tempfile(fileext = ".dcf")
  on.exit(unlink(path), add = TRUE)
  writeLines(lines, path, useBytes = TRUE)
  wave9b_provenance(path)
}

wave9b_abc_file <- function() {
  path <- tempfile(pattern = "drm sha256 ")
  writeBin(charToRaw("abc"), path)
  path
}

wave9b_abc_hash <- paste0(
  "ba7816bf8f01cfea414140de5dae2223",
  "b00361a396177a9cb410ff61f20015ad"
)

test_that("formula environment lookup requires an exact env field", {
  lookup <- drmTMB:::drm_formula_env
  actual <- new.env(parent = emptyenv())
  fallback <- new.env(parent = emptyenv())
  other <- new.env(parent = emptyenv())
  expect_identical(lookup(list(env = actual), fallback), actual)
  expect_identical(lookup(list(environment_backup = other), fallback), fallback)
  expect_identical(lookup(list(env_extra = other), fallback), fallback)
  expect_identical(lookup(list(env_extra = other, env = actual), fallback), actual)
  expect_identical(lookup(list(env = actual, env = other), fallback), actual)
  expect_identical(lookup(list(env = actual), stop("unused fallback")), actual)
  for (bad in list(NULL, list(), list(env = NULL), list(env = NA),
                   list(env = list(actual)), 1L, "not a formula", y ~ x,
                   matrix(1L), data.frame(env = 1L))) {
    expect_identical(lookup(bad, fallback), fallback)
  }
})

test_that("formula environment containers do not inherit env bindings", {
  lookup <- drmTMB:::drm_formula_env
  parent <- new.env(parent = emptyenv())
  container <- new.env(parent = parent)
  actual <- new.env(parent = emptyenv())
  fallback <- new.env(parent = emptyenv())
  parent$env <- actual
  container$environment_backup <- actual
  expect_identical(lookup(container, fallback), fallback)
  container$env <- NULL
  expect_identical(lookup(container, fallback), fallback)
  container$env <- actual
  expect_identical(lookup(container, stop("unused fallback")), actual)
})

test_that("bf retains the calling environment for formula consumers", {
  captured <- local({
    here <- environment()
    f <- drmTMB::bf(y ~ x, sigma ~ z)
    list(here = here, f = f)
  })
  expect_s3_class(captured$f, "drm_formula")
  expect_identical(drmTMB:::drm_formula_env(captured$f, emptyenv()), captured$here)
  expect_identical(captured$f$names, c("", ""))
})

test_that("malformed provenance lookup results produce typed unavailable records", {
  missing_path <- tempfile()
  existing <- tempfile()
  on.exit(unlink(existing), add = TRUE)
  writeLines(c("GitSHA: abc", "GitDirty: FALSE"), existing)
  bad_paths <- list(
    NULL, character(), NA_character_, "", missing_path, tempdir(),
    c(missing_path, missing_path), 1L, FALSE, matrix(existing),
    data.frame(path = existing), factor(existing)
  )
  for (path in bad_paths) {
    result <- wave9b_provenance(path)
    expect_identical(result$source, "unavailable")
    expect_identical(result$git_sha, NA_character_)
    expect_identical(result$git_dirty, NA)
    expect_identical(result$build_time, NA_character_)
    expect_true(is.character(result$reason) && !is.na(result$reason) &&
                nzchar(result$reason))
    expect_identical(result$package_version,
                     as.character(utils::packageVersion("drmTMB")))
    expect_match(result$queried_at, "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$")
  }
  expect_identical(wave9b_provenance(c(file = existing))$source, "baked")
})

test_that("provenance lookup errors and unreadable metadata remain unavailable", {
  fun <- wave9b_local_function(
    drmTMB::drm_provenance,
    list(system.file = function(...) stop("lookup failed"))
  )
  expect_identical(fun()$source, "unavailable")
  expect_identical(wave9b_baked(character())$source, "unavailable")
  expect_identical(wave9b_baked("not a DCF field")$source, "unavailable")
})

test_that("baked records without git always explain the missing revision", {
  cases <- list(
    c("BuildTimeUTC: 2025-04-03T12:00:00Z"),
    c("GitSHA: NA", "GitReason: NA"),
    c("GitSHA: ", "GitReason: "),
    c("GitSHA: NA", "GitDirty: NA")
  )
  for (lines in cases) {
    result <- wave9b_baked(lines)
    expect_identical(result$source, "baked-without-git")
    expect_identical(result$git_sha, NA_character_)
    expect_identical(result$git_dirty, NA)
    expect_false(is.na(result$reason))
    expect_true(nzchar(result$reason))
    expect_match(result$reason, "no reason was recorded", fixed = TRUE)
  }
  result <- wave9b_baked(c(
    "GitSHA: NA", "GitReason: not a git checkout",
    "BuildTimeUTC: 2025-04-03T12:00:00Z"
  ))
  expect_identical(result$reason, "not a git checkout")
  expect_identical(result$build_time, "2025-04-03T12:00:00Z")
})

test_that("provenance normalization handles whitespace and padded sentinels", {
  path <- tempfile()
  on.exit(unlink(path), add = TRUE)
  file.create(path)
  fields <- matrix(
    c("  \t ", "  NA  ", "  TRUE  ", "  NA  "), nrow = 1L,
    dimnames = list(NULL, c("GitSHA", "GitReason", "GitDirty", "BuildTimeUTC"))
  )
  fun <- wave9b_local_function(
    drmTMB::drm_provenance,
    list(system.file = function(...) path, read.dcf = function(...) fields)
  )
  result <- fun()
  expect_identical(result$source, "baked-without-git")
  expect_identical(result$git_sha, NA_character_)
  expect_identical(result$git_dirty, TRUE)
  expect_identical(result$build_time, NA_character_)
  expect_match(result$reason, "no reason was recorded", fixed = TRUE)
  fields[1L, "GitReason"] <- "  git executable missing  "
  expect_identical(fun()$reason, "git executable missing")
  fields[1L, "GitReason"] <- "  r\u00e9vision absente  "
  expect_identical(fun()$reason, "r\u00e9vision absente")
})

test_that("ordinary baked provenance preserves revision and dirty-state types", {
  sha <- strrep("a", 40L)
  for (dirty in c("TRUE", "FALSE", "unknown")) {
    result <- wave9b_baked(c(
      paste0("GitSHA: ", sha), paste0("GitDirty: ", dirty),
      "GitReason: ignored for a known revision",
      "BuildTimeUTC: 2025-04-03T12:00:00Z"
    ))
    expected <- if (dirty == "TRUE") TRUE else if (dirty == "FALSE") FALSE else NA
    expect_identical(result$source, "baked")
    expect_identical(result$git_sha, sha)
    expect_identical(result$git_dirty, expected)
    expect_identical(result$reason, NA_character_)
    expect_identical(result$build_time, "2025-04-03T12:00:00Z")
  }
})

test_that("portable SHA-256 rejects ambiguous or invalid paths before dispatch", {
  hash <- drmTMB:::sha256_file_portable
  path <- wave9b_abc_file()
  on.exit(unlink(path), add = TRUE)
  for (bad in list(NULL, character(), NA_character_, "", 1L, TRUE,
                   factor(path), matrix(path), data.frame(path = path),
                   c(path, path), c(path, NA_character_))) {
    expect_error(hash(bad), "one non-empty, non-missing file path", fixed = TRUE)
  }
  expect_error(hash(tempdir()), "not a directory", fixed = TRUE)
  expect_error(hash(tempfile()))
  expect_error(hash(path, backend = "not-a-backend"))
})

test_that("backend digest validation rejects malformed results and strips names", {
  validate <- drmTMB:::drm_sha256_validate_digest
  hex <- wave9b_abc_hash
  expect_identical(validate(hex, "test"), hex)
  expect_identical(validate(toupper(hex), "test"), hex)
  expect_identical(validate(c(filename = hex), "test"), hex)
  expect_identical(validate(strrep("0", 64L), "test"), strrep("0", 64L))
  invalid <- list(
    NULL, character(), NA_character_, NA, 123L, raw(32L), matrix(hex),
    factor(hex), data.frame(value = hex), c(hex, hex), "",
    substr(hex, 1L, 63L), paste0(hex, "a"), paste0(hex, "\n"),
    paste0(" ", hex), strrep("z", 64L), paste0(strrep("a", 63L), "!")
  )
  for (value in invalid) {
    expect_error(validate(value, "test"), "test returned an invalid SHA-256 digest",
                 fixed = TRUE)
  }
})

test_that("checksum parsing requires successful status and a complete hex token", {
  parse <- drmTMB:::drm_sha256_command_digest
  hex <- wave9b_abc_hash
  for (backend in c("sha256sum", "shasum")) {
    for (line in c(hex, paste0(hex, "  filename"), paste0(hex, " *file"),
                   paste0(toupper(hex), "\tfile with spaces"),
                   paste0("\\", hex, "  escaped\\nname"))) {
      expect_identical(parse(line, backend, "file"), hex)
      expect_identical(parse(structure(line, status = 0L), backend, "file"), hex)
      expect_identical(parse(structure(line, status = 0), backend, "file"), hex)
    }
    expect_identical(parse(c(paste0(hex, "  file"), "extra output"), backend, "file"), hex)
    invalid <- list(
      NULL, character(), NA_character_, "", "command failed", matrix(hex),
      strrep("a", 63L), strrep("b", 65L), paste0(hex, "garbage"),
      paste0(hex, "! file"), paste0("\\", hex, "x"),
      structure(paste0(hex, "  file"), status = 1L),
      structure(hex, status = 127L), structure(hex, status = NA_integer_),
      structure(hex, status = FALSE), structure(hex, status = "0"),
      structure(hex, status = integer()), structure(hex, status = c(0L, 0L)),
      structure(hex, status = matrix(0L)), structure(hex, status = NaN),
      structure(hex, status = Inf)
    )
    for (out in invalid) {
      expect_error(parse(out, backend, "file"), paste0(backend, " failed for file"),
                   fixed = TRUE)
    }
  }
})

test_that("checksum parsing does not decode arbitrary filename bytes", {
  parse <- drmTMB:::drm_sha256_command_digest
  hex <- wave9b_abc_hash
  for (prefix in c("", "\\")) {
    line <- rawToChar(c(charToRaw(paste0(prefix, toupper(hex), "  ")),
                        as.raw(c(0xff, 0xfe, 0x80))))
    Encoding(line) <- "bytes"
    expect_identical(parse(line, "sha256sum", "file"), hex)
    expect_identical(parse(line, "shasum", "file"), hex)
  }
  bad <- rawToChar(c(charToRaw(hex), as.raw(0xff)))
  Encoding(bad) <- "bytes"
  expect_error(parse(bad, "sha256sum", "file"), "failed for file", fixed = TRUE)
})

test_that("forced command backends propagate nonzero statuses without utilities", {
  path <- wave9b_abc_file()
  on.exit(unlink(path), add = TRUE)
  output <- structure(paste0(wave9b_abc_hash, "  file"), status = 2L)
  hash <- wave9b_local_function(
    drmTMB:::sha256_file_portable,
    list(Sys.which = function(x) x, system2 = function(...) output)
  )
  for (backend in c("sha256sum", "shasum")) {
    expect_error(hash(path, backend), paste0(backend, " failed for"), fixed = TRUE)
  }
  output <- paste0(toupper(wave9b_abc_hash), "  file")
  expect_identical(hash(c(filename = path), "sha256sum"), wave9b_abc_hash)
  expect_identical(hash(path, "shasum"), wave9b_abc_hash)
})

test_that("automatic hashing falls back after invalid backend results", {
  path <- wave9b_abc_file()
  on.exit(unlink(path), add = TRUE)
  seen <- character()
  validate <- drmTMB:::drm_sha256_validate_digest
  hash <- wave9b_local_function(
    drmTMB:::sha256_file_portable,
    list(
      exists = function(...) FALSE,
      requireNamespace = function(...) FALSE,
      Sys.which = function(x) x,
      system2 = function(...) paste0(wave9b_abc_hash, "  file"),
      drm_sha256_validate_digest = function(value, backend) {
        force(value)
        seen <<- c(seen, backend)
        if (backend == "sha256sum") value <- NA_character_
        validate(value, backend)
      }
    )
  )
  expect_identical(hash(path), wave9b_abc_hash)
  expect_identical(seen, c("sha256sum", "shasum"))
  expect_error(hash(path, "sha256sum"), "invalid SHA-256 digest", fixed = TRUE)
})

test_that("automatic hashing reports all failed command backends", {
  path <- wave9b_abc_file()
  on.exit(unlink(path), add = TRUE)
  hash <- wave9b_local_function(
    drmTMB:::sha256_file_portable,
    list(
      exists = function(...) FALSE,
      requireNamespace = function(...) FALSE,
      Sys.which = function(x) x,
      system2 = function(...) structure(wave9b_abc_hash, status = 1L)
    )
  )
  error <- tryCatch(hash(path), error = identity)
  expect_s3_class(error, "error")
  expect_match(conditionMessage(error), "Cannot compute SHA-256", fixed = TRUE)
  expect_match(conditionMessage(error), "sha256sum: sha256sum failed", fixed = TRUE)
  expect_match(conditionMessage(error), "shasum: shasum failed", fixed = TRUE)
})

test_that("openssl hashing closes its connection and returns known digests", {
  skip_if_not_installed("openssl")
  path <- wave9b_abc_file()
  on.exit(unlink(path), add = TRUE)
  hash <- drmTMB:::sha256_file_portable
  open_for_path <- function() {
    connections <- showConnections(all = TRUE)
    sum(connections[, "description"] == normalizePath(path), na.rm = TRUE)
  }
  before <- open_for_path()
  for (i in seq_len(3L)) {
    expect_identical(hash(path, "openssl"), wave9b_abc_hash)
    expect_identical(open_for_path(), before)
  }
  writeBin(raw(), path)
  expect_identical(hash(path, "openssl"), paste0(
    "e3b0c44298fc1c149afbf4c8996fb924",
    "27ae41e4649b934ca495991b7852b855"
  ))
  expect_identical(open_for_path(), before)
})

test_that("openssl hashes stored compressed bytes rather than decoded content", {
  skip_if_not_installed("openssl")
  path <- tempfile(fileext = ".gz")
  on.exit(unlink(path), add = TRUE)
  con <- gzfile(path, "wb")
  tryCatch(writeBin(charToRaw("abc"), con), finally = close(con))
  con <- file(path, "rb", raw = TRUE)
  bytes <- tryCatch(readBin(con, "raw", n = file.size(path)), finally = close(con))
  expected <- paste0(sprintf("%02x", as.integer(openssl::sha256(bytes))), collapse = "")
  expect_false(identical(expected, wave9b_abc_hash))
  expect_identical(drmTMB:::sha256_file_portable(path, "openssl"), expected)
})

test_that("suggestions ignore missing and empty choices without reordering prefixes", {
  suggest <- drmTMB:::drm_suggest_closest_name
  choices <- c(NA_character_, "", "iter.max", "iterations", "iter.max")
  expect_identical(suggest("iter", choices), c("iter.max", "iterations", "iter.max"))
  expect_identical(suggest("iter.ma", choices), c("iter.max", "iter.max"))
  expect_identical(suggest("iter.mx", c(NA_character_, "", "iter.max")), "iter.max")
  expect_null(suggest("iter", c(NA_character_, "")))
  expect_null(suggest("iter", character()))
  expect_null(suggest("iter", NULL))
  expect_identical(suggest("\u00e9", c("\u00e9chelle", "scale")), "\u00e9chelle")
})

test_that("suggestions reject malformed input shapes and invalid distance cutoffs", {
  suggest <- drmTMB:::drm_suggest_closest_name
  choices <- c("iter.max", "eval.max")
  for (bad in list(NULL, character(), NA_character_, "", c("a", "b"),
                   matrix("iter"), data.frame(x = "iter"))) {
    expect_null(suggest(bad, choices))
  }
  expect_null(suggest("iter", matrix("iter.max")))
  expect_null(suggest("iter", data.frame(x = "iter.max")))
  for (bad in list(NULL, numeric(), NA_real_, NaN, -Inf, -1, c(1, 2),
                   "2", TRUE, factor("2"), matrix(2))) {
    expect_null(suggest("iter.mx", choices, cutoff = bad))
  }
  expect_null(suggest("iter.mx", choices, cutoff = 0L))
  expect_identical(suggest("iter.mx", choices, cutoff = 1L), "iter.max")
  expect_identical(suggest("iter.mx", choices, cutoff = Inf), "iter.max")
  expect_identical(suggest("iter", choices, cutoff = 0L), "iter.max")
  expect_identical(suggest("iter", choices, cutoff = stop("unused cutoff")), "iter.max")
})
