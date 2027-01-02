#!/usr/bin/env Rscript
# THE MATRIX as a generated artefact (parity-joint A2, 2026-09-05).
#
# Joins five committed inputs into ONE table, docs/design/parity-matrix.md,
# with one row per drmTMB-native capability and every cell citing a file:line
# or a receipt id:
#
#   1. docs/design/capability-status.md            (drmTMB, native_R axis)
#   2. DRM.jl docs/design/capability-status.md     (native_Julia axis, read at
#      the pin COMMIT of the clone named by DRM_JL_PATH -- `git show`, never the
#      working tree, so the output is a function of committed inputs only)
#   3. inst/extdata/julia-capabilities.tsv         (the bridge ledger)
#   4. inst/extdata/julia-gates.tsv                (the intentional-refusal gates)
#   5. R/julia-family-registry.R                   (which families the bridge admits)
#
# WHY: the DRM.jl parity ledger says CLOSURE: PASS and drmTMB's bridge TSV has
# most rows below `covered`. Both are true and measure different things; the
# matrix is what makes "parity" one measurable claim.
#
# RULES THIS FILE ENFORCES (a violation aborts generation, it does not warn):
#   - exactly one row per capability named in drmTMB's capability-status.md;
#     explicitly listed pending rows may lack a matching Julia status name and
#     remain UNCITED until route-specific evidence is reconciled;
#   - every cell is non-empty;
#   - a row that is not GREEN (native_R implemented AND native_Julia
#     implemented AND bridge claim_status covered, with no written override)
#     carries a boundary or a next action, and that text carries a citation
#     (a file:line, a receipt id, a gate id, or a docs/ or tests/ path);
#   - every citation anchor is found at generation time (`pm_grep_line()`
#     errors on a missing anchor), so a line number in the output can never be
#     stale relative to the commit that generated it;
#   - no timestamp and no drmTMB commit hash in the output: running the tool
#     twice on the same inputs yields byte-identical output.
#
# FAMILY ROUTES ARE JOINED, NOT NAMED. A TSV row evidences a family's
# fixed-effect route when its `route` is "base", its `syntax` column CALLS
# that family's constructor -- `poisson(` preceded by a non-identifier
# character -- and (for the plain, no-modifier route) its formula carries no
# `|` random-effect term: `gaussian_random_intercept_mu`'s syntax also has
# `route == "base"` and calls `gaussian(`, but it fits `y ~ x + (1 | g)`, a
# random-effect route with its OWN row below (`Gaussian random intercept
# (mean)`), not the plain fixed-effect one. Without the `|` guard the
# fixed-effect row silently absorbed all three ordinary-RE TSV rows and the
# RE rows read back "NO TSV row" despite A5 having ledgered exactly that.
# The join is on `syntax`, never on `capability_id`, because the row
# `phylo_gamma_beta_binomial` contains the substring `beta_binomial` while
# evidencing Gamma/Beta/Binomial phylo cells: a string-match reader reports
# beta_binomial as covered when the bridge refuses it.
# tests/testthat/test-parity-matrix.R carries that trap as a positive control
# and a twin of this matcher (the test must run from the installed package,
# where tools/ does not exist); a drift test asserts the twins agree.
#
# USAGE (from the drmTMB source checkout; no Julia is started):
#   DRM_JL_PATH=/path/to/DRM.jl-clone Rscript tools/write-parity-matrix.R
# Optional second form: Rscript tools/write-parity-matrix.R <drmjl-path> [<out>]

# ---- small helpers ---------------------------------------------------------

pm_read_lines <- function(path) {
  if (!file.exists(path)) {
    stop("input not found: ", path, call. = FALSE)
  }
  readLines(path, warn = FALSE, encoding = "UTF-8")
}

pm_git <- function(repo, ...) {
  out <- suppressWarnings(system2(
    "git", c("-C", shQuote(repo), ...), stdout = TRUE, stderr = FALSE
  ))
  status <- attr(out, "status")
  if (!is.null(status) && status != 0L) {
    stop("git ", paste(c(...), collapse = " "), " failed in ", repo, call. = FALSE)
  }
  as.character(out)
}

# Read a file as committed at `ref` (the pin), never the working tree.
pm_git_show <- function(repo, ref, path) {
  pm_git(repo, "show", shQuote(paste0(ref, ":", path)))
}

# The shared pin helper (S1b, tools/parity-pin.R): the ONE place that reads
# the programme pin from source-pins.json and verifies a DRModels checkout's
# HEAD against it. Loaded the same way `write-parity-scoreboard.R`'s
# `sb_matrix_env()` loads THIS file, so all three generators (this one, the
# scoreboard, and the capability-status join) reach the identical pin logic
# regardless of which file sys.source()s which.
pm_pin_env <- function(root) {
  path <- file.path(root, "tools", "parity-pin.R")
  if (!file.exists(path)) {
    stop("tools/parity-pin.R not found under ", root, call. = FALSE)
  }
  env <- new.env(parent = globalenv())
  sys.source(path, envir = env)
  env
}

# The line number of the `which`-th line at or after `from` matching
# `pattern` (fixed string). A missing anchor is a generation error:
# citations must never rot silently.
pm_grep_line <- function(lines, pattern, file, which = 1L, from = 1L) {
  hits <- grep(pattern, lines, fixed = TRUE)
  hits <- hits[hits >= from]
  if (length(hits) < which) {
    stop(sprintf("citation anchor not found in %s: %s", file, pattern), call. = FALSE)
  }
  hits[[which]]
}

pm_cite <- function(file, line) sprintf("%s:%d", file, as.integer(line))

# Parse every `| Capability | Status |` row of a capability-status.md file.
# Rows are recognised by the status vocabulary, which keeps the row-count join
# table (`| rows in this file | 43 |`) out of the result.
pm_status_vocabulary <- function() {
  c("implemented", "scope-limited", "point-fit-recovery", "rejected",
    "planned", "missing", "experimental")
}

pm_parse_status_table <- function(lines) {
  is_row <- grepl("^\\|.*\\|.*\\|\\s*$", lines)
  out <- list()
  for (i in which(is_row)) {
    cells <- strsplit(sub("\\|\\s*$", "", sub("^\\s*\\|", "", lines[[i]])), "|", fixed = TRUE)[[1L]]
    cells <- trimws(cells)
    if (length(cells) != 2L) next
    if (!cells[[2L]] %in% pm_status_vocabulary()) next
    out[[length(out) + 1L]] <- data.frame(
      capability = cells[[1L]], status = cells[[2L]], line = i,
      stringsAsFactors = FALSE
    )
  }
  tab <- do.call(rbind, out)
  dup <- tab$capability[duplicated(tab$capability)]
  if (length(dup)) {
    stop("duplicate capability names in a status table: ", paste(dup, collapse = ", "), call. = FALSE)
  }
  tab
}

# `path` is a file path or a connection; `line` is the 1-based file line of
# each row (the header is line 1).
pm_read_tsv <- function(path) {
  tab <- utils::read.delim(
    path, stringsAsFactors = FALSE, check.names = FALSE, quote = "",
    encoding = "UTF-8"
  )
  tab[] <- lapply(tab, as.character)
  tab$line <- seq_len(nrow(tab)) + 1L
  tab
}

# ---- the family-route matcher (twin of the one in test-parity-matrix.R) ----
# Any change here must be mirrored there; the drift test fails otherwise.

pm_family_constructor <- function(family) {
  # drmTMB spells the Gamma family with stats::Gamma(); strict proportions use
  # beta_family() while the Julia registry tag remains "beta".
  if (identical(family, "gamma")) {
    "Gamma"
  } else if (identical(family, "beta")) {
    "beta_family"
  } else {
    family
  }
}

pm_modifier_dpars <- function() c("zi", "hu", "zoi", "coi")

# Which of the modifier dpars (zi, hu, zoi, coi) are INTRINSIC to `family` --
# part of the family's OWN dpar set, not a route modifier layered on top of a
# plainer family (a ZIP row's `zi ~ ...` modifies plain Poisson; zero_one_beta's
# `zoi`/`coi` are two of its four native dpars, so a `zoi ~ ...` / `coi ~ ...`
# formula on a zero_one_beta() call is not a "modifier route" at all). Derived
# from the family's own `drm_family` object (`R/family.R`, looked up via the
# registry helper `drm_julia_registry_family_object()`) so a FUTURE family with
# an intrinsic zi/hu/zoi/coi dpar is picked up automatically -- this must never
# hard-code one family's name (S1a, drmTMB #1184 follow-up).
pm_intrinsic_modifier_dpars <- function(family) {
  obj <- asNamespace("drmTMB")$drm_julia_registry_family_object(family)
  if (is.null(obj) || is.null(obj$dpars)) {
    return(character())
  }
  intersect(pm_modifier_dpars(), obj$dpars)
}

# TRUE when `syntax` CALLS the constructor: `poisson(` preceded by start of
# string or a non-identifier character. `beta(` does not match `beta_binomial(`
# (the character after `beta` is `_`, not `(`), and `binomial(` inside
# `beta_binomial(` is preceded by `_`, an identifier character, so it does not
# match either.
pm_syntax_calls <- function(syntax, constructor) {
  grepl(paste0("(^|[^A-Za-z0-9_.])", constructor, "\\("), syntax, perl = TRUE)
}

# TRUE when `syntax` carries a formula for the modifier dpar: `zi ~ 1` or
# `zi = ~1` (both spellings drmTMB's bf() accepts).
pm_syntax_has_modifier <- function(syntax, dpar) {
  grepl(paste0("(^|[^A-Za-z0-9_.])", dpar, "\\s*(=\\s*)?~"), syntax, perl = TRUE)
}

# TSV rows (as a logical index) evidencing family `family` on the
# fixed-effect route, optionally with modifier dpar `modifier`. A plain
# family route is evidenced only by a row WITHOUT any modifier formula (a ZIP
# row evidences ZIP, not Poisson).
pm_tsv_rows_for_family <- function(tsv, family, modifier = NULL) {
  hit <- tsv$route == "base" & pm_syntax_calls(tsv$syntax, pm_family_constructor(family))
  # A modifier dpar that is INTRINSIC to `family` (zero_one_beta's zoi/coi) does
  # not make a row a "modifier route": only an EXTRANEOUS modifier dpar formula
  # excludes a row from the plain family route (S1a join fix; drmTMB #1184
  # follow-up -- `fe_zero_one_beta` could never join before this).
  extraneous_mods <- setdiff(pm_modifier_dpars(), pm_intrinsic_modifier_dpars(family))
  any_mod <- if (length(extraneous_mods)) {
    Reduce(`|`, lapply(extraneous_mods, function(d) pm_syntax_has_modifier(tsv$syntax, d)))
  } else {
    rep(FALSE, nrow(tsv))
  }
  has_re_term <- grepl("|", tsv$syntax, fixed = TRUE)
  if (is.null(modifier)) {
    hit & !any_mod & !has_re_term
  } else {
    hit & pm_syntax_has_modifier(tsv$syntax, modifier)
  }
}

# Native model types that are a base family PLUS a modifier dpar formula
# (R/drmTMB.R's family message: "Zero-inflated Poisson and NB2 models use the
# same family route plus a `zi ~ ...` formula; hurdle NB2 models use
# truncated_nbinom2 plus a `hu ~ ...` formula"). `bridge_family` is the
# family the BRIDGE spells the route with: hurdle NB2 reaches DRM.jl as
# nbinom2() + `hu ~` because drm_julia_family_tag() admits nbinom2 and refuses
# truncated_nbinom2, while native drmTMB refuses nbinom2() + `hu` -- the
# cross-spelling A3 measured (docs/dev-log/after-task/2026-09-05-a3-unledgered-routes.md).
# A route is admitted through the bridge when its bridge_family is a registry
# `fe` family and its modifier is in julia_bridge_supported_dpars().
pm_modifier_routes <- function() {
  data.frame(
    model_type = c("zi_poisson", "zi_nbinom2", "hurdle_nbinom2"),
    native_family = c("poisson", "nbinom2", "truncated_nbinom2"),
    bridge_family = c("poisson", "nbinom2", "nbinom2"),
    modifier = c("zi", "zi", "hu"),
    stringsAsFactors = FALSE
  )
}

pm_route_id <- function(family, modifier = NULL) {
  if (is.null(modifier) || is.na(modifier)) family else paste0(family, "+", modifier)
}

# Every route the bridge admits today: the registry's fixed-effect families
# plus the modifier routes whose bridge family is admitted and whose modifier
# the bridge marshals. Returns a data.frame(route, family, modifier).
pm_admitted_routes <- function(registry, supported_dpars) {
  fe <- vapply(registry[vapply(registry, function(s) isTRUE(s$fe), logical(1L))], `[[`, character(1L), "family")
  routes <- data.frame(route = fe, family = fe, modifier = NA_character_, stringsAsFactors = FALSE)
  mods <- pm_modifier_routes()
  keep <- mods$bridge_family %in% fe & mods$modifier %in% supported_dpars
  if (any(keep)) {
    m <- mods[keep, , drop = FALSE]
    routes <- rbind(routes, data.frame(
      route = mapply(pm_route_id, m$bridge_family, m$modifier, USE.NAMES = FALSE),
      family = m$bridge_family, modifier = m$modifier, stringsAsFactors = FALSE
    ))
  }
  rownames(routes) <- NULL
  routes
}

