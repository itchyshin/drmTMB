# Rscript pilot.R <first rep> <last rep> <seed offset> <cores> <dir> : pilot offset 5e8, main run offset 6e8
source("simlib.R"); t0 <- Sys.time(); a <- commandArgs(TRUE); r <- run(names(FAM), a[1]:a[2], as.numeric(a[3]), as.integer(a[4]), a[5]); saveRDS(r, paste0(a[5], ".rds")); cat("minutes", as.numeric(difftime(Sys.time(), t0, units = "mins")), "rows", nrow(r), "\n")
