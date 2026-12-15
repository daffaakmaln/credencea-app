import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../services/loan_service.dart';
import '../auth/welcome_screen.dart';
import '../loans/loan_application_screen.dart';
import '../loans/loan_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Semantic status colors with >= 4.5:1 contrast on light surfaces
  static const Color _successColor = Color(0xFF15803D);
  static const Color _successBg = Color(0xFFDCFCE7);
  static const Color _warningColor = Color(0xFFB45309);
  static const Color _warningBg = Color(0xFFFEF3C7);
  static const Color _dangerColor = Color(0xFFB91C1C);
  static const Color _dangerBg = Color(0xFFFEE2E2);
  static const Color _inkPrimary = Color(0xFF0F172A);
  static const Color _inkSecondary = Color(0xFF475569);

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

  Future<void> _openLoanApplication() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoanApplicationScreen()),
    );
    if (created == true) {
      _loadData();
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Konfirmasi Logout',
          style: AppTextStyles.h3SemiBold(color: _inkPrimary),
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun Credencea?',
          style: AppTextStyles.h4Medium(color: _inkSecondary),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: _inkSecondary,
              minimumSize: const Size(72, 44),
            ),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: _dangerColor,
              foregroundColor: Colors.white,
              minimumSize: const Size(88, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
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

  ({Color fg, Color bg, IconData icon, String label}) _statusMeta(
    String status,
  ) {
    switch (status) {
      case 'auto_approved':
        return (
          fg: _successColor,
          bg: _successBg,
          icon: Icons.verified_rounded,
          label: 'Auto-Approved',
        );
      case 'approved':
        return (
          fg: _successColor,
          bg: _successBg,
          icon: Icons.check_circle_rounded,
          label: 'Disetujui',
        );
      case 'auto_rejected':
      case 'rejected':
        return (
          fg: _dangerColor,
          bg: _dangerBg,
          icon: Icons.cancel_rounded,
          label: 'Ditolak',
        );
      default:
        return (
          fg: _warningColor,
          bg: _warningBg,
          icon: Icons.schedule_rounded,
          label: 'Dalam Review',
        );
    }
  }

  bool _matchesFilter(String status, String filterKey) {
    switch (filterKey) {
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

  int _countForFilter(String filterKey) {
    return _loans
        .where(
          (loan) => _matchesFilter(
            (loan['status'] ?? 'pending_review').toString(),
            filterKey,
          ),
        )
        .length;
  }

  List<Map<String, dynamic>> get _filteredLoans {
    return _loans
        .where(
          (loan) => _matchesFilter(
            (loan['status'] ?? 'pending_review').toString(),
            _selectedFilter,
          ),
        )
        .toList();
  }

  double get _totalApprovedAmount {
    double total = 0;
    for (final loan in _loans) {
      final status = (loan['status'] ?? '').toString();
      if (status == 'approved' || status == 'auto_approved') {
        final raw = loan['loan_amount'];
        if (raw is num) {
          total += raw.toDouble();
        } else if (raw != null) {
          total += double.tryParse(raw.toString()) ?? 0;
        }
      }
    }
    return total;
  }

  String _formatAmount(dynamic value) {
    final num? parsed = value is num
        ? value
        : num.tryParse(value?.toString() ?? '');
    if (parsed == null) return value?.toString() ?? '-';
    final intVal = parsed.round();
    final digits = intVal.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write('.');
      }
    }
    final sign = intVal < 0 ? '-' : '';
    return '${sign}Rp $buffer';
  }

  String _userInitials() {
    final name = (_user?['full_name'] ?? 'U').toString().trim();
    if (name.isEmpty) return 'U';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Widget _buildHeader() {
    final fullName = (_user?['full_name'] ?? 'Pengguna').toString();
    final role = (_user?['role'] ?? 'user').toString().toUpperCase();

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.blue900,
            borderRadius: BorderRadius.circular(14),
          ),
          alignment: Alignment.center,
          child: Text(
            _userInitials(),
            style: AppTextStyles.h4Medium(
              color: Colors.white,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selamat datang,',
                style: AppTextStyles.h5Medium(color: _inkSecondary),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3SemiBold(
                        color: _inkPrimary,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blue100.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      role,
                      style: AppTextStyles.h6Regular(
                        color: AppColors.blue900,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _handleLogout,
          tooltip: 'Logout',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _inkPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.gray300),
            ),
          ),
          icon: const Icon(Icons.logout_rounded, size: 20),
        ),
      ],
    );
  }

  Widget _buildHeroWalletCard() {
    final approvedCount = _countForFilter('approved');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.blue900, AppColors.blue700],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue900.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 14,
                      color: AppColors.blueCyan100,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Credencea Credit Wallet',
                      style: AppTextStyles.h6Regular(
                        color: Colors.white,
                      ).copyWith(fontWeight: FontWeight.w600, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '$approvedCount aktif',
                style: AppTextStyles.h5Medium(
                  color: AppColors.blue100,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Total Kredit Disetujui',
            style: AppTextStyles.h5Medium(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatAmount(_totalApprovedAmount),
            style: AppTextStyles.h2SemiBold(
              color: Colors.white,
            ).copyWith(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            (_user?['email'] ?? '').toString(),
            style: AppTextStyles.h5Medium(
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: _openLoanApplication,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.blue900,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: AppTextStyles.h4Medium(
                  color: AppColors.blue900,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              label: const Text('Ajukan Pinjaman Baru'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryMetrics() {
    final approvedCount = _countForFilter('approved');
    final reviewCount = _countForFilter('review');

    return Row(
      children: [
        Expanded(
          child: _metricCard(
            label: 'Total',
            value: '${_loans.length}',
            icon: Icons.receipt_long_rounded,
            iconColor: AppColors.blue800,
            iconBg: AppColors.blue0,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _metricCard(
            label: 'Disetujui',
            value: '$approvedCount',
            icon: Icons.check_circle_outline_rounded,
            iconColor: _successColor,
            iconBg: _successBg,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _metricCard(
            label: 'Review',
            value: '$reviewCount',
            icon: Icons.schedule_rounded,
            iconColor: _warningColor,
            iconBg: _warningBg,
          ),
        ),
      ],
    );
  }

  Widget _metricCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: AppTextStyles.h3SemiBold(
              color: _inkPrimary,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.h5Medium(
              color: _inkSecondary,
            ).copyWith(fontSize: 12),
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
          final count = _countForFilter(key);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: selected,
              showCheckmark: false,
              backgroundColor: Colors.white,
              selectedColor: AppColors.blue900,
              side: BorderSide(
                color: selected ? AppColors.blue900 : AppColors.gray300,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.h5Medium(
                      color: selected ? Colors.white : _inkPrimary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.2)
                          : AppColors.gray200,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      style: AppTextStyles.h6Regular(
                        color: selected ? Colors.white : _inkSecondary,
                      ).copyWith(fontWeight: FontWeight.w700, fontSize: 11),
                    ),
                  ),
                ],
              ),
              onSelected: (_) => setState(() => _selectedFilter = key),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isTrulyEmpty = _loans.isEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.blue0,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              size: 28,
              color: AppColors.blue800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isTrulyEmpty
                ? 'Belum ada pengajuan pinjaman'
                : 'Tidak ada pengajuan di filter ini',
            textAlign: TextAlign.center,
            style: AppTextStyles.h4Medium(
              color: _inkPrimary,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            isTrulyEmpty
                ? 'Ajukan pinjaman pertama Anda untuk mendapatkan evaluasi risiko kredit otomatis.'
                : 'Coba pilih filter status lain untuk melihat riwayat pengajuan Anda.',
            textAlign: TextAlign.center,
            style: AppTextStyles.h5Medium(color: _inkSecondary),
          ),
          if (isTrulyEmpty) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _openLoanApplication,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.blue900,
                side: const BorderSide(color: AppColors.blue900),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Mulai Pengajuan'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoanCard(Map<String, dynamic> loan) {
    final status = (loan['status'] ?? 'pending_review').toString();
    final meta = _statusMeta(status);
    final purpose = (loan['purpose'] ?? 'Pinjaman').toString();
    final appId = loan['application_id']?.toString() ?? '-';
    final tenor = loan['duration_months']?.toString() ?? '-';

    return Padding(
      key: ValueKey(appId),
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => LoanDetailScreen(loan: loan)),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gray300),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: meta.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(meta.icon, color: meta.fg, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatAmount(loan['loan_amount']),
                        style: AppTextStyles.h4Medium(
                          color: _inkPrimary,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$purpose • Tenor $tenor bln',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h5Medium(color: _inkSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ID #$appId',
                        style: AppTextStyles.h6Regular(
                          color: AppColors.gray900,
                        ).copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: meta.bg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        meta.label,
                        style: AppTextStyles.h6Regular(
                          color: meta.fg,
                        ).copyWith(fontWeight: FontWeight.w700, fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.gray800,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.gray300),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _dangerBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  color: _dangerColor,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Gagal Memuat Data',
                style: AppTextStyles.h3SemiBold(color: _inkPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTextStyles.h5Medium(color: _inkSecondary),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _loadData,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue900,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba Lagi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gray200,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.blue900),
              )
            : _error != null
            ? _buildErrorState()
            : RefreshIndicator(
                color: AppColors.blue900,
                onRefresh: _loadData,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontalPadding = constraints.maxWidth > 600
                        ? (constraints.maxWidth - 560) / 2
                        : 20.0;
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        16,
                        horizontalPadding,
                        32,
                      ),
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 20),
                        _buildHeroWalletCard(),
                        const SizedBox(height: 20),
                        _buildSummaryMetrics(),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Riwayat Pengajuan',
                              style: AppTextStyles.h3SemiBold(
                                color: _inkPrimary,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${_filteredLoans.length} item',
                              style: AppTextStyles.h5Medium(
                                color: _inkSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildFilterChips(),
                        const SizedBox(height: 16),
                        if (_filteredLoans.isEmpty)
                          _buildEmptyState()
                        else
                          ..._filteredLoans.map(_buildLoanCard),
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }
}
