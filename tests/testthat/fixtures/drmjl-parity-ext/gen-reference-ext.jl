# Writes reference-ext.csv: DRModels.jl values for the drmTMB extension parity
# test (test-drmjl-parity-ext.R). NOT run by the test suite; provenance only.
# Run from the package root with a DRModels.jl checkout at the pinned commit:
#   julia --project=/path/to/DRModels.jl tests/testthat/fixtures/drmjl-parity-ext/gen-reference-ext.jl /path/to/DRModels.jl
#
# Cases:
#   dof_*             `dof(fit)` (number of estimated parameters) for three fits
#                     on the fixtures/drmjl-parity tables, fitted with `drm()`.
#   locscale_phylo    `drm(bf(y ~ x + phylo(1|species), sigma ~ phylo(1|species)),
#                     Gaussian(); tree, phylo_coupled = true)` on
#                     data-locscale-phylo.csv: logLik, coefficients, sd(mu-phylo),
#                     sd(sigma-phylo), correlation, dof.
#   phylo_interaction `fit_phylo_interaction(y, X, C_A, C_B)` on
#                     data-phylo-interaction.csv, with C_A, C_B from
#                     `phylo_correlation(<newick>)` with the matrix axes in sorted tip-label order
#                     (observations: plant-major, pollinator fastest). Records logLik, mean
#                     coefficients, residual SD, interaction SD, dof, and the two
#                     correlation matrices (checked against ape::vcv(corr = TRUE)).
using DRModels
using LinearAlgebra: diag

const DRMJL_COMMIT = "ffe6b6f33d7076e07797a1c5d5d850d9572fd11d"
src = ARGS[1]
head = strip(read(`git -C $src rev-parse HEAD`, String))
head == DRMJL_COMMIT || error("DRModels.jl checkout is at $head, not $DRMJL_COMMIT")
isempty(strip(read(`git -C $src status --porcelain --untracked-files=no`, String))) ||
    error("DRModels.jl checkout has local edits")

startswith(abspath(pathof(DRModels)), abspath(src)) ||
    error("DRModels is loaded from $(pathof(DRModels)), not from the checkout $src")

ext_dir = joinpath("tests", "testthat", "fixtures", "drmjl-parity-ext")
par_dir = joinpath("tests", "testthat", "fixtures", "drmjl-parity")

function read_csv(path)
    lines = filter(!isempty, readlines(path))
    header = [strip(h, '"') for h in split(lines[1], ',')]
    cols = [String[] for _ in header]
    for line in lines[2:end], (j, v) in enumerate(split(line, ','))
        push!(cols[j], strip(v, '"'))
    end
    return Dict(h => cols[j] for (j, h) in enumerate(header))
end
numcol(d, k) = parse.(Float64, d[k])

rows = String[]; push!(rows, "case,quantity,i,j,value")
add(case, q, i, j, v) = push!(rows, join([case, q, i, j, repr(Float64(v))], ","))

# --- dof ---------------------------------------------------------------------
g = read_csv(joinpath(par_dir, "data-gaussian.csv"))
dg = (y = numcol(g, "y"), x = numcol(g, "x"), g = Int.(numcol(g, "g")))
f = drm(bf(@formula(y ~ x), @formula(sigma ~ x)), Gaussian(); data = dg)
add("dof_gaussian_fe", "dof", 0, 0, dof(f)); add("dof_gaussian_fe", "loglik", 0, 0, loglik(f))
f = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ 1)), Gaussian(); data = dg)
add("dof_gaussian_re", "dof", 0, 0, dof(f)); add("dof_gaussian_re", "loglik", 0, 0, loglik(f))
p = read_csv(joinpath(par_dir, "data-poisson.csv"))
dp = (y = numcol(p, "y"), x = numcol(p, "x"), g = Int.(numcol(p, "g")))
f = drm(bf(@formula(y ~ x)), Poisson(); data = dp)
add("dof_poisson_fe", "dof", 0, 0, dof(f)); add("dof_poisson_fe", "loglik", 0, 0, loglik(f))

