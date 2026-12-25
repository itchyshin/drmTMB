phase18_structured_dependence_wrapper_target_readiness <- function(
  registry = phase18_read_structured_workflow_registry()
) {
  if (!is.data.frame(registry)) {
    stop("`registry` must be a data.frame.", call. = FALSE)
  }

  plan <- phase18_structured_dependence_workflow_plan(registry)
  if (!is.data.frame(plan)) {
    stop(
      "The structured-dependence workflow plan must be a data.frame.",
      call. = FALSE
    )
  }

  empty <- phase18_empty_structured_dependence_wrapper_target_readiness()
  derived <- c(
    "target_status", "required_artifact", "source_evidence", "dispatch_mode"
  )
  required <- setdiff(names(empty), derived)
  missing_columns <- setdiff(required, names(plan))
  if (length(missing_columns)) {
    stop(
      "The structured-dependence workflow plan is missing required columns: ",
      paste(missing_columns, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  duplicated_columns <- intersect(required, names(plan)[duplicated(names(plan))])
  if (length(duplicated_columns)) {
    stop(
      "The structured-dependence workflow plan has duplicate required columns: ",
      paste(duplicated_columns, collapse = ", "),
      ".",
      call. = FALSE
    )
  }

  for (column in c("dispatch_status", "workflow_helper")) {
    value <- plan[[column]]
    if ((!is.character(value) && !is.factor(value) &&
         !(is.logical(value) && all(is.na(value)))) ||
        !is.null(dim(value)) || length(value) != nrow(plan)) {
      stop(
        "The workflow plan column `", column,
        "` must be a character or factor vector.",
        call. = FALSE
      )
    }
  }

  # Missing dispatch information cannot establish wrapper-target eligibility.
  selected <- plan$dispatch_status %in% "needs_wrapper_target" &
    plan$workflow_helper %in% "structured_dependence_wrapper"
  targets <- plan[selected, , drop = FALSE]
  if (nrow(targets) == 0L) {
    return(empty)
  }

  phase18_assert_structured_dependence_wrapper_lane_ids(targets$lane_id)
  targets$target_status <-
    phase18_structured_dependence_wrapper_target_status(targets$lane_id)
  targets$required_artifact <-
    phase18_structured_dependence_wrapper_required_artifact(targets$lane_id)
  targets$source_evidence <-
    phase18_structured_dependence_wrapper_source_evidence(targets$lane_id)
  targets$dispatch_mode <- "wrapper_target_not_actions"

  row.names(targets) <- NULL
  targets[names(empty)]
}

phase18_empty_structured_dependence_wrapper_target_readiness <- function() {
  data.frame(
    lane_id = character(),
    family_group = character(),
    family_route = character(),
    dpar = character(),
    dependence = character(),
    block_q = character(),
    admission_status = character(),
    dispatch_status = character(),
    target_status = character(),
    actions_task = character(),
    workflow_helper = character(),
    required_artifact = character(),
    source_evidence = character(),
    dispatch_mode = character(),
    audit_focus = character(),
    next_autonomous_action = character(),
    supervision_boundary = character(),
    stringsAsFactors = FALSE
  )
}

phase18_assert_structured_dependence_wrapper_lane_ids <- function(lane_id) {
  if (!is.character(lane_id) || !is.null(dim(lane_id))) {
    stop("`lane_id` must be a character vector.", call. = FALSE)
  }
  if (anyNA(lane_id)) {
    stop("`lane_id` must not contain NA values.", call. = FALSE)
  }
  if (any(!nzchar(trimws(lane_id)))) {
    stop("`lane_id` must not contain empty or blank strings.", call. = FALSE)
  }
  duplicate_ids <- unique(lane_id[duplicated(lane_id)])
  if (length(duplicate_ids)) {
    stop(
      "`lane_id` must contain unique identifiers; duplicate lane IDs: ",
      paste(duplicate_ids, collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  invisible(lane_id)
}

phase18_structured_dependence_wrapper_target_status <- function(lane_id) {
  phase18_assert_structured_dependence_wrapper_lane_ids(lane_id)
  status <- rep(NA_character_, length(lane_id))
  status[lane_id == "gaussian_spatial_mu_one_slope"] <-
    "grid_writer_available"
  status[lane_id == "gaussian_phylo_mu_one_slope"] <-
    "grid_writer_available"
  status[lane_id == "gaussian_animal_mu_one_slope"] <-
    "grid_writer_available"
  status[lane_id == "gaussian_relmat_mu_one_slope"] <-
    "grid_writer_available"
  phase18_assert_known_structured_dependence_wrapper_targets(
    status,
    lane_id
  )
  status
}

phase18_structured_dependence_wrapper_required_artifact <- function(lane_id) {
  phase18_assert_structured_dependence_wrapper_lane_ids(lane_id)
  artifact <- rep(NA_character_, length(lane_id))
  artifact[lane_id == "gaussian_phylo_mu_one_slope"] <-
    "phase18_write_phylo_mu_slope_grid_outputs()"
  artifact[lane_id == "gaussian_spatial_mu_one_slope"] <-
    "phase18_write_spatial_mu_slope_grid_outputs()"
  artifact[lane_id == "gaussian_animal_mu_one_slope"] <-
    "phase18_write_animal_mu_slope_grid_outputs()"
  artifact[lane_id == "gaussian_relmat_mu_one_slope"] <-
    "phase18_write_relmat_mu_slope_grid_outputs()"
  phase18_assert_known_structured_dependence_wrapper_targets(
    artifact,
    lane_id
  )
  artifact
}

phase18_structured_dependence_wrapper_source_evidence <- function(lane_id) {
  phase18_assert_structured_dependence_wrapper_lane_ids(lane_id)
  evidence <- rep(NA_character_, length(lane_id))
  evidence[lane_id == "gaussian_phylo_mu_one_slope"] <-
    paste(
      "tests/testthat/test-phylo-gaussian.R;",
      "inst/sim/run/sim_write_phylo_mu_slope_grid.R"
    )
  evidence[lane_id == "gaussian_spatial_mu_one_slope"] <-
    paste(
      "tests/testthat/test-phase18-spatial-mu-slope.R;",
      "inst/sim/run/sim_write_spatial_mu_slope_grid.R"
    )
  evidence[lane_id == "gaussian_animal_mu_one_slope"] <-
    paste(
      "tests/testthat/test-animal-relmat-gaussian.R;",
      "inst/sim/run/sim_write_animal_mu_slope_grid.R"
    )
  evidence[lane_id == "gaussian_relmat_mu_one_slope"] <-
    paste(
      "tests/testthat/test-animal-relmat-gaussian.R;",
      "inst/sim/run/sim_write_relmat_mu_slope_grid.R"
    )
  phase18_assert_known_structured_dependence_wrapper_targets(
    evidence,
    lane_id
  )
  evidence
}

phase18_assert_known_structured_dependence_wrapper_targets <- function(
  values,
  lane_id
) {
  phase18_assert_structured_dependence_wrapper_lane_ids(lane_id)
  if (!is.atomic(values) || !is.null(dim(values)) ||
      length(values) != length(lane_id)) {
    stop(
      "`values` must be a vector with the same length as `lane_id`.",
      call. = FALSE
    )
  }

  known <- c(
    "gaussian_phylo_mu_one_slope",
    "gaussian_spatial_mu_one_slope",
    "gaussian_animal_mu_one_slope",
    "gaussian_relmat_mu_one_slope"
  )
  unknown <- is.na(values) | !(lane_id %in% known)
  if (is.character(values) || is.factor(values)) {
    unknown <- unknown | !nzchar(trimws(as.character(values)))
  } else if (is.numeric(values) || is.complex(values)) {
    unknown <- unknown | !is.finite(values)
  }
  if (any(unknown)) {
    stop(
      "Structured-dependence wrapper readiness has unknown target rows: ",
      paste(unique(lane_id[unknown]), collapse = ", "),
      ".",
      call. = FALSE
    )
  }
  invisible(values)
}
