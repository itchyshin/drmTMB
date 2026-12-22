# Team Improvements

This log records improvements to the agent team's own operating process. Use it
when a task exposes a better way for Ada, Boole, Gauss, Noether, Darwin,
Florence, Fisher, Pat, Jason, Curie, Emmy, Grace, or Rose to work.

This file is for process improvements, not package feature requests. Product
or statistical-design changes still belong in roadmap files, design docs,
issues, or pull requests.

## 2026-07-15 - Verify Remote Package Identity Before Compute

- Improvement implemented: every Totoro or DRAC smoke and campaign must set an
  absolute package-library path through `R_LIBS`, then print and verify
  `packageVersion("drmTMB")` before fitting. `R_LIBS_USER` alone is not accepted
  as proof because host startup configuration can override it.
- Improvement implemented: a smoke that resolves the wrong installed package
  is discarded before campaign-result inspection; the corrected command and
  package identity are retained with the evidence.
- Trigger: the first Arc 1b-S2R Totoro smoke resolved the server's old default
  `drmTMB_0.1.4`. The corrected absolute-library smoke loaded `0.6.0.9000` and
  the full 2,400-fit campaign used that same isolated library.

## 2026-07-14 - Design-Conditioned Recovery Gates

- Improvement implemented: recovery plans for structured fixed effects now
  predeclare a design-conditioned oracle or comparator when the sampling
  geometry can make absolute truth-centred RMSE a misleading gate.
- Improvement implemented: a failed primary gate remains immutable. A later
  addendum must be separately predeclared, hashed, and reported; it may supply
  new evidence but must not rewrite the original verdict.
- Trigger: Arc 3a's balanced-tree phylogenetic routes held under a universal
  absolute intercept-RMSE threshold even though a fresh exact GLS oracle and
  structured-field projection showed near-one estimator/oracle ratios and
  near-perfect field agreement. The separate 2,400-fit addendum resolved the
  design-geometry question without erasing the primary 6,000-fit HOLD.

## 2026-06-23 - DRAC Compute Resource Gate

- Improvement implemented: DRAC and other shared compute resources should be
  used only when local or `totoro` pilots are insufficient for the current
  evidence gate. A passing plan is not enough to dispatch a large grid.
- Improvement implemented: the standing team covers the core checks but not
  full cluster operations as a named specialty. Ada integrates the decision,
  Curie owns simulation design and shard balance, Fisher owns MCSE and
  inferential adequacy, Grace owns reproducibility and file isolation, and Rose
  blocks overclaiming. Scheduler details, module systems, quotas, storage
  cleanup, and fair-use rules need either explicit user confirmation or a
  dedicated cluster-ops reviewer before DRAC dispatch.
- Improvement implemented: every DRAC plan should have three gates: a local or
  `totoro` pilot, a two-shard rehearsal with private outputs and aggregation,
  and only then a full job-array or worker dispatch.
- Trigger: the r57 q4 derived-correlation shard plan made DRAC execution
  technically possible, but the user correctly flagged that shared compute
  should not be used unless the evidence value justifies it.

## 2026-05-30 - Deprecated Alias Drift Guard

- Improvement implemented: prose review now treats `meta_V(V = V)` as the
  stable public term and `meta_known_V(V = V)` only as a deprecated
  compatibility alias.
- Improvement implemented: when a status table says a known-`V` route is
  stable, Rose and Fisher should check whether the claim is about fitting,
  fixed-effect intervals, residual heterogeneity intervals, or all three.
- Trigger: a pkgdown consistency pass found the local prose-review skill still
  naming `meta_known_V(V = V)` as stable, and older status prose described
  known-`V` interval routes without calling out the current
  `meta_V(V = V) + sigma ~ moderator` `pdHess = FALSE` caveat.

## 2026-05-30 - Rendered Pkgdown Mirror Guard

- Improvement implemented: when an audit cites stale generated pkgdown pages,
  Grace should rebuild both the release mirror (`pkgdown-site/`) and any local
  development mirror (`pkgdown-site/dev/`) before closeout.
- Improvement implemented: rendered-page scans should treat "usual interval
  routes only when Hessian diagnostics are clean" as current wording, while
  flagging the older unqualified "usual interval routes" phrase.
- Trigger: after the source docs were corrected, the release mirror rebuilt
  cleanly but the local `pkgdown-site/dev/articles/` mirror still contained
  stale `model-map` and `phylogenetic-models` text until it was explicitly
  rebuilt with `override = list(destination = "pkgdown-site/dev")`.

## 2026-05-29 - Placeholder CSV Artifact Audits

- Improvement implemented: artifact row-count audits should use safe readers
  that treat empty or placeholder CSV files as zero-row artifacts instead of
  letting `read.csv()` abort the whole audit.
- Improvement implemented: after a workflow dispatch disables a costly
  interval path, Grace should expect coverage or interval files to exist as
  placeholders and should report them as intentionally empty or
  `not_requested`.
- Trigger: the 10-replicate `count_structured_q1` pilot audit produced a
  3-byte `count-structured-q1-profile-coverage.csv` placeholder because
  profile intervals were not requested. The first combined audit printed the
  boundary-gate result, then failed during naive row counting.

## 2026-05-29 - Workflow Dispatch Input Check

- Improvement implemented: before manual GitHub Actions dispatches, Grace
  should read the workflow's `workflow_dispatch.inputs` block and pass only
  those inputs to `gh workflow run`.
- Improvement implemented: runner-only arguments such as `notes`,
  `profile_level`, and `require_complete` should not be assumed to exist as
  workflow inputs unless the workflow exposes them explicitly.
- Trigger: the first `count_structured_q1` smoke-audit dispatch failed with
  HTTP 422 because it mixed `sim_run_actions_cell.R` runner arguments with the
  workflow-dispatch input surface.

