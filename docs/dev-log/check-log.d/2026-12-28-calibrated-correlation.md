# Experimental calibrated Gaussian structured correlation

The private drmTMB branch exposes `calibrated_correlation_set(Y, X, K, grid)`
as a separate experimental option. Use a complete paired Gaussian response,
a common full-rank design and one aligned record kernel. The model uses
REML with a two-by-two structured trait covariance P and an independent
trait covariance Q. Other DRM interval entry points retain their defaults.

For each candidate the fit fixes the structured correlation and refits
the two structured scales and Q. The parameterization represents both
correlation endpoints exactly. A qualifying zero structured scale leaves
correlation undefined and skips its bootstrap. A numerical search that
cannot distinguish a weak positive variance from an exact zero face
remains unresolved. If a candidate exposes a lower negative log likelihood
than the fitted free baseline, the observed set is withheld.

```r
result <- drmTMB::calibrated_correlation_set(Y, X, K,
                                           grid = seq(-1, 1, .5), nsim = 39L)
result$tests
```

The per-candidate table includes the likelihood ratio, bootstrap p-value
bounds and counts for failed or skipped refits. More than 5% failed refits
produce an unresolved decision. The returned components approximate the
retained grid points.

The installed-package check replays the shared R and Julia response panels,
runs its own simulated draws and exercises missing responses, misaligned
record names and exact zero structured variance. The dense likelihood
and hand-checked endpoints are in the private bivariate validation lane.
Empirical coverage and width remain separate validation tasks.
