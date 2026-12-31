# After Task: beta-binomial phylo/relmat q1 intercepts (#1282)

## Goal

Admit one unlabelled q1 `phylo()` or `relmat()` intercept on `beta_binomial()` `mu`, matching the DRM.jl BetaBinomial phylo cell and the existing drmTMB structured plumbing already used by beta-binomial `animal()`.

## Implemented

`drm_build_beta_binomial_spec()` now extracts `phylo()` and `relmat()` before the phase-1 structured-marker gate. The family validator admits only an unlabelled intercept-only term and one provider at a time. `phylo()` combines with ordinary `mu` terms and `relmat()` with one ordinary intercept and complete responses. The C++ `model_type == 14` field and `make_tmb_data()` phylo block were already wired for animal intercepts, so the R extractor was the missing gate. The TMB report now also emits `sd_phylo`, matching the other structured families.

A follow-up commit on the same branch corrected two faults that the first version shared with the older `animal()` route:

- The C++ block multiplied the field by the constant SD although the prior already gave it that SD. The reported SD was therefore the square root of the fitted one. The likelihood maximum was unaffected.
- `has_structured_mu_effect()` did not list `beta_binomial`, so `fitted()`, `predict()` and residuals left the structured effect out. `emmeans` support, which refuses structured `mu` effects, now refuses these fits too, as it does for structured `mu` effects in Gaussian, Gamma, beta, Poisson and NB2 models.

After review, a further commit:

- added `beta_binomial` to `has_phylo_mu_effect()`, so `check_drm()` gives the `phylo_mu_replication` and `phylo_mu_diagnostics` rows for these `phylo()` fits;
- corrected two refusal messages, which still called structured effects planned and offered an `animal()` slope that is not available;
- replaced "the same limits as `binomial()`" by the limits themselves. `binomial()` admits more: correlated and labelled ordinary terms next to `phylo()`, SD formulas for `phylo()` and `relmat()`, and an SD formula for the ordinary effect next to either, such as `phylo(1 | id) + (1 | site)` with `sd(site) ~ z`;
- stated in NEWS that a saved constant-SD `animal()` fit from an earlier version gives wrong fitted values, not only a wrong SD.

After a second review, another commit:

- corrected the refusal of `sd(site) ~ z` next to `phylo()` or `relmat()`. It said that the formula cannot target `phylo()`, although it targets `(1 | site)`. With `animal()`, the refusal of the ordinary term now comes first;
- stated in NEWS that the wrong constant SD of `animal()` fits also made the SD's standard error, its Wald and profile intervals, `ranef()` and `simulate()` wrong, and that `simulate(re.form = NULL)` left the effect out in all `animal()` fits;
- said in the help page and the other texts that `sigma` can have one ordinary random intercept or slope when `mu` has fixed effects only, and named the `animal()` intercept there.

After a third review, a text-only commit:

- stated in NEWS that the wrong results of `animal()` fits also reached bootstrap intervals of every parameter and `anova(test = "bootstrap")` p-values, which both use `simulate()`;
- replaced "as it does for the other families" for the `emmeans()` refusal by the families that were run. `student()` with a spatial `mu` effect still returns a table;
- added the beta-binomial intercepts to the `phylo()` and `relmat()` rows of `vignettes/structural-dependence.Rmd`.

## Mathematical Contract

The structured contribution is the same q1 Gaussian field already used by beta-binomial `animal()`:

```text
logit(mu_i) = X_mu[i, ] beta_mu + u[g(i)]
u ~ N(0, sd_struct^2 Q^{-1})
```

With `sd(id, level = "animal") ~ z` the field has unit scale and is multiplied by the group's SD instead.

`Q` comes from the phylogenetic tree or the supplied relatedness matrix. Public `sigma` remains extra-binomial variation.

## Files Changed

