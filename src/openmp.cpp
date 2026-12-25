/* Compile-status probe for OpenMP, matching the glmmTMB omp_check() pattern.
 * System headers come before R headers. This file is original drmTMB code;
 * it does not copy glmmTMB or TMB sources.
 */
#ifdef _OPENMP
#include <omp.h>
#endif
#include <R.h>
#include <Rinternals.h>

extern "C" SEXP drm_omp_compiled(void) {
#ifdef _OPENMP
  return Rf_ScalarLogical(1);
#else
  return Rf_ScalarLogical(0);
#endif
}
