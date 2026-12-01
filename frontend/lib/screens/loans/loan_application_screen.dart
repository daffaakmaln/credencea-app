import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/loan_service.dart';

class LoanApplicationScreen extends StatefulWidget {
  const LoanApplicationScreen({super.key});

  @override
  State<LoanApplicationScreen> createState() => _LoanApplicationScreenState();
}

class _LoanApplicationScreenState extends State<LoanApplicationScreen> {
  int _currentStep = 0;
  bool _isSubmitting = false;

  // Step 1: Data Pribadi
  final _ageController = TextEditingController(text: '30');
  final _dependentsController = TextEditingController(text: '0');
  String _maritalStatus = 'single';
  String _housingStatus = 'own';
  String _propertyOwnership = 'real_estate';
  bool _hasRegisteredPhone = true;
  bool _isForeignWorker = false;

  // Step 2: Pekerjaan & Finansial
  String _jobType = 'skilled';
  String _employmentDuration = '1_to_4_years';
  String _checkingAccount = 'no_checking';
  String _savingsAmount = 'lt_100';
  String _creditHistory = 'existing_paid';
  final _existingCreditsController = TextEditingController(text: '1');
  String _otherInstallmentPlans = 'none';

  // Step 3: Detail Pinjaman
  final _loanAmountController = TextEditingController(text: '5000');
  final _durationMonthsController = TextEditingController(text: '12');
  final _installmentRateController = TextEditingController(text: '2');
  String _purpose = 'car';
  String _guarantor = 'none';

