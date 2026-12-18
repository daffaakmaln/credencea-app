import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/wallet_service.dart';
import '../../widgets/custom_button.dart';

class AnalitikTab extends StatefulWidget {
  final List<Map<String, dynamic>> walletCards;
  final VoidCallback onAddCard;

  const AnalitikTab({
    super.key,
    required this.walletCards,
    required this.onAddCard,
  });

  @override
  State<AnalitikTab> createState() => _AnalitikTabState();
}

class _AnalitikTabState extends State<AnalitikTab> {
  int _selectedCardIndex = 0;
  String _selectedFilter = 'all'; // all | supporting | warning
  final Map<String, Map<String, dynamic>> _cache = {};
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchSelectedCardAnalytics();
  }

  @override
  void didUpdateWidget(covariant AnalitikTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.walletCards.length != oldWidget.walletCards.length &&
        widget.walletCards.isNotEmpty) {
      _selectedCardIndex = _selectedCardIndex.clamp(
        0,
        widget.walletCards.length - 1,
      );
      _fetchSelectedCardAnalytics();
    }
  }

  String? get _selectedCardId {
    if (widget.walletCards.isEmpty) return null;
    final idx = _selectedCardIndex.clamp(0, widget.walletCards.length - 1);
    return widget.walletCards[idx]['card_id']?.toString();
  }

  Future<void> _fetchSelectedCardAnalytics({bool force = false}) async {
    final cardId = _selectedCardId;
    if (cardId == null) return;
    if (!force && _cache.containsKey(cardId)) {
      setState(() {
        _error = null;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await WalletService.getCardAnalytics(cardId);
      if (!mounted) return;
      setState(() {
        _cache[cardId] = data;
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

  String _formatRupiah(dynamic value) {
    final num? parsed = value is num
        ? value
        : num.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'Rp —';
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

  @override
  Widget build(BuildContext context) {
    if (widget.walletCards.isEmpty) {
      return _buildEmptyState();
    }

    final cardId = _selectedCardId;
    final data = cardId != null ? _cache[cardId] : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCardSelector(),
        const SizedBox(height: 18),
        if (_isLoading && data == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.blue900),
            ),
          )
        else if (_error != null && data == null)
          _buildErrorCard()
        else if (data != null)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Column(
              key: ValueKey(cardId),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildApprovalSummaryCard(data),
                const SizedBox(height: 20),
                _buildFactorsCard(data),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.blueCyan100,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: SvgPicture.asset(
              'assets/icons/nav_analitik.svg',
              width: 30,
              height: 30,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada analitik kartu',
            textAlign: TextAlign.center,
            style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
          ),
          const SizedBox(height: 8),
          Text(
            'Tambahkan kartu terlebih dahulu untuk melihat faktor penentu persetujuan kredit Anda.',
            textAlign: TextAlign.center,
            style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: 'Tambah kartu',
            width: double.infinity,
            height: 42,
            backgroundColor: AppColors.blueCyan300,
            textColor: AppColors.blue900,
            borderRadius: 16,
            showInnerShadow: false,
            onPressed: widget.onAddCard,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        children: [
          Text(
            'Gagal memuat analitik',
            style: AppTextStyles.h4Medium(color: AppColors.blue900),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? '',
            textAlign: TextAlign.center,
            style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
          ),
          const SizedBox(height: 16),
          CustomButton(
            text: 'Coba Lagi',
            width: double.infinity,
            height: 40,
            backgroundColor: AppColors.blueCyan300,
            textColor: AppColors.blue900,
            borderRadius: 14,
            showInnerShadow: false,
            onPressed: () => _fetchSelectedCardAnalytics(force: true),
          ),
        ],
      ),
    );
  }

  Widget _buildCardSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(widget.walletCards.length, (index) {
          final card = widget.walletCards[index];
          final name = (card['card_name'] ?? 'Kartu ${index + 1}').toString();
          final selected = index == _selectedCardIndex;
          return Padding(
            padding: EdgeInsets.only(right: index == widget.walletCards.length - 1 ? 0 : 8),
            child: GestureDetector(
              onTap: () {
                if (_selectedCardIndex == index) return;
                setState(() => _selectedCardIndex = index);
                _fetchSelectedCardAnalytics();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.blueCyan300 : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Text(
                  name,
                  style: AppTextStyles.h5Medium(
                    color: AppColors.blueCyan900,
                  ).copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildApprovalSummaryCard(Map<String, dynamic> data) {
    final bankName = (data['bank_name'] ?? 'Penerbit Kartu').toString();
    final cardName = (data['card_name'] ?? 'Kartu Kredit').toString();
    final status = (data['status'] ?? 'approved').toString();
    final pct = ((data['approval_percentage'] as num?)?.toDouble() ?? 0.0)
        .clamp(0.0, 100.0);
    final requestedLimit = data['requested_limit'];
    final passedCount = data['passed_count'] ?? 0;
    final warningCount = data['warning_count'] ?? 0;
    final summaryText = (data['summary_text'] ?? '').toString();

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
                      bankName,
                      style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cardName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h4Medium(
                        color: AppColors.blue900,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (status == 'rejected')
                const Icon(
                  Icons.cancel_outlined,
                  color: Color(0xFFB91C1C),
                  size: 36,
                )
              else
                SvgPicture.asset(
                  status == 'approved'
                      ? 'assets/icons/icon_status_approved.svg'
                      : 'assets/icons/icon_status_process.svg',
                  width: 36,
                  height: 36,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.blueCyan0,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.blueCyan100),
            ),
            child: Row(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: pct),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedPct, _) {
                    return SizedBox(
                      width: 88,
                      height: 88,
                      child: CustomPaint(
                        painter: _DonutRingPainter(
                          progress: animatedPct / 100.0,
                          trackColor: AppColors.blueCyan100,
                          progressColor: AppColors.blueCyan300,
                          strokeWidth: 10,
                        ),
                        child: Center(
                          child: Text(
                            '${animatedPct.round()}%',
                            style: AppTextStyles.h3SemiBold(
                              color: AppColors.blue900,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Limit Diajukan',
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatRupiah(requestedLimit),
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blue900,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.gray0,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.gray300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Faktor Lolos : $passedCount',
                              style: AppTextStyles.h6Regular(
                                color: AppColors.blueCyan900,
                              ),
                            ),
                            Text(
                              'Peringatan : $warningCount',
                              style: AppTextStyles.h6Regular(
                                color: AppColors.blueCyan900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (summaryText.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              summaryText,
              style: AppTextStyles.h5Medium(
                color: AppColors.blue900,
              ).copyWith(height: 18 / 13),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFactorsCard(Map<String, dynamic> data) {
    final rawFactors = data['factors'];
    final allFactors = rawFactors is List
        ? rawFactors.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    final supporting =
        allFactors.where((f) => f['type'] == 'supporting').toList();
    final warnings =
        allFactors.where((f) => f['type'] == 'warning').toList();

    final showSupporting =
        _selectedFilter == 'all' || _selectedFilter == 'supporting';
    final showWarnings =
        _selectedFilter == 'all' || _selectedFilter == 'warning';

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
          Text(
            'Faktor Penentu Hasil Kredit',
            style: AppTextStyles.h4Medium(
              color: AppColors.blue900,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            'Perbandingan metrik aktual Anda dan standar bank',
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildFilterPill('Semua Faktor', 'all'),
              const SizedBox(width: 6),
              _buildFilterPill('Penentu', 'supporting'),
              const SizedBox(width: 6),
              _buildFilterPill('Penghambat', 'warning'),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Column(
              key: ValueKey(_selectedFilter),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showSupporting && supporting.isNotEmpty) ...[
                  Text(
                    'Faktor pendukung persetujuan',
                    style: AppTextStyles.h5Medium(
                      color: AppColors.blueCyan900,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  ...supporting.map((f) => _buildFactorItem(f, isWarning: false)),
                ],
                if (showWarnings && warnings.isNotEmpty) ...[
                  if (showSupporting && supporting.isNotEmpty)
                    const SizedBox(height: 8),
                  Text(
                    'Faktor penghambat persetujuan',
                    style: AppTextStyles.h5Medium(
                      color: AppColors.blueCyan900,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  ...warnings.map((f) => _buildFactorItem(f, isWarning: true)),
                ],
                if ((showSupporting && supporting.isEmpty && !showWarnings) ||
                    (showWarnings && warnings.isEmpty && !showSupporting) ||
                    allFactors.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text(
                        'Tidak ada faktor pada kategori ini.',
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String label, String key) {
    final selected = _selectedFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.blueCyan300 : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          label,
          style: AppTextStyles.h5Medium(
            color: AppColors.blueCyan900,
          ).copyWith(fontSize: 12),
        ),
      ),
    );
  }

  Widget _buildFactorItem(
    Map<String, dynamic> factor, {
    required bool isWarning,
  }) {
    final title = (factor['title'] ?? '-').toString();
    final actual = (factor['actual'] ?? '-').toString();
    final standard = (factor['bank_standard'] ?? '-').toString();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.blueCyan0,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gray300),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isWarning)
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFEA580C),
                    size: 30,
                  )
                else
                  SvgPicture.asset(
                    'assets/icons/icon_status_approved.svg',
                    width: 28,
                    height: 28,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.h5Medium(
                      color: AppColors.blue900,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Aktual: $actual',
              style: AppTextStyles.h6Regular(
                color: AppColors.blueCyan900,
              ).copyWith(fontSize: 11, height: 1.4),
            ),
            Text(
              'Standar Bank: $standard',
              style: AppTextStyles.h6Regular(
                color: AppColors.blueCyan900,
              ).copyWith(fontSize: 11, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  _DonutRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
