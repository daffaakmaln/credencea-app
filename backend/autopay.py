from datetime import date, timedelta
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import AutopayRule, CreditCard, DebitCard, User
from utils import generate_id
from wallet import find_card, min_payment, used_limit, user_cards

debit_router = APIRouter(prefix="/debit-cards", tags=["Debit Cards"])
autopay_router = APIRouter(prefix="/autopay", tags=["Auto-Pay"])


class DebitCardIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    bank_name: str = Field(min_length=1, max_length=50)
    card_last4: str = Field(pattern=r"^\d{4}$")
    balance: float = Field(0, ge=0, le=9_999_999_999)


class AutopayRuleIn(BaseModel):
    is_enabled: bool | None = None
    debit_card_id: str | None = None
    payment_type: Literal["full", "minimum"] | None = None
    days_before_due: int | None = Field(None, ge=0, le=28)


def debit_label(dc: DebitCard | None) -> str | None:
    return f"{dc.bank_name} Debit {dc.card_last4} ****" if dc else None


def serialize_debit(dc: DebitCard) -> dict:
    return {
        "debit_card_id": dc.debit_card_id,
        "bank_name": dc.bank_name,
        "card_last4": dc.card_last4,
        "label": debit_label(dc),
        "balance": float(dc.balance),
    }


def next_debit_date(due_day: int, days_before_due: int, today: date | None = None) -> date:
    today = today or date.today()
    y, m = today.year, today.month
    day = max(1, min(28, due_day or 1))
    while True:
        debit_dt = date(y, m, day) - timedelta(days=days_before_due)
        if debit_dt >= today:
            return debit_dt
        y, m = y + (m == 12), m % 12 + 1


def serialize_rule(db: Session, card: CreditCard, rule: AutopayRule | None) -> dict:
    is_enabled = bool(rule.is_enabled) if rule else False
    payment_type = rule.payment_type if rule else "full"
    days_before_due = rule.days_before_due if rule is not None else 3
    dc = db.get(DebitCard, rule.debit_card_id) if (rule and rule.debit_card_id) else None

    used = used_limit(db, card.card_id)
    estimated = float(min_payment(card, used)) if payment_type == "minimum" else used

    return {
        "card_id": card.card_id,
        "card_name": card.card_name,
        "is_enabled": is_enabled,
        "debit_card_id": dc.debit_card_id if dc else None,
        "debit_label": debit_label(dc),
        "payment_type": payment_type,
        "days_before_due": days_before_due,
        "next_debit_date": next_debit_date(card.due_day or 1, days_before_due).isoformat(),
        "estimated_amount": estimated,
    }


# ---------- Sumber dana kartu debit ----------
@debit_router.get("")
def list_debit_cards(db: Session = Depends(get_db),
                     user: User = Depends(require_roles("user"))):
    cards = (db.query(DebitCard)
             .filter(DebitCard.user_id == user.user_id)
             .order_by(DebitCard.debit_card_id).all())
    return [serialize_debit(d) for d in cards]


@debit_router.post("", status_code=201)
def add_debit_card(data: DebitCardIn, db: Session = Depends(get_db),
                   user: User = Depends(require_roles("user"))):
    dc = DebitCard(
        debit_card_id=generate_id(db, DebitCard.debit_card_id, "D"),
        user_id=user.user_id,
        bank_name=data.bank_name,
        card_last4=data.card_last4,
        balance=data.balance,
    )
    db.add(dc)
    db.commit()
    return serialize_debit(dc)


# ---------- Ringkasan & aturan auto-pay ----------
@autopay_router.get("")
def get_autopay(db: Session = Depends(get_db),
                user: User = Depends(require_roles("user"))):
    cards = user_cards(db, user)
    card_ids = [c.card_id for c in cards]
    rule_map = {}
    if card_ids:
        existing = db.query(AutopayRule).filter(AutopayRule.card_id.in_(card_ids)).all()
        rule_map = {r.card_id: r for r in existing}

    rules = [serialize_rule(db, c, rule_map.get(c.card_id)) for c in cards]
    next_total_debit = sum(r["estimated_amount"] for r in rules if r["is_enabled"])

    debit_cards = db.query(DebitCard).filter(DebitCard.user_id == user.user_id).all()
    total_debit_balance = sum(float(d.balance) for d in debit_cards)

    return {
        "next_total_debit": next_total_debit,
        "total_debit_balance": total_debit_balance,
        "is_balance_sufficient": total_debit_balance >= next_total_debit,
        "rules": rules,
    }


@autopay_router.put("/rules/{card_id}")
def upsert_autopay_rule(card_id: str, data: AutopayRuleIn,
                        db: Session = Depends(get_db),
                        user: User = Depends(require_roles("user"))):
    card = find_card(db, card_id, user)
    payload = data.model_dump(exclude_unset=True)
    rule = db.query(AutopayRule).filter(AutopayRule.card_id == card.card_id).first()

    new_enabled = (payload["is_enabled"]
                   if "is_enabled" in payload and payload["is_enabled"] is not None
                   else (rule.is_enabled if rule else False))
    new_debit_id = (payload["debit_card_id"]
                    if "debit_card_id" in payload
                    else (rule.debit_card_id if rule else None))
    new_payment_type = (payload["payment_type"]
                        if "payment_type" in payload and payload["payment_type"] is not None
                        else (rule.payment_type if rule else "full"))
    new_days = (payload["days_before_due"]
                if "days_before_due" in payload and payload["days_before_due"] is not None
                else (rule.days_before_due if rule is not None else 3))

    if new_debit_id is not None:
        dc = db.get(DebitCard, new_debit_id)
        if not dc or dc.user_id != user.user_id:
            raise HTTPException(404, "Kartu debit tidak ditemukan")

    if new_enabled:
        if card.status != "active":
            raise HTTPException(400, "Tidak bisa mengaktifkan auto-pay pada kartu yang diblokir")
        if not new_debit_id:
            raise HTTPException(400, "Pilih kartu debit sumber dana terlebih dahulu")

    if not rule:
        rule = AutopayRule(
            rule_id=generate_id(db, AutopayRule.rule_id, "R"),
            card_id=card.card_id,
        )
        db.add(rule)

    rule.is_enabled = new_enabled
    rule.debit_card_id = new_debit_id
    rule.payment_type = new_payment_type
    rule.days_before_due = new_days
    db.commit()
    return serialize_rule(db, card, rule)
