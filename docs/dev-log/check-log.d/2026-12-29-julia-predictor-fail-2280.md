# #2280: Julia routes apply an explicit predictor = "fail" before dropping rows

Host: Kohaku, R 4.6.1, Julia 1.12.7; OPENBLAS/OMP/JULIA threads = 1; 4 test
processes. 65 related test files, final tallies: pass 3891, fail 0, error 0,
skip 81, warn 16. `test-071-four-fixture-summary.R` and
`test-env-skip-census.R` were rerun after the census update, in a scratch git
repository (the first needs a `HEAD`).

Before the fix, `test-2280-regression.R` gave pass 4, fail 3, error 1 (the error
was Julia helper setup, not the bug).

The live JuliaCall route was NOT run. `julia_setup()` / the first fit
segfaulted (exit 139) on Kohaku and Totoro, so the live test in the new file has
never executed. The other tests replace the Julia call sites.

Follow-up, 2026-12-31: the live test now has run. Host: Totoro, R 4.6.1,
JuliaCall 0.17.6, Julia 1.10.12, DRModels.jl main 096fce702, after
`Pkg.instantiate()` on that checkout. `test-2280-regression.R` at 53e1888af:
10 expectations, 0 failures, 0 errors, 0 skips. Julia 1.12 was not retried.
