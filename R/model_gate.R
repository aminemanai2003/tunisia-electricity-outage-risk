count_positive <- function(x) {
  sum(x %in% TRUE, na.rm = TRUE)
}

evaluate_sample_gate <- function(analysis_sample, free_glm_coefficients = 10) {
  assert_has_columns(
    analysis_sample,
    c("survey_weight", "outage_any", "positive_loss", "survey_year"),
    "analysis_sample"
  )

  effective_n <- weighted_effective_n(analysis_sample$survey_weight)
  outage_events <- count_positive(analysis_sample$outage_any)
  positive_loss_events <- count_positive(analysis_sample$positive_loss)
  min_required_glm_events <- free_glm_coefficients * project_config()$sample_gate$min_events_per_glm_coefficient

  tibble::tibble(
    metric = c(
      "effective_n",
      "outage_events",
      "positive_loss_events",
      "min_required_glm_events",
      "glm_occurrence_allowed",
      "glm_severity_allowed",
      "ml_challenger_allowed"
    ),
    value = c(
      effective_n,
      outage_events,
      positive_loss_events,
      min_required_glm_events,
      outage_events >= min_required_glm_events,
      positive_loss_events >= min_required_glm_events,
      effective_n >= project_config()$sample_gate$min_ml_effective_training_n &&
        outage_events >= project_config()$sample_gate$min_ml_training_positives
    )
  )
}