## 2026-05-28 - Single-Lane Duplicated Team

- Improvement implemented: when two Phase 18 teams start causing repeated
  crash or handoff friction, prefer one active lane in one thread and duplicate
  reviewers inside that lane instead of opening a second branch or thread.
- Improvement implemented: Ada still integrates serially, while Curie, Fisher,
  Grace, Rose, Boole, Gauss, and Noether can split bounded checks inside the
  same lane: DGP/test fixtures, estimands, validation, ledgers, syntax, scale
  math, and likelihood boundaries.
- Trigger: after the two-team Tweedie/skew-normal audit, the next safe job was
  one `tweedie_fixed_effect` artifact implementation. Keeping one branch and
  parallelizing reads, tests, and reviewer roles inside it reduced
  recoverability overhead.

## 2026-05-27 - Parallel Phase 18 Lane Protocol

- Improvement implemented: parallel distribution work should split lane-local
  construction from serial claim integration. Two teams may build independent
  DGP, summariser, smoke-runner, grid-writer, test, design-note, and after-task
  payloads on separate branches, but Ada, Grace, and Rose should merge global
  status files one lane at a time.
- Improvement implemented: shared helper, formula-grammar, likelihood,
  exported-API, and broad README/ROADMAP/pkgdown status changes stay serial
  unless a separate design decision splits them first.
- Improvement implemented: each parallel lane must state its fitted route,
  unsupported neighbours, lane-local files, integration files, focused tests,
  malformed-neighbour tests, and first-wave or Actions artifacts before review.
- Trigger: the profile-plot and zero-truncated NB2 artifact PR queue showed
  that code can move quickly in parallel, but the accuracy gain comes from a
  strict integration gate after each branch refresh.

## 2026-05-26 - First-Wave Surface Wiring Checklist

- Improvement implemented: when a new Phase 18 first-wave surface is added,
  Curie and Grace should check all four wiring points together: the per-surface
  source list, `phase18_run_first_wave_summary_smoke()`, the
  `phase18_first_wave_parallel_summary()` signature/row list, and the
  first-wave smoke-runner expected surface and row counts.
- Improvement implemented: a failed first-wave summary test showed that adding
  a grid output without updating the parallel summary connector is easy to
  miss. Future first-wave lanes should run the first-wave smoke-runner test
  before ledger closeout, not only the new per-surface tests.

## 2026-05-16 - Portable Agent Operating Kit

- Improvement implemented: added this team-improvement log so process lessons
  have one durable home instead of being scattered only through after-task
  reports.
- Improvement implemented: added a `Team Improvement Loop` rule to `AGENTS.md`
  and to the portable `AGENTS.md` template.
- Improvement implemented: generalized the `tmb-likelihood-review` idea into a
  portable `model-implementation-review` skill so sibling projects that are not
  TMB-based still have a numerical and implementation review lane.
- Improvement implemented: added a memory policy to the portable kit so agents
  treat repository files as authoritative and verify drift-prone facts.
- Pilot needed: install the kit in a sibling project, preferably `gllvmTMB`,
  and revise the templates after first-use friction.

## 2026-05-17 - Start-Of-Task Role Status

- Improvement implemented: every substantial `drmTMB` task should start with a
  short "who is working right now" update. The default visible roles are Ada,
  Pat, Fisher, Grace, and Rose; add Boole, Gauss, Noether, Darwin, Jason,
  Florence, Curie, or Emmy when the task touches their lane.
- Improvement implemented: if no spawned subagents are currently running, say
  so explicitly instead of letting the named perspectives sound like hidden
  background processes.
- Improvement implemented: meaningful after-task reports should preserve the
  same role perspective so the user can see who steered orchestration,
  usability, inference, reproducibility, and consistency.

## 2026-05-18 - Florence And Memory OS Guardrails

- Improvement implemented: Florence is now the standing scientific figure
  editor for visualization work. Add her whenever a slice touches plots,
  confidence bands, simulation figures, figure galleries, visual diagnostics, or
  publication-ready ggplot examples.
- Improvement implemented: the visualization grammar now has a Florence figure
  gate. A plot should show the fitted parameter, reporting scale, interval
  provenance, raw-data or diagnostic context, and accessibility choices before it
  is treated as reader-facing.
- Improvement implemented: the user-provided Memory OS PDF and starter pack
  informed a conservative memory rule for this project: durable decisions belong
  in `AGENTS.md`, design docs, check logs, after-task reports, or explicit memory
  notes with source, date, status, and confidence. Conversation alone is not a
  reliable project memory.
- Boundary: do not install Hermes, MemSearch hooks, or a new agent framework
  inside `drmTMB` without a separate design decision. Adopt the useful
  store-recall-audit habit first; keep repository files authoritative.

## 2026-05-18 - Reader-Facing Page Names And Sibling-Learning Checks

- Improvement implemented: public pkgdown article titles and navbar labels
  should be reader-facing first. Internal labels such as "Phase 18" or "Slice
  258" can appear in developer notes or provenance text, but they should not be
  the main route to a tutorial, gallery, or analysis workflow.
- Improvement implemented: distinguish a general figure gallery from a
  specialised simulation diagnostics report. The general gallery should show
  model interpretation, confidence bands, fitted correlation displays,
  variance/SD surfaces, and simulation operating-characteristic figures across
  continuous, proportion, count, bivariate, and structured-dependence examples
  as those surfaces become ready.
- Improvement implemented: Ada and Jason should periodically compare sibling
  packages and project reports for reusable lessons, while Rose records only
  the lessons that change `drmTMB` process, documentation, validation, or user
  routing. These checks should be occasional and scoped, not a distraction from
  the active slice.

## 2026-05-20 - Shared Figure Judgment Gate

