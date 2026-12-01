# Current phylogenetic label receipt

## 2026-12-01 merged-main source refresh

The existing no-prior Gaussian phylogenetic location-scale bridge fixture was
rerun against drmTMB main `209c61abbc913ce286348dde16d60ff56df6a270` and DRM.jl
`5b5b7e25ea228d3f1ed121045e493f656d99dba3`. Under R 4.6.0 and Julia 1.13.4,
the runner passed all eight checks for 12 labels and 72 rows. The receipt checker
also rejected all 12 deliberate mutations and verified the R and Julia source
hashes against the exact checkouts. The previous receipt is preserved as
`pre-prior-table-recert-20261201.json`; `current.json` contains this refresh.

The refreshed receipt makes the current-source guard pass: 68 recorded R files
and the runner match, with no stale or missing exercised files. The CI runner
does not mount DRM.jl, so it reports its 127 Julia entries as unverified; the
local `--current` verification checked those entries against the pinned clone.
The older receipt used R 4.6.1. Across those patch versions, fixture inputs
differ by at most `4.45e-16`, and the largest change among recorded fitted
outputs is `7.11e-14`. This remains evidence for one no-prior bridge fixture,
not evidence of broad parity or Psi-prior support. Run details are in
`refresh-20261201-run.json`.

## Current feature receipt after Windows wrapper correction

The no-prior receipt uses R `0ec98933b228e4e37c2952d1950318e2f119bde6` and Julia `5b5b7e25ea228d3f1ed121045e493f656d99dba3`. Eight checks passed and 12 deliberate mutations were rejected. The 68 R and 127 Julia source hashes and runner matched. This fixture does not establish prior support or interval calibration. See `docs/dev-log/priors-receipt-phylo-j5b-perl-20261117/README.md`.

## Current feature receipt after checksum reconciliation

The no-prior receipt uses R `fdd600d8a76aa1e350696c10336020cd35387165` and Julia `5b5b7e25ea228d3f1ed121045e493f656d99dba3`. Eight checks passed and 12 deliberate mutations were rejected. The 68 R and 127 Julia source hashes and runner matched. This fixture does not establish prior support or interval calibration. See `docs/dev-log/priors-receipt-phylo-j5b-sha-20261116/README.md`.

## Current feature receipt for Julia 5b5b

The no-prior receipt uses R `03ef1f58fdd3fd0d2925fedef42a2c8320a9643f` and Julia `5b5b7e25ea228d3f1ed121045e493f656d99dba3`. Eight checks passed and 12 deliberate mutations were rejected. The 68 R and 127 Julia source hashes and runner matched. This fixture does not establish prior support or interval calibration. See `docs/dev-log/priors-receipt-phylo-j5b-20261116/README.md`.

## Current combined feature-source receipt

The no-prior receipt uses R `e25bb8dd0b7c81f3dbbb123a4b368f6a6d3f1b7d` and Julia `2285b7606ea7b4ae5813009b1d673708dbe3b037`. All eight checks passed and 12 deliberate mutations were rejected. The 68 R and 127 Julia source hashes and runner matched the feature candidates. This fixture does not establish prior support or interval calibration. See `docs/dev-log/priors-receipt-phylo-j2285-20261116/README.md`.

## Release candidate receipt for Julia f80

The release receipt uses R `f72f1347ca0f777e0818af7a3a41e5ccf7e2c1c0` and Julia `f80f6795d53f1e0af5044e49d1d491ef62e59f8e`. Its eight checks passed and 12 mutations were rejected. It is retained as `release-julia-jf80-20261116.json`; see `docs/dev-log/priors-receipt-jf80-20261116/README.md`.

## Current combined feature-source receipt

The no-prior receipt uses R `8e341fc97e092a5e554abe49d4b1ddd005f14f85` and Julia `6a1c5367bbb27441d4ddfef7a50e16db541a11c4`. All eight checks passed and 12 deliberate mutations were rejected. The 68 R and 127 Julia source hashes and the runner matched the feature candidates. This fixture does not establish prior support or interval calibration. See `docs/dev-log/priors-receipt-phylo-j6a-20261116/README.md`.

