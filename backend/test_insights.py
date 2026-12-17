"""Tes wallet lanjutan, pembayaran, dan credit score. SQLite sementara."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_insights.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from datetime import date

from fastapi.testclient import TestClient

from main import app
from database import Base, engine, SessionLocal
from models import Role, User, Applicant, LoanApplication, RiskPrediction
from security import hash_password

assert engine.url.get_backend_name() == "sqlite", "Tes hanya boleh di SQLite"
Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)
db = SessionLocal()
for i, name in enumerate(["admin", "user"], 1):
    db.add(Role(role_id=f"P000{i}", role_name=name))
    db.add(User(user_id=f"U000{i}", full_name=f"Akun {name}", email=f"{name}@tes.com",
                password_hash=hash_password("password123"), role_id=f"P000{i}"))
db.add(Applicant(applicant_id="A0001", user_id="U0002", age=25))
db.add(LoanApplication(application_id="L0001", applicant_id="A0001", loan_amount=25_000_000,
                       duration_months=12, status="approved"))
db.commit()
db.close()

c = TestClient(app)


def auth(name):
    r = c.post("/auth/login", data={"username": f"{name}@tes.com", "password": "password123"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


admin, user = auth("admin"), auth("user")


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


bulan = f"{date.today().year}-{date.today().month:02d}"
cek("credit score kosong", c.get("/credit-score", headers=user), 404)
card = cek("terbitkan kartu", c.post("/wallet/cards", json={"application_id": "L0001", "card_name": "Kartu kredit BCA", "due_day": 5}, headers=admin), 201)
assert card["due_day"] == 5 and card["expiry_date"] and card["used_limit"] == 0
cek("tolak melebihi limit", c.post(f"/wallet/cards/{card['card_id']}/transactions", json={"amount": 30_000_000}, headers=admin), 400)
cek("transaksi 1", c.post(f"/wallet/cards/{card['card_id']}/transactions", json={"amount": 5_000_000, "merchant": "Toko A"}, headers=admin), 201)
cek("transaksi 2", c.post(f"/wallet/cards/{card['card_id']}/transactions", json={"amount": 750_000}, headers=admin), 201)

w = cek("wallet", c.get("/wallet", headers=user), 200)
k = w["cards"][0]
assert k["used_limit"] == 5_750_000 and k["available_limit"] == 19_250_000 and k["min_payment"] == 575_000, k
assert w["totals"]["total_used"] == 5_750_000
s = cek("ringkasan bulanan", c.get(f"/wallet/summary?month={bulan}", headers=user), 200)
assert s["total_usage"] == 5_750_000 and s["active_cards_count"] == 1 and s["credit_ratio"] == 0.23, s
cek("format bulan salah", c.get("/wallet/summary?month=2026-13", headers=user), 400)

j = cek("jadwal bulan ini", c.get(f"/payments/schedule?month={bulan}", headers=user), 200)
ev = j["events"][0]
assert ev["min_payment"] == 575_000 and ev["payment_id"] and ev["status"] in ("unpaid", "overdue")
cek("jadwal bulan depan (perkiraan)", c.get("/payments/schedule?month=2099-01", headers=user), 200)
cek("bayar tagihan", c.post("/payments", json={"payment_id": ev["payment_id"]}, headers=user), 200)
cek("bayar dobel ditolak", c.post("/payments", json={"payment_id": ev["payment_id"]}, headers=user), 400)
k = c.get(f"/wallet/cards/{card['card_id']}", headers=user).json()
assert k["used_limit"] == 5_175_000, k
r = cek("jadwal setelah bayar", c.get(f"/payments/schedule?month={bulan}", headers=user), 200)
assert r["events"][0]["status"] == "paid"

db = SessionLocal()
db.add(RiskPrediction(prediction_id="R0001", application_id="L0001", risk_label="good", risk_score=0.2, model_version="t"))
db.commit()
db.close()
r = cek("credit score", c.get("/credit-score", headers=user), 200)
assert r["score"] == 740 and r["idscore_category"] and r["pefindo_category"], r
print("\nSEMUA TES LOLOS")