pm_routes_without_row <- function(routes, tsv) {
  covered <- vapply(seq_len(nrow(routes)), function(i) {
    mod <- if (is.na(routes$modifier[[i]])) NULL else routes$modifier[[i]]
    any(pm_tsv_rows_for_family(tsv, routes$family[[i]], mod))
  }, logical(1L))
  routes$route[!covered]
}

# ---- context: every input, parsed once ------------------------------------

pm_load_context <- function(root, drmjl_path) {
  if (!isNamespaceLoaded("drmTMB")) {
    if (!requireNamespace("pkgload", quietly = TRUE)) {
      stop("pkgload is required to read the family registry from the development package.", call. = FALSE)
    }
    pkgload::load_all(root, quiet = TRUE)
  }
  ns <- asNamespace("drmTMB")

  # ONE READ PATH for the DRModels pin (S1b, amendment A8): tools/parity-pin.R
  # is the only place any of the three generators reads or verifies it. A
  # mismatched checkout is refused here, before anything is read from it.
  pin_env <- pm_pin_env(root)
  pin <- pin_env$pp_verify_pin(drmjl_path, root = root)
  pin_short <- substr(pin, 1L, 8L)
  drmjl_label <- function(path) sprintf("DRM.jl@%s:%s", pin_short, path)

  files <- list(
    r_status = "docs/design/capability-status.md",
    tsv = "inst/extdata/julia-capabilities.tsv",
    gates = "inst/extdata/julia-gates.tsv",
    defects = "inst/extdata/julia-defects.tsv",
    fences = "inst/extdata/julia-fences.tsv",
    cellmap = "inst/extdata/julia-interval-cellmap.tsv",
    registry = "R/julia-family-registry.R",
    bridge = "R/julia-bridge.R",
    drmtmb = "R/drmTMB.R",
    heritability = "R/heritability.R",
    plan = "docs/dev-log/loop/parity-joint-20260905/ultra-plan.md",
    j_status = "docs/design/capability-status.md",
    j_bridge = "src/bridge.jl",
    j_se = "docs/dev-log/evidence/parity-se.tsv",
    j_fixtures = "docs/dev-log/evidence/parity-fixtures.tsv",
    j_intervals = "docs/dev-log/evidence/parity-intervals.tsv",
    j_classc = "docs/dev-log/evidence/parity-classc.tsv",
    j_phylo_ng = "docs/dev-log/evidence/parity-phylo-nongaussian.tsv",
    j_intervals_tool = "tools/parity_intervals.R"
  )

  r_status_lines <- pm_read_lines(file.path(root, files$r_status))
  j_status_lines <- pm_git_show(drmjl_path, pin, files$j_status)

  ctx <- list(
    root = root, drmjl_path = drmjl_path, pin = pin, pin_short = pin_short,
    pin_env = pin_env,
    files = files, drmjl_label = drmjl_label,
    r_status = pm_parse_status_table(r_status_lines),
    j_status = pm_parse_status_table(j_status_lines),
    r_status_lines = r_status_lines,
    j_status_lines = j_status_lines,
    tsv = pm_read_tsv(file.path(root, files$tsv)),
    gates = pm_read_tsv(file.path(root, files$gates)),
    defects = pm_read_tsv(file.path(root, files$defects)),
    fences = pm_read_tsv(file.path(root, files$fences)),
    cellmap = pm_read_tsv(file.path(root, files$cellmap)),
    registry = ns$drm_julia_family_registry(),
    supported_dpars = ns$julia_bridge_supported_dpars(),
    registry_lines = pm_read_lines(file.path(root, files$registry)),
    bridge_lines = pm_read_lines(file.path(root, files$bridge)),
    drmtmb_lines = pm_read_lines(file.path(root, files$drmtmb)),
    heritability_lines = pm_read_lines(file.path(root, files$heritability)),
    plan_lines = pm_read_lines(file.path(root, files$plan)),
    j_bridge_lines = pm_git_show(drmjl_path, pin, files$j_bridge),
    j_intervals_tool_lines = pm_git_show(drmjl_path, pin, files$j_intervals_tool)
  )
  ctx$j_receipts <- lapply(
    c(se = "j_se", fixtures = "j_fixtures", intervals = "j_intervals",
      classc = "j_classc", phylo_ng = "j_phylo_ng"),
    function(key) pm_read_tsv(textConnection(pm_git_show(drmjl_path, pin, files[[key]])))
  )
  ctx
}

# ---- citation helpers bound to a context ----------------------------------

pm_cite_r <- function(ctx, file_key, pattern, which = 1L) {
  lines <- switch(file_key,
    registry = ctx$registry_lines, bridge = ctx$bridge_lines,
    drmtmb = ctx$drmtmb_lines, r_status = ctx$r_status_lines,
    heritability = ctx$heritability_lines,
    plan = ctx$plan_lines,
    stop("unknown file key ", file_key)
  )
  pm_cite(ctx$files[[file_key]], pm_grep_line(lines, pattern, ctx$files[[file_key]], which = which))
}

pm_cite_j <- function(ctx, pattern, which = 1L) {
  pm_cite(ctx$drmjl_label(ctx$files$j_bridge),
          pm_grep_line(ctx$j_bridge_lines, pattern, ctx$files$j_bridge, which = which))
}

pm_cite_jstatus <- function(ctx, pattern) {
  pm_cite(ctx$drmjl_label(ctx$files$j_status),
          pm_grep_line(ctx$j_status_lines, pattern, ctx$files$j_status))
}

pm_cite_tsv_rows <- function(ctx, idx) {
  paste(pm_cite(ctx$files$tsv, ctx$tsv$line[idx]), collapse = ", ")
}

pm_cite_tsv <- function(ctx, ids) {
  idx <- match(ids, ctx$tsv$capability_id)
  if (anyNA(idx)) stop("TSV capability_id not found: ", paste(ids[is.na(idx)], collapse = ", "), call. = FALSE)
  paste(sprintf("`%s` (%s)", ids, pm_cite(ctx$files$tsv, ctx$tsv$line[idx])), collapse = "; ")
}

pm_cite_gates <- function(ctx, ids) {
  idx <- match(ids, ctx$gates$gate_id)
  if (anyNA(idx)) stop("gate_id not found: ", paste(ids[is.na(idx)], collapse = ", "), call. = FALSE)
  paste(sprintf("gate `%s` (%s)", ids, pm_cite(ctx$files$gates, ctx$gates$line[idx])), collapse = "; ")
}

# A receipt id must exist in the named DRM.jl evidence table at the pin.
# `where` narrows to one row when an id spans several (parity-intervals.tsv
# has one row per method for each cell_id).
pm_receipt <- function(ctx, table, id_col, id, where = list()) {
  tab <- ctx$j_receipts[[table]]
  file <- ctx$files[[paste0("j_", table)]]
  keep <- tab[[id_col]] == id
  for (col in names(where)) keep <- keep & tab[[col]] == where[[col]]
  if (sum(keep) != 1L) {
    stop(sprintf("receipt %s=%s%s matches %d rows in %s at the pin (need exactly 1)", id_col, id,
                 if (length(where)) paste0(" [", paste(names(where), where, sep = "=", collapse = ","), "]") else "",
                 sum(keep), file), call. = FALSE)
  }
  qual <- if (length(where)) paste0(" ", paste(names(where), where, sep = "=", collapse = " ")) else ""
  sprintf("receipt %s=%s%s (%s, %s)", id_col, id, qual, tab$status[keep],
          pm_cite(ctx$drmjl_label(file), tab$line[keep]))
}

pm_registry_row <- function(ctx, family) {
  for (s in ctx$registry) if (identical(s$family, family)) return(s)
  NULL
}

pm_status_cell <- function(tab, name, file_label) {
  i <- match(name, tab$capability)
  if (is.na(i)) stop("capability not found in ", file_label, ": ", name, call. = FALSE)
  sprintf("%s (%s)", tab$status[[i]], pm_cite(file_label, tab$line[[i]]))
}

# DRM.jl's `_bridge_family` case for a tag, searched ONLY inside that function
# (from its `function` line to its `unsupported family` throw).
pm_drmjl_tag_cite <- function(ctx, tag) {
  from <- pm_grep_line(ctx$j_bridge_lines, "function _bridge_family(", ctx$files$j_bridge)
  to <- pm_grep_line(ctx$j_bridge_lines, "unsupported family", ctx$files$j_bridge, from = from)
  hits <- grep(sprintf("\"%s\"", tag), ctx$j_bridge_lines[from:to], fixed = TRUE)
  if (length(hits)) {
    sprintf("DRM.jl `_bridge_family` accepts `%s` (%s)", tag,
            pm_cite(ctx$drmjl_label(ctx$files$j_bridge), from + hits[[1L]] - 1L))
  } else {
    sprintf("DRM.jl `_bridge_family` has NO case for `%s` at the pin (throws at %s)", tag,
            pm_cite(ctx$drmjl_label(ctx$files$j_bridge), to))
  }
}

pm_plan_leaf <- function(ctx, leaf) {
  sprintf("leaf %s (%s)", leaf, pm_cite_r(ctx, "plan", sprintf("| **%s** |", leaf)))
}

