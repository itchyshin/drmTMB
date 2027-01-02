# Called through JuliaCall after the public bridge activates DRModels.jl.
# Fit the ordinary Julia formula independently of the bridge's formula parser.
module PairedSD
using DRModels
const D = DRModels
const full = bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x))
const zero = bf(@formula(y ~ x), @formula(sigma ~ x))

function profile(y, x, g, target)
    data = (; y, x, g)
    fit = drm(full, Gaussian(); data, method=:ML)
    @assert D.estimation_method(fit) == :ML
    if iszero(target)
        reduced = drm(zero, Gaussian(); data, method=:ML)
        D.is_converged(reduced) || error("Zero-SD ML fit failed")
        ll = D.loglik(reduced)
        beta = vcat(D.coef(reduced, :mu), D.coef(reduced, :sigma))
    else
        # profile_curve sets the midpoint to zero. Solve even at the MLE
        # and return a signed log likelihood before taking any difference.
        k = only(D._profile_jobs(fit, :resd)).k
        theta = fit.theta
        @assert k == 5 && length(theta) == 5
        nll = D._public_order_objective(fit.nll)
        mode = D._profile_autodiff_mode(nll, fit.nllgrad, theta)
        r = D._profile_nuisance_result(nll, theta, k, log(target), theta[1:4];
                                       autodiff=mode, nllgrad=fit.nllgrad)
        r.accepted || error("Fixed SD refit failed: $(r.reason)")
        ll, beta = -r.value, r.minimizer
    end
    Dict("status" => string(D.convergence_status(fit)), "ll" => D.loglik(fit),
         "sd" => D.re_sd(fit)[:g], "fixed" => ll, "beta" => beta)
end

# Same response-scale estimand and type 8 interpolation as the R comparison.
percentile(sd) = [D._bootstrap_percentile(sd, p) for p in (0.025, 0.975)]
end
