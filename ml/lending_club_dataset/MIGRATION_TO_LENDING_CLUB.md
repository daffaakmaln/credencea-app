# Panduan Migrasi Backend & Frontend ke Model Lending Club

Dokumen ini merangkum seluruh perubahan yang perlu dilakukan jika aplikasi (`credencea-app`) beralih dari skema **German Credit** ke model **Lending Club** ([model_credit_risk_lending_club.pkl](./model_credit_risk_lending_club.pkl)).

---

## 1. Ringkasan File yang Terdampak

### Tidak Perlu Diubah
- [backend/main.py](../../backend/main.py) *(hanya catatan: `Base.metadata.create_all()` tidak mengubah tabel lama yang sudah ada di DB)*
- [backend/auth.py](../../backend/auth.py), [backend/deps.py](../../backend/deps.py), [backend/security.py](../../backend/security.py), [backend/database.py](../../backend/database.py), [backend/utils.py](../../backend/utils.py)
- Tabel auth & review di `models.py`: `Role`, `User`, `RevokedToken`, `RiskPrediction`, `LoanReview`

### Perlu Diubah
1. [backend/models.py](../../backend/models.py) — Skema kolom `Applicant`, `Employment`, `FinancialProfile`, `LoanApplication`
2. [backend/loans.py](../../backend/loans.py) — `PERSONAL`, `JOB`, `FIN`, `LoanIn`, `serialize()`, `submit_loan()`
3. [backend/ml.py](../../backend/ml.py) — Load `model_credit_risk_lending_club.pkl` dan ganti logika `predict_risk()`
4. [backend/test_relasi.py](../../backend/test_relasi.py) — Sesuaikan dummy data pengujian relasi DB
5. **Database** — Drop/recreate atau migrasi 4 tabel pemohon & pinjaman
6. **Frontend (`frontend/lib/`)** — Form pengajuan pinjaman sesuai field baru

---

## 2. Daftar Fitur Input Model Lending Club (18 Input + 3 Otomatis)

Model di [features.py](./features.py) menerima **18 kolom input**, sementara **3 fitur turunan** (`monthly_income_idr`, `loan_to_income_ratio`, `installment_to_income_ratio`) dihitung otomatis di dalam pipeline `.pkl`:

| Kelompok | Kolom Input Model | Tipe | Sumber Pengisian yang Disarankan |
| :--- | :--- | :---: | :--- |
| **Pemohon (`Applicant`)** | `home_ownership` | `str` (`RENT`/`OWN`/`MORTGAGE`/`OTHER`) | Diisi user di form |
| | `is_inc_v` | `str` (`Verified`/`Source Verified`/`Not Verified`) | Status verifikasi sistem / admin (default `"Not Verified"`) |
| **Pekerjaan (`Employment`)** | `emp_length_years` | `float` (`0.5` s/d `10.0`) | Diisi user di form |
| | `annual_inc_idr` | `float` (Rupiah/tahun) | Diisi user di form (atau gaji bulanan × 12) |
| **Profil Kredit (`FinancialProfile`)** | `dti` | `float` (% rasio utang/pendapatan) | Diisi user / dihitung dari cicilan eksisting |
| | `delinq_2yrs` | `int` (jumlah telat bayar 2 thn terakhir) | Default `0` / data biro kredit |
| | `inq_last_6mths` | `int` (cek kredit 6 bln terakhir) | Default `0` / data biro kredit |
| | `open_acc` | `int` (jumlah rekening kredit aktif) | Diisi user / default `1` |
| | `pub_rec` | `int` (catatan publik gagal bayar) | Default `0` |
| | `revol_bal_idr` | `float` (saldo kartu kredit/revolving IDR) | Diisi user / default `0` |
| | `revol_util` | `float` (% pemakaian limit kredit) | Diisi user / default `0` |
| | `total_acc` | `int` (total riwayat akun kredit) | Diisi user / default `1` |
| **Pinjaman (`LoanApplication`)** | `loan_amnt_idr` | `float` (Rupiah) | Diisi user di form |
| | `term_months` | `int` (`36` atau `60`) | Dipilih user di form |
| | `purpose` | `str` (`debt_consolidation`, `credit_card`, dll.) | Dipilih user di form |
| | `int_rate` | `float` (bunga % per tahun) | Ditentukan sistem/grade atau input |
| | `installment_idr` | `float` (cicilan/bulan IDR) | Dihitung otomatis dari `loan_amnt_idr`, `int_rate`, `term_months` |
| | `grade` | `str` (`A`–`G`) | Ditentukan sistem internal berdasarkan profil/bunga |

> **Catatan UX:** Jika form frontend ditujukan untuk nasabah umum yang tidak tahu angka biro kredit (`delinq_2yrs`, `inq_last_6mths`, `revol_bal_idr`, `revol_util`, `total_acc`, `pub_rec`), field tersebut bisa diberi **nilai default di backend** (`LoanIn`) dan hanya ditampilkan/diubah oleh Credit Analyst atau integrasi biro kredit.

---

## 3. Detail Perubahan per File

### A. `backend/models.py`
Sesuaikan 4 tabel berikut agar selaras dengan fitur Lending Club:
- **`Applicant`:** Hapus kolom spesifik German (`age`, `marital_status`, `num_dependents`, `housing_status`, `property_ownership`, `has_registered_phone`, `is_foreign_worker`), ganti dengan:
  - `home_ownership = Column(String(20), nullable=False)`
  - `is_inc_v = Column(String(30), default="Not Verified")`
