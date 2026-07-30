build_demo_firm_wave <- function(n = 240, seed = 20260721) {
  set.seed(seed)

  survey_year <- sample(c(2013, 2020, 2024), n, replace = TRUE)
  firm_size <- sample(c("Small", "Medium", "Large"), n, replace = TRUE, prob = c(0.55, 0.32, 0.13))
  sector <- sample(c("Manufacturing", "Retail", "Services", "Other"), n, replace = TRUE)
  region <- sample(c("Grand Tunis", "North", "Center", "South"), n, replace = TRUE)
  generator_owned <- rbinom(n, 1, 0.28) == 1

  outage_probability <- plogis(
    -0.4 +
      0.35 * (sector == "Manufacturing") +
      0.25 * (firm_size == "Large") +
      0.30 * (survey_year == 2024) -
      0.20 * generator_owned
  )
  outage_any <- rbinom(n, 1, outage_probability) == 1
  positive_loss <- outage_any & (rbinom(n, 1, 0.42) == 1)
  loss_ratio_pct <- ifelse(positive_loss, rgamma(n, shape = 2.5, rate = 1.2), NA_real_)

  tibble::tibble(
    observation_id = sprintf("demo_%04d", seq_len(n)),
    panel_firm_id = NA_character_,
    survey_year = survey_year,
    survey_weight = runif(n, 0.4, 2.5),
    region = factor(region),
    sector = factor(sector),
    firm_size = factor(firm_size),
    outage_any = outage_any,
    outage_count_month = ifelse(outage_any, pmax(1, rpois(n, 3)), 0),
    outage_duration_hours = ifelse(outage_any, rgamma(n, shape = 2, rate = 0.35), 0),
    generator_owned = generator_owned,
    annual_sales = round(exp(rnorm(n, log(700000), 0.8))),
    loss_ratio_pct = loss_ratio_pct,
    loss_ratio_source = factor(ifelse(positive_loss, "demo_simulated", NA_character_)),
    positive_loss = positive_loss,
    source_file = "demo_generated"
  )
}

write_demo_artifacts <- function(public_artifact_dir = file.path("artifacts", "public")) {
  dir.create(public_artifact_dir, recursive = TRUE, showWarnings = FALSE)

  firm_wave <- build_demo_firm_wave()
  analysis_sample <- build_analysis_sample(firm_wave)
  descriptives <- estimate_design_descriptives(analysis_sample)
  gate <- evaluate_sample_gate(analysis_sample)
  models <- fit_conditional_models(analysis_sample, gate)
  validation <- validate_conditional_models(models, analysis_sample)
  scenarios <- compute_scenario_outputs(models, default_scenario_grid())
  assumptions <- readr::read_csv(
    file.path(public_artifact_dir, "projection_assumptions.csv"),
    show_col_types = FALSE
  )
  calibration <- calibrate_latest_loss_ratio(analysis_sample)
  provisions <- build_provision_projection(
    calibration_loss_ratio = calibration$calibration_loss_ratio,
    calibration_year = calibration$calibration_year,
    assumptions = assumptions,
    model_version = models$model_version
  )

  write_public_artifacts(
    descriptives,
    gate,
    validation,
    scenarios,
    provisions,
    public_artifact_dir
  )
}
