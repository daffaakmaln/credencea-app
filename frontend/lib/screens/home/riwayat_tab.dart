import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../widgets/custom_button.dart';

class RiwayatTab extends StatefulWidget {
  final List<Map<String, dynamic>> loans;
  final List<Map<String, dynamic>> walletCards;
  final VoidCallback onAddCard;
  final ValueChanged<Map<String, dynamic>> onOpenLoanDetail;

  const RiwayatTab({
    super.key,
    required this.loans,
    required this.walletCards,
    required this.onAddCard,
    required this.onOpenLoanDetail,
  });

  @override
  State<RiwayatTab> createState() => _RiwayatTabState();
}

class _RiwayatTabState extends State<RiwayatTab> {
  String _selectedCardId = 'all';
  String _selectedStatus = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isApproved(String status) =>
      status == 'approved' || status == 'auto_approved';

  bool _isRejected(String status) =>
      status == 'rejected' || status == 'auto_rejected';

  bool _isInProgress(String status) =>
      !_isApproved(status) && !_isRejected(status);

  Map<String, dynamic>? _matchedCard(Map<String, dynamic> loan) {
    final appId = loan['application_id']?.toString();
    final targetCardId = loan['target_card_id']?.toString();
    for (final card in widget.walletCards) {
      if (targetCardId != null && card['card_id']?.toString() == targetCardId) {
        return card;
      }
      if (appId != null && card['application_id']?.toString() == appId) {
        return card;
      }
    }
    return null;
  }

  String _loanTitle(Map<String, dynamic> loan) {
    final card = _matchedCard(loan);
    if (card != null && (card['card_name'] ?? '').toString().isNotEmpty) {
      return card['card_name'].toString();
    }
    final purpose = (loan['purpose'] ?? '').toString().trim();
    if (purpose.isNotEmpty) return purpose;
    return 'Pengajuan Kartu Kredit';
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '—';
    return '${parsed.day} ${_monthNames[parsed.month - 1]} ${parsed.year}';
  }

