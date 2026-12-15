"""Tes Profile & Account. Pakai SQLite sementara, Supabase tidak disentuh."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_profile.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from fastapi.testclient import TestClient

from main import app
from database import Base, engine, SessionLocal
from models import Role, Applicant

assert engine.url.get_backend_name() == "sqlite", "Tes hanya boleh di SQLite"
Base.metadata.drop_all(engine)
Base.metadata.create_all(engine)
db = SessionLocal()
db.add(Role(role_id="P0001", role_name="user"))
db.commit()

c = TestClient(app)
c.post("/auth/register", json={"full_name": "Tes", "email": "a@tes.com", "password": "password123"})


def login(pw):
    return c.post("/auth/login", data={"username": "a@tes.com", "password": pw})


def auth(pw):
    return {"Authorization": f"Bearer {login(pw).json()['access_token']}"}


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


h, h2 = auth("password123"), auth("password123")
cek("lihat profil", c.get("/profile", headers=h), 200)
cek("ubah nama & telepon", c.patch("/profile", json={"full_name": "Baru", "phone_number": "081234567890"}, headers=h), 200)
cek("pekerjaan butuh data customer", c.patch("/profile", json={"job_type": "A173"}, headers=h), 400)
db.add(Applicant(applicant_id="A0001", user_id="U0001", age=25))
db.commit()
r = cek("ubah pekerjaan", c.patch("/profile", json={"job_type": "A173", "monthly_income": 7000000}, headers=h), 200)
assert r["monthly_income"] == 7000000
cek("telepon salah", c.patch("/profile", json={"phone_number": "abc"}, headers=h), 400)
body = {"current_password": "password123", "new_password": "passwordBaru1", "confirm_password": "passwordBaru1"}
cek("password lama salah", c.put("/profile/password", json={**body, "current_password": "x"}, headers=h), 400)
cek("ganti password", c.put("/profile/password", json=body, headers=h), 200)
cek("token lama ditolak", c.get("/profile", headers=h), 401)
cek("sesi lain ditolak", c.get("/profile", headers=h2), 401)
cek("password lama tidak bisa login", login("password123"), 401)
cek("login password baru", c.get("/profile", headers=auth("passwordBaru1")), 200)
print("\nSEMUA TES LOLOS")