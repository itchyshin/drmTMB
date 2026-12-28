# Julia 1.13.5, DRModels.jl 05c6645776d318d7c86ab35b9517b23bce32d121.
# julia --project=/path/to/DRModels.jl tools/drmjl-parity/binomial-reml/reference.jl OUTPUT_DIR
# Compare ml.csv and reference.csv with tests/testthat/fixtures/w59-binomial-reml/.
# Fit ML directly. For REML use the twin's row likelihood in an independent
# joint Laplace calculation, since the Julia fitter does not offer this route.
using DRModels, ForwardDiff, LinearAlgebra, StatsModels

function fixture()
    path = joinpath(@__DIR__, "../../../tests/testthat/fixtures/w59-binomial-reml/data.csv")
    rows = [split(line, ',') for line in readlines(path)[2:end]]
    y = [parse(Int, r[1]) for r in rows]
    x = [parse(Float64, r[2]) for r in rows]
    g = [parse(Int, r[3]) for r in rows]
    offset = [parse(Float64, r[4]) for r in rows]
    X = hcat(ones(length(y)), x)
    Z = Float64.(g .== (1:maximum(g))')
    return (; y, X, Z, offset, g)
end

function ml_fits(io, data)
    dat = (y = data.y, x = data.X[:, 2], g = string.(data.g), o = data.offset)
    form = bf(@formula(y ~ x + offset(o) + (1 | g)))
    println(io, "link,nll,intercept,slope,logsd,se_intercept,se_slope,se_logsd")
    for link in (:logit, :probit, :cloglog)
        m = drm(form, DRModels.Binomial(link = link); data = dat, marginal = :Laplace)
        @assert m.converged && isposdef(Symmetric(m.vcov))
        println(io, join((link, -m.loglik, m.theta..., sqrt.(diag(m.vcov))...), ','))
    end
end

# In ML fix beta and integrate u. In REML integrate (beta, u) jointly,
# with a flat measure for beta. Use u ~ N(0, sd^2 I) on the response's
# link scale, independent of the latent standardisation used by TMB.
function laplace(data, family, reml, logsd)
    (; y, X, Z, offset) = data
    A = reml ? hcat(X, Z) : Z
    base = reml ? offset : offset + X * [-0.4, 0.3]
    n = size(Z, 2)
    p = size(A, 2) - n
    precision = Diagonal(vcat(zeros(p), fill(exp(-2logsd), n)))
    loss(k, t) = -DRModels._binomial_link_ll(family, 1, k, t, 0.0)
    score(k, t) = ForwardDiff.derivative(a -> loss(k, a), t)
    weight(k, t) = ForwardDiff.derivative(a -> score(k, a), t)
    b = zeros(n + p)
    for iteration in 1:40
        eta = base + A * b
        gradient = A' * score.(y, eta) + precision * b
        H = A' * Diagonal(weight.(y, eta)) * A + precision
        factor = cholesky(Symmetric(H))
        if norm(gradient, Inf) < 1e-11
            # The n Gaussian normalisers cancel n of the n+p Laplace factors.
            return sum(loss.(y, eta)) + dot(b, precision * b) / 2 +
                   n * logsd + logdet(factor) / 2 - p * log(2pi) / 2
        end
        b -= factor \ gradient
    end
    error("conditional mode did not converge")
end

function fixed_points(io, data)
    println(io, "link,estimator,logsd,nll,gradient")
    for link in (:logit, :probit, :cloglog), reml in (false, true), s in (-0.6, 0.2)
        family = DRModels.Binomial(link = link)
        f(t) = laplace(data, family, reml, t)
        h = 0.001
        grad = (f(s - 2h) - 8f(s - h) + 8f(s + h) - f(s + 2h)) / (12h)
        println(io, join((link, reml ? "REML" : "ML", s, f(s), grad), ','))
    end
end

out = mkpath(only(ARGS))
data = fixture()
open(io -> fixed_points(io, data), joinpath(out, "reference.csv"), "w")
open(io -> ml_fits(io, data), joinpath(out, "ml.csv"), "w")