# ---- interval cellmap evidence for the two generic method rows (S1b, T11) --
#
# Owner decision T11 (Shinichi, 2026-09-24): the "Profile-likelihood CIs" and
# "Parametric bootstrap CIs" rows read CITED-LIMITED from FAMILY receipts,
# computed from data, never typed as prose. The evidence for a method is the
# set of `inst/extdata/julia-interval-cellmap.tsv` rows that are MAPPED and
# NOT compared under a D-234 engineering convention (rho12 / REML mean-block
# SEs), each joined to its receipt row for that method in DRM.jl's
# `docs/dev-log/evidence/parity-intervals.tsv` at the pin. A method with zero
# eligible cells stays UNCITED -- `pm_method_row()` returns that case
# explicitly instead of writing around it.
#
# Adapted from the capability_id join design in the unmerged Codex branch
# codex/parity-scoreboard-join (f27c9a78a "fail closed on parity interval
# receipts", 470bb7f29 "connect parity interval receipts safely"): that
# branch assumed DRM.jl's own parity-intervals.tsv would grow a
# `capability_id` column so it could join directly. At this pin
# (da8b3f8711b) it has not, so the join lives in drmTMB's own committed
# cellmap instead -- but the same fail-closed spirit survives: an unmapped
# cell is recorded as UNMAPPED (never guessed), a missing or duplicated
# receipt row aborts generation rather than being silently skipped, and the
# two generic method rows are UNCITED, not covered, whenever no eligible cell
# exists.
pm_cellmap_method_evidence <- function(ctx, method) {
  cm <- ctx$cellmap
  eligible <- cm[cm$status == "MAPPED" & cm$convention == "FALSE", , drop = FALSE]
  if (!nrow(eligible)) {
    return(eligible[0L, , drop = FALSE])
  }
  ivl <- ctx$j_receipts$intervals
  rows <- lapply(seq_len(nrow(eligible)), function(i) {
    cell_id <- eligible$cell_id[[i]]
    keep <- ivl$cell_id == cell_id & ivl$method == method
    if (sum(keep) != 1L) {
      stop(sprintf(
        "interval receipt cell_id=%s method=%s matches %d row(s) in %s at the pin (need exactly 1)",
        cell_id, method, sum(keep), ctx$files$j_intervals
      ), call. = FALSE)
    }
    data.frame(
      capability_id = eligible$capability_id[[i]], cell_id = cell_id,
      cellmap_line = eligible$line[[i]], receipt_status = ivl$status[keep],
      receipt_line = ivl$line[keep], stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}

# One citation-carrying clause per eligible cell: capability_id, the cellmap
# file:line that maps it, and the DRM.jl receipt file:line and status.
pm_cellmap_evidence_clause <- function(ctx, ev_row) {
  sprintf("`%s` (%s; %s status=%s)", ev_row$capability_id,
          pm_cite(ctx$files$cellmap, ev_row$cellmap_line),
          pm_cite(ctx$drmjl_label(ctx$files$j_intervals), ev_row$receipt_line),
          ev_row$receipt_status)
}

pm_cite_j_intervals_tool <- function(ctx, pattern, which = 1L) {
  pm_cite(ctx$drmjl_label(ctx$files$j_intervals_tool),
          pm_grep_line(ctx$j_intervals_tool_lines, pattern, ctx$files$j_intervals_tool, which = which))
}

# Bootstrap-only addendum (T11): every eligible cell's bootstrap receipt reads
# `INTERVAL_MISMATCH`, and that is the design, not a finding of disagreement --
# DRModels scores bootstrap by distributional overlap, because each engine
# draws its own resamples, and the generic classifier that emits
# `INTERVAL_MISMATCH` applies the SAME relative-difference/width-ratio bar to
# bootstrap as to wald/profile, which independent resamples routinely miss
# even while the two intervals overlap.
pm_bootstrap_design_note <- function(ctx) {
  resample_cite <- pm_cite_j_intervals_tool(ctx, "since each engine draws its own resamples")
  mismatch_cite <- pm_cite_j_intervals_tool(ctx, "INTERVAL_MISMATCH")
  sprintf(paste0(
    " Every eligible cell's bootstrap receipt reads `INTERVAL_MISMATCH`, BY DESIGN: ",
    "DRModels scores bootstrap by distributional overlap because each engine draws its own ",
    "resamples (DRModels %s), and the classifier that assigns `INTERVAL_MISMATCH` (DRModels %s) ",
    "applies the same tolerance bar used for wald/profile, which independent resamples routinely ",
    "miss even when the two intervals in fact overlap."
  ), resample_cite, mismatch_cite)
}

# The generic-method row itself. `route_note` is unchanged prose about the
# bridge's profile/bootstrap target inventory; `boundary` is built entirely
# from the cellmap join. CITED-LIMITED requires a cited boundary whose
# r_bridge_status_raw reads "experimental" (A6); this struct entry has no TSV
# row of its own; setting it directly is what makes T11 machine-checkable
# instead of a claim resting on prose alone.
pm_method_row <- function(ctx, name, method, route_note, extra_boundary = "", next_action = "") {
  ev <- pm_cellmap_method_evidence(ctx, method)
  if (!nrow(ev)) {
    return(pm_struct_entry(
      ctx, name, route_note = route_note,
      boundary = sprintf(
        "UNCITED BY DESIGN (T11, Shinichi 2026-09-24): no row of `%s` is both MAPPED and NOT a D-234 convention cell while carrying a %s receipt in DRM.jl's `%s` at the pin; a generic %s claim needs family-specific evidence before one can be cited.",
        ctx$files$cellmap, method, ctx$files$j_intervals, tolower(name)
      ),
      next_action = next_action
    ))
  }
  clauses <- vapply(seq_len(nrow(ev)),
                    function(i) pm_cellmap_evidence_clause(ctx, ev[i, , drop = FALSE]),
                    character(1L))
  bootstrap_note <- if (identical(method, "bootstrap")) pm_bootstrap_design_note(ctx) else ""
  boundary <- sprintf(paste0(
    "CELLMAP-JOINED EVIDENCE (T11, Shinichi 2026-09-24; computed from data, not typed as prose): ",
    "%d capability_id(s) join a MAPPED, non-convention (D-234) row of `%s` to a %s receipt in ",
    "DRM.jl's `%s` at the pin, one fixture per family: %s.%s ",
    "This supports those NAMED family routes only; it is not a generic %s claim and not interval ",
    "coverage (D-181 #2)."
  ), nrow(ev), ctx$files$cellmap, method, ctx$files$j_intervals,
     paste(clauses, collapse = "; "), bootstrap_note, tolower(name))
  if (nzchar(extra_boundary)) boundary <- paste(boundary, extra_boundary)
  entry <- pm_struct_entry(ctx, name, route_note = route_note, boundary = boundary, next_action = next_action)
  entry$r_bridge_status_raw <- "experimental"
  entry
}

# ---- the rows --------------------------------------------------------------

# A family row on the fixed-effect route (optionally with a modifier dpar).
#   boundary      always-true scope text, placed before the TSV pointer
#   refused_note  used ONLY while the bridge refuses the family; dropped the
#                 moment a registry row admits it (so admission cannot leave
#                 stale "only the bridge refuses" prose behind)
#   green_override a written reason the row must not be GREEN even when the
#                 mechanical rule says so
pm_family_entry <- function(ctx, name, family, modifier = NULL, boundary = "",
                            refused_note = "", next_action = "", green_override = "") {
  reg <- pm_registry_row(ctx, family)
  tag <- if (!is.null(reg)) reg$drmjl_tag else family
  j_tag <- pm_drmjl_tag_cite(ctx, tag)
  dpars_cite <- pm_cite_r(ctx, "bridge", "julia_bridge_supported_dpars <- function(")
  mod_cite <- if (!is.null(modifier)) {
    if (!modifier %in% ctx$supported_dpars) stop("modifier not marshalled by the bridge: ", modifier, call. = FALSE)
    sprintf("; modifier `%s` is in julia_bridge_supported_dpars() (%s) and DRM.jl's bridge vocabulary (%s)", modifier,
            dpars_cite, pm_cite_j(ctx, "k in (:mu, :sigma, :nu, :zi, :hu, :zoi, :coi)"))
  } else ""
  hit <- pm_tsv_rows_for_family(ctx$tsv, family, modifier)
  route_id <- pm_route_id(family, modifier)
  fam_tag_cite <- pm_cite_r(ctx, "bridge", "drm_julia_family_tag <- function(")
  r_bridge_status_raw <- NA_character_

  if (!is.null(reg) && isTRUE(reg$fe)) {
    fe_cite <- pm_cite_r(ctx, "registry", sprintf("spec(\"%s\"", family))
    admitted <- sprintf("admitted at drm_julia_family_tag() (%s) by the registry `fe` row (%s); %s%s",
                        fam_tag_cite, fe_cite, j_tag, mod_cite)
    if (any(hit)) {
      ids <- ctx$tsv$capability_id[hit]
      bridge_route <- sprintf("%s; TSV %s", admitted, pm_cite_tsv(ctx, ids))
      r_bridge_status <- paste(sprintf("%s (%s)", ctx$tsv$r_bridge_status[hit], pm_cite(ctx$files$tsv, ctx$tsv$line[hit])), collapse = "; ")
      claim_status <- paste(sprintf("%s (%s)", ctx$tsv$claim_status[hit], pm_cite(ctx$files$tsv, ctx$tsv$line[hit])), collapse = "; ")
      boundary <- trimws(paste(boundary, sprintf("see claim_boundary at %s.", pm_cite_tsv_rows(ctx, which(hit)))))
      raw_vals <- unique(ctx$tsv$r_bridge_status[hit])
      r_bridge_status_raw <- if (length(raw_vals) == 1L) raw_vals else NA_character_
    } else {
      bridge_route <- sprintf("%s; NO TSV ROW", admitted)
      r_bridge_status <- "unledgered (no TSV row)"
      claim_status <- "unledgered (no TSV row)"
      boundary <- trimws(paste(
        sprintf("ADMITTED WITHOUT A LEDGER ROW: route `%s` fits through engine = \"julia\" and neither ledger records it (tests/testthat/test-parity-matrix.R fails on it by design).", route_id),
        boundary
      ))
      # A3 (merged) ledgered the SIX pre-A4 routes only (Student-t, LogNormal,
      # FE Gamma/Poisson/NB2/Beta -- ultra-plan.md's A3 row names them). Every
      # route that reaches this branch today was admitted by an A4 family leaf,
      # so its ledger row arrives with the A4 integration PR, not with A3.
      if (!nzchar(next_action)) next_action <- sprintf("ledger the route with receipts (%s); A3 covered the six PRE-A4 routes only, so an A4-admitted family's row arrives with the A4 integration PR (drmTMB #1184, open)", pm_plan_leaf(ctx, "A4.1\u2013A4.9"))
    }
  } else {
    no_row_cite <- pm_cite_r(ctx, "registry", "NOT admitted today")
    bridge_route <- sprintf("REFUSED at drm_julia_family_tag() (%s): no registry `fe` row (%s); %s%s",
                            fam_tag_cite, no_row_cite, j_tag, mod_cite)
    r_bridge_status <- sprintf("refused (%s)", fam_tag_cite)
    claim_status <- "none (refused)"
    boundary <- trimws(paste(
      sprintf("only the bridge refuses this family (%s).", fam_tag_cite), refused_note, boundary
    ))
    if (!nzchar(next_action)) {
      next_action <- if (grepl("NO case", j_tag, fixed = TRUE)) {
        sprintf("admit the family on BOTH sides: a DRM.jl `_bridge_family` case plus one registry row and receipts (%s)", pm_plan_leaf(ctx, "A4.1\u2013A4.9"))
      } else {
        sprintf("admit the family: one registry row plus receipts (%s)", pm_plan_leaf(ctx, "A4.1\u2013A4.9"))
      }
    }
  }
  list(name = name, bridge_route = bridge_route, r_bridge_status = r_bridge_status,
       claim_status = claim_status, boundary = boundary, next_action = next_action,
       green_override = green_override, gate_ids = character(0),
       r_bridge_status_raw = r_bridge_status_raw)
}

# A structural row: named TSV rows and/or gates, plus a route note.
pm_struct_entry <- function(ctx, name, tsv_ids = character(), gate_ids = character(),
                            route_note = "", boundary = "", next_action = "", green_override = "") {
  parts <- character()
  if (length(tsv_ids)) parts <- c(parts, paste("TSV", pm_cite_tsv(ctx, tsv_ids)))
  if (length(gate_ids)) parts <- c(parts, pm_cite_gates(ctx, gate_ids))
  if (nzchar(route_note)) parts <- c(parts, route_note)
  bridge_route <- paste(parts, collapse = "; ")
  r_bridge_status_raw <- NA_character_
  if (length(tsv_ids)) {
    idx <- match(tsv_ids, ctx$tsv$capability_id)
    r_bridge_status <- paste(sprintf("%s (%s)", ctx$tsv$r_bridge_status[idx], pm_cite(ctx$files$tsv, ctx$tsv$line[idx])), collapse = "; ")
    claim_status <- paste(sprintf("%s (%s)", ctx$tsv$claim_status[idx], pm_cite(ctx$files$tsv, ctx$tsv$line[idx])), collapse = "; ")
    boundary <- trimws(paste(boundary, sprintf("see claim_boundary at %s.", pm_cite_tsv_rows(ctx, idx))))
    raw_vals <- unique(ctx$tsv$r_bridge_status[idx])
    r_bridge_status_raw <- if (length(raw_vals) == 1L) raw_vals else NA_character_
  } else if (length(gate_ids)) {
    idx <- match(gate_ids, ctx$gates$gate_id)
    r_bridge_status <- paste(sprintf("%s (%s)", ctx$gates$r_bridge_status[idx], pm_cite(ctx$files$gates, ctx$gates$line[idx])), collapse = "; ")
    claim_status <- "none (gated refusal)"
  } else {
    r_bridge_status <- "unledgered (no TSV row)"
    claim_status <- "unledgered (no TSV row)"
  }
  list(name = name, bridge_route = bridge_route, r_bridge_status = r_bridge_status,
       claim_status = claim_status, boundary = boundary, next_action = next_action,
       green_override = green_override, gate_ids = gate_ids,
       r_bridge_status_raw = r_bridge_status_raw)
}

pm_capability_entries <- function(ctx) {
  r <- function(...) pm_cite_r(ctx, ...)
  rs <- function(pattern) pm_cite_r(ctx, "r_status", pattern)
  js <- function(name) {
    i <- match(name, ctx$j_status$capability)
    pm_cite(ctx$drmjl_label(ctx$files$j_status), ctx$j_status$line[[i]])
  }
  jsl <- function(pattern) pm_cite_jstatus(ctx, pattern)
  rec <- function(...) pm_receipt(ctx, ...)
  fam <- function(...) pm_family_entry(ctx, ...)
  st <- function(...) pm_struct_entry(ctx, ...)
  tsv_line <- function(id) pm_cite(ctx$files$tsv, ctx$tsv$line[match(id, ctx$tsv$capability_id)])

  sigma_ranef_limits <- r("bridge", "drm_julia_check_ordinary_sigma_ranef_route_limits <- function(")
  refuse_reml <- r("bridge", "drm_julia_refuse_reml_unsupported <- function(")
  ri_spec <- r("bridge", "drm_julia_conditional_gaussian_ri_spec <- function(")
  structured_types <- r("bridge", "drm_julia_structured_marker_types <- function(")
  xfam_bridge <- r("bridge", "drmTMB_julia_xfam_bridge <- function(")
  locscale_phylo <- r("bridge", "drm_julia_locscale_phylo_families <- function(")
  slope_phylo <- r("bridge", "drm_julia_slope_phylo_families <- function(")
  wald_confint <- r("bridge", "drm_julia_wald_confint <- function(")
  interval_targets <- r("bridge", "Julia-engine profile and bootstrap intervals currently support one fixed-effect coefficient")
  # The full assignment, not the prefix. #1187 REWROTE this line (the old anchor
  # was `!is_biv && !is.null(object$bridge_payload)`), and because r() aborts on a
  # missing anchor rather than citing the wrong line, this generator failed closed
  # on main until the anchor was updated here -- which is the behaviour we want.
  biv_profile_fence <- r("bridge", "fixef_profile_ready <- !is.null(payload) && !is_biv_structured")
  # #1187's own qualification receipt: the measured evidence that the narrowed
  # fence actually admits the residual bivariate route.
  a8b_receipt <- "docs/dev-log/evidence/julia-r-parity/p2-g3/a8b-biv-qualification-receipt.md"
  # Leaf `uncited-inference` (2026-09-05): the one place the three inference
  # capabilities' own two-engine numbers live. Measured at DRM.jl aee371cc9,
  # drmTMB 2fcbb0fbf, on the committed `gaussian-locscale` fixture.
  inf_receipt <- "docs/dev-log/evidence/julia-r-parity/p2-g3/uncited-inference-receipt.md"
  wald_scale_alias <- r("bridge", "Wald-only: not wired into the profile / bootstrap inventory")
  binomial_logit <- r("bridge", "drm_julia_bridge_family_type <- function(")
  hurdle_msg <- r("drmtmb", "hurdle NB2 models use {.fn truncated_nbinom2} plus a {.code hu ~ ...} formula")
  nb2_hu_refusal <- r("drmtmb", "{.fn nbinom2} models only support {.code mu}, {.code sigma}, and optional {.code zi}")
  g3 <- sprintf("bridge-side profile/bootstrap inference is unqualified (G3) on every promoted TSV row (claim_boundary at %s)", tsv_line("base_gaussian_location_scale"))
  a5 <- pm_plan_leaf(ctx, "A5")

  list(
    # ---- Response families (18) --------------------------------------------
    fam("Gaussian location-scale (ML)", "gaussian",
        boundary = sprintf("%s; %s; NOT interval coverage.", rec("se", "cell_id", "se_gaussian_location_scale"), rec("fixtures", "capability_id", "base_gaussian_location_scale")),
        next_action = g3),
    fam("Bivariate Gaussian coscale (rho12)", "biv_gaussian",
        boundary = sprintf("%s; one fixed-effects draw, NOT interval coverage.", rec("se", "cell_id", "se_biv_gaussian_rho12")),
        next_action = g3),
    fam("Student-t location-scale", "student"),
    fam("LogNormal location-scale", "lognormal"),
    fam("Gamma location-scale", "gamma",
        boundary = sprintf("fixed-effect Gamma(link = \"log\") only here; the phylo and relmat Gamma cells are ledgered on the structure rows below (%s);", pm_cite_tsv(ctx, c("phylo_gamma_beta_binomial", "general_covariance_structured")))),
    fam("Poisson counts", "poisson",
        boundary = sprintf("fixed-effect Poisson only here; phylo/relmat Poisson cells are ledgered on the structure rows (%s);", pm_cite_tsv(ctx, c("phylo_count_large_p", "general_covariance_structured")))),
    fam("NegBinomial2 (NB2) counts", "nbinom2",
        boundary = sprintf("fixed-effect NB2 only here; phylo/relmat NB2 cells are ledgered on the structure rows (%s);", pm_cite_tsv(ctx, c("phylo_count_large_p", "general_covariance_structured")))),
    fam("Zero-inflated Poisson (ZIP)", "poisson", modifier = "zi",
        boundary = sprintf("ZIP is poisson() plus a `zi ~` formula on both engines (%s);", hurdle_msg)),
    fam("Zero-inflated NB2 (ZINB)", "nbinom2", modifier = "zi",
        boundary = sprintf("ZINB is nbinom2() plus a `zi ~` formula on both engines (%s);", hurdle_msg)),
    fam("Beta proportions", "beta",
        boundary = sprintf("fixed-effect beta_family() only here; the phylo Beta cell is ledgered on the non-Gaussian phylo row (%s); relmat on beta_family() is refused (%s);", pm_cite_tsv(ctx, "phylo_gamma_beta_binomial"), pm_cite_gates(ctx, "structured_unsupported_family"))),
    fam("Truncated NB2 (zero-truncated counts)", "truncated_nbinom2"),
    # UPDATED 2027-01-01: DRModels.jl #662 gave TruncatedNegBinomial2() an `hu`
    # dpar delegating to _fit_negbin2_hu, so `truncated_nbinom2() + hu ~ ...`
    # fits identically on both engines (matching inst/extdata/julia-capabilities.tsv's
    # `hurdle_nbinom2` row). Matching on `"truncated_nbinom2"` keeps the join live
    # both before and after the legacy `nbinom2() + hu` alias is fenced.
    fam("Hurdle NB2", "truncated_nbinom2", modifier = "hu",
        boundary = sprintf("Hurdle NB2 uses truncated_nbinom2() plus a `hu ~` formula on both engines (%s);", hurdle_msg)),
    fam("Cumulative logit (ordinal)", "cumulative_logit",
        refused_note = "Cutpoints need a coefficient-label contract before the bridge can return them (docs/design/258-coefficient-naming-contract.md)."),
    # No refused_note: `base_unsupported_family` -- the gate this row used to
    # cite -- was RETIRED from the gate registry when #1172 admitted the family
    # (0 occurrences in inst/extdata/julia-gates.tsv today). Citing a retired
    # gate id here would abort generation the moment anything re-refused
    # beta_binomial, so the stale citation is removed rather than carried.
    fam("Beta-binomial proportions", "beta_binomial",
        boundary = sprintf("NAMING TRAP: TSV row `phylo_gamma_beta_binomial` (%s) evidences Gamma/Beta/Binomial phylo cells, not beta_binomial; this matrix joins on `syntax`, never on `capability_id`.", tsv_line("phylo_gamma_beta_binomial"))),
    fam("Zero-one-inflated beta", "zero_one_beta",
        refused_note = sprintf("The bridge already marshals the `zoi`/`coi` dpars (%s); the family itself is unadmitted.", r("bridge", "julia_bridge_supported_dpars <- function("))),
    fam("Tweedie (compound Poisson-Gamma)", "tweedie"),
    fam("Skew-normal location-scale", "skew_normal"),
    fam("Binomial (logistic)", "binomial",
        boundary = sprintf("%s; logit link only through the bridge (%s); NOT interval coverage.", rec("se", "cell_id", "se_binomial_trials"), binomial_logit),
        next_action = g3),

    # ---- Random-effect structure (11) --------------------------------------
    st("Gaussian random intercept (mean)", tsv_ids = "gaussian_random_intercept_mu",
       route_note = sprintf("ordinary `(1 \\| g)` marshalled by the conditional-Gaussian RI route (%s)", ri_spec),
       boundary = "ML and REML both fit with same-target coef/logLik/SE parity (SE_PASS both methods); the REML gap between methods (2.78 logLik units) is a genuine restriction, not a relabelled ML fit;"),
    st("Gaussian random slope (mean)", tsv_ids = "gaussian_random_slope_mu",
       boundary = sprintf("ML fits with same-target coef/SE parity (SE_PASS) but the Julia fit's sdpars/corpars are empty for this shape (a reporting gap, not a fit failure); REML is refused by the ENGINE itself at the pin, not only drmTMB's pre-check (%s);", jsl("retains the random-slope rejection")),
       next_action = "file the REML ArgumentError-passthrough gate defect against #1155's follow-up (ledgered in the TSV row's own next_action)"),
    st("Gaussian random effect on sigma (scale)", tsv_ids = "gaussian_sigma_random_intercept",
       route_note = sprintf("pre-Julia route-limit refusals for sigma-RE + REML and mu-RE + sigma-RE (%s)", sigma_ranef_limits),
       boundary = sprintf("ML fits but is NOT same-target parity at the 1e-4 bar (PARITY_FAIL/SE_FAIL): drmTMB integrates the sigma-RE by Laplace and DRM.jl by 32-node Gauss-Hermite quadrature, a converged-but-different-approximation gap established by an R transcription of the Julia GHQ marginal (ghq-check.tsv), not a wrong answer; REML is refused both by drmTMB's own pre-check and by the engine itself (%s; docs/dev-log/after-task/2026-09-03-f1-julia-route-surface.md);", sigma_ranef_limits)),
    st("Gaussian phylogenetic random intercept (mean)", tsv_ids = "gaussian_phylo_mean",
       boundary = sprintf("native R is implemented on both q=1 intercept cells (mc-0272 ML, mc-0274 REML; %s); the bridge row is covered on point estimates and fixed-effect SEs but NOT interval coverage (solver failure rate and raw-vs-correlation phylo SD scale, claim_boundary at %s);", rs("phylo=scope-limited (implemented 4"), tsv_line("gaussian_phylo_mean")),
       green_override = "r_bridge_status is experimental, bridge sdpars$mu reports raw-branch-length SD while native R standardises to correlation scale, and interval profiling carries a documented solver failure rate"),
    st("Gaussian spatial random intercept (mean)", tsv_ids = "general_covariance_structured",
       gate_ids = c("structured_sigma_predictor", "structured_precision_slot"),
       route_note = sprintf("spatial() marshalled as a covariance matrix (%s)", structured_types),
       boundary = sprintf("no spatial-marker receipt exists at the pin; the row's receipts are relmat cells (%s);", rec("classc", "cell_id", "gaussian_relmat")),
       next_action = "bank a spatial-marker same-target receipt before calling this axis green",
       green_override = "the covered TSV row carries relmat receipts only"),
    st("Gaussian animal-model random intercept (mean)", tsv_ids = "general_covariance_structured",
       gate_ids = c("structured_sigma_predictor", "structured_precision_slot"),
       route_note = sprintf("animal() marshalled as a covariance matrix (%s)", structured_types),
       boundary = sprintf("no animal-marker receipt exists at the pin; the row's receipts are relmat cells (%s);", rec("classc", "cell_id", "gaussian_relmat")),
       next_action = "bank an animal-marker same-target receipt before calling this axis green",
       green_override = "the covered TSV row carries relmat receipts only"),
    st("Gaussian relmat random intercept (mean)", tsv_ids = "general_covariance_structured",
       gate_ids = c("structured_sigma_predictor", "structured_precision_slot"),
       boundary = sprintf("%s; sigma ~ 1 only; NOT interval coverage;", rec("classc", "cell_id", "gaussian_relmat"))),
    st("Non-Gaussian phylogenetic random intercept (mean)",
       tsv_ids = c("phylo_count_large_p", "phylo_gamma_beta_binomial"),
       boundary = sprintf("native R is scope-limited (%s, fitting 10 of 16 non-Gaussian families at runtime while cells.tsv mc-0037/mc-0063/mc-0544 still lag as rejected_by_design, and DRModels.jl fits the same 10 of 16 families natively while both engines refuse the remaining 6); %s; %s; %s; %s; NOT interval coverage;", rs("mixes `scope-limited` (lognormal, gamma, poisson"), rec("classc", "cell_id", "poisson_phylo_p3000"), rec("phylo_ng", "cell_id", "phylo_gamma"), rec("phylo_ng", "cell_id", "phylo_binomial"), rec("phylo_ng", "cell_id", "phylo_beta"))),
    # RE-MEASURED 2026-09-05 on origin/main: the SLOPE half of this row is no
    # longer admitted-without-a-row. drmTMB #1146 (commit d240e3515) registered
    # the `structured_marker_slope` gate, and drm_julia_marker_slope_pin_supports()
    # is FALSE at the pin, so `phylo(1 + x | g)` is refused BEFORE Julia for every
    # family in drm_julia_slope_phylo_families() -- measured with nbinom2:
    # "engine = \"julia\" cannot fit a random slope inside a phylo() marker."
    # The COUPLED mu+sigma route still reaches DRM.jl with no ledger row.
    st("Non-Gaussian phylogenetic location-scale (\u03bc + log \u03c3)",
       # NOT gate_ids = "structured_marker_slope": that would report the whole
       # row as a gated refusal, but only the SLOPE half is gated -- the coupled
       # mu+sigma half is still admitted and unledgered. The gate is cited in
       # the route note instead.
       route_note = sprintf("coupled mu+sigma phylo route admitted for the registry's locscale_phylo families (%s; %s); the SLOPE route's families are declared (%s) but %s refuses `phylo(1 + x | g)` before Julia today; NO TSV row names either", locscale_phylo, r("registry", "spec(\"nbinom2\""), slope_phylo, pm_cite_gates(ctx, "structured_marker_slope")),
       boundary = sprintf("native R is scope-limited: scale-axis phylo is implemented for nbinom2 (`mc-0421`, `interval_feasible`) and zero_one_beta (`mc-0593`, `point_fit_recovery`), rejected for 10 non-Gaussian families (including gamma `mc-0256`), and coupled `mu + sigma` phylo is `not_implemented` (`mc-0426`; %s); DRModels.jl natively implements coupled `(1 | p | phylo(species))` for NegBinomial2 and Gamma (2 of 16 non-Gaussian families); on the bridge, the COUPLED route admits nbinom2/gamma/beta in the registry without a TSV row (and live 2027-01-01 probing fails in `drm_bridge` `coef_labels` / `FunctionTerm`). The SLOPE route is a registered refusal as of drmTMB #1146, measured pre-Julia for nbinom2.", rs("phylogenetic location-scale (\u03bc + log \u03c3)` is `scope-limited`")),
       next_action = "ledger the COUPLED phylo route with receipts, or fence it; the slope route needs no fence (it has one) but its gate lifts only when the pin can fit the construct"),
    st("Tweedie random intercept (mean)",
       gate_ids = "fe_only_random_effects",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_fe_only_random_effects() (%s): tweedie is in the fe-only fence cohort (%s), so an ordinary bar on any dpar aborts. MEASURED 2026-09-05, with a positive control that fitted -- %s. The previous reading of this cell, \"no bridge route: fits natively on both sides, nothing to marshal\", was wrong twice: a bridge route IS attempted, and it IS refused",
                            r("bridge", "drm_julia_refuse_fe_only_random_effects <- function("), r("bridge", "drm_julia_fe_only_fence_families <- function("), rec("classc", "cell_id", "tweedie_ri_mu_fence")),
       boundary = sprintf("native R admits an ordinary `(1 \\| g)` intercept and an independent `(0 + x \\| g)` slope on `mu` for tweedie() (%s), fit and recovered by tests/testthat/test-tweedie-location-scale.R:456-483; DRM.jl fits the same shape independently (%s). WHAT A USER SHOULD DO: use `engine = \"tmb\"` -- this route is native-only by drmTMB\'s own decision, not by a DRM.jl limit. Not Julia-ahead: identified as a drmTMB documentation gap by the 2026-09-05 Julia-ahead census (docs/dev-log/evidence/julia-r-parity/2026-09-05-julia-ahead-census.md), not a missing route.", r("drmtmb", "validate_tweedie_mu_random_terms <- function("), jsl("Tweedie random intercept (mean)")),
       next_action = "lifting the fence means admitting tweedie random effects on the bridge with receipts, not editing this row"),
    st("Gaussian phylogenetic random intercept + slope, two SDs (mean)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s), whose capability switch drm_julia_marker_slope_pin_supports() (%s) is FALSE. MEASURED 2026-09-05, with a positive control (the same call with an intercept-only marker) that fitted -- %s. THE FENCE IS STALE FOR THIS CELL: DRM.jl 1a041d089 (its #644, closing #620) now FITS the Gaussian two-SD phylogenetic slope -- its test/test_phylo_slope_two_sd.jl was re-run at DRM.jl 345892520 in that session and passes 51 of 51 assertions in 21.5 s, including a same-target drmTMB oracle -- so the limit here is drmTMB\'s, not the engine\'s. The previous reading, \"no bridge route: fits natively on both sides, nothing to marshal\", hid that",
                            r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function("), r("bridge", "drm_julia_marker_slope_pin_supports <- function("), rec("classc", "cell_id", "gaussian_phylo_slope_fence")),
       boundary = sprintf("`phylo(1 + x | species, tree = tree)` (%s) fits the independent two-SD model for Gaussian mu because `has_phylo_mu_q2_covariance` is only set for `nbinom2`/`poisson` (%s), the same five-free-parameter model DRM.jl's `#620` replicates (%s). Not Julia-ahead: also identified as a drmTMB documentation gap by the 2026-09-05 Julia-ahead census (docs/dev-log/evidence/julia-r-parity/2026-09-05-julia-ahead-census.md); the Poisson/NegBinomial2 CORRELATED two-SD model under the same formula is a separate, already-known asymmetry. WHAT A USER SHOULD DO TODAY: use `engine = \"tmb\"`, which fits exactly this model.", r("drmtmb", "phylo = \"phylo(1 + x | species, tree = tree)\""), r("drmtmb", "has_phylo_mu_q2_covariance = as.integer("), jsl("Gaussian phylogenetic random intercept + slope, two SDs (mean)")),
       next_action = "lifting the fence is a route-widening, not a switch flip: make drm_julia_marker_slope_pin_supports() family- and marker-aware, admit gaussian to the slope shape in drm_julia_phylo_payload() (today gated to drm_julia_slope_phylo_families(), which route to DRM.jl's CORRELATED _fit_corr_locscale rather than the INDEPENDENT two-SD model), and translate the two-SD block back into sdpars"),

    # ---- Estimation and inference (11) -------------------------------------
    # LEDGERED 2026-09-05 (leaf uncited-reml). This row read UNCITED on the
    # bridge axis with no TSV row at all; `gaussian_reml_location_scale` is its
    # own capability_id, NOT the ML `base_gaussian_location_scale` row, because
    # an ML receipt is not evidence for a REML claim.
    st("REML (Gaussian fixed-effect location-scale)", tsv_ids = "gaussian_reml_location_scale",
       route_note = sprintf("REML is marshalled for documented Gaussian cells and refused elsewhere (%s)", refuse_reml),
       # The receipt rows themselves are NOT cited with rec() here: they land in
       # DRM.jl AFTER the pin this artefact is generated at, and rec() verifies
       # its citation against that pin (it aborts otherwise -- verified). The
       # capability_id -> receipt join is the SCOREBOARD's, and tsv_ids above is
       # all that join needs; the numbers are quoted so this row stands alone.
       boundary = sprintf("native R is point-fit-recovery (%s): no interval claim on either side; same-target receipt measured 2026-09-05 at DRM.jl aee371cc (n = 60, seed 1) -- coefficients 9.467e-12 (4/4), REML logLik -72.4399503028797 on both engines (7.105e-14), ML/REML gap 2.817878864306 on both, estimator REML on both sides; the SE receipt does NOT pass (mean-block 3.086e-03 relative, past the 1e-3 bar) and a sigma ~ 1 control shows the gap is carried by the sigma covariate, not by REML;", rs("mc-0261/mc-0263")),
       next_action = "settle which covariance engine = \"julia\" reports for a REML fit; until then the mean-block SE difference is documented, not fixed, and no interval claim may be made here"),
    # LEDGERED 2026-09-05 (leaf uncited-reml): same story as the row above --
    # A5 had measured that the cell FITS, but an engine-direct census is not a
    # same-target comparison and no TSV row connected the capability to one.
    st("REML with ordinary random effects (Gaussian mean)", tsv_ids = "gaussian_reml_random_intercept_mu",
       route_note = sprintf("`(1 \\| g)` + REML reaches DRM.jl; sigma-RE + REML refused before Julia (%s)", sigma_ranef_limits),
       boundary = sprintf("native R is implemented on all four ordinary-RE REML cells (mc-0265/mc-0267/mc-0269/mc-0271 at interval_feasible, %s); DRM.jl admits REML for a single mean intercept only (%s); same-target receipt measured 2026-09-05 at DRM.jl aee371cc (n = 150, seed 11) -- coefficients 9.363e-11 (3/3), REML logLik 1.066e-12, SEs 3.333e-07 relative (SE_PASS at rtol 1e-3), ML/REML gap 3.111474508349 / 3.111474508348, estimator REML on both sides; NOT interval coverage, and a random SLOPE `(1 + x | g)` is NOT covered -- DRM.jl refuses it and the bridge still forwards it as a raw Julia error.", rs("mc-0265/mc-0267"), jsl("admits a single Gaussian mean intercept")),
       # A5 MERGED 2026-09-05 (commit e5cbbc5db) and DID the estim_method-oracle
       # measurement -- its result is quoted on the `Gaussian random intercept
       # (mean)` row above (SE_PASS on both methods). What is still missing is a
       # TSV row for the REML cell itself, not the measurement.
       next_action = sprintf("A5 (%s) has MEASURED this with the estim_method oracle -- see the `Gaussian random intercept (mean)` row; what is still missing is a TSV row for the REML cell itself", a5)),
    # RE-MEASURED 2026-09-05 (leaf uncited-reml). The ledger row asserted the
    # engine = "julia" path for this cell was "halted by design"; it is not --
    # the DENSE q4 call fits through the bridge and now carries a same-target
    # receipt. The BLOCK-DIAGONAL layout is the boundary, and it is a defect,
    # not merely an unmeasured corner: see the route note.
    st("REML bivariate phylogenetic location-scale (q4, all axes)", tsv_ids = "biv_q4_phylo_reml",
       route_note = sprintf("the DENSE q4 layout (one shared phylo label on all four axes) reaches DRM.jl and fits; a BLOCK-DIAGONAL q4 call (two distinct labels) is silently marshalled onto the SAME dense model -- measured, %s", "docs/dev-log/evidence/julia-r-parity/reml-uncited/receipt.md"),
       boundary = sprintf("native R is implemented across all eight q4 phylo REML cells (mc-0212..0219 at interval_feasible, %s); the bridge row is covered on coef/logLik and carries a documented coverage split (claim_boundary at %s); FIRST same-target BRIDGE receipt measured 2026-09-05 at DRM.jl aee371cc (100 tips x 5 = 500, seed 3) -- coefficients 7.470e-04 (5/5), REML logLik -930.145130378492 vs -930.165353375125 (2.022e-02, inside this row's own recorded atol 0.03), estimator REML on both sides. POINT-ONLY: NEITHER engine reports usable fixed-effect SEs on this fit. The BLOCK-DIAGONAL q4 layout is NOT covered by it;", rs("all eight `q4`"), tsv_line("biv_q4_phylo_reml")),
       green_override = "r_bridge_status is experimental, neither engine reports usable fixed-effect SEs on q4 REML, and the bridge collapses block-diagonal q4 labels onto the dense model (docs/dev-log/evidence/julia-r-parity/reml-uncited/receipt.md)",
       next_action = "refuse the block-diagonal q4 layout through engine = \"julia\" instead of collapsing it onto the dense model (docs/dev-log/evidence/julia-r-parity/reml-uncited/receipt.md)"),
    st("Wald SEs and CIs (observed information)",
       tsv_ids = "base_gaussian_location_scale",
       route_note = sprintf("Wald intervals through the bridge come from drm_julia_wald_confint() (%s); receipts live in DRM.jl's parity-se.tsv per row", wald_confint),
       boundary = sprintf("%s; %s; MEASURED 2026-09-05 at DRM.jl aee371cc9 (%s): same fixture, same call, both engines -- coefficients 1.317e-12 (4/4 name-matched, 0 only-tmb, 0 only-julia), logLik 5.684e-14, SE 6.406e-08 abs / 1.256e-06 rel (4/4), Wald endpoints on `fixef:mu:x` 6.698e-09 (lower) / 6.695e-09 (upper). ONE fixture draw on ONE route; NOT interval coverage (D-181 #2);", rec("se", "cell_id", "se_gaussian_location_scale"), rec("intervals", "cell_id", "gauss_locscale_fe", where = list(method = "wald")), inf_receipt),
       green_override = "the ledgered row is the Gaussian location-scale cell alone; Wald coverage on every other route rests on that row's own SE receipt, not on this capability row",
       next_action = "none pending on this axis; per-row SE receipts are the next_action of each family row"),
    # T11 (Shinichi, 2026-09-24): these two rows read CITED-LIMITED from
    # family receipts joined through the cellmap, computed by
    # pm_method_row() -- not typed as prose. Each `extra_boundary` below is
    # UNCHANGED prose from before S1b (still cited against
    # biv_profile_fence/a8b_receipt/wald_scale_alias); only the "how is this
    # row cited at all" clause is now data-driven. The old "give DRM.jl's
    # parity-intervals.tsv a capability_id column" next_action is gone: S1b
    # solved the join a different way (drmTMB's own cellmap), so asking
    # upstream for a schema change is no longer the open question.
    pm_method_row(ctx, "Profile-likelihood CIs", "profile",
      route_note = sprintf("bridge profile intervals support one fixed-effect coefficient, one Gaussian phylo SD target, or all four q4 axes (%s)", interval_targets),
      extra_boundary = sprintf(
        "STANDING BIVARIATE BOUNDARY, NARROWED rather than closed -- #1187 merged 2026-09-07 (drmTMB fa8da23f1). drm_julia_wald_targets() now sets `fixef_profile_ready <- !is.null(payload) && !is_biv_structured` (%s), where `is_biv_structured` additionally requires a tree/matrix/kwarg covariance provider, so a PLAIN residual bivariate fit is now READY where it was unconditionally refused. MEASURED on that route (%s): `profile_targets()` returns 9 rows, 7 profile-ready, all 7 profiling to finite intervals; same-target agreement against engine = \"tmb\" is 2.146e-06 on `fixef:mu1:x` and 6.450e-06 on `fixef:rho12:(Intercept)`, both inside the 1e-4 bar, with the 1e-9 red control FAILING both (the check can fail). The 2 rows that remain not-ready are the response-scale `sigma1`/`sigma2` display aliases, Wald-only by design (%s). STILL FENCED: a bivariate fit that DOES carry a covariance provider, which reports profile_note=\"missing_tmb_parameter\".",
        biv_profile_fence, a8b_receipt, wald_scale_alias),
      next_action = "none pending on the family-specific join (S1b, cellmap-based); a GENERIC (cross-family) profile-likelihood method claim is an owner decision, not scheduled on any leaf"),
    pm_method_row(ctx, "Parametric bootstrap CIs", "bootstrap",
      route_note = sprintf("bridge bootstrap intervals support one fixed-effect coefficient, one Gaussian phylo SD target, or all four q4 axes (%s)", interval_targets),
      extra_boundary = sprintf(
        "STANDING BIVARIATE BOUNDARY, NARROWED rather than closed -- #1187 merged 2026-09-07. The same `fixef_profile_ready` line (%s) gates bootstrap as well as profile, and now admits a plain residual bivariate fit: confint(method = \"bootstrap\") returns an interval where it previously refused. MEASURED (%s): R = 99, seed = 20260905 -- `fixef:mu1:x` tmb [0.189390, 0.454525] vs julia [0.233072, 0.447526]; `fixef:rho12:(Intercept)` tmb [0.224018, 0.484242] vs julia [0.216558, 0.499635]; 0 of 99 replicates failed on EITHER engine on EITHER target, and both pairs overlap -- a distributional-overlap check, not endpoint equality, because the engines draw from independent RNG streams. STILL FENCED: a bivariate fit carrying a covariance provider. MASKED RESPONSES, CLOSED on both sides but the tracking issue is still open: drmTMB #1226 (merged 2026-09-06) supplies mask-preserving replicates under `missing = miss_control(response = \"include\")`, and DRM.jl's engine-side counterpart `_restore_response_mask!` is on DRM.jl main; issue #1188 remains OPEN.",
        biv_profile_fence, a8b_receipt),
      next_action = "none pending on the family-specific join (S1b, cellmap-based); a GENERIC (cross-family) parametric-bootstrap method claim is an owner decision, not scheduled on any leaf"),
    st("AGHQ adaptive-quadrature marginal estimator",
       route_note = "no bridge route: nothing to marshal on the R side",
       boundary = sprintf("native R has an INTERNAL implementation with no exported symbol (R/aghq-coxreid.R, tests/testthat/test-aghq-coxreid.R), so no estimator a user can select from drmTMB() -- `planned` records the exposure gap, not an empty R/ (%s); DRM.jl's is Poisson `(1 \\| g)` only (%s).", rs("`R/aghq-coxreid.R` (added 2026-07-18"), jsl("Poisson `(1 | g)` only")),
       next_action = "owner decision: expose or fence (not on any leaf)"),
    st("Variational (VA/ELBO) marginal estimator",
       route_note = "no bridge route: nothing to marshal on the R side",
       boundary = sprintf("planned on both sides (%s; %s).", rs("| Variational (VA/ELBO) marginal estimator |"), js("Variational (VA/ELBO) marginal estimator")),
       next_action = "owner decision: not on any leaf"),
    st("Chi-bar-square boundary LRT p-value", tsv_ids = "accessor_chibar_boundary",
       route_note = sprintf("BRIDGE ROUTE EXISTS: `lrt_boundary()` admits a `drmTMB_julia` fit and `chibar_pvalue()` is a pure function of (statistic, q), so it is engine-independent (%s)", rs("BRIDGE AXIS for this pair (leaf `uncited-accessors`")),
       boundary = sprintf("PORTED 2026-09-05 (drmTMB #1116): R/lrt-boundary.R exports chibar_pvalue()/lrt_boundary(), so both sides are `implemented` (%s; %s), with DRM.jl's REML and MAP guards plus R-side additions. CORRECTION 2026-09-05 (leaf `uncited-accessors`): the earlier text here said \"there is no bridge cell and neither capability TSV can ledger one\", and that was WRONG -- the port\'s own live receipt fits the R side NATIVELY, so it was silent on the bridge axis, but lrt_boundary() DOES accept two engine=\"julia\" fits and was measured against DRM.jl\'s own lrt_boundary on the same payload (0.000e+00 on the statistic, 1.986e-76 on the p-value; 2.012e-11 against the same pair fitted engine=\"tmb\"). Ledgered `partial`, not `covered`: ONE fixture, ML only, q = 2 and REML still native-only;", rs("`Chi-bar-square boundary LRT p-value` moved from `planned` to `implemented` on"), jsl("exports `chibar_pvalue`/`lrt_boundary`")),
       next_action = "measure q = 2 and a REML pair through engine = \"julia\"; those two cells are what stands between this row and covered. NOT claimed: coverage or calibration of the boundary p-value on either side"),
    st("Model comparison suite (LRT/anova/AICc/weights/update)", tsv_ids = "accessor_model_comparison",
       route_note = sprintf("BRIDGE ROUTE EXISTS for `aicc()` via `aicc.default()`, which works because `logLik.drmTMB_julia()` reports `df` and `nobs`; `anova()` and `weights()` now carry `drmTMB_julia` methods (%s)", rs("BRIDGE AXIS for this suite (leaf `uncited-accessors`")),
       boundary = sprintf("PARTIALLY PORTED 2026-09-05 (drmTMB #1117), hence `scope-limited` and not `implemented`: aicc() is exported, drm_lrtest() is implemented but unexported, anova.drmTMB() still aborts, and there is no update.drmTMB() method (%s); DRM.jl\'s `weights` member is prior weights, not model weights (%s). CORRECTION 2026-09-05 (leaf `uncited-accessors`): the earlier route_note here said \"no bridge route: nothing to marshal on the R side\", and that was WRONG -- aicc() reaches an engine=\"julia\" fit and equals DRM.jl\'s own aicc to 0.000e+00. Two bridge-side defects were fixed in passing: anova(julia_fit) failed with a bare UseMethod error, and weights(julia_fit) returned NULL SILENTLY where the native engine returns ones;", rs("`Model comparison suite (LRT/anova/AICc/weights/update)` moved from `planned` to"), jsl("It is **not** Akaike / model weights")),
       next_action = "export drm_lrtest() and wire anova.drmTMB() to it, then re-word this row (tests/testthat/test-model-comparison.R already covers the function, on both engines)"),
    st("Heritability/repeatability/ICC accessors", tsv_ids = "accessor_variance_ratio",
       route_note = sprintf("no bridge route: FENCED at %s -- the accessors need the working-scale (log-SD) parameter vector and the covariance of the structured SDs, neither of which a `drmTMB_julia` fit exposes (%s)", r("heritability", "drm_variance_ratio_julia_fence <- function("), rs("BRIDGE axis the three accessors are FENCED")),
       boundary = sprintf("native R is point-fit-recovery (%s), re-checked 2026-09-05 and unchanged: delta-method Wald interval with a small-N sanity check, no coverage study. The bridge fence is `unsupported`, MEASURED not assumed -- the full bridge covariance one layer down IS the working-scale matrix (log-SD diagonal 1.824454e-02 julia vs 1.824453e-02 tmb), so this is `not wired`, not `not possible`. SEPARATE CAPABILITY, no row here: DRM.jl\'s coevolution accessors were ported to native R on 2026-09-05 (drmTMB #1118 -- coevolution_cor/vc/summary, tests/testthat/test-coevolution-accessors.R, which DOES carry a bridge route); neither twin\'s capability-status.md names them, so this matrix cannot join them;", rs("`Heritability/repeatability/ICC accessors` moved to")),
       next_action = sprintf("owner decision: wire the bridge off `fit$bridge$vcov` (feasibility measured) or record the fence as permanent; a native coverage campaign remains an owner decision (D-139); give the coevolution accessors a capability row on BOTH sides so they join this table (%s)", pm_plan_leaf(ctx, "A7"))),

    # ---- Bivariate structure and missing data (5) --------------------------
    st("Bivariate structured random effect on all four axes (q4 PLSM)",
       tsv_ids = "biv_q4_phylo_reml", gate_ids = c("biv_invalid_partial_phylo", "biv_rho12_phylo"),
       boundary = sprintf("native R is point-fit-recovery (%s: single-target high-info `animal` mc-0137..0140 and `relmat` mc-0159..0162 reach `interval_feasible`, while flagship ML `phylo` mc-0093..0096 and `spatial` mc-0115..0118 stay `diagnostic_only` without usable `vcov()`, re-confirmed 2027-01-01 on 0.9.0); the only ledgered bridge cell is the REML q4 row; the ML q4 route has no TSV row of its own;", rs("predominantly `diagnostic_only`")),
       next_action = "ledger the ML q4 bridge route (tests/testthat/test-julia-phylo-q4-corpairs.R exercises it)"),
    st("Cross-family bivariate (different families for y1 y2)",
       tsv_ids = "cross_family_latent", gate_ids = c("xfam_missing_route", "xfam_rho12_formula", "xfam_dispersionless_sigma"),
       route_note = sprintf("reachable from R via drmTMB_julia_xfam_bridge (%s)", xfam_bridge),
       boundary = sprintf("native R has no mixed pair (%s) so no native comparator can exist; DRM.jl lists it `missing` by its own non-promotion call (%s);", rs("`Cross-family"), jsl("No promotion")),
       next_action = "none: the boundary is signed (D-179 #3); do not spend simulation-recovery compute here"),
    st("Missing-response handling (native, per fitted route)",
       tsv_ids = "gaussian_response_mask", gate_ids = "base_missing_response_nongaussian",
       boundary = sprintf("the bridge covers Gaussian masks only; non-Gaussian masks are gated; DRM.jl implements masked/partial-pair `miss_control(response = \"include\")` on bivariate `Gaussian`/`LogNormal`/`Student` and univariate `Gaussian`, while its native row stays `missing` under #49 because on the 13 univariate non-Gaussian routes it is auto listwise deletion (%s);", jsl("the same underlying operation as `drm_listwise`"))),
    st("Missing-predictor imputation (mi())",
       gate_ids = c("base_impute", "base_missing_predictor_model"),
       route_note = "the joint mi() payload reaches DRM.jl through the joint bridge (tests/testthat/test-julia-joint-call.R); NO TSV row",
       boundary = sprintf("DRM.jl fences mi() out of the twin claim (D-181/D-209 \u00a73, %s); no R-parity claim is made for the route.", jsl("D-181 (2026-08-28, reaffirmed by")),
       next_action = "owner decision: the fence is recorded, not pending"),
    st("R to Julia bridge (engine=julia)",
       tsv_ids = "engine_control_surface",
       route_note = sprintf("the whole bridge ledger: %d TSV rows (%s) and %d gates (%s)", nrow(ctx$tsv), ctx$files$tsv, nrow(ctx$gates), ctx$files$gates),
       boundary = sprintf("the bridge exists on both sides (%s); its control surface is a PERMANENTLY narrow whitelist -- only `optimizer$g_tol`, `optimizer$algorithm` and (q4 only) `optimizer$q4_vcov` cross to DRM.jl, and every other `drm_control()` field refuses before JuliaCall; the two surfaces are not reconcilable, so no parity claim exists for this row;", js("R to Julia bridge (engine=julia)")),
       next_action = "none: the boundary is permanent (drmTMB#1108, 2026-09-05); keep the totality test green (tests/testthat/test-julia-optimizer-controls.R)"),

    # ---- Reconciled SD-regression bridge receipts & pre-Julia refusals (12) --
    # Measured 2027-01-01 on Totoro (DRModels.jl tools/parity_uncited_sd.R ->
    # docs/dev-log/evidence/parity-classc.tsv).
    # Same pin-safe pattern as the REML rows above: receipt cell_ids are quoted
    # in prose rather than via rec() so generation also succeeds at older pins
    # while the scoreboard joins `tsv_ids` -> `parity-classc.tsv` automatically.
    st("Poisson animal slope-only coefficient with predictor-dependent SD",
       tsv_ids = "poisson_animal_slope_sd",
       route_note = sprintf("admitted by drm_julia_poisson_animal_sd_slope_route_admitted() (%s) for supplied A, Ainv, and pedigree", r("bridge", "drm_julia_poisson_animal_sd_slope_route_admitted <- function(")),
       boundary = sprintf("R status recorded at %s; measured 2027-01-01 on Totoro (DRModels.jl docs/dev-log/evidence/parity-classc.tsv cells poisson_animal_slope_sd_A, poisson_animal_slope_sd_Ainv, poisson_animal_slope_sd_pedigree, drmtmb_code_hash 2415fac2): all 3 providers PARITY_PASS and SE_PASS (max coef diff 2.115e-08, logLik diff <= 8.413e-12, SE rel <= 9.405e-08); one fixture per provider, NOT interval coverage;", rs("Poisson animal slope-only coefficient with predictor-dependent SD")),
       next_action = "add a matching capability row in DRModels.jl docs/design/capability-status.md and keep test-julia-poisson-animal-slope-sd-parity.R green"),
    st("Gamma crossed (distinct groups) and ordinary + relmat intercept predictor-dependent SDs (native only)",
       tsv_ids = "gamma_crossed_and_ord_relmat_sd",
       route_note = "two-field Gamma SD regression marshalled through the bridge for crossed ordinary (1 \\| g1) + (1 \\| g2) and ordinary (1 \\| g2) + relmat(1 \\| id, K) intercepts",
       boundary = sprintf("R status recorded at %s; measured 2027-01-01 on Totoro (DRModels.jl docs/dev-log/evidence/parity-classc.tsv cells gamma_crossed_sd and gamma_ord_relmat_sd, drmtmb_code_hash 2415fac2): both routes PARITY_PASS and SE_PASS across all 7 coefficients (max coef diff 4.581e-08, logLik diff <= 5.707e-11, SE rel <= 3.341e-07); one fixture per route, NOT interval coverage;", rs("Gamma crossed (distinct groups) and ordinary + relmat intercept predictor-dependent SDs (native only)")),
       next_action = "add a matching capability row in DRModels.jl docs/design/capability-status.md (and revisit the legacy native-only wording separately)"),
    st("Gamma animal correlated q2 (intercept + slope) with coefficient-specific SDs (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): drm_julia_gamma_animal_sd_slope_route_admitted() (%s) excludes labelled animal(1 + x \\| p \\| id) blocks so correlated q2 is refused pre-Julia rather than dropping the correlation (measured 2027-01-01 with live unlabelled positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell gamma_animal_corr_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function("), r("bridge", "drm_julia_gamma_animal_sd_slope_route_admitted <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route through drmTMB today (tests/testthat/test-gamma-animal-q2-correlated-sd.R); engine = \"julia\" refuses labelled animal(1 + x \\| p \\| id) correlated q2 pre-Julia while unlabelled independent animal(1 + x \\| id) keeps fitting.", rs("Gamma animal correlated q2 (intercept + slope) with coefficient-specific SDs (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires passing keep_block_label = TRUE plus recov/corpars marshalling for Gamma animal q2 and measuring parity receipts"),
    st("Gamma and NB2 same-group intercept + slope with `coef`-selected SDs (native only)",
       tsv_ids = "gamma_nb2_same_group_sd",
       route_note = "two-field same-group independent (1 \\| id) + (0 + x \\| id) SD regression with coef-selected sd() targets marshalled through the bridge for Gamma and NB2",
       boundary = sprintf("R status recorded at %s; measured 2027-01-01 on Totoro (DRModels.jl docs/dev-log/evidence/parity-classc.tsv cells gamma_same_group_sd and nb2_same_group_sd, drmtmb_code_hash 2415fac2): both families PARITY_PASS and SE_PASS across all 7 coefficients (max coef diff 8.001e-08, logLik diff <= 3.365e-10, SE rel <= 4.627e-07); one fixture per family, independent terms only, NOT interval coverage;", rs("Gamma and NB2 same-group intercept + slope with `coef`-selected SDs (native only)")),
       next_action = "add a matching capability row in DRModels.jl docs/design/capability-status.md (and revisit the legacy native-only wording separately)"),
    st("Zero-inflated Poisson plain independent slope without `sd()` (native only)",
       gate_ids = "ordinary_mean_re_unlabelled",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_ordinary_mean_re_unlabelled() (%s): plain Poisson/ZIP ordinary random-effect bars without sd() abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell zip_plain_indep_slope_fence)", r("bridge", "drm_julia_refuse_ordinary_mean_re_unlabelled <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-zi-poisson-plain-slope.R); engine = \"julia\" refuses ordinary mean bars without sd() on poisson() before Julia starts.", rs("Zero-inflated Poisson plain independent slope without `sd()` (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires wiring unlabelled resd echo for Poisson/ZIP ordinary random effects"),
    st("Gaussian structured q2 (animal, relmat, phylo; unlabelled and labelled) with coefficient-specific SDs (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): Gaussian structured (1 + x \\| g) animal, relmat, and phylo q2 terms abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell gaussian_structured_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-gaussian-structured-q2-sd.R); engine = \"julia\" refuses all three providers (unlabelled and labelled) before Julia starts.", rs("Gaussian structured q2 (animal, relmat, phylo; unlabelled and labelled) with coefficient-specific SDs (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires Gaussian structured q2 bridge marshalling and receipts"),
    st("Poisson and NB2 structured q2 (animal, relmat, phylo, spatial) with coefficient-specific SDs; NB2 labelled animal q2 (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): Poisson and NB2 structured (1 + x \\| g) q2 terms across animal, relmat, phylo, and spatial (including labelled NB2 animal q2) abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell count_structured_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-poisson-structured-q2-sd-regression.R, test-nbinom2-structured-q2-sd-regression.R); engine = \"julia\" refuses all four providers before Julia starts.", rs("Poisson and NB2 structured q2 (animal, relmat, phylo, spatial) with coefficient-specific SDs; NB2 labelled animal q2 (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires count structured q2 bridge marshalling and receipts"),
    st("Binomial phylo and spatial q2 with coefficient-specific SDs (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): Binomial phylo(1 + x \\| g) and spatial(1 + x \\| g) q2 terms abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell binomial_phylo_spatial_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only through drmTMB today (tests/testthat/test-binomial-phylo-spatial-q2-sd.R); note DRModels.jl has test/test_binomial_phylo_spatial_q2_sd.jl natively, while drmTMB's bridge refuses phylo/spatial q2 pre-Julia.", rs("Binomial phylo and spatial q2 with coefficient-specific SDs (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires widening drm_julia_refuse_marker_slope_unsupported() and bridge payload marshalling for Binomial phylo/spatial q2"),
    st("Gaussian spatial q2 (unlabelled and labelled) with coefficient-specific SDs (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): Gaussian spatial(1 + x \\| id) and labelled spatial(1 + x \\| blk \\| id) q2 terms abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell gaussian_spatial_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-gaussian-spatial-q2-sd.R); engine = \"julia\" refuses unlabelled and labelled Gaussian spatial q2 before Julia starts.", rs("Gaussian spatial q2 (unlabelled and labelled) with coefficient-specific SDs (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires Gaussian spatial q2 bridge marshalling and receipts"),
    st("Poisson and NB2 labelled relmat q2 with coefficient-specific SDs (native only)",
       gate_ids = "structured_marker_slope",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_refuse_marker_slope_unsupported() (%s): Poisson and NB2 labelled relmat(1 + x \\| blk \\| id) q2 terms abort pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell count_labelled_relmat_q2_sd_fence)", r("bridge", "drm_julia_refuse_marker_slope_unsupported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-count-labelled-relmat-q2-sd.R); engine = \"julia\" refuses labelled relmat q2 before Julia starts.", rs("Poisson and NB2 labelled relmat q2 with coefficient-specific SDs (native only)")),
       next_action = "use engine = \"tmb\" today; lifting requires labelled count relmat q2 bridge marshalling and receipts"),
    st("Poisson, NB2 and Gamma ordinary `mu` SD regression with `miss_control(response = \"include\")` (native only)",
       gate_ids = "base_missing_response_nongaussian",
       route_note = sprintf("the bridge REFUSES this route before Julia starts, at drm_julia_missing_supported() (%s): response = \"include\" on Poisson, NB2, and Gamma aborts pre-Julia (measured 2027-01-01 with live positive control in DRModels.jl docs/dev-log/evidence/parity-classc.tsv cell nongaussian_sd_miss_include_fence)", r("bridge", "drm_julia_missing_supported <- function(")),
       boundary = sprintf("R status recorded at %s; native-only route today (tests/testthat/test-poisson-sd-missing-include.R, test-nb2-gamma-sd-missing-include.R); engine = \"julia\" restricts response = \"include\" to Gaussian, biv_lognormal, and biv_student.", rs("Poisson, NB2 and Gamma ordinary `mu` SD regression with `miss_control(response = \"include\")` (native only)")),
       next_action = "use engine = \"tmb\" (or miss_control(response = \"drop\")) today; lifting requires auditing non-Gaussian response masks in DRModels.jl"),
    st("Julia bridge: Poisson, NB2 and Gamma `relmat` slope-only SD, NB2 and Gamma coordinate `spatial` slope-only SD, and NB2 animal slope-only SD (supplied `A`); `K` used as supplied",
       tsv_ids = "structured_slope_sd_bridge",
       route_note = sprintf("all six routes admitted pre-Julia (drm_julia_poisson_relmat_sd_slope_route_admitted() %s, drm_julia_nbinom2_structured_sd_slope_route_admitted() %s, drm_julia_gamma_structured_sd_slope_route_admitted() %s, drm_julia_nbinom2_animal_sd_slope_route_admitted() %s)", r("bridge", "drm_julia_poisson_relmat_sd_slope_route_admitted <- function("), r("bridge", "drm_julia_nbinom2_structured_sd_slope_route_admitted <- function("), r("bridge", "drm_julia_gamma_structured_sd_slope_route_admitted <- function("), r("bridge", "drm_julia_nbinom2_animal_sd_slope_route_admitted <- function(")),
       boundary = sprintf("R status recorded at %s; measured 2027-01-01 on Totoro (DRModels.jl docs/dev-log/evidence/parity-classc.tsv cells poisson_relmat_slope_sd_raw_k, nb2_relmat_slope_sd_raw_k, gamma_relmat_slope_sd_raw_k, nb2_spatial_slope_sd, gamma_spatial_slope_sd, nb2_animal_slope_sd_raw_a, drmtmb_code_hash 2415fac2): all 6 routes PARITY_PASS and SE_PASS (max coef diff 1.417e-07, logLik diff <= 3.097e-10, SE rel <= 1.123e-06); one fixture per route, NOT interval coverage;", rs("Julia bridge: Poisson, NB2 and Gamma `relmat` slope-only SD")),
       next_action = "add a matching capability row in DRModels.jl docs/design/capability-status.md and keep tests/testthat/test-julia-b18/b25/b26/b28 slope-SD tests green")
  )
}

# ---- build + render --------------------------------------------------------

# A boundary or next action counts as CITED when it carries a file:line, a
# receipt id, a gate id, or a docs/ or tests/ path.
pm_is_cited <- function(x) {
  grepl(":[0-9]+\\b|receipt |gate `|docs/|tests/", x, perl = TRUE)
}

# The honest state of ONE row (Pre-G0 amendments A4-A7): DEFECT, GREEN, FENCED,
# OWNER-DECISION, CITED-PARTIAL, CITED-LIMITED, or UNCITED, evaluated in that
# order -- the FIRST match wins (A4). `defects` and `fences` are read from
# inst/extdata/julia-{defects,fences}.tsv, keyed on `capability` -- the row's
# rendered NAME, the same string a human reads in the matrix, never a TSV
# `capability_id` (a fence or a defect is a decision ABOUT A ROW, not about one
# underlying ledger cell).
#   green                 the existing mechanical GREEN rule, unchanged (A4)
#   gate_ids              gate_id(s) this row's bridge_route already cites; a
#                         fence mentioned only in prose (a claim_boundary) does
#                         NOT fence the row (A4) -- only a real gate_id or a
#                         `fences` row does
#   r_bridge_status       the RAW `julia-capabilities.tsv` r_bridge_status for
#                         a TSV-joined row (NA when unledgered, gated, or the
#                         joined rows disagree) -- D-233's own axis (A6)
#   boundary              the rendered claim_boundary/NEXT text for this row
#   native_scope_limited  TRUE when native_R or native_Julia reads
#                         `scope-limited` for this capability
pm_honest_state <- function(capability, green, gate_ids, r_bridge_status,
                            boundary, native_scope_limited, defects, fences) {
  if (capability %in% defects$capability) {
    return("DEFECT")
  }
  if (isTRUE(green)) {
    return("GREEN")
  }
  gated <- length(gate_ids) > 0L && any(nzchar(gate_ids))
  signed <- capability %in% fences$capability[fences$status == "signed"]
  if (gated || signed) {
    return("FENCED")
  }
  if (capability %in% fences$capability[fences$status == "pending-owner"]) {
    return("OWNER-DECISION")
  }
  cited <- pm_is_cited(boundary)
  if (cited && identical(r_bridge_status, "partial")) {
    return("CITED-PARTIAL")
  }
  if (cited && (identical(r_bridge_status, "experimental") ||
                identical(r_bridge_status, "unsupported") ||
                isTRUE(native_scope_limited))) {
    return("CITED-LIMITED")
  }
  # A cited row whose bridge evidence already meets the stronger `supported`
  # bar, but which is not GREEN because its claim_status is held below
  # `covered` (promotion is maintainer-only), is cited evidence above D-233's
  # `partial` bar rather than a gap. Checked after CITED-LIMITED so a
  # scope-limited native side still reads CITED-LIMITED.
  if (cited && identical(r_bridge_status, "supported")) {
    return("CITED-PARTIAL")
  }
  "UNCITED"
}

# A NEXT/boundary addendum for FENCED-via-`julia-fences.tsv`, OWNER-DECISION,
# and DEFECT rows, derived from that TSV row's own text and file:line so it
# cannot go stale the way a hand-typed curated string can (S1a). A FENCED row
# resolved by an ordinary gate join already carries its gate citation in
# `bridge_route`, so `gated` suppresses a redundant note there. Empty string
# for every other state.
pm_state_derived_note <- function(ctx, state, capability, gated) {
  if (identical(state, "DEFECT")) {
    i <- match(capability, ctx$defects$capability)
    return(sprintf(" DEFECT (%s): %s (receipt %s).",
                   pm_cite(ctx$files$defects, ctx$defects$line[[i]]),
                   ctx$defects$finding[[i]], ctx$defects$receipt[[i]]))
  }
  if (identical(state, "FENCED") && !gated) {
    i <- match(capability, ctx$fences$capability)
    return(sprintf(" FENCE (%s): %s.",
                   pm_cite(ctx$files$fences, ctx$fences$line[[i]]),
                   ctx$fences$decision[[i]]))
  }
  if (identical(state, "OWNER-DECISION")) {
    i <- match(capability, ctx$fences$capability)
    return(sprintf(" OWNER-DECISION (%s): ticket %s, owner %s -- %s.",
                   pm_cite(ctx$files$fences, ctx$fences$line[[i]]),
                   ctx$fences$ticket[[i]], ctx$fences$owner[[i]], ctx$fences$decision[[i]]))
  }
  ""
}

# Named R capability rows awaiting a route-by-route crosswalk. This explicit
# list keeps new, unreviewed rows fail-closed instead of silently admitting them.
pm_pending_capabilities <- function() c("Poisson animal slope-only coefficient with predictor-dependent SD",
"Gaussian ordinary correlated q3 and q4 blocks with one SD formula per coefficient (native only)",
"Gaussian correlated q2, same-group, relmat/spatial, and mu + sigma joint predictor-dependent SDs (native only)",
"Poisson phylo/relmat slope-only, same-group/crossed, and ordinary + structured intercept predictor-dependent SDs (native only)",
"NB2 relmat/spatial intercept, phylo/relmat slope-only, and ordinary + structured intercept predictor-dependent SDs (native only)",
"Poisson phylo_interaction intercept and slope-only pair-level predictor-dependent SDs (native only)",
"Gamma crossed (distinct groups) and ordinary + relmat intercept predictor-dependent SDs (native only)",
"Gamma animal correlated q2 (intercept + slope) with coefficient-specific SDs (native only)",
"Gamma ordinary + animal/phylo/spatial intercept predictor-dependent SDs (native only)",
"Gamma and NB2 same-group intercept + slope with `coef`-selected SDs (native only)",
"Zero-inflated Poisson plain independent slope without `sd()` (native only)",
"Gaussian structured q2 (animal, relmat, phylo; unlabelled and labelled) with coefficient-specific SDs (native only)",
"Gaussian structured `sigma` intercept (phylo, animal, relmat, spatial) with predictor-dependent SD (native only)",
"Gaussian and NB2 phylo_interaction pair-level predictor-dependent SDs (Gaussian slope-only; NB2 intercept and slope-only) (native only)",
"Poisson and NB2 structured q2 (animal, relmat, phylo, spatial) with coefficient-specific SDs; NB2 labelled animal q2 (native only)",
"Gamma slope-only phylo, spatial and relmat predictor-dependent SDs (native only)",
"Binomial phylo and spatial q2 with coefficient-specific SDs (native only)",
"NB2 and Gamma joint ordinary `mu` plus `sigma` intercepts, each with an SD formula (native only)",
"Gaussian spatial q2 (unlabelled and labelled) with coefficient-specific SDs (native only)",
"Poisson and NB2 labelled relmat q2 with coefficient-specific SDs (native only)",
"Poisson, NB2 and Gamma ordinary `mu` SD regression with `miss_control(response = \"include\")` (native only)",
"Julia bridge: Poisson, NB2 and Gamma `relmat` slope-only SD, NB2 and Gamma coordinate `spatial` slope-only SD, and NB2 animal slope-only SD (supplied `A`); `K` used as supplied"
)

pm_build_matrix <- function(ctx) {
  pending <- pm_pending_capabilities()
  explicit <- pm_capability_entries(ctx)
  got_explicit <- vapply(explicit, `[[`, character(1L), "name")
  unreconciled <- setdiff(pending, got_explicit)
  entries <- c(explicit, lapply(unreconciled, function(name) {
    i <- match(name, ctx$r_status$capability)
    if (is.na(i)) stop("pending capability absent from R status: ", name, call. = FALSE)
    list(name = name,
         bridge_route = "Not yet reconciled against the bridge ledger",
         r_bridge_status = "unreconciled", claim_status = "unreconciled",
         boundary = sprintf("R status recorded at %s; route-specific Julia and bridge evidence requires review.",
                            pm_cite(ctx$files$r_status, ctx$r_status$line[[i]])),
         next_action = "reconcile each route, source pair, and receipt before making a parity claim",
         green_override = "pending route-specific reconciliation", gate_ids = character(),
         r_bridge_status_raw = NA_character_)
  }))
  names_r <- ctx$r_status$capability
  got <- vapply(entries, `[[`, character(1L), "name")
  if (!identical(sort(got), sort(names_r))) {
    stop("entry table and capability-status.md disagree: missing ",
         paste(setdiff(names_r, got), collapse = ", "), "; extra ",
         paste(setdiff(got, names_r), collapse = ", "), call. = FALSE)
  }
  only_j <- setdiff(ctx$j_status$capability, names_r)
  only_r <- setdiff(names_r, ctx$j_status$capability)
  unexpected_only_r <- setdiff(only_r, pending)
  if (length(unexpected_only_r)) {
    stop("drmTMB capability names absent from DRM.jl's file: ", paste(unexpected_only_r, collapse = ", "), call. = FALSE)
  }
  entries <- entries[match(names_r, got)]
  j_label <- ctx$drmjl_label(ctx$files$j_status)
  rows <- lapply(entries, function(e) {
    nr <- pm_status_cell(ctx$r_status, e$name, ctx$files$r_status)
    j_index <- match(e$name, ctx$j_status$capability)
    nj <- if (is.na(j_index)) sprintf("UNCITED -- no row of this name in %s", j_label) else
      pm_status_cell(ctx$j_status, e$name, j_label)
    mechanical_green <- !is.na(j_index) && ctx$r_status$status[match(e$name, ctx$r_status$capability)] == "implemented" &&
      ctx$j_status$status[j_index] == "implemented" &&
      grepl("^covered \\(", e$claim_status)
    green <- mechanical_green && !nzchar(e$green_override)
    boundary <- e$boundary
    if (mechanical_green && nzchar(e$green_override)) {
      boundary <- paste0("NOT GREEN despite a covered row: ", e$green_override, ". ", boundary)
    }
    boundary <- sub(";\\s*$", ".", boundary)
    if (nzchar(e$next_action)) boundary <- paste0(boundary, " NEXT: ", e$next_action, ".")
    if (!green && !pm_is_cited(boundary)) {
      stop("non-green row without a cited boundary or next action: ", e$name, call. = FALSE)
    }
    gated <- length(e$gate_ids) > 0L && any(nzchar(e$gate_ids))
    native_scope_limited <- ctx$r_status$status[match(e$name, ctx$r_status$capability)] == "scope-limited" ||
      (!is.na(j_index) && ctx$j_status$status[j_index] == "scope-limited")
    honest_state <- pm_honest_state(
      capability = e$name, green = green, gate_ids = e$gate_ids,
      r_bridge_status = e$r_bridge_status_raw, boundary = boundary,
      native_scope_limited = native_scope_limited,
      defects = ctx$defects, fences = ctx$fences
    )
    boundary <- paste0(boundary, pm_state_derived_note(ctx, honest_state, e$name, gated))
    data.frame(
      capability = e$name, green = green, native_R = nr, native_Julia = nj,
      bridge_route = e$bridge_route, r_bridge_status = e$r_bridge_status,
      claim_status = e$claim_status, honest_state = honest_state, boundary = boundary,
      stringsAsFactors = FALSE
    )
  })
  mat <- do.call(rbind, rows)
  empty <- vapply(mat, function(col) any(!nzchar(trimws(as.character(col)))), logical(1L))
  if (any(empty)) {
    stop("empty cells in column(s): ", paste(names(mat)[empty], collapse = ", "), call. = FALSE)
  }
  attr(mat, "drmjl_only") <- only_j
  mat
}

# A capability name is code-spanned unless it already carries backticks
# (DRM.jl's `... (`algorithm = :em`)` rows), which would nest and mis-render.
pm_md_name <- function(x) {
  if (grepl("`", x, fixed = TRUE)) x else paste0("`", x, "`")
}

pm_md_cell <- function(x) {
  x <- gsub("\r?\n", " ", x)
  # `\|` is already an escaped pipe in a route note; escape only bare pipes.
  gsub("(?<!\\\\)\\|", "\\\\|", x, perl = TRUE)
}

pm_render <- function(ctx, mat) {
  only_j <- attr(mat, "drmjl_only")
  routes <- pm_admitted_routes(ctx$registry, ctx$supported_dpars)
  missing_routes <- pm_routes_without_row(routes, ctx$tsv)
  n_green <- sum(mat$green)
  cols <- c("capability", "native_R", "native_Julia", "bridge_route", "r_bridge_status", "claim_status", "honest_state", "boundary")
  header <- paste0("| ", paste(cols, collapse = " | "), " |")
  sep <- paste0("|", paste(rep("---", length(cols)), collapse = "|"), "|")
  body <- vapply(seq_len(nrow(mat)), function(i) {
    cells <- vapply(cols, function(cn) pm_md_cell(mat[[cn]][[i]]), character(1L))
    cells[["capability"]] <- paste0(if (mat$green[[i]]) "GREEN " else "", pm_md_name(mat$capability[[i]]))
    paste0("| ", paste(cells, collapse = " | "), " |")
  }, character(1L))
  c(
    "# drmTMB <-> DRM.jl parity matrix",
    "",
    "GENERATED by `tools/write-parity-matrix.R` -- do not edit by hand. Regenerate with",
    "`DRM_JL_PATH=<DRM.jl clone at the pin> Rscript tools/write-parity-matrix.R`",
    "from the drmTMB source checkout (no Julia is started). Running it twice on the",
    "same inputs yields byte-identical output; `tests/testthat/test-parity-matrix.R`",
    "checks that, and fails when a family the bridge admits has no ledger row.",
    "",
    "## Inputs",
    "",
    sprintf("- drmTMB `%s` (native_R axis; %d rows)", ctx$files$r_status, nrow(ctx$r_status)),
    sprintf("- DRM.jl `%s` at pin `%s` (native_Julia axis; %d rows), read with `git show`, never the working tree", ctx$files$j_status, ctx$pin, nrow(ctx$j_status)),
    sprintf("- `%s` (bridge ledger; %d rows) and `%s` (intentional gates; %d rows)", ctx$files$tsv, nrow(ctx$tsv), ctx$files$gates, nrow(ctx$gates)),
    sprintf("- `%s` (measured defects; %d rows) and `%s` (signed/pending-owner fences; %d rows)", ctx$files$defects, nrow(ctx$defects), ctx$files$fences, nrow(ctx$fences)),
    sprintf("- `%s` (family registry; %d rows, %d admitted on the fixed-effect route)", ctx$files$registry, length(ctx$registry), sum(is.na(routes$modifier))),
    "- receipts: DRM.jl `docs/dev-log/evidence/parity-{se,fixtures,intervals,classc,phylo-nongaussian}.tsv` at the same pin",
    "",
    "## Row-name join",
    "",
    "| | count |",
    "|---|---:|",
    sprintf("| rows in drmTMB's file | %d |", nrow(ctx$r_status)),
    sprintf("| rows in DRM.jl's file | %d |", nrow(ctx$j_status)),
    sprintf("| matched exactly (byte-for-byte row name) | %d |", length(intersect(ctx$r_status$capability, ctx$j_status$capability))),
    sprintf("| present only in drmTMB's file | %d |", length(setdiff(ctx$r_status$capability, ctx$j_status$capability))),
    sprintf("| present only in DRM.jl's file | %d |", length(only_j)),
    "",
    "DRM.jl-only rows:",
    "",
    sprintf("- %s (%s)", vapply(only_j, pm_md_name, character(1L)), vapply(only_j, function(n) pm_cite(ctx$drmjl_label(ctx$files$j_status), ctx$j_status$line[match(n, ctx$j_status$capability)]), character(1L))),
    "",
    "## Reading the table",
    "",
    "- `native_R` / `native_Julia`: the status word each twin's capability-status.md",
    "  gives the row, with the line it came from. `UNCITED` means the pinned",
    "  Julia status document has no matching name; it does not establish that",
    "  the underlying route is absent from Julia.",
    "- `bridge_route`: how `engine = \"julia\"` reaches (or refuses) the capability --",
    "  TSV rows joined on their `syntax` column, gates from the gate registry,",
    "  registry lines, and bridge functions, each cited.",
    "- `r_bridge_status` / `claim_status`: copied from the cited TSV row(s);",
    "  `unledgered` means no TSV row exists; `refused` means the bridge refuses",
    "  the capability before Julia starts. `unreconciled` means the route and",
    "  its receipts still need review, not that support is absent.",
    "- `boundary`: why the row is not GREEN, with a citation or a receipt id, and",
    "  the next action that would move it. Receipt ids name rows in DRM.jl's",
    "  evidence tables at the pin.",
    "- `honest_state`: `pm_honest_state()`'s classification of this row, in",
    "  precedence order DEFECT > GREEN > FENCED > OWNER-DECISION >",
    "  CITED-PARTIAL > CITED-LIMITED > UNCITED (Arc 1 honest ledger, Pre-G0",
    "  amendments A4-A7). `tools/parity-honesty-gate.R` exits non-zero while",
    "  any row reads UNCITED or DEFECT.",
    sprintf("- GREEN = native_R `implemented` AND native_Julia `implemented` AND bridge `claim_status` `covered`, unless the row states a written override: **%d of %d** rows.", n_green, nrow(mat)),
    "",
    "## The matrix",
    "",
    header, sep, body,
    "",
    "## Admitted through the bridge, ledgered nowhere",
    "",
    sprintf("Routes `drm_julia_family_tag()` admits on the fixed-effect route (registry `fe`), plus the native modifier routes whose bridge family is admitted and whose modifier the bridge marshals -- %d routes in all: %s.",
            nrow(routes), paste0("`", routes$route, "`", collapse = ", ")),
    "",
    if (length(missing_routes)) {
      c(sprintf("**%d of them have NO TSV row** (the fixed-effect join finds no `route == \"base\"` row whose `syntax` calls the family's constructor and, for a modifier route, carries its `dpar ~` formula):", length(missing_routes)),
        "", sprintf("- `%s`", missing_routes))
    } else {
      "Every admitted route has a TSV row."
    },
    "",
    "`tests/testthat/test-parity-matrix.R` fails while this list is non-empty. That is",
    "the red control for the leaf that ledgers these routes, not a defect in this file."
  )
}

pm_write_matrix <- function(root, drmjl_path, out = file.path(root, "docs", "design", "parity-matrix.md")) {
  ctx <- pm_load_context(root, drmjl_path)
  mat <- pm_build_matrix(ctx)
  lines <- pm_render(ctx, mat)
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, out, useBytes = TRUE)
  message("wrote ", nrow(mat), " parity-matrix rows (", sum(mat$green), " GREEN) to ", out,
          " at DRM.jl pin ", ctx$pin_short)
  invisible(mat)
}

main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  drmjl_path <- if (length(args) >= 1L) args[[1L]] else Sys.getenv("DRM_JL_PATH", unset = "")
  if (!nzchar(drmjl_path) || !dir.exists(drmjl_path)) {
    stop("Set DRM_JL_PATH (or pass it as the first argument) to a DRM.jl clone at the pin.", call. = FALSE)
  }
  out <- if (length(args) >= 2L) args[[2L]] else file.path("docs", "design", "parity-matrix.md")
  pm_write_matrix(".", drmjl_path, out)
}

if (sys.nframe() == 0L) {
  main()
}
