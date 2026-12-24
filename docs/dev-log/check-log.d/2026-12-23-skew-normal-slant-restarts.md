# Skew-normal slant reruns

Reader: the next reviewer of a `skew_normal()` fit that reports slant 0.

Goal: a `skew_normal()` fit with `(1 | g)` stopped at `nu = 0` (the Gaussian
fit) with optimiser code 0 and status `"converged"` although a better optimum
existed.

Cause. `skew_normal()` uses the mean and SD parameterisation, in which the
score in `nu` is exactly zero at `nu = 0`. `skew_normal_nu_start()` starts the
slant at 0.1 to 5 in absolute value with the sign of the sample skewness of the
fixed-effect residuals. With a constant `sigma` and `nu` and no random effect
no fit was affected (0 of 120). With `(1 | g)` those residuals still contain the
group effects, the sign can be wrong, and `nlminb()` then walks down to
`nu = 0` and stops (trace on `sk.csv`: start 0.325, end 0.0014, true optimum
-1.441). There was no restart mechanism to reuse, only the start rule.

Fix. `drm_fit_spec()` now wraps the fit (`drm_fit_spec_once()`). For a
skew-normal fit that estimates `nu`, no user `start` and `multi_start = 1`, it
reruns from the first fit's estimates with the `nu` intercept at +2 and -2 and
keeps a rerun only if its log-likelihood is higher by more than `1e-5`, the
optimiser converged and no fitted slant exceeds 100 in absolute value
(`drm_skew_normal_slant_restarts()`). `convergence_status()` is not used for the
choice, because it reads the standard errors and the chosen fit would then
depend on `se`. When `nu` has no intercept (`nu ~ 0 + f`) the reruns start from a
constant slant; setting only the first coefficient left 15 of 15 data sets
stuck, 1.7 to 12.4 log-likelihood units below `nu ~ f`. A clearly better rerun
that is turned down gives the warning `drmTMB_slant_restart_rejected`.

Evidence, Totoro, R 4.6.1, installed package, 240 simulated data sets
(`n = 200`, 20 groups, true slant 0 or 1, with and without `(1 | g)`, each
fitted at five response scales):

| | before | after |
| --- | --- | --- |
| `(1 | g)` fits stopped at slant 0 with a better fit at another scale | 19 of 120 | 0 of 120 |
| largest log-likelihood gain from rescaling `y` | 3.107 | 3.2e-10 |
| `(1 | g)` fits with status `"converged"` at scale 1 | 116 | 120 |
| `(1 | g)` fits whose log-likelihood rose at scale 1 | | 26 (none fell) |
| fixed-effect fits changed | | 0 of 120 |
| median time of one `(1 | g)` fit, 8 fits running at once | 0.38 s | 0.94 s |

`sk.csv`: log-likelihood -315.4943 before and -314.4436 after, at scales 1 and
`1e-4`. At scale `1e4` the log-likelihood is -314.4437 before and after, and
the status is `"not_converged"` before and after; that status at a large
response scale is a separate matter and was not changed.

An independent check found the same fault in fixed-effect fits with
`sigma ~ x`, so the reruns now cover every fit that estimates `nu`. Its 900
data sets (`n = 200`; `small` has `n = 60`), counted as stuck when
`|nu| < 0.001` and a better optimum exceeds the fit by more than 0.01:

| design | stuck before | reruns with random effects only | reruns for all | better optimum missed, for all |
| --- | --- | --- | --- | --- |
| `y ~ x` | 0 of 99 | 0 | 0 | 0 |
| `y ~ x`, `sigma ~ x` | 8 of 99 | 8 | 0 | 0 |
| `y ~ x`, `nu ~ x` | 0 of 99 | 0 | 0 | 2 (12 before, largest 0.46) |
| six designs with random effects | 118 of 600 | 0 | 0 | 0 |

No fit has a lower log-likelihood than before. Median time of a fixed-effect
fit: 0.07 s before, 0.21 s after.

Tests: `tests/testthat/test-skew-normal-slant-restarts.R`.

A second check's 360 data sets (nine designs, `n` 50 or 150): the chosen fit is
the same with `se = TRUE` and `se = FALSE` in all 360 (4 differed when the
choice used `convergence_status()`), and none has a lower log-likelihood than
without reruns. Of the 40 with `nu ~ 0 + f`, 25 converged. A separately written
likelihood with nine starts puts the best slant of the other 15 at infinity in
14; in one (seed 5006) slants -3.7 and 3.0 are 0.55 better and were missed,
because both reruns start with one sign for all rows. That fit reads
`"degenerate"`, and `"converged"` with `se = FALSE`.

Not covered: with the response multiplied by 0.001 (residual SD about 0.001)
and `sigma ~ x`, the Hessian can fail and the status is then `"degenerate"`.
`drm_control(start =
)` cannot name a skew-normal `nu` coefficient, because `beta_nu` carries no
names in the start; that was so before and is not changed here.
