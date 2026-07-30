# Public Artifact Notes

These public files are disclosure-safe aggregate outputs built from the local
restricted World Bank Enterprise Surveys panel file:

`Tunisia _2013_2020_2024_.dta`

Included survey waves: 2013, 2020, 2024. Raw firm-level microdata remain under
`data/raw/wbes/`, which is ignored by Git and must not be committed.

Artifact contract:

- `descriptive_estimates.csv`: wave-level weighted evidence;
- `sample_gate.csv`: effective sample and model eligibility checks;
- `validation_report.csv`: grouped validation diagnostics;
- `scenario_output.csv`: illustrative scenario outputs calibrated on public-safe aggregates;
- `projection_assumptions.csv`: explicit forward-looking scenario assumptions;
- `provision_projection.csv`: conditional 2026-2030 economic-loss and planning provisions;
- `data_audit.csv`: source and missingness audit;
- `model_card.yml`: modelling status and prohibited interpretations.
