project_config <- function() {
  list(
    project_version = Sys.getenv("PROJECT_VERSION", "0.1.0"),
    wbes_raw_dir = Sys.getenv("WBES_RAW_DIR", file.path("data", "raw", "wbes")),
    public_artifact_dir = Sys.getenv("PUBLIC_ARTIFACT_DIR", file.path("artifacts", "public")),
    required_wbes_fields = c(
      "survey_year",
      "survey_weight",
      "region",
      "sector",
      "firm_size",
      "outage_any",
      "outage_count_month",
      "outage_duration_hours",
      "generator_owned",
      "annual_sales",
      "loss_ratio_pct",
      "loss_value_tnd"
    ),
    missing_codes = c(-9, -8, -7, -6, -5, -4, -3, -2, -1),
    sample_gate = list(
      min_events_per_glm_coefficient = 10,
      min_ml_effective_training_n = 500,
      min_ml_training_positives = 100,
      min_ml_fold_positives = 20
    )
  )
}
