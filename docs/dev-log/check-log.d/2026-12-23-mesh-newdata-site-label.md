# predict(newdata) with a new site label on a mesh fit

Reader: the next reviewer of #1991.

Finding. A `spatial(1 | site, mesh = mesh)` fit is not indexed by `site`: the
field has one value per mesh vertex, the fitted rows reach it through their row
names (`mesh$alignment_ids`), and `site` only has to exist as a column
(`validate_gaussian_mesh_spatial_term()`). `predict(newdata = )` does not use
coordinates either: it returns the fixed-effect value. So a new label is not an
unknown level of the field, and it is not refused. What changed: the fit keeps
the fitted labels (`mesh_spatial_mu$group_levels`), `predict(newdata = )` gives
a message of class `drmTMB_newdata_mesh_label_message` when `newdata` holds a
label the fit did not see, and the help of `predict()` says what is returned.

Open choice for the maintainer: refuse such a label with
`drmTMB_newdata_group_level`, as for `coords`, `phylo()`, `animal()` and
`relmat()` terms, for one uniform rule. The code change would be to call
`drm_abort_unknown_group_levels()` in `drm_inform_newdata_mesh_labels()`.

Also measured, not changed: on a Gaussian mesh fit `predict(fit)` and
`fitted(fit)` for the fitted rows equal `X %*% beta` and leave out the fitted
field (`fit$random_effects$spatial_mu$projected`). In a 30-row example the SD
of `residuals(fit)` was 1.108 and the SD of `y - fitted - projected` was 0.125.

Tests: `tests/testthat/test-mesh-contract.R`, 54 passed; the new test fails
before the fix.
