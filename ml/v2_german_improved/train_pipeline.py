"""
Improved German Credit Risk Pipeline (v2)
Fixes over v1 baseline:
1. Reads raw data directly from ../data/german.data.
2. Splits train/test (stratified 80/20) BEFORE any scaling or encoding (no data leakage).
3. Drops sensitive attribute `personal_status_sex`.
4. Adds domain feature engineering inside the sklearn Pipeline.
5. Evaluates multiple models with Stratified 5-Fold CV on train set.
6. Tunes hyperparameters with Stratified 5-Fold CV on train set.
7. Tunes probability threshold for Bad-class (default risk) using OOF predictions on train set.
8. Evaluates once on held-out test set and exports model artifact + report.
"""

from __future__ import annotations

import json
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from imblearn.ensemble import BalancedRandomForestClassifier
from sklearn.base import BaseEstimator, TransformerMixin
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import (
    GradientBoostingClassifier,
    HistGradientBoostingClassifier,
    RandomForestClassifier,
)
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
    make_scorer,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import (
    RandomizedSearchCV,
    StratifiedKFold,
    cross_val_predict,
    cross_validate,
    train_test_split,
)
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

BASE_DIR = Path(__file__).resolve().parent
RAW_DATA_PATH = BASE_DIR.parent / "data" / "german.data"
MODEL_OUT_PATH = BASE_DIR / "model_credit_risk_v2.pkl"
REPORT_OUT_PATH = BASE_DIR / "evaluation_report.json"

SCALE_FACTOR = 10_000
RANDOM_STATE = 42

COLUMN_NAMES = [
    "checking_status",
    "duration_month",
    "credit_history",
    "purpose",
    "credit_amount",
    "savings_status",
    "employment_length",
    "installment_rate",
    "personal_status_sex",
    "other_debtors",
    "residence_since",
    "property",
    "age",
    "other_installment_plans",
    "housing",
    "existing_credits",
    "job",
    "num_dependents",
    "telephone",
    "foreign_worker",
    "risk",
]

SENSITIVE_COLS = ["personal_status_sex"]

NUMERIC_FEATURES = [
    "duration_month",
    "credit_amount_idr",
    "installment_rate",
    "residence_since",
    "age",
    "existing_credits",
    "num_dependents",
    # Engineered features
    "monthly_installment_idr",
    "credit_to_age_ratio",
    "duration_to_age_months",
    "installment_burden",
]

CATEGORICAL_FEATURES = [
    "checking_status",
    "credit_history",
    "purpose",
    "savings_status",
    "employment_length",
    "other_debtors",
    "property",
    "other_installment_plans",
    "housing",
    "job",
    "telephone",
    "foreign_worker",
]


class CreditFeatureEngineer(BaseEstimator, TransformerMixin):
    """Stateless feature engineering for German Credit raw inputs."""

    def fit(self, X: pd.DataFrame, y=None):
        return self

    def transform(self, X: pd.DataFrame) -> pd.DataFrame:
        df = X.copy()
        for col in SENSITIVE_COLS:
            if col in df.columns:
                df = df.drop(columns=[col])

        if "credit_amount_idr" not in df.columns:
            df["credit_amount_idr"] = df["credit_amount"] * SCALE_FACTOR

        duration_safe = df["duration_month"].clip(lower=1)
        age_safe = df["age"].clip(lower=18)

        df["monthly_installment_idr"] = df["credit_amount_idr"] / duration_safe
        df["credit_to_age_ratio"] = df["credit_amount_idr"] / age_safe
        df["duration_to_age_months"] = duration_safe / (age_safe * 12.0)
        df["installment_burden"] = df["installment_rate"] * duration_safe
        return df


def load_raw_data(path: Path = RAW_DATA_PATH) -> tuple[pd.DataFrame, pd.Series]:
    if not path.exists():
        raise FileNotFoundError(f"Raw dataset not found: {path}")
    df = pd.read_csv(path, sep=" ", header=None, names=COLUMN_NAMES)
    # 1 = Good (Layak), 2 = Bad (Tidak Layak) -> map to 1 = Good, 0 = Bad
    y = df["risk"].map({1: 1, 2: 0}).astype(int)
    X = df.drop(columns=["risk"])
    return X, y


