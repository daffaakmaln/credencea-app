-- Jalankan di Supabase > SQL Editor (aman dijalankan sebelum atau sesudah server dinyalakan).

ALTER TABLE credit_cards
  ADD COLUMN IF NOT EXISTS bank_name VARCHAR(50);

ALTER TABLE loan_applications
  ADD COLUMN IF NOT EXISTS card_name VARCHAR(50);

CREATE TABLE IF NOT EXISTS debit_cards (
  debit_card_id CHAR(5) PRIMARY KEY,
  user_id       CHAR(5) NOT NULL REFERENCES users(user_id),
  bank_name     VARCHAR(50) NOT NULL,
  card_last4    CHAR(4) NOT NULL,
  balance       DECIMAL(15, 2) NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS autopay_rules (
  rule_id         CHAR(5) PRIMARY KEY,
  card_id         CHAR(5) NOT NULL UNIQUE REFERENCES credit_cards(card_id),
  debit_card_id   CHAR(5) REFERENCES debit_cards(debit_card_id),
  is_enabled      BOOLEAN NOT NULL DEFAULT FALSE,
  payment_type    VARCHAR(10) NOT NULL DEFAULT 'full',
  days_before_due INT NOT NULL DEFAULT 3
);

ALTER TABLE debit_cards   ENABLE ROW LEVEL SECURITY;
ALTER TABLE autopay_rules ENABLE ROW LEVEL SECURITY;
