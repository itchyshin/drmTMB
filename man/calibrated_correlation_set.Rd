\name{calibrated_correlation_set}
\alias{calibrated_correlation_set}
\title{Experimental calibrated structured correlation set}
\usage{
calibrated_correlation_set(Y, X, K, grid, level = 0.95, nsim = 399L,
  seed = 1L, draws = NULL)
}
\arguments{
\item{Y}{Complete numeric response matrix with one row per record and two trait columns.}
\item{X}{Full-column-rank fixed-effect design in the same record order as \code{Y}.}
\item{K}{Symmetric positive semidefinite structured kernel in record order. Use aligned row and column names when supplied.}
\item{grid}{Strictly increasing finite correlation candidates including -1 and 1.}
\item{level}{Nominal confidence level, strictly between zero and one.}
\item{nsim}{Positive number of simulated responses per candidate.}
\item{seed}{Nonnegative integer seed for simulated responses.}
\item{draws}{Optional list of numeric matrices, one per candidate. Each matrix has \code{length(Y)} rows and \code{nsim} columns. Each column contains a complete simulated \code{Y}, stacked by trait. These panels replace generated draws.}
}
\description{
Inverts fitted-null bootstrap likelihood-ratio tests for structured
correlation between two complete Gaussian traits with a common fixed-effect
design. This experimental option uses restricted maximum likelihood (REML).
}
\details{
The record covariance has a structured block P multiplying K and an
independent block Q multiplying the identity. P and Q are two-by-two
positive semidefinite trait covariances. A candidate fixes the correlation
in P and refits the other parameters. Both structured variances must be
positive for the correlation to be defined. A candidate can reach -1 or 1
when the full covariance remains positive definite and the fit qualifies.

The components approximate test inversion on the tested grid. Failed and
skipped fits remain visible in the decision table. Interval coverage and
width require separate validation. This option uses two complete traits,
one supplied kernel and dense operations suitable for small Gaussian
problems. Models with additional covariance structures or known sampling
variance need a separate method.
}
\value{
A list with \code{estimate}, \code{fit_status}, \code{status}, numerical
\code{components}, and \code{tests}. The decision table records candidate
likelihood ratios, bootstrap p-value bounds and failed or skipped draw counts.
}