def build_preprocessor() -> ColumnTransformer:
    return ColumnTransformer(
        transformers=[
            ("num", StandardScaler(), NUMERIC_FEATURES),
            (
                "cat",
                OneHotEncoder(handle_unknown="ignore", sparse_output=False),
                CATEGORICAL_FEATURES,
            ),
        ],
        remainder="drop",
    )


def build_pipeline(classifier) -> Pipeline:
    return Pipeline(
        steps=[
            ("features", CreditFeatureEngineer()),
            ("preprocessor", build_preprocessor()),
            ("clf", classifier),
        ]
    )


def evaluate_cv_models(X_train: pd.DataFrame, y_train: pd.Series, cv: StratifiedKFold):
    candidates = {
        "LogisticRegression": LogisticRegression(
            class_weight="balanced", max_iter=2000, random_state=RANDOM_STATE
        ),
        "RandomForest_Balanced": RandomForestClassifier(
            n_estimators=300, class_weight="balanced", random_state=RANDOM_STATE
        ),
        "BalancedRandomForest": BalancedRandomForestClassifier(
            n_estimators=300, random_state=RANDOM_STATE
        ),
        "GradientBoosting": GradientBoostingClassifier(random_state=RANDOM_STATE),
        "HistGradientBoosting": HistGradientBoostingClassifier(
            class_weight="balanced", random_state=RANDOM_STATE
        ),
    }

    scoring = {
        "roc_auc": "roc_auc",
        "accuracy": "accuracy",
        "recall_bad": make_scorer(recall_score, pos_label=0),
        "precision_bad": make_scorer(precision_score, pos_label=0, zero_division=0),
        "f1_bad": make_scorer(f1_score, pos_label=0, zero_division=0),
    }

    rows = []
    for name, clf in candidates.items():
        pipe = build_pipeline(clf)
        scores = cross_validate(pipe, X_train, y_train, cv=cv, scoring=scoring, n_jobs=-1)
        rows.append(
            {
                "model": name,
                "cv_roc_auc": float(np.mean(scores["test_roc_auc"])),
                "cv_accuracy": float(np.mean(scores["test_accuracy"])),
                "cv_recall_bad": float(np.mean(scores["test_recall_bad"])),
                "cv_precision_bad": float(np.mean(scores["test_precision_bad"])),
                "cv_f1_bad": float(np.mean(scores["test_f1_bad"])),
            }
        )
    return pd.DataFrame(rows).sort_values("cv_roc_auc", ascending=False)


def tune_best_models(X_train: pd.DataFrame, y_train: pd.Series, cv: StratifiedKFold):
    search_spaces = {
        "LogisticRegression": (
            LogisticRegression(class_weight="balanced", max_iter=2000, random_state=RANDOM_STATE),
            {
                "clf__C": [0.01, 0.05, 0.1, 0.5, 1.0, 5.0, 10.0],
                "clf__penalty": ["l2"],
            },
        ),
        "RandomForest_Balanced": (
            RandomForestClassifier(class_weight="balanced", random_state=RANDOM_STATE),
            {
                "clf__n_estimators": [200, 300, 500],
                "clf__max_depth": [6, 10, 14, None],
                "clf__min_samples_split": [2, 5, 10],
                "clf__min_samples_leaf": [1, 2, 4],
                "clf__max_features": ["sqrt", "log2", 0.5],
            },
        ),
        "BalancedRandomForest": (
            BalancedRandomForestClassifier(random_state=RANDOM_STATE),
            {
                "clf__n_estimators": [200, 300, 500],
                "clf__max_depth": [6, 10, 14, None],
                "clf__min_samples_split": [2, 5, 10],
                "clf__min_samples_leaf": [1, 2, 4],
            },
        ),
        "HistGradientBoosting": (
            HistGradientBoostingClassifier(class_weight="balanced", random_state=RANDOM_STATE),
            {
                "clf__learning_rate": [0.02, 0.05, 0.1],
                "clf__max_iter": [100, 200, 300],
                "clf__max_leaf_nodes": [15, 31, 63],
                "clf__min_samples_leaf": [10, 20, 30],
                "clf__l2_regularization": [0.0, 0.1, 1.0],
            },
        ),
    }

    best_name = None
    best_score = -1.0
    best_estimator = None
    best_params = None
    tuning_summary = []

    for name, (clf, param_dist) in search_spaces.items():
        pipe = build_pipeline(clf)
        n_iter = min(20, int(np.prod([len(v) for v in param_dist.values()])))
        search = RandomizedSearchCV(
            pipe,
            param_distributions=param_dist,
            n_iter=n_iter,
            scoring="roc_auc",
            cv=cv,
            random_state=RANDOM_STATE,
            n_jobs=-1,
        )
        search.fit(X_train, y_train)
        tuning_summary.append(
            {
                "model": name,
                "tuned_cv_roc_auc": float(search.best_score_),
                "best_params": search.best_params_,
            }
        )
        if search.best_score_ > best_score:
            best_score = float(search.best_score_)
            best_name = name
            best_estimator = search.best_estimator_
            best_params = search.best_params_

    return best_name, best_estimator, best_score, best_params, tuning_summary


