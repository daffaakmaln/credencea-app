"""Tes MagCase Wallet. Pakai SQLite sementara, Supabase tidak disentuh."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_wallet.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from fastapi.testclient import TestClient

from main import app
from database import Base, engine, SessionLocal
from models import Role, User, Applicant, LoanApplication
from security import hash_password

assert engine.url.get_backend_name() == "sqlite", "Tes hanya boleh di SQLite"
Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)

db = SessionLocal()
for i, name in enumerate(["admin", "user", "lain"], 1):
    role = "user" if name == "lain" else name
    if name != "lain":
        db.add(Role(role_id=f"P000{i}", role_name=role))
    db.add(User(user_id=f"U000{i}", full_name=f"Akun {name}", email=f"{name}@tes.com",
                password_hash=hash_password("password123"),
                role_id="P0001" if name == "admin" else "P0002"))
db.add(Applicant(applicant_id="A0001", user_id="U0002", age=25))
for i, status in enumerate(["approved", "rejected", "approved", "approved", "approved"], 1):
    db.add(LoanApplication(application_id=f"L000{i}", applicant_id="A0001",
                           loan_amount=5_000_000, duration_months=12, status=status))
db.commit()
db.close()

c = TestClient(app)


def auth(name):
    r = c.post("/auth/login", data={"username": f"{name}@tes.com", "password": "password123"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


admin, user, lain = auth("admin"), auth("user"), auth("lain")


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


def terbit(app_id, header=admin):
    return c.post("/wallet/cards", json={"application_id": app_id, "card_name": "Gold"},
                  headers=header)


r = cek("wallet kosong", c.get("/wallet", headers=user), 200)
assert r["has_cards"] is False and r["empty_slots"] == 3
cek("user tidak boleh terbitkan", terbit("L0001", user), 403)
cek("tolak pengajuan rejected", terbit("L0002"), 400)
card = cek("terbitkan kartu", terbit("L0001"), 201)
cek("tolak kartu dobel", terbit("L0001"), 409)
cek("kartu ke-2", terbit("L0003"), 201)
cek("kartu ke-3", terbit("L0004"), 201)
cek("slot penuh", terbit("L0005"), 409)
r = cek("wallet isi 3", c.get("/wallet", headers=user), 200)
assert len(r["cards"]) == 3 and r["empty_slots"] == 0
url = f"/wallet/cards/{card['card_id']}"
cek("detail kartu", c.get(url, headers=user), 200)
cek("user lain tidak bisa lihat", c.get(url, headers=lain), 404)
cek("user blokir", c.patch(url + "/status", json={"status": "blocked"}, headers=user), 200)
cek("user tidak bisa aktifkan", c.patch(url + "/status", json={"status": "active"}, headers=user), 403)
cek("admin aktifkan", c.patch(url + "/status", json={"status": "active"}, headers=admin), 200)

print("\nSEMUA TES LOLOS")