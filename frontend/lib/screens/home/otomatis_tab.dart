import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_text_styles.dart';
import '../../services/wallet_service.dart';
import '../../widgets/custom_button.dart';

class OtomatisTab extends StatefulWidget {
  final List<Map<String, dynamic>> walletCards;
  final VoidCallback onAddCard;

  const OtomatisTab({
    super.key,
    required this.walletCards,
    required this.onAddCard,
  });

  @override
  State<OtomatisTab> createState() => _OtomatisTabState();
}

class _OtomatisTabState extends State<OtomatisTab> {
  Map<String, dynamic>? _autopay;
  List<Map<String, dynamic>> _debitCards = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  int _selectedCardIndex = 0;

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
  ];

  @override
  void initState() {
    super.initState();
    _loadAutopay();
  }

  Future<void> _loadAutopay() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        WalletService.getAutopay(),
        WalletService.getDebitCards(),
      ]);
      if (!mounted) return;
      setState(() {
        _autopay = results[0] as Map<String, dynamic>;
        _debitCards = results[1] as List<Map<String, dynamic>>;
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

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  String _formatRupiah(double value) {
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
          : jt.toStringAsFixed(1).replaceAll('.', ',');
      return 'Rp $str jt';
    }
    return _formatRupiah(value);
  }

  String _formatShortDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return '—';
    return '${parsed.day} ${_shortMonths[parsed.month - 1]} ${parsed.year}';
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? const Color(0xFFB91C1C) : AppColors.blue900,
      ),
    );
  }

  Future<void> _toggleRule(Map<String, dynamic> rule, bool nextEnabled) async {
    final cardId = rule['card_id']?.toString();
    if (cardId == null) return;

    if (nextEnabled && rule['debit_card_id'] == null) {
      if (_debitCards.isEmpty) {
        await _openAddDebitSheet();
        return;
      }
      await _openEditRuleSheet(rule, enableOnSave: true);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await WalletService.updateAutopayRule(cardId, isEnabled: nextEnabled);
      await _loadAutopay();
      _showSnack(
        nextEnabled ? 'Auto-pay diaktifkan' : 'Auto-pay dinonaktifkan',
      );
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _openAddDebitSheet() async {
    final bankCtrl = TextEditingController();
    final last4Ctrl = TextEditingController();
    final balanceCtrl = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.gray0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        bool submitting = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tambah Kartu Debit',
                    style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: bankCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Bank (mis. BCA)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: last4Ctrl,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '4 Digit Terakhir Kartu',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: balanceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Saldo Awal (Rp)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  CustomButton(
                    text: submitting ? 'Menyimpan...' : 'Simpan Kartu Debit',
                    width: double.infinity,
                    height: 44,
                    backgroundColor: AppColors.blueCyan300,
                    textColor: AppColors.blue900,
                    borderRadius: 16,
                    showInnerShadow: false,
                    onPressed: () async {
                      if (submitting) return;
                      final bank = bankCtrl.text.trim();
                      final last4 = last4Ctrl.text.trim();
                      final bal = double.tryParse(balanceCtrl.text.trim()) ?? 0;
                      if (bank.isEmpty || last4.length != 4) {
                        _showSnack(
                          'Isi nama bank dan 4 digit terakhir kartu',
                          isError: true,
                        );
                        return;
                      }
                      setModalState(() => submitting = true);
                      try {
                        await WalletService.addDebitCard(
                          bankName: bank,
                          cardLast4: last4,
                          balance: bal,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => submitting = false);
                        _showSnack(e.toString(), isError: true);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      await _loadAutopay();
      _showSnack('Kartu debit berhasil ditambahkan');
    }
  }

  Future<void> _openEditRuleSheet(
    Map<String, dynamic> rule, {
    bool enableOnSave = false,
  }) async {
    final cardId = rule['card_id']?.toString();
    if (cardId == null) return;

    String? selectedDebitId = rule['debit_card_id']?.toString() ??
        (_debitCards.isNotEmpty
            ? _debitCards.first['debit_card_id']?.toString()
            : null);
    String paymentType = (rule['payment_type'] ?? 'full').toString();
    int daysBefore = (rule['days_before_due'] as num?)?.toInt() ?? 3;
    bool isEnabled = enableOnSave ? true : (rule['is_enabled'] == true);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.gray0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        bool submitting = false;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Atur Auto-Pay',
                    style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sumber Debit',
                    style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
                  ),
                  const SizedBox(height: 6),
                  if (_debitCards.isEmpty)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx, false);
                        _openAddDebitSheet();
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Tambah kartu debit dulu'),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: selectedDebitId,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: _debitCards
                          .map(
                            (dc) => DropdownMenuItem<String>(
                              value: dc['debit_card_id']?.toString(),
                              child: Text((dc['label'] ?? 'Debit').toString()),
                            ),
                          )
                          .toList(),
                      onChanged: (val) =>
                          setModalState(() => selectedDebitId = val),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'Nominal Pembayaran',
                    style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Penuh'),
                        selected: paymentType == 'full',
                        onSelected: (_) =>
                            setModalState(() => paymentType = 'full'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Minimum'),
                        selected: paymentType == 'minimum',
                        onSelected: (_) =>
                            setModalState(() => paymentType = 'minimum'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Jadwal Debit (H-X sebelum jatuh tempo)',
                    style: AppTextStyles.h5Medium(color: AppColors.blueCyan900),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [1, 3, 5, 7].map((d) {
                      return ChoiceChip(
                        label: Text('H-$d'),
                        selected: daysBefore == d,
                        onSelected: (_) => setModalState(() => daysBefore = d),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  CustomButton(
                    text: submitting ? 'Menyimpan...' : 'Simpan Aturan',
                    width: double.infinity,
                    height: 44,
                    backgroundColor: AppColors.blueCyan300,
                    textColor: AppColors.blue900,
                    borderRadius: 16,
                    showInnerShadow: false,
                    onPressed: () async {
                      if (submitting) return;
                      setModalState(() => submitting = true);
                      try {
                        await WalletService.updateAutopayRule(
                          cardId,
                          isEnabled: isEnabled,
                          debitCardId: selectedDebitId,
                          paymentType: paymentType,
                          daysBeforeDue: daysBefore,
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => submitting = false);
                        _showSnack(e.toString(), isError: true);
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      await _loadAutopay();
      _showSnack('Aturan auto-pay diperbarui');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.walletCards.isEmpty) {
      return _buildEmptyState();
    }
    if (_isLoading && _autopay == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.blue900),
        ),
      );
    }
    if (_error != null && _autopay == null) {
      return _buildErrorCard();
    }

    final rawRules = _autopay?['rules'];
    final rules = rawRules is List
        ? rawRules.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];

    final safeIdx = _selectedCardIndex.clamp(
      0,
      widget.walletCards.isEmpty ? 0 : widget.walletCards.length - 1,
    );
    final selectedCard = widget.walletCards[safeIdx];
    final selectedCardId = selectedCard['card_id']?.toString();
    final selectedRule = rules.firstWhere(
      (r) => r['card_id']?.toString() == selectedCardId,
      orElse: () => {
        'card_id': selectedCardId,
        'card_name': selectedCard['card_name'],
        'is_enabled': false,
        'payment_type': 'full',
        'days_before_due': 3,
        'estimated_amount': selectedCard['used_limit'] ?? 0,
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildNextAutopayCard(),
        const SizedBox(height: 20),
        _buildCardPickerCard(safeIdx),
        const SizedBox(height: 22),
        Text(
          'Aturan pembayaran otomatis',
          style: AppTextStyles.h4Medium(
            color: AppColors.blue900,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Pilih sumber debit, nominal penuh/minimum, dan jadwal H-X.',
          style: AppTextStyles.h5Medium(
            color: AppColors.blueCyan900,
          ).copyWith(fontSize: 12),
        ),
        const SizedBox(height: 14),
        _buildRuleCard(selectedRule),
      ],
    );
  }

  Widget _buildNextAutopayCard() {
    final nextTotal = _toDouble(_autopay?['next_total_debit']);
    final debitBalance = _toDouble(_autopay?['total_debit_balance']);
    final sufficient = _autopay?['is_balance_sufficient'] == true;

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
            'Pembayaran otomatis berikutnya',
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            'Estimasi total debit otomatis',
            style: AppTextStyles.h6Regular(color: AppColors.blueCyan900),
          ),
          const SizedBox(height: 8),
          Text(
            _formatRupiah(nextTotal),
            style: AppTextStyles.h2SemiBold(
              color: AppColors.blue900,
            ).copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.blueCyan0,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.blueCyan100),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saldo kartu debit',
                        style: AppTextStyles.h4Medium(
                          color: AppColors.blue900,
                        ).copyWith(fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sufficient
                            ? 'Saldo mencukupi'
                            : 'Saldo belum mencukupi',
                        style: AppTextStyles.h5Medium(
                          color: sufficient
                              ? AppColors.blueCyan900
                              : const Color(0xFFB91C1C),
                        ).copyWith(fontSize: 12),
                      ),
                      Text(
                        'Total ${_formatCompactRupiah(debitBalance)} siap',
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _openAddDebitSheet,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.blue900,
                    backgroundColor: AppColors.blueCyan100,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('+ Debit', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Otomatis terdebit sebelum jatuh tempo sehingga riwayat pembayaran 35% penentu skor kredit selalu terjaga 100%.',
            style: AppTextStyles.h6Regular(
              color: AppColors.blueCyan900,
            ).copyWith(fontSize: 11.5, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildCardPickerCard(int selectedIndex) {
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
            'Pilih kartu kredit',
            style: AppTextStyles.h4Medium(
              color: AppColors.blue900,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Geser untuk melihat kartu lain, lalu ketuk untuk melihat aturannya.',
            style: AppTextStyles.h5Medium(
              color: AppColors.blueCyan900,
            ).copyWith(fontSize: 12),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.walletCards.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final card = widget.walletCards[index];
                final isSelected = index == selectedIndex;
                final colors = _cardGradients[index % _cardGradients.length];
                final cardName =
                    (card['card_name'] ?? 'Kartu Kredit').toString();
                final holder = (card['holder_name'] ?? 'Pemilik').toString();
                final expiry = (card['expiry_date'] ?? '--/--').toString();

                return GestureDetector(
                  onTap: () => setState(() => _selectedCardIndex = index),
                  child: Container(
                    width: 212,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                            isSelected ? AppColors.blue500 : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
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
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                Icons.wifi_rounded,
                                color: Colors.white70,
                                size: 16,
                              ),
                              Text(
                                'VISA',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            cardName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Pemilik',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 8,
                                      ),
                                    ),
                                    Text(
                                      holder,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Berlaku',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 8,
                                    ),
                                  ),
                                  Text(
                                    expiry,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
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
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleCard(Map<String, dynamic> rule) {
    final cardName = (rule['card_name'] ?? 'Kartu Kredit').toString();
    final isEnabled = rule['is_enabled'] == true;
    final debitLabel =
        (rule['debit_label'] ?? 'Belum dipilih').toString();
    final daysBefore = (rule['days_before_due'] as num?)?.toInt() ?? 3;
    final nextDate = _formatShortDate(rule['next_debit_date']?.toString());
    final estimated = _toDouble(rule['estimated_amount']);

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
              Container(
                width: 44,
                height: 44,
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
                      cardName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blueCyan900,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      isEnabled ? 'Auto-pay aktif' : 'Auto-pay nonaktif',
                      style: AppTextStyles.h6Regular(
                        color: AppColors.blueCyan900,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: isEnabled,
                activeTrackColor: AppColors.blue900,
                onChanged: _isSaving ? null : (val) => _toggleRule(rule, val),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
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
                      'Sumber debit',
                      style: AppTextStyles.h5Medium(
                        color: AppColors.blueCyan900,
                      ).copyWith(fontSize: 12),
                    ),
                    Flexible(
                      child: Text(
                        debitLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h6Regular(
                          color: AppColors.blueCyan900,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Terdebit $nextDate (H-$daysBefore)',
                  style: AppTextStyles.h5Medium(
                    color: AppColors.blueCyan900,
                  ).copyWith(fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatRupiah(estimated),
                  style: AppTextStyles.h3SemiBold(
                    color: AppColors.blue900,
                  ).copyWith(fontWeight: FontWeight.w700),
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
                    'Estimasi 1–3 hari kerja',
                    style: AppTextStyles.h6Regular(
                      color: AppColors.blueCyan900,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () => _openEditRuleSheet(rule),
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
              'assets/icons/nav_otomatis.svg',
              width: 30,
              height: 30,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada jadwal otomatis',
            textAlign: TextAlign.center,
            style: AppTextStyles.h3SemiBold(color: AppColors.blue900),
          ),
          const SizedBox(height: 8),
          Text(
            'Tambahkan kartu terlebih dahulu untuk mengatur pembayaran otomatis dari kartu debit.',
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
            'Gagal memuat Auto-Pay',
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
            onPressed: _loadAutopay,
          ),
        ],
      ),
    );
  }
}