- Improvement implemented: poor figures are now treated as a shared team
  failure mode rather than Florence's fault alone. Florence owns the final
  scientific-figure standard, but Fisher must check uncertainty and data grain,
  Pat must check reader interpretation, Rose must check repeated overclaims,
  Grace must require rendered per-figure evidence, Darwin must keep the
  biological question visible, and Boole/Noether must catch syntax or estimand
  labels that make planned features look fitted.
- Improvement implemented: added the project-local `figure-visual-audit` skill
  for rendered one-by-one figure review. Contact sheets may guide navigation,
  but they no longer count as sufficient evidence by themselves.
- Improvement implemented: the visualization grammar now states the positive
  standard as well as the error-prevention gate. Beautiful scientific figures
  should help users understand `drmTMB` models and help the package team catch
  failed intervals, missing support, incoherent labels, and wrong assumptions.
- Improvement implemented: rendered contact sheets are navigation aids only.
  A figure is not "checked" until at least one rendered output for that figure
  has been inspected for alignment, missing uncertainty, raw or replicate grain,
  label honesty, and whether it teaches the fitted model result.
- Improvement implemented: once a figure grammar is stable, every substantive
  worked example should include a model-output figure, not just a printed
  table. The display should name the estimand, reporting scale, uncertainty
  source, and whether it is raw data, fitted prediction, simulation replicate
  grain, Wald confidence, profile likelihood, bootstrap, or a support boundary.

## 2026-05-21 - First-Slice Claim Hygiene

- Improvement implemented: when a planned surface becomes a narrow first slice,
  Rose should search for both old false negatives and new false positives. The
  docs must stop saying "not fitted anywhere" while still preventing the
  opposite mistake: implying neighbouring families, dependence layers, slopes,
  or covariance blocks are also fitted.
- Improvement implemented: Fisher and Curie should name the evidence tier in
  the same paragraph as the fitted claim for new structural routes. A likelihood
  smoke test with extractors is useful, but it is not recovery or coverage
  evidence until an ADEMP sheet and grid artifacts exist.
- Improvement implemented: live-deploy figure review must still inspect
  individual rendered PNGs after `pkgdown` deploys. A local render or contact
  sheet can miss clipped subtitles, captions hanging off the image, or labels
  that become cramped at the deployed size; those are release-facing failures,
  not cosmetic trivia.

## 2026-05-21 - Planned-Only Snapshot Retirement

- Improvement implemented: when a planned structured-effect path becomes a
  fitted path, tests that existed only to snapshot the old unsupported error
  should be retired or converted to direct malformed-input assertions. Keeping
  the old snapshot shape creates false friction and can preserve stale
  user-facing wording after the feature is real.
- Improvement implemented: Rose should pair each feature-promotion slice with
  a stale-claim scan over NEWS, design docs, vignettes, R docs, and tests for
  old planned-only phrases.
- Trigger: Slice 39 promoted phylo, animal, and `relmat()` one-slope Gaussian
  `mu` effects from parser/planned status to fitted status. The old
  animal/relmat unsupported-slope snapshots were no longer useful evidence.

## 2026-05-21 - Map Authority And Evidence Tiers

- Improvement implemented: public status pages now need distinct jobs.
  `model-map` helps users choose a fitted route, `implementation-map` states
  fitted-versus-planned boundaries, `source-map` points contributors to code and
  tests, the validation-debt register records evidence, and `ROADMAP.md`
  records sequence and future work.
- Improvement implemented: Ada and Rose should label fitted first slices with
  an evidence tier, such as formal small grid, smoke/artifact only,
  interval-heavy opt-in, diagnostic/failure ledger, or planned/blocked. This
  prevents a fitted route such as constant spatial q4 from looking like formal
  coverage evidence.
- Trigger: the implementation map had become useful but historically heavy,
  and the spatial q4 fitted slice exposed stale q2-gate wording in roadmap and
  validation ledgers.

## 2026-05-21 - Active HTML Figure Inventory

- Improvement implemented: rendered pkgdown figure audits should inventory the
  active `<img>` references in the rebuilt HTML before counting PNGs in the
  ignored figure directory. The directory can retain stale files from earlier
  chunk labels, which makes the figure count look larger than the page a reader
  actually sees.
- Improvement implemented: when a figure uses a shared plotting helper, Fisher
  and Noether should still check that the displayed aesthetics match the fitted
  formula. A legend can imply an unsupported model term even when the plotted
  intervals and estimates are numerically correct.
- Trigger: the `model-workflow` page initially appeared to have 18 rendered
  PNGs, but only five were active in the HTML. The old `sigma` panels also
  coloured duplicate habitat rows even though the model was `sigma ~
  temperature`.

## 2026-05-22 - Confidence Eye Default

- Improvement implemented: Confidence Eye plots are the default visual grammar
  for finite-interval displays that need more than a flat CI bar. The default
  is a pale finite confidence region plus a hollow point-estimate circle. It
  does not use filled points, outer outlines, center bars, or separate CI bars.
  Optional CI lines or caps are acceptable only for explicitly labelled
  print-accessibility, diagnostic, or reader-preference variants.
- Improvement implemented: Fisher should keep the statistical provenance
  explicit: Wald intervals use the model scale or response scale stated in the
  figure, correlations use a Fisher-z/`atanh` scale when finite bounds are
  transformed, and the display is not a Bayesian posterior density.
- Trigger: the first figure-gallery Confidence Eye pass showed that adding
  bars and outlines by default made the display less memorable than the
  user-facing idea needed. The later failed render with duplicated axis labels
  showed that figure code is not evidence; every changed figure needs direct
  rendered-image inspection before prose is rewritten.
