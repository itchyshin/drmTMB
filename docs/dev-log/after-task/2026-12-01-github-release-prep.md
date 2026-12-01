# After Task: GitHub release candidate 0.9.0

## Goal

Prepare a versioned GitHub release candidate for changes merged since drmTMB v0.8.2.

## Implemented

DESCRIPTION now declares 0.9.0. NEWS.md has a new 0.9.0 section with the added or changed entries since v0.8.2, followed by the preserved v0.8.2 notes. Production code and tests are unchanged.

## Files Changed

- DESCRIPTION: version 0.9.0.
- NEWS.md: release notes and preserved v0.8.2 section.
- docs/dev-log/check-log.d/2026-12-01-github-release-0.9.0.md.
- This report.

## Checks Run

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
- Rose pre-publish review: scope and versioning cleared; exact-head CI and final
  release signoff remain pending.

## Consistency Audit

The DESCRIPTION version matches the NEWS heading. Existing v0.8.2 notes are preserved. The source change is limited to release metadata and documentation.

## Tests of the Tests

No tests were added or changed. The exact corrected candidate standard
`R CMD check` ran spelling, testthat, examples, and vignette checks and exited 0.

## What Did Not Go Smoothly

NEWS entries had accumulated under the old v0.8.2 heading. Comparing the file with the tagged copy separated the new release notes from the prior version.

## Team Learning

Verify the exact tag baseline before sorting release notes; the old notes must remain unchanged.

## Design and Documentation Updates

NEWS is updated. No design document, reference page, or website source changed.

## pkgdown Updates

No pkgdown site configuration changed. The candidate pkgdown build passed, with deprecation warnings from `--mathjax` and no package documentation problems.

## GitHub Issue Maintenance

No issue was opened, closed, or edited.

## Remaining Risks and Known Limitations

Exact-head CI and final release signoff remain pending. No tag, GitHub Release,
or CRAN submission was made.

## Next Command

Open the reviewed release-preparation PR, pass current-head CI, and complete the
Rose and maintainer release gates before tagging.

## Rose Verdict

PASS for release metadata and exact local package check. Tag remains blocked on
current-head CI, final Rose audit, maintainer signoff, and release sequencing
after DRModels.jl.
