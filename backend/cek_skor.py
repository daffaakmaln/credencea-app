import json
import sys

from ml import predict_risk, decide_status

dasar = {
    "age": 35, "marital_status": "married", "num_dependents": 1,
    "housing_status": "own", "property_ownership": "real_estate",
    "has_registered_phone": True, "is_foreign_worker": False,
    "job_type": "skilled", "employment_duration": "4_7y",
    "checking_account_status": "low", "savings_amount": "1jt_5jt",
    "credit_history": "existing_paid", "num_existing_credits": 1,
    "other_installment_plans": "none",
    "loan_amount": 15000000, "duration_months": 18,
    "purpose": "electronics", "installment_rate": 2, "guarantor": "none",
}

profil = {}

# Target: auto_approved (skor <= 0.30)
profil["setuju"] = {**dasar, "age": 45, "employment_duration": "gte_7y",
                    "checking_account_status": "no_account", "savings_amount": "gte_10jt",
                    "loan_amount": 5000000, "duration_months": 12, "installment_rate": 1}

# Target: pending_review (skor 0.31 sampai 0.69), tiga kandidat
ragu1 = {**dasar, "age": 28, "housing_status": "rent", "property_ownership": "car_other",
         "employment_duration": "1_4y", "checking_account_status": "negative",
         "savings_amount": "lt_1jt", "loan_amount": 25000000, "duration_months": 24,
         "purpose": "car_new", "installment_rate": 3}
profil["ragu1"] = ragu1
profil["ragu2"] = {**ragu1, "loan_amount": 40000000, "duration_months": 30}
profil["ragu3"] = {**ragu1, "checking_account_status": "low",
                   "loan_amount": 30000000, "duration_months": 24}

# Target: auto_rejected (skor >= 0.70)
profil["tolak"] = {**dasar, "age": 22, "marital_status": "single", "num_dependents": 2,
                   "housing_status": "rent", "property_ownership": "none",
                   "has_registered_phone": False, "is_foreign_worker": True,
                   "job_type": "unskilled", "employment_duration": "lt_1y",
                   "checking_account_status": "negative", "savings_amount": "lt_1jt",
                   "credit_history": "delayed", "num_existing_credits": 2,
                   "other_installment_plans": "bank", "loan_amount": 100000000,
                   "duration_months": 48, "purpose": "business", "installment_rate": 4}

if len(sys.argv) > 1:
    # python cek_skor.py ragu2  -> cetak JSON siap tempel ke Postman
    print(json.dumps(profil[sys.argv[1]], indent=2))
else:
    for nama, d in profil.items():
        s = predict_risk(d)
        print(f"{nama:8} skor={s:.2f}  ->  {decide_status(s)}")