- Trigger: the follow-up correction briefly chased the wrong figure chunk. For
  figure QA, the active target must be named by rendered image path, chunk name,
  and title before edits begin, so Ada, Boole, Noether, Fisher, Pat, Grace,
  Florence, and Rose are judging the same artifact.
- Trigger: a later rendered check was over-interpreted as banning row guides.
  For Confidence Eye defaults, Florence and Fisher should allow subtle row
  guides when they help row tracking, but reject dark lines that read like CI
  bars or compete with the pale confidence region.
- Trigger: an older tracked audit PNG still showed the rejected filled-point
  and CI-line hybrid after the live article figure had been repaired. Rendered
  audit artifacts are part of the project surface when they are shown to the
  user; refresh them or label them as rejected/before-state evidence.
- Trigger: reusing the same PNG path in the chat caused the app to show a
  cached old thumbnail. When a visual correction is the point of the task, use
  a fresh evidence filename for the final proof image.
- Trigger: `pkgdown-site/dev/articles/figure-gallery_files/` still contained
  an older rejected PNG after `pkgdown::build_article()` refreshed only the
  public `pkgdown-site/articles/` copy. Grace should check both rendered mirrors
  before visual evidence is shown from local site files.
- Trigger: the mixed coefficient/SD/correlation display still looked wrong
  after the pure correlation figure was fixed. Florence should reject faceted
  or strip-labelled Confidence Eye examples unless the facets solve a genuine
  reader problem; the default should start from the clean reference image.
- Trigger: later comparison against the reference image showed that the
  coefficient and SD examples still used fatter eye geometry than the accepted
  correlation display. Florence should treat eye half-height and hollow-point
  size as part of the visual contract, not incidental ggplot tuning.
- Trigger: the variance-component Confidence Eye was the closest accepted
  example and used a bottom axis that helped anchor the scale. Keep bottom-axis
  treatment consistent across the Confidence Eye row-display family unless a
  specific figure has a stronger reason to omit it.
- Trigger: the repair discussion exposed a broader failure mode: turning one
  good figure into a universal rule. Use case-by-case visual grammar. Raw-data
  figures, fitted model estimates, row-wise interval summaries, simulation
  summaries, and support-boundary strips need different geometry, but each
  family should keep consistent colours, labels, uncertainty provenance, and
  axis language.

## 2026-05-26 - Tutorial-Gate Roadmap Scan

- Improvement implemented: tutorial-gate stale scans should include
  `ROADMAP.md`, generated ROADMAP HTML, getting-started, model-map, source-map,
  worked-example inventory, NEWS, and the relevant tutorial article.
- Trigger: the zero-one beta reader follow-through initially synchronized the
  vignettes and source map, but the roadmap still described zero-one beta as a
  future family in current Phase 8/9 status text.

## 2026-05-26 - One-SD Simulation Helpers

- Improvement implemented: Phase 18 DGP helpers with a single random-effect SD
  should use a one-value validator, not the two-value `phase18_named_pair()`
  helper used by intercept-plus-slope surfaces.
- Trigger: the first bounded-response random-intercept smoke test initially
  produced no summaries because the one-SD `sd` vector was routed through a
  two-parameter validation helper before any model fit ran.

## 2026-05-26 - Bounded-Response Status Sync

- Improvement implemented: when a first-slice non-Gaussian random-effect route
  lands, update both the design-ledger tables and the public implementation-map
  table before starting the next neighbouring-family gate.
- Trigger: the zero-one bounded-response design gate found that
  `vignettes/implementation-map.Rmd` still listed beta-binomial random effects
  as `none`, even though beta-binomial ordinary `mu` random intercepts were
  already fitted and documented elsewhere.

## 2026-05-20 - Installed-Layout Runner Tests

- Improvement implemented: tests for `inst/` runner scripts must exercise the
  installed-package layout as well as the source-tree layout. Use
  `system.file()` for the installed path and source-tree fallbacks only for
  local development.
- Improvement implemented: paths passed to `Rscript` from tests should be
  quoted with `shQuote()`. Local paths can include spaces, and CI failures from
  unquoted paths are avoidable noise.
- Trigger: PR #264 R-CMD-check run `26171357996` failed because
  `tests/testthat/test-phase18-actions-runner.R` called a source-tree-relative
  `../../inst/sim/run/sim_run_actions_cell.R` path that did not exist after
  installation.

## 2026-05-26 - Artifact-Lane Stale Status Scans

- Improvement implemented: when a source-tested non-Gaussian route gains a
  Phase 18 artifact lane, stale-wording scans should include older ROADMAP
  decision tables as well as current readiness rows, NEWS, README, design
  notes, simulation README, and generated pkgdown pages.
- Trigger: the positive-continuous `mu` random-intercept artifact lane updated
  the current readiness row, but a ROADMAP priority table and the earlier
  fixed-effect artifact row still described lognormal/Gamma ordinary `mu`
  random intercepts as source-test-only until Rose's generated-site scan
  caught them.

## 2026-05-20 - Targeted Formatting In Release Slices

- Improvement implemented: release-candidate slices should run `air format` on
  the touched R files, not `air format .`, unless the task explicitly owns a
  repository-wide formatting pass.
- Trigger: the `0.1.3` candidate run briefly produced unrelated formatting churn
  in simulation helpers and older tests. Ada reversed that churn and kept only
  the spatial q=2, release metadata, documentation, and ledger files dirty.
- Grace and Rose should check `git status --short` immediately after formatting
  and trim accidental churn before running final release checks.

## 2026-05-20 - After-Task Issue Maintenance

- Improvement implemented: meaningful after-task reports should now inspect
  overlapping open GitHub issues before the task is called closed.
- Improvement implemented: Ada and Rose should prefer updating an existing
  issue over opening a duplicate, and the report should record whether the
  task commented on an issue, opened a new one, closed one, or deliberately left
  the tracker unchanged.
