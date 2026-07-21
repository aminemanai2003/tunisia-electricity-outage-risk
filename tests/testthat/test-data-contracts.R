test_that("validate_firm_wave_contract rejects missing required fields", {
  bad <- data.frame(x = 1)
  expect_error(validate_firm_wave_contract(bad), "missing required columns")
})

test_that("validate_firm_wave_contract accepts minimal valid firm_wave", {
  good <- tibble::tibble(
    observation_id = "a",
    survey_year = 2024,
    survey_weight = 1,
    region = factor("Tunis"),
    sector = factor("Manufacturing"),
    firm_size = factor("Small"),
    outage_any = TRUE,
    positive_loss = TRUE,
    loss_ratio_pct = 1.5,
    loss_ratio_source = factor("reported_ratio")
  )

  expect_equal(validate_firm_wave_contract(good)$status, rep("pass", 3))
})
