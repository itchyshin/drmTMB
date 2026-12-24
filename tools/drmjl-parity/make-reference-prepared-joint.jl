# Reference for tests/testthat/test-prepared-joint-gaussian-parity.R.
# julia --project=<DRModels.jl checkout> tools/drmjl-parity/make-reference-prepared-joint.jl
# Coefficients print in the order mu (3), log sigma (1), mi_x (3),
# log sigma_mi_x (1). The R test compares sigma_mi_x on the log scale.
using DRModels

n = 48
i = 1:n
z = collect(range(-1.5, 1.5; length = n))
w = cos.(i ./ 5)
x = 0.25 .+ 0.8 .* z .- 0.15 .* w .+ 0.18 .* sin.(i)
y = 0.7 .+ 1.4 .* x .- 0.35 .* z .+ 0.24 .* cos.(i ./ 3)
xm = Vector{Union{Missing,Float64}}(x)
ym = Vector{Union{Missing,Float64}}(y)
xm[[6, 17, 31, 42]] .= missing
ym[[3, 17, 40]] .= missing

model = prepared_joint_model(ym, xm, hcat(ones(n), z), ones(n, 1),
                             hcat(ones(n), z, w); predictor = :gaussian)
f = fit_prepared_joint(model)
println("loglik: ", loglikelihood(f.fit))
println("conditional mean at missing x: ",
        joint_missing_summary(f).conditional_mean[ismissing.(xm)])
println("coef: ", coef(f.fit))
