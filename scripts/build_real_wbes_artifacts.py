"""Build disclosure-safe public artifacts from restricted WBES Tunisia data.

This script is intentionally local-only for the raw microdata:

- it reads the ignored WBES files under ``data/raw/wbes``;
- it writes aggregate CSV/YAML artifacts under ``artifacts/public``;
- it never writes firm-level rows to a public path.

The R/targets pipeline remains the main actuarial architecture. This Python
bridge exists because the current Windows workstation can read Stata files with
Python while R/Quarto are not installed locally.
"""

from __future__ import annotations

import math
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

import numpy as np
import pandas as pd
import yaml
from sklearn.compose import ColumnTransformer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import brier_score_loss, roc_auc_score
from sklearn.model_selection import GroupKFold, StratifiedKFold
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder


REPO_ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = REPO_ROOT / "data" / "raw" / "wbes"
PUBLIC_DIR = REPO_ROOT / "artifacts" / "public"
MISSING_CODES = {-9, -8, -7, -6, -5, -4, -3, -2, -1}
MODEL_VERSION = "wbes_panel_glm_chain_v0.3.0"


@dataclass(frozen=True)
class Scenario:
    profile_id: str
    profile_label: str
    turnover_tnd: float
    claim_conversion_factor: float
    deductible_tnd: float
    limit_tnd: float
    coinsurance: float
    outage_stress: str


def weighted_mean(values: pd.Series | np.ndarray, weights: pd.Series | np.ndarray) -> float:
    values = pd.Series(values, dtype="float64")
    weights = pd.Series(weights, dtype="float64")
    ok = values.notna() & weights.notna() & (weights > 0)
    if not ok.any():
        return math.nan
    return float(np.average(values[ok], weights=weights[ok]))


def weighted_effective_n(weights: pd.Series | np.ndarray) -> float:
    weights = pd.Series(weights, dtype="float64")
    weights = weights[weights.notna() & np.isfinite(weights) & (weights > 0)]
    if weights.empty:
        return 0.0
    return float(weights.sum() ** 2 / (weights**2).sum())


def clean_numeric(series: pd.Series) -> pd.Series:
    out = pd.to_numeric(series, errors="coerce")
    return out.mask(out.isin(MISSING_CODES))


def first_existing(df: pd.DataFrame, candidates: Iterable[str], default=np.nan) -> pd.Series:
    for candidate in candidates:
        if candidate in df.columns:
            return df[candidate]
    return pd.Series([default] * len(df), index=df.index)


def find_panel_file() -> Path:
    files = sorted(RAW_DIR.rglob("*.dta"))
    if not files:
        raise FileNotFoundError(f"No .dta files found under {RAW_DIR}")

    preferred = [
        p
        for p in files
        if "panel" in str(p).lower()
        and ("2013_2020_2024" in p.name or "2013-2020-2024" in str(p))
    ]
    if preferred:
        return preferred[0]

    panel = [p for p in files if "panel" in str(p).lower()]
    return panel[0] if panel else files[0]


