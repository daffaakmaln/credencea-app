from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import Applicant, CreditCard, Payment, User
from utils import generate_id
from wallet import min_payment, parse_month, used_limit, user_cards

router = APIRouter(prefix="/payments", tags=["Payments"])


class PayIn(BaseModel):
    payment_id: str


def event(c: CreditCard, due: date, amount, status: str, payment_id):
    if status == "unpaid" and due < date.today():
        status = "overdue"
    return {"payment_id": payment_id, "card_id": c.card_id, "card_name": c.card_name,
            "due_date": due.isoformat(), "min_payment": int(amount), "status": status}


# ---------- Kalender jatuh tempo ----------
@router.get("/schedule")
def schedule(month: str | None = None, db: Session = Depends(get_db),
             user: User = Depends(require_roles("user"))):
    start, _ = parse_month(month)
    current = date.today().replace(day=1)
    events = []
    for c in user_cards(db, user):
        if c.status != "active":
            continue
        due = date(start.year, start.month, c.due_day or 1)
        bill = db.query(Payment).filter(Payment.card_id == c.card_id,
                                        Payment.due_date == due).first()
        if bill:
            events.append(event(c, due, bill.amount, bill.status, bill.payment_id))
            continue
        amount = min_payment(c, used_limit(db, c.card_id))
        if amount <= 0:
            continue
        if start > current:   # bulan depan: perkiraan saja, belum disimpan
            events.append(event(c, due, amount, "unpaid", None))
            continue
        bill = Payment(payment_id=generate_id(db, Payment.payment_id, "P"),
                       card_id=c.card_id, amount=amount, due_date=due, status="unpaid")
        db.add(bill)
        db.flush()
        events.append(event(c, due, amount, "unpaid", bill.payment_id))
    db.commit()
    return {"month": f"{start.year}-{start.month:02d}", "events": events}


# ---------- Bayar tagihan ----------
@router.post("")
def pay_bill(data: PayIn, db: Session = Depends(get_db),
             user: User = Depends(require_roles("user"))):
    bill = db.get(Payment, data.payment_id)
    card = db.get(CreditCard, bill.card_id) if bill else None
    if not card or db.get(Applicant, card.applicant_id).user_id != user.user_id:
        raise HTTPException(404, "Tagihan tidak ditemukan")
    if bill.status == "paid":
        raise HTTPException(400, "Tagihan sudah dibayar")
    bill.status = "paid"
    bill.paid_at = datetime.now(timezone.utc).replace(tzinfo=None)
    db.commit()
    return {"payment_id": bill.payment_id, "card_id": bill.card_id,
            "amount": float(bill.amount), "status": bill.status,
            "paid_at": bill.paid_at.isoformat()}