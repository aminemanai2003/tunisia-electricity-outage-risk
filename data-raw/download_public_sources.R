# Download public contextual sources.
# This script intentionally does not download restricted WBES microdata.

dir.create(file.path("data", "raw", "public"), recursive = TRUE, showWarnings = FALSE)

sources <- data.frame(
  source = c("World Bank Enterprise Survey", "Tunisia electricity production", "ERA5 reanalysis", "STEG complaints"),
  url = c(
    "https://microdata.worldbank.org/catalog/8157/study-description",
    "https://catalog.data.gov.tn/fr/dataset/production-annuelle-electricite-par-origine",
    "https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels",
    "https://www.steg.com.tn/fr/page/r%C3%A9clamations-et-d%C3%A9pannage"
  ),
  role = c("primary restricted microdata", "national context", "heat context", "public claim channel context")
)

readr::write_csv(sources, file.path("data", "raw", "public", "source_register.csv"))
