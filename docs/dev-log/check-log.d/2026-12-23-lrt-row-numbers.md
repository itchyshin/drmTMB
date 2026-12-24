# Likelihood-ratio row check: row numbers and a warning when unconfirmed

Reader: the next reviewer of `anova()` or `lrt_boundary()` on fits that
dropped rows.

Goal (#1661): two fits to different rows were still tested when no compared
value differed, that is with tied responses and no shared predictor, or with
`drm_control(keep_model_frame = FALSE)`.

Fix. `drm_abort_unless_same_likelihood_rows()` keeps the value check and then
uses `model$keep`, the logical vector of input rows each fit kept, which
survives `keep_data = FALSE` and `keep_model_frame = FALSE`:

- equal row names of the kept rows that are not just `1..n`: the same rows,
  whatever the row numbers (a sorted copy, `na.omit(data)`);
- inputs with the same number of rows in the same order and different kept row
  numbers: refused (`drmTMB_lrt_row_mismatch`). The order is known to differ
  when a row number kept by both fits holds different compared values;
- otherwise, when rows were dropped from inputs of different sizes or in a
  different order, or the row names differ (`data[-3, ]` and `data[-4, ]`):
  warning `drmTMB_lrt_rows_unconfirmed`.

Rows dropped by `na.omit()` are read from the `na.action` attribute of the
data, so `data` and `na.omit(data)` share one numbering, also when the
incomplete rows are the last ones. The attribute is used only when the row
names agree with it. Numbers are not compared with other row names (`mtcars`
and `as_tibble(mtcars)`).

Evidence, Totoro, R 4.6.1, installed package:
`tests/testthat/test-fix-1661-lrt-row-identity.R`. A sorted copy of 50 rows
with two missing responses: chi-square 0.006755280831, equal to the comparison
on one data frame; it was refused in an earlier state of this branch.

Claim boundary. Tied rows that differ between two fits whose data are in a
different order give the warning and not the refusal, unless row names settle
it. Two data frames of one size with the same kept row numbers and row names
`1..n` (tibbles) that hold different rows with equal compared values still pass
silently; nothing stored in the fits can tell them apart. `lrt_boundary()` on
Julia fits checks only the number of observations.
