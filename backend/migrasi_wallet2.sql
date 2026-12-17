-- Jalankan di Supabase > SQL Editor, SETELAH server dinyalakan sekali
-- (supaya tabel payments sudah dibuat otomatis).
ALTER TABLE credit_cards
  ADD COLUMN IF NOT EXISTS expiry_date VARCHAR(7),
  ADD COLUMN IF NOT EXISTS due_day INT DEFAULT 1,
  ADD COLUMN IF NOT EXISTS min_payment_rate DECIMAL(5,4) DEFAULT 0.10;

-- Isi kartu lama yang sudah terlanjur dibuat
UPDATE credit_cards SET expiry_date = to_char(COALESCE(created_at, now()) + interval '5 years', 'MM/YY')
WHERE expiry_date IS NULL;
UPDATE credit_cards SET due_day = 1 WHERE due_day IS NULL;
UPDATE credit_cards SET min_payment_rate = 0.10 WHERE min_payment_rate IS NULL;

ALTER TABLE payments ENABLE ROW LEVEL SECURITY;