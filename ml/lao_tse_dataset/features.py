from __future__ import annotations

import pandas as pd
from sklearn.base import BaseEstimator, TransformerMixin
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, OrdinalEncoder, StandardScaler

SCALE_FACTOR = 18_000

NUMERIC_FEATURES = [
    "person_age",
    "person_income_idr",
    "person_emp_length",
    "loan_amnt_idr",
    "loan_int_rate",
    "loan_percent_income",
    "cb_person_cred_hist_length",
    "loan_to_income_ratio",
    "cred_hist_to_age_ratio",
    "emp_to_age_ratio",
    "is_missing_emp_length",
    "is_missing_int_rate",
]

ORDINAL_FEATURES = ["loan_grade"]
ORDINAL_CATEGORIES = [["A", "B", "C", "D", "E", "F", "G"]]

NOMINAL_FEATURES = [
    "person_home_ownership",
    "loan_intent",
    "cb_person_default_on_file",
]


class LaoTseFeatureEngineer(BaseEstimator, TransformerMixin):
    """Stateless feature engineering for the Lao Tse Credit Risk dataset."""

    def fit(self, X: pd.DataFrame, y=None):
        return self

    def transform(self, X: pd.DataFrame) -> pd.DataFrame:
        out = X.copy()
        if "person_income_idr" not in out.columns:
            out["person_income_idr"] = out["person_income"] * SCALE_FACTOR
        if "loan_amnt_idr" not in out.columns:
            out["loan_amnt_idr"] = out["loan_amnt"] * SCALE_FACTOR

        income_safe = out["person_income_idr"].clip(lower=1)
        age_safe = out["person_age"].clip(lower=18)

        out["loan_to_income_ratio"] = out["loan_amnt_idr"] / income_safe
        out["cred_hist_to_age_ratio"] = out["cb_person_cred_hist_length"] / age_safe
        out["emp_to_age_ratio"] = out["person_emp_length"] / age_safe
        out["is_missing_emp_length"] = out["person_emp_length"].isna().astype(int)
        out["is_missing_int_rate"] = out["loan_int_rate"].isna().astype(int)
        return out


def build_preprocessor() -> ColumnTransformer:
    numeric_pipe = Pipeline([
        ("imputer", SimpleImputer(strategy="median")),
        ("scaler", StandardScaler()),
    ])
    ordinal_pipe = Pipeline([
        ("imputer", SimpleImputer(strategy="most_frequent")),
        (
            "ord",
            OrdinalEncoder(
                categories=ORDINAL_CATEGORIES,
                handle_unknown="use_encoded_value",
                unknown_value=-1,
            ),
        ),
    ])
    nominal_pipe = Pipeline([
        ("imputer", SimpleImputer(strategy="most_frequent")),
        ("ohe", OneHotEncoder(handle_unknown="ignore", sparse_output=False)),
    ])
    return ColumnTransformer(
        transformers=[
            ("num", numeric_pipe, NUMERIC_FEATURES),
            ("ord", ordinal_pipe, ORDINAL_FEATURES),
            ("nom", nominal_pipe, NOMINAL_FEATURES),
        ],
        remainder="drop",
    )