- `R/drmTMB.R`
- `R/family.R`
- `R/methods.R`
- `NEWS.md`
- `inst/extdata/env-skip-census.tsv`
- `src/drmTMB.cpp`
- `man/beta_binomial.Rd`
- `tests/testthat/test-betabinom-phylo-relmat-1282.R`
- `tests/testthat/test-beta-binomial-structured-refusal.R`
- `docs/design/01-formula-grammar.md`
- `docs/design/02-family-registry.md`
- `docs/design/03-likelihoods.md`
- `docs/dev-log/known-limitations.md`
- `vignettes/distribution-families.Rmd`
- `vignettes/formula-grammar.Rmd`
- `vignettes/model-map.Rmd`
- `vignettes/proportion-beta-binomial.Rmd`
- `vignettes/structural-dependence.Rmd`
- `docs/dev-log/check-log.d/2026-12-25-betabinom-phylo-relmat-1282.md`
- this report

## Checks Run

Reproduction on `origin/main` (`99bb72f65`): both `phylo(1 | sp, tree = tree)` and `relmat(1 | sp, K = K)` aborted with `Structured-effect syntax is planned, not implemented` and named drmTMB issue 1282.

After the first version, the same intercept formulas fit. Its targeted tests used `OPENBLAS_NUM_THREADS=1`, `OMP_NUM_THREADS=1`, and `TMB::openmp(1)`:

- `test-betabinom-phylo-relmat-1282.R`: 33 pass
- `test-beta-binomial-structured-refusal.R`: 7 pass
- remaining `test-beta-binomial*.R` plus missing-predictor beta-binomial files, `test-binomial-phylo.R`, and `test-beta-relmat.R`: all pass
- total: 296 pass, 0 fail, 0 skip, 0 error

After the follow-up (R 4.6.1, Linux server, one thread per process):

- On main, an `animal()` fit with a true SD of 0.4 reported 0.602; the equivalent `sd(id, level = "animal") ~ 1` fit had the same log-likelihood and SD 0.362, which is 0.602 squared.
- DRModels.jl on Julia 1.10, `phylo()` with constant `sigma`, same 64 rows and tree: log-likelihood -144.883262 in both; coefficients, log `sigma` and log SD agree to about 1e-9. The values are stored in the test file.
- 20 simulated data sets per provider (150 groups, 8 rows of 20 trials, true SD 0.4): mean estimated SD 0.373 for `phylo()` and 0.396 for `relmat()`; all 40 fits converged.
- 99 test files (every file naming `beta_binomial`, the binomial structured files, `test-beta-relmat.R` and the skip census) ran with 0 failures and 0 errors; 31 tests skipped, mostly because they need Julia.

After the review commit (same server and settings):

- 187 test files ran with 0 failures and 0 errors; 45 tests skipped, mostly because they need Julia. The files are the 99 above plus every file that names `beta_binomial`, `check_drm`, one of the edited vignettes or design notes, or the phase-1 refusal.
- Constant-SD `animal()` fit saved with main and opened with this branch: SD 0.664 against 0.441 from a refit (0.664 squared), and link values up to 0.43 away from the refit. A saved fit with `sd(id, level = "animal") ~ w` gave the same values as its refit.

After the second review commit (same server and settings):

- 190 test files ran with 0 failures and 0 errors; 45 tests skipped, mostly because they need Julia. The files are the 187 above plus those that name `distribution-families`, `02-family-registry` or "scale random effects". The text of `man/beta_binomial.Rd` is identical to what roxygen2 gives for `R/family.R`.
- One constant-SD `animal()` fit (40 animals, true SD 0.5) on main and on this branch: SD 0.713 and 0.508; Wald interval 0.618 to 0.865 and 0.373 to 0.729; profile interval 0.602 to 0.838 and 0.363 to 0.702; `ranef()` of the first animal -0.451 and -0.321, where -0.321 is what enters the linear predictor in both; mean between-animal SD of 100 default simulations 0.172 and 0.139, against 0.139 in the data.
- The same data with `sd(id, level = "animal") ~ w`: `ranef()`, intervals and default simulations are the same on main and here; only the results that left the effect out differ.

After the third review (same server and settings, main and this branch side by side, 40 animals, true SD 0.5):

