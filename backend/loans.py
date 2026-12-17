from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles, get_current_user
from ml import predict_risk, decide_status, MODEL_VERSION
from models import (Applicant, Employment, FinancialProfile, LoanApplication,
                    RiskPrediction, LoanReview, CreditCard)
from utils import generate_id

router = APIRouter(prefix="/loans", tags=["Loans"])

PERSONAL = ["age", "marital_status", "num_dependents", "housing_status",
            "property_ownership", "has_registered_phone", "is_foreign_worker"]
JOB = ["job_type", "employment_duration"]
FIN = ["checking_account_status", "savings_amount", "credit_history",
       "num_existing_credits", "other_installment_plans"]

class LoanIn(BaseModel):
    age: int = Field(ge=18, le=100)
    marital_status: str
    num_dependents: int = Field(0, ge=0, le=20)
    housing_status: str
    property_ownership: str
    has_registered_phone: bool = False
    is_foreign_worker: bool = False
    job_type: str
    employment_duration: str
    checking_account_status: str
    savings_amount: str
    credit_history: str
    num_existing_credits: int = Field(0, ge=0, le=100)
    other_installment_plans: str
    loan_amount: float = Field(gt=0, le=9_999_999_999)  # dalam Rupiah
    duration_months: int = Field(gt=0, le=360)
    purpose: str
    installment_rate: int = Field(ge=1, le=4)  # skala 1-4 seperti data latih model
    guarantor: str
    card_name: str | None = Field(None, max_length=50)

class LimitIncreaseIn(LoanIn):
    card_id: str                              # loan_amount = limit baru yang diminta

class DecisionIn(BaseModel):
    decision: Literal["approved", "rejected"]
    notes: str | None = None

def serialize(l: LoanApplication):
    a = l.applicant
    pred = l.predictions[0] if l.predictions else None
    return {
        "application_id": l.application_id,
        "status": l.status,
        "application_type": l.application_type,
        "target_card_id": l.target_card_id,
        "card_name": l.card_name,
        "created_at": l.created_at.isoformat() if l.created_at else None,
        "loan_amount": float(l.loan_amount),
        "duration_months": l.duration_months,
        "purpose": l.purpose,
        "installment_rate": l.installment_rate,
        "applicant": {
            "age": a.age,
            "marital_status": a.marital_status,
            "job_type": a.employment.job_type if a.employment else None,
            "credit_history": a.financial.credit_history if a.financial else None,
        },
        "risk_score": float(pred.risk_score) if pred else None,
        "risk_label": pred.risk_label if pred else None,
        "review": {"decision": l.review.decision, "notes": l.review.notes} if l.review else None,
    }

def _dt(v):
    return v.isoformat() if v else None

def serialize_detail(l: LoanApplication):
    a, job, fin, rv = l.applicant, l.applicant.employment, l.applicant.financial, l.review
    preds = sorted(l.predictions, key=lambda p: (p.created_at is None, p.created_at), reverse=True)
    return {
        "application_id": l.application_id,
        "status": l.status,
        "application_type": l.application_type,
        "target_card_id": l.target_card_id,
        "card_name": l.card_name,
        "created_at": _dt(l.created_at),
        "loan": {
            "loan_amount": float(l.loan_amount),
            "duration_months": l.duration_months,
            "purpose": l.purpose,
            "installment_rate": l.installment_rate,
            "guarantor": l.guarantor,
        },
        "applicant": {
            "applicant_id": a.applicant_id,
            "user_id": a.user_id,
            **{f: getattr(a, f) for f in PERSONAL},
        },
        "employment": {f: getattr(job, f) for f in JOB} if job else None,
        "financial": {f: getattr(fin, f) for f in FIN} if fin else None,
        "risk_score": float(preds[0].risk_score) if preds else None,
        "risk_label": preds[0].risk_label if preds else None,
        "predictions": [{
            "prediction_id": p.prediction_id,
            "risk_score": float(p.risk_score),
            "risk_label": p.risk_label,
            "model_version": p.model_version,
            "created_at": _dt(p.created_at),
        } for p in preds],
        "review": {
            "review_id": rv.review_id,
            "analyst_id": rv.analyst_id,
            "decision": rv.decision,
            "notes": rv.notes,
            "decided_at": _dt(rv.decided_at),
        } if rv else None,
    }

# ---------- USER: ajukan pinjaman ----------
def apply_limit(db: Session, loan: LoanApplication):
    if loan.status == "approved" and loan.application_type == "limit_increase":
        db.get(CreditCard, loan.target_card_id).credit_limit = loan.loan_amount

