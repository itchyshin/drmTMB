# julia --project="$DRMODELS_JL_PATH" direct.jl input.csv output.csv
# Each id supplies one complete data set and one candidate random-intercept SD.
using DRModels
using Statistics: std

function constrained_fit(free, data, target)
    if iszero(target)
        # Removing the random intercept gives the exact zero-variance model.
        reduced = drm(bf(@formula(y ~ x), @formula(sigma ~ x)), Gaussian();
                      data, method=:ML)
        DRModels.is_converged(reduced) || error("reduced ML fit did not converge")
        return DRModels.ml_loglik(reduced), reduced.theta
    end

    # Use the same objective and gradient as DRModels.profile_curve. The
    # remaining coordinates must be the mean and log-residual-SD coefficients.
    free.blocks == [:mu => 1:2, :sigma => 3:4, :resd => 5:5] ||
        error("unexpected Gaussian coefficient blocks $(free.blocks)")
    nll = DRModels._public_order_objective(free.nll)
    autodiff = DRModels._profile_autodiff_mode(nll, free.nllgrad, free.theta)
    result = DRModels._profile_nuisance_result(
        nll, free.theta, 5, log(target), free.theta[1:4];
        autodiff, nllgrad=free.nllgrad,
    )
    result.accepted || error("nuisance refit failed ($(result.method), $(result.reason))")
    return -result.value, result.minimizer
end

function compare_fits(id, rows)
    target = NaN
    free_result = (NaN, NaN, 0, 0)
    fixed_result = (NaN, 0, NaN, NaN, NaN, NaN)
    started = time_ns()
    try
        target = parse(Float64, first(rows)[5])
        isfinite(target) && target >= 0 || error("invalid candidate SD")
        all(r -> length(r) == 5 && parse(Float64, r[5]) == target, rows) ||
            error("expected five columns and a constant SD within id")
        y = [parse(Float64, r[2]) for r in rows]
        x = [parse(Float64, r[3]) for r in rows]
        g = [parse(Int, r[4]) for r in rows]
        scale = std(y)
        isfinite(scale) && scale > 0 && all(isfinite, x) ||
            error("expected finite predictors and positive finite sample SD")
        data = (; y=y ./ scale, x, g)
        correction = length(y) * log(scale)

        free = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x)),
                   Gaussian(); data, method=:ML)
        free_result = (DRModels.ml_loglik(free) - correction,
                       DRModels.re_sd(free)[:g] * scale, Int(DRModels.is_converged(free)), Int(free.converged))

        scaled = target / scale
        isfinite(scaled) && (target == 0 || scaled > 0) ||
            error("candidate SD outside representable range after scaling")
        ll, b = constrained_fit(free, data, scaled)
        isfinite(ll) && length(b) == 4 && all(isfinite, b) ||
            error("invalid constrained likelihood or coefficients")
        fixed_result = (ll - correction, 1, b[1] * scale, b[2] * scale,
                        b[3] + log(scale), b[4])
    catch err
        err isa InterruptException && rethrow()
        println(stderr, "id=$id sd=$target ", sprint(showerror, err))
    end
    return (id, target, free_result..., fixed_result..., (time_ns() - started) / 1e9)
end

function main(input, output)
    groups = Dict{Int,Vector{Vector{SubString{String}}}}()
    ids = Int[]
    open(input) do io
        replace(readline(io), '"' => "") == "id,y,x,g,sd" ||
            error("expected header id,y,x,g,sd")
        for line in eachline(io)
            row = split(line, ',')
            id = parse(Int, first(row))
            haskey(groups, id) || push!(ids, id)
            push!(get!(valtype(groups), groups, id), row)
        end
    end
    open(output, "w") do io
        println(io, "id,sd,free_ll,free_sd,free_ok,optimizer_ok,fixed_ll,fixed_ok,mu0,mu1,sigma0,sigma1,elapsed")
        for id in ids
            println(io, join(compare_fits(id, groups[id]), ','))
        end
    end
end

length(ARGS) == 2 || error("usage: direct.jl input.csv output.csv")
main(ARGS...)
