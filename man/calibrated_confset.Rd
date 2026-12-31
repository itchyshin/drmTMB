\name{calibrated_confset}
\alias{calibrated_confset}
\title{Experimental calibrated Gaussian variance confidence sets}
\usage{
calibrated_confset(y, X, K, target = c("variance", "repeatability", "icc"),
  grid, reml = TRUE, level = 0.95, nsim = 399L, seed = 1L, draws = NULL)
}
\arguments{
\item{y}{Complete numeric response vector.}
\item{X}{Full-column-rank numeric fixed-effect design with one row per response.}
\item{K}{Aligned symmetric positive semidefinite kernel for one random intercept.}
\item{target}{Structured variance or its share of the sum of the structured and independent variances. In this model ICC and repeatability are the same share.}
\item{grid}{Increasing finite candidates starting at zero. A ratio grid ends at one.}
\item{reml}{Use restricted maximum likelihood. Set to false for maximum likelihood.}
\item{level}{Nominal test-inversion level.}
\item{nsim}{Number of simulated responses per qualified candidate.}
\item{seed}{Nonnegative integer seed.}
\item{draws}{Optional list of matrices with one column per supplied response draw and one matrix per candidate.}
}
\description{
Fits the Gaussian covariance a K + b I, with nonnegative structured and
independent variances a and b. Each candidate determines a constrained fit.
Simulations from that fit calibrate its likelihood-ratio test.
}
\details{
Use a kernel diagonal of one to interpret repeatability as a variance share
of the observation at each unit. The experimental likelihood requires a
positive definite observation covariance. If a ratio of one gives a singular
covariance the candidate is unresolved. Both variances zero leave the ratio
undefined. The supported model has one random-intercept kernel and constant
independent variance. Known sampling variance and bivariate correlation
require separate adapters.
}
\value{
A list with the numerical set components, estimate, and candidate decision
table including likelihood ratios, bounds on the bootstrap p-value and fit
status. A finite variance grid leaves larger candidates untested. Statistical
coverage of full intervals and inference after model selection require
separate validation.
}
