# Redirect only this copy's lookup, leaving the installed record untouched.
w22b_provenance <- function(lines) {
  path <- tempfile(fileext = ".dcf")
  on.exit(unlink(path), add = TRUE)
  if (!is.null(lines)) writeLines(lines, path)

  query <- drm_provenance
  environment(query) <- list2env(
    list(system.file = function(...) path),
    parent = environment(query)
  )
  rec <- query()

  expect_named(rec, c(
    "package_version", "git_sha", "git_dirty", "build_time",
    "source", "reason", "queried_at"
  ))
  for (field in names(rec)) {
    expect_length(rec[[field]], 1L)
    expect_type(rec[[field]], if (field == "git_dirty") "logical" else "character")
  }
  expect_identical(rec$package_version, as.character(utils::packageVersion("drmTMB")))
  expect_match(rec$queried_at, "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
  if (rec$source == "baked") {
    expect_identical(rec$reason, NA_character_)
  } else {
    expect_false(is.na(rec$reason))
    expect_true(nzchar(trimws(rec$reason)))
  }
  rec
}

test_that("baked fields retain their values and ignore a stale reason", {
  sha <- strrep("ab", 20L)
  stamp <- "2026-12-26T12:34:56Z"
  for (flag in c("TRUE", "true", "TrUe", "FALSE", "false", "FaLsE")) {
    rec <- w22b_provenance(c(
      paste0("GitSHA: \t", sha, "  "),
      paste0("GitDirty:  ", flag, "\t"),
      paste0("BuildTimeUTC:  ", stamp, "  "),
      "GitReason: stale"
    ))
    expect_identical(rec$source, "baked")
    expect_identical(rec$git_sha, sha)
    expect_identical(rec$git_dirty, flag %in% c("TRUE", "true", "TrUe"))
    expect_identical(rec$build_time, stamp)
  }
})

test_that("missing, blank and NA fields yield a reason when git is absent", {
  for (value in list(NULL, "", "  \t", "NA", " na ", "Na", "nA")) {
    lines <- "Package: drmTMB"
    if (!is.null(value)) {
      keys <- c("GitSHA", "GitDirty", "GitReason", "BuildTimeUTC")
      lines <- c(lines, paste0(keys, ": ", value))
    }
    rec <- w22b_provenance(lines)
    expect_identical(rec$source, "baked-without-git")
    expect_identical(rec$git_sha, NA_character_)
    expect_identical(rec$git_dirty, NA)
    expect_identical(rec$build_time, NA_character_)
    expect_match(rec$reason, "GitSHA.*GitReason")
  }
})

test_that("a supplied explanation survives and unknown dirty flags stay unknown", {
  for (flag in c("1", "T", "no", "unknown")) {
    rec <- w22b_provenance(c(
      "GitSHA: na", paste("GitDirty:", flag), "GitReason:   No git checkout  "
    ))
    expect_identical(rec$source, "baked-without-git")
    expect_identical(rec$reason, "No git checkout")
    expect_identical(rec$git_dirty, NA)
  }
})

test_that("missing, empty, whitespace-only and malformed records are unavailable", {
  for (lines in list(NULL, character(), c("   ", "\t"), "missing colon")) {
    rec <- w22b_provenance(lines)
    expect_identical(rec$source, "unavailable")
    expect_identical(rec$git_sha, NA_character_)
    expect_identical(rec$git_dirty, NA)
    expect_identical(rec$build_time, NA_character_)
  }
})
