# Tweedie power near 2: help note

## Goal

Tell an applied reader, in `?tweedie`, that a Tweedie power `nu` near 2 makes the likelihood slow and the fit often returns `convergence_status()` `"degenerate"`. Issue #1997. No likelihood, default, or convergence-rule change.

## What changed

- `R/family.R`: one details paragraph on `tweedie()`.
- `man/tweedie.Rd`: the same paragraph, regenerated with roxygen2 8.0.0 (`DESCRIPTION` field `Config/roxygen2/version`).

The paragraph says a power near 2 took about 20 to 90 seconds per fit in a stress grid and often returned `"degenerate"`. It tells the reader to keep the power `nu` nearer 1.5, or, when the response has no exact zeros, to fit `Gamma(link = "log")`.

## Commands and results

Base: `8d950ba76517d6edf189fdf96404626fcf546e21` (`origin/main`). R 4.3.3. roxygen2 8.0.0. pkgdown 2.2.1. pandoc 3.1.3. `OPENBLAS_NUM_THREADS=1` and `OMP_NUM_THREADS=1`. No fit, so `TMB::openmp(1)` was not called. Julia was not used.

- `tools::checkRd("man/tweedie.Rd")`: 0 problems.
- `tools::Rd2HTML("man/tweedie.Rd")`: HTML contains the new note.
- `pkgdown::build_reference_index(".")`: wrote `pkgdown-site/reference/index.html`.
- `pkgdown::build_reference(".", topics = "tweedie", preview = FALSE, examples = FALSE, run_dont_run = FALSE)`: wrote `pkgdown-site/reference/tweedie.html` (13990 bytes). The rendered details include the note and link `convergence_status()` to its reference page. Examples were not run because this VM has no compiled drmTMB.
- `Rscript tools/check-pkgdown-public-surface.R pkgdown-site`: exit 1. The script requires a full site (`index.html`, `articles/drmTMB.html`, `articles/capability-and-limits.html`). This run built the reference topic only. The tweedie page text has no issue id, `docs/dev-log` path, or lane wording.
- `git diff --check`: pass.
- A full rd roclet into a temporary tree, with markdown loaded from `DESCRIPTION`, changed three Rd files. Only `man/tweedie.Rd` was copied. `man/associate_pairs.Rd` gained a duplicated `\method{update}{drm_pair_association}` usage line, and `man/convergence_status.Rd` changed `\code` to `\verb` on an existing gradient expression. Those two files were left as on `main`.

`spelling::spell_check_files("man/tweedie.Rd", lang = "en_GB")` against `inst/WORDLIST` still flags the pre-existing word `Poisson` at line 13. The new lines 28–31 add no unknown word.

## Claim boundary

This records an observed cost from the stress grid named in #1997. It does not change how `convergence_status()` is computed, and it does not change the contract `1 < nu < 2`. The vignette formula `nu ~ 1` is intercept-only `nu`; this note is about the power value, nearer 1.5. No scorecard numeric row was refit. DRModels.jl PR #1689, branch `claude/parity-scorecard-1202` at `3d0b9bf53282db4a3b59e81c6c061d69be0493aa`, has no `tweedie_docs` row. Existing Tweedie rows in `docs/dev-log/parity-scorecard/scorecard-2026-12-03.csv` stay `PASS` and were not rerun.