## Release candidate receipt for Julia 6d3a

The release receipt uses R `e0d7d98d4894a7d1f6c9fd5d7af152ae903eb844` and Julia `6d3a828fdcbaaeb6f49373510a0bc1b38515a82a`. Its eight checks passed and 12 mutations were rejected. It is retained as `release-julia-j6d3a-20261116.json`; see `docs/dev-log/priors-receipt-j6d3a-20261116/README.md`.

## Combined feature-source receipt

The no-prior receipt uses R `7bf63a960169bb53bac4f73ac642f1cd83b1bb29` and synthetic Julia integration `2d355dfe97811fb82022b91d3ba4c0ad8b8bc476`. Its eight checks passed and 12 deliberate mutations were rejected. The release agent matched the recorded source manifests and runner. Independent review and the final merged-source check remain open. This fixture does not validate priors or uncertainty. See `docs/dev-log/priors-receipt-phylo-feature-j2d-20261116/README.md`.

## Previous phylogenetic-prior branch refresh

The earlier no-prior feature receipt uses R `7bf63a960169bb53bac4f73ac642f1cd83b1bb29` and Julia `ec420ac23918d57c877099851d45100e87aa51da`. All eight checks passed and the checker rejected 12 deliberate mutations. This is one no-prior Gaussian phylogenetic fixture; it does not validate priors or broad parity. See `docs/dev-log/priors-receipt-phylo-feature-20261115/README.md`.

## Current main refresh

The preceding no-prior receipt used R `def81464aec6dfbf7fbba3b00abd06d9616ac24e` and Julia `ec420ac23918d57c877099851d45100e87aa51da`; it is retained as `pre-phylo-feature-20261115.json`. All eight checks passed, and the checker rejected 12 deliberate mutations. An independent audit matched the recorded 68 R and 127 Julia source hashes to those commits; the runner hash, source status and Julia environment hashes were also checked. This is one Gaussian phylogenetic fixture, not a prior or broad parity validation. Details are in `docs/dev-log/priors-receipt-jec420-20261115/README.md`.
## Release candidate refresh

The no-prior release receipt uses R `def81464aec6dfbf7fbba3b00abd06d9616ac24e` and Julia `cbd870be5867285dcd90bfec53bccdbf787e8896`. Eight checks passed and 12 deliberately mutated receipts were rejected. The release agent matched the 68 R and 127 Julia source hashes and the runner to the release candidates. This is one Gaussian phylogenetic fixture, not a prior or broad parity validation. Details are in `docs/dev-log/priors-receipt-jcbd870-20261116/README.md`.

## Previous Julia cf747 refresh

The preceding no-prior receipt uses R `def81464aec6dfbf7fbba3b00abd06d9616ac24e` and Julia `cf7477ab31aff77b6af53a00201b2411de749baa`. All eight checks passed, and the checker rejected 12 deliberate mutations. An independent audit matched all 68 recorded R and 127 Julia source hashes to those commits and checked the runner, status and environment records. The native binary hash is recorded but its build was not independently reproduced. This is one Gaussian phylogenetic fixture, not a prior or broad parity validation. Details are in `docs/dev-log/priors-receipt-jcf747-20261115/README.md`.

## Previous current main refresh

The preceding no-prior receipt uses R `def81464aec6dfbf7fbba3b00abd06d9616ac24e` and Julia `ec420ac23918d57c877099851d45100e87aa51da`; it is retained as `pre-julia-cf747-20261115.json`. All eight checks passed, and the checker rejected 12 deliberate mutations. An independent audit matched the recorded 68 R and 127 Julia source hashes to those commits; the runner hash, source status and Julia environment hashes were also checked. This is one Gaussian phylogenetic fixture, not a prior or broad parity validation. Details are in `docs/dev-log/priors-receipt-jec420-20261115/README.md`.

## November 15 current-Julia refresh

