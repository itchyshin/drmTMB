# Truncated and hurdle NB2 fitted density

Base drmTMB `8d950ba76517d6edf189fdf96404626fcf546e21`. Studio arm64,
R 4.6.0. The likelihood is unchanged. The fitted density now computes the
conditioning probability from the log zero mass.

## Regression before and after

Run from the package root with the new regression file present. The
original density gives 2 passes and 2 failures. The revised density gives
4 passes.

```sh
Rscript -e '
source("R/family-dpq.R")
library(testthat)
tests <- Filter(function(e) is.call(e) && identical(e[[1]], quote(test_that)) &&
                  grepl("keep finite masses", e[[2]], fixed = TRUE),
                parse("tests/testthat/test-family-dpq-batchC.R"))
stopifnot(length(tests) == 1L)
eval(tests[[1]])
'
```

## Installed R tests

With `R_LIBS_USER` set to the private library and dependency libraries on
the search path:

```sh
R CMD INSTALL --library="$R_LIBS_USER" .
NOT_CRAN=true Rscript -e '
result <- testthat::test_dir(
  "tests/testthat",
  filter = "^(family-dpq-batchC|family-dpq|distributional-outputs|adequacy)$",
  package = "drmTMB", load_package = "installed", reporter = "summary"
)
print(aggregate(cbind(passed, failed, error, warning, skipped) ~ file,
                as.data.frame(result), sum))
'
python3 tools/capability_ledger.py --check
python3 tools/capability_ledger.py --check-c14-receipt-equivalence
```

There were 228 passing assertions, with zero failures, errors, warnings or
skips. The per-file counts were 151 for batch C, 23 for family DPQ, 33
for distributional outputs, and 21 for adequacy. The two capability
ledger checks passed. `Rscript -e 'pkgdown::check_pkgdown()'` found no
problems and emitted Pandoc `--mathjax` deprecation warnings.

## R and Julia comparison

Julia 1.12.6, DRModels.jl `bd730d8227441ea5205c7b9561fecb9bef6eac69`.
Set `julia_root` to that checkout with its project dependencies installed.
This compares the R fitted density to the Julia likelihood at the same
parameters using a log-mass tolerance of `1e-8`. All 12 comparisons passed.
The maximum absolute log-mass difference was `3.55e-15`.

```sh
julia +1.12 --project="$julia_root" --check-bounds=yes -t 1 -e '
using DRModels
@assert startswith(pathof(DRModels), joinpath(realpath(ARGS[1]), "src"))
for mu in (1e-18, 1e-10, 2.0), y in (1, 2)
    normalizer = DRModels._log1mexp(DRModels._nb2_logpmf(1.0, mu, 0))
    mass = exp(DRModels._nb2_logpmf(1.0, mu, y) - normalizer)
    println(mu, " ", y, " ", mass, " ", 0.75 * mass)
end
' "$julia_root" > nb2-julia.tsv
Rscript -e '
expected <- read.table("nb2-julia.tsv",
                       col.names = c("mu", "y", "truncated", "hurdle"))
stopifnot(nrow(expected) == 6L, identical(expected$y, rep(1:2, 3L)),
          identical(expected$mu, rep(c(1e-18, 1e-10, 2), each = 2L)))
params <- data.frame(mu = expected$mu, sigma = 1, hu = 0.25)
truncated <- getFromNamespace("drm_family_dpq_truncated_nbinom2", "drmTMB")()
hurdle <- getFromNamespace("drm_family_dpq_hurdle_nbinom2", "drmTMB")()
delta <- c(log(truncated$d(expected$y, params)) - log(expected$truncated),
           log(hurdle$d(expected$y, params)) - log(expected$hurdle))
stopifnot(all(is.finite(delta)), all(abs(delta) <= 1e-8))
print(max(abs(delta)))
'
```
