as_missing <- function(x, missing_codes = project_config()$missing_codes) {
  if (is.numeric(x)) {
    x[x %in% missing_codes] <- NA_real_
  }
  x
}

first_existing_column <- function(data, candidates, default = NA) {
  matched <- intersect(candidates, names(data))
  if (length(matched) == 0) {
    return(rep(default, nrow(data)))
  }
  data[[matched[[1]]]]
}

coalesce_existing_columns <- function(data, candidates, default = NA) {
  matched <- intersect(candidates, names(data))
  if (length(matched) == 0) {
    return(rep(default, nrow(data)))
  }

  out <- data[[matched[[1]]]]
  if (length(matched) == 1) {
    return(out)
  }

  for (candidate in matched[-1]) {
    replacement <- data[[candidate]]
    out[is.na(out)] <- replacement[is.na(out)]
  }

  out
}

clean_firm_wave <- function(raw_wbes) {
  if (!is.data.frame(raw_wbes)) {
    stop("raw_wbes must be a data frame.", call. = FALSE)
  }

  n <- nrow(raw_wbes)
  source_file <- first_existing_column(raw_wbes, ".source_file", default = "unknown")
  survey_year <- suppressWarnings(as.integer(first_existing_column(raw_wbes, c("survey_year", "year"))))
  survey_weight <- as.numeric(as_missing(first_existing_column(raw_wbes, c("survey_weight", "wmedian", "wstrict", "wweak", "weight"))))
  outage_any_raw <- as_missing(first_existing_column(raw_wbes, c("outage_any", "c6")))
  outage_count <- as.numeric(as_missing(first_existing_column(raw_wbes, c("outage_count_month", "c7"))))
  outage_duration_direct <- as.numeric(as_missing(first_existing_column(raw_wbes, c("outage_duration_hours", "c8"))))
  outage_duration_hours_part <- as.numeric(as_missing(first_existing_column(raw_wbes, c("c8a", "_2020_2024_c8a"))))
  outage_duration_minutes_part <- as.numeric(as_missing(first_existing_column(raw_wbes, c("c8b", "_2020_2024_c8b"))))
  outage_duration_split <- ifelse(
    is.na(outage_duration_hours_part) & is.na(outage_duration_minutes_part),
    NA_real_,
    dplyr::coalesce(outage_duration_hours_part, 0) + dplyr::coalesce(outage_duration_minutes_part, 0) / 60
  )
  outage_duration <- ifelse(is.na(outage_duration_direct), outage_duration_split, outage_duration_direct)
  loss_ratio <- as.numeric(as_missing(first_existing_column(raw_wbes, c("loss_ratio_pct", "c9a"))))
  loss_value <- as.numeric(as_missing(first_existing_column(raw_wbes, c("loss_value_tnd", "c9b"))))
  annual_sales <- as.numeric(as_missing(first_existing_column(raw_wbes, c("annual_sales", "d2", "sales"))))

  derived_loss_ratio <- ifelse(
    is.na(loss_ratio) & !is.na(loss_value) & !is.na(annual_sales) & annual_sales > 0,
    100 * loss_value / annual_sales,
    loss_ratio
  )

  loss_source <- dplyr::case_when(
    !is.na(loss_ratio) ~ "reported_ratio",
    is.na(loss_ratio) & !is.na(loss_value) & !is.na(annual_sales) & annual_sales > 0 ~ "derived_from_value_sales",
    TRUE ~ NA_character_
  )

  outage_any <- dplyr::case_when(
    outage_any_raw %in% c(1, TRUE) ~ TRUE,
    outage_any_raw %in% c(0, 2, FALSE) ~ FALSE,
    TRUE ~ NA
  )

  tibble::tibble(
    observation_id = sprintf("wbes_%s_%05d", ifelse(is.na(survey_year), "unknown", survey_year), seq_len(n)),
    panel_firm_id = as.character(first_existing_column(raw_wbes, c("panel_firm_id", "panelid", "idstd", "id"), default = NA)),
    survey_year = survey_year,
    survey_weight = survey_weight,
    region = as.factor(coalesce_existing_columns(raw_wbes, c("region", "a3a", "a2", "_2024_a2", "_2020_a2", "_2013_a2"), default = NA)),
    sector = as.factor(first_existing_column(raw_wbes, c("sector", "a4a"), default = NA)),
    firm_size = as.factor(first_existing_column(raw_wbes, c("firm_size", "a6a", "a6b", "size"), default = NA)),
    outage_any = outage_any,
    outage_count_month = ifelse(outage_any %in% FALSE, 0, outage_count),
    outage_duration_hours = outage_duration,
    generator_owned = dplyr::case_when(
      first_existing_column(raw_wbes, c("generator_owned", "c10")) %in% c(1, TRUE) ~ TRUE,
      first_existing_column(raw_wbes, c("generator_owned", "c10")) %in% c(0, 2, FALSE) ~ FALSE,
      TRUE ~ NA
    ),
    annual_sales = annual_sales,
    loss_ratio_pct = derived_loss_ratio,
    loss_ratio_source = as.factor(loss_source),
    positive_loss = !is.na(derived_loss_ratio) & derived_loss_ratio > 0,
    source_file = source_file
  )
}