- **`Employment`:** Ganti `job_type`, `employment_duration` dengan:
  - `emp_length_years = Column(DECIMAL(4, 1))`
  - `annual_inc_idr = Column(DECIMAL(18, 2), nullable=False)`
- **`FinancialProfile`:** Ganti kolom German (`checking_account_status`, `savings_amount`, `credit_history`, `num_existing_credits`, `other_installment_plans`) dengan:
  - `dti = Column(DECIMAL(6, 2), default=0)`
  - `delinq_2yrs = Column(Integer, default=0)`
  - `inq_last_6mths = Column(Integer, default=0)`
  - `open_acc = Column(Integer, default=1)`
  - `pub_rec = Column(Integer, default=0)`
  - `revol_bal_idr = Column(DECIMAL(18, 2), default=0)`
  - `revol_util = Column(DECIMAL(5, 2), default=0)`
  - `total_acc = Column(Integer, default=1)`
- **`LoanApplication`:** Ganti `loan_amount`, `duration_months`, `installment_rate`, `guarantor` dengan:
  - `loan_amnt_idr = Column(DECIMAL(18, 2), nullable=False)`
  - `term_months = Column(Integer, nullable=False)` *(36 atau 60)*
  - `int_rate = Column(DECIMAL(5, 2), nullable=False)`
  - `installment_idr = Column(DECIMAL(18, 2), nullable=False)`
  - `grade = Column(CHAR(1), nullable=False)`
  - `purpose = Column(String(50), nullable=False)`

---

### B. `backend/loans.py`
1. **Update daftar mapping field (baris 16–20):**
   - `PERSONAL = ["home_ownership", "is_inc_v"]`
   - `JOB = ["emp_length_years", "annual_inc_idr"]`
   - `FIN = ["dti", "delinq_2yrs", "inq_last_6mths", "open_acc", "pub_rec", "revol_bal_idr", "revol_util", "total_acc"]`
2. **Update `LoanIn` (baris 22–41):** Sesuaikan field dengan kolom baru (beri nilai default pada field biro kredit opsional).
3. **Update `submit_loan()` (baris 100–116):**
   - Simpan `loan_amnt_idr`, `term_months`, `int_rate`, `installment_idr`, `grade`, `purpose` ke `LoanApplication`.
   - Hitung `score = predict_risk(d)`.
   - Perbarui logika `risk_label`: gunakan threshold model (`score >= 0.20` → `"bad"`, selain itu `"good"`) agar konsisten dengan hasil tuning Lending Club.
4. **Update `serialize()` (baris 47–66):** Kembalikan field `loan_amnt_idr`, `term_months`, `int_rate`, `installment_idr`, `grade`, `purpose`, serta ringkasan `applicant` (`home_ownership`, `annual_inc_idr`, `emp_length_years`, `dti`).

---

### C. `backend/ml.py`
Ganti isi stub (`stub-v0`) dengan model Lending Club:
1. Tambahkan path `ml/lending_club_dataset` ke `sys.path` agar `joblib.load()` dapat meng-import `LendingClubFeatureEngineer` dari `features.py`.
2. Load [model_credit_risk_lending_club.pkl](./model_credit_risk_lending_club.pkl) **sekali** saat modul di-import.
3. Di `predict_risk(data: dict) -> float`:
   - Ubah `data` menjadi `pd.DataFrame([data])`.
   - Panggil `float(pipeline.predict_proba(df)[0, 1])` *(ingat: di model Lending Club, kelas `1` = Macet/Default, berbeda dengan German v2 yang kelas `0` = Bad)*.
4. Tinjau ulang ambang batas 3 zona (`AUTO_APPROVE_MAX` dan `AUTO_REJECT_MIN`), karena distribusi probabilitas Lending Club yang terkalibrasi memiliki threshold optimal F1 di `0.20` (sehingga zona `auto_approve` / `pending_review` / `auto_reject` perlu dikalibrasi, misalnya `<= 0.12` auto-approve dan `>= 0.35` auto-reject).

---

### D. Database & Testing
1. **Reset / Migrasi Tabel DB:**
   Karena `Base.metadata.create_all(bind=engine)` di `backend/main.py` tidak mengubah kolom tabel yang sudah ada, lakukan `DROP TABLE` untuk `loan_reviews`, `risk_predictions`, `loan_applications`, `financial_profiles`, `employments`, `applicants` (urutan dari child ke parent), lalu jalankan ulang backend agar tabel baru terbentuk bersih.
2. **Update `backend/test_relasi.py`:**
   Sesuaikan data dummy `Applicant`, `Employment`, `FinancialProfile`, dan `LoanApplication` dengan kolom-kolom baru di atas.

---

### E. Frontend (`frontend/lib/`)
- Saat ini di `frontend/lib/` baru tersedia layar auth (`welcome_screen.dart`, `login_screen.dart`, `register_screen.dart`).
- Saat membangun layar pengajuan pinjaman nanti, form input cukup mengikuti field `LoanIn` versi Lending Club (nominal pinjaman IDR, pilihan tenor `36`/`60` bulan, tujuan pinjaman, penghasilan tahunan/bulanan, lama kerja, status kepemilikan rumah).
