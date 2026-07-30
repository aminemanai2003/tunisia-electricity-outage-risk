calibrate_latest_loss_ratio <- function(analysis_sample) {
  required <- c("survey_year", "survey_weight", "loss_ratio_decimal")
  missing <- setdiff(required, names(analysis_sample))
  if (length(missing) > 0) {
    stop("Missing calibration fields: ", paste(missing, collapse = ", "), call. = FALSE)
  }

  calibration_year <- max(analysis_sample$survey_year, na.rm = TRUE)
  latest <- analysis_sample[
    !is.na(analysis_sample$survey_year) &
      analysis_sample$survey_year == calibration_year,
  ]
  values <- latest$loss_ratio_decimal
  values[is.na(values)] <- 0
  valid <- is.finite(values) &
    is.finite(latest$survey_weight) &
    latest$survey_weight > 0

  if (!any(valid)) {
    stop("No valid latest-wave observations are available for calibration.", call. = FALSE)
  }

  list(
    calibration_year = as.integer(calibration_year),
    calibration_loss_ratio = stats::weighted.mean(
      values[valid],
      latest$survey_weight[valid]
    )
  )
}

validate_projection_assumptions <- function(assumptions) {
  required <- c(
    "scenario",
    "scenario_label",
    "portfolio_exposure_tnd_2026",
    "annual_exposure_growth",
    "initial_risk_stress",
    "annual_risk_trend",
    "prudence_margin",
    "projection_start_year",
    "projection_end_year"
  )

  missing <- setdiff(required, names(assumptions))
  if (length(missing) > 0) {
    stop("Missing projection assumption fields: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (anyDuplicated(assumptions$scenario)) {
    stop("Projection scenario names must be unique.", call. = FALSE)
  }
  if (any(assumptions$portfolio_exposure_tnd_2026 <= 0)) {
    stop("Portfolio exposure must be positive.", call. = FALSE)
  }
  if (any(assumptions$initial_risk_stress <= 0) ||
      any(assumptions$annual_risk_trend <= -1) ||
      any(assumptions$annual_exposure_growth <= -1) ||
      any(assumptions$prudence_margin < 0)) {
    stop("Projection rates and margins are outside their valid ranges.", call. = FALSE)
  }
  if (any(assumptions$projection_end_year < assumptions$projection_start_year)) {
    stop("Projection end year must not precede the start year.", call. = FALSE)
  }

  assumptions
}

build_provision_projection <- function(
  calibration_loss_ratio,
  calibration_year,
  assumptions,
  model_version = "wbes_panel_glm_chain_v0.3.0"
) {
  checkmate::assert_number(calibration_loss_ratio, lower = 0, finite = TRUE)
  checkmate::assert_integerish(calibration_year, len = 1, lower = 2000)
  assumptions <- validate_projection_assumptions(assumptions)

  purrr::map_dfr(seq_len(nrow(assumptions)), function(i) {
    assumption <- assumptions[i, ]
    years <- seq.int(assumption$projection_start_year, assumption$projection_end_year)
    exposure_step <- years - assumption$projection_start_year
    risk_step <- years - calibration_year

    expected_loss_ratio <- calibration_loss_ratio *
      assumption$initial_risk_stress *
      (1 + assumption$annual_risk_trend)^risk_step
    exposure <- assumption$portfolio_exposure_tnd_2026 *
      (1 + assumption$annual_exposure_growth)^exposure_step
    expected_loss <- exposure * expected_loss_ratio
    provision <- expected_loss * (1 + assumption$prudence_margin)

    tibble::tibble(
      scenario = assumption$scenario,
      scenario_label = assumption$scenario_label,
      projection_year = years,
      calibration_year = calibration_year,
      model_version = model_version,
      portfolio_exposure_tnd = round(exposure, 2),
      calibration_loss_ratio = calibration_loss_ratio,
      initial_risk_stress = assumption$initial_risk_stress,
      annual_risk_trend = assumption$annual_risk_trend,
      annual_exposure_growth = assumption$annual_exposure_growth,
      expected_loss_ratio = round(expected_loss_ratio, 6),
      expected_economic_loss_tnd = round(expected_loss, 2),
      prudence_margin = assumption$prudence_margin,
      risk_adjusted_provision_rate = round(expected_loss_ratio * (1 + assumption$prudence_margin), 6),
      risk_adjusted_provision_tnd = round(provision, 2),
      cumulative_provision_tnd = round(cumsum(provision), 2),
      interpretation = "Conditional planning scenario; not a statistical forecast or booked insurance reserve."
    )
  })
}
