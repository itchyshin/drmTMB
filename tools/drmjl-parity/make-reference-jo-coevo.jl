# Regenerate the q = 2 fixtures with DRModels.jl at
# 45c69da2da2190913d841ac37da3d7a3a238399e, Julia 1.12.6 on Totoro:
# julia -t 2 --project=<DRModels.jl> tools/drmjl-parity/make-reference-jo-coevo.jl <output-dir>
using DRModels, LinearAlgebra, Random

function subtree(lo, hi)
    lo == hi && return "t$lo"
    middle = (lo + hi) ÷ 2
    return "($(subtree(lo, middle)):0.5,$(subtree(middle + 1, hi)):0.5)"
end

out = only(ARGS)
newick = subtree(1, 32) * ";"
phy = augmented_phy(newick)
height = phylo_tree_height(phy)
@assert height == 2.5

# The seed only fixes input data for both fits. No simulated value is a
# cross-language expectation.
beta = [0.6 -0.4; 0.5 0.3]
lambda = [0.45 0.13; 0.13 0.28]
sigma = [0.5, 0.65]
sim = simulate_coevolution(phy, beta, lambda, sigma;
                           nrep = 4, rng = MersenneTwister(20261203))
problem, Q = make_coevo_problem(phy, sim.Y, sim.X; species = sim.species)
fit = fit_coevolution(problem, Q)
@assert fit.converged
@assert isposdef(Symmetric(fit.Λ))

# Reconstruct the simulator's linear map from standard normals using the
# same permuted sparse Cholesky as simulate_coevolution. The covariance is
# the map times its transpose and is independent of the RNG.
Q_sim, leaf_pos, _ = augmented_tree_precision(phy)
P = prior_precision(Q_sim, inv(lambda))
F = DRModels._pd_chol_or_throw(P, "simulator precision")
basis = Matrix{Float64}(I, size(P)...)
draw_map = F.UP \ basis
latent_cov = draw_map * draw_map'
function response_cov(i, a, j, b)
    left = 2 * (leaf_pos[sim.species[i]] - 1) + a
    right = 2 * (leaf_pos[sim.species[j]] - 1) + b
    residual = i == j && a == b ? sigma[a]^2 : 0.0
    return latent_cov[left, right] + residual
end

write(joinpath(out, "tree-jo-coevo-q2.nwk"), newick * "\n")
open(joinpath(out, "data-jo-coevo-q2.csv"), "w") do io
    println(io, "species,x,y1,y2")
    for i in eachindex(sim.species)
        println(io, join(("t$(sim.species[i])", sim.X[i, 2], sim.Y[i, 1], sim.Y[i, 2]), ','))
    end
end

# R reports among-axis covariance on a tree with unit tip variance.
cov_r = height * fit.Λ
open(joinpath(out, "reference-jo-coevo-q2.csv"), "w") do io
    println(io, "quantity,value")
    for (key, value) in pairs((
        mu1_intercept = fit.β[1, 1], mu1_x = fit.β[2, 1],
        mu2_intercept = fit.β[1, 2], mu2_x = fit.β[2, 2],
        sigma1 = fit.σ_res[1], sigma2 = fit.σ_res[2],
        phylo_var1 = cov_r[1, 1], phylo_var2 = cov_r[2, 2],
        phylo_cov = cov_r[1, 2], phylo_cor = cov_r[1, 2] / sqrt(cov_r[1, 1] * cov_r[2, 2]),
        loglik = fit.loglik,
        sim_var1 = response_cov(1, 1, 1, 1),
        sim_var2 = response_cov(1, 2, 1, 2),
        sim_same_row = response_cov(1, 1, 1, 2),
        sim_same_tip = response_cov(1, 1, 2, 1),
        sim_sister_tips = response_cov(1, 1, 5, 2),
        sim_root_split = response_cov(1, 1, 65, 2),
    ))
        println(io, key, ",", value)
    end
end
