import re

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import or_
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import (Applicant, Employment, FinancialProfile, User,
                    CreditCard, Transaction)
from utils import generate_id

router = APIRouter(prefix="/customers", tags=["Customers"])

PERSONAL = ["age", "marital_status", "num_dependents", "housing_status",
            "property_ownership", "has_registered_phone", "is_foreign_worker"]
JOB = ["job_type", "employment_duration", "monthly_income"]
FIN = ["checking_account_status", "savings_amount", "credit_history",
       "num_existing_credits", "other_installment_plans"]

any_role = require_roles("user", "admin", "credit_analyst")


# ---------- Validasi input ----------
class CustomerFields(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    full_name: str | None = Field(None, min_length=1, max_length=100)
    phone_number: str | None = Field(None, max_length=20)
    age: int | None = Field(None, ge=18, le=100)
    marital_status: str | None = Field(None, min_length=1, max_length=30)
    num_dependents: int | None = Field(None, ge=0, le=20)
    housing_status: str | None = Field(None, min_length=1, max_length=20)
    property_ownership: str | None = Field(None, min_length=1, max_length=50)
    has_registered_phone: bool | None = None
    is_foreign_worker: bool | None = None
    job_type: str | None = Field(None, min_length=1, max_length=50)
    employment_duration: str | None = Field(None, min_length=1, max_length=30)
    monthly_income: float | None = Field(None, ge=0, le=9_999_999_999)
    checking_account_status: str | None = Field(None, min_length=1, max_length=30)
    savings_amount: str | None = Field(None, min_length=1, max_length=30)
    credit_history: str | None = Field(None, min_length=1, max_length=50)
    num_existing_credits: int | None = Field(None, ge=0, le=100)
    other_installment_plans: str | None = Field(None, min_length=1, max_length=30)


class CustomerCreate(CustomerFields):
    user_id: str | None = None   # wajib diisi kalau yang menambah admin
    age: int = Field(ge=18, le=100)


# ---------- Helper ----------
def get_customer(db: Session, customer_id: str, user: User) -> Applicant:
    a = db.get(Applicant, customer_id)
    # Customer lain juga dijawab 404 supaya ID tidak bisa ditebak.
    if not a or (user.role.role_name == "user" and a.user_id != user.user_id):
        raise HTTPException(404, "Customer tidak ditemukan")
    return a


def save_fields(db: Session, a: Applicant, d: dict):
    phone = d.get("phone_number")
    if phone and not re.fullmatch(r"\+?[0-9\s\-]{8,20}", phone):
        raise HTTPException(400, "Format nomor telepon tidak valid")

    account = db.get(User, a.user_id) if a.user_id else None
    for f in ("full_name", "phone_number"):
        if account and f in d:
            setattr(account, f, d[f])

    for f in PERSONAL:
        if f in d:
            setattr(a, f, d[f])
    db.flush()

    for model, rel, id_name, prefix, fields in (
        (Employment, "employment", "employment_id", "E", JOB),
        (FinancialProfile, "financial", "financial_id", "F", FIN),
    ):
        values = {f: d[f] for f in fields if f in d}
        if not values:
            continue
        row = getattr(a, rel)
        if not row:
            new_id = generate_id(db, getattr(model, id_name), prefix)
            row = model(**{id_name: new_id}, applicant=a)
            db.add(row)
        for f, v in values.items():
            setattr(row, f, v)


def summary(a: Applicant, u: User | None):
    return {
        "customer_id": a.applicant_id,
        "user_id": a.user_id,
        "full_name": u.full_name if u else None,
        "email": u.email if u else None,
        "phone_number": u.phone_number if u else None,
    }


def detail(db: Session, a: Applicant):
    job, fin = a.employment, a.financial
    income = job.monthly_income if job else None
    return {
        **summary(a, db.get(User, a.user_id) if a.user_id else None),
        "identity": {f: getattr(a, f) for f in PERSONAL},
        "employment": {
            "job_type": job.job_type,
            "employment_duration": job.employment_duration,
            "monthly_income": float(income) if income is not None else None,
        } if job else None,
        "financial": {f: getattr(fin, f) for f in FIN} if fin else None,
    }


# ---------- Daftar + pencarian ----------
@router.get("")
def list_customers(search: str | None = None,
                   page: int = Query(1, ge=1), limit: int = Query(10, ge=1, le=100),
                   db: Session = Depends(get_db),
                   user: User = Depends(require_roles("admin", "credit_analyst"))):
    q = db.query(Applicant, User).outerjoin(User, Applicant.user_id == User.user_id)
    if search and search.strip():
        s = search.strip()
        q = q.filter(or_(*[c.icontains(s, autoescape=True) for c in
                           (Applicant.applicant_id, User.full_name,
                            User.email, User.phone_number)]))
    total = q.count()
    rows = q.order_by(Applicant.applicant_id).offset((page - 1) * limit).limit(limit).all()
    return {"total": total, "page": page, "limit": limit,
            "data": [summary(a, u) for a, u in rows]}


# ---------- Profil sendiri (harus di atas /{customer_id}) ----------
@router.get("/me")
def my_profile(db: Session = Depends(get_db), user: User = Depends(require_roles("user"))):
    a = db.query(Applicant).filter(Applicant.user_id == user.user_id).first()
    if not a:
        raise HTTPException(404, "Profil customer belum dibuat")
    return detail(db, a)


# ---------- Tambah ----------
@router.post("", status_code=201)
def create_customer(data: CustomerCreate, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("user", "admin"))):
    d = data.model_dump(exclude_unset=True, exclude_none=True)
    target_id = d.pop("user_id", None)
    if user.role.role_name == "user":
        target_id = user.user_id
    if not target_id:
        raise HTTPException(400, "user_id wajib diisi")

    account = db.get(User, target_id)
    if not account or account.role.role_name != "user":
        raise HTTPException(404, "Akun user tidak ditemukan")
    if db.query(Applicant).filter(Applicant.user_id == target_id).first():
        raise HTTPException(409, "Akun ini sudah punya data customer")

    a = Applicant(applicant_id=generate_id(db, Applicant.applicant_id, "A"),
                  user_id=target_id, age=d["age"])
    db.add(a)
    save_fields(db, a, d)
    db.commit()
    return detail(db, a)