The preceding receipt used R source `def81464aec6dfbf7fbba3b00abd06d9616ac24e` and Julia source `5b005e0ffbc017e427f3c050f7ef45b38ff990ce`; it is retained as `pre-julia-ec420-20261115.json`. It compares marginal fitted values on both sides after the Julia default changed to conditional fitted values. All eight checks passed and the checker rejected 12 mutated receipts. The preceding receipt is retained as `pre-julia-main-20261115.json`; the evidence and limitations are in `docs/dev-log/priors-receipt-current-julia-20261115/README.md`.

This receipt refreshes the current-source evidence for one Gaussian phylogenetic
location-scale-scale model. The 12 labels, 72 observations, tree-ordered direct
Julia input, formulas, and checks match the historical fixture. The new receipt
supersedes the current-source interpretation of
`docs/dev-log/evidence/julia-r-parity/lss-tip-identity/public-001.json`; that
historical file remains unchanged.

The runner used default maximum likelihood and requested no fixed-effect prior.
It compared native R, the R-to-Julia bridge, and direct Julia against an
independent likelihood calculation. All eight checks passed at the existing
thresholds; the receipt checker rejected 12 mutated receipts. The fixture
comparison and source manifests are in this directory. This is one fixture,
not a new admission, a calibration result, or a broad parity claim.

The run used R source `b86709e16b477c4d232eaec16e9567ec12e136fa` and Julia
source `f940fc4042ee2832c3343f7d334e830a96942f1b`. The generating host used
Julia's bundled libunwind as a launch-only preload. The CI-equivalent audit
checks the R hashes and runner when `DRM_JL_PATH` is unset; in that mode it
reports Julia source entries as unverified. A separate local audit with a Julia
checkout matched all 115 Julia source entries.

The November 7 refresh replaced `current.json`. The previous receipt and this
original README are preserved as `current-before-20261107.json` and
`README-before-20261107.md`. See `docs/dev-log/priors-receipt-refresh-20261107/`
for the new source pins and checks.

## 0.8.1 candidate refresh

On Totoro, the unchanged fixture passed all eight checks using R source `4d3917385` and Julia source `b20ccf2df`. The independent checker rejected all twelve mutated receipts. Labels, data, ordering, tree and group covariate matched the previous receipt. The first attempt stopped because the Julia manifest was absent; the failed receipt and log are retained alongside the successful retry. This remains evidence for one fixture.

After current main incorporated #1658, the same fixture was rerun on R source `a0043e420` and Julia source `0460f25ff`. All eight checks and twelve negative controls passed; the six stored fixture components matched the preceding candidate. Raw evidence is in `docs/dev-log/prior-release-081-20261107/`. This remains one fixture.

## Post-#1651 refresh

The same fixture was rerun on R source `51f94e61a3b1f652fcedfc891d6da7e7281c7799` after #1651 changed a documentation source pin in `R/drmTMB.R`. It used Julia source `0460f25ffd23c7b60c0fc09e9e6820a2881714c9`; all eight checks passed, and the checker rejected all twelve negative controls. Labels, data, order, tree and group covariate matched the prior fixture. The previous receipt and the runner/checker logs are preserved in `docs/dev-log/post1651-receipt-refresh/`. This remains evidence for one fixture, not broad parity.

## 2026-11-10 paired-source refresh

At that time, `current.json` recorded the paired-source run described in
`docs/dev-log/priors-receipt-refresh-20261110/README.md`. The other 23 entries
listed in `SHA256SUMS` retain the earlier bundle's evidence; their logs and
source manifests describe that earlier run.

## Later 2026-11-10 Julia main refresh

The preceding paired-source section describes the earlier `83c4ea84` Julia
run. The subsequent receipt recorded the later `ed90ae2e` run described in
`docs/dev-log/priors-receipt-refresh-20261110/ed90.md`. The other bundle logs
and source manifests retain their historical provenance.

## 2026-11-15 prior-table refresh

The current receipt records the post-merge run described in
`docs/dev-log/priors-receipt-refresh-20261115/README.md`. The preceding
receipt is preserved as `pre-prior-table-20261115.json`; the older logs and
source manifests retain their historical provenance.
