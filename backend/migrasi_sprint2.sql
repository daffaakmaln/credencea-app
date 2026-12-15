-- Jalankan di Supabase > SQL Editor, SETELAH backend dijalankan sekali.
ALTER TABLE employments ADD COLUMN IF NOT EXISTS monthly_income DECIMAL(15,2);

-- Tutup akses lewat API publik Supabase (backend FastAPI kamu tetap bisa akses
-- selama DATABASE_URL memakai user postgres).
ALTER TABLE applicants         ENABLE ROW LEVEL SECURITY;
ALTER TABLE employments        ENABLE ROW LEVEL SECURITY;
ALTER TABLE financial_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE loan_applications  ENABLE ROW LEVEL SECURITY;
ALTER TABLE loan_reviews       ENABLE ROW LEVEL SECURITY;
ALTER TABLE revoked_tokens     ENABLE ROW LEVEL SECURITY;
ALTER TABLE risk_predictions   ENABLE ROW LEVEL SECURITY;
ALTER TABLE roles              ENABLE ROW LEVEL SECURITY;
ALTER TABLE users              ENABLE ROW LEVEL SECURITY;
ALTER TABLE credit_cards       ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions       ENABLE ROW LEVEL SECURITY;