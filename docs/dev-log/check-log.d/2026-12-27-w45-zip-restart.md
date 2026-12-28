# Zero-inflated Poisson restarts (#2153)

Run `demo("zip-restart", package = "drmTMB")` after installation.
On the 80 rows in `inst/extdata/zip-restart.csv`, R and Julia both
returned a log-likelihood of -90.4223960153. Starting the group SD at
1 also gave a converged fit, with a lower log-likelihood of -90.681070.
The regression test allows the local solutions to differ across platforms.

To reproduce the Julia reference, run the following from DRModels.jl
at `05c6645776d3` with its test dependencies available.

```julia
include("test/test_issue_1371_zip_ri.jl")
data = (; y = _I1371_Y, x = _I1371_X, g = _I1371_G)
fit = drm(bf(@formula(y ~ x + (1 | g)), @formula(zi ~ x)), Poisson(); data)
@show fit.converged loglik(fit) fit.coefnames fit.theta fit.vcov
@show DRModels._zi_re_loglik_at_theta(fit)
```

The R test compares the four regression coefficients and log SD in
that order. It also checks the full covariance matrix and reconstructs
the Laplace approximation from the probability masses and group modes.
See the [test results](../after-task/2026-12-27-w45-zip-restart.md).
