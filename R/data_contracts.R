assert_has_columns <- function(data, required, data_name = deparse(substitute(data))) {
  missing <- setdiff(required, names(data))
  if (length(missing) > 0) {
    stop(
      data_name,
      " is missing required columns: ",
      paste(missing, collapse = ", "),
      call. = FALSE
    )
  }
  invisible(data)
}

weighted_effective_n <- function(weights) {
  weights <- weights[is.finite(weights) & weights > 0]
  if (length(weights) == 0) {
    return(0)
  }
  sum(weights)^2 / sum(weights^2)
}

validate_firm_wave_contract <- function(firm_wave) {
  required <- c(
    "observation_id",
    "survey_year",
    "survey_weight",
    "region",
    "sector",
    "firm_size",
    "outage_any",
    "positive_loss",
    "loss_ratio_pct",
    "loss_ratio_source"
  )
  assert_has_columns(firm_wave, required, "firm_wave")

  duplicate_keys <- firm_wave$observation_id[duplicated(firm_wave$observation_id)]
  if (length(duplicate_keys) > 0) {
    stop("Duplicate observation_id values found in firm_wave.", call. = FALSE)
  }

  invalid_weights <- is.na(firm_wave$survey_weight) | firm_wave$survey_weight <= 0
  if (any(invalid_weights)) {
    stop("survey_weight must be positive and non-missing.", call. = FALSE)
  }

  data.frame(
    check = c("required_columns", "unique_observation_id", "positive_weights"),
    status = "pass",
    stringsAsFactors = FALSE
  )
}
