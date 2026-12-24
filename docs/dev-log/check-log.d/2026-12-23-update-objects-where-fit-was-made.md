# update(): objects that live where the fit was made

Reader: the next reviewer of `update.drmTMB()`.

Goal (PR 2046, not merged; its two cases): after `update(fit, data = dat)`
inside a function, a second `update()` failed with "object 'replacement' not
found"; `update()` on a fit made inside `local()` failed when the control
object lived there.

Fix. `update()` still evaluates the stored call where it is called
(`stats::update.default()` rule), and an argument given to `update()` is looked
up only there. A name in the rest of the stored call that cannot be seen from
there is bound, in a child of the caller's environment, to its value where the
fit was made: `fit$call_env` (set on a refit by `update()`), else the
environment of the fit's `bf()` formula (`drm_update_eval_env()`). The stored
call is unchanged; the data are not copied into it, unlike in PR 2046.

Not taken from PR 2046: its test expected `update(fit)` to use the data of the
fit's environment when the caller holds another object of the same name. Under
the documented rule the caller's object is used, and the tests say so.

A function does not count as a match for a name used as a value, because `data`
and `df` are functions on the search path. An argument that was not supplied,
or whose value fails, counts as not found and is never forced into an error.

Limit: a fit made by `drmTMB()` directly inside `local()` with a formula
object built elsewhere has no record of the `local()` environment.

Tests: `tests/testthat/test-update-drmTMB-1882.R`; the 4 new tests error before
the fix.
