select_preferred_wbes_files <- function(files) {
  if (length(files) == 0) {
    return(files)
  }

  normalized <- tolower(gsub("\\\\", "/", files))
  panel_2013_2020_2024 <- grepl("2013_2020_2024|2013-2020-2024", normalized) &
    grepl("panel", normalized) &
    grepl("\\.dta$", normalized)

  if (any(panel_2013_2020_2024)) {
    return(files[panel_2013_2020_2024][[1]])
  }

  panel_files <- grepl("panel", normalized) & grepl("\\.dta$", normalized)
  if (any(panel_files)) {
    return(files[panel_files][[1]])
  }

  unique(files)
}

list_wbes_files <- function(wbes_raw_dir, allow_empty = FALSE) {
  if (!dir.exists(wbes_raw_dir)) {
    if (allow_empty) {
      return(character())
    }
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
    recursive = TRUE,
    ignore.case = TRUE
  )

  if (length(files) == 0) {
    if (allow_empty) {
      return(character())
    }
    stop("No WBES files found under ", wbes_raw_dir, ".", call. = FALSE)
  }

  select_preferred_wbes_files(files)
}

ingest_wbes_or_demo <- function(paths) {
  if (length(paths) == 0) {
    message("No restricted WBES files found; using generated demo data for pipeline smoke tests.")
    return(build_demo_firm_wave())
  }

  ingest_wbes(paths)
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
