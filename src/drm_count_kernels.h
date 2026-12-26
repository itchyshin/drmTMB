#ifndef DRMTMB_COUNT_KERNELS_H
#define DRMTMB_COUNT_KERNELS_H

#include "drm_numeric.h"

// Both approximations need bounded inputs even when their result is inactive.
// Use the same strict comparison for the input guards and the final selection.
template<class Type>
Type drm_nb2_select_lt(Type x, Type cut, Type below, Type otherwise)
{
  return CppAD::CondExpLt(x, cut, below, otherwise);
}

template<class Type>
Type drm_nbinom2_log_count_product(Type y, Type alpha)
{
  Type y_minus_one = y - Type(1.0);
  Type sum_j = y * y_minus_one / Type(2.0);
  Type sum_j2 = y * y_minus_one * (Type(2.0) * y - Type(1.0)) / Type(6.0);
  Type sum_j3 = sum_j * sum_j;
  Type sum_j4 = y * y_minus_one * (Type(2.0) * y - Type(1.0)) *
    (Type(3.0) * y * y - Type(3.0) * y - Type(1.0)) / Type(30.0);
  Type sum_j5 = y * y * y_minus_one * y_minus_one *
    (Type(2.0) * y * y - Type(2.0) * y - Type(1.0)) / Type(12.0);
  // Sum log(1 + j * alpha) for j = 0, ..., y - 1. The product
  // is exactly one for both y = 0 and y = 1, at every dispersion.
  Type scaled = alpha * y;
  Type cut = Type(1e-2);
  Type a = drm_nb2_select_lt(scaled, cut, alpha, Type(0.0));
  Type alpha2 = a * a;
  Type series =
    a * sum_j -
    alpha2 * sum_j2 / Type(2.0) +
    alpha2 * a * sum_j3 / Type(3.0) -
    alpha2 * alpha2 * sum_j4 / Type(4.0) +
    alpha2 * alpha2 * a * sum_j5 / Type(5.0);
  // Never invert a vanishing alpha on the series side. Shift the gamma
  // arguments by one to keep them away from zero at large dispersion.
  Type b = drm_nb2_select_lt(scaled, cut, Type(1.0), alpha);
  Type m = drm_nb2_select_lt(y, Type(2.0), Type(0.0), y_minus_one);
  Type ratio = drm_lgamma_ratio(Type(1.0) + Type(1.0) / b, m) + m * log(b);
  return drm_nb2_select_lt(scaled, cut, series, ratio);
}

// log P(Y = 0) = -log1p(x) / alpha, x = alpha * mu.
// Expand log1p(x) / x before multiplying by mu so even x rounding to
// zero leaves the Poisson value and its log-mean derivative intact.
template<class Type>
Type drm_nbinom2_log_p0(Type eta_mu, Type log_sigma)
{
  Type log_alpha = Type(2.0) * log_sigma;
  Type log_x = log_alpha + eta_mu;
  Type cut = Type(-18.0);
  Type x = exp(drm_nb2_select_lt(log_x, cut, log_x, cut));
  Type mu = exp(drm_nb2_select_lt(log_x, cut, eta_mu, Type(0.0)));
  Type series = mu * (Type(1.0) - x * (Type(0.5) - x / Type(3.0)));

  Type direct_x = drm_nb2_select_lt(log_x, cut, cut, log_x);
  Type direct_alpha = drm_nb2_select_lt(log_x, cut, Type(0.0), log_alpha);
  Type direct = exp(log(drm_log1p_exp_stable(direct_x)) - direct_alpha);
  return -drm_nb2_select_lt(log_x, cut, series, direct);
}

template<class Type>
Type drm_nbinom2_log_density(Type y, Type eta_mu, Type log_sigma)
{
  Type log_alpha = Type(2.0) * log_sigma;
  Type log1p_alpha_mu = drm_log1p_exp_stable(log_alpha + eta_mu);
  return
    y * (eta_mu - log1p_alpha_mu) -
    lgamma(y + Type(1.0)) +
    drm_nbinom2_log_p0(eta_mu, log_sigma) +
    drm_nbinom2_log_count_product(y, exp(log_alpha));
}

#endif
