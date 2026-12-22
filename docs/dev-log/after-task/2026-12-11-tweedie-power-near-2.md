# After Task: Tweedie power near 2

Reader: an applied user of `?tweedie`, and the next person reviewing issue #1997.

## Goal

Document that a Tweedie power `nu` near 2 is slow and often `"degenerate"`, and say what to try next. Do not change the likelihood, a default, or a convergence rule.

## Implemented

`tweedie()` details now say that a power near 2 makes the likelihood slow and the fit often returns `convergence_status()` `"degenerate"` (about 20 to 90 seconds per fit in a stress grid). Keep the power `nu` nearer 1.5. When the response has no exact zeros, fit `Gamma(link = "log")`.

## Mathematical Contract

Unchanged. Location is `mu` on the log link, scale is public `sigma` with `phi = sigma^2`, and the power is `nu = 1 + plogis(eta_nu)` with `1 < nu < 2`. The note does not redefine `"degenerate"`.

## Files Changed

- `R/family.R`
- `man/tweedie.Rd`
- `docs/dev-log/check-log.d/2026-12-11-tweedie-power-near-2.md`
- this report

## Checks Run

Recorded in the check-log shard. `tools::checkRd()` reported 0 problems. pkgdown wrote `reference/index.html` and `reference/tweedie.html`. `git diff --check` passed. The full-site public-surface script failed because the site build was reference-only; the tweedie page itself contains the note and no internal process wording.

## Tests Of The Tests

No test was added or changed. The doc checks exercise the new Rd text. They do not refit a Tweedie model.

## Consistency Audit

```sh
rg "near 2" README.md docs/design docs/dev-log/known-limitations.md NEWS.md vignettes R/family.R man/tweedie.Rd
rg "1 < nu < 2" docs/design vignettes
```

`near 2` hits only the new paragraph in `R/family.R` and `man/tweedie.Rd`. Design notes, `vignettes/distribution-families.Rmd`, and `vignettes/formula-grammar.Rmd` still state the contract `1 < nu < 2`. `vignettes/distribution-families.Rmd` also says keep `nu ~ 1`, which is the intercept-only formula, not a request to set the power near 1. This slice does not edit those files. `README.md`, `NEWS.md`, `docs/dev-log/known-limitations.md`, `docs/design/01-formula-grammar.md`, and `_pkgdown.yml` were left unchanged because the fitted behaviour did not change.

## GitHub Issue Maintenance

#1997 stays open. This lane does not comment on issues. The pull request title uses `refs #1997`. No duplicate issue was opened. Open drmTMB pull requests that mention Tweedie (#1933, #1907, #1762, #1832) do not document this note.

## What Did Not Go Smoothly

`graft` is not installed on this VM, so the `tweedie()` block was read directly in `R/family.R`. A first `roxygen2::roxygenize()` call used an empty load environment, which dropped topic names and deleted Rd files in the working tree. Those files were restored with `git checkout -- man` before any commit. The successful regeneration wrote Rd output to a temporary directory and copied only `man/tweedie.Rd`.

## Team Learning

Generate roxygen into a temporary `base_path` when the goal is one Rd file. An empty `load_code` environment makes roxygen delete topics it can no longer name.

## Known Limitations

The timing and `"degenerate"` frequency are the stress-grid observation recorded in #1997, not a new convergence rule and not a fresh refit on this VM. The family vignette does not yet carry the same practical note. #1994 (`check_drm()` slow near power 1.5, an upstream `tweedie::ptweedie` problem) and #1998/#1999 (convergence-rule decisions) stay out of scope.

## Next Actions

A later docs slice can add the same practical note to `vignettes/distribution-families.Rmd` if readers meet the cost there before they open `?tweedie`. Do not change the convergence rule in that slice.
