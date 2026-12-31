## Checking inputs to joint Julia fits

The R caller should report a malformed joint request before it starts Julia or evaluates weights.

On Totoro, five test files passed 126 assertions with no warnings or skips. The dispatch test supplied both supported schema names and verified the order of setup, capability check and call. The table lists the results of `testthat::test_file()` after `pkgload::load_all(compile = FALSE)` with the native library built from the same C++ sources on main at `58d51ecda`.

| Test file | Passed | Warnings |
| --- | ---: | ---: |
| `test-w24b-julia-joint-call-contract.R` | 47 | 0 |
| `test-julia-joint-call.R` | 8 | 0 |
| `test-julia-joint-dispatch.R` | 8 | 0 |
| `test-julia-joint-missing.R` | 39 | 0 |
| `test-julia-joint-two.R` | 24 | 0 |

The check covers R validation and dispatch. It does NOT cover live Julia fits, ordered prediction or numerical agreement between engines. Full package checks run separately.