def tune_bad_threshold(
    estimator: Pipeline, X_train: pd.DataFrame, y_train: pd.Series, cv: StratifiedKFold
) -> tuple[float, list[dict]]:
    """
    Find optimal probability threshold on P(Bad) = P(y == 0) using OOF predictions
    on X_train so X_test remains strictly unseen.
    Maximizes F1 for Bad class subject to Recall(Bad) >= 0.70 when achievable.
    """
    oof_proba = cross_val_predict(
        estimator, X_train, y_train, cv=cv, method="predict_proba", n_jobs=-1
    )
    # Class order is [0 (Bad), 1 (Good)]
    p_bad = oof_proba[:, 0]
    y_bad_true = (y_train.to_numpy() == 0).astype(int)

    candidates = []
    for thr in np.round(np.arange(0.25, 0.66, 0.05), 2):
        y_bad_pred = (p_bad >= thr).astype(int)
        rec = recall_score(y_bad_true, y_bad_pred, zero_division=0)
        prec = precision_score(y_bad_true, y_bad_pred, zero_division=0)
        f1 = f1_score(y_bad_true, y_bad_pred, zero_division=0)
        acc = accuracy_score(y_bad_true, y_bad_pred)
        candidates.append(
            {
                "threshold_bad": float(thr),
                "oof_recall_bad": float(rec),
                "oof_precision_bad": float(prec),
                "oof_f1_bad": float(f1),
                "oof_accuracy": float(acc),
            }
        )

    high_recall = [c for c in candidates if c["oof_recall_bad"] >= 0.70]
    pool = high_recall if high_recall else candidates
    best = max(pool, key=lambda c: (c["oof_f1_bad"], c["oof_accuracy"]))
    return best["threshold_bad"], candidates


