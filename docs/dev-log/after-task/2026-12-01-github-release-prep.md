# After Task: GitHub release candidate 0.9.0

## 1. Goal

Prepare a versioned GitHub release candidate for changes merged since drmTMB v0.8.2.

## 2. Implemented

DESCRIPTION now declares 0.9.0. NEWS.md has a new 0.9.0 section with the added or changed entries since v0.8.2, followed by the preserved v0.8.2 notes. Production code and tests are unchanged. README.md, `_pkgdown.yml`, and `vignettes/drmTMB.Rmd` now identify 0.9.0 as prepared for GitHub while retaining the 0.7.0 CRAN distinction.

## 3a. Decisions and Rejected Alternatives

Keep this as a GitHub release candidate and do not submit to CRAN. Preserve the
existing model implementation and adjust only release metadata and version
identity. Assumption made without asking: use 0.9.0 for the next GitHub
version, as prepared in DESCRIPTION and NEWS; if that version choice is wrong,
change both before merging or tagging.

## 4. Files Touched

- DESCRIPTION: version 0.9.0.
- NEWS.md: release notes and preserved v0.8.2 section.
- docs/dev-log/check-log.d/2026-12-01-github-release-0.9.0.md.
- This report.
- README.md, `_pkgdown.yml`, and `vignettes/drmTMB.Rmd`: corrected public
  version identity after the source-tree check found stale wording.

## 5. Checks Run

- git diff --check: PASS.
- Version and release-heading consistency: PASS.
- Placeholder scan: PASS.
- Current-main receipt-staleness check: PASS on 4168fc2432e5cfc200763e72e790bd559d775ad0.
- Candidate pkgdown: PASS on the release worktree (`No problems found`); log SHA-256 `5a46dfbaaf9f4a56d0e1aca76a9f5dc98ba6c6a11a1ecfccd9c5c45e9fbd0228`.
- Candidate `R CMD check --no-build-vignettes`: exit 0; two warnings were
  caused by disabling vignette installation for that preliminary run.
- Exact corrected candidate standard build/check with vignettes enabled: exit 0,
  `Status: OK`; package tests, examples, and rebuilt vignettes ran. Check log
  SHA-256 `05a0f05ae4ea846ace7abb4cd6f2675f71340f298d9fbcf67598981db863bf63`;
  source tarball SHA-256 `d3b173575f3e14792e9c22b301f2fff5fdd679e308edaab64a1a2b1d14774961`.
- PR #2011's source-tree job then found that the three public descriptions
  lacked the 0.9.0 release identity. README.md, `_pkgdown.yml`, and
  `vignettes/drmTMB.Rmd` now identify 0.9.0 as prepared for GitHub while
  retaining the 0.7.0 CRAN distinction. Exact corrected-source source-tree
  tests passed: 26,646 pass, 0 fail, 14 warnings, and 6 expected skips; log
  SHA-256 `dee510502a5b63ea2dc40bd37547f12fc06703a2cfe61c358a56017835997762`.
- Rebuilt corrected pkgdown site and `pkgdown::check_pkgdown()` both exited 0.
  Build log SHA-256 `84028b0910cd475fb8200cbf75244fc39d4733f91153fc07a98f64d2c45d9ad2`;
  check log SHA-256 `5a46dfbaaf9f4a56d0e1aca76a9f5dc98ba6c6a11a1ecfccd9c5c45e9fbd0228`.
- Corrected-source standard build/check with vignettes enabled: exit 0,
  `Status: OK`; check log SHA-256
  `4268968291d8fe632392892832350c300fd5310fd3e5f06aa8cfa66acaa2f68c`;
  source tarball SHA-256
  `60b3ad818f8c6cc9bdd9516211b30b52b4dd72a2a65d0930590b71c7da0749cb`.
- Exact corrected-head GitHub checks passed. R-CMD-check run `46759317535`
  and coverage run `46759317304` both completed successfully on
  `19e29b8c52301f7eff7d38bb2500e04aee0f9cc3`.
- Coverage shard 9 initially failed the response-scale invariance assertion
  in `test-convergence-status-twin.R:212`; its actual final status was
  `not_converged` rather than `degenerate`. One rerun of that exact shard
  (`143087436119`) passed. No test or production source changed between runs,
  so the failure did not recur on the unchanged source.

## 6. Tests of the Tests

No tests were added or changed. The exact corrected candidate standard
`R CMD check` ran spelling, testthat, examples, and vignette checks and exited 0.

## 7a. Issue Ledger

- Fixed locally: three stale 0.8.2 development-version statements surfaced by
  the source-tree test. Corrected release identity passed the local source-tree
  test and site checks.
- Closed: the old PR-head source-tree mismatch was fixed in README, `_pkgdown.yml`,
  and the main vignette; corrected-head checks are green.
- Open: final Rose audit and release sequencing after DRModels.jl.
- Rose pre-publish review cleared scope and versioning. The exact-head checks
  now pass; final tag signoff remains pending.

## 8. Consistency Audit

The DESCRIPTION version matches the NEWS heading. Existing v0.8.2 notes are
preserved. The candidate change is limited to release metadata and
documentation. The README states that 0.7.0 remains on CRAN and that 0.9.0 is
prepared for GitHub. The three source-tree identity assertions pass locally on
the corrected candidate.

## 9. What Did Not Go Smoothly

NEWS entries had accumulated under the old v0.8.2 heading. Comparing the file with the tagged copy separated the new release notes from the prior version.

## 10. Known Residuals

Both exact-head GitHub workflows passed. Coverage shard 9 passed on one rerun
after its first attempt reported a scale-invariance status mismatch. No code
changed between those attempts. The release tag remains gated on sequencing
after the DRModels.jl release and final Rose signoff. No tag, GitHub Release,
or CRAN submission was made.

### Next Command

Complete the DRModels.jl release sequence, obtain final Rose signoff, and
verify the drmTMB main-branch run before creating the v0.9.0 tag.

## 11. Team Learning

Verify the exact tag baseline before sorting release notes; the old notes must
remain unchanged. Keep public version strings synchronized with DESCRIPTION,
NEWS, pkgdown, and the main vignette.

### Design and Documentation Updates

NEWS is updated. README, pkgdown banner, and the main vignette identify the
0.9.0 GitHub candidate. The rebuilt site and pkgdown check passed. No design
document or reference-page content changed.

### pkgdown Updates

No pkgdown site configuration changed. The candidate pkgdown build passed,
with deprecation warnings from `--mathjax` and no package documentation
problems.

### GitHub Issue Maintenance

No issue was opened, closed, or edited.

## 12. Cross-Product Coverage

This release preparation covers DESCRIPTION, NEWS, README version identity,
the pkgdown version banner, and the main vignette. It does NOT cover changes
to model code, likelihoods, formulas, fitted-model behavior, or CRAN
submission. No model implementation or tests changed.

Memory receipt: canonical operating contract and repository instructions were
read. `route.py` found no worktree-specific LOAD-FIRST manifest, so no routed
memory note was used. Golden Set: not applicable because this slice changes no
known-mistake model or test behavior; production source is unchanged.

### Rose Verdict

PASS for release metadata and corrected local checks. Tag remains blocked on
current-head CI, final Rose audit, maintainer signoff, and release sequencing
after DRModels.jl.
