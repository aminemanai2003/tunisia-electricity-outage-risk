ml_challenger_status <- function(sample_gate) {
  gate <- sample_gate |>
    dplyr::filter(metric == "ml_challenger_allowed") |>
    dplyr::pull(value)

  if (length(gate) != 1 || !isTRUE(as.logical(gate))) {
    return(list(status = "not_attempted", reason = "effective sample or positive-event gate failed"))
  }

  list(
    status = "eligible_not_fitted",
    reason = "xgboost fitting is deferred until restricted data and grouped folds are available"
  )
}
