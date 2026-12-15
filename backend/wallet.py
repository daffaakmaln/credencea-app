import secrets
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import Applicant, CreditCard, LoanApplication, User
from utils import generate_id

router = APIRouter(prefix="/wallet", tags=["MagCase Wallet"])

MAX_SLOTS = 3   # konsep 3-Level Stack


class IssueCardIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    application_id: str
    card_name: str = Field(min_length=1, max_length=50)


class StatusIn(BaseModel):
    status: Literal["active", "blocked"]


def serialize_card(db: Session, c: CreditCard):
    applicant = db.get(Applicant, c.applicant_id)
    owner = db.get(User, applicant.user_id) if applicant.user_id else None
    return {
        "card_id": c.card_id,
        "card_name": c.card_name,
        "holder_name": owner.full_name if owner else None,
        "masked_number": f"**** **** **** {c.card_last4}",
        "credit_limit": float(c.credit_limit),
        "status": c.status,
        "application_id": c.application_id,
    }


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
    cards = (db.query(CreditCard)
             .join(Applicant, CreditCard.applicant_id == Applicant.applicant_id)
             .filter(Applicant.user_id == user.user_id)
             .order_by(CreditCard.card_id).all())
    return {
        "has_cards": bool(cards),
        "max_slots": MAX_SLOTS,
        "empty_slots": max(MAX_SLOTS - len(cards), 0),
        "cards": [serialize_card(db, c) for c in cards],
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

    card = CreditCard(
        card_id=generate_id(db, CreditCard.card_id, "K"),
        applicant_id=loan.applicant_id,
        application_id=loan.application_id,
        card_name=data.card_name,
        card_last4=f"{secrets.randbelow(10000):04d}",
        credit_limit=loan.loan_amount,
        status="active")
    db.add(card)
    db.commit()
    return serialize_card(db, card)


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