- Trigger: structural-dependence parity, figure-quality promises, animal-model
  examples, bootstrap intervals, and Ayumi convergence work were spread across
  chat, docs, and issues. The issue tracker needs to stay part of the same
  memory loop as check logs and after-task reports.

## 2026-05-20 - CI-Wait Learning Loop

- Improvement implemented: long GitHub Actions waits should become bounded
  learning or audit time. Grace keeps watching the workflow state while Ada
  asks Jason, Florence, Fisher, Pat, Curie, or Rose to do a scoped sidecar
  check only when it can produce a concrete artifact, issue update, or design
  correction.
- Improvement implemented: sibling-package scouting should have a clear
  exchange. `gllvmTMB` showed the value of manual long-run matrix workflows
  with per-cell artifacts and retention controls; `drmTMB` contributes the
  stricter artifact-grain, interval-provenance, and admitted-surface gates
  before results are plotted.
- Boundary: the wait-time loop is not permission to start broad feature work
  while CI is pending. If the sidecar check would change likelihoods, formula
  grammar, or public API, it must become a normal slice with tests and review.

## 2026-05-17 - Family-Block TMB Data Wiring Check

- Improvement implemented: when a slice changes `make_tmb_data()` for one
  family, inspect the neighbouring family blocks with line numbers before
  testing. The Slice 191 Poisson random-intercept patch first wired
  random-effect TMB fields into the adjacent cumulative-logit block; a manual
  `MakeADFun()` probe and comparator tests caught the mismatch. Future family
  slices should confirm the intended block receives the new fields before
  broad validation.

## 2026-05-28 - Current-Map Versus Historical-Note Scans

- Improvement implemented: stale-wording scans for status changes should
  separate current user-facing maps, readiness tables, and rendered pkgdown pages
  from historical slice notes. Update current maps when they contradict the
  fitted surface, but leave older after-task and design notes intact when they
  were true at the time.
- Improvement implemented: when `devtools::document()` produces only
  local-roxygen churn unrelated to the slice, trim that generated output before
  staging and record the reason in the check log.
- Trigger: the count structured `mu` q=1 slice inherited a dirty branch where
  current source-map/status pages still said spatial/animal/`relmat()` count
  routes were planned, while older phylo-only design notes correctly described
  previous slice boundaries. The same pass also exposed unrelated Rd/link churn
  from the local roxygen version.

## 2026-05-30 - Structured Artifact DGP Truth Contract

- Improvement implemented: when an ADEMP sheet names conditional structured
  signal recovery, the matching DGP should retain realised latent fields in the
  truth object even if the first artifact writer only reports fixed effects and
  SDs.
- Improvement implemented: new independent structured-slope artifact lanes
  should assert the no-correlation extractor contract locally. Neighbouring
  source tests are useful evidence, but the artifact lane should fail if a
  future extractor change starts reporting unsupported slope correlations.
- Trigger: the `relmat()` Gaussian `mu` one-slope writer initially stored only
  fixed effects, SDs, `K`, and `Q` in truth. Hume caught the mismatch with the
  ADEMP conditional-signal estimand before closeout.

## 2026-05-30 - Report Defaults Should Be Diagnostic

- Improvement implemented: report templates that are included in package
  checks should default to rendering diagnostic missing-artifact pages instead
  of acting as strict completeness gates.
- Boundary: strict `require_complete = TRUE` remains available for manual or
  formal validation runs where a hard stop is the intended signal.
- Trigger: CI logs showed the Phase 18 first-wave reports emitting a
  missing-`student_shape_grid` setup error from the strict test path, which was
  too easy to misread as a platform failure.

## 2026-05-30 - Structured Artifact Covariance Objects

- Improvement implemented: structured-effect DGPs should store the covariance
  object used to generate latent fields, not only scalar SD targets and fitted
  summaries. For dense-pedigree `animal()` simulations, keep the pedigree,
  additive relationship matrix, inverse relationship matrix, and realised
  animal fields together in the truth object.
- Trigger: the `animal()` Gaussian `mu` one-slope writer needed enough
  provenance for later signal-correlation and recovery diagnostics without
  turning the first artifact writer into a sparse large-pedigree performance
  project.

## 2026-05-30 - Source Fixture To Simulation DGP

- Improvement implemented: when a source test already proves a fitted syntax
  path, the matching Phase 18 simulation lane should still own a dedicated DGP
  under `inst/sim/dgp/` with truth metadata, reproducible seeds, and artifact
  writer tests.
- Trigger: the `phylo()` Gaussian `mu` one-slope path had strong source-test
  evidence, but the artifact writer needed its own balanced-tree DGP, tip
  covariance, and realised phylogenetic fields before it could support later
  recovery diagnostics.

## 2026-05-30 - Pkgdown Dev Mirror Scan

- Improvement implemented: when a slice changes status wording that appears in
  rendered pkgdown pages, scan both the main generated path and the checked-in
  `pkgdown-site/dev/` mirror before closeout.
- Trigger: the non-spatial structured one-slope Actions slice rebuilt the main
  pkgdown site, but `pkgdown-site/dev/news/index.html`, `pkgdown-site/dev/ROADMAP.html`,
  and the dev article mirrors still carried the previous "spatial-only manual
  task" and "non-spatial wrapper target" boundary until they were synchronized.

## 2026-05-30 - Planned Syntax Needs Negative Tests

- Improvement implemented: when docs say a nearby formula form is planned rather
  than fitted, add at least one negative parser or model-fit test for the exact
  syntax a user is likely to try.
- Trigger: labelled structured slope blocks such as
  `phylo(1 + x | p | species, tree = tree)` were documented as planned because
  they would imply slope correlations, but the parser previously accepted the
  syntax and fit independent fields. The fix now rejects labelled structured
  non-intercept terms until syntax, simulation, and extractor evidence exist.

