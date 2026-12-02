"""Prediksi risiko kredit memakai pipeline ML asli (RandomForest + ColumnTransformer).

Model dilatih di repo se-ml-credit-risk (notebook 6_export_model.ipynb) pada dataset
German Credit dengan nominal pinjaman dikonversi ke Rupiah (x10.000).
Output model: P(risk=1) = peluang nasabah LAYAK. Backend memakai skor = peluang
gagal bayar, jadi skor = 1 - P(layak).

Field kategorikal di LoanIn boleh dikirim sebagai kode asli dataset (mis. "A14")
atau sebagai alias yang lebih mudah dibaca (mis. "no_account"). Lihat CATEGORY_MAP.
"""
import os
from functools import lru_cache
from pathlib import Path

MODEL_VERSION = "rf-idr-v1"
MODEL_PATH = Path(os.getenv("MODEL_PATH",
                            Path(__file__).parent / "ml_models" / "model_credit_risk_idr.pkl"))

# Skor = peluang gagal bayar (0 sampai 1)
AUTO_APPROVE_MAX = 0.30   # skor <= ini -> langsung disetujui
AUTO_REJECT_MIN = 0.70    # skor >= ini -> langsung ditolak
                          # di antaranya -> masuk antrean credit analyst

# Tidak dikumpulkan di form; pakai median data latih.
DEFAULT_RESIDENCE_SINCE = 3

# field LoanIn -> (kolom model, {alias: kode dataset})
CATEGORY_MAP = {
    "checking_account_status": ("checking_status", {
        "negative": "A11",          # saldo < 0
        "low": "A12",               # 0 - < Rp 2 jt
        "high": "A13",              # >= Rp 2 jt / rekening gaji
        "no_account": "A14",
    }),
    "credit_history": ("credit_history", {
        "no_credits": "A30",        # belum pernah kredit / semua lunas tepat waktu
        "all_paid": "A31",          # semua kredit di bank ini lunas tepat waktu
        "existing_paid": "A32",     # kredit berjalan, lancar sampai sekarang
        "delayed": "A33",           # pernah telat bayar
        "critical": "A34",          # akun kritis / ada kredit lain di tempat lain
    }),
    "purpose": ("purpose", {
        "car_new": "A40",
        "car_used": "A41",
        "furniture": "A42",
        "electronics": "A43",
        "appliances": "A44",
        "repairs": "A45",
        "education": "A46",
        "vacation": "A47",
        "retraining": "A48",
        "business": "A49",
        "other": "A410",
    }),
    "savings_amount": ("savings_status", {
        "lt_1jt": "A61",
        "1jt_5jt": "A62",
        "5jt_10jt": "A63",
        "gte_10jt": "A64",
        "none": "A65",              # tidak punya / tidak diketahui
    }),
    "employment_duration": ("employment_length", {
        "unemployed": "A71",
        "lt_1y": "A72",
        "1_4y": "A73",
        "4_7y": "A74",
        "gte_7y": "A75",
    }),
    # Dataset menggabungkan status nikah + jenis kelamin. Form tidak mengumpulkan
    # jenis kelamin, jadi alias hanya memetakan status nikah.
    "marital_status": ("personal_status_sex", {
        "divorced": "A91",
        "separated": "A91",
        "single": "A93",
        "married": "A94",
        "widowed": "A94",
    }),
    "guarantor": ("other_debtors", {
        "none": "A101",
        "co_applicant": "A102",
        "guarantor": "A103",
    }),
    "property_ownership": ("property", {
        "real_estate": "A121",
        "savings_insurance": "A122",
        "car_other": "A123",
        "none": "A124",
    }),
    "other_installment_plans": ("other_installment_plans", {
        "bank": "A141",
        "stores": "A142",
        "none": "A143",
    }),
    "housing_status": ("housing", {
        "rent": "A151",
        "own": "A152",
        "free": "A153",
    }),
    "job_type": ("job", {
        "unskilled_nonresident": "A171",
        "unskilled": "A172",
        "skilled": "A173",
        "management": "A174",       # manajemen / wiraswasta / sangat terampil
    }),
}


def _to_code(field: str, value: str) -> str:
    _, aliases = CATEGORY_MAP[field]
    v = str(value).strip()
    if v.upper() in {c.upper() for c in aliases.values()}:
        return v.upper()
    code = aliases.get(v.lower())
    if code is None:
        allowed = sorted(set(aliases) | set(aliases.values()))
        raise ValueError(f"Nilai '{value}' tidak valid untuk {field}. Pilihan: {allowed}")
    return code


def build_features(data: dict) -> dict:
    """Ubah payload LoanIn menjadi 1 baris fitur mentah sesuai input pipeline."""
    row = {col: _to_code(field, data[field]) for field, (col, _) in CATEGORY_MAP.items()}
    row.update({
        "duration_month": int(data["duration_months"]),
        "credit_amount_idr": float(data["loan_amount"]),
        "installment_rate": int(data["installment_rate"]),
        "residence_since": DEFAULT_RESIDENCE_SINCE,
        "age": int(data["age"]),
        "existing_credits": int(data["num_existing_credits"]),
        "num_dependents": int(data["num_dependents"]),
        "telephone": "A192" if data["has_registered_phone"] else "A191",
        "foreign_worker": "A201" if data["is_foreign_worker"] else "A202",
    })
    return row


@lru_cache(maxsize=1)
def _load_model():
    import joblib
    if not MODEL_PATH.exists():
        raise RuntimeError(f"File model tidak ditemukan: {MODEL_PATH}")
    return joblib.load(MODEL_PATH)


def predict_risk(data: dict) -> float:
    """Kembalikan peluang gagal bayar (0-1). Raise ValueError jika input kategorikal tidak valid."""
    import pandas as pd
    model = _load_model()
    X = pd.DataFrame([build_features(data)])[list(model.feature_names_in_)]
    classes = list(model.classes_)
    p_good = float(model.predict_proba(X)[0, classes.index(1)])
    return round(1.0 - p_good, 4)


def decide_status(score: float) -> str:
    if score <= AUTO_APPROVE_MAX:
        return "auto_approved"
    if score >= AUTO_REJECT_MIN:
        return "auto_rejected"
    return "pending_review"