def load_and_clean_panel() -> tuple[pd.DataFrame, Path]:
    panel_path = find_panel_file()
    raw = pd.read_stata(panel_path, convert_categoricals=False)

    duration_direct = clean_numeric(first_existing(raw, ["outage_duration_hours", "c8"]))
    duration_hours = clean_numeric(first_existing(raw, ["c8a", "_2020_2024_c8a"]))
    duration_minutes = clean_numeric(first_existing(raw, ["c8b", "_2020_2024_c8b"]))
    duration_split = duration_hours.fillna(0) + duration_minutes.fillna(0) / 60
    duration_split = duration_split.mask(duration_hours.isna() & duration_minutes.isna())

    loss_pct_reported = clean_numeric(first_existing(raw, ["loss_ratio_pct", "c9a"]))
    loss_value = clean_numeric(first_existing(raw, ["loss_value_tnd", "c9b"]))
    annual_sales = clean_numeric(first_existing(raw, ["annual_sales", "d2", "sales"]))
    loss_pct_derived = 100 * loss_value / annual_sales
    loss_pct = loss_pct_reported.where(loss_pct_reported.notna(), loss_pct_derived)

    outage_raw = clean_numeric(first_existing(raw, ["outage_any", "c6"]))
    generator_raw = clean_numeric(first_existing(raw, ["generator_owned", "c10"]))

    clean = pd.DataFrame(
        {
            "observation_id": [f"wbes_{i:05d}" for i in range(1, len(raw) + 1)],
            "panel_firm_id": first_existing(raw, ["panelid", "panel_firm_id", "idstd", "id"]).astype(str),
            "survey_year": clean_numeric(first_existing(raw, ["survey_year", "year"])).astype("Int64"),
            "survey_weight": clean_numeric(first_existing(raw, ["survey_weight", "wmedian", "wstrict", "wweak", "weight"])),
            "region": clean_numeric(first_existing(raw, ["region", "a3a", "a2", "_2024_a2", "_2020_a2", "_2013_a2"])).astype("Int64").astype(str),
            "sector": clean_numeric(first_existing(raw, ["sector", "a4a"])).astype("Int64").astype(str),
            "firm_size": clean_numeric(first_existing(raw, ["firm_size", "a6a", "a6b", "size"])).astype("Int64").astype(str),
            "outage_any": outage_raw.map({1.0: True, 2.0: False}),
            "outage_count_month": clean_numeric(first_existing(raw, ["outage_count_month", "c7"])),
            "outage_duration_hours": duration_direct.where(duration_direct.notna(), duration_split),
            "generator_owned": generator_raw.map({1.0: True, 2.0: False}),
            "annual_sales": annual_sales,
            "loss_ratio_pct": loss_pct,
            "loss_ratio_source": np.where(
                loss_pct_reported.notna(),
                "reported_ratio",
                np.where(loss_pct.notna(), "derived_from_value_sales", None),
            ),
        }
    )

    clean.loc[clean["outage_any"].eq(False), "outage_count_month"] = 0
    clean["loss_ratio_decimal"] = clean["loss_ratio_pct"] / 100
    clean["positive_loss"] = clean["loss_ratio_pct"].fillna(0).gt(0)
    clean["wave"] = clean["survey_year"].astype(str)
    clean["source_file"] = panel_path.name
    return clean, panel_path


def build_descriptives(df: pd.DataFrame) -> pd.DataFrame:
    rows = []
    for year, group in df.groupby("survey_year", dropna=True):
        weights = group["survey_weight"]
        outage = group["outage_any"].astype("float")
        positive_loss = group["positive_loss"].astype("float")
        loss_unconditional = group["loss_ratio_pct"].fillna(0) / 100
        positive_loss_ratio = group.loc[group["loss_ratio_pct"].gt(0), "loss_ratio_pct"]
        outage_rows = group[group["outage_any"].eq(True)]
        rows.append(
            {
                "survey_year": int(year),
                "raw_n": int(len(group)),
                "effective_n": round(weighted_effective_n(weights), 1),
                "outage_rate_unweighted": round(float(outage.mean()), 4),
                "outage_rate_weighted": round(weighted_mean(outage, weights), 4),
                "positive_loss_rate_unweighted": round(float(positive_loss.mean()), 4),
                "positive_loss_rate_weighted": round(weighted_mean(positive_loss, weights), 4),
                "mean_loss_ratio_pct_unweighted": round(float(group["loss_ratio_pct"].fillna(0).mean()), 4),
                "expected_loss_ratio_weighted": round(weighted_mean(loss_unconditional, weights), 5),
                "median_positive_loss_ratio_pct": round(float(positive_loss_ratio.median()), 4)
                if not positive_loss_ratio.empty
                else math.nan,
                "mean_outage_count_month": round(float(outage_rows["outage_count_month"].mean()), 4)
                if not outage_rows.empty
                else math.nan,
                "mean_outage_duration_hours": round(float(outage_rows["outage_duration_hours"].mean()), 4)
                if not outage_rows.empty
                else math.nan,
            }
        )
    return pd.DataFrame(rows).sort_values("survey_year")


def build_sample_gate(df: pd.DataFrame) -> pd.DataFrame:
    weights = df["survey_weight"]
    outage_events = int(df["outage_any"].eq(True).sum())
    positive_loss_events = int(df["positive_loss"].eq(True).sum())
    free_glm_coefficients = 16
    min_required = free_glm_coefficients * 10
    return pd.DataFrame(
        [
            {"metric": "raw_n", "value": len(df)},
            {"metric": "effective_n", "value": round(weighted_effective_n(weights), 1)},
            {"metric": "outage_events", "value": outage_events},
            {"metric": "positive_loss_events", "value": positive_loss_events},
            {"metric": "min_required_glm_events", "value": min_required},
            {"metric": "glm_occurrence_allowed", "value": outage_events >= min_required},
            {"metric": "glm_severity_allowed", "value": positive_loss_events >= min_required},
            {
                "metric": "ml_challenger_allowed",
                "value": weighted_effective_n(weights) >= 500 and outage_events >= 100,
            },
        ]
    )


