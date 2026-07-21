scenario_payout <- function(loss_ratio_decimal, turnover_tnd, claim_conversion_factor, deductible_tnd, limit_tnd, coinsurance = 1) {
  checkmate::assert_numeric(loss_ratio_decimal, lower = 0, any.missing = FALSE)
  checkmate::assert_numeric(turnover_tnd, lower = 0, any.missing = FALSE)
  checkmate::assert_numeric(claim_conversion_factor, lower = 0, any.missing = FALSE)
  checkmate::assert_numeric(deductible_tnd, lower = 0, any.missing = FALSE)
  checkmate::assert_numeric(limit_tnd, lower = 0, any.missing = FALSE)
  checkmate::assert_numeric(coinsurance, lower = 0, upper = 1, any.missing = FALSE)

  gross_loss <- claim_conversion_factor * turnover_tnd * loss_ratio_decimal
  coinsurance * pmin(pmax(gross_loss - deductible_tnd, 0), limit_tnd)
}

default_scenario_grid <- function() {
  tidyr::expand_grid(
    profile_id = c("manufacturing_20_employees", "services_50_employees"),
    turnover_tnd = c(500000, 1500000),
    claim_conversion_factor = c(0.25, 0.50, 1.00),
    deductible_tnd = c(1000, 5000),
    limit_tnd = c(25000, 75000),
    coinsurance = c(0.8, 1.0),
    outage_stress = c("baseline", "moderate", "severe")
  )
}

compute_scenario_outputs <- function(actuarial_models, scenario_grid) {
  assumed_loss_ratio <- dplyr::case_when(
    scenario_grid$outage_stress == "baseline" ~ 0.015,
    scenario_grid$outage_stress == "moderate" ~ 0.020,
    scenario_grid$outage_stress == "severe" ~ 0.030,
    TRUE ~ 0.015
  )

  scenario_grid |>
    dplyr::mutate(
      model_version = actuarial_models$model_version %||% "conditional_glm_v0.1.0",
      expected_economic_loss_tnd = turnover_tnd * assumed_loss_ratio,
      expected_scenario_payout_tnd = scenario_payout(
        loss_ratio_decimal = assumed_loss_ratio,
        turnover_tnd = turnover_tnd,
        claim_conversion_factor = claim_conversion_factor,
        deductible_tnd = deductible_tnd,
        limit_tnd = limit_tnd,
        coinsurance = coinsurance
      )
    )
}

`%||%` <- function(x, y) {
  if (is.null(x)) y else x
}
