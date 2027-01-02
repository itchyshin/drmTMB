# Regenerate with julia --project=/path/to/DRModels.jl tools/drmjl-parity/student-limit/reference.jl
# DRModels.jl 05c6645776d318d7c86ab35b9517b23bce32d121, Julia 1.13.5.
# Use the twin's density at fixed coefficients to isolate the likelihood
# from the optimizer. ForwardDiff differentiates the full negative log likelihood.
using DRModels, ForwardDiff

function student_nll(p)
    sum(1:48) do i
        x = sin(0.31 * i)
        y = cos(0.7 * i) + 0.3 * x
        z = (y - (p[1] + p[2] * x)) * exp(-p[3])
        p[3] - DRModels._student_logpdf_std(z, p[4])
    end
end

out = joinpath(@__DIR__, "..", "..", "..", "tests", "testthat", "fixtures",
               "w61-student-limit", "reference.csv")
open(out, "w") do io
    println(io, "eta,nll,g1,g2,g3,g4,h11,h12,h22,h13,h23,h33,h14,h24,h34,h44")
    for eta in (-800.0, -2.0, log(98.0) - 1e-6, log(98.0) + 1e-6, 8.0, 20.0,
                40.0, 55.0, 400.0, 680.0, 710.0, 800.0)
        p = [0.1, 0.3, -0.4, eta]
        g = ForwardDiff.gradient(student_nll, p)
        H = ForwardDiff.hessian(student_nll, p)
        row = [eta; student_nll(p); g; [H[i,j] for j in 1:4 for i in 1:j]]
        @assert all(isfinite, row)
        println(io, join(row, ','))
    end
end
