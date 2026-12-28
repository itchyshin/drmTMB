# Direct DRModels.jl and primitive bridge comparison for drmTMB #1562.
# Run via sigma-slope.R. The input contains y, x, g and independent normals,
# never the R rotations, coefficient estimates or likelihoods.
using DRModels, LinearAlgebra, Statistics

function rotations(y, x, g, b, z)
    w = exp.(-b .* (x .- mean(x)))
    X = hcat([g .== label for label in unique(g)]..., x)
    # Use an explicit orthonormal basis here, independently of R's qr.resid.
    Q = Matrix(qr(w .* X).Q)
    center = Q * (Q' * (w .* y))
    radius = norm(w .* y - center)
    directions = z - Q * (Q' * z)
    for col in eachcol(directions)
        normalize!(col)
    end
    return (center .+ radius .* directions) ./ w
end

function profile_slope(data, b)
    fit = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x)), Gaussian(); data)
    status = DRModels.convergence_status(fit)
    @assert fit.estim_method === :ML && status in (:converged, :boundary)
    k = only(DRModels._profile_jobs(fit, :sigma => "x")).k
    theta = fit.theta
    nll = DRModels._public_order_objective(fit.nll)
    grad = fit.nllgrad
    autodiff = DRModels._profile_autodiff_mode(nll, grad, theta)
    free = theta[eachindex(theta) .!= k]
    sol = DRModels._profile_nuisance_result(nll, theta, k, b, free;
        autodiff, nllgrad = grad, sd_idx = collect(Dict(fit.blocks)[:resd]))
    @assert sol.accepted
    full = nll(theta)
    @assert abs(full + fit.loglik) < 1e-8
    lr = DRModels._profile_plot_deviance(sol.value, full, "sigma slope", "x")
    @assert isfinite(lr)

    bridge = DRModels.drm_bridge(formula = "y ~ x + (1 | g); sigma ~ x",
                                 family = "gaussian", data = data)
    @assert bridge["estim_method"] == "ML"
    @assert bridge["convergence_status"] == String(status)
    @assert abs(bridge["loglik"] + full) < 1e-7
    @assert abs(bridge["coef"]["sigma_x"] - theta[k]) < 1e-7
    return (status, theta[k], full, sol.value, lr)
end

function compare_slopes(input, output, slopes)
    lines = readlines(input)
    @assert split(first(lines), ',')[1:3] == ["y", "x", "g"]
    M = reduce(hcat, [parse.(Float64, split(line, ',')) for line in lines[2:end]])'
    y, x, g = M[:, 1], M[:, 2], string.(Int.(M[:, 3]))
    z = M[:, 4:end]
    open(output, "w") do io
        println(io, "slope,draw,status,estimate,nll,null_nll,lr,hits,p")
        for b in slopes
            Y = hcat(y, rotations(y, x, g, b, z))
            rows = [profile_slope((; y = collect(col), x, g), b) for col in eachcol(Y)]
            @assert maximum(r[4] for r in rows) - minimum(r[4] for r in rows) < 1e-6
            hits = count(r -> r[5] >= first(rows)[5] - 1e-10, rows[2:end])
            p = (1 + hits) / length(rows)
            for (i, row) in enumerate(rows)
                println(io, join((b, i - 1, row..., hits, p), ','))
            end
        end
    end
end

for (input, output, slopes) in Iterators.partition(ARGS, 3)
    compare_slopes(input, output, parse.(Float64, split(slopes, ',')))
end
