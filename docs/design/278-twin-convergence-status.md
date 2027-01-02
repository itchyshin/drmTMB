# Twin contract: `convergence_status` predicates

## Reader and purpose

For the next drmTMB / DRModels.jl reviewer implementing or checking
`convergence_status()`. The original three-valued status (FX3b, 16 October
2026) was extended to four values by the adopted convergence rule below. The numeric cuts must
be identical in `R/check.R` and `DRModels.jl/src/convergence_status.jl`.

## Values

`convergence_status()` returns one of `"converged"`, `"not_converged"`,
`"boundary"`, or `"degenerate"` (Julia: the matching `Symbol`s).

**Converged rule (adopted by Shinichi, SHINICHI-1753-1118, for all four
packages, Heywood folded into boundary).** `converged` means an interior
optimum with usable standard errors: the optimiser finished with a finite
log-likelihood; the gradient is near zero on a relative, unit-free test; no
parameter is at a boundary; the Hessian is positive definite and every
standard error is finite and not inflated. The statuses below are warnings,
never errors. An error is reserved for a fit with no finite likelihood at
all.

`is_converged(fit)` and `converged(fit)` are the same boolean: they are
`TRUE` exactly when the status is `"converged"`. A boundary MLE is a valid
estimate, labelled but not treated as an interior optimum; summaries and
ledgers must filter on status, not drop boundary fits (dropping them biases
variance recovery upward). The raw optimiser flag (`opt$convergence == 0` in
R; `fit.converged` in Julia) is a predicate input, not the public answer.

## Fields

`convergence_info(fit)` (R) returns `converged`, `convergence_status`,
`boundary_params` (a data frame with `name` and `kind`; kinds `"re_sd"`,
`"rho12"`, `"re_cor"`, `"heywood"`, `"temporal"`), `pd_hessian`, `max_gradient`,
`optimizer_code` and `optimizer_message`. `max_gradient` reports the Newton step
in SE units (below), not the raw gradient; it is `NA` when no positive-definite
Hessian is stored. `summary()`
carries the same fields.

## Numeric predicates

Evaluated in this order. The first matching row wins. Boundary is tested
before any Hessian step, so a flat Hessian at a boundary does not read
`"degenerate"`. Step 1b is R only so far; DRModels.jl does not have it yet.

