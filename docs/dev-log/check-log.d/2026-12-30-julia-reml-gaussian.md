# 2026-12-30: more Gaussian REML models through engine = "julia"

- Goal: the same restricted optimum from both engines for the newly opened models.
- Builds: drmTMB `4896e2e06` plus test edits; DRModels.jl PR 2171 (`785376a98`) merged with main `a8ff05575`; Totoro, R 4.6.1.
- Offline: 201 bridge test files without Julia, 4,941 checks, 0 failures.
- Live, through a file hand-over: `reml-structured`, `reml-phylo-mean`, `biv-q2-reml`, `reml-biv-residual`, `bridge`, and the
  `b20` and `b32` bridge files pass.
- Live, not passing here: `sigma-phylo-reml` starts its own R process, which crashes on Totoro when it loads Julia.
  `reml-uncited` stops at line 229, where the `engine = "tmb"` fit reports optimiser code 1; this branch does not touch that engine, and the same failure is on record for main (29 December).
- Not run: live tests with Julia inside the R process, `R CMD check`, Windows, macOS.
