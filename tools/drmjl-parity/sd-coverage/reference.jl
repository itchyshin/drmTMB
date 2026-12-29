# Independent, exhaustive check for the seven-point fixture only.
# No dependencies beyond Julia Base. Run from the drmTMB root.
const grid = [0.0, 0.1, 0.2, 0.35, 0.5, 0.75, 1.1]
const methods = ["calibrated", "profile", "percentile", "wald"]
const metrics = ["available", "coverage", "zero", "length", "right_edge"]

# Walk each accepted run and subtract its endpoints. Enumerate every way
# of filling unresolved points, including interior gaps and both edges.
function outcomes(raw, truth)
    answers = [s == "NA" ? (false, true) : (s == "TRUE",) for s in raw]
    complete = !("NA" in raw)
    result = [Float64[] for _ in metrics]
    for mask in Iterators.product(answers...)
        width = 0.0
        start = 0.0
        for i in eachindex(grid)
            mask[i] || continue
            (i == 1 || !mask[i-1]) && (start = grid[i])
            (i == length(grid) || !mask[i+1]) && (width += grid[i] - start)
        end
        values = (complete, mask[only(findall(==(truth), grid))], mask[1], width, mask[end])
        foreach(push!, result, values)
    end
    # A partial grid may have the same length under every completion.
    # Its full-grid availability flag must still remain false.
    resolved = (true, raw[only(findall(==(truth), grid))] != "NA",
                raw[1] != "NA", allequal(result[4]), raw[end] != "NA")
    return [(unique(result[k]), resolved[k]) for k in eachindex(metrics)]
end

function fixture(path)
    lines = readlines(path)
    header = split(popfirst!(lines), ',')
    @assert header[6:end] == methods
    rows = Dict{Tuple{Int, Float64, Int, Float64}, Vector{String}}()
    for line in lines
        f = split(line, ',')
        key = (parse(Int, f[1]), parse(Float64, f[2]), parse(Int, f[3]), parse(Float64, f[5]))
        @assert !haskey(rows, key) && all(in(("TRUE", "FALSE", "NA")), f[6:end])
        rows[key] = f[6:end]
    end
    @assert length(rows) == 126
    return rows
end

function reference(io, rows)
    println(io, "groups,truth,method,reference,metric,attempted,resolved,estimate,mcse,lower,upper")
    for g in (10, 30), truth in (0.0, 0.1, 0.5)
        results = [outcomes([rows[g, truth, r, sd][i] for sd in grid], truth)
                   for r in 1:3, i in eachindex(methods)]
        for i in eachindex(methods), j in (0, (i+1):length(methods)...), k in eachindex(metrics)
            observed = Float64[]
            lower = upper = 0.0
            for r in 1:3
                a, ok = results[r, i][k]
                b, ready = j == 0 ? ([0.0], true) : results[r, j][k]
                differences = [x - y for x in a for y in b]
                lower += minimum(differences)
                upper += maximum(differences)
                ok && ready && push!(observed, only(differences))
            end
            n = length(observed)
            estimate = n == 0 ? "NA" : sum(observed) / n
            # Pairwise squared differences give n times the centered sum of squares.
            ss = sum((x-y)^2 for x in observed for y in observed; init=0.0) / 2
            se = n < 2 ? "NA" : sqrt(ss / (n^2 * (n-1)))
            other = j == 0 ? "NA" : methods[j]
            println(io, join((g, truth, methods[i], other, metrics[k], 3, n,
                              estimate, se, lower / 3, upper / 3), ','))
        end
    end
end

reference(stdout, fixture(only(ARGS)))