def process_application(db: Session, user, d: dict, application_type="new_card", card_id=None):
    # Prediksi dulu: input kategorikal yang tidak valid ditolak sebelum ada data tersimpan.
    try:
        score = predict_risk(d)
    except ValueError as e:
        raise HTTPException(422, str(e))

    applicant = db.query(Applicant).filter(Applicant.user_id == user.user_id).first()
    if not applicant:
        applicant = Applicant(applicant_id=generate_id(db, Applicant.applicant_id, "A"),
                              user_id=user.user_id)
        db.add(applicant)
    for f in PERSONAL:
        setattr(applicant, f, d[f])
    db.flush()

    job = applicant.employment
    if not job:
        job = Employment(employment_id=generate_id(db, Employment.employment_id, "E"),
                         applicant_id=applicant.applicant_id)
        db.add(job)
    for f in JOB:
        setattr(job, f, d[f])

    fin = applicant.financial
    if not fin:
        fin = FinancialProfile(financial_id=generate_id(db, FinancialProfile.financial_id, "F"),
                               applicant_id=applicant.applicant_id)
        db.add(fin)
    for f in FIN:
        setattr(fin, f, d[f])
    db.flush()

    loan = LoanApplication(
        application_id=generate_id(db, LoanApplication.application_id, "L"),
        applicant_id=applicant.applicant_id,
        loan_amount=d["loan_amount"], duration_months=d["duration_months"],
        purpose=d["purpose"], installment_rate=d["installment_rate"],
        guarantor=d["guarantor"], status="submitted",
        application_type=application_type, target_card_id=card_id,
        card_name=d.get("card_name"))
    db.add(loan)
    db.flush()

    loan.status = decide_status(score)
    db.add(RiskPrediction(
        prediction_id=generate_id(db, RiskPrediction.prediction_id, "R"),
        application_id=loan.application_id,
        risk_label="bad" if score >= 0.5 else "good",
        risk_score=score, model_version=MODEL_VERSION))
    apply_limit(db, loan)
    db.commit()

    return {"application_id": loan.application_id, "status": loan.status,
            "risk_score": score}

# ---------- USER: ajukan kartu kredit / pinjaman baru ----------
@router.post("", status_code=201)
def submit_loan(data: LoanIn, db: Session = Depends(get_db),
                user=Depends(require_roles("user"))):
    return process_application(db, user, data.model_dump())

# ---------- USER: ajukan kenaikan limit ----------
@router.post("/limit-increase", status_code=201)
def submit_limit_increase(data: LimitIncreaseIn, db: Session = Depends(get_db),
                          user=Depends(require_roles("user"))):
    card = db.get(CreditCard, data.card_id)
    owner = db.get(Applicant, card.applicant_id) if card else None
    if not owner or owner.user_id != user.user_id:
        raise HTTPException(404, "Kartu tidak ditemukan")
    if card.status != "active":
        raise HTTPException(400, "Kartu sedang diblokir")
    if data.loan_amount <= float(card.credit_limit):
        raise HTTPException(400, "Limit baru harus lebih besar dari limit sekarang")
    if db.query(LoanApplication).filter(LoanApplication.target_card_id == card.card_id,
                                        LoanApplication.status == "pending_review").first():
        raise HTTPException(409, "Masih ada pengajuan kenaikan limit yang sedang direview")
    d = data.model_dump(exclude={"card_id"})
    if not d.get("card_name"):
        d["card_name"] = card.card_name
    return process_application(db, user, d, "limit_increase", card.card_id)

# ---------- USER: lihat pengajuan sendiri ----------
@router.get("/my")
def my_loans(status: str | None = None, db: Session = Depends(get_db),
             user=Depends(require_roles("user"))):
    applicant = db.query(Applicant).filter(Applicant.user_id == user.user_id).first()
    if not applicant:
        return []
    return [serialize(l) for l in applicant.loans if not status or l.status == status]

# ---------- CREDIT ANALYST + ADMIN: antrean kasus 50:50 ----------
@router.get("/review-queue")
def review_queue(db: Session = Depends(get_db),
                 user=Depends(require_roles("credit_analyst", "admin"))):
    loans = db.query(LoanApplication).filter(LoanApplication.status == "pending_review").all()
    return [serialize(l) for l in loans]

# ---------- ADMIN: semua pengajuan ----------
@router.get("")
def all_loans(status: str | None = None, db: Session = Depends(get_db),
              user=Depends(require_roles("admin"))):
    q = db.query(LoanApplication)
    if status:
        q = q.filter(LoanApplication.status == status)
    return [serialize(l) for l in q.all()]

# ---------- SEMUA ROLE: detail 1 pengajuan ----------
# Didefinisikan setelah /my dan /review-queue agar path statis tidak tertangkap di sini.
@router.get("/{application_id}")
def loan_detail(application_id: str, db: Session = Depends(get_db),
                user=Depends(get_current_user)):
    loan = db.get(LoanApplication, application_id)
    role = user.role.role_name
    if role == "user":
        # 404 juga untuk milik orang lain, supaya ID pengajuan lain tidak bisa ditebak.
        if not loan or loan.applicant.user_id != user.user_id:
            raise HTTPException(404, "Pengajuan tidak ditemukan")
    elif role in ("credit_analyst", "admin"):
        if not loan:
            raise HTTPException(404, "Pengajuan tidak ditemukan")
    else:
        raise HTTPException(403, "Peran kamu tidak punya akses ke fitur ini")
    return serialize_detail(loan)

# ---------- CREDIT ANALYST: putuskan kasus 50:50 ----------
@router.post("/{application_id}/decision")
def decide(application_id: str, data: DecisionIn, db: Session = Depends(get_db),
           analyst=Depends(require_roles("credit_analyst"))):
    loan = db.get(LoanApplication, application_id)
    if not loan:
        raise HTTPException(404, "Pengajuan tidak ditemukan")
    if loan.status != "pending_review":
        raise HTTPException(400, "Pengajuan ini tidak butuh review atau sudah diputuskan")

    db.add(LoanReview(
        review_id=generate_id(db, LoanReview.review_id, "D"),
        application_id=loan.application_id,
        analyst_id=analyst.user_id,
        decision=data.decision, notes=data.notes))
    loan.status = data.decision
    apply_limit(db, loan)
    db.commit()
    return {"application_id": loan.application_id, "status": loan.status}