def model_frame(df: pd.DataFrame, target: str) -> pd.DataFrame:
    cols = [target, "survey_weight", "panel_firm_id", "firm_size", "sector", "region", "wave"]
    out = df[cols].dropna().copy()
    out[target] = out[target].astype(int)
    return out


def grouped_classifier_validation(data: pd.DataFrame, target: str) -> list[dict[str, object]]:
    if data[target].nunique() < 2 or len(data) < 80 or data[target].sum() < 20:
        return [
            {
                "model_component": target,
                "metric": "validation_status",
                "value": "not_run",
                "interpretation": "Insufficient event volume for grouped classifier validation.",
            }
        ]

    feature_cols = ["firm_size", "sector", "region", "wave"]
    x = data[feature_cols]
    y = data[target].astype(int)
    weights = data["survey_weight"].astype(float)
    groups = data["panel_firm_id"]
    n_group_splits = min(5, groups.nunique())

    splitter = (
        GroupKFold(n_splits=n_group_splits)
        if n_group_splits >= 3
        else StratifiedKFold(n_splits=3, shuffle=True, random_state=20260723)
    )
    split_iter = splitter.split(x, y, groups) if n_group_splits >= 3 else splitter.split(x, y)

    predictions = pd.Series(index=data.index, dtype="float64")
    for train_idx, test_idx in split_iter:
        model = Pipeline(
            steps=[
                (
                    "encode",
                    ColumnTransformer(
                        [("cat", OneHotEncoder(handle_unknown="ignore"), feature_cols)],
                        remainder="drop",
                    ),
                ),
                (
                    "logit",
                    LogisticRegression(max_iter=1000, solver="lbfgs"),
                ),
            ]
        )
        model.fit(x.iloc[train_idx], y.iloc[train_idx], logit__sample_weight=weights.iloc[train_idx])
        predictions.iloc[test_idx] = model.predict_proba(x.iloc[test_idx])[:, 1]

    prevalence = weighted_mean(y, weights)
    benchmark = pd.Series(prevalence, index=data.index)
    rows = [
        {
            "model_component": target,
            "metric": "grouped_cv_weighted_brier",
            "value": round(
                brier_score_loss(y, predictions, sample_weight=weights),
                5,
            ),
            "interpretation": "Lower is better; grouped by panel firm where possible.",
        },
        {
            "model_component": target,
            "metric": "prevalence_benchmark_weighted_brier",
            "value": round(
                brier_score_loss(y, benchmark, sample_weight=weights),
                5,
            ),
                "interpretation": "Baseline using only the weighted sample prevalence.",
        },
    ]
    try:
        rows.append(
            {
                "model_component": target,
                "metric": "grouped_cv_auc",
                "value": round(float(roc_auc_score(y, predictions, sample_weight=weights)), 5),
                "interpretation": "Discrimination check; not used alone for model promotion.",
            }
        )
    except ValueError:
        pass
    return rows


def build_validation_report(df: pd.DataFrame) -> pd.DataFrame:
    rows = []
    rows.extend(grouped_classifier_validation(model_frame(df, "outage_any"), "outage_any"))
    rows.extend(
        grouped_classifier_validation(
            model_frame(df[df["outage_any"].eq(True)], "positive_loss"),
            "positive_loss",
        )
    )

    positive = df[df["loss_ratio_decimal"].gt(0)]
    rows.append(
        {
            "model_component": "severity",
            "metric": "positive_loss_rows",
            "value": int(len(positive)),
            "interpretation": "Severity model is intentionally simple until claim-level/event-level data exist.",
        }
    )
    rows.append(
        {
            "model_component": "severity",
            "metric": "weighted_mean_positive_loss_ratio",
            "value": round(weighted_mean(positive["loss_ratio_decimal"], positive["survey_weight"]), 5)
            if len(positive)
            else math.nan,
            "interpretation": "Conditional severity proxy used for public scenario calibration.",
        }
    )
    return pd.DataFrame(rows)


def scenario_payout(loss_ratio: float, turnover: float, k: float, deductible: float, limit: float, coinsurance: float) -> float:
    gross = k * turnover * loss_ratio
    return coinsurance * min(max(gross - deductible, 0), limit)


def load_scenarios() -> list[Scenario]:
    path = PUBLIC_DIR / "scenario_presets.csv"
    presets = pd.read_csv(path)
    return [Scenario(**row.to_dict()) for _, row in presets.iterrows()]