  String _formatAmount(dynamic value) {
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

  List<Map<String, dynamic>> get _filteredLoans {
    final q = _searchQuery.trim().toLowerCase();
    return widget.loans.where((loan) {
      final status = (loan['status'] ?? 'pending_review').toString();

      if (_selectedCardId != 'all') {
        final card = _matchedCard(loan);
        if (card == null || card['card_id']?.toString() != _selectedCardId) {
          return false;
        }
      }

      if (_selectedStatus == 'process' && !_isInProgress(status)) {
        return false;
      }
      if (_selectedStatus == 'approved' && !_isApproved(status)) {
        return false;
      }

      if (q.isNotEmpty) {
        final title = _loanTitle(loan).toLowerCase();
        final purpose = (loan['purpose'] ?? '').toString().toLowerCase();
        final appId = (loan['application_id'] ?? '').toString().toLowerCase();
        if (!title.contains(q) && !purpose.contains(q) && !appId.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isEmpty = widget.loans.isEmpty;
    final approvedCount = widget.loans
        .where((l) => _isApproved((l['status'] ?? '').toString()))
        .length;
    final processCount = widget.loans
        .where((l) => _isInProgress((l['status'] ?? '').toString()))
        .length;

    if (isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSummaryCard(
            isEmpty: true,
            approvedCount: 0,
            processCount: 0,
            updatedLabel: 'Belum ada pengajuan',
          ),
          const SizedBox(height: 46),
          _buildEmptyCardState(),
        ],
      );
    }

    final latestDate = widget.loans.first['created_at']?.toString();
    final filtered = _filteredLoans;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.walletCards.isNotEmpty) ...[
          _buildCardFilterRow(),
          const SizedBox(height: 18),
        ],
        _buildSummaryCard(
          isEmpty: false,
          approvedCount: approvedCount,
          processCount: processCount,
          updatedLabel: 'Diperbarui: ${_formatDate(latestDate)}',
        ),
        const SizedBox(height: 18),
        _buildSearchField(),
        const SizedBox(height: 18),
        _buildStatusFilterRow(),
        const SizedBox(height: 18),
        if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            decoration: BoxDecoration(
              color: AppColors.gray0,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gray300),
            ),
            child: Column(
              children: [
                Text(
                  'Tidak ada pengajuan yang cocok',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h4Medium(color: AppColors.blue900),
                ),
                const SizedBox(height: 8),
                Text(
                  'Coba ubah filter kartu, status, atau kata kunci pencarian.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
                ),
              ],
            ),
          )
        else
          ...filtered.map(_buildApplicationCard),
      ],
    );
  }

  Widget _buildCardFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildPillTab(
            label: 'Semua kartu',
            selected: _selectedCardId == 'all',
            onTap: () => setState(() => _selectedCardId = 'all'),
          ),
          ...widget.walletCards.map((card) {
            final id = card['card_id']?.toString() ?? '';
            final name = (card['card_name'] ?? 'Kartu').toString();
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: _buildPillTab(
                label: name,
                selected: _selectedCardId == id,
                onTap: () => setState(() => _selectedCardId = id),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStatusFilterRow() {
    const items = [
      ('all', 'Semua'),
      ('process', 'Dalam proses'),
      ('approved', 'Disetujui'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(items.length, (i) {
        final (key, label) = items[i];
        return Padding(
          padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
          child: _buildPillTab(
            label: label,
            selected: _selectedStatus == key,
            onTap: () => setState(() => _selectedStatus = key),
          ),
        );
      }),
    );
  }

  Widget _buildPillTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.blueCyan300 : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          label,
          style: AppTextStyles.h5Medium(
            color: AppColors.blueCyan900,
          ).copyWith(height: 18 / 13),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gray300),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        style: AppTextStyles.h5Medium(color: AppColors.blue900),
        decoration: InputDecoration(
          hintText: 'Cari bank, kartu, atau pengajuan',
          hintStyle: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.gray900,
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard({
    required bool isEmpty,
    required int approvedCount,
    required int processCount,
    required String updatedLabel,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.gray0,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.gray300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan\npengajuan kredit',
            style: AppTextStyles.h4Medium(
              color: AppColors.blue900,
            ).copyWith(height: 24 / 16),
          ),
          const SizedBox(height: 2),
          Text(
            updatedLabel,
            style: AppTextStyles.h6Regular(
              color: AppColors.blueCyan900,
            ).copyWith(height: 14 / 10),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildStatusTile(
                  label: 'Disetujui',
                  count: approvedCount,
                  unit: 'kartu',
                  iconAsset: 'assets/icons/icon_status_approved.svg',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatusTile(
                  label: 'Proses',
                  count: processCount,
                  unit: isEmpty ? 'kartu' : 'ditinjau',
                  iconAsset: 'assets/icons/icon_status_process.svg',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTile({
    required String label,
    required int count,
    required String unit,
    required String iconAsset,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(19, 17, 19, 13),
      decoration: BoxDecoration(
        color: AppColors.blueCyan100,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.h5Medium(
                  color: AppColors.blueCyan900,
                ).copyWith(height: 18 / 13),
              ),
              SvgPicture.asset(
                iconAsset,
                width: 20,
                height: 20,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '$count',
                style: AppTextStyles.h1Bold(
                  color: AppColors.blue900,
                ).copyWith(height: 44 / 39),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  unit,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.h5Medium(
                    color: AppColors.blueCyan900,
                  ).copyWith(height: 18 / 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildApplicationCard(Map<String, dynamic> loan) {
    final status = (loan['status'] ?? 'pending_review').toString();
    final approved = _isApproved(status);
    final rejected = _isRejected(status);
    final appType = (loan['application_type'] ?? 'new_card').toString();
    final typeLabel = appType == 'limit_increase'
        ? 'Pengajuan Limit'
        : 'Pengajuan Kartu';
    final stageLabel = approved
        ? 'Pengajuan Disetujui'
        : rejected
            ? 'Pengajuan Ditolak'
            : 'Verifikasi Dokumen SLIK & OJK';
    final progress = approved || rejected ? 1.0 : 0.6;
    final estimateLabel = approved
        ? 'Selesai'
        : rejected
            ? 'Ditolak'
            : 'Estimasi 1-3 Hari kerja';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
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
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD9D9D9),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _loanTitle(loan),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blueCyan900,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Diajukan: ${_formatDate(loan['created_at']?.toString())}',
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (rejected)
                  const Icon(
                    Icons.cancel_outlined,
                    color: Color(0xFFB91C1C),
                    size: 36,
                  )
                else
                  SvgPicture.asset(
                    approved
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.blueCyan0,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        typeLabel,
                        style: AppTextStyles.h5Medium(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                      Text(
                        _formatAmount(loan['loan_amount']),
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    stageLabel,
                    style: AppTextStyles.h5Medium(
                      color: AppColors.blueCyan900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: const Color(0xFFD9D9D9),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        rejected
                            ? const Color(0xFFB91C1C)
                            : AppColors.blueCyan300,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    SvgPicture.asset(
                      'assets/icons/icon_status_process.svg',
                      width: 18,
                      height: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      estimateLabel,
                      style: AppTextStyles.h6Regular(
                        color: AppColors.blueCyan900,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: () => widget.onOpenLoanDetail(loan),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      'Detail →',
                      style: AppTextStyles.h6Regular(
                        color: AppColors.blueCyan900,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCardState() {
    return Column(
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
            'assets/icons/nav_riwayat.svg',
            width: 32,
            height: 32,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Belum ada kartu',
          textAlign: TextAlign.center,
          style: AppTextStyles.h3SemiBold(
            color: AppColors.blue900,
          ).copyWith(height: 28 / 20),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Tambahkan kartu ke profil Anda untuk mulai melihat riwayat pengajuan di sini.',
            textAlign: TextAlign.center,
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(height: 18 / 13),
          ),
        ),
        const SizedBox(height: 48),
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
    );
  }
}
