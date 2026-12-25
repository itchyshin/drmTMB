# 2026-12-25 — default predictor-scale Wald SEs (refs #1737)

- **Branch:** `cursor/issue-1737-predictor-scaling-se-1225`
- **Base:** `origin/main` at `99bb72f65`
- **Claim:** default `drmTMB()` maps Wald SEs back to the user's location-predictor units when a `mu` column is poorly scaled, and the inflated-SE status rule reads those SEs on the conditioned design.
- **Before:** issue reproducer on `origin/main` matched the report (binomial `x * 1e4` SE `1.12225e-05` under `converged`; `x + 1000` `degenerate` with `SE=NA`).
- **After:** the same reproducer returned expected SEs and `converged` for binomial, nb2, beta, poisson, and gamma.
- **Tests:** `test-predictor-scaling-1737.R` 96 pass; `test-predictor-affine-se-1737.R` 51 pass; `test-convergence-status-twin.R` 141 pass. `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `TMB::openmp(1)`.
- **Unchanged:** `condition_mu_fe` default remains `FALSE`. `NEWS.md`, `AGENTS.md`, `.github/`, and `docs/dev-log/check-log.md` were not edited.
