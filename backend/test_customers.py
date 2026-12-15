"""Tes Customer Management. Pakai SQLite sementara, Supabase tidak disentuh."""
import os

os.environ["DATABASE_URL"] = "sqlite:///test_customers.db"
os.environ["SECRET_KEY"] = "kunci-khusus-testing-minimal-32-karakter"

from fastapi.testclient import TestClient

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
    db.add(User(user_id=f"U000{i}", full_name=f"Akun {name}", email=f"{name}@tes.com",
                password_hash=hash_password("password123"), role_id=f"P000{i}"))
db.commit()
db.close()

c = TestClient(app)


def auth(name):
    r = c.post("/auth/login", data={"username": f"{name}@tes.com", "password": "password123"})
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


admin, user, analyst = auth("admin"), auth("user"), auth("credit_analyst")


def cek(label, r, code):
    assert r.status_code == code, f"GAGAL {label}: {r.status_code} {r.text}"
    print("OK  ", label)
    return r.json()


new = {"user_id": "U0002", "age": 25, "job_type": "skilled", "monthly_income": 8000000}
cek("tolak umur di bawah 18", c.post("/customers", json={**new, "age": 10}, headers=admin), 422)
a = cek("tambah customer", c.post("/customers", json=new, headers=admin), 201)
url = f"/customers/{a['customer_id']}"
cek("tolak data dobel", c.post("/customers", json=new, headers=admin), 409)
r = cek("daftar + cari", c.get("/customers?search=akun user", headers=analyst), 200)
assert r["total"] == 1
cek("user tidak boleh lihat daftar", c.get("/customers", headers=user), 403)
cek("detail", c.get(url, headers=analyst), 200)
cek("profil sendiri", c.get("/customers/me", headers=user), 200)
r = cek("ubah data", c.patch(url, json={"age": 26, "savings_amount": "A61"}, headers=user), 200)
assert r["identity"]["age"] == 26 and r["employment"]["monthly_income"] == 8000000
cek("analyst tidak boleh ubah", c.patch(url, json={"age": 30}, headers=analyst), 403)
for sub in ("applications", "cards", "transactions"):
    cek(f"relasi {sub}", c.get(f"{url}/{sub}", headers=user), 200)
cek("user tidak boleh hapus", c.delete(url, headers=user), 403)
cek("admin hapus", c.delete(url, headers=admin), 200)
cek("sudah terhapus", c.get(url, headers=admin), 404)

print("\nSEMUA TES LOLOS")