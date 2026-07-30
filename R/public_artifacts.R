write_public_artifacts <- function(
  descriptive_estimates,
  sample_gate,
  validation_report,
  scenario_output,
  provision_projection,
  public_artifact_dir
) {
  dir.create(public_artifact_dir, recursive = TRUE, showWarnings = FALSE)

  readr::write_csv(descriptive_estimates, file.path(public_artifact_dir, "descriptive_estimates.csv"))
  readr::write_csv(sample_gate, file.path(public_artifact_dir, "sample_gate.csv"))
  readr::write_csv(validation_report, file.path(public_artifact_dir, "validation_report.csv"))
  readr::write_csv(scenario_output, file.path(public_artifact_dir, "scenario_output.csv"))
  readr::write_csv(provision_projection, file.path(public_artifact_dir, "provision_projection.csv"))

  list(
    descriptive_estimates = file.path(public_artifact_dir, "descriptive_estimates.csv"),
    sample_gate = file.path(public_artifact_dir, "sample_gate.csv"),
    validation_report = file.path(public_artifact_dir, "validation_report.csv"),
    scenario_output = file.path(public_artifact_dir, "scenario_output.csv"),
    provision_projection = file.path(public_artifact_dir, "provision_projection.csv")
  )
}
