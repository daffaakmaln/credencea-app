import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../services/loan_service.dart';
import '../../widgets/custom_button.dart';
import '../auth/welcome_screen.dart';
import '../loans/loan_application_screen.dart';
import '../loans/loan_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _loans = [];
  bool _isLoading = true;
  String? _error;
  String _selectedFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        AuthService.getMe(),
        LoanService.getMyLoans(),
      ]);
      if (!mounted) return;
      setState(() {
        _user = results[0] as Map<String, dynamic>;
        _loans = results[1] as List<Map<String, dynamic>>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Logout'),
        content: const Text('Apakah Anda yakin ingin keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await AuthService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'auto_approved':
      case 'approved':
        return Colors.green;
      case 'auto_rejected':
      case 'rejected':
        return Colors.redAccent;
      default:
        return Colors.orange;
    }
  }

  bool _matchesFilter(String status) {
    switch (_selectedFilter) {
      case 'approved':
        return status == 'approved' || status == 'auto_approved';
      case 'rejected':
        return status == 'rejected' || status == 'auto_rejected';
      case 'review':
        return status != 'approved' &&
            status != 'auto_approved' &&
            status != 'rejected' &&
            status != 'auto_rejected';
      default:
        return true;
    }
  }

  List<Map<String, dynamic>> get _filteredLoans {
    return _loans
        .where((loan) => _matchesFilter((loan['status'] ?? 'pending_review').toString()))
        .toList();
  }

  Widget _buildSummaryCard() {
    final approvedLoans = _loans.where((l) {
      final s = (l['status'] ?? '').toString();
      return s == 'approved' || s == 'auto_approved';
    }).toList();
    final reviewCount = _loans.where((l) {
      final s = (l['status'] ?? 'pending_review').toString();
      return s != 'approved' &&
          s != 'auto_approved' &&
          s != 'rejected' &&
          s != 'auto_rejected';
    }).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.blue900.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.blue900.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          _summaryItem('Total', '${_loans.length}', AppColors.blue900),
          _summaryItem('Disetujui', '${approvedLoans.length}', Colors.green),
          _summaryItem('Review', '$reviewCount', Colors.orange),
        ],
      ),
    );
  }

  Widget _summaryItem(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.h4Medium(color: color).copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.h6Regular(color: AppColors.gray700),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    const filters = [
      ('all', 'Semua'),
      ('approved', 'Disetujui'),
      ('review', 'Review'),
      ('rejected', 'Ditolak'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((entry) {
          final key = entry.$1;
          final label = entry.$2;
          final selected = _selectedFilter == key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: selected,
              selectedColor: AppColors.blueCyan500.withValues(alpha: 0.18),
              labelStyle: AppTextStyles.h6Regular(
                color: selected ? AppColors.blue900 : AppColors.gray700,
              ).copyWith(fontWeight: selected ? FontWeight.bold : FontWeight.normal),
              onSelected: (_) => setState(() => _selectedFilter = key),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Credencea',
          style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.gray0,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: AppColors.gray900),
            tooltip: 'Logout',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h5Medium(color: Colors.redAccent),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loadData,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView(
                      padding: const EdgeInsets.all(24.0),
                      children: [
                        Text(
                          'Halo, ${_user?['full_name'] ?? 'User'}',
                          style: AppTextStyles.h1Bold(color: AppColors.blue900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_user?['email'] ?? ''} • Role: ${_user?['role'] ?? 'user'}',
                          style: AppTextStyles.h5Medium(color: AppColors.gray700),
                        ),
                        const SizedBox(height: 20),
                        CustomButton(
                          text: 'Ajukan Pinjaman Baru',
                          onPressed: () async {
                            final created = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoanApplicationScreen(),
                              ),
                            );
                            if (created == true) {
                              _loadData();
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                        _buildSummaryCard(),
                        const SizedBox(height: 20),
                        Text(
                          'Riwayat Pengajuan (${_filteredLoans.length})',
                          style: AppTextStyles.h4Medium(color: AppColors.blue900).copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildFilterChips(),
                        const SizedBox(height: 12),
                        if (_filteredLoans.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.gray0,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              _loans.isEmpty
                                  ? 'Belum ada pengajuan pinjaman.'
                                  : 'Tidak ada pengajuan untuk filter ini.',
                              style: AppTextStyles.h5Medium(color: AppColors.gray700),
                            ),
                          )
                        else
                          ..._filteredLoans.map((loan) {
                            final status = (loan['status'] ?? 'pending_review').toString();
                            final color = _statusColor(status);
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ListTile(
                                title: Text(
                                  '${loan['purpose'] ?? 'Pinjaman'} • ${loan['loan_amount']}',
                                  style: AppTextStyles.h5Medium(color: AppColors.gray900)
                                      .copyWith(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  'ID: ${loan['application_id']} • Tenor: ${loan['duration_months']} bln',
                                  style: AppTextStyles.h6Regular(color: AppColors.gray700),
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    status,
                                    style: AppTextStyles.h6Regular(color: color).copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => LoanDetailScreen(loan: loan),
                                    ),
                                  );
                                },
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
      ),
    );
  }
}
