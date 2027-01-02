# Gaussian row counts and the zero-mean count limit

## 1. Goal

A fitted Gaussian distribution should pair each value with the intended row. A vanishing fitted mean should give a usable positive-count distribution.

## 2. Implemented

Gaussian evaluation accepts one value for all rows, or a whole number of values per row (a vector, a matrix with one row per fitted row, or empty input). It also accepts a grid for a single distribution. At zero mean the positive part of NB2 concentrates at one. The hurdle model retains its zero probability. Invalid probabilities are excluded before correcting discrete quantiles.

## 3a. Decisions and Rejected Alternatives

The current code on main computes positive tails and corrects the inverse at jumps. Keeping that algorithm preserves the nonzero-mean behaviour. The zero-mean case uses the limiting distribution because the untruncated probability of a positive count is zero.

## 4. Files Touched

The code is in `R/family-dpq.R`. The new examples are in `test-w31-family-dpq-parity.R`. The news file and check log describe the affected inputs.

## 5. Checks Run

On Totoro, 683 assertions across eight files passed with no skips or warnings. The examples include a geometric distribution, a zero mean, a grid of probabilities and a hurdle with a probability of one.

## 6. Tests of the Tests

The original tests failed six checks on main. Extra zero-mean tests exposed four more differences. Before the probability guard, a request for probability 1.1 hit a time limit in both NB2 quantile functions. The final test mixes valid, missing and invalid probabilities in a single call.

## 7a. Issue Ledger

The tests cover fitted distributions. Fitting and rounding input counts are separate concerns.

## 8. Consistency Audit

The repair keeps the newer tail calculations on main. Independent review checked the Gaussian grid case and the four truncated and hurdle quantile paths. The change affects reported distributions. It leaves likelihoods and model design unchanged.

## 9. What Did Not Go Smoothly

After the zero-mean repair, the positive CDF stayed at one for every count above zero. The inverse search could never reach a probability greater than one.

## 10. Known Residuals

A zero-mean positive-count distribution here denotes the limit as the mean decreases to zero. Whether a particular fit has an estimable mean is a separate question.

## 11. Team Learning

Check both ends of the probability range and the neighbouring invalid values before using a loop to correct an inverse CDF.

## 12. Cross-Product Coverage

The test run covers Gaussian row checks and the count distribution functions in R. It does NOT cover the Julia engine, new likelihoods or a refit of the comparison studies.
