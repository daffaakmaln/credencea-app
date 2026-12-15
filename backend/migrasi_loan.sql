-- Jalankan di Supabase > SQL Editor.
ALTER TABLE loan_applications
  ADD COLUMN IF NOT EXISTS application_type VARCHAR(20) DEFAULT 'new_card',
  ADD COLUMN IF NOT EXISTS target_card_id CHAR(5);