- Constant-SD `animal()` fit, `confint(method = "bootstrap", R = 100, seed = 11)`: the `mu` intercept interval is -0.519 to 0.252 on main and -0.440 to 0.142 here. Its Wald and profile intervals for the fixed effects are identical on both.
- `anova(test = "bootstrap", nsim = 99, seed = 5)` for an added noise covariate: p = 0.42 on main and 0.46 here.
- `sd(id, level = "animal") ~ w`: default bootstrap intervals are identical; with `bootstrap_re_form = NULL` they differ.
- `emmeans()` on `relmat()` fits refused for `gaussian()`, `Gamma()`, `beta_family()`, `poisson()` and `nbinom2()` on main and here; `student()` with `spatial()` returned a table on both.
- `drm_phylo_penalty(sd_u = 0.05, sd_alpha = 0.01)` leaves a `beta_binomial()` `phylo()` fit at its ML SD with `fit$phylo_penalty` equal to 0, while the Gaussian SD drops from 0.57 to 0.012.

## Tests Of The Tests

The new tests failed on `origin/main` because the intercept formulas aborted. The final test file passes on this branch (107 expectations). It gives 38 failures and 1 error against the first version, and 11 failures and 10 errors against main. The two tests added after the first review gave 6 failures before that review's commit, and the test of the `sd(site)` refusal gave 6 failures before the second one. Fence tests still refuse slopes, labels, unsupported ordinary random effects with `relmat()`, and two providers at once. With an identity matrix, `relmat()`, `animal()` and `phylo()` must reproduce the ordinary `(1 | id)` fit. A plain beta-binomial fit keeps `has_phylo_mu = FALSE`.

## Consistency Audit

Status inventory patterns:

```sh
rg -n "meta_gaussian|tau ~|rho ~|meta_known_V\\([^V]|meta_known_V\\(V = V\\).*(current|preferred|stable|default)" .
rg -n "beta-binomial phylo|phylo\\(\\) and relmat\\(\\) are deferred|other structured effects remain open" README.md docs/dev-log/internal-roadmap.md docs/dev-log/known-limitations.md docs/design/01-formula-grammar.md vignettes/formula-grammar.Rmd R/family.R man/beta_binomial.Rd
```

The generated capability ledger still under-claims several already-fitted structured routes, including binomial phylo; it was not regenerated in this slice. Its table `vignettes/includes/capability-ledger-family-map.md` therefore still lists `phylo`, `relmat` and `animal` as not supported for `beta_binomial()`.

## GitHub Issue Maintenance

This work refs #1282. The issue stays open until a maintainer decides the draft PR is ready. No issue comment was posted.

## What Did Not Go Smoothly

The original refusal fixture used `ape::rtree()`, which is not ultrametric. That was invisible while the phase-1 gate fired first. After admission, the fixture had to switch to `ape::rcoal()`. The animal C++ block reported `log_sd_phylo` but not `sd_phylo`, so the first new tests had to read `sdpars` until the report was added.

## Team Learning

When a family already has one structured provider, check whether later providers are blocked only by extraction. A recovery test that checks only the fixed effects cannot see a wrong random-effect SD; compare with the ordinary `(1 | id)` fit under an identity matrix. A refusal pin that never reaches tree validation can hide an ultrametric requirement.

## Known Limitations

This slice is point-fit only. Structured slopes, labels, q2/q4 fields, spatial terms, simultaneous providers, phylogenetic or relmat direct-SD formulas, SD formulas for an ordinary effect next to `phylo()` or `relmat()`, Julia bridge parity, intervals, and coverage remain deferred.

Not fixed here, seen on main: `tweedie()` with `phylo()` and zero-inflated `poisson()` with `spatial()` also leave the structured effect out of `predict()`; and `beta_binomial()` with `animal(1 + x | id)` stops with an internal error although the `animal()` validator, shared with `beta_family()`, offers that form. `check_drm()` also gives no phylogenetic rows for `binomial()` with `phylo()`, and it gives an `animal_mu_diagnostics` error row for a healthy `beta_binomial()` fit with `sd(id, level = "animal") ~ w`. `penalty = drm_phylo_penalty(...)` is accepted and has no effect for `beta_binomial()`, although the fit is labelled MAP.

## Next Actions

Keep the draft PR unmerged until review. A later slice can add phylo/relmat direct-SD formulas if recovery evidence is collected.