## 2026-05-30 - Boundary Diagnostics Should Not Leak Warnings

- Improvement implemented: tests that intentionally exercise a boundary fit
  should suppress the known fit-time warning at the call site and assert the
  recorded diagnostic status in the summary table.
- Trigger: the Phase 18 count structured q1 boundary-replicate test correctly
  expected `fit_diagnostic_status == "warning"`, but the underlying
  `TMB::sdreport()` warning still escaped into `R CMD check` output and risked
  failing CI under warning-as-error settings.
## 2026-06-01 - Claude/Codex agent directory mirror, and a Curie naming collision

- Improvement implemented: the launchable team now lives in two mirrored
  directories, `.codex/agents/` (Codex) and `.claude/agents/` (Claude Code),
  with one-to-one files and verbatim instruction bodies. Either runtime can now
  launch the same team. `AGENTS.md` and `CLAUDE.md` record the rule: when an
  agent is added or its instructions change, update both directories in the same
  change so the runtimes do not drift.
- Follow-up needed (owner decision, not a silent rename): the role name **Curie**
  is defined two ways. The `AGENTS.md` standing-roles table lists Curie as the
  "Simulation and testing specialist," but `.codex/agents/literature-curator.toml`
  and its new mirror `.claude/agents/literature-curator.md` say "You are Curie,
  the literature and methods curator." The simulation/testing function is carried
  by `simulation_tester`. Decide one canonical meaning for Curie and align the
  table, the literature-curator agent, and any prose that references either role.
- Trigger: creating the Claude mirror required reading every agent definition
  side by side, which surfaced the collision. Mirroring was kept faithful
  (existing wording preserved) so the fix stays a deliberate decision.

### 2026-06-01 - Curie collision resolved (owner decision: testing)

Owner decided Curie is the simulation/testing specialist, matching the
`AGENTS.md` standing-roles table. Applied in both runtimes: `simulation_tester`
(`.codex/agents/simulation-tester.toml` and `.claude/agents/simulation-tester.md`)
now opens with "You are Curie, the simulation and testing specialist for drmTMB.",
and the literature/methods curator (`literature-curator` in both directories) no
longer claims the Curie name. The literature-curator role stays nameless because
the standing-roles table assigns it no canonical name (landscape/source-map
scouting belongs to Jason).

## 2026-06-16 - Numerical Guards Need Simulation Sensitivity Evidence

- Improvement implemented: record numerical guards as explicit model-audit
  objects before the big simulation programme. Classify each constant or floor
  as a domain transform, model-defining restriction, starting-value safeguard,
  density-domain floor, tail log floor, or likelihood-altering guard.
- Improvement implemented: likelihood-altering guards, especially the
  Gaussian `log(sigma)` soft-clamp, must not turn a guarded fit into a support
  claim. Big simulations should compare disabled/default/wider/tighter guard
  settings when possible and report guard activation, convergence, `pdHess`,
  bias, RMSE, interval coverage, MCSE, warnings, failures, and elapsed time.
- Trigger: Hao Qin raised the concern that hard-coded constants in the C++ AD
  path might force convergence without theoretical justification. The right
  response is not to dismiss the concern, but to test whether the guards have
  negligible impact in the intended operating range and to tell users honestly
  when a guard can affect inference. Design note:
  `docs/design/176-numerical-guard-simulation-audit.md`.

## 2026-07-13 - Coverage DGPs Must Declare The Estimand

- Improvement implemented: every random-effect coverage campaign must state
  whether simulated effects are iid population draws or constrained realised
  effects. A population-SD coverage claim must not mean-centre each realised
  draw before fitting unless the scored estimand is adjusted to match.
- Trigger: the first Arc 4a profile campaign used `u <- u - mean(u)` but scored
  intervals against the unadjusted population SD. Noether caught the mismatch;
  the 7,200-fit result was withdrawn and all 12 cells were rerun with iid
  uncentered effects before any ledger promotion.

## 2026-07-13 - Numerical Error Must Follow The Objective Scale

- Improvement implemented: when an independent numerical oracle transforms an
  integral into an objective, propagate the numerical error estimate through
  the same transformation and include both the evaluated point and the
  normalization reference. Call the result an estimate or recorded envelope,
  not a guaranteed bound unless the numerical method supplies one.
- Trigger: the marginal-Gauss-Kronrod probe initially compared TMB's normalized
  negative log likelihood with `stats::integrate()` errors still on the
  probability-integral scale. Noether's review required `-log()` propagation
  and reference-plus-point accounting; the negative Slice-0 verdict survived.

## 2026-07-13 - Admission Guards Must Cover The Whole Submodel

- Improvement implemented: an estimator admission helper must inspect every
  fixed, random, structured, offset, and missing-data component that can alter
  the advertised likelihood, not only the fixed-effect model matrix.
- Trigger: the first Arc 1a helper required an intercept-only fixed sigma design
  but still admitted an ordinary sigma random effect. Noether's adversarial
  D-43 probe found the leak; the helper now requires zero sigma random effects
  and all three providers have the same negative regression.

## 2026-07-13 - Dashboard Evidence Must Resolve In A Clean Worktree

- Improvement implemented: validator-backed dashboard rows must cite tracked
  evidence that exists in a clean checkout. Local checkpoint or raw-output
  paths may be mentioned as history, but they cannot be the only evidence URL.
- Trigger: Mission Control found seven older Ayumi/SR199 rows whose evidence
  URLs named missing local artifacts. The rows now cite tracked after-task or
  design evidence, and the paired contract test follows that durable source.

## 2026-07-13 - Check The Whole Branch, Not Only The Working Tree

