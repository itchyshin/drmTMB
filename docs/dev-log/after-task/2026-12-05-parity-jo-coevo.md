# Two-trait coevolution parity

## 1. Goal

Give maintainers two checks for the q = 2 subset of DRModels.jl's coevolution exports.

## 2. Implemented

The R test checks bivariate Gaussian ML with a phylogenetic block on the two means and residual correlation fixed at zero. A second test reconstructs six response covariances from the R tree precision and the simulator's generating parameters.

## 3a. Decisions and Rejected Alternatives

The fixture uses 32 tips, four observations per tip, a non-unit tree height of 2.5 and seed 20261203. A nonsingular fit on this tree tests the scale conversion. The scorecard q = 2 fit estimates residual correlation, so the matched test uses the internal TMB parameter map to hold it at zero.

## 4. Files Touched

Added `tests/testthat/test-parity-jo-coevo.R`, three `*jo-coevo-q2*` fixtures under `tests/testthat/fixtures/drmjl-parity/`, `tools/drmjl-parity/make-reference-jo-coevo.jl`, this report and the adjacent check-log shard.

## 5. Checks Run

R 4.6.0 installed drmTMB 0.9.0 from `8d950ba76` into an isolated library. Installed-package tests for `parity-jo-coevo` (31), `optimizer-contract` (200) and `corpairs` (116) passed with zero failures, warnings or skips. Julia 1.12.6 on Totoro regenerated all three fixture files byte for byte at DRModels.jl `45c69da2da2190913d841ac37da3d7a3a238399e`.

## 6. Tests of the Tests

In scratch copies, reversing the fitted phylogenetic covariance failed its assertion. Dropping tree-height conversion failed all five simulator assertions with nonzero expected covariance.

## 7a. Issue Ledger

[drmTMB #2027](https://github.com/itchyshin/drmTMB/issues/2027) records the constrained-fit diagnostic and the marginal simulation refusal. [DRModels.jl #1689](https://github.com/itchyshin/DRModels.jl/pull/1689) is the source of the scorecard tolerances.

## 8. Consistency Audit

Checked fitting, extraction and simulation with `rg -n 'drm_coevolution_sigma_a|fit_coevolution|simulate_coevolution|drm_structured_mu_marginal_unsupported' R/coevolution-accessors.R R/methods.R tests/testthat/test-parity-jo-coevo.R`. The tests add no formula grammar, model option or documentation surface. NEWS and pkgdown were outside this tests-only slice.

## 9. What Did Not Go Smoothly

The earlier install stopped at disk exhaustion. It left an empty compiler temporary file and a stale lock directory. The resumed install completed after the lock was archived outside the worktree.

## 10. Known Residuals

The internal map yields optimizer code 0, a positive-definite Hessian and a Newton step of 4.66e-10 SE units. R reports `degenerate` because it includes the fixed rho12 coefficient with NA variance in `vcov()`. R's marginal simulator refuses this correlated phylogenetic block. The full package suite and R CMD check were outside the local checks run.

## 11. Team Learning

Match residual covariance and tree scale before comparing a phylogenetic fit. An exact covariance check can separate the simulator's target from its random draws.

Memory receipt: used the drmTMB route manifest and source-pinned evidence guidance to restrict claims to the regenerated fixture. Golden Set: outside this tests-only slice.

## 12. Cross-Product Coverage

The fixture covers two Gaussian mean axes on one ultrametric tree, point estimates, ML log-likelihood and deterministic simulator covariance. It does NOT cover the general-q API, other response dimensions, interval parity, cross-RNG draws or marginal simulation in R.
