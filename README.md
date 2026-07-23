# Tunisia Electricity-Interruption Risk

Actuarial portfolio project on self-reported economic losses associated with electricity interruptions for formal Tunisian businesses.

Site: https://aminemanai2003.github.io/tunisia-electricity-outage-risk/

This repository is built for a France/Tunisia-first actuarial recruiting audience. The main report is planned in French, with an English executive summary and a bilingual README so international recruiters can still evaluate the work.

## Project question

Can electricity-interruption losses for formal Tunisian businesses be modelled actuarially?

The project uses the World Bank Enterprise Survey as the primary evidence base and keeps the public language precise:

- outcome: self-reported economic loss associated with electricity interruptions;
- population: eligible formal private non-agricultural establishments with at least five employees;
- model: conditional actuarial chain, not a utility fault or legal-liability model;
- output: illustrative economic-loss and payout scenarios, not a commercial premium.

## Version 1 scope

The six-week core is intentionally disciplined:

- per-wave survey-weighted descriptive evidence;
- conditional model chain: `P(outage) * P(loss > 0 | outage) * E(loss ratio | loss > 0, outage)`;
- explicit payout scenario mapping with deductible, limit, coinsurance and claim-conversion sensitivity;
- Quarto report and static portfolio site;
- optional AI challenger only after sample-size and calibration gates.

Shiny, firm-level climate predictors, claim pricing, reserving and capital modelling are deferred until the evidence supports them.

## Quick start

Install R, Quarto and the required packages, then run:

```r
renv::restore()
targets::tar_make()
```

Raw WBES microdata must be downloaded manually from the World Bank Microdata Library and placed under `data/raw/`. Restricted raw data must never be committed.

## Francais

Ce projet analyse les pertes economiques auto-declarees liees aux interruptions d'electricite pour les entreprises tunisiennes formelles. L'objectif est de montrer une demarche actuarielle propre: donnees, hypotheses, validation, limites et communication professionnelle.

Le rapport principal sera en francais, avec un resume executif en anglais.

## Current implementation status

The repository contains the reproducible architecture, data contracts, modelling functions, payout logic, report/site shells, tests, real public-safe aggregate artifacts, CI and GitHub Pages deployment.

The committed CSVs under `artifacts/public/` are aggregate outputs generated locally from the restricted Tunisia WBES 2013-2020-2024 panel file. The raw microdata stay under `data/raw/wbes/`, which is ignored by Git.

Because R and Quarto are not installed on the current Windows workstation, `scripts/build_real_wbes_artifacts.py` is provided as a reproducible local bridge for generating public artifacts from the Stata file. The core project architecture remains R/targets-first for actuarial readability.

## Recruiter reading path

1. Read this README.
2. Open the static site.
3. Scan the methodology and limitations pages.
4. Review the report shell and public artifact contract.
5. Inspect the R functions and tests.

The current repository is intentionally honest about scope: it contains real aggregate WBES evidence for the portfolio study, but it does not claim legal liability, household device-damage estimation or a commercial tariff.

## Independence statement

Independent portfolio study. Not affiliated with STEG, an insurer or the World Bank. Outputs are illustrative and must not be read as compensation eligibility, a legal claim, a tariff or a commercial insurance quote.
