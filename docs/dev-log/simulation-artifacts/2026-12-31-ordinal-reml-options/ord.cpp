// Cumulative logit, one random intercept. P(Y <= k) = plogis(cut_k - eta).
#include <TMB.hpp>
template<class Type> Type objective_function<Type>::operator()() {
  DATA_IVECTOR(y); DATA_MATRIX(X); DATA_IVECTOR(g); DATA_INTEGER(jac);
  PARAMETER(first); PARAMETER_VECTOR(lgap); PARAMETER_VECTOR(beta);
  PARAMETER(log_sd); PARAMETER_VECTOR(u);
  int K = lgap.size() + 2; vector<Type> cut(K - 1); cut(0) = first;
  for (int k = 1; k < K - 1; k++) cut(k) = cut(k - 1) + exp(lgap(k - 1));
  vector<Type> eta = X * beta; Type nll = -sum(dnorm(u, Type(0), Type(1), true));
  for (int i = 0; i < y.size(); i++) {
    Type e = eta(i) + exp(log_sd) * u(g(i)); int c = y(i); // 0..K-1
    // log(F(b) - F(a)), stable form
    if (c == 0) nll += logspace_add(Type(0), -(cut(0) - e));
    else if (c == K - 1) nll += logspace_add(Type(0), cut(K - 2) - e);
    else { Type b = cut(c) - e, a = cut(c - 1) - e;
      nll -= b + logspace_sub(Type(0), a - b) - logspace_add(Type(0), a) - logspace_add(Type(0), b); }
  }
  if (jac == 1) nll -= sum(lgap); // flat measure on the cutpoints, not the log gaps
  ADREPORT(exp(log_sd)); return nll;
}
