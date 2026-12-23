# Generate reference-jo-fitinfo.csv on Totoro (Julia 1.12.6).
# DRModels.jl scorecard source: 45c69da2da2190913d841ac37da3d7a3a238399e.
# julia -t 2 --project=<DRModels.jl checkout> tools/drmjl-parity/make-reference-jo-fitinfo.jl
using DRModels, LinearAlgebra

input = joinpath(@__DIR__, "..", "..", "tests", "testthat", "fixtures",
                 "drmjl-parity", "data-jo-fitinfo.csv")
header, rows... = readlines(input)
@assert header == "y,x,z,f,g"
fields = split.(rows, ',')
y, x, z, f, g = (getindex.(fields, j) for j in 1:5)
data = (; y = parse.(Float64, y), x = parse.(Float64, x),
         z = parse.(Float64, z), f = String.(f), g = String.(g))

fixed = bf(@formula(y ~ x + f), @formula(sigma ~ z))
ml = drm(fixed, Gaussian(); data)
reml = drm(fixed, Gaussian(); data, method = :REML)
laplace = drm(bf(@formula(y ~ x + f), @formula(sigma ~ 1 + (1 | g))),
              Gaussian(); data, marginal = :Laplace)
@assert all(is_converged, (ml, reml, laplace))
@assert laplace.marginal === :Laplace

# This flag is positive-definiteness of the stored covariance, vcov(). The
# inverse of a symmetric positive definite Hessian is positive definite.
pd = isposdef(Symmetric(vcov(laplace)))
println("ml_method,reml_method,laplace_pd_hessian,laplace_loglik")
println(join((estimation_method(ml), estimation_method(reml),
              uppercase(string(pd)), loglik(laplace)), ','))
