# Refit the same numeric rows as R, retaining the raw optimizer verdicts.
using DRModels

length(ARGS) == 2 || error("Supply the input and output CSV paths")
open(ARGS[2], "w") do out
    println(out, "id,free,estimate,converged,null,null_converged")
    for row in eachline(ARGS[1])
        id, m, response... = split(row, ',')
        y = parse.(Float64, response)
        n = parse(Int, m)
        x = repeat(collect(range(-1.0, 1.0; length=n)), length(y) ÷ n)
        g = repeat(string.(1:(length(y) ÷ n)), inner=n)
        data = (; y, x, g)
        free = drm(bf(@formula(y ~ x + (1 | g)), @formula(sigma ~ x)),
                   Gaussian(); data, method=:ML)
        null = drm(bf(@formula(y ~ x), @formula(sigma ~ x)),
                   Gaussian(); data, method=:ML)
        println(out, join((id, loglik(free), re_sd(free)[:g], Int(is_converged(free)),
                           loglik(null), Int(is_converged(null))), ','))
    end
end