# --- phylo_interaction ---------------------------------------------------------
d = read_csv(joinpath(ext_dir, "data-phylo-interaction.csv"))
y = numcol(d, "y"); x = numcol(d, "x")
nwkA = strip(read(joinpath(ext_dir, "plant.nwk"), String))
nwkB = strip(read(joinpath(ext_dir, "pollinator.nwk"), String))
function sorted_corr(nwk)
    phy = augmented_phy(nwk)
    C = phylo_correlation(phy)
    o = sortperm(phy.leaf_names)
    return C[o, o], phy.leaf_names[o]
end
C_A, namesA = sorted_corr(nwkA); C_B, namesB = sorted_corr(nwkB)
namesA == sort(unique(d["plant"])) || error("plant labels do not match tree tips")
namesB == sort(unique(d["pollinator"])) || error("pollinator labels do not match tree tips")
X = hcat(ones(length(y)), x)
fit = fit_phylo_interaction(y, X, C_A, C_B; munames = ["(Intercept)", "x"], group = :interaction)
c = "phylo_interaction"
add(c, "converged", 0, 0, is_converged(fit) ? 1 : 0)
add(c, "loglik", 0, 0, loglik(fit))
for (k, b) in enumerate(coef(fit, :mu)); add(c, "beta", k, 0, b); end
add(c, "sigma_e", 0, 0, exp(coef(fit, :sigma)[1]))
add(c, "sigma_int", 0, 0, re_sd(fit)[:interaction])
add(c, "dof", 0, 0, dof(fit))
for i in axes(C_A, 1), j in axes(C_A, 2); add(c, "corr_plant", i, j, C_A[i, j]); end
for i in axes(C_B, 1), j in axes(C_B, 2); add(c, "corr_pollinator", i, j, C_B[i, j]); end

# --- Gaussian location-scale phylo (coupled block) ------------------------------
dl = read_csv(joinpath(ext_dir, "data-locscale-phylo.csv"))
treeL = augmented_phy(strip(read(joinpath(ext_dir, "locscale.nwk"), String)))
dloc = (y = numcol(dl, "y"), x = numcol(dl, "x"), species = dl["species"])
fl = drm(bf(@formula(y ~ x + phylo(1 | species)), @formula(sigma ~ phylo(1 | species))),
         Gaussian(); data = dloc, tree = treeL, phylo_coupled = true)
cl = "locscale_phylo"
println("locscale scales keys: ", collect(keys(fl.scales)))
add(cl, "converged", 0, 0, is_converged(fl) ? 1 : 0)
add(cl, "loglik", 0, 0, loglik(fl))
for (k, b) in enumerate(coef(fl, :mu)); add(cl, "beta_mu", k, 0, b); end
for (k, b) in enumerate(coef(fl, :sigma)); add(cl, "beta_sigma", k, 0, b); end
sdsl = gaussian_locscale_phylo_sds(fl)
add(cl, "sd_mu", 0, 0, sdsl.sd_mu); add(cl, "sd_sigma", 0, 0, sdsl.sd_sigma)
haskey(fl.scales, :lambda_cor) && add(cl, "cor", 0, 0, fl.scales[:lambda_cor][1])
add(cl, "dof", 0, 0, dof(fl))

open(joinpath(ext_dir, "reference-ext.csv"), "w") do io
    foreach(r -> println(io, r), rows)
end
open(joinpath(ext_dir, "PROVENANCE"), "w") do io
    println(io, "drmjl_commit: ", head)
    println(io, "julia_version: ", VERSION)
    println(io, "generator: gen-reference-ext.jl")
    println(io, "data: gen-data-ext.R")
end
println("ok ", length(rows) - 1, " rows; phylo_interaction loglik = ", loglik(fit))
