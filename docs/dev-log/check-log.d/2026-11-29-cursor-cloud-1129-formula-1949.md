# 2026-11-29 cursor-cloud-1129 formula coercion (#1964, refs #1949)

Reader: a contributor checking why `stats::as.formula(bf(y ~ x, sigma ~ z))` still raised `invalid formula` after option B.

## Cause

Option B keeps coercion of a `drm_formula` to the location formula and does not add `formula.drmTMB()`. The implementation exported only `as.formula.drm_formula()`. On R 4.3.3, `stats::as.formula()` is not an S3 generic. It calls `formula(object, env = baseenv())`, which reached `formula.default()` and stopped with `invalid formula`.

## Fix

`formula.drm_formula()` returns the primary location formula (`mu` or `mu1`) with the response on the left-hand side. `as.formula.drm_formula()` calls that method. `formula()` on a fitted `drmTMB` object is unchanged.

No merge commit: the branch already contained `2c76be050`.
