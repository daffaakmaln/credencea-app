import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../widgets/custom_button.dart';

class RiwayatTab extends StatelessWidget {
  final int totalLoans;
  final int approvedCount;
  final int processCount;
  final bool hasFilteredLoans;
  final Widget filterChips;
  final List<Widget> loanCards;
  final VoidCallback onAddCard;

  const RiwayatTab({
    super.key,
    required this.totalLoans,
    required this.approvedCount,
    required this.processCount,
    required this.hasFilteredLoans,
    required this.filterChips,
    required this.loanCards,
    required this.onAddCard,
  });

  @override
  Widget build(BuildContext context) {
    final isEmpty = totalLoans == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSummaryCard(isEmpty: isEmpty),
        if (isEmpty) ...[
          const SizedBox(height: 46),
          _buildEmptyCardState(),
        ] else ...[
          const SizedBox(height: 24),
          filterChips,
          const SizedBox(height: 16),
          if (!hasFilteredLoans)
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
                    'Tidak ada pengajuan di filter ini',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h4Medium(color: AppColors.blue900),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pilih filter lain untuk melihat pengajuan Anda.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h5Medium(
                      color: AppColors.blueCyan900,
                    ),
                  ),
                ],
              ),
            )
          else
            ...loanCards,
        ],
      ],
    );
  }

  Widget _buildSummaryCard({required bool isEmpty}) {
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
            isEmpty ? 'Belum ada pengajuan' : '$totalLoans pengajuan tercatat',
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
                  iconAsset: 'assets/icons/icon_status_approved.svg',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatusTile(
                  label: 'Proses',
                  count: processCount,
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
              Text(
                'kartu',
                style: AppTextStyles.h5Medium(
                  color: AppColors.blueCyan900,
                ).copyWith(height: 18 / 13),
              ),
            ],
          ),
        ],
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
          onPressed: onAddCard,
        ),
      ],
    );
  }
}
