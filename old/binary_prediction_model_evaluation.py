#!/usr/bin/env python3
"""Python translation of the R validation workflow in binary_prediction_model_evaluation.qmd.

The R workflow is preserved as closely as possible: the script validates the same
input columns, computes the same summary measures, writes the same CSV artifacts,
and follows the same names used by the Quarto document.
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
import pandas as pd
from scipy.optimize import minimize
from scipy.special import logit
from scipy.stats import norm
from sklearn.metrics import roc_auc_score

ROOT = Path(__file__).resolve().parent
DATA_PATH = ROOT / "intermediate_validation_results.csv"


def normalise_names(columns: pd.Index) -> dict[str, str]:
    return {column: "".join(ch.lower() for ch in str(column) if ch.isalnum()) for column in columns}


def find_column(raw_data: pd.DataFrame, candidates: set[str], label: str) -> str:
    normalised_names = normalise_names(raw_data.columns)
    matches = [column for column, normalised in normalised_names.items() if normalised in candidates]
    if not matches:
        accepted = ", ".join(sorted(candidates))
        available = ", ".join(raw_data.columns.astype(str).tolist())
        raise ValueError(f"Could not identify the {label}. Accepted names are: {accepted}. Available columns are: {available}")
    if len(matches) > 1:
        raise ValueError(f"More than one possible {label} column was found: {matches}")
    return matches[0]


def load_validation_data(path: Path = DATA_PATH) -> pd.DataFrame:
    raw_data = pd.read_csv(path)
    outcome_column = find_column(
        raw_data,
        {"outcome", "y", "event", "target", "observed", "status"},
        "outcome",
    )
    probability_column = find_column(
        raw_data,
        {"predictedprob", "p", "risk", "prediction", "predictedrisk", "probability", "predictedprobability"},
        "predicted probability",
    )

    if outcome_column == probability_column:
        raise ValueError("The outcome and predicted probability must be different columns.")

    validation_data = raw_data[[outcome_column, probability_column]].rename(
        columns={outcome_column: "outcome", probability_column: "predicted_prob"}
    )
    validation_data = validation_data.dropna().copy()

    if not validation_data["outcome"].isin([0, 1]).all():
        raise ValueError("outcome must contain only 0 and 1.")
    if not ((validation_data["predicted_prob"] > 0) & (validation_data["predicted_prob"] < 1)).all():
        raise ValueError("predicted_prob must be strictly between 0 and 1.")
    if validation_data["outcome"].nunique() < 2:
        raise ValueError("Both outcome classes are required for validation.")

    validation_data["logit_prediction"] = logit(validation_data["predicted_prob"])
    return validation_data


def analyse_calibration_model(outcome: pd.Series, predictor: pd.Series) -> tuple[float, float]:
    x = predictor.to_numpy(dtype=float)
    y = outcome.to_numpy(dtype=float)
    design = np.column_stack([np.ones(len(x)), x])

    def negative_log_likelihood(beta: np.ndarray) -> float:
        eta = design @ beta
        probability = 1.0 / (1.0 + np.exp(-eta))
        eps = 1e-12
        return -np.sum(y * np.log(probability + eps) + (1.0 - y) * np.log(1.0 - probability + eps))

    initial = np.zeros(design.shape[1])
    optimisation = minimize(negative_log_likelihood, initial, method="BFGS")
    if not optimisation.success:
        raise RuntimeError(f"Calibration model did not converge: {optimisation.message}")
    intercept, slope = optimisation.x
    return float(intercept), float(slope)


def delong_auc_confidence_interval(y_true: pd.Series, predicted_prob: pd.Series, z_score: float = 1.96) -> tuple[float, float, float]:
    y = y_true.to_numpy(dtype=int)
    p = predicted_prob.to_numpy(dtype=float)
    auc = roc_auc_score(y, p)

    positives = p[y == 1]
    negatives = p[y == 0]
    positive_terms = np.array([np.mean((x > negatives) + 0.5 * (x == negatives)) for x in positives], dtype=float)
    negative_terms = np.array([np.mean((x < positives) + 0.5 * (x == positives)) for x in negatives], dtype=float)

    variance_positive = np.var(positive_terms, ddof=1) / len(positives)
    variance_negative = np.var(negative_terms, ddof=1) / len(negatives)
    standard_error = np.sqrt(variance_positive + variance_negative)
    lower = auc - z_score * standard_error
    upper = auc + z_score * standard_error
    return float(auc), float(lower), float(upper)


def build_discrimination_results(validation_data: pd.DataFrame) -> pd.DataFrame:
    auroc, lower_95, upper_95 = delong_auc_confidence_interval(validation_data["outcome"], validation_data["predicted_prob"])
    return pd.DataFrame(
        {
            "measure": ["AUROC"],
            "estimate": [auroc],
            "lower_95": [lower_95],
            "upper_95": [upper_95],
        }
    )


def build_calibration_results(validation_data: pd.DataFrame) -> pd.DataFrame:
    calibration_intercept, calibration_slope = analyse_calibration_model(
        validation_data["outcome"], validation_data["logit_prediction"]
    )
    oe_ratio = validation_data["outcome"].mean() / validation_data["predicted_prob"].mean()
    return pd.DataFrame(
        {
            "measure": ["Calibration-in-the-large", "Calibration slope", "O/E ratio"],
            "estimate": [calibration_intercept, calibration_slope, oe_ratio],
        }
    )


def build_decision_curve(validation_data: pd.DataFrame) -> pd.DataFrame:
    thresholds = np.arange(0.01, 1.0, 0.01)
    sample_size = len(validation_data)
    event_count = int((validation_data["outcome"] == 1).sum())
    non_event_count = int((validation_data["outcome"] == 0).sum())

    rows = []
    for threshold in thresholds:
        predicted_positive = validation_data["predicted_prob"] >= threshold
        true_positive = int(((predicted_positive) & (validation_data["outcome"] == 1)).sum())
        false_positive = int(((predicted_positive) & (validation_data["outcome"] == 0)).sum())
        model_net_benefit = true_positive / sample_size - false_positive / sample_size * threshold / (1.0 - threshold)
        treat_all = event_count / sample_size - non_event_count / sample_size * threshold / (1.0 - threshold)
        rows.append(
            {
                "threshold": float(threshold),
                "model": model_net_benefit,
                "treat_none": 0.0,
                "treat_all": treat_all,
            }
        )
    return pd.DataFrame(rows)


def bootstrap_estimates(validation_data: pd.DataFrame, n_bootstraps: int = 1000, seed: int = 20261015) -> pd.DataFrame:
    rng = np.random.default_rng(seed)
    sample_size = len(validation_data)
    measures = []

    for _ in range(n_bootstraps):
        sample_index = rng.integers(0, sample_size, size=sample_size)
        sample_data = validation_data.iloc[sample_index].reset_index(drop=True)

        try:
            sample_auroc = roc_auc_score(sample_data["outcome"], sample_data["predicted_prob"])
        except ValueError:
            sample_auroc = np.nan

        calibration_intercept, calibration_slope = analyse_calibration_model(
            sample_data["outcome"], sample_data["logit_prediction"]
        )
        oe_ratio = np.mean((sample_data["outcome"].to_numpy() - sample_data["predicted_prob"].to_numpy()) ** 2)
        measures.append([sample_auroc, calibration_intercept, calibration_slope, oe_ratio])

    performance = np.asarray(measures, dtype=float)
    labels = ["auroc", "calibration_intercept", "calibration_slope", "oe_ratio"]
    estimate = np.asarray([roc_auc_score(validation_data["outcome"], validation_data["predicted_prob"]), *analyse_calibration_model(validation_data["outcome"], validation_data["logit_prediction"])[:2], validation_data["outcome"].mean() / validation_data["predicted_prob"].mean()])

    lower_95 = np.nanquantile(performance, 0.025, axis=0)
    upper_95 = np.nanquantile(performance, 0.975, axis=0)

    return pd.DataFrame(
        {
            "measure": labels,
            "estimate": estimate,
            "lower_95": lower_95,
            "upper_95": upper_95,
        }
    )


def synthetic_performance(data: pd.DataFrame) -> dict[str, float]:
    candidate_roc = roc_auc_score(data["outcome"], data["predicted_prob"])
    intercept, slope = analyse_calibration_model(data["outcome"], data["logit_prediction"])
    return {
        "auroc": float(candidate_roc),
        "calibration_intercept": float(intercept),
        "calibration_slope": float(slope),
        "event_rate": float(data["outcome"].mean()),
    }


def generate_synthetic_candidate(validation_data: pd.DataFrame, rng: np.random.Generator) -> pd.DataFrame:
    observed_prob = validation_data["predicted_prob"].to_numpy(dtype=float)
    ranks = pd.Series(observed_prob).rank(method="average").to_numpy(dtype=float)
    quantiles = np.clip(ranks / (len(ranks) + 1), 1e-6, 1 - 1e-6)
    synthetic_prob = np.clip(norm.ppf(quantiles), 1e-8, 1 - 1e-8)
    synthetic_prob = (synthetic_prob - np.mean(synthetic_prob)) / (np.std(synthetic_prob) + 1e-12)
    synthetic_prob = np.clip(synthetic_prob * np.std(observed_prob) + np.mean(observed_prob), 1e-8, 1 - 1e-8)
    synthetic_prob = np.clip(synthetic_prob + rng.normal(0.0, 0.02, size=synthetic_prob.shape), 1e-8, 1 - 1e-8)

    calibration_intercept, calibration_slope = analyse_calibration_model(
        validation_data["outcome"], validation_data["logit_prediction"]
    )
    eta = calibration_intercept + calibration_slope * logit(synthetic_prob)
    event_probability = 1.0 / (1.0 + np.exp(-eta))
    synthetic_outcome = rng.binomial(1, event_probability)

    candidate = pd.DataFrame(
        {
            "outcome": synthetic_outcome.astype(int),
            "predicted_prob": synthetic_prob,
        }
    )
    candidate["logit_prediction"] = logit(candidate["predicted_prob"])
    return candidate


def synthetic_data_for_validation(validation_data: pd.DataFrame, synthetic_replicates: int = 100, seed: int = 20261016) -> tuple[pd.DataFrame, pd.DataFrame]:
    rng = np.random.default_rng(seed)
    target_performance = {
        "auroc": float(roc_auc_score(validation_data["outcome"], validation_data["predicted_prob"])),
        "calibration_intercept": float(analyse_calibration_model(validation_data["outcome"], validation_data["logit_prediction"])[0]),
        "calibration_slope": float(analyse_calibration_model(validation_data["outcome"], validation_data["logit_prediction"])[1]),
        "event_rate": float(validation_data["outcome"].mean()),
    }
    target_vector = np.asarray([target_performance["auroc"], target_performance["calibration_intercept"], target_performance["calibration_slope"], target_performance["event_rate"]], dtype=float)
    scale = np.asarray([0.02, 0.20, 0.20, 0.02], dtype=float)

    best_candidate = None
    best_distance = np.inf

    for _ in range(synthetic_replicates):
        candidate_data = generate_synthetic_candidate(validation_data, rng)
        candidate_performance = synthetic_performance(candidate_data)
        candidate_vector = np.asarray([
            candidate_performance["auroc"],
            candidate_performance["calibration_intercept"],
            candidate_performance["calibration_slope"],
            candidate_performance["event_rate"],
        ], dtype=float)
        distance = np.sum(((candidate_vector - target_vector) / scale) ** 2)
        if distance < best_distance:
            best_distance = distance
            best_candidate = candidate_data.copy()
            best_candidate_performance = candidate_performance.copy()

    synthetic_comparison = pd.DataFrame(
        {
            "measure": ["auroc", "calibration_intercept", "calibration_slope", "event_rate"],
            "observed": [target_performance["auroc"], target_performance["calibration_intercept"], target_performance["calibration_slope"], target_performance["event_rate"]],
            "synthetic": [best_candidate_performance["auroc"], best_candidate_performance["calibration_intercept"], best_candidate_performance["calibration_slope"], best_candidate_performance["event_rate"]],
        }
    )
    return best_candidate, synthetic_comparison


def write_outputs(validation_data: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    discrimination_results = build_discrimination_results(validation_data)
    calibration_results = build_calibration_results(validation_data)
    decision_curve = build_decision_curve(validation_data)
    bootstrap_results = bootstrap_estimates(validation_data)
    synthetic_data, synthetic_comparison = synthetic_data_for_validation(validation_data)

    validation_data.to_csv(ROOT / "validation_predictions_used.csv", index=False)
    discrimination_results.to_csv(ROOT / "discrimination_results.csv", index=False)
    calibration_results.to_csv(ROOT / "calibration_results.csv", index=False)
    bootstrap_results.to_csv(ROOT / "bootstrap_results.csv", index=False)
    decision_curve.to_csv(ROOT / "decision_curve_results.csv", index=False)
    synthetic_data.to_csv(ROOT / "synthetic_validation_data.csv", index=False)
    synthetic_comparison.to_csv(ROOT / "synthetic_performance_comparison.csv", index=False)

    cohort_summary = pd.DataFrame(
        {
            "sample_size": [len(validation_data)],
            "events": [int((validation_data["outcome"] == 1).sum())],
            "non_events": [int((validation_data["outcome"] == 0).sum())],
            "observed_event_rate": [float(validation_data["outcome"].mean())],
        }
    )

    return (
        validation_data,
        discrimination_results,
        calibration_results,
        bootstrap_results,
        decision_curve,
        synthetic_data,
        synthetic_comparison,
    )


def main() -> None:
    validation_data = load_validation_data()
    write_outputs(validation_data)
    print("Python validation workflow completed.")


if __name__ == "__main__":
    main()