- Improvement implemented: closeout whitespace checks compare the full feature
  branch with its merge base. Retained artifacts whose schema-valid empty
  fields or exact console padding are meaningful get path-scoped attributes;
  the exception must not be global.
- Trigger: a clean working tree made `git diff --check` vacuously pass while
  committed Arc 1a TSV/log rows still triggered the branch-diff check. Rose
  caught the discrepancy before the completion claim.

## 2026-07-14 - Validate The Live Mission Control Surface, Not Only Its Repo Inputs

- Improvement implemented: closeout now reads back the actual port-8823 status,
  sweep, home card, and served capability surface after the repository
  validator passes. When an active worktree owns the lane, Mission Control must
  route to that checkout rather than a stale canonical checkout.
- Trigger: Arc 1b-S1 passed `tools/validate-mission-control.py`, but the live
  board still showed an Arc 4a checkout and Arc 3a plan boundary. Direct HTTP
  readback exposed the disagreement before handoff.

## 2026-07-14 - Source-Only Runner Tests Need A Built-Package Boundary

- Improvement implemented: tests that parse or source simulation runners under
  `tools/` must execute fully in a source checkout and skip only when the runner
  is absent from a correctly built package.
- Trigger: the first Arc 1b-S1 genuine `--as-cran` run repeated the Arc 3a
  packaging defect by sourcing an `.Rbuildignore`d runner. The focused source
  test remains fail-closed; installed-package checks now respect the packaging
  boundary.

## 2026-07-19 - Test Optional Diagnostics Against Real TMB Name Surfaces

- Improvement implemented: coverage-runner extractor tests now reproduce
  duplicate TMB report names and require a unique named fixed parameter plus
  its covariance. Optional point/Wald diagnostics must be tested with the same
  surface realism as the primary interval gate.
- Trigger: Arc 4c's immutable profile evidence was complete, but every
  `sd_hat` and Wald diagnostic was missing because a one-row mock did not expose
  the two `log_sd_mu` report rows returned by a live fit.

## 2026-07-19 - Verify The Executed DGP, Not Only Its Allocation Labels

- Improvement implemented: bounded-response campaigns must count numerical
  endpoint leakage from the continuous generator separately from intended
  structural-boundary allocations. Exact boundary-mass claims require a
  deterministic strictly-interior sampler.
- Trigger: Arc 4c zero-one beta allocated exactly 15% labelled structural
  boundaries, but rare machine-exact `rbeta()` ones made the observed boundary
  mass slightly larger and predictor-dependent. D-43 caught the distinction.

## 2026-07-26 - Bind A Distributed Replay To Its Canonical Campaign

- Improvement implemented: a post-hoc campaign gate must compare every replay
  shard against its original counterpart, bind the task/seed map to the
  canonical manifest, and require a narrow, named exception for every permitted
  difference. Retain an incremental source bundle whenever the remote execution
  source is not a local Git commit.
- Trigger: B1's task-41 replay correctly repaired multiline TSV serialization,
  but a closeout review showed that the original runner did not itself prove
  canonical-map equality or record a local source object for the remote source.
  The final gate and bundle made that provenance auditable without concealing
  the original failed serialization.

## 2026-08-02 - Separate Smoke And Promotion Seed Universes

- Improvement implemented: every confirmatory campaign now needs explicit,
  machine-tested disjoint seed universes for earlier receipts, local smoke,
  aborted/superseded designs, and promotion attempts. A clean source SHA does
  not make an already previewed seed confirmatory.
- Trigger: the first mesh V3 smoke reused two proposed promotion seeds. Curie
  caught the overlap after launch; the run was stopped, the complete proposed
  ledger was excluded, and the valid campaign used 100 wholly fresh seeds.

## 2026-08-15 - Verify A Vignette With render(), Not knit()

- Improvement implemented: a vignette is only "verified" once
  `rmarkdown::render()` completes on it. `R CMD check` re-builds vignettes with
  `rmarkdown`, so `knitr::knit()` is a weaker instrument and is not a substitute.
- Trigger: a new article was reported as knitting cleanly on the strength of
  `knit()`. `render()` then failed it twice in a row, on two genuinely different
  defects — a masked accessor and a dataset that was only on the search path.
  Both were invisible to `knit()`, and the first "verified" claim was wrong.

## 2026-08-15 - A New Vignette Needs Five Coupled Edits, Not Four

- Improvement implemented: adding a vignette requires the `.Rmd`, the
  `_pkgdown.yml` `articles:` entry, the `inst/reader-contracts/vignette-manifest.csv`
  row, the hard-coded count in `tests/testthat/test-reader-vignette-contracts.R`,
  **and** `docs/design/226-reader-learning-path.md`, which
  `tools/tests/test_capability_ledger.py` enforces against the live vignette count.
  Doc 226 needs a title count, an "N rows." statement and a table row — not just a
  header bump.
- Trigger: the fifth edit is documented nowhere and was found by tripping its test.
  A follow-up audit then found a sixth stale count inside doc 226 that the
  enforcing test does not check, so the document was internally inconsistent while
  passing. Recompute doc 226's stage counts from its own table after editing it.

## 2026-08-15 - Never Attach A Comparator Package In A Test Or Vignette

- Improvement implemented: reach comparator packages as `pkg::fun()` and
  `data(x, package = "pkg")`. Do not `library()` them in tests or vignettes.
- Trigger: two separate incidents in one arc. `library(lme4)` in a test file
  masked `fixef`/`ranef` and produced an ERROR in landed reader tests when the
  files ran in one session. `library(glmmTMB)` in a new article broke **eight**
  downstream vignettes under `--as-cran` — every vignette sorting alphabetically
  after it, because vignette re-building shares a search path. The underlying
  package fragility was fixed separately by registering `ranef`/`fixef` on
  `nlme`'s generics, but the calling discipline still stands: an attach changes
  which package's function a bare call reaches, for every later file too.

