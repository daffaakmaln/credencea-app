"""Tes endpoint Tab Analitik (/analytics/cards/{id}) dan Tab Otomatis (/debit-cards, /autopay).
Memakai SQLite sementara, database Supabase tidak disentuh."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_analytics_autopay.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from datetime import date, timedelta

from fastapi.testclient import TestClient

import loans
from main import app
from database import Base, engine, SessionLocal
from models import (Applicant, Employment, FinancialProfile, LoanApplication,
                    Payment, RiskPrediction, Role, User)
from security import hash_password

assert engine.url.get_backend_name() == "sqlite", "Tes hanya boleh di SQLite"
Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)

db = SessionLocal()
db.add(Role(role_id="P0001", role_name="admin"))
db.add(Role(role_id="P0002", role_name="user"))
db.add(User(user_id="U0001", full_name="Admin", email="admin@tes.com",
            password_hash=hash_password("password123"), role_id="P0001"))
db.add(User(user_id="U0002", full_name="Budi Santoso", email="user@tes.com",
            password_hash=hash_password("password123"), role_id="P0002"))
db.add(User(user_id="U0003", full_name="Siti Lain", email="lain@tes.com",
            password_hash=hash_password("password123"), role_id="P0002"))

db.add(Applicant(applicant_id="A0001", user_id="U0002", age=30))
db.add(Employment(employment_id="E0001", applicant_id="A0001", job_type="skilled",
                  employment_duration="4_7y", monthly_income=12_000_000))
db.add(FinancialProfile(financial_id="F0001", applicant_id="A0001",
                        checking_account_status="high", savings_amount="gte_10jt",
                        credit_history="existing_paid", num_existing_credits=3,
                        other_installment_plans="none"))
db.add(LoanApplication(application_id="L0001", applicant_id="A0001",
                       loan_amount=25_000_000, duration_months=12,
                       installment_rate=2, card_name="BCA Everyday Credit",
                       status="approved"))
db.add(RiskPrediction(prediction_id="R0001", application_id="L0001",
                      risk_label="good", risk_score=0.12, model_version="rf-idr-v1"))

db.add(LoanApplication(application_id="L0002", applicant_id="A0001",
                       loan_amount=10_000_000, duration_months=12,
                       installment_rate=3, card_name="Mandiri Gold",
                       status="approved"))

# User kedua dengan profil minimal (tanpa Employment/FinancialProfile/RiskPrediction)
db.add(Applicant(applicant_id="A0002", user_id="U0003", age=27))
db.add(LoanApplication(application_id="L0003", applicant_id="A0002",
                       loan_amount=8_000_000, duration_months=12,
                       status="approved"))
db.commit()
db.close()

loans.predict_risk = lambda d: 0.15
loans.decide_status = lambda s: "approved"

c = TestClient(app)


def auth(email):
    r = c.post("/auth/login", data={"username": email, "password": "password123"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


admin = auth("admin@tes.com")
user = auth("user@tes.com")
lain = auth("lain@tes.com")


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


# --- Terbitkan kartu dengan & tanpa bank_name ---
card1 = cek("terbitkan kartu 1 (dengan bank_name)", c.post("/wallet/cards", json={
    "application_id": "L0001",
    "bank_name": "Bank Central Asia",
    "card_name": "BCA Everyday Credit",
    "due_day": 15,
}, headers=admin), 201)
assert card1["bank_name"] == "Bank Central Asia"

card2 = cek("terbitkan kartu 2 (tanpa bank_name, infer otomatis)", c.post("/wallet/cards", json={
    "application_id": "L0002",
    "card_name": "Mandiri Gold",
    "due_day": 20,
}, headers=admin), 201)
assert card2["bank_name"] is None

card_lain = cek("terbitkan kartu user lain", c.post("/wallet/cards", json={
    "application_id": "L0003",
    "card_name": "BNI Titanium",
    "due_day": 10,
}, headers=admin), 201)

# Catat transaksi agar utilitas card1 = 5.750.000 / 25.000.000 = 23%
cek("transaksi card1", c.post(f"/wallet/cards/{card1['card_id']}/transactions",
                              json={"amount": 5_750_000, "merchant": "Toko A"}, headers=admin), 201)
# Catat transaksi card2 = 4.000.000 / 10.000.000 = 40% (>30% -> warning)
cek("transaksi card2", c.post(f"/wallet/cards/{card2['card_id']}/transactions",
                              json={"amount": 4_000_000, "merchant": "Toko B"}, headers=admin), 201)

# --- 1. Test Tab Analitik ---
cek("analitik admin ditolak", c.get(f"/analytics/cards/{card1['card_id']}", headers=admin), 403)
cek("analitik kartu orang lain 404", c.get(f"/analytics/cards/{card_lain['card_id']}", headers=user), 404)

an1 = cek("analitik card1", c.get(f"/analytics/cards/{card1['card_id']}", headers=user), 200)
assert an1["card_id"] == card1["card_id"]
assert an1["bank_name"] == "Bank Central Asia"
assert an1["card_name"] == "BCA Everyday Credit"
assert an1["status"] == "approved"
assert an1["approval_percentage"] == 88, an1
assert an1["requested_limit"] == 25_000_000
assert an1["warning_count"] == 1, an1
assert an1["passed_count"] >= 4, an1
assert an1["passed_count"] + an1["warning_count"] == len(an1["factors"])
assert "23%" in an1["summary_text"] and "100% tepat waktu" in an1["summary_text"], an1
warnings1 = [f for f in an1["factors"] if f["type"] == "warning"]
assert len(warnings1) == 1 and warnings1[0]["title"] == "Jumlah Kredit Aktif", warnings1

an2 = cek("analitik card2 (infer bank & warning utilitas)", c.get(f"/analytics/cards/{card2['card_id']}", headers=user), 200)
assert an2["bank_name"] == "Bank Mandiri", an2
assert any(f["type"] == "warning" and "Pemakaian Limit" in f["title"] for f in an2["factors"]), an2

an_min = cek("analitik profil minimal", c.get(f"/analytics/cards/{card_lain['card_id']}", headers=lain), 200)
assert an_min["bank_name"] == "Bank Negara Indonesia" and len(an_min["factors"]) >= 3, an_min

# Uji tagihan overdue memicu warning riwayat pembayaran
db = SessionLocal()
db.add(Payment(payment_id="P0001", card_id=card2["card_id"], amount=400_000,
               due_date=date.today() - timedelta(days=5), status="unpaid"))
db.commit()
db.close()
an2_overdue = cek("analitik card2 dengan overdue", c.get(f"/analytics/cards/{card2['card_id']}", headers=user), 200)
assert any(f["type"] == "warning" and "Riwayat Pembayaran" in f["title"] for f in an2_overdue["factors"]), an2_overdue

# Uji card_name di /loans/my
my_loans = cek("riwayat pengajuan bawa card_name", c.get("/loans/my", headers=user), 200)
assert any(l["card_name"] == "BCA Everyday Credit" for l in my_loans), my_loans

# --- 2. Test Tab Otomatis: Debit Cards & Auto-Pay ---
assert cek("debit cards awal kosong", c.get("/debit-cards", headers=user), 200) == []
cek("tolak last4 tidak valid", c.post("/debit-cards", json={
    "bank_name": "BCA", "card_last4": "12AB", "balance": 1_000_000
}, headers=user), 422)

dc1 = cek("tambah debit card 1", c.post("/debit-cards", json={
    "bank_name": "BCA", "card_last4": "3455", "balance": 3_000_000
}, headers=user), 201)
assert dc1["debit_card_id"] == "D0001" and dc1["label"] == "BCA Debit 3455 ****" and dc1["balance"] == 3_000_000

dc_lain = cek("tambah debit card user lain", c.post("/debit-cards", json={
    "bank_name": "BNI", "card_last4": "9988", "balance": 50_000_000
}, headers=lain), 201)

assert len(cek("list debit cards user", c.get("/debit-cards", headers=user), 200)) == 1

# Autopay awal (belum ada yang aktif)
ap0 = cek("autopay awal", c.get("/autopay", headers=user), 200)
assert ap0["next_total_debit"] == 0
assert ap0["total_debit_balance"] == 3_000_000
assert ap0["is_balance_sufficient"] is True
assert len(ap0["rules"]) == 2 and all(not r["is_enabled"] for r in ap0["rules"])

# Validasi error autopay
cek("tolak aktifkan tanpa debit card", c.put(f"/autopay/rules/{card1['card_id']}", json={
    "is_enabled": True
}, headers=user), 400)
cek("tolak pakai debit card orang lain", c.put(f"/autopay/rules/{card1['card_id']}", json={
    "is_enabled": True, "debit_card_id": dc_lain["debit_card_id"]
}, headers=user), 404)
cek("tolak ubah kartu kredit orang lain", c.put(f"/autopay/rules/{card_lain['card_id']}", json={
    "is_enabled": True, "debit_card_id": dc1["debit_card_id"]
}, headers=user), 404)

# Aktifkan autopay card1 (full = 5.750.000, saldo debit baru 3.000.000 -> belum cukup)
r1 = cek("aktifkan autopay card1", c.put(f"/autopay/rules/{card1['card_id']}", json={
    "is_enabled": True,
    "debit_card_id": dc1["debit_card_id"],
    "payment_type": "full",
    "days_before_due": 3,
}, headers=user), 200)
assert r1["is_enabled"] is True and r1["debit_label"] == "BCA Debit 3455 ****"
assert r1["estimated_amount"] == 5_750_000 and r1["days_before_due"] == 3
assert date.fromisoformat(r1["next_debit_date"]) >= date.today()

ap1 = cek("autopay saldo kurang", c.get("/autopay", headers=user), 200)
assert ap1["next_total_debit"] == 5_750_000
assert ap1["is_balance_sufficient"] is False

# Tambah debit card ke-2 agar total saldo 33.300.000 & aktifkan card2 (minimum = 400.000)
dc2 = cek("tambah debit card 2", c.post("/debit-cards", json={
    "bank_name": "Mandiri", "card_last4": "7788", "balance": 30_300_000
}, headers=user), 201)
r2 = cek("aktifkan autopay card2 (minimum)", c.put(f"/autopay/rules/{card2['card_id']}", json={
    "is_enabled": True,
    "debit_card_id": dc2["debit_card_id"],
    "payment_type": "minimum",
    "days_before_due": 5,
}, headers=user), 200)
assert r2["estimated_amount"] == 400_000 and r2["payment_type"] == "minimum"

ap2 = cek("autopay saldo cukup (2 kartu aktif)", c.get("/autopay", headers=user), 200)
assert ap2["next_total_debit"] == 6_150_000
assert ap2["total_debit_balance"] == 33_300_000
assert ap2["is_balance_sufficient"] is True

# Partial update: nonaktifkan card1 saja, pastikan konfigurasi lain tetap tersimpan
r1_off = cek("matikan autopay card1 (partial)", c.put(f"/autopay/rules/{card1['card_id']}", json={
    "is_enabled": False
}, headers=user), 200)
assert r1_off["is_enabled"] is False and r1_off["debit_card_id"] == dc1["debit_card_id"]
ap3 = cek("autopay setelah card1 dimatikan", c.get("/autopay", headers=user), 200)
assert ap3["next_total_debit"] == 400_000

# Blokir card1 -> tidak bisa aktifkan autopay
cek("blokir card1", c.patch(f"/wallet/cards/{card1['card_id']}/status",
                            json={"status": "blocked"}, headers=user), 200)
cek("tolak aktifkan autopay kartu terblokir", c.put(f"/autopay/rules/{card1['card_id']}", json={
    "is_enabled": True
}, headers=user), 400)

print("\nSEMUA TES ANALITIK & AUTOPAY LOLOS")
