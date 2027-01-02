# Group SD intervals near zero, Wave 65

[Issue #2095](https://github.com/itchyshin/drmTMB/issues/2095) asks how
refit failures affect four interval methods. Follow the
[paired example](../../../tools/drmjl-parity/sd-intervals/README.md) to
regenerate the responses, raw convergence table and numerical comparisons.

I ran R 4.6.1, TMB 1.9.25, JuliaCall 0.17.6 and Julia 1.12.6 on Totoro,
one core per process. The source pins were drmTMB `a16ca1732` plus this
change and DRModels.jl `d2e9e6715`. Times are in seconds.

| Engine | First fit or first use of each path | Remaining rows | Warm time |
| --- | ---: | ---: | ---: |
| TMB | 0.35 | 1,993 | 496.48 |
| Direct Julia | 83.79 | 1,991 | 6.25 |
| R bridge | 94.10 | 1,993 | 42.70 |

The bridge checks the free fit only. Direct Julia counts the first
zero, positive and percentile rows as startup. These timings describe
different workloads. TMB used a local build with optimization disabled.

| Paired quantity | Rows | Absolute difference below |
| --- | ---: | ---: |
| TMB and direct Julia free log likelihood | 1,994 | 4.99e-9 |
| TMB and bridge free log likelihood | 1,994 | 4.99e-9 |
| TMB and direct Julia constrained log likelihood | 1,760 | 1.50e-10 |
| Twice the free minus constrained log likelihood | 1,760 | 9.97e-9 |
| Group SD away from zero | 1,556 | 6.89e-10 |

TMB initially missed the gradient check on draws 570 and 1736. I refit
those two rows after adding a Newton step that requires positive curvature
and improvement in the gradient without increasing the objective. Both
passed the original 1e-4 threshold. I repeated the comparison with the
two updated rows. The 44 observed likelihood ratios and 1,716 simulated
ratios agreed within the 1e-6 tolerance.

The zero-variance score and reduced likelihood supported 438 boundary
rows. Both Julia paths flagged all 438. TMB flagged 437 and reported
convergence on row 1273. Of the 438, 28 were repeats of the observed data
across candidate values. Withholding the other 410 made 11 calibrated
and 24 percentile decisions unresolved across the 44 tested grid points.
Four observed group SDs were zero, leaving Wald intervals unavailable.

On 50 rows with responses and SDs divided by 2^20, direct Julia preserved
the fit flags. The largest change in a likelihood ratio was below 8e-13.
The rescaled TMB and Julia likelihood ratios differed by less than 4.8e-9.

R CMD INSTALL succeeded. Seven testthat files passed 909 assertions
on Totoro in 46.75 seconds without warnings or skips. The new file
accounted for 377 assertions. The other six covered basic bootstrap
intervals, profile interpolation and ties, Gaussian random intercepts,
Gaussian Julia accessors and Julia group SD labels.