def build_scenario_output(df: pd.DataFrame) -> pd.DataFrame:
    latest_year = int(df["survey_year"].dropna().max())
    latest = df[df["survey_year"].eq(latest_year)]
    baseline = weighted_mean(latest["loss_ratio_pct"].fillna(0) / 100, latest["survey_weight"])
    if not np.isfinite(baseline) or baseline <= 0:
        baseline = weighted_mean(df["loss_ratio_pct"].fillna(0) / 100, df["survey_weight"])
    stress_multiplier = {"baseline": 1.0, "moderate": 1.5, "severe": 2.5}

    rows = []
    for scenario in load_scenarios():
        assumed = baseline * stress_multiplier.get(scenario.outage_stress, 1.0)
        rows.append(
            {
                "profile_id": scenario.profile_id,
                "profile_label": scenario.profile_label,
                "turnover_tnd": scenario.turnover_tnd,
                "claim_conversion_factor": scenario.claim_conversion_factor,
                "deductible_tnd": scenario.deductible_tnd,
                "limit_tnd": scenario.limit_tnd,
                "coinsurance": scenario.coinsurance,
                "outage_stress": scenario.outage_stress,
                "calibration_wave": latest_year,
                "model_version": MODEL_VERSION,
                "assumed_loss_ratio": round(assumed, 5),
                "expected_economic_loss_tnd": round(scenario.turnover_tnd * assumed, 2),
                "expected_scenario_payout_tnd": round(
                    scenario_payout(
                        assumed,
                        scenario.turnover_tnd,
                        scenario.claim_conversion_factor,
                        scenario.deductible_tnd,
                        scenario.limit_tnd,
                        scenario.coinsurance,
                    ),
                    2,
                ),
            }
        )
    return pd.DataFrame(rows)


def build_provision_projection(df: pd.DataFrame) -> pd.DataFrame:
    """Build conditional planning provisions from the latest weighted loss ratio.

    The paths are deliberately assumption-driven. Three survey waves do not
    support a defensible time-series forecast, so this output must never be
    presented as a predicted future or as a booked insurance reserve.
    """
    assumptions = pd.read_csv(PUBLIC_DIR / "projection_assumptions.csv")
    latest_year = int(df["survey_year"].dropna().max())
    latest = df[df["survey_year"].eq(latest_year)]
    calibration_ratio = weighted_mean(
        latest["loss_ratio_pct"].fillna(0) / 100,
        latest["survey_weight"],
    )
    if not np.isfinite(calibration_ratio) or calibration_ratio < 0:
        raise ValueError("A finite non-negative calibration loss ratio is required.")

    required = {
        "scenario",
        "scenario_label",
        "portfolio_exposure_tnd_2026",
        "annual_exposure_growth",
        "initial_risk_stress",
        "annual_risk_trend",
        "prudence_margin",
        "projection_start_year",
        "projection_end_year",
    }
    missing = required.difference(assumptions.columns)
    if missing:
        raise ValueError(f"Missing projection assumption fields: {sorted(missing)}")
    if assumptions["scenario"].duplicated().any():
        raise ValueError("Projection scenario names must be unique.")

    rows: list[dict[str, object]] = []
    for assumption in assumptions.to_dict(orient="records"):
        cumulative_provision = 0.0
        for year in range(
            int(assumption["projection_start_year"]),
            int(assumption["projection_end_year"]) + 1,
        ):
            exposure_step = year - int(assumption["projection_start_year"])
            risk_step = year - latest_year
            exposure = float(assumption["portfolio_exposure_tnd_2026"]) * (
                1 + float(assumption["annual_exposure_growth"])
            ) ** exposure_step
            expected_loss_ratio = (
                calibration_ratio
                * float(assumption["initial_risk_stress"])
                * (1 + float(assumption["annual_risk_trend"])) ** risk_step
            )
            expected_loss = exposure * expected_loss_ratio
            provision = expected_loss * (1 + float(assumption["prudence_margin"]))
            cumulative_provision += provision

            rows.append(
                {
                    "scenario": assumption["scenario"],
                    "scenario_label": assumption["scenario_label"],
                    "projection_year": year,
                    "calibration_year": latest_year,
                    "model_version": MODEL_VERSION,
                    "portfolio_exposure_tnd": round(exposure, 2),
                    "calibration_loss_ratio": round(calibration_ratio, 6),
                    "initial_risk_stress": assumption["initial_risk_stress"],
                    "annual_risk_trend": assumption["annual_risk_trend"],
                    "annual_exposure_growth": assumption["annual_exposure_growth"],
                    "expected_loss_ratio": round(expected_loss_ratio, 6),
                    "expected_economic_loss_tnd": round(expected_loss, 2),
                    "prudence_margin": assumption["prudence_margin"],
                    "risk_adjusted_provision_rate": round(
                        expected_loss_ratio * (1 + float(assumption["prudence_margin"])),
                        6,
                    ),
                    "risk_adjusted_provision_tnd": round(provision, 2),
                    "cumulative_provision_tnd": round(cumulative_provision, 2),
                    "interpretation": (
                        "Conditional planning scenario; not a statistical forecast "
                        "or booked insurance reserve."
                    ),
                }
            )
    return pd.DataFrame(rows)


