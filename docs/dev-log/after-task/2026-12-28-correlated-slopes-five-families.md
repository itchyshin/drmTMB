# After-task: correlated `(1 + x | id)` blocks for five more families

## Task goal

Bring the model types that existed only in an old uncommitted checkout to current main.

## Files created or changed

- `src/drmTMB.cpp`: conditional slope effect and correlation reports in model types 3, 5, 10, 14 and 15.
- `R/drmTMB.R`, `R/mspl-estimator.R`: validators, one shared context check, data assembly, correlation extraction.
- Tests: `test-correlated-slope-sd-families.R` and `test-same-group-slope-sd-regression.R` are new; 14 older files had expectations of the former refusals.
- Docs: design 01, 02, 18 and 257, `known-limitations.md`, `README.md`, `vignettes/formula-grammar.Rmd`, `news/correlated-slopes-five-families.md`.
- A renewed C17 receipt.

## Checks run

See `docs/dev-log/check-log.d/2026-12-28-correlated-slopes-five-families.md` for outcomes.

## Consistency audit

Every per-family list in `R/` that names lognormal was read. `split_tmb_corpars()` was the only one that needed a change; the others either name the five families already or concern other features. Error hints that called these blocks planned were reworded.

## Tests of the tests

The likelihood comparison is checked against two wrong models (correlation dropped, sign flipped). The recovery test failed before the extraction fix, and the likelihood test crashed before the data fix.

## What did not go smoothly

The first automated edit matched a similar passage in another family and deleted a large part of `R/drmTMB.R`. The size of the diff showed it before anything was compiled or committed, and the file was rebuilt from main.

## Team learning

After a scripted edit to `R/drmTMB.R`, read the deletion count first: the family builders share long identical passages.

## Design-doc updates

Design 257 has a Wave 4 section with the equations and the refusal matrix.

## pkgdown and documentation updates

No exported function, argument or help page changed, so no Rd file changed. The formula-grammar article was edited but not rendered.

## GitHub issue maintenance

No issue was opened or closed.

## Known limitations and next actions

- Point estimates only. Intervals can be computed, but their coverage was not studied.
- No capability-ledger cells were added; that is the maintainer's decision.
- Still refused: labels, more than one slope, a second random or structured effect, REML, missing responses, `engine = "julia"`, and the same block for Tweedie, skew-normal, cumulative-logit and truncated NB2.
