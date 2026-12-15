"""Tes Loan Application. SQLite sementara, skor ML dipalsukan supaya hasilnya pasti."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_loans.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from fastapi.testclient import TestClient

import loans
from main import app
from database import Base, engine, SessionLocal
from models import Role, User
from security import hash_password

assert engine.url.get_backend_name() == "sqlite", "Tes hanya boleh di SQLite"
Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)
db = SessionLocal()
for i, name in enumerate(["admin", "user", "credit_analyst"], 1):
    db.add(Role(role_id=f"P000{i}", role_name=name))
    db.add(User(user_id=f"U000{i}", full_name=name, email=f"{name}@tes.com",
                password_hash=hash_password("password123"), role_id=f"P000{i}"))
db.commit()
db.close()

hasil = {"status": "approved"}
loans.predict_risk = lambda d: 0.1
loans.decide_status = lambda s: hasil["status"]
c = TestClient(app)


def auth(name):
    r = c.post("/auth/login", data={"username": f"{name}@tes.com", "password": "password123"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


admin, user, analyst = auth("admin"), auth("user"), auth("credit_analyst")


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


form = dict(age=30, marital_status="A93", housing_status="A152", property_ownership="A121",
            job_type="A173", employment_duration="A75", checking_account_status="A14",
            savings_amount="A65", credit_history="A34", other_installment_plans="A143",
            loan_amount=5000000, duration_months=6, purpose="A43", installment_rate=2,
            guarantor="A101")

cek("validasi umur", c.post("/loans", json={**form, "age": 10}, headers=user), 422)
app_id = cek("ajukan kartu baru", c.post("/loans", json=form, headers=user), 201)["application_id"]
card = cek("terbitkan kartu", c.post("/wallet/cards", json={"application_id": app_id, "card_name": "Gold"}, headers=admin), 201)
naik = {**form, "card_id": card["card_id"], "loan_amount": 8000000}
cek("limit tidak boleh turun", c.post("/loans/limit-increase", json={**naik, "loan_amount": 1000000}, headers=user), 400)
hasil["status"] = "pending_review"
p = cek("ajukan kenaikan limit", c.post("/loans/limit-increase", json=naik, headers=user), 201)
cek("tolak pengajuan dobel", c.post("/loans/limit-increase", json=naik, headers=user), 409)
r = cek("filter status", c.get("/loans/my?status=pending_review", headers=user), 200)
assert len(r) == 1
cek("ubah status", c.post(f"/loans/{p['application_id']}/decision", json={"decision": "approved"}, headers=analyst), 200)
r = cek("limit kartu naik", c.get(f"/wallet/cards/{card['card_id']}", headers=user), 200)
assert r["credit_limit"] == 8000000
cek("kenaikan limit bukan kartu baru", c.post("/wallet/cards", json={"application_id": p["application_id"], "card_name": "X"}, headers=admin), 400)
cek("detail", c.get(f"/loans/{app_id}", headers=user), 200)
cek("daftar admin", c.get("/loans?status=approved", headers=admin), 200)
print("\nSEMUA TES LOLOS")