library(targets)

tar_option_set(
  packages = c(
    "checkmate",
    "dplyr",
    "ggplot2",
    "readr",
    "survey",
    "tibble",
    "tidyr",
    "yaml"
  )
)

source("R/config.R")
source("R/data_contracts.R")
source("R/demo_data.R")
source("R/ingest_wbes.R")
source("R/ingest_climate.R")
source("R/clean_firm_wave.R")
source("R/build_features.R")
source("R/fit_actuarial_models.R")
source("R/fit_ml_challenger.R")
source("R/model_gate.R")
source("R/payout.R")
source("R/simulate_pricing.R")
source("R/provisioning.R")
source("R/validate_models.R")
source("R/public_artifacts.R")

list(
  tar_target(config, project_config()),
  tar_target(raw_wbes_files, list_wbes_files(config$wbes_raw_dir, allow_empty = TRUE)),
  tar_target(raw_wbes, ingest_wbes_or_demo(raw_wbes_files)),
  tar_target(firm_wave, clean_firm_wave(raw_wbes)),
  tar_target(contract_report, validate_firm_wave_contract(firm_wave)),
  tar_target(analysis_sample, build_analysis_sample(firm_wave)),
  tar_target(descriptive_estimates, estimate_design_descriptives(analysis_sample)),
  tar_target(sample_gate, evaluate_sample_gate(analysis_sample)),
  tar_target(actuarial_models, fit_conditional_models(analysis_sample, sample_gate)),
  tar_target(ml_challenger, ml_challenger_status(sample_gate)),
  tar_target(validation_report, validate_conditional_models(actuarial_models, analysis_sample)),
  tar_target(scenario_grid, default_scenario_grid()),
  tar_target(scenario_output, compute_scenario_outputs(actuarial_models, scenario_grid)),
  tar_target(
    projection_assumptions,
    readr::read_csv("artifacts/public/projection_assumptions.csv", show_col_types = FALSE)
  ),
  tar_target(projection_calibration, calibrate_latest_loss_ratio(analysis_sample)),
  tar_target(
    provision_projection,
    build_provision_projection(
      calibration_loss_ratio = projection_calibration$calibration_loss_ratio,
      calibration_year = projection_calibration$calibration_year,
      assumptions = projection_assumptions,
      model_version = actuarial_models$model_version %||% "conditional_glm_v0.1.0"
    )
  ),
  tar_target(public_artifacts, write_public_artifacts(
    descriptive_estimates,
    sample_gate,
    validation_report,
    scenario_output,
    provision_projection,
    config$public_artifact_dir
  ))
)