def build_data_audit(df: pd.DataFrame, panel_path: Path) -> pd.DataFrame:
    fields = [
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
    ]
    rows = [
        {"check": "source_file", "value": panel_path.name},
        {"check": "raw_rows_loaded", "value": len(df)},
        {"check": "unique_panel_firms", "value": df["panel_firm_id"].nunique()},
    ]
    for field in fields:
        rows.append(
            {
                "check": f"{field}_non_missing_rate",
                "value": round(float(df[field].notna().mean()), 4),
            }
        )
    return pd.DataFrame(rows)


def write_readme_results(panel_path: Path, df: pd.DataFrame) -> None:
    years = ", ".join(str(int(y)) for y in sorted(df["survey_year"].dropna().unique()))
    text = f"""# Public Artifact Notes

These public files are disclosure-safe aggregate outputs built from the local
restricted World Bank Enterprise Surveys panel file:

`{panel_path.name}`

Included survey waves: {years}. Raw firm-level microdata remain under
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
"""
    (PUBLIC_DIR / "README-results.md").write_text(text, encoding="utf-8")


def write_model_card(panel_path: Path, df: pd.DataFrame) -> None:
    model_card = {
        "project": "tunisia-electricity-interruption-risk",
        "version": MODEL_VERSION,
        "data_status": "restricted_wbes_panel_loaded_locally",
        "raw_microdata_publication": "prohibited",
        "source_file": panel_path.name,
        "survey_waves": [int(y) for y in sorted(df["survey_year"].dropna().unique())],
        "population": "Formal Tunisian establishments covered by the World Bank Enterprise Surveys panel.",
        "model_purpose": (
            "Actuarial demonstration of outage occurrence, loss likelihood, "
            "illustrative payouts and conditional planning provisions."
        ),
        "not_for": [
            "commercial insurance tariff",
            "legal liability claim",
            "household device-damage compensation",
            "STEG operational attribution",
            "certain future-loss prediction",
            "booked insurance reserve",
        ],
        "projection_status": (
            "Assumption-driven 2026-2030 conditional scenarios calibrated on the "
            "2024 weighted expected loss ratio; not a fitted time-series forecast."
        ),
        "public_outputs": "Aggregate/descriptive, payout and provisioning scenario artifacts only.",
    }
    (PUBLIC_DIR / "model_card.yml").write_text(yaml.safe_dump(model_card, sort_keys=False), encoding="utf-8")


def main() -> None:
    PUBLIC_DIR.mkdir(parents=True, exist_ok=True)
    df, panel_path = load_and_clean_panel()

    descriptive = build_descriptives(df)
    sample_gate = build_sample_gate(df)
    validation = build_validation_report(df)
    scenarios = build_scenario_output(df)
    provisions = build_provision_projection(df)
    audit = build_data_audit(df, panel_path)

    descriptive.to_csv(PUBLIC_DIR / "descriptive_estimates.csv", index=False)
    sample_gate.to_csv(PUBLIC_DIR / "sample_gate.csv", index=False)
    validation.to_csv(PUBLIC_DIR / "validation_report.csv", index=False)
    scenarios.to_csv(PUBLIC_DIR / "scenario_output.csv", index=False)
    provisions.to_csv(PUBLIC_DIR / "provision_projection.csv", index=False)
    audit.to_csv(PUBLIC_DIR / "data_audit.csv", index=False)
    write_model_card(panel_path, df)
    write_readme_results(panel_path, df)

    print(f"Loaded {len(df)} rows from {panel_path}")
    print(f"Wrote public aggregate artifacts to {PUBLIC_DIR}")


if __name__ == "__main__":
    main()
