# Experimental confidence sets for Gaussian covariance components

## Goal and mathematical contract

With a fixed design and a single known kernel K, the response covariance
is a K + b I. `calibrated_confset` tests a or a/(a+b), fitting the remaining
parameters under each proposed value. A unit diagonal for K gives the
usual repeatability interpretation. A zero denominator leaves the fraction
undefined. `calibrated_correlation_set` estimates the correlation of the
structured effects for two complete traits with a shared design.

The optional matrix functions live in `R/calibrated-confset.R` and
`R/calibrated-correlation.R`. The package exports, help pages, reference
index and function map list them. No formula or existing interval default
changed.

## Checks run

On Linux with R 4.6.1, `R CMD check --no-manual` returned OK. With
`NOT_CRAN=true` and `DRMTMB_RUN_FRAGILE_RECOVERY=1`, the eight
`DRMTMB_TEST_SHARD=k/8` groups covered 1,237 packaged test files.
There were 61,575 passing expectations, 226 warnings, 735 skips and
no failures. The spelling note in each group matched main. Another
53 source-only files passed with 26,680 expectations, 14 warnings and
seven skips. These counts overlap the standard check.

The live Gaussian example compared the TMB fit, Julia fit and matrix
calculation on 32 records. The log likelihoods differed by at most
1.21 × 10⁻¹³ under ML and REML. With shared responses, the R and Julia
decisions agreed for 16 univariate and five correlation candidates.

## Tests of the tests

The four-pair example in `test-calibrated-confset.R` has structured
correlation 8/√221. Replacing one trait by pure within-pair contrasts
makes that correlation undefined. The Tweedie test checks whether a
formula reaches bridge dispatch regardless of a local Julia installation.

## What did not go smoothly

A phylogenetic REML fixture stopped near correlation 1 on both main
and this branch. The test now uses three deterministic starts and the
existing BFGS fallback. It still requires optimizer code zero and checks
the boundary diagnosis separately. The default single start can still
stop there. After the last test edits, only groups 7 and 8 needed a rerun.
Both passed. The one documentation skip in a changed test file
passed in a source checkout with and without the Julia path set.

## Consistency audit and next steps

The search `rg -i 'calibrated_confset|calibrated_correlation_set|bootstrap.calibrated'`
across the README, internal roadmap, NEWS, known limitations, grammar
guide and vignette, and pkgdown index found the two reference entries.
Separate help pages state the limits. A finite variance grid leaves values above its
largest candidate untested. No change to the formula grammar was needed.

Keep #2303 open. Independent simulations must measure coverage at the
true value and audit full sets for width and availability. The comparisons
here condition on the supplied model.
