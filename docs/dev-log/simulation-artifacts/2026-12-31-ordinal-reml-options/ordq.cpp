// As ord.cpp, but each group's random intercept is integrated by Gauss-Hermite quadrature
// (nodes x, log weights lw for a standard normal). TMB's Laplace step is left for the nuisance
// parameters only: that is the Cox-Reid adjusted profile of the (nearly) exact marginal likelihood.
#include <TMB.hpp>
template<class Type> Type objective_function<Type>::operator()() {
  DATA_IVECTOR(y); DATA_MATRIX(X); DATA_IVECTOR(g); DATA_INTEGER(G); DATA_VECTOR(x); DATA_VECTOR(lw);
  PARAMETER(first); PARAMETER_VECTOR(lgap); PARAMETER_VECTOR(beta); PARAMETER(log_sd);
  int K = lgap.size() + 2, Q = x.size(); vector<Type> cut(K - 1); cut(0) = first;
  for (int k = 1; k < K - 1; k++) cut(k) = cut(k - 1) + exp(lgap(k - 1));
  vector<Type> eta = X * beta; matrix<Type> lp(G, Q); Type sd = exp(log_sd);
  for (int j = 0; j < G; j++) for (int q = 0; q < Q; q++) lp(j, q) = lw(q);
  for (int i = 0; i < y.size(); i++) for (int q = 0; q < Q; q++) {
    Type e = eta(i) + sd * x(q), l; int c = y(i);
    if (c == 0) l = -logspace_add(Type(0), -(cut(0) - e));
    else if (c == K - 1) l = -logspace_add(Type(0), cut(K - 2) - e);
    else { Type b = cut(c) - e, a = cut(c - 1) - e;
      l = b + logspace_sub(Type(0), a - b) - logspace_add(Type(0), a) - logspace_add(Type(0), b); }
    lp(g(i), q) += l; }
  Type nll = 0;
  for (int j = 0; j < G; j++) { Type s = lp(j, 0); for (int q = 1; q < Q; q++) s = logspace_add(s, lp(j, q)); nll -= s; }
  return nll;
}
