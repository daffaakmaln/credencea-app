import re
import secrets
from datetime import date, datetime
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import (Applicant, CreditCard, LoanApplication, Payment, Transaction, User)
from utils import generate_id

router = APIRouter(prefix="/wallet", tags=["MagCase Wallet"])

MAX_SLOTS = 3   # konsep 3-Level Stack


class IssueCardIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    application_id: str
    bank_name: str | None = Field(None, max_length=50)
    card_name: str = Field(min_length=1, max_length=50)
    due_day: int = Field(1, ge=1, le=28)


class StatusIn(BaseModel):
    status: Literal["active", "blocked"]


class TransactionIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    amount: float = Field(gt=0, le=9_999_999_999)
    merchant: str | None = Field(None, max_length=100)


# ---------- Helper hitungan ----------
def parse_month(month: str | None):
    """Kembalikan (awal bulan, awal bulan berikutnya). Default: bulan ini."""
    if not month:
        t = date.today()
        month = f"{t.year}-{t.month:02d}"
    if not re.fullmatch(r"\d{4}-(0[1-9]|1[0-2])", month):
        raise HTTPException(400, "Format bulan harus YYYY-MM")
    y, m = int(month[:4]), int(month[5:])
    return date(y, m, 1), date(y + (m == 12), m % 12 + 1, 1)


def used_limit(db: Session, card_id: str) -> float:
    spent = db.query(func.coalesce(func.sum(Transaction.amount), 0)) \
        .filter(Transaction.card_id == card_id).scalar()
    paid = db.query(func.coalesce(func.sum(Payment.amount), 0)) \
        .filter(Payment.card_id == card_id, Payment.status == "paid").scalar()
    return max(float(spent) - float(paid), 0.0)


def min_payment(card: CreditCard, used: float) -> int:
    rate = float(card.min_payment_rate) if card.min_payment_rate is not None else 0.10
    return round(used * rate)


def serialize_card(db: Session, c: CreditCard):
    applicant = db.get(Applicant, c.applicant_id)
    owner = db.get(User, applicant.user_id) if applicant.user_id else None
    used = used_limit(db, c.card_id)
    limit = float(c.credit_limit)
    return {
        "card_id": c.card_id,
        "bank_name": c.bank_name,
        "card_name": c.card_name,
        "holder_name": owner.full_name if owner else None,
        "masked_number": f"**** **** **** {c.card_last4}",
        "expiry_date": c.expiry_date,
        "credit_limit": limit,
        "used_limit": used,
        "available_limit": max(limit - used, 0.0),
        "min_payment": min_payment(c, used),
        "due_day": c.due_day or 1,
        "status": c.status,
        "application_id": c.application_id,
    }


def user_cards(db: Session, user: User):
    return (db.query(CreditCard)
            .join(Applicant, CreditCard.applicant_id == Applicant.applicant_id)
            .filter(Applicant.user_id == user.user_id)
            .order_by(CreditCard.card_id).all())


def find_card(db: Session, card_id: str, user: User) -> CreditCard:
    card = db.get(CreditCard, card_id)
    if card and user.role.role_name == "user":
        if db.get(Applicant, card.applicant_id).user_id != user.user_id:
            card = None
    if not card:
        raise HTTPException(404, "Kartu tidak ditemukan")
    return card


# ---------- Tampilan utama wallet ----------
@router.get("")
def my_wallet(db: Session = Depends(get_db), user: User = Depends(require_roles("user"))):
    cards = [serialize_card(db, c) for c in user_cards(db, user)]
    total_limit = sum(c["credit_limit"] for c in cards)
    total_used = sum(c["used_limit"] for c in cards)
    return {
        "has_cards": bool(cards),
        "max_slots": MAX_SLOTS,
        "empty_slots": max(MAX_SLOTS - len(cards), 0),
        "totals": {
            "total_limit": total_limit,
            "total_used": total_used,
            "total_available": max(total_limit - total_used, 0.0),
            "total_min_payment": sum(c["min_payment"] for c in cards),
        },
        "cards": cards,
    }


