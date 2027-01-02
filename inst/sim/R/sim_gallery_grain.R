phase18_gallery_can_draw_replicate_cloud <- function(
  data,
  required_columns = character()
) {
  if (!is.data.frame(data) || nrow(data) == 0L) {
    return(FALSE)
  }
  if (
    !is.character(required_columns) ||
      anyNA(required_columns) ||
      any(!nzchar(required_columns)) ||
      !all(required_columns %in% names(data))
  ) {
    return(FALSE)
  }

  metadata <- c(
    artifact_grain = "replicate",
    replicate_cloud_gate = "replicate_clouds_allowed"
  )
  present <- names(metadata)[names(metadata) %in% names(data)]
  if (length(present) == 0L) {
    return(FALSE)
  }

  for (column in present) {
    if (sum(names(data) %in% column) != 1L) {
      return(FALSE)
    }
    values <- data[[column, exact = TRUE]]
    if (
      length(values) != nrow(data) ||
        !phase18_gallery_all_values(values, metadata[[column]])
    ) {
      return(FALSE)
    }
  }
  TRUE
}

phase18_gallery_all_values <- function(x, value) {
  if (
    length(x) == 0L ||
      !is.character(value) ||
      length(value) != 1L ||
      is.na(value) ||
      !nzchar(value)
  ) {
    return(FALSE)
  }
  x <- as.character(x)
  length(x) > 0L && isTRUE(all(!is.na(x) & nzchar(x) & x == value))
}
