-- Jalankan di Supabase > SQL Editor.
ALTER TABLE credit_cards
  ADD COLUMN IF NOT EXISTS application_id CHAR(5) UNIQUE
    REFERENCES loan_applications(application_id),
  ADD COLUMN IF NOT EXISTS card_name VARCHAR(50);