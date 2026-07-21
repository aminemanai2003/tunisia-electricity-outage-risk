estimate_design_descriptives <- function(analysis_sample) {
  assert_has_columns(analysis_sample, c("survey_year", "survey_weight", "outage_any", "positive_loss"), "analysis_sample")

  analysis_sample |>
    dplyr::group_by(survey_year) |>
    dplyr::summarise(
      raw_n = dplyr::n(),
      effective_n = weighted_effective_n(survey_weight),
      outage_rate_unweighted = mean(outage_any, na.rm = TRUE),
      positive_loss_rate_unweighted = mean(positive_loss, na.rm = TRUE),
      mean_loss_ratio_pct_unweighted = mean(loss_ratio_pct, na.rm = TRUE),
      .groups = "drop"
    )
}

fit_conditional_models <- function(analysis_sample, sample_gate) {
  assert_has_columns(
    analysis_sample,
    c("outage_any", "positive_loss", "loss_ratio_decimal", "firm_size", "sector", "region", "wave"),
    "analysis_sample"
  )

  occurrence_data <- analysis_sample |>
    dplyr::filter(!is.na(outage_any))

  occurrence_model <- glm(
    outage_any ~ firm_size + sector + region + wave,
    data = occurrence_data,
    family = binomial()
  )

  positive_loss_data <- analysis_sample |>
    dplyr::filter(outage_any %in% TRUE, !is.na(positive_loss))

  positive_loss_model <- if (nrow(positive_loss_data) > 0) {
    glm(
      positive_loss ~ firm_size + sector + region + wave,
      data = positive_loss_data,
      family = binomial()
    )
  } else {
    NULL
  }

  severity_data <- analysis_sample |>
    dplyr::filter(outage_any %in% TRUE, positive_loss %in% TRUE, loss_ratio_decimal > 0)

  severity_model <- if (nrow(severity_data) >= 30) {
    glm(
      loss_ratio_decimal ~ firm_size + sector + region + wave,
      data = severity_data,
      family = Gamma(link = "log")
    )
  } else {
    NULL
  }

  list(
    occurrence = occurrence_model,
    positive_loss = positive_loss_model,
    severity = severity_model,
    sample_gate = sample_gate,
    model_version = "conditional_glm_v0.1.0"
  )
}
