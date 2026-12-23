# Likelihood-ratio row check: row numbers and a warning when unconfirmed

Reader: the next reviewer of `anova()` or `lrt_boundary()` on fits that
dropped rows.

Goal (#1661): two fits to different rows were still tested when no compared
value differed, that is with tied responses and no shared predictor, or with
`drm_control(keep_model_frame = FALSE)`.

Fix. `drm_abort_unless_same_likelihood_rows()` keeps the value check and then
uses `model$keep`, the logical vector of input rows each fit kept, which
survives `keep_data = FALSE` and `keep_model_frame = FALSE`:

- inputs with the same number of rows and different kept row numbers: refused
  (`drmTMB_lrt_row_mismatch`);
- same number of rows, same kept row numbers, but different row names of the
  kept rows (`data[-3, ]` and `data[-4, ]`): warning
  `drmTMB_lrt_rows_unconfirmed`;
- inputs with different numbers of rows: silent only when the kept rows have
  the same row names and those are not just `1..n` (`data` and
  `na.omit(data)`); otherwise the same warning.

Evidence, Totoro, R 4.6.1, installed package:
`tests/testthat/test-fix-1661-lrt-row-identity.R`, 54 passed; on the code
before the fix 4 tests fail. The second example of the issue comment of 23
December (no shared predictor) returned a test before and is refused now.

Claim boundary. Two fits to the same rows in a different order, each with
rows dropped by missing values, are now refused although the rows agree. Two
data frames of one size with the same kept row numbers and row names `1..n`
(tibbles) that hold different rows with equal compared values still pass
silently; nothing stored in the fits can tell them apart.