  @override
  void dispose() {
    _ageController.dispose();
    _dependentsController.dispose();
    _existingCreditsController.dispose();
    _loanAmountController.dispose();
    _durationMonthsController.dispose();
    _installmentRateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    try {
      final payload = {
        'age': int.tryParse(_ageController.text.trim()) ?? 30,
        'marital_status': _maritalStatus,
        'num_dependents': int.tryParse(_dependentsController.text.trim()) ?? 0,
        'housing_status': _housingStatus,
        'property_ownership': _propertyOwnership,
        'has_registered_phone': _hasRegisteredPhone,
        'is_foreign_worker': _isForeignWorker,
        'job_type': _jobType,
        'employment_duration': _employmentDuration,
        'checking_account_status': _checkingAccount,
        'savings_amount': _savingsAmount,
        'credit_history': _creditHistory,
        'num_existing_credits': int.tryParse(_existingCreditsController.text.trim()) ?? 0,
        'other_installment_plans': _otherInstallmentPlans,
        'loan_amount': double.tryParse(_loanAmountController.text.trim()) ?? 5000.0,
        'duration_months': int.tryParse(_durationMonthsController.text.trim()) ?? 12,
        'purpose': _purpose,
        'installment_rate': int.tryParse(_installmentRateController.text.trim()) ?? 2,
        'guarantor': _guarantor,
      };

      final result = await LoanService.submitLoan(payload);
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Hasil Pengajuan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ID Pengajuan: ${result['application_id']}'),
              const SizedBox(height: 6),
              Text('Status: ${result['status']}'),
              const SizedBox(height: 6),
              Text('Skor Risiko ML: ${result['risk_score']}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _buildNumberField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _buildDropdown(
    String label,
    String value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: items
            .map((e) => DropdownMenuItem(value: e, child: Text(e)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ajukan Pinjaman',
          style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.gray0,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.gray900),
      ),
      body: Stepper(
        currentStep: _currentStep,
        onStepContinue: () {
          if (_currentStep < 2) {
            setState(() => _currentStep += 1);
          } else if (!_isSubmitting) {
            _submit();
          }
        },
        onStepCancel: () {
          if (_currentStep > 0) {
            setState(() => _currentStep -= 1);
          } else {
            Navigator.pop(context);
          }
        },
        controlsBuilder: (context, details) {
          return Padding(
            padding: const EdgeInsets.only(top: 16.0),
            child: Row(
              children: [
                ElevatedButton(
                  onPressed: _isSubmitting ? null : details.onStepContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blueCyan500,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    _currentStep == 2
                        ? (_isSubmitting ? 'Mengirim...' : 'Kirim Pengajuan')
                        : 'Lanjut',
                  ),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: _isSubmitting ? null : details.onStepCancel,
                  child: Text(_currentStep == 0 ? 'Batal' : 'Kembali'),
                ),
              ],
            ),
          );
        },
        steps: [
          Step(
            title: const Text('Data Pribadi'),
            isActive: _currentStep >= 0,
            content: Column(
              children: [
                _buildNumberField('Usia (tahun)', _ageController),
                _buildNumberField('Jumlah Tanggungan', _dependentsController),
                _buildDropdown(
                  'Status Pernikahan',
                  _maritalStatus,
                  ['single', 'married', 'divorced'],
                  (v) => setState(() => _maritalStatus = v!),
                ),
                _buildDropdown(
                  'Status Tempat Tinggal',
                  _housingStatus,
                  ['own', 'rent', 'for_free'],
                  (v) => setState(() => _housingStatus = v!),
                ),
                _buildDropdown(
                  'Kepemilikan Properti',
                  _propertyOwnership,
                  ['real_estate', 'life_insurance', 'car_or_other', 'no_property'],
                  (v) => setState(() => _propertyOwnership = v!),
                ),
                SwitchListTile(
                  title: const Text('Telepon Terdaftar'),
                  value: _hasRegisteredPhone,
                  onChanged: (v) => setState(() => _hasRegisteredPhone = v),
                ),
                SwitchListTile(
                  title: const Text('Pekerja Asing'),
                  value: _isForeignWorker,
                  onChanged: (v) => setState(() => _isForeignWorker = v),
                ),
              ],
            ),
          ),
          Step(
            title: const Text('Pekerjaan & Finansial'),
            isActive: _currentStep >= 1,
            content: Column(
              children: [
                _buildDropdown(
                  'Tipe Pekerjaan',
                  _jobType,
                  ['unemployed', 'unskilled', 'skilled', 'management'],
                  (v) => setState(() => _jobType = v!),
                ),
                _buildDropdown(
                  'Lama Bekerja',
                  _employmentDuration,
                  ['unemployed', 'lt_1_year', '1_to_4_years', '4_to_7_years', 'gt_7_years'],
                  (v) => setState(() => _employmentDuration = v!),
                ),
                _buildDropdown(
                  'Status Rekening Giro',
                  _checkingAccount,
                  ['no_checking', 'lt_0', '0_to_200', 'ge_200'],
                  (v) => setState(() => _checkingAccount = v!),
                ),
                _buildDropdown(
                  'Tabungan',
                  _savingsAmount,
                  ['unknown', 'lt_100', '100_to_500', '500_to_1000', 'ge_1000'],
                  (v) => setState(() => _savingsAmount = v!),
                ),
                _buildDropdown(
                  'Riwayat Kredit',
                  _creditHistory,
                  ['no_credits', 'all_paid', 'existing_paid', 'delayed_past', 'critical'],
                  (v) => setState(() => _creditHistory = v!),
                ),
                _buildNumberField('Jumlah Kredit Aktif', _existingCreditsController),
                _buildDropdown(
                  'Cicilan Lain',
                  _otherInstallmentPlans,
                  ['none', 'bank', 'stores'],
                  (v) => setState(() => _otherInstallmentPlans = v!),
                ),
              ],
            ),
          ),
          Step(
            title: const Text('Detail Pinjaman'),
            isActive: _currentStep >= 2,
            content: Column(
              children: [
                _buildNumberField('Jumlah Pinjaman', _loanAmountController),
                _buildNumberField('Tenor (bulan)', _durationMonthsController),
                _buildNumberField('Rasio Cicilan (%)', _installmentRateController),
                _buildDropdown(
                  'Tujuan Pinjaman',
                  _purpose,
                  ['car', 'furniture', 'radio_tv', 'education', 'business', 'repairs'],
                  (v) => setState(() => _purpose = v!),
                ),
                _buildDropdown(
                  'Penjamin',
                  _guarantor,
                  ['none', 'co_applicant', 'guarantor'],
                  (v) => setState(() => _guarantor = v!),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
