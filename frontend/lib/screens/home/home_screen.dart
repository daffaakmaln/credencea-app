import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/auth_service.dart';
import '../../services/loan_service.dart';
import '../../services/wallet_service.dart';
import '../../widgets/custom_button.dart';
import '../auth/welcome_screen.dart';
import '../loans/loan_application_screen.dart';
import '../loans/loan_detail_screen.dart';
import 'analitik_tab.dart';
import 'beranda_cards_view.dart';
import 'otomatis_tab.dart';
import 'riwayat_tab.dart';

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
  static const Color _toggleTrackColor = Color(0xFFD9D9D9);

  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _loans = [];
  Map<String, dynamic>? _wallet;
  Map<String, dynamic>? _creditScore;
  Map<String, dynamic>? _monthlySummary;
  List<Map<String, dynamic>> _scheduleEvents = [];
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  bool _isLoading = true;
  String? _error;
  String _selectedFilter = 'all';
  int _selectedTabIndex = 0;
  bool _isDarkMode = false;

  String _formatMonthParam(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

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
    final monthParam = _formatMonthParam(_selectedMonth);
    try {
      final results = await Future.wait([
        AuthService.getMe(),
        LoanService.getMyLoans(),
        WalletService.getWallet().catchError((_) => <String, dynamic>{}),
        WalletService.getCreditScore().catchError((_) => null),
        WalletService.getMonthlySummary(monthParam).catchError((_) => <String, dynamic>{}),
        WalletService.getPaymentSchedule(monthParam).catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final scheduleMap = results[5] as Map<String, dynamic>;
      final rawEvents = scheduleMap['events'];
      setState(() {
        _user = results[0] as Map<String, dynamic>;
        _loans = results[1] as List<Map<String, dynamic>>;
        final walletMap = results[2] as Map<String, dynamic>;
        _wallet = walletMap.isNotEmpty ? walletMap : null;
        _creditScore = results[3] as Map<String, dynamic>?;
        final summaryMap = results[4] as Map<String, dynamic>;
        _monthlySummary = summaryMap.isNotEmpty ? summaryMap : null;
        _scheduleEvents = rawEvents is List
            ? rawEvents.whereType<Map<String, dynamic>>().toList()
            : [];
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

  Future<void> _changeMonth(int delta) async {
    final nextMonth = DateTime(_selectedMonth.year, _selectedMonth.month + delta, 1);
    setState(() => _selectedMonth = nextMonth);
    final monthParam = _formatMonthParam(nextMonth);
    try {
      final results = await Future.wait([
        WalletService.getMonthlySummary(monthParam).catchError((_) => <String, dynamic>{}),
        WalletService.getPaymentSchedule(monthParam).catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final summaryMap = results[0];
      final scheduleMap = results[1];
      final rawEvents = scheduleMap['events'];
      setState(() {
        if (summaryMap.isNotEmpty) _monthlySummary = summaryMap;
        _scheduleEvents = rawEvents is List
            ? rawEvents.whereType<Map<String, dynamic>>().toList()
            : [];
      });
    } catch (_) {}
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
          style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
        ),
        content: Text(
          'Apakah Anda yakin ingin keluar dari akun Credencea?',
          style: AppTextStyles.h4Medium(color: AppColors.blueCyan900),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.blueCyan900,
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

  Map<String, dynamic>? get _latestLoanWithScore {
    for (final loan in _loans) {
      if (loan['risk_score'] != null) return loan;
    }
    return null;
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

  String _displayFirstName() {
    final fullName = (_user?['full_name'] ?? '').toString().trim();
    if (fullName.isEmpty) return 'Pengguna';
    return fullName.split(RegExp(r'\s+')).first;
  }

  Widget _buildHeader() {
    final displayName = _displayFirstName();
    late final String headerTitle;
    late final String headerSubtitle;
    switch (_selectedTabIndex) {
      case 1:
        headerTitle = 'Riwayat';
        headerSubtitle = 'Status pengajuan kredit & kartu';
        break;
      case 2:
        headerTitle = 'Analitik';
        headerSubtitle = 'Analisis faktor penentu persetujuan kredit';
        break;
      case 3:
        headerTitle = 'Otomatis';
        headerSubtitle = 'Bayar tagihan otomatis dari kartu debit';
        break;
      default:
        headerTitle = 'Halo, $displayName';
        headerSubtitle = 'Ringkasan keuangan Anda';
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: PopupMenuButton<String>(
            tooltip: 'Menu akun',
            offset: const Offset(0, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              if (value == 'logout') {
                _handleLogout();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (_user?['full_name'] ?? 'Pengguna').toString(),
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blue900,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    if ((_user?['email'] ?? '').toString().isNotEmpty)
                      Text(
                        (_user?['email'] ?? '').toString(),
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: _dangerColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Logout',
                      style: AppTextStyles.h5Medium(color: _dangerColor),
                    ),
                  ],
                ),
              ),
            ],
            child: Row(
              children: [
                SvgPicture.asset(
                  'assets/icons/avatar_placeholder.svg',
                  width: 50,
                  height: 50,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              headerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.h3SemiBold(
                                color: AppColors.blue900,
                              ).copyWith(height: 28 / 20),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SvgPicture.asset(
                            'assets/icons/icon_chevron_down.svg',
                            width: 24,
                            height: 24,
                          ),
                        ],
                      ),
                      Text(
                        headerSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blueCyan900,
                        ).copyWith(height: 18 / 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        _buildThemeToggle(),
      ],
    );
  }

  Widget _buildThemeToggle() {
    return GestureDetector(
      onTap: () => setState(() => _isDarkMode = !_isDarkMode),
      child: Container(
        width: 72,
        height: 34,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: _toggleTrackColor,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              alignment: _isDarkMode
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Container(
                width: 39,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.gray0,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SvgPicture.asset(
                    'assets/icons/icon_sun.svg',
                    width: 24,
                    height: 24,
                  ),
                  SvgPicture.asset(
                    'assets/icons/icon_moon.svg',
                    width: 19,
                    height: 19,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditScoreCard() {
    final scoredLoan = _latestLoanWithScore;
    final hasScore = scoredLoan != null;
    final scoreValue = hasScore
        ? '${scoredLoan['risk_score']} (${scoredLoan['risk_label'] ?? '-'})'
        : 'Belum tersedia';
    final description = hasScore
        ? 'Skor berdasarkan evaluasi risiko kredit pengajuan terakhir Anda.'
        : 'Skor akan muncul setelah data kredit Anda tersedia.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Skor kredit',
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(height: 18 / 13),
          ),
          const SizedBox(height: 4),
          Text(
            scoreValue,
            style: AppTextStyles.h4Medium(
              color: AppColors.blue900,
            ).copyWith(height: 24 / 16),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(height: 18 / 13),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dompet Anda',
          style: AppTextStyles.h3SemiBold(
            color: AppColors.blue900,
          ).copyWith(height: 28 / 20),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          decoration: BoxDecoration(
            color: AppColors.gray0,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              InkWell(
                onTap: _openLoanApplication,
                borderRadius: BorderRadius.circular(9999),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: AppColors.blueCyan100,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: SvgPicture.asset(
                    'assets/icons/icon_add.svg',
                    width: 24,
                    height: 24,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _loans.isEmpty
                    ? 'Belum ada kartu'
                    : '${_loans.length} Pengajuan Aktif',
                textAlign: TextAlign.center,
                style: AppTextStyles.h4Medium(
                  color: AppColors.blue900,
                ).copyWith(height: 24 / 16),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  _loans.isEmpty
                      ? 'Tambahkan kartu pertama Anda untuk mulai memantau limit dan tagihan.'
                      : 'Ajukan pinjaman baru atau buka tab Riwayat untuk melihat detail pengajuan Anda.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h5Medium(
                    color: AppColors.blueCyan900,
                  ).copyWith(height: 18 / 13),
                ),
              ),
              const SizedBox(height: 28),
              CustomButton(
                text: 'Tambah kartu',
                width: double.infinity,
                height: 42,
                backgroundColor: AppColors.blueCyan300,
                textColor: AppColors.blue900,
                borderRadius: 16,
                showInnerShadow: false,
                onPressed: _openLoanApplication,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlySummaryCard() {
    final totalUsageText = _formatAmount(_totalApprovedAmount);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan bulan ini',
            style: AppTextStyles.h4Medium(
              color: AppColors.blue900,
            ).copyWith(height: 24 / 16),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total pemakaian',
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blueCyan900,
                      ).copyWith(height: 18 / 13),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      totalUsageText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3SemiBold(
                        color: AppColors.blue900,
                      ).copyWith(height: 28 / 20),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total pembayaran',
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blueCyan900,
                      ).copyWith(height: 18 / 13),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Rp 0',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3SemiBold(
                        color: AppColors.blue900,
                      ).copyWith(height: 28 / 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Center(
            child: Text(
              _loans.isEmpty
                  ? 'Belum ada aktivitas bulan ini.'
                  : '${_loans.length} aktivitas pengajuan tercatat.',
              textAlign: TextAlign.center,
              style: AppTextStyles.h5Medium(
                color: AppColors.blueCyan900,
              ).copyWith(height: 18 / 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBerandaContent() {
    final hasCards = _wallet?['has_cards'] == true &&
        (_wallet?['cards'] is List) &&
        (_wallet!['cards'] as List).isNotEmpty;

    if (hasCards) {
      return BerandaCardsView(
        wallet: _wallet!,
        creditScore: _creditScore,
        monthlySummary: _monthlySummary,
        scheduleEvents: _scheduleEvents,
        selectedMonth: _selectedMonth,
        onChangeMonth: _changeMonth,
        onViewScoreDetail: () => setState(() => _selectedTabIndex = 2),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCreditScoreCard(),
        const SizedBox(height: 30),
        _buildWalletSection(),
        const SizedBox(height: 30),
        _buildMonthlySummaryCard(),
      ],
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
              backgroundColor: AppColors.gray0,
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
                      color: selected ? AppColors.gray0 : AppColors.blue900,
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
                          ? AppColors.gray0.withValues(alpha: 0.2)
                          : AppColors.blueCyan0,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$count',
                      style: AppTextStyles.h6Regular(
                        color: selected
                            ? AppColors.gray0
                            : AppColors.blueCyan900,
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
        color: AppColors.gray0,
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
                          color: AppColors.blue900,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$purpose • Tenor $tenor bln',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blueCyan900,
                        ),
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

  Widget _buildRiwayatContent() {
    final rawCards = _wallet?['cards'];
    final walletCards = rawCards is List
        ? rawCards.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    return RiwayatTab(
      loans: _loans,
      walletCards: walletCards,
      onAddCard: _openLoanApplication,
      onOpenLoanDetail: (loan) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => LoanDetailScreen(loan: loan)),
        );
      },
    );
  }

  Widget _buildAnalitikContent() {
    final rawCards = _wallet?['cards'];
    final walletCards = rawCards is List
        ? rawCards.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    return AnalitikTab(
      walletCards: walletCards,
      onAddCard: _openLoanApplication,
    );
  }

  Widget _metricCard({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
          ),
        ],
      ),
    );
  }

  Widget _buildOtomatisContent() {
    final rawCards = _wallet?['cards'];
    final walletCards = rawCards is List
        ? rawCards.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    return OtomatisTab(
      walletCards: walletCards,
      onAddCard: _openLoanApplication,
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
            color: AppColors.gray0,
            borderRadius: BorderRadius.circular(16),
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
                style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: 'Coba Lagi',
                width: double.infinity,
                height: 44,
                backgroundColor: AppColors.blueCyan300,
                textColor: AppColors.blue900,
                borderRadius: 16,
                showInnerShadow: false,
                onPressed: _loadData,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    const items = [
      ('Beranda', 'assets/icons/nav_beranda.svg'),
      ('Riwayat', 'assets/icons/nav_riwayat.svg'),
      ('Analitik', 'assets/icons/nav_analitik.svg'),
      ('Otomatis', 'assets/icons/nav_otomatis.svg'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.gray0,
        border: Border(
          top: BorderSide(color: AppColors.gray300, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: List.generate(items.length, (index) {
                final (label, iconAsset) = items[index];
                final selected = _selectedTabIndex == index;

                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: index == items.length - 1 ? 0 : 8,
                    ),
                    child: Material(
                      color: selected ? AppColors.blueCyan100 : AppColors.gray0,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedTabIndex = index),
                        child: SizedBox(
                          height: 52,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SvgPicture.asset(
                                iconAsset,
                                width: 20,
                                height: 20,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.h5Medium(
                                  color: AppColors.blueCyan900,
                                ).copyWith(height: 18 / 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.blueCyan0,
      bottomNavigationBar: _buildBottomNavigation(),
      body: SafeArea(
        bottom: false,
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
                        ? (constraints.maxWidth - 520) / 2
                        : 34.0;
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        24,
                        horizontalPadding,
                        28,
                      ),
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 30),
                        if (_selectedTabIndex == 0)
                          _buildBerandaContent()
                        else if (_selectedTabIndex == 1)
                          _buildRiwayatContent()
                        else if (_selectedTabIndex == 2)
                          _buildAnalitikContent()
                        else
                          _buildOtomatisContent(),
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }
}
