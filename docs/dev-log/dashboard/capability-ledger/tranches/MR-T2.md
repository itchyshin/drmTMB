# MR-T2 missing-response ledger summary

_Generated; do not hand-edit._

| Tranche | Routes | Backlog | Implemented unverified | Verified | Next gate |
|---|---:|---:|---:|---:|---|
| MR-T2 | 6 | 0 | 2 | 4 | Follow each route's evidence and next-gate fields |

## Route accounting

| Route | Runtime state | Evidence gate | Work state | Next gate |
|---|---|---:|---|---|
| `student` | implemented | G3 ✓ | verified | Under mr-g5-calibration-v2 (complete & precise & in-band & availability >= 0.99), 7/16 campaign cells fail -- 6 on the availability floor (< 0.99), 1 on coverage; G3 stands until both are fixed and the route re-passes exhaustively. |
| `lognormal` | implemented | G5 ✓ | verified | G5 is the ceiling of this axis's ladder (README: G0-G5). Extending this claim to additional `cumulative_logit` targets or any other missing_response route requires its own exhaustive, defect-free G5 reconciliation and a fresh D-43 panel. |
| `gamma` | implemented | G5 ✓ | verified | G5 is the ceiling of this axis's ladder (README: G0-G5). Extending this claim to additional `cumulative_logit` targets or any other missing_response route requires its own exhaustive, defect-free G5 reconciliation and a fresh D-43 panel. |
| `skew_normal` | implemented | G5 ✓ | verified | G5 is the ceiling of this axis's ladder (README: G0-G5). Extending this claim to additional `cumulative_logit` targets or any other missing_response route requires its own exhaustive, defect-free G5 reconciliation and a fresh D-43 panel. |
| `biv_lognormal` | implemented | G1 | implemented unverified | Show that the value stored in a missing cell cannot affect the fit (G2), then test parameter recovery (G3) for partial pairs. |
| `biv_student` | implemented | G1 | implemented unverified | Show that the value stored in a missing cell cannot affect the fit (G2), then test parameter recovery (G3) for partial pairs. |

## Does not cover

This summary does not promote intervals, coverage, model inference tiers, missing-predictor support, REML, or structured-effect claims.
