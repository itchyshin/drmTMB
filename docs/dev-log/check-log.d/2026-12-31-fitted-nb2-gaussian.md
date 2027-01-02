## Gaussian row counts and the zero-mean count limit

A fitted Gaussian distribution should pair each value with the intended row. A vanishing fitted mean should give a usable positive-count distribution.

On Totoro, 683 assertions across eight files passed with no skips or warnings. The examples include a geometric distribution, a zero mean, a grid of probabilities and a hurdle with a probability of one. The table lists the results of `testthat::test_file()` after `pkgload::load_all(compile = FALSE)` with the native library built from the same C++ sources on main at `58d51ecda`.

| Test file | Passed | Warnings |
| --- | ---: | ---: |
| `test-w31-family-dpq-parity.R` | 59 | 0 |
| `test-family-dpq.R` | 28 | 0 |
| `test-family-dpq-batchA.R` | 131 | 0 |
| `test-family-dpq-batchB.R` | 68 | 0 |
| `test-family-dpq-batchC.R` | 151 | 0 |
| `test-family-dpq-batchD.R` | 95 | 0 |
| `test-cov-1125x4-family-dpq.R` | 11 | 0 |
| `test-truncated-poisson-hurdle.R` | 140 | 0 |

The test run covers Gaussian row checks and the count distribution functions in R. It does NOT cover the Julia engine, new likelihoods or a refit of the comparison studies. Full package checks run separately.
