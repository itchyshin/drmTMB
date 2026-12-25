# update(): objects that live where the fit was made

Reader: the next reviewer of `update.drmTMB()`.

Goal (PR 2046, not merged; its two cases): after `update(fit, data = dat)`
inside a function, a second `update()` failed with "object 'replacement' not
found"; `update()` on a fit made inside `local()` failed when the control
object lived there.

Fix. `update()` still evaluates the stored call where it is called
(`stats::update.default()` rule), and an argument given to `update()` is looked
up only there. `drmTMB()` records which objects each argument was built from
(`model$call_record`, `drm_call_record()`). When one of them cannot be seen from
where `update()` is called, the whole argument is replaced by the value the fit
was made with (`drm_update_stored_arguments()`): the data from
`model$input_data`, the weights from `model$input_weights`, the stored formula with
the objects it names, and the evaluated control, family and other arguments.
Nothing is looked up again in the environment of the fit. An earlier state of
this branch did that and refitted other data without a message when a loop or a
later assignment had changed the object.

A function does not count as an object for a name used as a value, because `data`
and `df` are functions on the search path. Arguments and formula objects are
recorded only when they cannot be seen from the global environment, so that fits
made at top level do not grow. With `keep_data = FALSE` the data and weights are not
stored and `update()` stops (`drmTMB_update_object_not_found`).

Objects that belong to rows by position (weights, the `V` of `meta_V()`, a mesh,
coordinates without one named row per group) come from the fit only together with
its data (`drm_update_check_rows()`); otherwise `update()` stops
(`drmTMB_update_rows_unmatched`). Before this check, `update(f, data = B)` with
`weights = d$w` made in a function paired the old weights with a bootstrap sample
of equal size: slope 0.366, where a fit with the right weights gives 1.076. The
check also covers stored data next to weights or a `V` that changed since. Names
inside `data =` are now always treated as objects, so `data = D[D$g == g, ]` in a
loop over `g` uses the stored data.

Not taken from PR 2046: its test expected `update(fit)` to use the data of the
fit's environment when the caller holds another object of the same name. Under
the documented rule the caller's object is used, and the tests say so.

Limit: Julia fits have no record; their stored call is evaluated as before.

Tests: `tests/testthat/test-update-drmTMB-1882.R`.
