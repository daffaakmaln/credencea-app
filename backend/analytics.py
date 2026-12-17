from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from ml import CATEGORY_MAP
from models import (Applicant, CreditCard, LoanApplication, Payment,
                    RiskPrediction, User)
from wallet import find_card, used_limit

router = APIRouter(prefix="/analytics", tags=["Analytics"])

STATUS_MAP = {
    "auto_approved": "approved",
    "auto_rejected": "rejected",
}

BANK_KEYWORDS = [
    ("bca", "Bank Central Asia"),
    ("mandiri", "Bank Mandiri"),
    ("bni", "Bank Negara Indonesia"),
    ("bri", "Bank Rakyat Indonesia"),
    ("cimb", "CIMB Niaga"),
    ("danamon", "Bank Danamon"),
    ("permata", "Bank Permata"),
    ("ocbc", "OCBC NISP"),
    ("mega", "Bank Mega"),
    ("dbs", "DBS Indonesia"),
    ("uob", "UOB Indonesia"),
    ("btpn", "Bank BTPN"),
    ("jenius", "Bank BTPN"),
    ("maybank", "Maybank Indonesia"),
    ("panin", "Bank Panin"),
    ("hsbc", "HSBC Indonesia"),
    ("citi", "Citibank"),
]

EMP_LABELS = {
    "A71": "Belum bekerja",
    "A72": "< 1 tahun",
    "A73": "1 - 4 tahun",
    "A74": "4 - 7 tahun",
    "A75": ">= 7 tahun",
}

SAVINGS_LABELS = {
    "A61": "< Rp 1 juta",
    "A62": "Rp 1 - 5 juta",
    "A63": "Rp 5 - 10 juta",
    "A64": ">= Rp 10 juta",
    "A65": "Belum tercatat",
}


def _normalize(field: str, value: str | None) -> str | None:
    if not value:
        return None
    _, aliases = CATEGORY_MAP[field]
    v = str(value).strip()
    upper = v.upper()
    if upper in {c.upper() for c in aliases.values()}:
        return upper
    return aliases.get(v.lower())


def _resolve_bank_name(card: CreditCard) -> str | None:
    if card.bank_name:
        return card.bank_name
    name = (card.card_name or "").lower()
    for kw, full_name in BANK_KEYWORDS:
        if kw in name:
            return full_name
    return None


def _latest_prediction(db: Session, card: CreditCard) -> RiskPrediction | None:
    if card.application_id:
        pred = (db.query(RiskPrediction)
                .filter(RiskPrediction.application_id == card.application_id)
                .order_by(RiskPrediction.created_at.desc(),
                          RiskPrediction.prediction_id.desc())
                .first())
        if pred:
            return pred
    return (db.query(RiskPrediction)
            .join(LoanApplication, RiskPrediction.application_id == LoanApplication.application_id)
            .filter(LoanApplication.applicant_id == card.applicant_id)
            .order_by(RiskPrediction.created_at.desc(),
                      RiskPrediction.prediction_id.desc())
            .first())


def _factor(ftype: str, title: str, actual: str, bank_standard: str) -> dict:
    return {
        "type": ftype,
        "title": title,
        "actual": actual,
        "bank_standard": bank_standard,
    }


def _build_summary(status: str, payment_ok: bool, util_pct: int,
                   supporting: list[dict], warnings: list[dict]) -> str:
    prefix = {
        "approved": "Pengajuan disetujui",
        "rejected": "Pengajuan ditolak",
        "pending_review": "Pengajuan sedang ditinjau analis",
    }.get(status, f"Status pengajuan {status}")

    if status == "rejected" and warnings:
        reasons = [w["title"].lower() for w in warnings[:2]]
        return f"{prefix} karena {' dan '.join(reasons)}."

    highlights = []
    if payment_ok:
        highlights.append("riwayat pembayaran 100% tepat waktu")
    if util_pct <= 30:
        highlights.append(f"rasio pemakaian limit {util_pct}%")
    if not highlights and supporting:
        highlights = [s["title"].lower() for s in supporting[:2]]

    if highlights:
        text = f"{prefix} karena {' dan '.join(highlights)}."
    else:
        text = f"{prefix} dengan {len(warnings)} faktor yang perlu diperhatikan."
    return text


