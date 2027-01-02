test_that("SHA-256 requires one non-empty path to an existing file", {
  files <- withr::local_tempfile(pattern = c("first", "second"))
  file.create(files)
  for (path in list(NULL, NA_character_, "", character(), files, 123)) {
    expect_error(drmTMB:::sha256_file_portable(path), "path.*non-empty character")
  }
  expect_error(drmTMB:::sha256_file_portable(tempfile()), "does not exist")
  expect_error(drmTMB:::sha256_file_portable(tempdir()), "directory")
})

test_that("SHA-256 rejects invalid backend selections", {
  path <- withr::local_tempfile()
  file.create(path)
  expect_error(drmTMB:::sha256_file_portable(path, "unknown"))
  for (backend in list(NA_character_, NULL, 1, character(), "", c("auto", "tools"))) {
    expect_error(drmTMB:::sha256_file_portable(path, backend), "backend")
  }
})

test_that("available SHA-256 backends hash exact bytes in files with spaces", {
  available <- c(
    auto = TRUE,
    tools = exists("sha256sum", asNamespace("tools"), inherits = FALSE),
    openssl = requireNamespace("openssl", quietly = TRUE),
    digest = requireNamespace("digest", quietly = TRUE),
    sha256sum = nzchar(Sys.which("sha256sum")),
    shasum = nzchar(Sys.which("shasum"))
  )
  bytes <- list(empty = raw(), ascii = charToRaw("abc"), binary = as.raw(0:255))
  # Independent reference values from Python hashlib.sha256.
  expected <- c(
    empty = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
    ascii = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    binary = "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880"
  )
  for (case in names(bytes)) {
    path <- withr::local_tempfile(pattern = paste("hash file", case))
    writeBin(bytes[[case]], path)
    for (backend in names(available)[available]) {
      expect_identical(drmTMB:::sha256_file_portable(path, backend), expected[[case]],
                       info = paste(backend, case))
    }
  }
})

test_that("SHA-256 closes file connections after each call", {
  path <- withr::local_tempfile()
  writeBin(charToRaw("abc"), path)
  backends <- "auto"
  if (requireNamespace("openssl", quietly = TRUE)) {
    backends <- c(backends, "openssl")
  }
  for (backend in backends) {
    before <- nrow(showConnections(all = TRUE))
    for (i in seq_len(3L)) {
      drmTMB:::sha256_file_portable(path, backend)
    }
    expect_lte(nrow(showConnections(all = TRUE)), before)
  }
})

test_that("checksum commands reject failed exits and malformed digests", {
  # Keep the fake executables and output local to this copy of the helper.
  hash <- drmTMB:::sha256_file_portable
  environment(hash) <- list2env(list(
    Sys.which = function(x) x,
    system2 = function(...) output
  ), parent = environment(hash))
  path <- withr::local_tempfile()
  file.create(path)
  hex <- strrep("a", 64L)
  for (backend in c("sha256sum", "shasum")) {
    output <- structure(paste(hex, path), status = 1L)
    expect_error(hash(path, backend), paste(backend, "failed"))
    for (output in list(character(), "bad", paste0(hex, "0"), paste0(hex, "x"))) {
      expect_error(hash(path, backend), backend)
    }
    output <- paste(toupper(hex), path)
    expect_identical(hash(path, backend), hex)
  }
})

test_that("OpenSSL closes its connection even when hashing fails", {
  skip_if_not_installed("openssl")
  path <- withr::local_tempfile()
  file.create(path)
  held <- NULL
  testthat::local_mocked_bindings(
    sha256 = function(con) {
      held <<- con  # Keep the connection reachable so GC cannot close it.
      stop("hash failed")
    },
    .package = "openssl"
  )
  before <- nrow(showConnections(all = TRUE))
  expect_error(drmTMB:::sha256_file_portable(path, "openssl"), "hash failed")
  expect_identical(nrow(showConnections(all = TRUE)), before)
})

test_that("auto falls back when tools returns a malformed digest", {
  skip_if_not(exists("sha256sum", asNamespace("tools"), inherits = FALSE))
  skip_if_not_installed("digest")
  path <- withr::local_tempfile()
  writeBin(charToRaw("abc"), path)
  testthat::local_mocked_bindings(
    sha256sum = function(...) NA_character_,
    .package = "tools"
  )
  expect_error(drmTMB:::sha256_file_portable(path, "tools"), "invalid SHA-256 digest")
  expect_identical(
    drmTMB:::sha256_file_portable(path),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
  )
})
