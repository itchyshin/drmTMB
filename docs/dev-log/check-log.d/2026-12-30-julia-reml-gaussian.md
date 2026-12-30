# 2026-12-30: more Gaussian REML models through engine = "julia"

- Goal: the same restricted optimum from both engines for the newly opened models.
- Builds: drmTMB `4896e2e06` plus test edits; DRModels.jl PR 2171 (`785376a98`) merged with main `a8ff05575`; Totoro, R 4.6.1.
- Offline: 201 bridge test files without Julia, 4,941 checks, 0 failures.
- Live, through a file hand-over: `reml-structured`, `reml-phylo-mean`, `biv-q2-reml`, `reml-biv-residual`, `bridge`, and the
  `b20` and `b32` bridge files pass.
- Live, not passing here: `sigma-phylo-reml` starts its own R process, which crashes on Totoro when it loads Julia.
  `reml-uncited` stops at line 229, where the `engine = "tmb"` fit reports optimiser code 1; this branch does not touch that engine, and the same failure is on record for main (29 December).

## Second round, same day (`782e8e296`: version check added, main `3b6cc1bd9` merged)

- Version check: the Gaussian phylogenetic SD is rescaled for DRModels.jl before 0.8.0 and left alone from 0.8.0 on.
  Tested with a made-up `Project.toml` for each case, not with a live fit on an old DRModels.jl.
- `R CMD check` (`a9c52ed0d`, before main was merged): Status OK. Vignettes were skipped, and tests were run on their own.
- All 1,234 test files without Julia (`a9c52ed0d`): three had failures. `phase18-structured-workflow-registry` and
  `reml-phylo-location` fail in the same way at the merge base `46fb26cb0`. `newton-polish-guard` has a time limit, and passes
  when it is run alone.
- Live, with Julia 1.10.14 inside the R process: 196 files, 11,246 checks. 22 files have failures. The same 22 files on
  unchanged main (drmTMB `3b6cc1bd9`, DRModels.jl `fabc5cb01`) give the same 60 distinct failure messages.
  All the REML files listed above pass, except `reml-uncited` and `sigma-phylo-reml`, which fail as on main.
- What made Julia load inside R on Totoro: `LD_PRELOAD` set to the `libunwind.so.8` that comes with Julia 1.10.14.
- Not run: Windows, macOS.
