* Count responses that are whole numbers only up to rounding (for example
  `(1/49)*49`) are now rounded before fitting. Previously the hurdle Poisson
  (silently), hurdle NB2 and zero-inflated NB2 likelihoods treated such a value
  of 1 as a zero, giving wrong estimates and log-likelihood, and the
  zero-inflated Poisson likelihood treated a near-zero positive value as a
  positive count. The zero-truncated families now refuse a value that rounds to
  zero (#2308).
