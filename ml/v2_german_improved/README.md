# Update Pipeline Machine Learning v2 (German Credit — Leak-Free)

Folder `ml/v2_german_improved/` berisi pembaruan menyeluruh dari pipeline baseline (`ml/1_data_loading.ipynb` – `6_export_model.ipynb`) menggunakan data mentah langsung dari [../data/german.data](../data/german.data).

---

## Ringkasan Perbaikan Utama (v1 → v2)

1. **Zero Data Leakage (Urutan Pipeline Diperbaiki):**
   - Di v1, `StandardScaler` & `OneHotEncoder` di-`fit` pada seluruh 1.000 baris sebelum `train_test_split`.
   - Di v2, `train_test_split` (80% train / 20% test, *stratified*) dilakukan **terlebih dahulu** di `2_train_test_split.ipynb` sebelum preprocessing/scaling apa pun. Seluruh transformasi dibungkus dalam `sklearn.pipeline.Pipeline` agar `.fit()` hanya berjalan pada data train (dan per fold saat CV).
2. **Penghapusan Atribut Sensitif (*Fairness*):**
   - Kolom `personal_status_sex` dihapus sebelum proses training.
3. **Feature Engineering Berbasis Domain:**
   - Menambahkan fitur turunan melalui `CreditFeatureEngineer`:
     - `credit_amount_idr` (`credit_amount * 10000`)
     - `monthly_installment_idr` (`credit_amount_idr / duration_month`)
     - `credit_to_age_ratio` (`credit_amount_idr / age`)
     - `duration_to_age_months` (`duration_month / (age * 12)`)
     - `installment_burden` (`installment_rate * duration_month`)
4. **Ordinal Encoding untuk Fitur Bertingkat (pada Notebook v2):**
   - Fitur berurutan (`checking_status`, `savings_status`, `employment_length`) di-encode dengan `OrdinalEncoder`, sementara fitur nominal memakai `OneHotEncoder(handle_unknown="ignore")`, dan fitur numerik memakai `StandardScaler`.
5. **Stratified 5-Fold CV & Hyperparameter Tuning:**
   - Membandingkan 5 model (`LogisticRegression`, `RandomForest_Balanced`, `BalancedRandomForest`, `GradientBoosting`, `HistGradientBoosting`) dengan `StratifiedKFold(n_splits=5)` dan `RandomizedSearchCV` pada train set.
6. **Probability Calibration & Cost-Sensitive Threshold Tuning:**
   - Model terbaik dibungkus `CalibratedClassifierCV(cv=5, method="sigmoid")` agar probabilitas risiko gagal bayar terkalibrasi.
   - Threshold `P(Bad)` ditentukan menggunakan prediksi *Out-of-Fold* (OOF) pada train set sehingga test set tetap murni sampai evaluasi akhir.

---

## Struktur File di `ml/v2_german_improved/`

### Alur Notebook Step-by-Step
1. `1_data_loading.ipynb` — Load `../data/german.data`, mapping target (`1 -> 1 Good`, `2 -> 0 Bad`), drop `personal_status_sex`, konversi IDR, simpan ke `artifacts/german_credit_clean_v2.csv`.
2. `2_train_test_split.ipynb` — Split 80/20 *stratified* sebelum preprocessing, simpan `artifacts/train_raw.csv` (800 baris) dan `artifacts/test_raw.csv` (200 baris).
3. `3_preprocessing_feature_engineering.ipynb` — Feature engineering + `ColumnTransformer` (`StandardScaler`, `OrdinalEncoder`, `OneHotEncoder`) yang di-`fit` **hanya pada `train_raw`**, simpan `artifacts/preprocessor_v2.pkl` dan `artifacts/train_test_preprocessed.npz`.
4. `4_training_compare_cv.ipynb` — Perbandingan 5 model dengan 5-Fold Stratified CV, tuning `RandomForest_Balanced` dengan `RandomizedSearchCV` (CV ROC-AUC **0.8053**), dan kalibrasi probabilitas (`CalibratedClassifierCV`), simpan `artifacts/best_pipeline_cv.pkl` dan `artifacts/cv_training_summary.json`.
5. `5_model_evaluation_threshold.ipynb` — OOF threshold tuning dengan bobot biaya 5:1 (*cost-sensitive*, `threshold_bad = 0.20`) dan evaluasi final pada `test_raw.csv`, simpan `artifacts/selected_threshold.json`.
6. `6_export_model.ipynb` — Ekspor bundle final ke `model_credit_risk_v2_nb.pkl` dan simulasi prediksi 5 baris dari `test_raw.csv`.

### Script Otomatis (End-to-End)
- `train_pipeline.py` — Versi script tunggal untuk menjalankan seluruh pipeline v2 (OOF F1-oriented threshold tuning `threshold_bad = 0.45`), menghasilkan `model_credit_risk_v2.pkl` dan `evaluation_report.json`.

---

## Perbandingan Performa (Test Set: 200 Baris)

| Versi | ROC-AUC | Accuracy | Recall (Bad) | Precision (Bad) | F1 (Bad) | Nasabah Macet Lolos |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| Baseline v1 (dengan *data leakage*) | 77.33% | 69.00% | 58.33% | — | — | 25 / 60 |
| v2 Script (`thr P(Bad) = 0.50`) | 78.13% | **72.00%** | 63.33% | 52.78% | 57.58% | 22 / 60 |
| v2 Script (`thr P(Bad) = 0.45`) | 78.13% | 68.00% | 73.33% | 47.83% | 57.89% | 16 / 60 |
| **v2 Notebook Calibrated + Cost 5:1 (`thr = 0.20`)** | **78.26%** | 62.50% | **88.33%** | 43.80% | **58.56%** | **7 / 60** |

> **Catatan pemilihan threshold:**
> - Gunakan `model_credit_risk_v2_nb.pkl` (`threshold_bad = 0.20`) jika prioritas utama adalah meminimalkan risiko nasabah macet lolos (cost-sensitive 5:1, hanya 7 dari 60 kasus Bad yang lolos).
> - Gunakan `model_credit_risk_v2.pkl` (`threshold_bad = 0.45`) jika ingin keseimbangan antara *Recall Bad* (73.33%) dan *Accuracy* keseluruhan (68.00%).

---

## Cara Menjalankan Ulang

**Via Script:**
```bash
python ml/v2_german_improved/train_pipeline.py
```

**Via Notebook:**
Jalankan berurutan dari folder `ml/v2_german_improved/`:
`1_data_loading.ipynb` → `2_train_test_split.ipynb` → `3_preprocessing_feature_engineering.ipynb` → `4_training_compare_cv.ipynb` → `5_model_evaluation_threshold.ipynb` → `6_export_model.ipynb`.
