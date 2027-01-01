import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/thousands_input_formatter.dart';
import '../../../core/utils/wallet_brand_registry.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../core/widgets/smooth_segmented_control.dart';
import '../../../core/widgets/wallet_brand_badge.dart';
import '../../../data/models/wallet_card.dart';
import '../../../services/emergency_fund_service.dart';
import '../../../state/astralith_providers.dart';

/// Pinned Special Emergency Fund ("Dana Darurat") Hero Card for Opsi A inside Target Tabungan.
/// Features:
/// - Auto-calculated 3x / 6x / 12x monthly expense target (or custom baseline)
/// - Live "Runway" indicator (how many months of expenses are covered)
/// - Optional link to a dedicated wallet (e.g. SeaBank / Blu / Jago)
/// - Deposit (+) AND 2-mode Withdraw/Use (-) with mindful confirmation & history ledger
class EmergencyFundPinnedCard extends ConsumerWidget {
  const EmergencyFundPinnedCard({
    super.key,
    required this.appState,
    required this.compact,
  });

  final AstralithState appState;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AstralithPalette.of(context);
    final cfg = ref.watch(emergencyFundProvider);
    final isId = appState.user.languageCode == 'id';
    final currency = appState.displayCurrency;
    final linkedCard =
        cfg.isLinkedToWallet ? appState.cardsById[cfg.linkedCardId!] : null;

    final observedMonthly =
        appState.currentMonthLivingSpending >= appState.monthlyRecurringCommitment
            ? appState.currentMonthLivingSpending
            : appState.monthlyRecurringCommitment;
    final snap = EmergencyFundSnapshot.compute(
      config: cfg,
      displayCurrency: currency,
      observedMonthlyExpenseDisplay: observedMonthly,
      linkedCard: linkedCard,
    );

    final (statusLabel, statusColor) = switch (snap.tier) {
      EmergencyFundTier.critical => (
          isId ? 'Rawan' : 'Critical',
          AstralithColors.novaCoral,
        ),
      EmergencyFundTier.building => (
          isId ? 'Mulai Aman' : 'Building',
          AstralithColors.warningAmber,
        ),
      EmergencyFundTier.almostSafe => (
          isId ? 'Hampir Ideal' : 'Almost There',
          AstralithColors.skyCyan,
        ),
      EmergencyFundTier.safe => (
          isId ? 'Aman' : 'Protected',
          p.positiveGreen,
        ),
    };

    String fmt(double v, {bool compactAmt = false}) =>
        CurrencyFormatter.formatInline(
          v,
          currency: currency,
          languageCode: appState.user.languageCode,
          compact: compactAmt,
        );

    final runwayStr = snap.monthsCovered >= 10
        ? snap.monthsCovered.toStringAsFixed(0)
        : snap.monthsCovered.toStringAsFixed(1).replaceAll('.', isId ? ',' : '.');
    final pct = (snap.progress * 100).round();

