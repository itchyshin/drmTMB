# DRModels.jl reference for drmTMB tests/testthat/test-parity-jo-mf-accessors-1205.R
# (parity rows jo_mf_accessors, bx_xfam_gaussian_poisson, bx_xfam_gaussian_nbinom2).
#
# Step 1 copies columns y, x, f, ypo, ynb of the 300-row scorecard main.csv
# (DRModels.jl docs/dev-log/parity-scorecard/gen_data.R, seed 20261203) into
# tests/testthat/fixtures/drmjl-parity/data-jo-mf-accessors.csv. The cells are
# copied as text, so the fixture holds exactly the digits gen_data.R wrote.
#
# Step 2 fits the two cross-family shared-latent models through the formula
# route on that fixture and records the exported post-fit accessors:
#   mf_coef(fit)            -> quantity "coef", term = mf_coef term
#   loglik                  -> quantity "loglik"
#   mf_aic(fit)             -> quantity "aic"
#   mf_bic(fit; nobs = n)   -> quantity "bic" (n = 300 observation pairs)
#   mf_fitted(fit)          -> quantities "fitted_mu1" / "fitted_mu2", term = row
# plus the Julia design-column names behind b1[j] / b2[j] / bsig1[j] / bsig2[j]
# (quantity "design_name"), so the label map to drmTMB names is data, not a guess.
#
# Run from the drmTMB package root:
#   julia --project=<DRModels.jl> tools/drmjl-parity/make-reference-jo-mf-accessors.jl \
#       <DRModels.jl checkout> <scorecard data dir holding main.csv>
#
# The checkout argument has to be the tree --project actually loaded. Commit
# and dirty status are read from that loaded tree, dirname(dirname(pathof(DRModels))).
# A different ARGS path is an error, so the provenance file cannot name another
# revision.

using DRModels
using Dates

passed_repo = length(ARGS) >= 1 ? ARGS[1] : error("pass the DRModels.jl checkout path")
data_dir = length(ARGS) >= 2 ? ARGS[2] : error("pass the scorecard data directory (gen_data.R output)")
fixture_dir = joinpath("tests", "testthat", "fixtures", "drmjl-parity")
data_file = joinpath(fixture_dir, "data-jo-mf-accessors.csv")
isdir(passed_repo) || error("DRModels checkout does not exist: $passed_repo")

# Provenance names the checkout Julia loaded, not whatever path ARGS[1] holds.
# pathof(DRModels) is <repo>/src/DRModels.jl for this package layout.
loaded_src = pathof(DRModels)
loaded_src === nothing && error(
    "pathof(DRModels) is nothing; refusing to record a commit for an unlocated DRModels"
)
loaded_repo = dirname(dirname(loaded_src))
if realpath(joinpath(loaded_repo, "src", "DRModels.jl")) != realpath(loaded_src)
    error("loaded DRModels source $loaded_src is not <repo>/src/DRModels.jl under $loaded_repo")
end
loaded_repo = realpath(loaded_repo)
if realpath(passed_repo) != loaded_repo
    error(
        "DRModels checkout $passed_repo is $(realpath(passed_repo)), but the loaded package is $loaded_repo (from pathof(DRModels)). Refusing to attribute reference values to a different checkout."
    )
end
commit = readchomp(`git -C $loaded_repo rev-parse HEAD`)
dirty = !isempty(readchomp(`git -C $loaded_repo status --porcelain --untracked-files=no`))

keep = ["y", "x", "f", "ypo", "ynb"]
main_lines = filter(!isempty, readlines(joinpath(data_dir, "main.csv")))
main_header = split(main_lines[1], ',')
idx = [findfirst(==(k), main_header) for k in keep]
any(isnothing, idx) && error("main.csv lacks one of the columns ", keep)
open(data_file, "w") do io
    println(io, join(keep, ','))
    for line in main_lines[2:end]
        cells = split(line, ','; keepempty = true)
        println(io, join(cells[idx], ','))
    end
end

# Same reader as tools/drmjl-parity/make-reference-jo-gaussian-ls.jl:
# numeric columns become Float64, anything else stays String.
function rdcsv(path)
    Ls = filter(!isempty, readlines(path)); hd = split(Ls[1], ',')
    rs = [split(l, ','; keepempty = true) for l in Ls[2:end]]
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
d = rdcsv(data_file)
n = length(d.y)
n == 300 || error("expected 300 rows, found $n")

