## Writes the inputs of the bipartite phylo_interaction parity case
## (test-drmjl-parity-ext.R): two ultrametric trees and a complete
## plant x pollinator grid with a Gaussian response. NOT run by the test suite;
## provenance only. Run from this directory: Rscript gen-data-ext.R  (needs ape)
##
## 8 plants x 6 pollinators = 48 cells, one observation per cell.
##   y = 0.5 + 0.4 x + u + e,  u ~ N(0, 0.9^2 kron(C_plant, C_poll)),  e ~ N(0, 0.4^2)
## C_* are the trees' correlation matrices (ape::vcv(corr = TRUE)). Rows are in
## Kronecker order over alphabetically sorted labels (pl1..pl8, then po1..po6
## within each plant), the order DRModels.jl `fit_phylo_interaction` expects.
set.seed(20261206)
suppressMessages(library(ape))
tp <- rcoal(8, tip.label = paste0("pl", 1:8))
tq <- rcoal(6, tip.label = paste0("po", 1:6))
write.tree(tp, "plant.nwk", digits = 12)
write.tree(tq, "pollinator.nwk", digits = 12)
Cp <- vcv(tp, corr = TRUE); Cp <- Cp[sort(rownames(Cp)), sort(rownames(Cp))]
Cq <- vcv(tq, corr = TRUE); Cq <- Cq[sort(rownames(Cq)), sort(rownames(Cq))]
d <- expand.grid(pollinator = rownames(Cq), plant = rownames(Cp), stringsAsFactors = FALSE)
d <- d[, c("plant", "pollinator")]
d$x <- rnorm(nrow(d))
V <- 0.9^2 * kronecker(Cp, Cq)
u <- as.vector(t(chol(V)) %*% rnorm(nrow(d)))
d$y <- 0.5 + 0.4 * d$x + u + 0.4 * rnorm(nrow(d))
d$x <- signif(d$x, 10); d$y <- signif(d$y, 10)
write.csv(d, "data-phylo-interaction.csv", row.names = FALSE)
