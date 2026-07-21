test_that("weighted_effective_n is bounded by raw n for unequal positive weights", {
  weights <- c(1, 1, 10)
  expect_lte(weighted_effective_n(weights), length(weights))
  expect_gt(weighted_effective_n(weights), 0)
})

test_that("evaluate_sample_gate returns required metrics", {
  sample <- tibble::tibble(
    survey_weight = rep(1, 120),
    outage_any = c(rep(TRUE, 110), rep(FALSE, 10)),
    positive_loss = c(rep(TRUE, 105), rep(FALSE, 15)),
    survey_year = rep(2024, 120)
  )

  gate <- evaluate_sample_gate(sample, free_glm_coefficients = 10)
  expect_true(all(c("effective_n", "ml_challenger_allowed") %in% gate$metric))
})
