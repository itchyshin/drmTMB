# The plan's one top-up for undecided models, for unequal.R: replicates 1001-3000, pooled with that run.
# Rscript unequal-topup.R <main.rds> <cores> <dir> <fam> [<fam> ...]
b <- commandArgs(TRUE); s0 <- parse("unequal.R"); n <- length(s0) - 4L # all but its last lines: arguments, run, save, report
stopifnot(grepl("commandArgs", deparse(s0[[n + 1L]])[1])); for (i in seq_len(n)) eval(s0[[i]], globalenv())
fams <- b[-(1:3)]; m <- readRDS(b[1]); new <- run(fams, 1001:3000, 6e8, as.integer(b[2]), b[3]); r <- rbind(m[m$fam %in% fams, ], new)
stopifnot(setequal(new$fam, fams), !anyDuplicated(r[c("fam", "cell", "rep", "method")]), nrow(r) == 2 * 3000 * nrow(CELLS) * length(fams)); saveRDS(r, paste0(b[3], "_pooled.rds")); cat("pooled", nrow(r), "\n")
