# GitHub release candidate 0.9.0

Base: `4168fc2432e5cfc200763e72e790bd559d775ad0`, current origin/main.
Candidate release version: 0.9.0, prepared for GitHub release only.

`DESCRIPTION` and `NEWS.md` now identify 0.9.0. The new section contains
entries added or changed since v0.8.2; the previous v0.8.2 section is
preserved. Production code and tests are unchanged.

Checks: `git diff --check`, version/heading consistency, placeholder scan, and
current-main receipt-staleness check passed. Candidate pkgdown returned `No
problems found`. A preliminary exact-candidate `R CMD check
--no-build-vignettes` exited 0 with two warnings caused by disabling vignette
installation. The standard build/check of the exact corrected candidate then
completed with exit 0 and `Status: OK`, including tests, examples, and rebuilt
vignettes. Check log SHA-256:
`05a0f05ae4ea846ace7abb4cd6f2675f71340f298d9fbcf67598981db863bf63`.
Source tarball SHA-256:
`d3b173575f3e14792e9c22b301f2fff5fdd679e308edaab64a1a2b1d14774961`.
Rose has cleared scope and versioning; exact-head CI and final release signoff
remain pending. No CRAN submission, tag, or GitHub Release has been made.
