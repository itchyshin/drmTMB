## Writes the inputs of the Gaussian location-scale phylo parity case
## (test-drmjl-parity-ext.R): one ultrametric tree and 64 species x 4
## observations. NOT run by the test suite; provenance only. Run from this
## directory: Rscript gen-data-locscale.R  (needs ape)
##   y = 0.5 + 0.3 x + u_mu[species] + exp(0.2 + u_sigma[species]) * e
##   u_mu ~ N(0, 0.7^2 C), u_sigma ~ N(0, 0.6^2 C), corr(u_mu, u_sigma) = 0.5,
##   C = ape::vcv(tree). This is the COUPLED model (a correlation between the
## phylogenetic effects on the mean and on log sigma), the one drmTMB fits for
## `y ~ phylo(1 | sp), sigma ~ phylo(1 | sp)`; DRModels.jl `phylo_coupled = true`.
set.seed(20261207)
suppressMessages(library(ape))
sp <- paste0("sp", 1:64)
tr <- rcoal(64, tip.label = sp)
tr$edge.length <- tr$edge.length / max(node.depth.edgelength(tr))  # height 1
write.tree(tr, "locscale.nwk", digits = 12)
C <- vcv(tr); C <- C[sp, sp]
L <- t(chol(C))
z_mu <- as.vector(L %*% rnorm(64)); z_sg <- as.vector(L %*% rnorm(64))
u_mu <- 0.7 * z_mu
u_sg <- 0.6 * (0.5 * z_mu + sqrt(0.75) * z_sg)
d <- data.frame(species = rep(sp, each = 4), x = rnorm(64 * 4))
i <- match(d$species, sp)
d$y <- 0.5 + 0.3 * d$x + u_mu[i] + exp(0.2 + u_sg[i]) * rnorm(nrow(d))
d$x <- signif(d$x, 10); d$y <- signif(d$y, 10)
write.csv(d, "data-locscale-phylo.csv", row.names = FALSE)
