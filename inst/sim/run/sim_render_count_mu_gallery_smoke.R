phase18_render_count_mu_re_gallery_smoke <- function(
  output_dir,
  poisson_conditions = phase18_poisson_mu_re_conditions(
    n_group = 36L,
    n_per_group = 9L
  ),
  nbinom2_conditions = phase18_nbinom2_mu_re_conditions(
    n_group = 44L,
    n_per_group = 10L
  ),
  n_rep = 1L,
  master_seed = 20260521L,
  notes = "Tiny paired count-pilot gallery smoke.",
  overwrite = FALSE,
  cores = 1L,
  backend = "none",
  template = system.file(
    "sim/reports/phase18-count-mu-gallery.Rmd",
    package = "drmTMB",
    mustWork = TRUE
  )
) {
  phase18_count_mu_assert_path(output_dir, "output_dir")
  phase18_count_mu_assert_controls(n_rep, master_seed, overwrite, cores, backend)
  if (
    !is.character(notes) || length(notes) != 1L || !is.null(dim(notes)) ||
      is.na(notes)
  ) {
    stop("`notes` must be one non-missing character string.", call. = FALSE)
  }
  phase18_count_mu_assert_path(template, "template")
  if (
    !file.exists(template) || dir.exists(template) ||
      !isTRUE(file_test("-f", template)) || file.access(template, 4L) != 0L
  ) {
    stop("`template` must be a readable regular file.", call. = FALSE)
  }
  phase18_count_mu_assert_conditions(poisson_conditions, "poisson_conditions")
  phase18_count_mu_assert_conditions(nbinom2_conditions, "nbinom2_conditions")

  result_dir <- file.path(output_dir, "results")
  gallery_dir <- file.path(output_dir, "gallery")
  phase18_count_mu_check_dir(output_dir, "output_dir")
  phase18_count_mu_check_dir(result_dir, "result_dir", managed = TRUE)
  phase18_count_mu_check_dir(gallery_dir, "gallery_dir", managed = TRUE)
  phase18_count_mu_check_tree(gallery_dir, "gallery_dir")
  phase18_count_mu_make_dir(output_dir, "output_dir")

  pilot <- phase18_summarise_count_mu_re_pilot(
    poisson_conditions = poisson_conditions,
    nbinom2_conditions = nbinom2_conditions,
    n_rep = n_rep,
    master_seed = master_seed,
    result_dir = result_dir,
    overwrite = overwrite,
    cores = cores,
    backend = backend
  )
  phase18_count_mu_assert_summary(pilot, "pilot")
  if (nrow(pilot$aggregate) == 0L || nrow(pilot$replicates) == 0L) {
    stop(
      "Cannot render the count mu gallery without aggregate and replicate rows.",
      call. = FALSE
    )
  }
  phase18_count_mu_check_dir(gallery_dir, "gallery_dir", managed = TRUE)
  phase18_count_mu_check_tree(gallery_dir, "gallery_dir")
  gallery <- phase18_render_count_mu_re_gallery(
    pilot = pilot,
    output_dir = gallery_dir,
    notes = notes,
    overwrite = overwrite,
    template = template
  )
  if (
    !is.list(gallery) || is.data.frame(gallery) ||
      !"output_file" %in% names(gallery) || anyDuplicated(names(gallery))
  ) {
    stop("The gallery renderer must return a list with `output_file`.", call. = FALSE)
  }
  output_file <- gallery[["output_file"]]
  phase18_count_mu_assert_path(output_file, "gallery$output_file")
  if (
    phase18_count_mu_is_link(output_file) || !file.exists(output_file) ||
      !isTRUE(file_test("-f", output_file)) ||
      !isTRUE(file.size(output_file) > 0) || file.access(output_file, 4L) != 0L
  ) {
    stop("The gallery renderer did not produce a readable, non-empty output_file.", call. = FALSE)
  }

  list(
    surface = "count_mu_random_effect_gallery_smoke",
    output_dir = output_dir,
    result_dir = result_dir,
    gallery_dir = gallery_dir,
    pilot = pilot,
    gallery = gallery
  )
}
