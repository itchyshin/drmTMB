# GOAL — measure the coverage of drmTMB's most-used, least-measured interval routes

**IMMUTABLE for this run.** Re-read this file at the top of EVERY arc, before anything else.

## Definition of done
- [ ] Route-level gap ranking (Wald / profile / bootstrap / rho12 / SD components / REML vs ML / bivariate) with current evidence, top 3-5 gaps ranked by user impact.
- [ ] ADEMP campaign plan in docs/dev-log/ with seeds per cell (>=500), bootstrap B >= 200, pass bands fixed before the run, Totoro time estimate.
- [ ] Pilot run on Totoro (<1 h, <=50 cores, only when the account is under 250 cores; D-380 + Shinichi 2026-12-23 slow-down).
- [ ] STOP: report ranking, pilot numbers, full-run estimate. Full run only after Shinichi's yes (D-287).
- [ ] After yes: full run, Monte Carlo SE summary, after-task report, draft PR. No claim promotion without the D-43 gate.

## Invariants (never violate, even to finish faster)
- Never push, merge, or publish — those are HUMAN GATES. Land work on this branch only.
- Verification means reading the LOG and inspecting the ARTEFACT, never the exit code.
- A narrow or negative search is not proof. "No X exists" usually means the query missed X.
- Destructive or irreversible ⇒ STOP and surface, even if it feels urgent.
- Query the second brain first (`search_notes` with `project: "shinichi-brain"` first; add `search_all_projects: true` for other repos' docs; name no other project). In a code repo also run `python3 ~/shinichi-brain/tools/route.py <repo>` and read the LOAD-FIRST block. This worktree is one branch, not the memory.

## Pre-authorisation (copied from approved ultra-plan)
- Routine scoped edits, local commands, tests, builds, checkpoints, local commits, and listed checks: CONTINUE.
- Optional remote authority: push branch claude/lane-coverage-gaps and open a DRAFT PR only after the full run is approved and finished; never merge or release.
- Must stop: merge/release/public message or claim; credentials/security changes; destructive work outside this worktree; new compute/cost beyond the estimate; scope-changing evidence.

## Git and GitHub transport
- Use this repository's existing `origin` SSH remote for all Git operations (`git fetch`, `pull`, and an explicitly authorised `push`). Do not change remotes or keys.
- Do not open a browser or run `gh auth login`, device login, or token setup. GitHub API work (Actions dispatch, PR creation/merge, issue/comment writes) is separate from SSH and needs explicit task authority plus an already-working API credential. If it is not already available, report the limitation; do not request or start a login as a workaround.

## Out of scope (the fence — do NOT drift here)
- Editing PRs #2080/#2081, the cran-readiness branch, or DRModels.jl. Promoting any ledger claim. Heavy compute on the Mac. Raw outputs stay on Totoro.
