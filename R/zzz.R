# R/utils.R supplies the operator on R versions before 4.4 too. When
# sourcing this file alone, never inherit a caller's replacement operator.
if (!exists("%||%", mode = "function", inherits = FALSE)) {
  `%||%` <- function(x, y) {
    if (is.null(x)) y else x
  }
}

.onLoad <- function(libname, pkgname) {
  if (requireNamespace("emmeans", quietly = TRUE)) {
    emm_register <- get0(".emm_register", envir = asNamespace("emmeans"),
                         mode = "function", inherits = FALSE)
    if (!is.null(emm_register)) {
      emm_register("drmTMB", pkgname)
    }
  }
  register_foreign_s3_methods()
}

# Mirror both forms in NAMESPACE: nlme::fixef and the imported ranef.
# Register on nlme itself so explicit nlme calls work in any attach order.
.drmtmb_foreign_s3_methods <- list(
  fixef = c("drmTMB", "drmTMB_julia", "drmTMB_julia_xfam"),
  ranef = "drmTMB"
)

# A dry run checks the same bindings without writing to nlme's S3 table.
# Keep valid methods usable even if a partial build lacks another method.
register_foreign_s3_methods <- function(dry_run = FALSE) {
  if (!requireNamespace("nlme", quietly = TRUE)) {
    return(invisible(FALSE))
  }
  nlme_ns <- asNamespace("nlme")
  drmtmb_ns <- asNamespace("drmTMB")
  complete <- TRUE
  for (generic in names(.drmtmb_foreign_s3_methods)) {
    for (class in .drmtmb_foreign_s3_methods[[generic]]) {
      method <- get0(paste0(generic, ".", class), envir = drmtmb_ns,
                     mode = "function", inherits = FALSE)
      if (is.null(method)) {
        complete <- FALSE
        next
      }
      if (!dry_run) {
        registerS3method(generic, class, method, envir = nlme_ns)
      }
    }
  }
  invisible(complete)
}
