## Reproducing bootstrap refits and keeping distinct simulation groups

Researchers should be able to repeat seeded simulations, distinguish each group and see which estimates contribute to a summary.

On Totoro, 463 assertions passed across five files. The two warnings about degenerate fits also appeared on main. A separate run with two worker processes and five responses reproduced each callback value with one and two cores on the multicore backend. All five responses matched `simulate()` at the same seed. The table lists the results of `testthat::test_file()` after `pkgload::load_all(compile = FALSE)` with the native library built from the same C++ sources on main at `58d51ecda`.

| Test file | Passed | Warnings |
| --- | ---: | ---: |
| `test-codex-wave10b-sim-aggregate-bootstrap-guards.R` | 336 | 0 |
| `test-phase18-sim-aggregate.R` | 17 | 0 |
| `test-phase18-sim-bootstrap.R` | 25 | 2 |
| `test-phase18-sim-runner.R` | 70 | 0 |
| `test-phase18-sim-skeleton.R` | 15 | 0 |

The check covers the R simulation helpers. It does NOT cover Julia, Windows process management or interval coverage in a simulation study. Full package checks run separately.
