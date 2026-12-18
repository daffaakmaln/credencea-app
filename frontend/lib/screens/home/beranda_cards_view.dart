import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';

class BerandaCardsView extends StatefulWidget {
  final Map<String, dynamic> wallet;
  final Map<String, dynamic>? creditScore;
  final Map<String, dynamic>? monthlySummary;
  final List<Map<String, dynamic>> scheduleEvents;
  final DateTime selectedMonth;
  final ValueChanged<int> onChangeMonth;
  final VoidCallback onViewScoreDetail;

  const BerandaCardsView({
    super.key,
    required this.wallet,
    required this.creditScore,
    required this.monthlySummary,
    required this.scheduleEvents,
    required this.selectedMonth,
    required this.onChangeMonth,
    required this.onViewScoreDetail,
  });

  @override
  State<BerandaCardsView> createState() => _BerandaCardsViewState();
}

class _BerandaCardsViewState extends State<BerandaCardsView> {
  int _selectedCardIndex = 0;
  bool _showAllCards = false;

  static const _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const _cardGradients = [
    [Color(0xFF07051B), Color(0xFF2B4CF2), Color(0xFF6B2CF5)],
    [Color(0xFF07051B), Color(0xFFD97706), Color(0xFF7C3AED)],
    [Color(0xFF07051B), Color(0xFF06B6D4), Color(0xFF22C55E)],
    [Color(0xFF0F172A), Color(0xFF334155), Color(0xFF0EA5E9)],
  ];

