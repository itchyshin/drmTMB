# 2026-11-28 cursor-1128b small-issue lane (#1864–#1951)

Scope: up to four bugs without open PRs in-range; draft PRs only.

## Fixes

| Issue | Branch | PR |
| --- | --- | --- |
| #1948 | `cursor/1128b-1948-a0f7` | #1963 |
| #1949 | `cursor/1128b-1949-a0f7` | #1964 |
| #1898 | `cursor/1128b-1898-a0f7` | #1965 |
| #1890 | `cursor/1128b-1890-a0f7` | #1966 |

Local: `pkgload::test_file()` on touched tests (no R on this VM; CI pending).

2026-11-29 option A (Shinichi approval): removed early abort when `sigma` has no RE; `test-nbinom2-zi-mu-re-gate-1890.R` asserts non-convergence + `check_drm()` warning on seed `11261126`. Tag: cursor-cloud-1129.

Skipped (3-line rec elsewhere in report): #1895 nobs/BIC, #1916 missing grouping column, #1909 mu/sigma predict inconsistency, #1877 Pearson weights, #1913 rho12 scale reporting, plus open-PR/hold items.