def main():
    X, y = load_raw_data()
    print(f"Loaded raw data: {X.shape[0]} rows, {X.shape[1]} features")
    print(f"Class distribution: Good(1)={int((y == 1).sum())}, Bad(0)={int((y == 0).sum())}")

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.20, stratify=y, random_state=RANDOM_STATE
    )
    print(f"Train: {len(X_train)} rows | Test: {len(X_test)} rows (stratified, zero leakage)")

    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=RANDOM_STATE)

    print("\n--- Step 1: 5-Fold Stratified CV Comparison (Train Set) ---")
    cv_df = evaluate_cv_models(X_train, y_train, cv)
    print(cv_df.to_string(index=False))

    print("\n--- Step 2: Hyperparameter Tuning (5-Fold CV on Train Set) ---")
    best_name, best_pipe, best_cv_auc, best_params, tuning_summary = tune_best_models(
        X_train, y_train, cv
    )
    print(f"Best model: {best_name} | Tuned CV ROC-AUC: {best_cv_auc:.4f}")
    print(f"Best params: {best_params}")

    print("\n--- Step 3: Threshold Tuning on OOF Predictions (Train Set) ---")
    best_thr, thr_table = tune_bad_threshold(best_pipe, X_train, y_train, cv)
    print(pd.DataFrame(thr_table).to_string(index=False))
    print(f"Selected P(Bad) threshold: {best_thr:.2f}")

    print("\n--- Step 4: Final Evaluation on Unseen Test Set ---")
    test_proba = best_pipe.predict_proba(X_test)
    p_good_test = test_proba[:, 1]
    p_bad_test = test_proba[:, 0]

    # Default 0.50 vs tuned threshold
    y_pred_default = (p_bad_test < 0.50).astype(int)
    y_pred_tuned = (p_bad_test < best_thr).astype(int)

    test_roc_auc = float(roc_auc_score(y_test, p_good_test))
    metrics_default = {
        "accuracy": float(accuracy_score(y_test, y_pred_default)),
        "recall_bad": float(recall_score(y_test, y_pred_default, pos_label=0)),
        "precision_bad": float(precision_score(y_test, y_pred_default, pos_label=0)),
        "f1_bad": float(f1_score(y_test, y_pred_default, pos_label=0)),
        "confusion_matrix": confusion_matrix(y_test, y_pred_default).tolist(),
    }
    metrics_tuned = {
        "threshold_bad": best_thr,
        "accuracy": float(accuracy_score(y_test, y_pred_tuned)),
        "recall_bad": float(recall_score(y_test, y_pred_tuned, pos_label=0)),
        "precision_bad": float(precision_score(y_test, y_pred_tuned, pos_label=0)),
        "f1_bad": float(f1_score(y_test, y_pred_tuned, pos_label=0)),
        "confusion_matrix": confusion_matrix(y_test, y_pred_tuned).tolist(),
    }

    print(f"Test ROC-AUC: {test_roc_auc:.4f}")
    print(f"Test @ default thr=0.50 -> Acc={metrics_default['accuracy']:.4f}, "
          f"Recall(Bad)={metrics_default['recall_bad']:.4f}, "
          f"Precision(Bad)={metrics_default['precision_bad']:.4f}, "
          f"F1(Bad)={metrics_default['f1_bad']:.4f}")
    print(f"Test @ tuned   thr={best_thr:.2f} -> Acc={metrics_tuned['accuracy']:.4f}, "
          f"Recall(Bad)={metrics_tuned['recall_bad']:.4f}, "
          f"Precision(Bad)={metrics_tuned['precision_bad']:.4f}, "
          f"F1(Bad)={metrics_tuned['f1_bad']:.4f}")
    print("\nClassification Report (Tuned Threshold):")
    print(
        classification_report(
            y_test, y_pred_tuned, target_names=["Bad (0)", "Good (1)"]
        )
    )

    artifact = {
        "version": "german-v2",
        "model_name": best_name,
        "pipeline": best_pipe,
        "threshold_bad": best_thr,
        "feature_columns": [c for c in COLUMN_NAMES if c not in ("risk", *SENSITIVE_COLS)],
        "scale_factor": SCALE_FACTOR,
        "cv_roc_auc": best_cv_auc,
        "test_roc_auc": test_roc_auc,
    }
    joblib.dump(artifact, MODEL_OUT_PATH)

    report = {
        "dataset": str(RAW_DATA_PATH.relative_to(BASE_DIR.parent)),
        "train_size": len(X_train),
        "test_size": len(X_test),
        "cv_comparison": cv_df.to_dict(orient="records"),
        "tuning_summary": tuning_summary,
        "selected_model": best_name,
        "best_params": best_params,
        "threshold_tuning_oof": thr_table,
        "test_roc_auc": test_roc_auc,
        "test_metrics_default_0_50": metrics_default,
        "test_metrics_tuned": metrics_tuned,
    }
    REPORT_OUT_PATH.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"\nSaved model artifact to: {MODEL_OUT_PATH}")
    print(f"Saved evaluation report to: {REPORT_OUT_PATH}")


if __name__ == "__main__":
    main()
