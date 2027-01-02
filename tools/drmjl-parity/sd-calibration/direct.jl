# julia --project=/path/to/DRModels direct.jl [--decisions] input.csv output.csv
using DRModels
using Statistics: std

const MIXED = bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))
const ZERO = bf(@formula(y ~ x), @formula(sigma ~ x))
const TIE = 1e-6

function decision_draw(observed, draws)
    (ismissing(observed) || !isfinite(observed)) && return (0, missing)
    observed >= 0 || error("Observed LR must be nonnegative")
    observed <= TIE && return (0, 1)  # Every possible LR is nonnegative.
    unknown = length(draws)
    denominator = unknown + 1
    hits = 1  # plus-one correction
    for i in 0:length(draws)
        if i > 0 && !ismissing(draws[i]) && isfinite(draws[i])
            draws[i] >= 0 || error("Draw LR must be nonnegative")
            unknown -= 1
            hits += draws[i] >= observed - TIE
        end
        # Bound p over both unseen draws and unresolved fits. Compare to 1/20 exactly.
        20 * hits > denominator && return (i, 1)
        20 * (hits + unknown) <= denominator && return (i, 0)
    end
    return (length(draws), missing)
end

function constrained(fit, data, target)
    if iszero(target)
        null_fit = drm(ZERO, Gaussian(); data, method=:ML)
        return loglik(null_fit), is_converged(null_fit)
    end
    # The one :resd coefficient is log(SD). Refit all other coefficients.
    k = only(Dict(fit.blocks)[:resd])
    u0 = deleteat!(copy(fit.theta), k)
    autodiff = DRModels._profile_autodiff_mode(fit.nll, fit.nllgrad, fit.theta)
    result = DRModels._profile_nuisance_result(
        fit.nll, fit.theta, k, log(target), u0; autodiff, nllgrad=fit.nllgrad)
    return -result.value, result.accepted
end

function timed_fit(run, route, id, seen)
    start = time_ns()
    result = try
        run()
    catch err
        err isa InterruptException && rethrow()
        @warn "Fit failed" id route exception=err
        nothing
    end
    seconds = (time_ns() - start) / 1e9
    if !(route in seen)
        println(stderr, "first call route=$route id=$id seconds=$seconds")
        push!(seen, route)
    end
    return result, seconds
end

function fit_row(id, values, seen)
    groups, target = Int(values[1]), values[2]
    n = 10 * groups
    y = values[3:(n + 2)]  # Remaining response columns are padding.
    scale = std(y)
    isfinite(scale) && scale > 0 || error("Invalid response scale for id=$id")
    jacobian = n * log(scale)
    data = (y=y ./ scale, x=repeat(range(-1, 1; length=10), groups),
            g=repeat(string.(1:groups); inner=10))
    fit, elapsed = timed_fit(:free, id, seen) do
        drm(MIXED, Gaussian(); data, method=:ML)
    end
    ll = sd_g = fixed_ll = fixed_ok = missing
    optimizer_ok = ok = 0
    if fit !== nothing
        ll = loglik(fit) - jacobian
        sd_g = re_sd(fit)[:g] * scale
        optimizer_ok = Int(fit.converged)
        ok = Int(is_converged(fit))
    end
    if target >= 0
        fixed_ok = 0
        if iszero(target) || fit !== nothing
            route = iszero(target) ? :zero : :positive
            result, seconds = timed_fit(route, id, seen) do
                constrained(fit, data, target / scale)
            end
            elapsed += seconds
            if result !== nothing
                fixed_ll = result[1] - jacobian
                fixed_ok = Int(result[2])
            end
        end
    end
    return ll, sd_g, ok, fixed_ll, fixed_ok, elapsed, optimizer_ok
end

# Numeric CSV written by the R pilot. Unknown LR values are kept in the denominator.
number(s) = s in ("", "NA") ? NaN : parse(Float64, s)
cell(x) = ismissing(x) || !isfinite(x) ? "NA" : string(x)

function main(args)
    decisions = length(args) == 3 && first(args) == "--decisions"
    length(args) == 2 || decisions || error("Usage: direct.jl [--decisions] input.csv output.csv")
    seen = Set{Symbol}()
    open(args[end-1]) do input
        header = split(replace(readline(input), "\"" => ""), ',')
        prefix = decisions ? ["id", "observed"] : ["id", "groups", "target"]
        header[1:length(prefix)] == prefix || error("Unexpected CSV header")
        open(args[end], "w") do output
            println(output, decisions ? "id,decision_draw,include" :
                    "id,ll,sd,ok,fixed_ll,fixed_ok,elapsed,optimizer_ok")
            for line in eachline(input)
                fields = split(line, ',')
                length(fields) == length(header) || error("Wrong field count for id=$(first(fields))")
                id = first(fields)
                values = number.(fields[2:end])
                result = decisions ? decision_draw(values[1], values[2:end]) : fit_row(id, values, seen)
                println(output, id, ',', join(cell.(result), ','))
            end
        end
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    main(ARGS)
end
