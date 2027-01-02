# Run from the repository root. See README.md for the direct Julia step.
suppressPackageStartupMessages(library(drmTMB))
source("tools/drmjl-parity/sd-intervals/refit.R")
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L)
step <- match.arg(args[1], c("prepare", "tmb", "julia", "compare"))
path <- function(name) file.path(args[2], paste0(name, ".csv"))
if (step == "prepare") {
  dir.create(args[2], recursive = TRUE, showWarnings = FALSE)
  design <- expand.grid(groups = c(10L, 30L), truth = c(0, .1, .5))
  all <- do.call(rbind, lapply(seq_len(nrow(design)), function(i) {
    sd_cases(design$groups[i], design$truth[i], 202612290L + i, B = 39L)
  }))
  all$id <- seq_len(nrow(all))
  write.csv(all[c("id", "groups", "sd", paste0("y", 1:300))], path("input"), row.names = FALSE)
  write.csv(all[c("id", "groups", "truth", "seed", "sd", "draw")], path("index"), row.names = FALSE)
} else if (step == "compare") {
  source("tools/drmjl-parity/sd-intervals/compare.R")
  sd_compare(path)
} else {
  draws <- read.csv(path("input"))
  refit <- function(i) sd_refit(draws[i, ], step)
  print(system.time(first <- refit(1L)))
  print(system.time(rest <- lapply(2:nrow(draws), refit)))
  write.csv(do.call(rbind, c(list(first), rest)), path(step), row.names = FALSE)
}
