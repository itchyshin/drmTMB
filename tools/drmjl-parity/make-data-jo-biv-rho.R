# Writes tests/testthat/fixtures/drmjl-parity/data-jo-biv-rho.csv for
# test-parity-jo-lrtest-re-corpairs.R (row jo_corpairs_data). Run from the
# drmTMB root: Rscript tools/drmjl-parity/make-data-jo-biv-rho.R
set.seed(20261205)
n <- 300
x <- round(rnorm(n), 6)
rho <- tanh(0.2 + 0.6 * x)
e1 <- rnorm(n)
e2 <- rho * e1 + sqrt(1 - rho^2) * rnorm(n)
d <- data.frame(
  y1 = round(0.5 + 0.8 * x + e1, 8),
  y2 = round(-0.3 + 0.4 * x + 1.5 * e2, 8),
  x = x
)
utils::write.csv(
  d, file.path("tests", "testthat", "fixtures", "drmjl-parity", "data-jo-biv-rho.csv"),
  row.names = FALSE, quote = FALSE
)
