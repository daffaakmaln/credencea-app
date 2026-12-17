from sqlalchemy import (Column, Integer, String, Boolean, DECIMAL, CHAR, Text,
                        ForeignKey, DateTime, Date, func)
from sqlalchemy.orm import relationship
from database import Base


# ---------- Auth & role ----------
class Role(Base):
    __tablename__ = "roles"
    role_id = Column(CHAR(5), primary_key=True)
    role_name = Column(String(30), unique=True, nullable=False)


class User(Base):
    __tablename__ = "users"
    user_id = Column(CHAR(5), primary_key=True)
    full_name = Column(String(100), nullable=False)
    email = Column(String(100), unique=True, nullable=False)
    password_hash = Column(String(255), nullable=False)
    role_id = Column(CHAR(5), ForeignKey("roles.role_id"), nullable=False)
    created_at = Column(DateTime, server_default=func.now())
    phone_number = Column(String(20), nullable=True)

    role = relationship("Role")


class RevokedToken(Base):
    __tablename__ = "revoked_tokens"
    jti = Column(String(64), primary_key=True)
    expires_at = Column(DateTime, nullable=False)


# ---------- Data pemohon & pinjaman ----------
class Applicant(Base):
    __tablename__ = "applicants"
    applicant_id = Column(CHAR(5), primary_key=True)
    user_id = Column(CHAR(5), ForeignKey("users.user_id"), unique=True)
    age = Column(Integer, nullable=False)
    marital_status = Column(String(30))
    num_dependents = Column(Integer, default=0)
    housing_status = Column(String(20))
    property_ownership = Column(String(50))
    has_registered_phone = Column(Boolean, default=False)
    is_foreign_worker = Column(Boolean, default=False)

    employment = relationship("Employment", uselist=False, back_populates="applicant")
    financial = relationship("FinancialProfile", uselist=False, back_populates="applicant")
    loans = relationship("LoanApplication", back_populates="applicant")


class Employment(Base):
    __tablename__ = "employments"
    employment_id = Column(CHAR(5), primary_key=True)
    applicant_id = Column(CHAR(5), ForeignKey("applicants.applicant_id"), unique=True, nullable=False)
    job_type = Column(String(50))
    employment_duration = Column(String(30))
    monthly_income = Column(DECIMAL(15, 2), nullable=True)

    applicant = relationship("Applicant", back_populates="employment")


class FinancialProfile(Base):
    __tablename__ = "financial_profiles"
    financial_id = Column(CHAR(5), primary_key=True)
    applicant_id = Column(CHAR(5), ForeignKey("applicants.applicant_id"), unique=True, nullable=False)
    checking_account_status = Column(String(30))
    savings_amount = Column(String(30))
    credit_history = Column(String(50))
    num_existing_credits = Column(Integer, default=0)
    other_installment_plans = Column(String(30))

    applicant = relationship("Applicant", back_populates="financial")


class LoanApplication(Base):
    __tablename__ = "loan_applications"
    application_id = Column(CHAR(5), primary_key=True)
    applicant_id = Column(CHAR(5), ForeignKey("applicants.applicant_id"), nullable=False)
    loan_amount = Column(DECIMAL(15, 2), nullable=False)
    duration_months = Column(Integer, nullable=False)
    purpose = Column(String(50))
    installment_rate = Column(Integer)
    guarantor = Column(String(30))
    application_type = Column(String(20), default="new_card", server_default="new_card")
    target_card_id = Column(CHAR(5), nullable=True)   # diisi untuk kenaikan limit
    card_name = Column(String(50), nullable=True)
    status = Column(String(20), default="submitted")
    created_at = Column(DateTime, server_default=func.now())

    applicant = relationship("Applicant", back_populates="loans")
    predictions = relationship("RiskPrediction", back_populates="application")
    review = relationship("LoanReview", uselist=False)


class RiskPrediction(Base):
    __tablename__ = "risk_predictions"
    prediction_id = Column(CHAR(5), primary_key=True)
    application_id = Column(CHAR(5), ForeignKey("loan_applications.application_id"), nullable=False)
    risk_label = Column(String(10))
    risk_score = Column(DECIMAL(5, 4))
    model_version = Column(String(20))
    created_at = Column(DateTime, server_default=func.now())

    application = relationship("LoanApplication", back_populates="predictions")


class LoanReview(Base):
    __tablename__ = "loan_reviews"
    review_id = Column(CHAR(5), primary_key=True)
    application_id = Column(CHAR(5), ForeignKey("loan_applications.application_id"), unique=True, nullable=False)
    analyst_id = Column(CHAR(5), ForeignKey("users.user_id"), nullable=False)
    decision = Column(String(10), nullable=False)
    notes = Column(Text)
    decided_at = Column(DateTime, server_default=func.now())

# ---------- Kartu kredit & transaksi ----------
class CreditCard(Base):
    __tablename__ = "credit_cards"
    card_id = Column(CHAR(5), primary_key=True)
    applicant_id = Column(CHAR(5), ForeignKey("applicants.applicant_id"), nullable=False)
    application_id = Column(CHAR(5), ForeignKey("loan_applications.application_id"), unique=True)
    bank_name = Column(String(50), nullable=True)
    card_name = Column(String(50))
    expiry_date = Column(String(7))                       # "05/29"
    due_day = Column(Integer, default=1, server_default="1")
    min_payment_rate = Column(DECIMAL(5, 4), default=0.10, server_default="0.10")
    card_last4 = Column(CHAR(4), nullable=False)   # jangan simpan nomor kartu penuh
    credit_limit = Column(DECIMAL(15, 2), nullable=False)
    status = Column(String(20), default="active")
    created_at = Column(DateTime, server_default=func.now())


class Transaction(Base):
    __tablename__ = "transactions"
    transaction_id = Column(CHAR(5), primary_key=True)
    card_id = Column(CHAR(5), ForeignKey("credit_cards.card_id"), nullable=False)
    amount = Column(DECIMAL(15, 2), nullable=False)
    merchant = Column(String(100))
    created_at = Column(DateTime, server_default=func.now())


class Payment(Base):
    __tablename__ = "payments"
    payment_id = Column(CHAR(5), primary_key=True)
    card_id = Column(CHAR(5), ForeignKey("credit_cards.card_id"), nullable=False)
    amount = Column(DECIMAL(15, 2), nullable=False)
    due_date = Column(Date, nullable=False)
    paid_at = Column(DateTime, nullable=True)
    status = Column(String(20), default="unpaid")   # unpaid | paid | overdue


# ---------- Kartu debit & auto-pay ----------
class DebitCard(Base):
    __tablename__ = "debit_cards"
    debit_card_id = Column(CHAR(5), primary_key=True)
    user_id = Column(CHAR(5), ForeignKey("users.user_id"), nullable=False)
    bank_name = Column(String(50), nullable=False)
    card_last4 = Column(CHAR(4), nullable=False)
    balance = Column(DECIMAL(15, 2), default=0, server_default="0", nullable=False)


class AutopayRule(Base):
    __tablename__ = "autopay_rules"
    rule_id = Column(CHAR(5), primary_key=True)
    card_id = Column(CHAR(5), ForeignKey("credit_cards.card_id"), unique=True, nullable=False)
    debit_card_id = Column(CHAR(5), ForeignKey("debit_cards.debit_card_id"), nullable=True)
    is_enabled = Column(Boolean, default=False, server_default="false", nullable=False)
    payment_type = Column(String(10), default="full", server_default="full", nullable=False)  # full | minimum
    days_before_due = Column(Integer, default=3, server_default="3", nullable=False)