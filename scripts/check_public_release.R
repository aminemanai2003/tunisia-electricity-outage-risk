forbidden_patterns <- c(
  paste0("gh", "p_"),
  paste0("github", "_pat_"),
  paste0("token", "="),
  paste0("password", "="),
  paste0("secret", "=")
)
scan_paths <- c("README.md", "R", "scripts", "site", "reports", "artifacts/public", "data-raw", "data")

files <- unlist(lapply(scan_paths, function(path) {
  if (dir.exists(path)) {
    list.files(path, recursive = TRUE, full.names = TRUE, all.files = TRUE, no.. = TRUE)
  } else if (file.exists(path)) {
    path
  } else {
    character()
  }
}))

files <- files[file.info(files)$isdir %in% FALSE]
files <- files[!grepl(paste0("^data", .Platform$file.sep, "raw", .Platform$file.sep), files)]
files <- files[!grepl("^data/raw/", gsub("\\\\", "/", files))]
files <- files[tolower(tools::file_ext(files)) %in% c("r", "rmd", "qmd", "md", "csv", "yml", "yaml", "json", "txt", "toml", "example")]
violations <- character()

for (file in files) {
  text <- paste(readLines(file, warn = FALSE), collapse = "\n")
  for (pattern in forbidden_patterns) {
    if (grepl(pattern, text, fixed = TRUE)) {
      violations <- c(violations, paste(file, pattern, sep = ": "))
    }
  }
}

if (length(violations) > 0) {
  stop("Public release scan found forbidden patterns:\n", paste(violations, collapse = "\n"), call. = FALSE)
}

required_artifacts <- file.path(
  "artifacts",
  "public",
  c(
    "descriptive_estimates.csv",
    "sample_gate.csv",
    "validation_report.csv",
    "scenario_output.csv",
    "projection_assumptions.csv",
    "provision_projection.csv",
    "model_card.yml"
  )
)

missing_artifacts <- required_artifacts[!file.exists(required_artifacts)]
if (length(missing_artifacts) > 0) {
  stop("Missing public artifacts: ", paste(missing_artifacts, collapse = ", "), call. = FALSE)
}

message("Public release boundary check passed.")
