from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from database import get_db
from deps import require_roles
from models import Applicant, LoanApplication, RiskPrediction, User

router = APIRouter(prefix="/credit-score", tags=["Credit Score"])

# Batas kategori adalah PERKIRAAN untuk skala 300-850 (bukan angka resmi biro kredit).
IDSCORE = [(800, "Risiko Sangat Rendah"), (740, "Risiko Rendah"), (670, "Risiko Sedang"),
           (580, "Risiko Tinggi"), (0, "Risiko Sangat Tinggi")]
PEFINDO = [(800, "Sangat Bagus (Exceptional)"), (740, "Sangat Bagus (Very Good)"),
           (670, "Bagus (Good)"), (580, "Cukup (Fair)"), (0, "Kurang (Poor)")]


def category(table, score: int) -> str:
    return next(name for floor, name in table if score >= floor)


@router.get("")
def credit_score(db: Session = Depends(get_db), user: User = Depends(require_roles("user"))):
    pred = (db.query(RiskPrediction)
            .join(LoanApplication, RiskPrediction.application_id == LoanApplication.application_id)
            .join(Applicant, LoanApplication.applicant_id == Applicant.applicant_id)
            .filter(Applicant.user_id == user.user_id)
            .order_by(RiskPrediction.created_at.desc(), RiskPrediction.prediction_id.desc())
            .first())
    if not pred:
        raise HTTPException(404, "Belum ada penilaian kredit, ajukan kartu kredit dulu")
    # risk_score = peluang gagal bayar (0-1); makin kecil makin bagus.
    score = max(300, min(850, round(850 - 550 * float(pred.risk_score))))
    return {
        "score": score,
        "updated_at": pred.created_at.isoformat() if pred.created_at else None,
        "idscore_category": category(IDSCORE, score),
        "pefindo_category": category(PEFINDO, score),
    }