| Step | Predicate | Cut | Status |
| --- | --- | --- | --- |
| 1 | Optimiser gate | integer code `0` (R) / `fit.converged` (Julia); a finite log-likelihood strictly above the sentinel `-1e15`; Newton step in SE units `max_i \|(H^-1 g)_i\| / SE_i <= 1e-3`, `SE_i = sqrt((H^-1)_ii)` (decided 19 Nov 2026, CONV-GRADIENT-CUT; R, when the gradient and a positive-definite Hessian are stored, otherwise the test is skipped and steps 5-9 screen the fit) | else `"not_converged"` |
| 1b | Constant response | R, `gaussian`, `student` and `tweedie`: every observed response (weight above 0) is the same value and the fixed location design plus offset reproduces it, or is all zero for `tweedie` (`drm_constant_response()`; #1857, #1875). Not applied with `meta_V()`, a prior or MSPL | `"degenerate"` |
| 2 | Residual correlation | any fitted `rho12` with `\|rho12\| > 0.98` | `"boundary"` (kind `rho12`) |
| 2b | Random-effect correlation | any fitted correlation between random effects with `\|rho\| > 0.98`, the same cut as step 2. This means at or close to the limit, not exactly at it. Temporal correlations are left to step 4 | `"boundary"` (R kind `re_cor`. DRModels.jl applies the same cut and names the correlation, kind `:rho`, only for its `recov` block) (#2083) |
| 3 | Random-effect SD | any fitted random-effect SD, divided by its reference scale, `< 1e-4`. The reference scale is the response SD for identity-link location terms (`mu`, `mu1`, `mu2`) and 1 for link-scale terms, so the cut does not depend on the units of `y` (drmTMB #1751) | `"boundary"` (kind `re_sd`) |
| 4 | Heywood and temporal | residual SD below 1e-3 of the response SD in a temporal model (kind `heywood`); OU decay or AR1 persistence at its limit (kind `temporal`) | `"boundary"` |
| 5 | Geometry screen | R: `drm_mle_nonexistent()` (binomial cone; Poisson/NB2 cone with `s = 1{y > 0}`, `ntr = 1 + s`; unbounded location-scale). Julia: the same Poisson/NB2 cone (`_count_mle_existence_guard`) plus the Gaussian all-sigma collapse already in `_nondegenerate_fit`. | `"degenerate"` |
| 6 | Covariance | `vcov` is a square matrix, every entry finite, and positive definite (R: `sdr$pdHess` when SEs were requested; Julia: `isposdef(Symmetric(V))`) | else `"degenerate"` |
| 7 | Finite SEs | every diagonal SE `sqrt(diag(V))` is finite | else `"degenerate"` |
| 8 | Inflated SE | a finite SE is inflated when, with `SE_i* = SE_i / s_i` (`s_i = sd(y)` for identity-link location coefficients `mu`, `mu1`, `mu2`; `s_i = 1` for link-scale coefficients, so the rule is unit-free under `y -> c y`), `SE* >= 50` **and** `SE* >= 1000 x median(SE* that are < 50)`. If every finite SE* is `>= 50`: DRModels.jl and the R path for `engine = "julia"` fits take `min(SE*)` as the reference (the min-SE fallback); R native fits flag the fit (23 Dec 2026). R, native fits: `SE_i` is first taken free of the origin and units of the predictors. Both R-only parts are specified in "Inflated SE without the predictor's origin and units" below and are to be ported. | `"degenerate"` |
| 9 | Design rank | any fixed-effect block with `qr(X, tol = 1e-8)$rank < ncol(X)` (R). Julia uses the same `1e-8` absolute tolerance on the stored mean design when it is available. | `"degenerate"` |
| 10 | otherwise | interior, identified, finite-SE optimum | `"converged"` |

Earlier draft (18 Nov 2026) used an uncalibrated relative gradient with cut 1e-3; replaced by the Newton step in SE units, which is unit-free by construction.

## Inflated SE without the predictor's origin and units

Added 23 Dec 2026, R native fits only (`drm_predictor_free_map()`,
`drm_predictor_free_variances()` and `check_standard_errors_inflated()` in
`R/check.R`). To be ported to DRModels.jl `src/convergence_status.jl`; until
then the two packages can disagree at step 8 for a predictor that is not
centred or is in very large or very small units, and for a fit whose SEs are
all 50 or more.

Why. Step 8 read the raw coefficient SEs. With an uncentred predictor the
intercept is the linear predictor extrapolated to predictor = 0, and its SE
is about `|mean(x)| x SE(slope)`. A calendar year (2023, 2024) therefore
tripped the rule in every fit although slope, log-likelihood and slope SE
were right. Multiplying a predictor by 1e-6 tripped it through the slope.
The same accident was also the only thing that caught some separated fits:
see part B.

### Part A: the SEs that are judged

Which rows. In drmTMB the step judges the rows of `vcov(fit)`
(`drm_check_covariance()`), and those are the formula coefficients only: one
row per column of each formula design, labelled `<dpar>:<column name>`
(`mu:x`, `sigma:(Intercept)`, `zi:w`, and the coefficients of `sd()`
formulas such as `sd(g):w`). Random-effect SDs, correlations, ordinal
thresholds and any other entry of the optimiser's parameter vector are not
rows of that matrix and are not judged: a Gaussian REML fit of
`y ~ z + (1 | g)` is judged on `mu:(Intercept)`, `mu:z` and
`sigma:(Intercept)`, not on `log_sd_mu`, and a `cumulative_logit()` fit of
`o ~ z` on `mu:z` alone. The one exception is a temporal fit, where the
matrix is the full fixed-parameter covariance with raw parameter names and
every entry is judged.

For the port: DRModels.jl applies step 8 to every entry of `theta`. Parts A
and B must be applied to the formula coefficients only, with the other
entries left out of the set altogether, both from "is any SE below 50" and
from the median. Otherwise a random-effect SD with a small SE keeps the
"no SE below 50" case from firing on a separated fit, and it shifts the
median reference for every other fit. If DRModels.jl keeps judging the other
entries, that has to be a separate test with its own reference.

Let `V` be the covariance of the coefficients and take each fixed-effect
design block `X` (n rows, p columns; `mu`, `sigma`, `nu`, `zi`, ..., one
block per distributional parameter) with its coefficient rows of `V`, `V_b`.
For column `j` let `lo_j = min`, `hi_j = max`, `m_j = mean` and
`s_j = sqrt(mean((x_j - m_j)^2))` (divisor n) over the n rows, no weights.
Build the p x p matrix `A`, starting from the identity:

1. A varying column (`hi_j > lo_j`): `A[j, j] = u_j`, where
   `u_j = hi_j - lo_j` if the column holds two or three distinct values
   (exact comparison; an indicator, a two-level predictor, or a sum, Helmert
   or polynomial contrast of a three-level factor), and `u_j = s_j` if it
   holds four or more.
2. If the block has a constant column that is not zero (`hi_k == lo_k`,
   `lo_k != 0`), take the first one, `k` (the intercept): `A[k, k] = lo_k`
   and `A[k, j] = m_j` for every varying column `j`.
3. Every other entry stays as in the identity (further constant columns, an
   all-zero column).

Then `SE_i = sqrt(diag(A V_b A'))_i` for the rows of that block. Rows of `V`
that belong to no design block (random-effect SDs, correlations, thresholds)
are not judged in an ordinary fit (see "Which rows"); in a temporal fit they
keep `SE_i = sqrt(V_ii)`. A block is left untransformed, with
`SE_i = sqrt(V_ii)`, when its design is
not a dense numeric matrix with column names, when its rows cannot all be
matched in `V` by the label `<dpar>:<column name>`, or when `V_b` has a
non-finite entry. `SE_i* = SE_i / s_i` with the response scale `s_i` of the
table (identity-link location terms) is applied afterwards, as before.

What the transformed coefficients are: `gamma = A beta`, with
`gamma_j = u_j beta_j` the change in the linear predictor per standard
deviation of column `j` (across the range of a column with two or three
values), and
`gamma_k = lo_k beta_k + sum_j m_j beta_j` the linear predictor at the mean
of every varying column. Replacing column `j` by `a + b x_j` (`b != 0`)
leaves `A V_b A'` unchanged, so the step no longer sees the origin or the
units.

Why two scales. A 0/1 indicator has `u_j = 1` and a standardised predictor
has `u_j = 1` up to the factor `sqrt((n - 1) / n)`, so the commonest designs
are judged on the same slope SEs as before; only the intercept moves, from
the reference point to the mean. An earlier draft of this rule used the range
for every column. That multiplied the SE of a continuous slope by about 5,
raised the median reference with it, and let one fit with an all-success
factor level through (largest SE 1757 against a reference of 2.23, ratio 788).
The standard deviation of an indicator would have the opposite fault: it
shrinks the SE of a sparse level, which is where separation shows. The same
fault appeared with sum and polynomial contrasts of a three-level factor,
whose columns hold three values: scaled by the standard deviation, 11 of
2880 fits with a separated level read `"converged"` (all `beta_binomial()`);
with the range for three values, 1 does, and none of 2325 sound fits changed
status.

### Part B: the cut

With `SE*` from part A, over the finite `SE*`:

1. If at least one `SE* < 50`: `ref = median(SE* that are < 50)`, and a
   coefficient is inflated when `SE* >= 50` and `SE* >= 1000 x ref`
   (unchanged).
2. If no `SE*` is below 50: every coefficient is inflated and the fit is
   `"degenerate"`. This replaces the min-SE fallback.

Why. With the fallback the reference was the smallest SE, so a fit could only
be flagged when its SEs differed by a factor of 1000 among themselves, and a
fit with a single coefficient never. Complete separation makes every SE
huge together: `cbind(s, 6 - s) ~ year` with `beta_binomial()` and `s = 6`
from 2020 on gives SEs 3.8e7, 18804 and 4104 at log-likelihood -3.8e-8, and
`o ~ year` with `cumulative_logit()` gives SE 816248. Before part A the raw
intercept happened to exceed 1000 times the smallest SE in the first case;
with a centred year both read `"converged"` in every earlier version. An SE
of 50 or more on every coefficient, on the link scale or in units of
`sd(y)`, carries no information about any of them.

What stays the same. Steps 5, 6, 7 and 9 are not changed. `A` is invertible
with entries of ordinary size in these units, so a flat direction of the
likelihood (separation, a nearly aliased pair of columns) still shows as a
large `SE_i`.

Limits.

- Each column is treated on its own. A polynomial or an interaction of an
  uncentred predictor (`x`, `x^2` with `x` near 2000) is nearly collinear as
  a set of columns and can still be flagged; centring the predictor is the
  remedy there.
- A slope is judged per standard deviation of its column. A predictor whose
  standard deviation in its own units is above 1 is therefore judged more
  strictly than before, and one below 1 less strictly; nearly collinear
  predictors in such units are flagged a little sooner.
- A column with two or three distinct values is judged across its range
  whatever its balance, a column with four or more per standard deviation; a
  four-level numeric score is on the other side of that line from a
  three-level one. Contrast columns of a factor with four or more levels can
  hold four or more values and are then judged per standard deviation, so a
  sparse separated level under such contrasts can still be missed.
- One separated fit in the 2880-fit contrast grid still reads `"converged"`
  (`beta_binomial()`, sum contrasts, 40 of 160 rows in the separated level,
  largest SE 2971).
- The intercept is judged at the column means. A flat direction that
  involves only the reference level of a factor shows in the level
  coefficients and in the mean, not in a raw intercept SE.

## SD-prior optimiser gate

For the next reviewer of an SD-prior fit's optimiser code.
`drm_sd_prior_check_score()` runs after the optimiser reports success and
before the status table above. It rejects the fit when
`drm_convergence_relative_gradient(gradient, par, objective)` is above
`1e-4` (`drm_twin_relative_gradient_tolerance`):

`max_i(|g_i| * max(1, |theta_i|)) / max(1, |objective|)`.

That cut matches DRModels.jl `_TWIN_RELATIVE_GRADIENT_TOLERANCE` (D4, 17
Dec 2026). At `max|g| = 1e-5`, `|theta_i| <= 1` and `|objective| = 100` the
relative gradient is `1e-7`, so the optimiser code stays 0. The old absolute
cutoff `max|g| > 1e-6` rejected that fit. A non-finite or empty gradient,
and a non-finite or underflowed `exp(2 * eta)` on a targeted `log_sd_mu`,
still set code 1. The status table still cuts the Newton step in SE units
at `1e-3`.

For an R prior fit, the gradient and covariance used for this check belong to
the penalized objective. If either is unavailable, an interior fit is labeled
`"degenerate"`; boundary classification takes precedence. The unpenalized
curvature remains a separate diagnostic. This prior-specific rule requires
separate verification in DRModels.jl.

Previous table (before 18 November 2026): optimiser failure returned
`"degenerate"`, boundary rows came after the Hessian and SE steps (so a
boundary fit with a flat Hessian read `"degenerate"`), the RE-SD cut was an
absolute `1e-4`, and `check_drm()` showed `"boundary"` as a note.

Constants, named the same way in both packages:

```
rank_tol              = 1e-8
inflated_se_floor     = 50
inflated_se_ratio     = 1000
re_sd_boundary        = 1e-4
rho12_boundary        = 0.98
sentinel_loglik       = -1e15
```

When `drm_control(se = FALSE)` or the stored uncertainty status is
`"skipped"`, steps 3–5 are not applied: a successful optimiser with a
finite log-likelihood is `"converged"` unless a geometry screen already
fired. `is_converged(fit, include_hessian = TRUE)` still requires a
positive-definite Hessian.

For an `engine = "julia"` fit, R applies the same table to what crosses
the bridge. Step 1 reads the bridge `converged` key, which DRModels.jl
sets from `fit.converged`, its non-degeneracy test, and
`fit.geometry === :ok` (DRModels.jl #1129); a `:boundary` fit still sends
`true`. Step 5 reads the bridge `convergence_status` key: the bridge does
not ship `fit.geometry` on its own, so a Julia `"degenerate"` fills the
geometry slot. That string also reflects Julia's steps 6 to 8 on the full
bridge covariance, which includes variance-component coordinates (for
example a log phylogenetic SD) that the R object's fixed-effect `vcov`
drops. Step 9 is not applied. A bridge `"not_converged"` is read as `"not_converged"`, and a bridge `"boundary"` outranks an R-side `"degenerate"`. A DRModels.jl without the key leaves step 5
empty, as before drmTMB #1564. For a bridge fit the response is not stored, so the random-effect SD cut keeps reference scale 1 until DRModels.jl ships the same unit-free rule.

The adopted rule lists "dispersion at its limit" under boundary. On the R
engine one case is implemented: a fixed-effect `nbinom2` fit. A row is at
the Poisson limit when its fitted log-sigma is at or below -8 and its excess
variance over Poisson, `sigma^2 * mu`, is below 1e-3. The second condition
keeps a large-count fit with a small but well-estimated sigma `"converged"`.
The fit is `"boundary"` when some `sigma` coefficient is not determined by
the rows away from the limit (a non-zero entry in the null space of the
`sigma` design restricted to those rows). `boundary_params` then has rows of
kind `dispersion`: one named `sigma` for `sigma ~ 1`, where every row must
be at the limit, and otherwise one per undetermined coefficient, for example
`sigma:sprayE` for a group at the limit under treatment coding (#1496).
`confint(method = "wald")` labels those coefficient rows
`wald_at_boundary`. A `sigma` offset, a rank-deficient design and a
non-existent MLE (all-zero counts, or a group of all zeros) are excluded
and stay `"degenerate"`. The two cut-offs are shared with the intercept-only
case; they are a working choice, not a ruling. Limits: a fit that stops
short of -8, `sigma` random effects and every
`engine = "julia"` fit are still classified by the covariance steps (6 to
8). `vcov()`, `summary()` and Wald `confint()` return `NA` for the `sigma`
coefficients that `boundary_params` names, and `predict_parameters()` returns
`NA` standard errors and limits for `sigma` on rows that use them (#1535). The
other coefficients keep their values. DRModels.jl warns when it fits a model in
which every row is at this limit. It gives no warning when only some rows are,
as for one `sigma` group, and in neither case gives the status `boundary` or
names the `sigma` coefficient (DRModels.jl #1072).

A second case on the R engine is the Gaussian limit of a `student` or
`biv_student` fit. The fit is `"boundary"` when every fitted `nu` is above
1000; `boundary_params` then has one row named `nu` of kind
`gaussian_limit`. "Every" matters for `nu ~ x`: rows below the cut still
identify the `nu` coefficients, so such a fit keeps its status. A
rank-deficient design and a non-existent MLE are excluded and stay
`"degenerate"`. The cut of 1000 is a working choice, not a ruling. A wide
spread of fitted `log(sigma)` is a warning only and does not change the
status (#1999). `engine = "julia"` fits are not changed, so the two engines
can differ on a Student fit at the Gaussian limit.

A third case is the lower end of the same range (#2291). The fit is
`"boundary"` when every fitted `nu` is within 1e-6 of 2, where the t variance
diverges; `boundary_params` then has one row named `nu` of kind
`finite_variance_boundary`. The same exclusions apply as for the Gaussian
limit. A published `nu` with a finite `eta` is never exactly 2: it is at least
the next double above 2. DRModels.jl applies the same 1e-6 rule (DRModels.jl
#2093). With `engine = "julia"` the status follows the string that DRModels.jl
returns, so a DRModels.jl without that change still reports the old status.

## Print, summary, and `check_drm()`

Both engines print `convergence_status` on `print()` / `show()`, store it
on `summary()`, and include it in `check_drm()`. In R the
`convergence_status` row is `ok` for `"converged"` and `warning` for
`"not_converged"`, `"boundary"` and `"degenerate"`.

## References

Albert and Anderson (1984); Konis (2007); Haberman (1974); Santos Silva
and Tenreyro (2010). Issues: drmTMB #1554, #1333; DRModels.jl #731,
#1109.
