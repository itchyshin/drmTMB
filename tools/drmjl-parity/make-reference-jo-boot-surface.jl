# Reference for jo_bootstrap_summary and jo_parameter_surface in DRModels.jl #1689.
# DRModels.jl 45c69da2da2190913d841ac37da3d7a3a238399e, Totoro, Julia 1.12.6.
# From the drmTMB root, with that revision active:
#   julia -t 2 --project=<DRModels.jl source> tools/drmjl-parity/make-reference-jo-boot-surface.jl
# gaussian.csv is columns y,x,z,f of the scorecard's main.csv (seed 20261203).
using DRModels, Random

function main()
    fixtures = joinpath(
        @__DIR__, "..", "..", "tests", "testthat", "fixtures",
        "drmjl-parity", "reference-jo-boot-surface",
    )
    lines = readlines(joinpath(fixtures, "gaussian.csv"))
    @assert first(lines) == "y,x,z,f"
    rows = split.(lines[2:end], ',')
    @assert length(rows) == 300
    d = (
        y = [parse(Float64, row[1]) for row in rows],
        x = [parse(Float64, row[2]) for row in rows],
        z = [parse(Float64, row[3]) for row in rows],
        f = [String(row[4]) for row in rows],
    )
    formula = bf(@formula(y ~ x + f), @formula(sigma ~ z))
    fit = drm(formula, Gaussian(); data = d)
    @assert DRModels.is_converged(fit)

    result = bootstrap_result(formula, Gaussian(); data = d, B = 10, rng = Xoshiro(20261203))
    err = try
        bootstrap_summary(result)
        nothing
    catch e
        e
    end
    @assert err isa MethodError && err.f === bootstrap_summary
    summary = bootstrap_summary(formula, Gaussian(); data = d, B = 10, rng = Xoshiro(20261203))
    @assert summary == result.summary
    open(joinpath(fixtures, "bootstrap.csv"), "w") do io
        println(io, "parameter,term,estimate")
        for row in summary
            println(io, join((row.param, row.coef, row.estimate), ','))
        end
    end

    # Diagnose interpolation on the same ten draws without sharing either RNG.
    offsets = [-0.9, -0.4, -0.25, -0.1, 0.0, 0.2, 0.3, 0.55, 0.8, 1.5]
    draws = offsets .+ reshape(fit.theta, 1, :)
    fixed = first(DRModels._bootstrap_summary_rows(fit, draws, fit.theta, 0.95))
    println(stderr, "Summary dispatch: ", typeof(err))
    println(stderr, "Fixed replicate first row: ", fixed)

    @assert DRModels._coef_metadata(fit, 1) == (:mu, "(Intercept)")
    @assert DRModels._coef_metadata(fit, 2) == (:mu, "x")
    surface = parameter_surface(fit, 1, 2)
    @assert size(surface.z) == (25, 25) && all(isfinite, surface.z)
    @assert surface.z[13, 13] < 1e-8
    loglik = DRModels.ml_loglik(fit)
    open(joinpath(fixtures, "surface.csv"), "w") do io
        println(io, "mu_intercept,mu_x,deviance,profile_loglik")
        for i in (1, 13, 25), j in (1, 13, 25)
            z = surface.z[i, j]
            println(io, join((surface.x[i], surface.y[j], z, loglik - z / 2), ','))
        end
    end
    println(stderr, "Julia ", VERSION, " from ", pathof(DRModels))
end

main()
