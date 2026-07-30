test_that("provision projection is monotone across stress scenarios", {
  assumptions <- readr::read_csv(
    repo_file("artifacts", "public", "projection_assumptions.csv"),
    show_col_types = FALSE
  )

  result <- build_provision_projection(
    calibration_loss_ratio = 0.00332,
    calibration_year = 2024,
    assumptions = assumptions
  )
  first_year <- result[result$projection_year == 2026, ]

  expect_equal(nrow(result), 15)
  expect_gt(
    first_year$risk_adjusted_provision_tnd[first_year$scenario == "adverse"],
    first_year$risk_adjusted_provision_tnd[first_year$scenario == "central"]
  )
  expect_gt(
    first_year$risk_adjusted_provision_tnd[first_year$scenario == "severe"],
    first_year$risk_adjusted_provision_tnd[first_year$scenario == "adverse"]
  )
})

test_that("central provision equals expected loss plus prudence margin", {
  assumptions <- readr::read_csv(
    repo_file("artifacts", "public", "projection_assumptions.csv"),
    show_col_types = FALSE
  )

  result <- build_provision_projection(0.00332, 2024, assumptions)
  central_2026 <- result[result$scenario == "central" & result$projection_year == 2026, ]

  expect_equal(central_2026$expected_economic_loss_tnd, 33200)
  expect_equal(central_2026$risk_adjusted_provision_tnd, 36520)
})

test_that("latest loss-ratio calibration treats skipped losses as zero", {
  sample <- tibble::tibble(
    survey_year = c(2020L, 2024L, 2024L),
    survey_weight = c(1, 1, 3),
    loss_ratio_decimal = c(0.10, 0.04, NA_real_)
  )

  calibration <- calibrate_latest_loss_ratio(sample)

  expect_equal(calibration$calibration_year, 2024L)
  expect_equal(calibration$calibration_loss_ratio, 0.01)
})
