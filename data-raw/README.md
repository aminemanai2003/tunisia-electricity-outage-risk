# Raw Data Instructions

This folder documents how to obtain source data. Restricted raw files are never committed.

## World Bank Enterprise Survey

1. Visit the World Bank Microdata Library.
2. Search for the harmonised Tunisia Enterprise Survey covering 2013, 2020 and 2024.
3. Download the permitted microdata files and documentation under your account.
4. Place the files locally under `data/raw/wbes/`.
5. Keep the original filenames and store checksums in a private note if required by the license.

The analysis expects, or maps from, fields related to:

- survey year;
- survey weight and survey design fields;
- region, sector and firm size;
- outage occurrence, count and duration;
- generator ownership;
- annual sales;
- economic-loss percentage or value.

## Public contextual sources

The script `data-raw/download_public_sources.R` is reserved for open sources such as national electricity-production data and source metadata. It must not bypass WBES access rules.

## Governance rule

Do not commit:

- raw WBES files;
- firm identifiers;
- row-level microdata exports;
- local credentials or API keys;
- any output that could disclose an individual establishment.
