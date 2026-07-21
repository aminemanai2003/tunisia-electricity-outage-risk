test_that("scenario_payout respects deductible and limit", {
  expect_equal(
    scenario_payout(
      loss_ratio_decimal = 0.01,
      turnover_tnd = 100000,
      claim_conversion_factor = 1,
      deductible_tnd = 2000,
      limit_tnd = 10000,
      coinsurance = 1
    ),
    0
  )

  expect_equal(
    scenario_payout(
      loss_ratio_decimal = 0.20,
      turnover_tnd = 100000,
      claim_conversion_factor = 1,
      deductible_tnd = 1000,
      limit_tnd = 5000,
      coinsurance = 1
    ),
    5000
  )
})

test_that("scenario_payout increases with claim conversion factor", {
  low <- scenario_payout(0.05, 100000, 0.25, 1000, 100000, 1)
  high <- scenario_payout(0.05, 100000, 1.00, 1000, 100000, 1)
  expect_gt(high, low)
})
