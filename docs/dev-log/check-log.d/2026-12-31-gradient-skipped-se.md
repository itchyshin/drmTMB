## Gaussian ML with standard errors switched off (#1452)

Tested `d33daed7e` on Totoro with one core. These eleven testthat files passed 848 assertions in 42 seconds. No failures, errors or skips.

| File under tests/testthat | Passed |
| --- | ---: |
| test-issue-1452-gradient-warning.R | 52 |
| test-convergence-status-twin.R | 142 |
| test-missing-response-gaussian.R | 52 |
| test-prior-convergence-contract.R | 65 |
| test-codex-fit-gradient-error-1452.R | 23 |
| test-hessian-step-scale.R | 23 |
| test-summary-nonconverged.R | 21 |
| test-convergence-honesty-1857-1875.R | 61 |
| test-control.R | 179 |
| test-rescale-response-1751.R | 219 |
| test-newton-polish-guard.R | 11 |

The `sd_phylo()` deprecation warning and the warning about using the log likelihood of a fit that stopped early both reproduced on `58d51ecda`. The five short-stop assertions failed there as expected. The first repair included a fit that retained a missing response. The extra regression caught that case. Independent review passed the revised guard.

See [the after-task report](../after-task/2026-12-31-gradient-skipped-se.md) for exclusions and timing.

The C17 compatibility runner completed 12 fits on main `58d51ecda` and 12 on `d33daed7e`. Only the source revision differed in the raw records. All three summaries matched exactly with the default tolerance of zero. The 92 ledger tests passed. The file list in the receipt shows the runner parking the previous output while it writes the new results.
