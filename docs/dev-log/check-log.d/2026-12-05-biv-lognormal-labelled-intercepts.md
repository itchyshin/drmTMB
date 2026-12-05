# Native bivariate lognormal labelled intercepts

The native ML model now admits one matched labelled intercept across `mu1`
and `mu2`. The Gaussian TMB block supplies the group covariance and the
lognormal likelihood adds the original-response Jacobian. Issue [#2031](https://github.com/itchyshin/drmTMB/issues/2031)
tracks this change, which corresponds to `bx_biv_lognormal_re` in [DRModels.jl #1689](https://github.com/itchyshin/DRModels.jl/pull/1689).

`test-biv-lognormal-labelled-intercepts.R` uses seed 20261203 and 640
response pairs from 80 groups. The native lognormal and Gaussian fits on the
logged responses both converged. The largest absolute difference in fixed
effects, group SDs, group correlation, residual `rho12`, and fitted group
effects was zero in this run. The log-likelihood difference was
-199.292495554902, with absolute Jacobian error `8.50e-12` against the `1e-8`
threshold. Estimated group SDs were 0.8343 and 0.6007, with group correlation
0.5090 and residual `rho12` -0.3646.

The pinned scorecard generator from DRModels.jl `45c69da2da2190913d841ac37da3d7a3a238399e`
independently assigns group labels. Both R models returned `boundary` on its
300 pairs, with group SDs `1.49e-6` and `7.88e-7`. The pinned scorecard
records a Julia refusal, so the row stays red.

The focused run selected `biv-lognormal-labelled-intercepts`,
`biv-lognormal`, `biv-student`, `biv-gaussian`, and
`julia-family-biv_lognormal`. It finished with 1,119 passing expectations,
four existing Gaussian deprecation warnings, and one existing live Julia
engine skip.
`devtools::document(roclets = "rd")` regenerated `biv_lognormal.Rd`.
`pkgdown::check_pkgdown()` passed with Pandoc deprecation messages.
The separate package build and check finished with zero errors, warnings, or
notes using `--no-tests --no-examples --no-manual --ignore-vignettes`.
