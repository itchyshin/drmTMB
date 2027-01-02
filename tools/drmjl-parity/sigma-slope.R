# From the drmTMB root, with the candidate package installed:
#   Rscript tools/drmjl-parity/sigma-slope.R /path/to/DRModels.jl /path/to/output
# Reference pin 05c6645776d318d7c86ab35b9517b23bce32d121, Julia 1.13.5.
# These two fixed examples check the computation. Neither measures coverage.
sigma_slope_inputs <- function(case) {
  g <- rep(seq_len(30L), each = 10L)
  x <- rep(seq(-1, 1, length.out = 10L), 30L)
  if (case == "boundary") {
    set.seed(20261228)
    y <- 0.4 + x + exp(-0.4 * x) * rnorm(length(x))
    d <- data.frame(y, x, g)[-c(12:15, 17, 48, 72), ]
    return(list(data = d, slopes = c(0, -0.4), B = 2L))
  }
  set.seed(as.integer(20261017814 %% 2147483647L))
  y <- 0.5 * x + rnorm(30L, sd = 0.5)[g] + rnorm(length(x), sd = exp(0.3 * x))
  set.seed(1562)
  list(data = data.frame(y, x, g), slopes = c(0.3, 0.38, 0.52, 0.67), B = 199L)
}

sigma_slope_parity <- function(project, output) {
  if (!dir.exists(output)) dir.create(output, recursive = TRUE)
  project <- normalizePath(project, mustWork = TRUE)
  output <- normalizePath(output, mustWork = TRUE)
  cases <- c("balanced", "boundary")
  path <- function(case, name) file.path(output, paste0(case, "-", name, ".csv"))
  args <- lapply(cases, function(case) {
    spec <- sigma_slope_inputs(case)
    n <- nrow(spec$data)
    z <- matrix(rnorm(n * spec$B), n)
    input <- path(case, "normals")
    write.csv(cbind(spec$data, z), input, quote = FALSE, row.names = FALSE)
    c(shQuote(input), shQuote(path(case, "julia")), paste(spec$slopes, collapse = ","))
  })
  code <- system2("julia", c("--startup-file=no", shQuote(paste0("--project=", project)),
                             "tools/drmjl-parity/sigma-slope.jl", unlist(args)))
  if (code != 0L) stop("Direct Julia comparison failed. Inspect the Julia error.")

  reference <- lapply(cases, function(case) {
    j <- read.csv(path(case, "julia"), stringsAsFactors = FALSE)
    spec <- sigma_slope_inputs(case)
    run <- drmTMB:::drm_sigma_slope_calibration(spec$data, spec$slopes, spec$B)
    r <- run$refits
    write.csv(r, path(case, "tmb"), row.names = FALSE)
    print(run$grid)
    stopifnot(identical(r[c("slope", "draw")], j[c("slope", "draw")]),
              identical(r$status, j$status),
              identical(run$grid$hits, j$hits[j$draw == 0L]),
              identical(run$grid$p, j$p[j$draw == 0L]))
    delta <- vapply(c("estimate", "nll", "null_nll", "lr"),
                    function(key) max(abs(r[[key]] - j[[key]])), numeric(1))
    print(delta)
    stopifnot(all(delta < 1e-6))
    # Only the first few draws go into routine package tests.
    keys <- c("slope", "draw", "status", "estimate", "nll", "null_nll", "lr")
    data.frame(case, j[j$draw <= 2L, keys])
  })
  write.csv(do.call(rbind, reference), file.path(output, "sigma-slope.csv"),
            row.names = FALSE, quote = FALSE)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 2L) stop("Supply the Julia project and output directory.")
  sigma_slope_parity(args[1L], args[2L])
}
