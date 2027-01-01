* `lrt_boundary()` now refuses `q > df` and uses the shifted chi-bar-square mixture with a naive `chisq(df)` reference when `df > q`, matching `DRModels.jl` (refs DRModels.jl#2138).
