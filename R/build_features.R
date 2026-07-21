build_analysis_sample <- function(firm_wave) {
  validate_firm_wave_contract(firm_wave)

  firm_wave |>
    dplyr::mutate(
      wave = factor(survey_year),
      loss_ratio_decimal = loss_ratio_pct / 100,
      outcome_available = !is.na(outage_any),
      severity_available = outage_any %in% TRUE & positive_loss %in% TRUE & !is.na(loss_ratio_decimal),
      alignment_quality = factor("survey_only_v1"),
      feature_version = "features_v0.1.0"
    )
}
