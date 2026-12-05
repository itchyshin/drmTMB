# DRModels.jl references for drmTMB tests/testthat/test-parity-jo-lrtest-re-corpairs.R
# (parity rows jo_lrtest, jo_re_sd_vc, jo_corpairs_data; scorecard itchyshin/DRModels.jl#1689).
# Reference run: DRModels.jl main ffe6b6f33d7076e07797a1c5d5d850d9572fd11d,
# Totoro, Julia 1.12.6, 2026-12-05. The reader assumes unquoted CSV fields.
# To regenerate from the drmTMB root with DRModels.jl at that commit:
#   julia --project=<DRModels.jl checkout> tools/drmjl-parity/make-reference-jo-lrtest-re-corpairs.jl
using DRModels
function rdcsv(path)
    Ls = readlines(path); hd = split(Ls[1], ','); rs = [split(l, ','; keepempty = true) for l in Ls[2:end]]
    cols = Pair{Symbol,Any}[]
    for (j, h) in enumerate(hd)
        v = String[r[j] for r in rs]
        if all(s -> tryparse(Float64, s) !== nothing, v)
            push!(cols, Symbol(h) => parse.(Float64, v))
        else
            push!(cols, Symbol(h) => v)
        end
    end
    (; cols...)
end
fx = joinpath(@__DIR__, "..", "..", "tests", "testthat", "fixtures", "drmjl-parity")
d = rdcsv(joinpath(fx, "data-jo-gaussian-re.csv"))
b = rdcsv(joinpath(fx, "data-jo-biv-rho.csv"))
rv(x) = "c(" * join(repr.(Float64.(vec(x))), ", ") * ")"
conv(f) = (@assert DRModels.is_converged(f); f)

# jo_lrtest: plain chi-square (sigma ~ z vs constant sigma) and the boundary mixture ((1 | g) vs none).
red  = conv(drm(bf(@formula(y ~ x + f)), Gaussian(); data = d))
full = conv(drm(bf(@formula(y ~ x + f), @formula(sigma ~ z)), Gaussian(); data = d))
reg  = conv(drm(bf(@formula(y ~ x + f + (1 | g))), Gaussian(); data = d))
t = lrtest(red, full)
println("lr_plain = list(loglik_reduced = ", repr(loglik(red)), ", loglik_full = ", repr(loglik(full)),
        ", statistic = ", repr(t.statistic), ", dof = ", t.dof, ", pvalue = ", repr(t.pvalue), ")")
m = lrtest(red, reg; mixture = true)
println("lr_mixture = list(loglik_full = ", repr(loglik(reg)), ", statistic = ", repr(m.statistic), ", dof = ", m.dof,
        ", pvalue = ", repr(m.pvalue), ", pvalue_naive = ", repr(m.pvalue_naive), ")")

# jo_re_sd_vc: intercept-only and correlated (1 + x | g) Gaussian ML fits.
s1 = re_sd(reg); v1 = vc(reg)
println("re_int = list(sd = ", repr(s1[:g]), ", vc = ", repr(v1[:g][1, 1]), ", loglik = ", repr(loglik(reg)), ")")
rc = conv(drm(bf(@formula(y ~ x + f + (1 + x | g))), Gaussian(); data = d))
s2 = re_sd(rc); V = vc(rc)[:g]
println("re_sd_keys = ", join(string.(sort(collect(keys(s2)))), "|"))
println("re_slope = list(sd_intercept = ", repr(s2[:g_intercept]), ", sd_slope = ", repr(s2[:g_slope]),
        ", vc = ", rv(V), ", loglik = ", repr(loglik(rc)), ")")
@assert isapprox(sqrt(V[1, 1]), s2[:g_intercept]; rtol = 1e-12) && isapprox(sqrt(V[2, 2]), s2[:g_slope]; rtol = 1e-12)

# jo_corpairs_data: bivariate Gaussian with rho12 ~ x (varying) and rho12 ~ 1 (constant).
bx = conv(drm(bf(mu1 = @formula(y1 ~ x), mu2 = @formula(y2 ~ x), sigma1 = @formula(sigma1 ~ 1),
                 sigma2 = @formula(sigma2 ~ 1), rho12 = @formula(rho12 ~ x)), Gaussian(); data = b))
b1 = conv(drm(bf(mu1 = @formula(y1 ~ x), mu2 = @formula(y2 ~ x), sigma1 = @formula(sigma1 ~ 1),
                 sigma2 = @formula(sigma2 ~ 1), rho12 = @formula(rho12 ~ 1)), Gaussian(); data = b))
cx = corpairs_data(bx); c1 = corpairs_data(b1)
println("corpairs_x = list(constant = ", cx.constant ? "TRUE" : "FALSE", ", loglik = ", repr(loglik(bx)), ", rho = ", rv(cx.rho), ")")
println("corpairs_1 = list(constant = ", c1.constant ? "TRUE" : "FALSE", ", loglik = ", repr(loglik(b1)), ", n = ", length(c1.rho), ", rho = ", repr(c1.rho[1]), ")")
