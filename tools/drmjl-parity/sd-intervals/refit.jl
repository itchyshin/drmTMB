# julia --project=/path/to/DRModels.jl refit.jl input.csv output.csv
# One row per shared R draw. Only the first 10 * groups responses enter the fit.
const START_NS = time_ns()
using DRModels
using Statistics: std

function fixed_sd(fit, k, data, target, id)
    target < 0 && return (NaN, false)  # percentile draw
    if iszero(target)
        # Zero is outside the log-SD parameter space. Remove the intercept variance.
        null = drm(bf(@formula(y ~ x), @formula(sigma ~ x)), Gaussian(); data)
        return loglik(null), is_converged(null)
    end
    # Only the four location and log-residual-SD coefficients remain free.
    k == length(fit.theta) == 5 || error("unexpected random-intercept parameter order")
    mode = DRModels._profile_autodiff_mode(fit.nll, fit.nllgrad, fit.theta)
    result = DRModels._profile_nuisance_result(
        fit.nll, fit.theta, k, log(target), fit.theta[1:4];
        autodiff=mode, nllgrad=fit.nllgrad,
    )
    result.accepted || @warn "Fixed-SD fit rejected" id result.reason
    return -result.value, result.accepted
end

function refit(id, groups, target, response)
    unit = std(response)
    isfinite(unit) && unit > 0 || error("response needs a finite, positive sample SD")
    x = repeat(range(-1, 1; length=10), groups)
    g = repeat(string.(1:groups); inner=10)
    y = response ./ unit
    data = (; x, y, g)
    fit = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x)), Gaussian(); data)
    k = only(DRModels._profile_jobs(fit, :resd)).k
    estimate = unit * exp(fit.theta[k])
    variance = try
        vcov(fit)[k, k]
    catch err
        err isa InterruptException && rethrow()
        @warn "Log-SD variance unavailable" id exception=(err, catch_backtrace())
        NaN
    end
    se_log = isfinite(variance) && variance > 0 ? sqrt(variance) : NaN
    converged = is_converged(fit)
    # A failed constraint must not erase a valid unconstrained fit.
    constrained, accepted = try
        fixed_sd(fit, k, data, target / unit, id)
    catch err
        err isa InterruptException && rethrow()
        @warn "Fixed-SD refit failed" id target exception=(err, catch_backtrace())
        (NaN, false)
    end
    # Transform both densities back to the original response units.
    adjustment = length(y) * log(unit)
    return (loglik(fit) - adjustment, estimate, se_log, Int(converged),
            constrained - adjustment, Int(accepted))
end

function run_refits(input, output)
    header = ["id", "groups", "sd", ("y$i" for i in 1:300)...]
    split(replace(readline(input), '"' => ""), ',') == header || error("unexpected input header")
    println(output, "id,loglik,estimate,se_log,converged,constrained,accepted")
    ids = Set{Int}()
    paths = Set{Symbol}()
    cold = 0.0
    previous = START_NS
    for line in eachline(input)
        fields = split(line, ',')
        length(fields) == length(header) || error("wrong column count on draw $(length(ids)+1)")
        id = Int(parse(Float64, fields[1]))
        id in ids && error("duplicate draw id $id")
        push!(ids, id)
        groups = Int(parse(Float64, fields[2]))
        groups in (10, 30) || error("invalid group count at id $id")
        target = parse(Float64, fields[3])
        isfinite(target) && (target == -1 || target >= 0) || error("invalid SD at id $id")
        result = try
            response = parse.(Float64, fields[4:(3 + 10 * groups)])
            refit(id, groups, target, response)
        catch err
            err isa InterruptException && rethrow()
            @warn "Draw refit failed" id exception=(err, catch_backtrace())
            (NaN, NaN, NaN, 0, NaN, 0)
        end
        println(output, join((id, result...), ','))
        # Count the first real draw of each path as cold, without extra refits.
        path = target < 0 ? :percentile : iszero(target) ? :zero : :positive
        now = time_ns()
        if !(path in paths)
            cold += (now - previous) / 1e9
            push!(paths, path)
        end
        previous = now
    end
    isempty(ids) && error("no response draws")
    warm = (previous - START_NS) / 1e9 - cold
    println(stderr, "startup_with_compilation_s=$cold cold_rows=$(length(paths)) ",
            "warm_s=$warm warm_rows=$(length(ids) - length(paths))")
end

length(ARGS) == 2 || error("usage: refit.jl input.csv output.csv")
open(ARGS[1]) do input
    open(ARGS[2], "w") do output
        run_refits(input, output)
    end
end
