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

## Corrected release identity after PR source-tree check

The first PR workflow's source-tree test found that README.md, `_pkgdown.yml`,
and `vignettes/drmTMB.Rmd` still described older development versions. The
corrected local candidate now says 0.9.0 is prepared for GitHub and 0.7.0 is
on CRAN. Exact-source source-tree tests passed with 26,646 pass, 0 fail, 14
warnings, and 6 expected skips (log SHA-256
`dee510502a5b63ea2dc40bd37547f12fc06703a2cfe61c358a56017835997762`). The
rebuilt site and `pkgdown::check_pkgdown()` exited 0 (log SHA-256
`84028b0910cd475fb8200cbf75244fc39d4733f91153fc07a98f64d2c45d9ad2` and
`5a46dfbaaf9f4a56d0e1aca76a9f5dc98ba6c6a11a1ecfccd9c5c45e9fbd0228`).
Standard build/check with vignettes enabled exited 0 and reported `Status:
OK` on the corrected source (check SHA-256
`4268968291d8fe632392892832350c300fd5310fd3e5f06aa8cfa66acaa2f68c`, tarball
SHA-256 `60b3ad818f8c6cc9bdd9516211b30b52b4dd72a2a65d0930590b71c7da0749cb`).
The corrected candidate was pushed as
`19e29b8c52301f7eff7d38bb2500e04aee0f9cc3`. R-CMD-check run `46759317535`
and coverage run `46759317304` both completed successfully. Coverage shard 9
first failed the unit-free convergence-status assertion at
`test-convergence-status-twin.R:212` (`not_converged` at `y * 1e-6` where
`degenerate` was expected); one exact rerun of job `143087436119` passed.
No source or test code changed between attempts. Keep the first failure and
passing replay recorded separately; the failure did not recur on unchanged
source. The release tag remains sequenced after DRModels.jl and final Rose review.
