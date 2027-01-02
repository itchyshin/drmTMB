# One top-up for undecided models: Rscript topup.R <main.rds> <new name> <cores> <fam> [<fam> ...]
# Adds replicates 1001-3000 (same offset, new seeds), pools them with the main run, and saves <new name>_pooled.rds.
source("simlib.R"); a <- commandArgs(TRUE); fams <- a[-(1:3)]; stopifnot(length(fams) > 0, fams %in% names(FAM), !file.exists(a[2]))
m <- readRDS(a[1]); new <- run(fams, 1001:3000, 6e8, as.integer(a[3]), a[2]); r <- rbind(m[m$fam %in% fams, ], new)
stopifnot(setequal(new$fam, fams), !anyDuplicated(r[c("fam", "cell", "rep", "method")]), nrow(r) == 2 * 3000 * nrow(CELLS) * length(fams)); saveRDS(r, paste0(a[2], "_pooled.rds"))
