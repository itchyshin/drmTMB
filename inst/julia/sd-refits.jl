# The ordinary Gaussian ML bridge returns numbers, not a reusable objective.
# Rebuild it once from the exact payload that produced the R fit. The zero
# model goes through the ordinary fixed-effect bridge in R.
function drmTMB_sd_refits(formula, data, options, targets)
    D = drmTMB_backend
    dat = D._bridge_data(data)
    bundle, dat = D._bridge_formula(formula, "gaussian", dat)
    fit = D._bridge_fit(bundle, D._bridge_family("gaussian"), dat;
                        tree=nothing, K=nothing, A=nothing, coords=nothing,
                        options=D._bridge_options(options))
    fit.blocks == [:mu => 1:2, :sigma => 3:4, :resd => 5:5] ||
        error("Expected a single mean random intercept and two linear predictors")
    θ = fit.theta
    mode = D._profile_autodiff_mode(fit.nll, fit.nllgrad, θ)
    # A length-one R vector may arrive as a scalar.
    sd = targets isa Real ? [targets] : targets
    rows = fill(NaN, length(sd), 6)
    reasons = fill("", length(sd))
    for (i, s) in enumerate(sd)
        rows[i, 1] = s
        try
            answer = D._profile_nuisance_result(
                fit.nll, θ, 5, log(s), θ[1:4]; autodiff=mode, nllgrad=fit.nllgrad)
            if answer.accepted
                rows[i, 2] = -answer.value
                rows[i, 3:6] .= answer.minimizer
            else
                reasons[i] = string(answer.reason)
            end
        catch err
            err isa InterruptException && rethrow()
            reasons[i] = sprint(showerror, err)
        end
    end
    return Dict{String,Any}("ll" => D.ml_loglik(fit), "sd" => exp(θ[5]),
                            "rows" => rows, "reasons" => reasons)
end
nothing
