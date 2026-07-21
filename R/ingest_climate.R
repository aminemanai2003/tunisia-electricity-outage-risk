build_climate_context_stub <- function() {
  tibble::tibble(
    region = character(),
    reference_year = integer(),
    cooling_degree_days = numeric(),
    days_above_threshold = integer(),
    annual_tmax = numeric(),
    max_heatwave_days = integer(),
    source_vintage = character()
  )
}
