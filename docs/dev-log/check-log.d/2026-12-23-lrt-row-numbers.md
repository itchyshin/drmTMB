# Likelihood-ratio row check: row numbers and a warning when unconfirmed

Reader: the next reviewer of `anova()` or `lrt_boundary()` on fits that
dropped rows.

Goal (#1661): two fits to different rows were still tested when no compared
value differed, that is with tied responses and no shared predictor, or with
`drm_control(keep_model_frame = FALSE)`.

Fix. `drm_abort_unless_same_likelihood_rows()` keeps the value check on the
response and the model frames and then asks whether one of the two models would
be the same fit on the rows of the other (`drm_fit_holds_on_rows()`): the rows
of the other fit hold the same response and the same values of every data
column that the model reads, as a set of rows. This uses `model$input_data`.

- Yes for either model: the statistic is valid, whatever the row order, names or
  ties. Accepted without a warning.
- No for both, or a variable that both read differs: refused
  (`drmTMB_lrt_row_mismatch`).
- Not known (`keep_data = FALSE`, or a variable that is not in the other data
  frame): equal informative row names are accepted, different row numbers in one
  row order are refused, and otherwise there is a warning
  (`drmTMB_lrt_rows_unconfirmed`), unless nothing speaks against the same rows and
  no compared row occurs twice.

Evidence, Totoro, R 4.6.1: `b ~ poly(x, 2)` on sites a, c against `+ w` on
sites b, c was tested with chi-square -4.67 (right value 0.08) and is refused
now, and so is `b ~ x` against `b ~ x + w` with `keep_model_frame = FALSE`. Sixteen
valid comparisons of filtered, sorted, merged, renumbered and tibble copies give
the reference value and no warning.

Claim boundary. An object that is matched to rows by position and is not a data
column, such as a matrix in `meta_V(V = V)`, is not compared. With
`keep_data = FALSE` two fits to different rows whose compared rows are all
distinct can pass without a warning when no row names or numbers differ.
`lrt_boundary()` on Julia fits checks only the number of observations.
