# Julia bare optimizer controls: unknown and repeated names (Refs #2276)

Cause: both Julia readers of a bare `control` list called `drm_control()`, which
drops unknown `nlminb()` names with a warning and keeps repeated names, so the
first value was used.

Checks on Kohaku, one thread per process, at most four processes:

- New test before the fix: 8 pass, 6 fail, 1 error.
- After the fix, 14 related test files under R 4.6.1: 942 pass, 0 fail,
  0 error, 6 skipped. No live engine in these files.
- Issue script through JuliaCall (R 4.5.3, Julia 1.12.7, DRModels.jl
  `ba1fceb85`): baseline logLik -62.9342873061; `g_tol = 1` gives
  -62.9351322291; the unknown and repeated names are refused by name.

RCall 0.14.15 segfaulted under Kohaku's R 4.6.1, so the live run used the
account's R 4.5.3 environment.

Not run: full test suite, `devtools::check()`, pkgdown.
