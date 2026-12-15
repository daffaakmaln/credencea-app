import re

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from customers import save_fields
from database import get_db
from deps import get_current_user
from models import Applicant, User
from security import hash_password, verify_password

router = APIRouter(prefix="/profile", tags=["Profile"])


class ProfileIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    full_name: str | None = Field(None, min_length=1, max_length=100)
    phone_number: str | None = Field(None, max_length=20)
    job_type: str | None = Field(None, min_length=1, max_length=50)
    employment_duration: str | None = Field(None, min_length=1, max_length=30)
    monthly_income: float | None = Field(None, ge=0, le=9_999_999_999)


class PasswordIn(BaseModel):
    current_password: str
    new_password: str
    confirm_password: str


def build_profile(db: Session, user: User):
    a = db.query(Applicant).filter(Applicant.user_id == user.user_id).first()
    job = a.employment if a else None
    income = job.monthly_income if job else None
    return {
        "user_id": user.user_id,
        "full_name": user.full_name,
        "email": user.email,
        "phone_number": user.phone_number,
        "role": user.role.role_name,
        "has_customer_data": a is not None,
        "employment": {
            "job_type": job.job_type,
            "employment_duration": job.employment_duration,
        } if job else None,
        "monthly_income": float(income) if income is not None else None,
    }


@router.get("")
def get_profile(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return build_profile(db, user)


@router.patch("")
def edit_profile(data: ProfileIn, db: Session = Depends(get_db),
                 user: User = Depends(get_current_user)):
    d = data.model_dump(exclude_unset=True, exclude_none=True)
    if not d:
        raise HTTPException(400, "Tidak ada data yang diubah")
    phone = d.get("phone_number")
    if phone and not re.fullmatch(r"\+?[0-9\s\-]{8,20}", phone):
        raise HTTPException(400, "Format nomor telepon tidak valid")

    a = db.query(Applicant).filter(Applicant.user_id == user.user_id).first()
    if a:
        save_fields(db, a, d)
    else:
        if set(d) - {"full_name", "phone_number"}:
            raise HTTPException(400, "Lengkapi data customer dulu sebelum mengisi pekerjaan")
        for f, v in d.items():
            setattr(user, f, v)
    db.commit()
    return build_profile(db, user)


@router.put("/password")
def change_password(data: PasswordIn, db: Session = Depends(get_db),
                    user: User = Depends(get_current_user)):
    if not verify_password(data.current_password, user.password_hash):
        raise HTTPException(400, "Password lama salah")
    new = data.new_password
    if len(new) < 8 or len(new.encode()) > 72:
        raise HTTPException(400, "Password harus 8-72 karakter")
    if new != data.confirm_password:
        raise HTTPException(400, "Konfirmasi password tidak sama")
    if new == data.current_password:
        raise HTTPException(400, "Password baru harus berbeda")
    user.password_hash = hash_password(new)
    db.commit()
    return {"message": "Password diubah, silakan login ulang"}