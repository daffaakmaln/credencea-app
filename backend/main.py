from fastapi import FastAPI, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session

from database import Base, engine, get_db
import models
from auth import router as auth_router
from loans import router as loans_router
from customers import router as customers_router
from wallet import router as wallet_router
from profile_routes import router as profile_router
from payments import router as payments_router
from credit_score import router as score_router
from analytics import router as analytics_router
from autopay import debit_router, autopay_router

Base.metadata.create_all(bind=engine)

app = FastAPI(title="Credit Risk Analyst API")

from fastapi.middleware.cors import CORSMiddleware

app.add_middleware(
    CORSMiddleware,
    # Development: izinkan localhost/127.0.0.1 (Flutter Web port dinamis), emulator Android
    # (10.0.2.2) dan IP LAN lokal (192.168.x.x, 10.x.x.x, 172.16-31.x.x) di port berapa pun.
    allow_origin_regex=(r"^https?://(localhost|127\.0\.0\.1|10\.0\.2\.2|"
                        r"192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|"
                        r"172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})(:\d+)?$"),
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth_router)
app.include_router(loans_router)
app.include_router(customers_router)
app.include_router(wallet_router)
app.include_router(profile_router)
app.include_router(payments_router)
app.include_router(score_router)
app.include_router(analytics_router)
app.include_router(debit_router)
app.include_router(autopay_router)

@app.get("/")
def root():
    return {"message": "Credit Risk API jalan"}

@app.get("/health/db")
def health_db(db: Session = Depends(get_db)):
    db.execute(text("SELECT 1"))
    return {"status": "database connected"}