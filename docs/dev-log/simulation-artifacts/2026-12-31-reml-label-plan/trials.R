# Extra run after the main one: does the pass at 8 trials hold for more, unequal, or rarer successes? Same settings, rule and offset; new seeds.
# Rscript trials.R <last rep> <cores> <dir>
source("simlib.R"); a <- commandArgs(TRUE); gen0 <- gen; plogis <- stats::plogis
new <- list(binomial20 = c("binomial8", 20), binomial_8to30 = c("binomial8", NA), binomial8_rare = c("binomial8", 8), beta_binomial20 = c("beta_binomial", 20), beta_binomial_8to30 = c("beta_binomial", NA))
for (n in names(new)) FAM[[n]] <- FAM[[new[[n]][1]]]
gen <- function(fam, M, m, S, p) { k <- as.numeric(new[[fam]][2]); TR <<- if (is.na(k)) sample(8:30, M * m, TRUE) else k
  plogis <<- if (fam == "binomial8_rare") function(x) stats::plogis(x - 1.5) else stats::plogis; gen0(new[[fam]][1], M, m, S, p) }
r <- run(names(new), seq_len(as.integer(a[1])), 6e8, as.integer(a[2]), a[3]); saveRDS(r, paste0(a[3], ".rds")); cat("rows", nrow(r), "\n")