# ---------- Detail ----------
@router.get("/{customer_id}")
def customer_detail(customer_id: str, db: Session = Depends(get_db),
                    user: User = Depends(any_role)):
    return detail(db, get_customer(db, customer_id, user))


# ---------- Ubah (kirim field yang mau diubah saja) ----------
@router.patch("/{customer_id}")
def update_customer(customer_id: str, data: CustomerFields, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("user", "admin"))):
    a = get_customer(db, customer_id, user)
    d = data.model_dump(exclude_unset=True, exclude_none=True)
    if not d:
        raise HTTPException(400, "Tidak ada data yang diubah")
    save_fields(db, a, d)
    db.commit()
    return detail(db, a)


# ---------- Hapus (akun login tetap ada) ----------
@router.delete("/{customer_id}")
def delete_customer(customer_id: str, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("admin"))):
    a = get_customer(db, customer_id, user)
    has_card = db.query(CreditCard).filter(CreditCard.applicant_id == a.applicant_id).first()
    if a.loans or has_card:
        raise HTTPException(409, "Customer punya riwayat pengajuan/kartu, tidak bisa dihapus")
    for row in (a.employment, a.financial):
        if row:
            db.delete(row)
    db.flush()
    db.delete(a)
    db.commit()
    return {"message": "Customer dihapus"}


# ---------- Relasi: pengajuan, kartu, transaksi ----------
@router.get("/{customer_id}/applications")
def customer_applications(customer_id: str, db: Session = Depends(get_db),
                          user: User = Depends(any_role)):
    a = get_customer(db, customer_id, user)
    return [{"application_id": l.application_id, "status": l.status,
             "loan_amount": float(l.loan_amount), "duration_months": l.duration_months,
             "purpose": l.purpose, "created_at": l.created_at} for l in a.loans]


@router.get("/{customer_id}/cards")
def customer_cards(customer_id: str, db: Session = Depends(get_db),
                   user: User = Depends(any_role)):
    a = get_customer(db, customer_id, user)
    cards = db.query(CreditCard).filter(CreditCard.applicant_id == a.applicant_id).all()
    return [{"card_id": c.card_id, "card_last4": c.card_last4,
             "credit_limit": float(c.credit_limit), "status": c.status} for c in cards]


@router.get("/{customer_id}/transactions")
def customer_transactions(customer_id: str, db: Session = Depends(get_db),
                          user: User = Depends(any_role)):
    a = get_customer(db, customer_id, user)
    rows = (db.query(Transaction)
            .join(CreditCard, Transaction.card_id == CreditCard.card_id)
            .filter(CreditCard.applicant_id == a.applicant_id)
            .order_by(Transaction.created_at.desc()).all())
    return [{"transaction_id": t.transaction_id, "card_id": t.card_id,
             "amount": float(t.amount), "merchant": t.merchant,
             "created_at": t.created_at} for t in rows]