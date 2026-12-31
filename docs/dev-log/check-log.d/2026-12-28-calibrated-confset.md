# Experimental calibrated Gaussian covariance targets

The explicit `calibrated_confset` call supports one Gaussian random-intercept
kernel with constant independent variance. REML uses orthonormal error
contrasts and the fixed design determinant. ML uses generalized least squares.
The natural variance coordinates allow exactly zero. The existing
interval methods keep their defaults.

The local checks compare the likelihood against a dense Cholesky calculation
and test inversion against DRModels.jl using shared response panels. Check the
candidate table for failures and singular endpoints. A finite variance grid
leaves an unresolved upper tail. Known sampling covariance, bivariate models,
and empirical full-interval coverage have separate validation requirements.
