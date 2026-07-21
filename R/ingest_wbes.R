list_wbes_files <- function(wbes_raw_dir) {
  if (!dir.exists(wbes_raw_dir)) {
    stop(
      "WBES raw directory not found: ",
      wbes_raw_dir,
      ". See data-raw/README.md for manual download instructions.",
      call. = FALSE
    )
  }

  files <- list.files(
    wbes_raw_dir,
    pattern = "\\.(dta|sav|csv|rds)$",
    full.names = TRUE,
    ignore.case = TRUE
  )

  if (length(files) == 0) {
    stop("No WBES files found under ", wbes_raw_dir, ".", call. = FALSE)
  }

  files
}

read_wbes_file <- function(path) {
  extension <- tolower(tools::file_ext(path))
  switch(
    extension,
    dta = haven::read_dta(path),
    sav = haven::read_sav(path),
    csv = readr::read_csv(path, show_col_types = FALSE),
    rds = readRDS(path),
    stop("Unsupported WBES file extension: ", extension, call. = FALSE)
  )
}

ingest_wbes <- function(paths) {
  if (length(paths) == 0) {
    stop("At least one WBES path is required.", call. = FALSE)
  }

  records <- lapply(paths, function(path) {
    data <- read_wbes_file(path)
    data$.source_file <- basename(path)
    data
  })

  dplyr::bind_rows(records)
}
