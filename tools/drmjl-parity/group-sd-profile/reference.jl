# julia --project=/path/to/DRModels reference.jl cases.tsv reference.tsv
# DRModels.jl 05c66457. The positive-SD solves use its internal profile API.
const START = time_ns()
using DRModels

const COLUMNS = (
    :case, :target, :free_ll, :sd, :status, :mu0, :mu1, :sigma0, :sigma1,
    :fixed_ll, :fixed_status, :bridge_ll, :bridge_sd, :bridge_status,
    :bridge_converged, :bridge_mu0, :bridge_mu1, :bridge_sigma0, :bridge_sigma1, :bridge_vcov,
)

function check_bridge(id, data, fit, status)
    bridge = drm_bridge(; formula="y ~ x + (1 | g); sigma ~ x", family="gaussian", data)
    names = ["mu_(Intercept)", "mu_x", "sigma_(Intercept)", "sigma_x", "resd_g"]
    bridge["coef_names"] == names || error("$id: unexpected bridge coefficient names")
    b = bridge["coefficients"]
    ll = bridge["loglik"]
    label = bridge["convergence_status"]
    ok = bridge["converged"]
    !bridge["fit_failed"] && label == String(status) && ok == is_converged(fit) ||
        error("$id: inconsistent bridge fit status ($label, $ok)")
    isapprox(ll, loglik(fit); atol=1e-8, rtol=0) &&
        all(isapprox.(b, coef(fit); atol=1e-8, rtol=0)) ||
        error("$id: bridge and direct fits disagree")
    return (ll, exp(b[5]), label, ok, b[1:4]..., join(vec(bridge["vcov"]), ","))
end

function write_case(io, id, data)
    fit = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x)), Gaussian(); data)
    status = convergence_status(fit)
    theta = coef(fit)
    ll = loglik(fit)
    estimate = re_sd(fit)[:g]
    status in (:converged, :boundary) && all(isfinite, theta) && isfinite(ll) &&
        isfinite(estimate) || error("$id: invalid free fit ($status)")
    bridge = check_bridge(id, data, fit, status)
    free = (ll, estimate, status, coef(fit, :mu)..., coef(fit, :sigma)...)

    # At exactly zero the group term vanishes. Fit that reduced model directly.
    reduced = drm(bf(@formula(y ~ x), @formula(sigma ~ x)), Gaussian(); data)
    is_converged(reduced) || error("$id: reduced fit $(convergence_status(reduced))")
    k = only(Dict(fit.blocks)[:resd])
    other = theta[eachindex(theta) .!= k]
    autodiff = DRModels._profile_autodiff_mode(fit.nll, fit.nllgrad, theta)
    for target in (0.0, 0.1, 0.5, estimate)
        if iszero(target)
            fixed_ll, fixed_status = loglik(reduced), convergence_status(reduced)
        else
            solve = DRModels._profile_nuisance_result(
                fit.nll, theta, k, log(target), copy(other); autodiff, nllgrad=fit.nllgrad,
            )
            solve.accepted || error("$id: SD=$target failed ($(solve.method), $(solve.reason))")
            fixed_ll, fixed_status = -solve.value, solve.reason
        end
        isfinite(fixed_ll) && fixed_ll <= ll + 1e-7 ||
            error("$id: invalid profile log likelihood $fixed_ll at SD=$target (free $ll)")
        target == estimate && abs(fixed_ll - ll) > 1e-7 &&
            error("$id: profile at estimated SD does not reproduce the free log likelihood")
        println(io, join((id, target, free..., fixed_ll, fixed_status, bridge...), '\t'))
    end
end

function main(input, output)
    rows = readlines(input)
    length(rows) > 1 && popfirst!(rows) == "case\tg\tx\ty" ||
        error("Expected a tab-separated header and observations for case, g, x, y")
    fields = split.(rows, '\t')
    all(row -> length(row) == 4 && all(!isempty, row), fields) ||
        error("Each observation needs four non-empty fields")
    ids = first.(fields)
    out = IOBuffer()
    println(out, join(COLUMNS, '\t'))
    cases = unique(ids)
    elapsed = Float64[]
    for id in cases
        subset = fields[ids .== id]
        data = (g=String.(getindex.(subset, 2)),
                x=parse.(Float64, getindex.(subset, 3)),
                y=parse.(Float64, getindex.(subset, 4)))
        all(isfinite, data.x) && all(isfinite, data.y) || error("$id: non-finite data")
        push!(elapsed, @elapsed write_case(out, id, data))
    end
    write(output, take!(out))
    println("Setup after Julia starts (s): ", (time_ns() - START) / 1e9 - sum(elapsed))
    println("First case including compilation (s): ", first(elapsed))
    println("Remaining ", length(cases) - 1, " cases (s): ", sum(elapsed[2:end]))
end

length(ARGS) == 2 || error("Usage: reference.jl cases.tsv reference.tsv")
main(ARGS...)
