brier_score <- function(actual, predicted, weights = NULL) {
  if (is.null(weights)) {
    weights <- rep(1, length(actual))
  }
  ok <- !is.na(actual) & !is.na(predicted) & !is.na(weights)
  sum(weights[ok] * (as.numeric(actual[ok]) - predicted[ok])^2) / sum(weights[ok])
}

validate_conditional_models <- function(actuarial_models, analysis_sample) {
  occurrence_predictions <- predict(
    actuarial_models$occurrence,
    newdata = analysis_sample,
    type = "response"
  )

  tibble::tibble(
    model_component = "occurrence",
    metric = "weighted_brier",
    value = brier_score(
      actual = analysis_sample$outage_any,
      predicted = occurrence_predictions,
      weights = analysis_sample$survey_weight
    ),
    interpretation = "In-sample placeholder until grouped validation is configured with restricted data."
  )
}
