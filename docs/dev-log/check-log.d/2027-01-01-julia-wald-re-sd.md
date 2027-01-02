# 2027-01-01: Wald random-effect SD and correlation rows in `confint.drmTMB_julia()`

Goal: make `confint.drmTMB_julia(method = "wald")` emit ordinary random-effect SD rows (`sd:mu:(1 | g)`, `sd:sigma:(1 | g)`) and correlated Gaussian random-slope SD and correlation rows (`sd:mu:(1 + x | g):(Intercept)`, `sd:mu:(1 + x | g):x`, `cor:mu:cor((Intercept),x | g)`) matching native `confint.drmTMB()` names, scales, working-scale delta-method construction, and boundary flags (clears Wald `PARAM_COVERAGE_DIFF` on actions 7 and 8). Refs #544, Refs #1142.

Base: `origin/main` `4cee9cc26` (local branch `antigravity/julia-wald-re-sd-0101`, local commit only, not pushed).

Where: Totoro, 1 core (`OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, `MKL_NUM_THREADS=1`, `JULIA_NUM_THREADS=1`), R 4.6.1, Julia 1.10.12 pinned via `JULIA_HOME` / `DRM_JL_JULIA_HOME` with `LD_PRELOAD` `libunwind.so.8`, per-lane library (`R_LIBS=~/grokbot-lanes/drm-local-7-0101/rlib:$HOME/R/lib`, `drmTMB 0.9.0`, `drmtmb_code_hash` `dcd889aab9cd8c433d67c87c56767c7d872f2e343f17bc9aef999d4ed23b980c`) and per-lane Julia depot against `DRModels.jl` `18e57be0a`.

TDD evidence: `tests/testthat/test-julia-wald-re-sd.R` was written before editing `R/julia-bridge.R` and `R/profile.R`. The red run on Totoro before the implementation failed all 31 offline assertions (0 pass, 29 fail, 2 error, 1 live skip): `confint(fit, method = "wald")` omitted `sd:mu:(1 | g)`, `sd:mu:(1 + x | g):(Intercept)`, `sd:mu:(1 + x | g):x`, and `cor:mu:cor((Intercept),x | g)` and rejected explicit selection of those targets.

Green and targeted regression runs on Totoro (`pkgload::load_all(..., compile = FALSE)` with verified prebuilt `drmTMB.so`, `NOT_CRAN=true`, `DRMTMB_JULIA_TESTS=true`):

- `test-julia-wald-re-sd.R`: 79 pass, 0 fail, 0 err, 0 skip (74.7 s; offline synthetic ML/REML/random-slope/boundary/sigma/phylo-scope checks plus live Gaussian `(1 | g)` ML, `(1 | g)` REML, and `(1 + x | g)` ML parity against native TMB within `1e-5`).
- `test-julia-bridge.R`: 158 pass, 0 fail, 0 err, 0 skip (7.1 s).
- `test-julia-biv-inference.R`: 57 pass, 0 fail, 0 err, 0 skip (16.5 s).
- `test-julia-conditional-components.R`: 49 pass, 0 fail, 0 err, 0 skip (13.5 s).
- `test-julia-family-cumulative_logit.R`: 145 pass, 0 fail, 0 err, 0 skip (48.7 s).
- `test-julia-inference.R`: 175 pass, 0 fail, 0 err, 0 skip (231.6 s; confirms Poisson `phylo(1 | species)` Wald scope unchanged).
- Offline regression suite (`DRM_JL_PATH` unset): `test-julia-binomial-sd.R` (44 pass, 0 fail, 5 live skips; confirms Bernoulli q2 correlation Wald refusal unchanged), `test-julia-gate-vs-engine.R` (166 pass, 0 fail), `test-julia-registry-vs-comparison.R` (3 pass, 0 fail, 1 empty-test skip).
- Repo guards (Mac Studio): `tools/write-env-skip-census.R --check` (2272 skip call sites, OK), `tools/run-source-tree-tests.R --check` (53 files, OK), `tools/capability_ledger.py --check` (31 generated outputs, OK), `tools/capability_ledger.py --check-c14-receipt-equivalence` (C17 PASS).

Not run: full package test suite, `R CMD check`, Windows, macOS.
