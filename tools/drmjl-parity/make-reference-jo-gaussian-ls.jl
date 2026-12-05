# DRModels.jl reference for drmTMB tests/testthat/test-parity-jo-gaussian-accessors.R
# (parity rows jo_coeftable, jo_stderror, ML part of jo_reml_ml_loglik).
# Reference run: Totoro, Julia 1.12.6, 2026-12-04 ~21:40 MT.
# DRModels.jl main: ffe6b6f33d7076e07797a1c5d5d850d9572fd11d.
# To regenerate from the drmTMB root with DRModels.jl at the commit above:
#   julia --project=<DRModels.jl checkout> tools/drmjl-parity/make-reference-jo-gaussian-ls.jl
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
d = rdcsv(joinpath(@__DIR__, "..", "..", "tests", "testthat", "fixtures", "drmjl-parity", "data-jo-gaussian-ls.csv"))
fit = drm(bf(@formula(y ~ x + f), @formula(sigma ~ z)), Gaussian(); data = d)
# Fail fast instead of printing paste-ready numbers from a bad fit or a
# changed table layout. The R test uses one SE vector for both accessors.
@assert DRModels.is_converged(fit)
ct = DRModels.coeftable(fit; level = 0.95)
@assert length(ct.cols) == 6
se = DRModels.stderror(fit)
@assert ct.cols[2] == se
println("rows\t", join(ct.rownms, "|"))
println("cols\t", join(ct.colnms, "|"))
rvec(x) = "c(" * join(repr.(Float64.(x)), ", ") * ")"
for (name, col) in zip(("estimate", "table_se", "z", "p", "lower", "upper"), ct.cols)
    println(name, " = ", rvec(col))
end
println("se = ", rvec(se))
println("ml_loglik = ", repr(DRModels.ml_loglik(fit)))
println("loglik = ", repr(DRModels.loglik(fit)))