@router.get("/cards/{card_id}")
def card_analytics(card_id: str, db: Session = Depends(get_db),
                   user: User = Depends(require_roles("user"))):
    card = find_card(db, card_id, user)
    applicant = db.get(Applicant, card.applicant_id)
    job = applicant.employment if applicant else None
    fin = applicant.financial if applicant else None
    loan = db.get(LoanApplication, card.application_id) if card.application_id else None
    pred = _latest_prediction(db, card)

    used = used_limit(db, card.card_id)
    limit = float(card.credit_limit)
    util_pct = round((used / limit) * 100) if limit > 0 else 0

    overdue_count = (db.query(Payment)
                     .filter(Payment.card_id == card.card_id,
                             (Payment.status == "overdue") |
                             ((Payment.status == "unpaid") & (Payment.due_date < date.today())))
                     .count())

    factors: list[dict] = []

    # 1. Riwayat pembayaran / SLIK
    ch = _normalize("credit_history", fin.credit_history) if fin else None
    payment_ok = overdue_count == 0 and ch not in ("A33", "A34")
    if payment_ok:
        factors.append(_factor(
            "supporting",
            "Riwayat Pembayaran 100% Tepat Waktu",
            "SLIK Kolektibilitas 1 (Lancar)",
            "Kol-1 tanpa tunggakan",
        ))
    else:
        if overdue_count > 0:
            actual_pay = f"{overdue_count} tagihan melewati jatuh tempo"
        elif ch == "A33":
            actual_pay = "Pernah terlambat membayar kredit"
        else:
            actual_pay = "Akun kredit kritis / riwayat tunggakan"
        factors.append(_factor(
            "warning",
            "Riwayat Pembayaran Perlu Perhatian",
            actual_pay,
            "Kol-1 tanpa tunggakan",
        ))

    # 2. Rasio pemakaian limit
    if util_pct <= 30:
        factors.append(_factor(
            "supporting",
            "Rasio Pemakaian Limit Sehat",
            f"{util_pct}% dari limit terpakai",
            "Maksimal 30% dari limit",
        ))
    else:
        factors.append(_factor(
            "warning",
            "Rasio Pemakaian Limit Tinggi",
            f"{util_pct}% dari limit terpakai",
            "Maksimal 30% dari limit",
        ))

    # 3. Jumlah kredit aktif
    active_cards = (db.query(CreditCard)
                    .filter(CreditCard.applicant_id == card.applicant_id,
                            CreditCard.status == "active")
                    .count())
    existing_credits = (fin.num_existing_credits or 0) if fin else 0
    total_active_credits = max(existing_credits, active_cards)
    if total_active_credits <= 2:
        factors.append(_factor(
            "supporting",
            "Jumlah Kredit Aktif Terkendali",
            f"{total_active_credits} kredit aktif",
            "Maksimal 2 kredit aktif",
        ))
    else:
        factors.append(_factor(
            "warning",
            "Jumlah Kredit Aktif",
            f"{total_active_credits} kredit aktif",
            "Maksimal 2 kredit aktif",
        ))

    # 4. Masa kerja
    if job and job.employment_duration:
        emp = _normalize("employment_duration", job.employment_duration)
        if emp in EMP_LABELS:
            if emp in ("A73", "A74", "A75"):
                factors.append(_factor(
                    "supporting",
                    "Masa Kerja Stabil",
                    f"Bekerja {EMP_LABELS[emp]}",
                    "Minimal 1 tahun bekerja",
                ))
            else:
                factors.append(_factor(
                    "warning",
                    "Masa Kerja Masih Singkat",
                    EMP_LABELS[emp],
                    "Minimal 1 tahun bekerja",
                ))

    # 5. Penghasilan bulanan (jika tersedia)
    if job and job.monthly_income is not None:
        income = float(job.monthly_income)
        income_str = f"Rp {round(income):,}/bulan".replace(",", ".")
        if income >= 5_000_000:
            factors.append(_factor(
                "supporting",
                "Penghasilan Bulanan Memenuhi Syarat",
                income_str,
                "Minimal Rp 5.000.000/bulan",
            ))
        else:
            factors.append(_factor(
                "warning",
                "Penghasilan Bulanan Di Bawah Standar",
                income_str,
                "Minimal Rp 5.000.000/bulan",
            ))

    # 6. Cadangan tabungan (jika tersedia)
    if fin and fin.savings_amount:
        sav = _normalize("savings_amount", fin.savings_amount)
        if sav in SAVINGS_LABELS:
            if sav in ("A62", "A63", "A64"):
                factors.append(_factor(
                    "supporting",
                    "Cadangan Tabungan Memadai",
                    SAVINGS_LABELS[sav],
                    "Minimal Rp 1.000.000",
                ))
            else:
                factors.append(_factor(
                    "warning",
                    "Cadangan Tabungan Rendah",
                    SAVINGS_LABELS[sav],
                    "Minimal Rp 1.000.000",
                ))

    # 7. Rasio cicilan (jika tersedia di pengajuan)
    if loan and loan.installment_rate is not None:
        if loan.installment_rate <= 2:
            factors.append(_factor(
                "supporting",
                "Beban Cicilan Sehat",
                f"Skala {loan.installment_rate}/4 (<= 25% pendapatan)",
                "Maksimal skala 2/4",
            ))
        else:
            factors.append(_factor(
                "warning",
                "Beban Cicilan Tinggi",
                f"Skala {loan.installment_rate}/4 (> 25% pendapatan)",
                "Maksimal skala 2/4",
            ))

    # 8. Usia pemohon
    if applicant and applicant.age is not None:
        if 21 <= applicant.age <= 60:
            factors.append(_factor(
                "supporting",
                "Usia Memenuhi Kriteria",
                f"{applicant.age} tahun",
                "21 - 60 tahun",
            ))
        else:
            factors.append(_factor(
                "warning",
                "Usia Di Luar Rentang Ideal",
                f"{applicant.age} tahun",
                "21 - 60 tahun",
            ))

    supporting = [f for f in factors if f["type"] == "supporting"]
    warnings = [f for f in factors if f["type"] == "warning"]
    passed_count = len(supporting)
    warning_count = len(warnings)

    raw_status = loan.status if loan else "approved"
    status = STATUS_MAP.get(raw_status, raw_status)

    if pred is not None and pred.risk_score is not None:
        approval_percentage = max(0, min(100, round((1.0 - float(pred.risk_score)) * 100)))
    else:
        approval_percentage = round((passed_count / len(factors)) * 100) if factors else 0

    requested_limit = float(loan.loan_amount) if loan else limit

    return {
        "card_id": card.card_id,
        "bank_name": _resolve_bank_name(card),
        "card_name": card.card_name,
        "status": status,
        "approval_percentage": approval_percentage,
        "requested_limit": requested_limit,
        "passed_count": passed_count,
        "warning_count": warning_count,
        "summary_text": _build_summary(status, payment_ok, util_pct, supporting, warnings),
        "factors": factors,
    }