## 2026-08-15 - A Closed Blacklist Cannot Enforce An Open-Ended Claim Class

- Improvement implemented: when a rule forbids a *kind* of claim rather than a
  set of words, enforce it with a required clause or a structural column, not a
  list of banned strings. Make the incomplete case visible on sight — e.g. a
  "claim class / set searched / actually run" column, where an empty cell is
  obviously wrong — so no sweep is ever needed.
- Trigger: five consecutive claims-audit rounds each killed every named instance
  of one defect class and it reappeared elsewhere, because the term itself was
  *defined* as the forbidden claim. Correcting instances of a term is not
  correcting the term. Four of the five sweeps were string-shaped, including the
  round that adopted a rule saying a grep "is explicitly not the test".

## 2026-08-15 - Audit A Sub-Agent's TOOL GRANT, Not Just Its Model Tier

- Improvement implemented: before dispatching an implementation slice, check the
  agent type can actually write. Review-only lenses in `.claude/agents/`
  (`inference_reviewer`, `reproducibility_engineer`, `math_consistency_reviewer`,
  and others) have Read/Grep/Bash but no Write or Edit.
- Trigger: a plan assigned four implementation slices to review-only lenses. They
  would have read as correctly routed and simply produced nothing. Routing was
  corrected before dispatch by sending the writing slices to tool-capable agents
  carrying the same lens, but the plan's own slice table still named the lenses.

## 2026-08-19 - Verify Reader Graphics At Their Physical And Responsive Sizes

- Improvement implemented: printable guides are reviewed at physical page size,
  including type size and text contrast, and responsive articles are checked as
  complete pages at a narrow viewport. An isolated component screenshot is not
  mobile evidence; record document width, card bounds, and any intentionally
  scrollable region.
- Trigger: the first function-map PDFs were unclipped but used roughly 5-point
  function text, while the first mobile screenshot visibly clipped the page.
  Render review forced larger 7-9-point text, darker headers, a distinct A4
  lookup sheet, and proof that only the wide route table scrolls at 390 pixels.

## 2026-08-19 - Reference Links Must Resolve Rd Topics, Not Function Names

- Improvement implemented: generated function links carry explicit topic
  overrides for aliases, and a source test requires every generated target to
  correspond to an Rd topic file.
- Trigger: the first linked map generated `reference/bf.html`, but `bf()` is an
  alias documented on the `drm_formula` topic. The page rendered cleanly while
  the most prominent first function link was broken.

## 2026-09-09 - Retain Campaign Evidence as Immutable Shards When Inodes Are Scarce

- Improvement implemented: run each bounded campaign batch in node-local storage,
  keep the CSV/RDS/session/error evidence intact, then atomically publish one
  compressed immutable shard. Reverification extracts all shards and recomputes
  the complete denominator without fitting again. Do not convert well-audited R
  artifacts to JSON merely to reduce files.
- Trigger: the Fir `def-snakagaw` project allocation reached its 500,000-file
  inode quota despite having 759 GiB of byte capacity. The temporal OU campaign
  would otherwise create about 24,000 loose worker artifacts plus scheduler logs.
  The shard route needs about 62 durable files instead, but a full allocation
  still needs a small inode cleanup before any source archive can be written.

## 2026-10-16 - Attribute `document()` Output Before Committing It

- Improvement implemented: when a lane rule says to run `devtools::document()`
  and commit its output, first compare the changed `man/` files with the
  branch's own `R/` changes. Output in files the branch did not touch is
  attributed with `git log -S` on the changed text and is not committed with
  the lane's work.
- Trigger: on lane f8b, which changes no R code, `document()` rewrote 40 help
  pages. 102 of its 109 hunks undid #1400, which edited `man/*.Rd` directly
  while the roxygen comments in `R/` kept the old wording; the other 7 were
  roxygen2 7.3.1 link and author artifacts (#1140). `2d29f9fe` had already
  reverted one #1400 page on `main` this way.
- Boundary: reader wording belongs in the roxygen source. Until the #1400
  wording is ported into the 19 affected `R/` files, every `document()` run on
  `main` reverts it.

## 2026-11-05: test every inference entry point for a new estimator

The first coefficient-prior slice exposed summary/coeftable intervals, profile helpers and estimator-switch paths that bypassed the primary interval guard. Tests now cover those paths, zero-strength ML controls and diagnostics, and preview/fit agreement for unselected design blocks. For the next estimator change, enumerate those user-facing paths before closing the objective tests. Evidence and scope are in [the fixed-effect prior report](after-task/2026-11-05-fixed-effect-priors.md).

## 2026-11-28: verify accepted repairs after combining branches

Before a full integration suite, compare every accepted repair and its tests against the combined candidate. Record the exact source and distinguish production fixes from test-only corrections. The prior-table integration lost previously checked convergence callbacks and inference-test corrections during reconciliation; the mismatch was discovered only after long package runs. Keep the failed runs and replay the affected assignments on source-matched candidates.

## 2026-12-12 - Record generator provenance from the loaded package

- Improvement implemented: when a reference generator both loads a Julia package from `--project` and takes a checkout path, record `git` commit and dirty status from `dirname(dirname(pathof(package)))`, and error if `realpath` of the path argument is a different tree.
- Trigger: `tools/drmjl-parity/make-reference-jo-mf-accessors.jl` read `git -C ARGS[1]` while `using DRModels` followed the active environment. Those can be different checkouts, and the provenance file would then name the wrong revision. Evidence is in [the jo_mf accessor provenance report](after-task/2026-12-12-parity-jo-mf-accessors-provenance.md).
- Boundary: `tools/drmjl-parity/make-reference.jl` still reads `git` from its path argument. That file was outside this fix.
