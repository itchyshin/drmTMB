* A `student()` or `biv_student()` fit whose fitted `nu` is within 1e-6 of 2 in
  every row is now reported as `"boundary"` by `convergence_status()`, and
  `is_converged()` is `FALSE`, as in DRModels.jl. Such a fit reported
  `"converged"` before. `convergence_info()$boundary_params` names it as
  `finite_variance_boundary`. A fitted `nu` is also no longer rounded to
  exactly 2 (#2291).