# ---------- Ringkasan bulanan ----------
@router.get("/summary")
def monthly_summary(month: str | None = None, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("user"))):
    start, end = parse_month(month)
    cards = user_cards(db, user)
    active = [c for c in cards if c.status == "active"]
    ids = [c.card_id for c in cards]

    usage = payment = 0.0
    if ids:
        usage = float(db.query(func.coalesce(func.sum(Transaction.amount), 0)).filter(
            Transaction.card_id.in_(ids), Transaction.created_at >= start,
            Transaction.created_at < end).scalar())
        payment = float(db.query(func.coalesce(func.sum(Payment.amount), 0)).filter(
            Payment.card_id.in_(ids), Payment.status == "paid",
            Payment.paid_at >= start, Payment.paid_at < end).scalar())
    total_limit = sum(float(c.credit_limit) for c in active)
    outstanding = sum(used_limit(db, c.card_id) for c in active)
    return {
        "month": f"{start.year}-{start.month:02d}",
        "active_cards_count": len(active),
        "total_usage": usage,
        "total_payment": payment,
        "total_limit": total_limit,
        "credit_ratio": round(outstanding / total_limit, 4) if total_limit else 0.0,
    }


# ---------- Admin menerbitkan kartu dari pengajuan yang disetujui ----------
@router.post("/cards", status_code=201)
def issue_card(data: IssueCardIn, db: Session = Depends(get_db),
               user: User = Depends(require_roles("admin"))):
    loan = db.get(LoanApplication, data.application_id)
    if not loan:
        raise HTTPException(404, "Pengajuan tidak ditemukan")
    if loan.status != "approved":
        raise HTTPException(400, "Pengajuan belum disetujui")
    if loan.application_type == "limit_increase":
        raise HTTPException(400, "Pengajuan kenaikan limit tidak menerbitkan kartu baru")
    if db.query(CreditCard).filter(CreditCard.application_id == loan.application_id).first():
        raise HTTPException(409, "Kartu untuk pengajuan ini sudah diterbitkan")
    total = db.query(CreditCard).filter(CreditCard.applicant_id == loan.applicant_id).count()
    if total >= MAX_SLOTS:
        raise HTTPException(409, "Slot kartu sudah penuh")

    today = date.today()
    card = CreditCard(
        card_id=generate_id(db, CreditCard.card_id, "K"),
        applicant_id=loan.applicant_id,
        application_id=loan.application_id,
        bank_name=data.bank_name,
        card_name=data.card_name,
        card_last4=f"{secrets.randbelow(10000):04d}",
        expiry_date=f"{today.month:02d}/{(today.year + 5) % 100:02d}",
        due_day=data.due_day,
        min_payment_rate=0.10,
        credit_limit=loan.loan_amount,
        status="active")
    db.add(card)
    db.commit()
    return serialize_card(db, card)


# ---------- Admin mencatat transaksi kartu (data awal/demo) ----------
@router.post("/cards/{card_id}/transactions", status_code=201)
def add_transaction(card_id: str, data: TransactionIn, db: Session = Depends(get_db),
                    user: User = Depends(require_roles("admin"))):
    card = find_card(db, card_id, user)
    if card.status != "active":
        raise HTTPException(400, "Kartu sedang diblokir")
    if used_limit(db, card.card_id) + data.amount > float(card.credit_limit):
        raise HTTPException(400, "Melebihi limit kartu")
    t = Transaction(transaction_id=generate_id(db, Transaction.transaction_id, "T"),
                    card_id=card.card_id, amount=data.amount, merchant=data.merchant)
    db.add(t)
    db.commit()
    return {"transaction_id": t.transaction_id, "card_id": card.card_id,
            "amount": data.amount, "merchant": data.merchant}


# ---------- Detail 1 kartu ----------
@router.get("/cards/{card_id}")
def card_detail(card_id: str, db: Session = Depends(get_db),
                user: User = Depends(require_roles("user", "admin", "credit_analyst"))):
    return serialize_card(db, find_card(db, card_id, user))


# ---------- Blokir / aktifkan ----------
@router.patch("/cards/{card_id}/status")
def set_status(card_id: str, data: StatusIn, db: Session = Depends(get_db),
               user: User = Depends(require_roles("user", "admin"))):
    card = find_card(db, card_id, user)
    if user.role.role_name == "user" and data.status != "blocked":
        raise HTTPException(403, "Hanya admin yang bisa mengaktifkan kembali kartu")
    card.status = data.status
    db.commit()
    return serialize_card(db, card)