# Refit the exact rows written by run.R with DRModels.jl (no R bridge).
using DRModels, StatsModels

const mixed = bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))
const simple = bf(@formula(y ~ x), @formula(sigma ~ x))

function profile_at(fit, k, target)
    nuisance = fit.theta[eachindex(fit.theta) .!= k]
    mode = DRModels._profile_autodiff_mode(fit.nll, fit.nllgrad, fit.theta)
    opt = DRModels._profile_nuisance_result(
        fit.nll, fit.theta, k, log(target), nuisance; autodiff=mode, nllgrad=fit.nllgrad
    )
    return -opt.value, opt.accepted ? :converged : opt.reason
end

function refit(data, target)
    fit = drm(mixed, Gaussian(); data)
    k = only(DRModels._profile_jobs(fit, :resd)).k
    status = convergence_status(fit)
    zero_ll = score = NaN
    if iszero(target) || status == :boundary
        zero = drm(simple, Gaussian(); data)
        zero_status = convergence_status(zero)
        if zero_status == :converged
            zero_ll = loglikelihood(zero)
            a, b, c, d = zero.theta
            w = exp.(-2 .* (c .+ d .* data.x))
            e = data.y .- (a .+ b .* data.x)
            sums = [sum((w .* e)[data.g .== group]) for group in unique(data.g)]
            score = (sum(abs2, sums) - sum(w)) / 2
        end
    end
    fixed, fixed_status = iszero(target) ? (zero_ll, zero_status) : profile_at(fit, k, target)
    se = status == :converged ? sqrt(fit.vcov[k, k]) : NaN
    return loglikelihood(fit), exp(fit.theta[k]), status, fixed, fixed_status, zero_ll, score, se
end

function run_pairs(dir)
    open(joinpath(dir, "responses.tsv")) do input
        x = parse.(Float64, split(readline(input), '\t')[3:end])
        g = repeat(string.(1:10); inner=10)
        length(x) == length(g) || error("Expected ten rows per group")
        open(joinpath(dir, "direct.tsv"), "w") do out
            println(out, "target\tdraw\tloglik\tsd\tstatus\tfixed_loglik\tfixed_status" *
                         "\tzero_loglik\tzero_score\tlog_sd_se\tseconds")
            for line in eachline(input)
                fields = split(line, '\t')
                target = parse(Float64, fields[1])
                y = parse.(Float64, fields[3:end])
                length(y) == length(x) && all(isfinite, y) || error("Invalid response row")
                elapsed = @elapsed values = try
                    refit((; x, g, y), target)
                catch err
                    err isa InterruptException && rethrow()
                    @warn "Refit failed" target draw=fields[2] exception=(err, catch_backtrace())
                    (NaN, NaN, :failed, NaN, :failed, NaN, NaN, NaN)
                end
                println(out, join((fields[1], fields[2], values..., elapsed), '\t'))
            end
        end
    end
end

run_pairs(only(ARGS))