  List<Map<String, dynamic>> get _cards {
    final raw = widget.wallet['cards'];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  String _formatRupiah(double value, {bool showDashIfZero = false}) {
    if (showDashIfZero && value == 0) return 'Rp —';
    final intVal = value.round();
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

  String _formatCompactRupiah(double value) {
    if (value >= 1000000) {
      final jt = value / 1000000;
      final str = jt == jt.roundToDouble()
          ? jt.round().toString()
          : jt.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');
      return 'Rp $str jt';
    }
    if (value >= 1000) {
      final rb = value / 1000;
      final str = rb == rb.roundToDouble()
          ? rb.round().toString()
          : rb.toStringAsFixed(1).replaceAll('.', ',');
      return 'Rp $str rb';
    }
    return _formatRupiah(value);
  }

  String _formatUpdatedDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'Diperbarui: —';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return 'Diperbarui: —';
    return 'Diperbarui: ${parsed.day} ${_shortMonths[parsed.month - 1]} ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final safeIndex = _selectedCardIndex.clamp(0, cards.isEmpty ? 0 : cards.length - 1);
    final selectedCard = cards.isNotEmpty ? cards[safeIndex] : <String, dynamic>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCreditScoreCard(),
        const SizedBox(height: 24),
        _buildWalletSection(cards, safeIndex, selectedCard),
        const SizedBox(height: 20),
        _buildLimitCard(selectedCard, safeIndex),
        const SizedBox(height: 20),
        _buildMonthlySummaryCard(cards.length),
        const SizedBox(height: 16),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Tanda — menunjukkan nominal yang belum tersedia.',
              textAlign: TextAlign.center,
              style: AppTextStyles.h5Medium(
                color: AppColors.blueCyan900,
              ).copyWith(height: 18 / 13),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _buildCalendarCard(),
      ],
    );
  }

  Widget _buildCreditScoreCard() {
    final score = widget.creditScore?['score']?.toString() ?? '—';
    final updatedAt = _formatUpdatedDate(widget.creditScore?['updated_at']?.toString());
    final idScore = widget.creditScore?['idscore_category']?.toString() ?? 'Belum tersedia';
    final pefindo = widget.creditScore?['pefindo_category']?.toString() ?? 'Belum tersedia';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.blue100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 124,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Skor kredit',
                  style: AppTextStyles.h4Medium(color: AppColors.blue900),
                ),
                const SizedBox(height: 2),
                Text(
                  score,
                  style: AppTextStyles.h1Bold(color: AppColors.blue900).copyWith(
                    fontSize: 44,
                    height: 50 / 44,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  updatedAt,
                  style: AppTextStyles.h6Regular(
                    color: AppColors.blue800,
                  ).copyWith(height: 14 / 10),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: widget.onViewScoreDetail,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Lihat detail',
                      style: AppTextStyles.h5Medium(color: AppColors.blue700).copyWith(
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.blue700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.blue0,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kategori menurut acuan',
                    style: AppTextStyles.h6Regular(color: AppColors.blue800).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 15 / 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'IdScore / FICO',
                    style: AppTextStyles.h6Regular(color: AppColors.blue800).copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    idScore,
                    style: AppTextStyles.h5Medium(color: AppColors.blue900).copyWith(
                      fontWeight: FontWeight.w600,
                      height: 17 / 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pefindo',
                    style: AppTextStyles.h6Regular(color: AppColors.blue800).copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    pefindo,
                    style: AppTextStyles.h5Medium(color: AppColors.blue900).copyWith(
                      fontWeight: FontWeight.w600,
                      height: 17 / 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWalletSection(
    List<Map<String, dynamic>> cards,
    int selectedIndex,
    Map<String, dynamic> selectedCard,
  ) {
    final cardName = (selectedCard['card_name'] ?? 'Kartu Kredit').toString();
    final masked = (selectedCard['masked_number'] ?? '**** **** **** ----').toString();
    final available = _toDouble(selectedCard['available_limit']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dompet Anda',
          style: AppTextStyles.h3SemiBold(
            color: AppColors.blue900,
          ).copyWith(height: 28 / 20),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 116,
              child: Column(
                children: List.generate(cards.length, (index) {
                  final card = cards[index];
                  final isSelected = index == selectedIndex;
                  return Padding(
                    padding: EdgeInsets.only(bottom: index == cards.length - 1 ? 0 : 10),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedCardIndex = index),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected ? AppColors.blue500 : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: _buildMiniCardVisual(card, index, compact: true),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.gray0,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.blue100),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detail kartu',
                      style: AppTextStyles.h5Medium(color: AppColors.blue900).copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildMiniCardVisual(selectedCard, selectedIndex, compact: false),
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.blue100),
                    const SizedBox(height: 12),
                    Text(
                      cardName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h3SemiBold(
                        color: AppColors.blue900,
                      ).copyWith(fontSize: 18, height: 24 / 18),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      masked,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h5Medium(color: AppColors.blue800),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Saldo',
                      style: AppTextStyles.h5Medium(color: AppColors.blue800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatRupiah(available),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h2SemiBold(
                        color: AppColors.blue900,
                      ).copyWith(fontSize: 20, height: 26 / 20),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniCardVisual(
    Map<String, dynamic> card,
    int index, {
    required bool compact,
  }) {
    final colors = _cardGradients[index % _cardGradients.length];
    final masked = (card['masked_number'] ?? '**** **** **** 0000').toString();
    final holder = (card['holder_name'] ?? 'Pemilik').toString();
    final expiry = (card['expiry_date'] ?? '--/--').toString();

    return AspectRatio(
      aspectRatio: 1.58,
      child: Container(
        padding: EdgeInsets.all(compact ? 7 : 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(compact ? 8 : 11),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(
                  Icons.wifi_rounded,
                  color: Colors.white70,
                  size: compact ? 10 : 14,
                ),
                Text(
                  'VISA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 7 : 10,
                    fontWeight: FontWeight.w800,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
            Text(
              masked,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 7.5 : 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pemilik',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: compact ? 4.5 : 6.5,
                        ),
                      ),
                      Text(
                        holder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 5.5 : 8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Berlaku',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: compact ? 4.5 : 6.5,
                      ),
                    ),
                    Text(
                      expiry,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 5.5 : 8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitCard(Map<String, dynamic> selectedCard, int selectedIndex) {
    final totals = widget.wallet['totals'] as Map<String, dynamic>? ?? const {};
    final totalLimit = _showAllCards
        ? _toDouble(totals['total_limit'])
        : _toDouble(selectedCard['credit_limit']);
    final usedLimit = _showAllCards
        ? _toDouble(totals['total_used'])
        : _toDouble(selectedCard['used_limit']);
    final availableLimit = _showAllCards
        ? _toDouble(totals['total_available'])
        : _toDouble(selectedCard['available_limit']);
    final minPay = _showAllCards
        ? _toDouble(totals['total_min_payment'])
        : _toDouble(selectedCard['min_payment']);

    final ratio = totalLimit > 0 ? (usedLimit / totalLimit).clamp(0.0, 1.0) : 0.0;
    final masked = (selectedCard['masked_number'] ?? '').toString();
    final last4 = masked.length >= 4 ? masked.substring(masked.length - 4) : '----';
    final title = _showAllCards
        ? 'Semua Kartu'
        : (selectedCard['card_name'] ?? 'Kartu Kredit').toString();
    final subtitle = _showAllCards
        ? '${_cards.length} kartu aktif'
        : 'Tingkat ${selectedIndex + 1} •••• $last4';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blue900,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      subtitle,
                      style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildToggleChip(
                      label: 'Terpilih',
                      active: !_showAllCards,
                      onTap: () => setState(() => _showAllCards = false),
                    ),
                    _buildToggleChip(
                      label: 'Semua',
                      active: _showAllCards,
                      onTap: () => setState(() => _showAllCards = true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Sisa limit tersedia',
            style: AppTextStyles.h6Regular(color: AppColors.blueCyan900).copyWith(
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _formatRupiah(availableLimit),
            style: AppTextStyles.h2SemiBold(
              color: AppColors.blue900,
            ).copyWith(fontSize: 22),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              backgroundColor: const Color(0xFFD9D9D9),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.blueCyan300,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildLimitStat('Total limit', _formatCompactRupiah(totalLimit)),
              ),
              Expanded(
                child: _buildLimitStat('Terpakai', _formatCompactRupiah(usedLimit)),
              ),
              Expanded(
                child: _buildLimitStat('Min. bayar', _formatCompactRupiah(minPay)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToggleChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.gray0 : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTextStyles.h6Regular(
            color: active ? AppColors.blue900 : AppColors.blueCyan900,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildLimitStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.h5Medium(
            color: AppColors.blue900,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildMonthlySummaryCard(int fallbackCardCount) {
    final monthName = _monthNames[widget.selectedMonth.month - 1];
    final activeCards = widget.monthlySummary?['active_cards_count'] ?? fallbackCardCount;
    final totalUsage = _toDouble(widget.monthlySummary?['total_usage']);
    final totalPayment = _toDouble(widget.monthlySummary?['total_payment']);
    final totalLimit = _toDouble(widget.monthlySummary?['total_limit']);
    final creditRatio = _toDouble(widget.monthlySummary?['credit_ratio']).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () => widget.onChangeMonth(-1),
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.blue900),
                visualDensity: VisualDensity.compact,
              ),
              Column(
                children: [
                  Text(
                    monthName,
                    style: AppTextStyles.h4Medium(color: AppColors.blue900),
                  ),
                  Text(
                    '$activeCards kartu tersedia',
                    style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
                  ),
                ],
              ),
              IconButton(
                onPressed: () => widget.onChangeMonth(1),
                icon: const Icon(Icons.arrow_forward_rounded, color: AppColors.blue900),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildMonthlyMetricBox(
            label: 'Total pemakaian',
            value: _formatRupiah(totalUsage, showDashIfZero: true),
            icon: Icons.north_east_rounded,
            iconColor: const Color(0xFFDC2626),
          ),
          const SizedBox(height: 14),
          _buildMonthlyMetricBox(
            label: 'Total pembayaran',
            value: _formatRupiah(totalPayment, showDashIfZero: true),
            icon: Icons.south_east_rounded,
            iconColor: const Color(0xFF16A34A),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rasio kredit',
                style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
              ),
              Text(
                'Limit ${_formatRupiah(totalLimit)}',
                style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: creditRatio,
              minHeight: 10,
              backgroundColor: const Color(0xFFD9D9D9),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.blueCyan300,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyMetricBox({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.blueCyan0,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.blueCyan100),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: AppTextStyles.h2SemiBold(color: AppColors.blue900),
          ),
        ],
      ),
    );
  }

  int _isoWeekNumber(DateTime date) {
    final thursday = date.add(Duration(days: 4 - date.weekday));
    final firstJan = DateTime(thursday.year, 1, 1);
    return ((thursday.difference(firstJan).inDays) ~/ 7) + 1;
  }

  Widget _buildCalendarCard() {
    final year = widget.selectedMonth.year;
    final month = widget.selectedMonth.month;
    final monthName = _monthNames[month - 1];

    final dueDays = <int>{};
    for (final ev in widget.scheduleEvents) {
      final parsed = DateTime.tryParse(ev['due_date']?.toString() ?? '');
      if (parsed != null && parsed.year == year && parsed.month == month) {
        dueDays.add(parsed.day);
      }
    }

    final firstDay = DateTime(year, month, 1);
    final leadingDays = firstDay.weekday - 1; // Monday = 1
    final gridStart = firstDay.subtract(Duration(days: leadingDays));
    const weekBadgeColors = [
      AppColors.blueCyan300,
      AppColors.blueCyan400,
      AppColors.blueCyan500,
      AppColors.blueCyan600,
      AppColors.blueCyan700,
      AppColors.blueCyan800,
    ];
    const dayLabels = ['Sn', 'Sl', 'Rb', 'Km', 'Jm', 'Sb', 'Mg'];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        children: [
          Text(
            '$monthName $year',
            style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(width: 24, height: 24),
              ...List.generate(7, (i) {
                final isWeekend = i >= 5;
                return SizedBox(
                  width: 26,
                  height: 24,
                  child: Center(
                    child: Text(
                      dayLabels[i],
                      style: AppTextStyles.h6Regular(
                        color: isWeekend
                            ? const Color(0xFF17A1FA)
                            : AppColors.blueCyan900,
                      ).copyWith(fontSize: 11),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          ...List.generate(6, (weekIdx) {
            final rowStart = gridStart.add(Duration(days: weekIdx * 7));
            final weekNum = _isoWeekNumber(rowStart);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: weekBadgeColors[weekIdx % weekBadgeColors.length],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$weekNum',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  ...List.generate(7, (dayIdx) {
                    final cellDate = rowStart.add(Duration(days: dayIdx));
                    final isCurrentMonth = cellDate.month == month;
                    final isDue = isCurrentMonth && dueDays.contains(cellDate.day);
                    final isWeekend = dayIdx >= 5;

                    return Container(
                      width: 26,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isDue ? AppColors.blueCyan300 : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${cellDate.day}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isDue ? FontWeight.w600 : FontWeight.w400,
                          color: isDue
                              ? Colors.white
                              : !isCurrentMonth
                                  ? AppColors.gray600
                                  : isWeekend
                                      ? const Color(0xFF17A1FA)
                                      : AppColors.blueCyan900,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