    return Container(
      padding: EdgeInsets.all(compact ? 15 : 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? [
                  statusColor.withOpacity(0.16),
                  const Color(0xFF141418),
                  const Color(0xFF101014),
                ]
              : [
                  statusColor.withOpacity(0.11),
                  p.surface,
                  p.surface,
                ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: statusColor.withOpacity(p.isDark ? 0.34 : 0.28)),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header Row: Shield Badge + Title + Status Pill + Settings Gear
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  AwesomeIcon.shieldTick,
                  size: 19,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            isId ? 'Dana Darurat' : 'Emergency Fund',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AstralithTheme.displayStyle(
                              color: p.ink,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      linkedCard != null
                          ? (isId
                              ? 'Terhubung · ${linkedCard.label}'
                              : 'Linked · ${linkedCard.label}')
                          : (isId
                              ? 'Target ideal ${snap.targetMonths}× pengeluaran'
                              : 'Ideal ${snap.targetMonths}× monthly spend'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: p.surfaceElevated,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    AstralithHaptics.light();
                    _openSettingsAndHistorySheet(context, ref, appState, snap);
                  },
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Center(
                      child: AstralithIcon(
                        AwesomeIcon.settings,
                        size: 16.5,
                        color: p.inkSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Balance + Runway Months Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      fmt(snap.balanceDisplay),
                      maxLines: 1,
                      softWrap: false,
                      style: AstralithTheme.numericStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$runwayStr ',
                      style: AstralithTheme.numericStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                    Text(
                      isId ? 'bln bertahan' : 'mo runway',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Smooth Spring Progress Bar (Waterllama 1554777421)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 7,
              color: p.surfaceElevated,
              child: Align(
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: snap.progress.clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutCubic,
                  builder: (_, val, __) => FractionallySizedBox(
                    widthFactor: val,
                    child: Container(
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 7),

          Row(
            children: [
              Flexible(
                child: Text(
                  isId
                      ? '$pct% dari target ${fmt(snap.targetAmountDisplay, compactAmt: true)}'
                      : '$pct% of ${fmt(snap.targetAmountDisplay, compactAmt: true)} target',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.inkSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  AstralithHaptics.light();
                  _openSettingsAndHistorySheet(context, ref, appState, snap);
                },
                child: Text(
                  isId
                      ? 'Riwayat (${cfg.history.length})'
                      : 'History (${cfg.history.length})',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Action Buttons: + Setor | - Tarik / Pakai
          Row(
            children: [
              Expanded(
                child: Material(
                  color: p.pillActiveBg,
                  borderRadius: BorderRadius.circular(15),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () {
                      AstralithHaptics.light();
                      _openDepositSheet(context, ref, appState, snap);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AstralithIcon(
                              AwesomeIcon.addCircle,
                              size: 15.5,
                              color: p.pillActiveInk,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isId ? 'Setor' : 'Deposit',
                              style: TextStyle(
                                color: p.pillActiveInk,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: snap.balanceDisplay > 0
                      ? AstralithColors.novaCoral.withOpacity(0.14)
                      : p.surfaceElevated,
                  borderRadius: BorderRadius.circular(15),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () {
                      if (snap.balanceDisplay <= 0) {
                        AstralithHaptics.error();
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              content: Text(
                                isId
                                    ? 'Saldo Dana Darurat masih Rp 0. Setor dulu ya!'
                                    : 'Emergency Fund balance is empty. Deposit first!',
                              ),
                            ),
                          );
                        return;
                      }
                      AstralithHaptics.light();
                      _openWithdrawSheet(context, ref, appState, snap);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: snap.balanceDisplay > 0
                              ? AstralithColors.novaCoral.withOpacity(0.35)
                              : p.border,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AstralithIcon(
                              AwesomeIcon.minusCircle,
                              size: 15.5,
                              color: snap.balanceDisplay > 0
                                  ? AstralithColors.novaCoral
                                  : p.inkTertiary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isId ? 'Tarik / Pakai' : 'Withdraw',
                              style: TextStyle(
                                color: snap.balanceDisplay > 0
                                    ? AstralithColors.novaCoral
                                    : p.inkTertiary,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openDepositSheet(
    BuildContext context,
    WidgetRef ref,
    AstralithState appState,
    EmergencyFundSnapshot snap,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EmergencyDepositSheet(
        appState: appState,
        snap: snap,
      ),
    );
  }

  void _openWithdrawSheet(
    BuildContext context,
    WidgetRef ref,
    AstralithState appState,
    EmergencyFundSnapshot snap,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EmergencyWithdrawSheet(
        appState: appState,
        snap: snap,
      ),
    );
  }

  void _openSettingsAndHistorySheet(
    BuildContext context,
    WidgetRef ref,
    AstralithState appState,
    EmergencyFundSnapshot snap,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EmergencySettingsSheet(
        appState: appState,
        snap: snap,
      ),
    );
  }
}

/// Deposit Sheet (+ Setor ke Dana Darurat)
class _EmergencyDepositSheet extends ConsumerStatefulWidget {
  const _EmergencyDepositSheet({
    required this.appState,
    required this.snap,
  });

  final AstralithState appState;
  final EmergencyFundSnapshot snap;

  @override
  ConsumerState<_EmergencyDepositSheet> createState() =>
      _EmergencyDepositSheetState();
}

class _EmergencyDepositSheetState
    extends ConsumerState<_EmergencyDepositSheet> {
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _sourceCardId;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final activeCards = widget.appState.cards
        .where(
          (c) =>
              c.isActive &&
              !c.isFrozen &&
              c.id != widget.snap.linkedCard?.id,
        )
        .toList();
    if (activeCards.isNotEmpty) {
      _sourceCardId = activeCards.first.id;
    }
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.appState.user.languageCode == 'id';
    final currency = widget.appState.displayCurrency;
    final isIdr = currency == 'IDR';
    final presets = isIdr
        ? const <double>[100000, 250000, 500000, 1000000]
        : const <double>[25, 50, 100, 250];
    final availableSources = widget.appState.cards
        .where(
          (c) =>
              c.isActive &&
              !c.isFrozen &&
              c.id != widget.snap.linkedCard?.id,
        )
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isId ? 'Setor Dana Darurat' : 'Deposit to Emergency Fund',
              style: AstralithTheme.displayStyle(
                color: p.ink,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amtCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              style: AstralithTheme.numericStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
              decoration: InputDecoration(
                labelText: '${isId ? 'Nominal Setor' : 'Amount'} ($currency)',
                hintText: '0',
                labelStyle: TextStyle(color: p.inkSecondary),
                hintStyle: TextStyle(color: p.inkTertiary),
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.ink, width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets.map((val) {
                return GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    _amtCtrl.text =
                        ThousandsSeparatorInputFormatter.formatInitial(
                      val,
                      isIdr: isIdr,
                    );
                    setState(() => _error = null);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Text(
                      CurrencyFormatter.formatInline(
                        val,
                        currency: currency,
                        languageCode: widget.appState.user.languageCode,
                        compact: true,
                      ),
                      style: AstralithTheme.numericStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              isId ? 'Sumber Dana' : 'Funding Source',
              style: TextStyle(
                color: p.inkSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _WalletSourceChip(
                    label: isId ? 'Catat Manual' : 'Manual Only',
                    selected: _sourceCardId == null,
                    palette: p,
                    onTap: () => setState(() => _sourceCardId = null),
                  ),
                  for (final c in availableSources) ...[
                    const SizedBox(width: 8),
                    _WalletSourceChip(
                      label: c.label,
                      brand: WalletBrandRegistry.match(c.label),
                      selected: _sourceCardId == c.id,
                      palette: p,
                      onTap: () => setState(() => _sourceCardId = c.id),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                color: p.ink,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                labelText: isId ? 'Catatan (opsional)' : 'Note (optional)',
                hintText: isId ? 'Sisihkan gaji bulan ini' : 'Monthly savings',
                labelStyle: TextStyle(color: p.inkSecondary),
                hintStyle: TextStyle(color: p.inkTertiary),
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AstralithColors.errorRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      final amt =
                          ThousandsSeparatorInputFormatter.parse(_amtCtrl.text) ??
                              0.0;
                      setState(() {
                        _submitting = true;
                        _error = null;
                      });
                      final err =
                          await ref.read(emergencyFundProvider.notifier).deposit(
                                amountDisplayCurrency: amt,
                                sourceCardId: _sourceCardId,
                                reason: _noteCtrl.text,
                              );
                      if (!mounted) return;
                      if (err != null) {
                        AstralithHaptics.error();
                        setState(() {
                          _submitting = false;
                          _error = err;
                        });
                        return;
                      }
                      AstralithHaptics.success();
                      Navigator.of(context).pop();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: p.pillActiveBg,
                foregroundColor: p.pillActiveInk,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                isId ? 'Simpan Setoran' : 'Confirm Deposit',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2-Mode Withdraw / Use Emergency Fund Sheet (- Tarik / Pakai)
class _EmergencyWithdrawSheet extends ConsumerStatefulWidget {
  const _EmergencyWithdrawSheet({
    required this.appState,
    required this.snap,
  });

  final AstralithState appState;
  final EmergencyFundSnapshot snap;

  @override
  ConsumerState<_EmergencyWithdrawSheet> createState() =>
      _EmergencyWithdrawSheetState();
}

class _EmergencyWithdrawSheetState
    extends ConsumerState<_EmergencyWithdrawSheet> {
  final _amtCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  int _modeIdx = 0; // 0 = Cairkan ke Dompet, 1 = Langsung Pakai (Darurat)
  String? _destCardId;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final dests = _availableDestinations();
    if (dests.isNotEmpty) {
      _destCardId = dests.first.id;
    }
  }

  List<WalletCard> _availableDestinations() {
    return widget.appState.cards
        .where(
          (c) =>
              c.isActive &&
              !c.isFrozen &&
              c.id != widget.snap.linkedCard?.id,
        )
        .toList();
  }

  @override
  void dispose() {
    _amtCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = widget.appState.user.languageCode == 'id';
    final currency = widget.appState.displayCurrency;
    final isIdr = currency == 'IDR';
    final dests = _availableDestinations();
    final avail = widget.snap.balanceDisplay;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isId ? 'Tarik / Pakai Dana Darurat' : 'Withdraw Emergency Fund',
              style: AstralithTheme.displayStyle(
                color: p.ink,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${isId ? 'Tersedia' : 'Available'}: ${CurrencyFormatter.formatInline(avail, currency: currency, languageCode: widget.appState.user.languageCode)}',
              style: TextStyle(
                color: p.inkSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),

            // 2-Mode Switcher
            SmoothSegmentedControl(
              height: 42,
              labels: isId
                  ? const ['Cairkan ke Dompet', 'Pakai Langsung']
                  : const ['Move to Wallet', 'Direct Expense'],
              selectedIndex: _modeIdx,
              onChanged: (i) => setState(() {
                _modeIdx = i;
                _error = null;
              }),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _amtCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              style: AstralithTheme.numericStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.ink,
              ),
              decoration: InputDecoration(
                labelText: '${isId ? 'Nominal Penarikan' : 'Amount'} ($currency)',
                hintText: '0',
                labelStyle: TextStyle(color: p.inkSecondary),
                hintStyle: TextStyle(color: p.inkTertiary),
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: AstralithColors.novaCoral,
                    width: 1.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final frac in const [0.25, 0.5, 1.0]) ...[
                  if (frac != 0.25) const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        AstralithHaptics.light();
                        final v = isIdr
                            ? (avail * frac).roundToDouble()
                            : double.parse((avail * frac).toStringAsFixed(2));
                        _amtCtrl.text =
                            ThousandsSeparatorInputFormatter.formatInitial(
                          v,
                          isIdr: isIdr,
                        );
                        setState(() => _error = null);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          frac == 1.0
                              ? (isId ? 'Semua' : 'All')
                              : '${(frac * 100).round()}%',
                          style: TextStyle(
                            color: p.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            if (_modeIdx == 0) ...[
              const SizedBox(height: 14),
              Text(
                isId ? 'Dompet Tujuan' : 'Destination Wallet',
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (dests.isEmpty)
                Text(
                  isId
                      ? 'Belum ada dompet lain yang tersedia. Gunakan mode "Pakai Langsung".'
                      : 'No other active wallet available. Use "Direct Expense" mode.',
                  style: TextStyle(color: p.inkSecondary, fontSize: 12),
                )
              else
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: dests.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final c = dests[i];
                      return _WalletSourceChip(
                        label: c.label,
                        brand: WalletBrandRegistry.match(c.label),
                        selected: _destCardId == c.id,
                        palette: p,
                        onTap: () => setState(() => _destCardId = c.id),
                      );
                    },
                  ),
                ),
            ],

            const SizedBox(height: 12),
            TextField(
              controller: _reasonCtrl,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                color: p.ink,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                labelText: isId
                    ? 'Keperluan darurat (opsional)'
                    : 'Emergency reason (optional)',
                hintText: isId
                    ? 'Mis. Biaya berobat, servis motor mendadak'
                    : 'e.g. Medical bill, urgent car repair',
                labelStyle: TextStyle(color: p.inkSecondary),
                hintStyle: TextStyle(color: p.inkTertiary),
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),

            const SizedBox(height: 12),
            // Mindful anti-impulse reminder
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AstralithColors.warningAmber.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AstralithColors.warningAmber.withOpacity(0.32),
                ),
              ),
              child: Row(
                children: [
                  const AstralithIcon(
                    AwesomeIcon.warning,
                    size: 16,
                    color: AstralithColors.warningAmber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isId
                          ? 'Pastikan dana ini dipakai untuk kebutuhan darurat, bukan jajan impulsif ya.'
                          : 'Make sure this withdrawal is for a genuine emergency, not impulse spending.',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AstralithColors.errorRed,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _submitting
                  ? null
                  : () async {
                      final amt =
                          ThousandsSeparatorInputFormatter.parse(_amtCtrl.text) ??
                              0.0;
                      setState(() {
                        _submitting = true;
                        _error = null;
                      });
                      final err =
                          await ref.read(emergencyFundProvider.notifier).withdraw(
                                amountDisplayCurrency: amt,
                                mode: _modeIdx == 0
                                    ? EmergencyFundActionMode.withdrawToWallet
                                    : EmergencyFundActionMode
                                        .directEmergencyExpense,
                                destinationCardId: _destCardId,
                                reason: _reasonCtrl.text,
                              );
                      if (!mounted) return;
                      if (err != null) {
                        AstralithHaptics.error();
                        setState(() {
                          _submitting = false;
                          _error = err;
                        });
                        return;
                      }
                      AstralithHaptics.success();
                      Navigator.of(context).pop();
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AstralithColors.novaCoral,
                foregroundColor: AstralithColors.pureWhite,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                _modeIdx == 0
                    ? (isId ? 'Konfirmasi Pencairan' : 'Confirm Withdrawal')
                    : (isId ? 'Konfirmasi Pemakaian' : 'Confirm Emergency Use'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Settings (3x/6x/12x Target, Monthly Baseline, Linked Wallet) + Full Mutation History Sheet
class _EmergencySettingsSheet extends ConsumerStatefulWidget {
  const _EmergencySettingsSheet({
    required this.appState,
    required this.snap,
  });

  final AstralithState appState;
  final EmergencyFundSnapshot snap;

  @override
  ConsumerState<_EmergencySettingsSheet> createState() =>
      _EmergencySettingsSheetState();
}

class _EmergencySettingsSheetState
    extends ConsumerState<_EmergencySettingsSheet> {
  late int _targetMonths;
  late bool _useAutoExpense;
  late TextEditingController _baselineCtrl;
  String? _linkedCardId;

  @override
  void initState() {
    super.initState();
    final cfg = ref.read(emergencyFundProvider);
    final isIdr = widget.appState.displayCurrency == 'IDR';
    _targetMonths = cfg.targetMonths;
    _useAutoExpense = cfg.monthlyExpenseOverride <= 0;
    final initialBase = cfg.monthlyExpenseOverride > 0
        ? CurrencyFormatter.convert(
            amount: cfg.monthlyExpenseOverride,
            fromCurrency: cfg.monthlyExpenseOverrideCurrency,
            toCurrency: widget.appState.displayCurrency,
          )
        : widget.snap.monthlyExpenseDisplay;
    _baselineCtrl = TextEditingController(
      text: ThousandsSeparatorInputFormatter.formatInitial(
        initialBase,
        isIdr: isIdr,
      ),
    );
    _linkedCardId = cfg.linkedCardId;
  }

  @override
  void dispose() {
    _baselineCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final cfg = ref.watch(emergencyFundProvider);
    final isId = widget.appState.user.languageCode == 'id';
    final currency = widget.appState.displayCurrency;
    final activeCards =
        widget.appState.cards.where((c) => c.isActive).toList();

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AstralithTheme.sheetRadius),
          ),
          border: Border(top: BorderSide(color: p.borderStrong)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isId ? 'Pengaturan Dana Darurat' : 'Emergency Fund Settings',
                style: AstralithTheme.displayStyle(
                  color: p.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),

              // 1. Target Multiplier (3x / 6x / 12x)
              Text(
                isId ? 'Target Ideal (Bulan Pengeluaran)' : 'Ideal Target Months',
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final item in [
                    (m: 3, sub: isId ? 'Lajang' : 'Single'),
                    (m: 6, sub: isId ? 'Ideal' : 'Balanced'),
                    (m: 12, sub: isId ? 'Keluarga' : 'Family'),
                  ]) ...[
                    if (item.m != 3) const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _targetMonths = item.m);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: BoxDecoration(
                            color: _targetMonths == item.m
                                ? p.pillActiveBg
                                : p.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _targetMonths == item.m
                                  ? Colors.transparent
                                  : p.border,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${item.m}×',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: _targetMonths == item.m
                                      ? p.pillActiveInk
                                      : p.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.sub,
                                style: TextStyle(
                                  color: _targetMonths == item.m
                                      ? p.pillActiveInk.withOpacity(0.8)
                                      : p.inkSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 16),

              // 2. Monthly Expense Baseline (Auto vs Custom)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isId
                          ? 'Hitung otomatis dari pengeluaran'
                          : 'Auto-estimate from spending',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: _useAutoExpense,
                    activeColor: p.positiveGreen,
                    onChanged: (v) {
                      AstralithHaptics.light();
                      setState(() => _useAutoExpense = v);
                    },
                  ),
                ],
              ),
              if (!_useAutoExpense) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _baselineCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [ThousandsSeparatorInputFormatter()],
                  style: AstralithTheme.numericStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                  decoration: InputDecoration(
                    labelText: isId
                        ? 'Pengeluaran Bulanan ($currency)'
                        : 'Monthly Expenses ($currency)',
                    labelStyle: TextStyle(color: p.inkSecondary),
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: p.border),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 3. Optional Linked Dedicated Wallet
              Text(
                isId
                    ? 'Sumber Saldo Dana Darurat'
                    : 'Emergency Fund Source',
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _WalletSourceChip(
                      label: isId ? 'Brankas Terpisah' : 'Standalone Vault',
                      selected: _linkedCardId == null,
                      palette: p,
                      onTap: () => setState(() => _linkedCardId = null),
                    ),
                    for (final c in activeCards) ...[
                      const SizedBox(width: 8),
                      _WalletSourceChip(
                        label: c.label,
                        brand: WalletBrandRegistry.match(c.label),
                        selected: _linkedCardId == c.id,
                        palette: p,
                        onTap: () => setState(() => _linkedCardId = c.id),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              ElevatedButton(
                onPressed: () async {
                  final customBase = _useAutoExpense
                      ? 0.0
                      : (ThousandsSeparatorInputFormatter.parse(
                                _baselineCtrl.text,
                              ) ??
                              0.0);
                  AstralithHaptics.success();
                  await ref.read(emergencyFundProvider.notifier).updateSettings(
                        targetMonths: _targetMonths,
                        monthlyExpenseOverride: customBase,
                        monthlyExpenseOverrideCurrency: currency,
                        linkedCardId: _linkedCardId,
                        clearLinkedCard: _linkedCardId == null,
                      );
                  if (context.mounted) Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.pillActiveBg,
                  foregroundColor: p.pillActiveInk,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  isId ? 'Simpan Pengaturan' : 'Save Settings',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 20),
              Divider(height: 1, color: p.divider),
              const SizedBox(height: 14),

              // 4. Mutation History Ledger
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isId ? 'Riwayat Mutasi' : 'Activity History',
                      style: AstralithTheme.displayStyle(
                        color: p.ink,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (cfg.history.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        AstralithHaptics.medium();
                        ref
                            .read(emergencyFundProvider.notifier)
                            .clearHistory();
                      },
                      child: Text(
                        isId ? 'Bersihkan' : 'Clear',
                        style: const TextStyle(
                          color: AstralithColors.novaCoral,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (cfg.history.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    isId
                        ? 'Belum ada setoran atau penarikan Dana Darurat.'
                        : 'No deposits or withdrawals recorded yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.inkSecondary, fontSize: 12.5),
                  ),
                )
              else
                ...cfg.history.take(15).map((item) {
                  final amtDisp = CurrencyFormatter.convert(
                    amount: item.amount,
                    fromCurrency: item.currency,
                    toCurrency: currency,
                  );
                  final title = item.reason.isNotEmpty
                      ? item.reason
                      : item.isDeposit
                          ? (isId ? 'Setor Dana Darurat' : 'Deposit')
                          : item.mode ==
                                  EmergencyFundActionMode.withdrawToWallet
                              ? (isId
                                  ? 'Cairkan ke ${item.walletLabel ?? 'Dompet'}'
                                  : 'Withdrawn to ${item.walletLabel ?? 'Wallet'}')
                              : (isId
                                  ? 'Pemakaian Darurat'
                                  : 'Emergency Expense');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        AstralithIcon(
                          item.isDeposit
                              ? AwesomeIcon.addCircle
                              : AwesomeIcon.minusCircle,
                          size: 18,
                          color: item.isDeposit
                              ? p.positiveGreen
                              : AstralithColors.novaCoral,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${DateFormat('dd MMM, HH:mm').format(item.createdAt)}${item.walletLabel != null ? ' · ${item.walletLabel}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${item.isDeposit ? '+' : '-'}${CurrencyFormatter.formatInline(amtDisp, currency: currency, languageCode: widget.appState.user.languageCode, compact: true)}',
                          style: AstralithTheme.numericStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: item.isDeposit
                                ? p.positiveGreen
                                : AstralithColors.novaCoral,
                          ),
                        ),
                      ],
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

class _WalletSourceChip extends StatelessWidget {
  const _WalletSourceChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
    this.brand,
  });

  final String label;
  final bool selected;
  final AstralithPalette palette;
  final VoidCallback onTap;
  final WalletBrand? brand;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AstralithHaptics.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.pillActiveBg : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? Colors.transparent : palette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (brand != null) ...[
              WalletBrandBadge(
                brand: brand!,
                size: 16,
                bareOnCard: true,
                tintColor: selected ? palette.pillActiveInk : palette.ink,
                surfaceColor:
                    selected ? palette.pillActiveBg : palette.surfaceElevated,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: selected ? palette.pillActiveInk : palette.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
