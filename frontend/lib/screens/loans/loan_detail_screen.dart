import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';

class LoanDetailScreen extends StatelessWidget {
  final Map<String, dynamic> loan;

  const LoanDetailScreen({super.key, required this.loan});

  Color _statusColor(String status) {
    switch (status) {
      case 'auto_approved':
      case 'approved':
        return Colors.green;
      case 'auto_rejected':
      case 'rejected':
        return Colors.redAccent;
      case 'pending_review':
      default:
        return Colors.orange;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'auto_approved':
        return 'Auto Approved';
      case 'approved':
        return 'Approved';
      case 'auto_rejected':
        return 'Auto Rejected';
      case 'rejected':
        return 'Rejected';
      case 'pending_review':
        return 'Pending Review';
      default:
        return status;
    }
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.h5Medium(color: AppColors.gray700)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.h5Medium(color: AppColors.gray900).copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = (loan['status'] ?? 'pending_review').toString();
    final applicant = loan['applicant'] as Map<String, dynamic>? ?? {};
    final review = loan['review'] as Map<String, dynamic>?;
    final riskScore = loan['risk_score'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Detail Pengajuan',
          style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.gray0,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.gray900),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _statusColor(status).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _statusColor(status).withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ID: ${loan['application_id'] ?? '-'}',
                    style: AppTextStyles.h6Regular(color: AppColors.gray700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _statusLabel(status),
                    style: AppTextStyles.h1Bold(color: _statusColor(status)),
                  ),
                  if (riskScore != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Skor Risiko ML: $riskScore (${loan['risk_label'] ?? '-'})',
                      style: AppTextStyles.h5Medium(color: AppColors.gray900),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Rincian Pinjaman',
              style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            _buildRow('Jumlah Pinjaman', '${loan['loan_amount'] ?? '-'}'),
            _buildRow('Tenor', '${loan['duration_months'] ?? '-'} bulan'),
            _buildRow('Tujuan', '${loan['purpose'] ?? '-'}'),
            _buildRow('Rasio Cicilan', '${loan['installment_rate'] ?? '-'}%'),
            const SizedBox(height: 20),
            Text(
              'Ringkasan Pemohon',
              style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(),
            _buildRow('Usia', '${applicant['age'] ?? '-'} tahun'),
            _buildRow('Status Pernikahan', '${applicant['marital_status'] ?? '-'}'),
            _buildRow('Pekerjaan', '${applicant['job_type'] ?? '-'}'),
            _buildRow('Riwayat Kredit', '${applicant['credit_history'] ?? '-'}'),
            if (review != null) ...[
              const SizedBox(height: 20),
              Text(
                'Catatan Credit Analyst',
                style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Divider(),
              _buildRow('Keputusan', '${review['decision'] ?? '-'}'),
              _buildRow('Catatan', '${review['notes'] ?? '-'}'),
            ],
          ],
        ),
      ),
    );
  }
}
