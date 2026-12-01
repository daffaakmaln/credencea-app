from __future__ import annotations

import pandas as pd
from sklearn.base import BaseEstimator, TransformerMixin
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, OrdinalEncoder, StandardScaler

SCALE_FACTOR = 18_000

NUMERIC_FEATURES = [
    "loan_amnt_idr",
    "term_months",
    "int_rate",
    "installment_idr",
    "emp_length_years",
    "annual_inc_idr",
    "dti",
    "delinq_2yrs",
    "inq_last_6mths",
    "open_acc",
    "pub_rec",
    "revol_bal_idr",
    "revol_util",
    "total_acc",
    # Engineered features
    "loan_to_income_ratio",
    "monthly_income_idr",
    "installment_to_income_ratio",
]

ORDINAL_FEATURES = ["grade"]
ORDINAL_CATEGORIES = [["A", "B", "C", "D", "E", "F", "G"]]

NOMINAL_FEATURES = [
    "home_ownership",
    "is_inc_v",
    "purpose",
]


class LendingClubFeatureEngineer(BaseEstimator, TransformerMixin):
    """Stateless feature engineering for pre-origination Lending Club features."""

    def fit(self, X: pd.DataFrame, y=None):
        return self

    def transform(self, X: pd.DataFrame) -> pd.DataFrame:
        out = X.copy()
        if "loan_amnt_idr" not in out.columns and "loan_amnt" in out.columns:
            out["loan_amnt_idr"] = out["loan_amnt"] * SCALE_FACTOR
        if "annual_inc_idr" not in out.columns and "annual_inc" in out.columns:
            out["annual_inc_idr"] = out["annual_inc"] * SCALE_FACTOR
        if "installment_idr" not in out.columns and "installment" in out.columns:
            out["installment_idr"] = out["installment"] * SCALE_FACTOR
        if "revol_bal_idr" not in out.columns and "revol_bal" in out.columns:
            out["revol_bal_idr"] = out["revol_bal"] * SCALE_FACTOR

        inc_safe = out["annual_inc_idr"].clip(lower=1)
        monthly_inc = inc_safe / 12.0
        out["monthly_income_idr"] = monthly_inc
        out["loan_to_income_ratio"] = out["loan_amnt_idr"] / inc_safe
        out["installment_to_income_ratio"] = out["installment_idr"] / monthly_inc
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