cases = [
    ("gaussian_poisson",
     () -> drm(bf(mu1 = @formula(y ~ x + f), mu2 = @formula(ypo ~ x + f)),
               (Gaussian(), Poisson()); data = d),
     (:y, :ypo)),
    ("gaussian_nbinom2",
     () -> drm(bf(mu1 = @formula(y ~ x + f), mu2 = @formula(ynb ~ x + f)),
               (Gaussian(), NegBinomial2()); data = d),
     (:y, :ynb)),
]

fmt(v) = v isa AbstractFloat ? repr(Float64(v)) : string(v)
csvq(s) = "\"" * replace(string(s), "\"" => "\"\"") * "\""
row(case, quantity, term, value) = join([case, quantity, csvq(term), fmt(value)], ",")

rows = String["case,quantity,term,value"]
for (case, fitfun, (r1, r2)) in cases
    fit = fitfun()
    # Fail fast instead of writing reference values from a bad fit.
    fit.converged || error("case $case did not converge")
    push!(rows, row(case, "converged", "", fit.converged))
    push!(rows, row(case, "nobs", "", n))
    push!(rows, row(case, "nparams", "", DRModels._mf_nparams(fit)))
    push!(rows, row(case, "loglik", "", fit.loglik))
    push!(rows, row(case, "aic", "", mf_aic(fit)))
    push!(rows, row(case, "bic", "", mf_bic(fit; nobs = n)))
    tbl = mf_coef(fit)
    for i in eachindex(tbl.term)
        push!(rows, row(case, "coef", tbl.term[i], tbl.estimate[i]))
    end
    # Julia column names of the designs mf_coef indexes. Each sigma block
    # reuses that axis's own response, as the formula route itself does:
    # bsig1 uses r1, bsig2 uses r2. Both sigma formulas here are intercept-only,
    # so the two axes share the label "(Intercept)"; the response still has to
    # be the axis that owns the dispersion (r2 is ynb on the NB2 case).
    rhs = (@formula(y ~ x + f).rhs, @formula(y ~ 1).rhs)
    names_of(resp, r) = string.(DRModels._design(resp, r, d)[3])
    for (j, nm) in enumerate(names_of(r1, rhs[1])); push!(rows, row(case, "design_name", "b1[$j]", nm)); end
    for (j, nm) in enumerate(names_of(r2, rhs[1])); push!(rows, row(case, "design_name", "b2[$j]", nm)); end
    if !isempty(fit.βσ1)
        for (j, nm) in enumerate(names_of(r1, rhs[2])); push!(rows, row(case, "design_name", "bsig1[$j]", nm)); end
    end
    if !isempty(fit.βσ2)
        for (j, nm) in enumerate(names_of(r2, rhs[2])); push!(rows, row(case, "design_name", "bsig2[$j]", nm)); end
    end
    fv = mf_fitted(fit)
    length(fv.mu1) == n && length(fv.mu2) == n || error("case $case: fitted length mismatch")
    for i in 1:n; push!(rows, row(case, "fitted_mu1", i, fv.mu1[i])); end
    for i in 1:n; push!(rows, row(case, "fitted_mu2", i, fv.mu2[i])); end
end

open(joinpath(fixture_dir, "reference-jo-mf-accessors.csv"), "w") do io
    foreach(r -> println(io, r), rows)
end

open(joinpath(fixture_dir, "PROVENANCE-jo-mf-accessors"), "w") do io
    println(io, "drmjl_commit: ", commit)
    println(io, "drmjl_dirty: ", dirty)
    println(io, "julia_version: ", VERSION)
    println(io, "julia_threads: ", Threads.nthreads())
    println(io, "generated: ", Dates.format(now(UTC), "yyyy-mm-ddTHH:MMZ"))
    println(io, "generator: tools/drmjl-parity/make-reference-jo-mf-accessors.jl (DRModels.drm formula route, mf_coef/mf_aic/mf_bic/mf_fitted)")
    println(io, "data: data-jo-mf-accessors.csv = columns y, x, f, ypo, ynb of main.csv from DRModels.jl docs/dev-log/parity-scorecard/gen_data.R (seed 20261203) at claude/parity-scorecard-1202 45c69da2da2190913d841ac37da3d7a3a238399e, cells copied as text")
end
