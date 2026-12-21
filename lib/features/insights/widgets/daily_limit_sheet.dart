import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/thousands_input_formatter.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../services/daily_limit_service.dart';
import '../../../state/astralith_providers.dart';

/// Theme-aware Daily Spending Limit (Batas Harian) Editor Bottom Sheet.
class DailyLimitSheet extends ConsumerStatefulWidget {
  const DailyLimitSheet({super.key, this.suggestedDaily});

  final double? suggestedDaily;

  @override
  ConsumerState<DailyLimitSheet> createState() => _DailyLimitSheetState();
}

class _DailyLimitSheetState extends ConsumerState<DailyLimitSheet> {
  late TextEditingController _amountCtrl;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    final state = ref.read(astralithProvider).valueOrNull;
    final limitCfg = ref.read(dailyLimitProvider);
    final currency = state?.displayCurrency ?? 'IDR';
    final initialVal = limitCfg.amount > 0
        ? CurrencyFormatter.convert(
            amount: limitCfg.amount,
            fromCurrency: limitCfg.currency,
            toCurrency: currency,
          )
        : (widget.suggestedDaily != null && widget.suggestedDaily! > 0
            ? widget.suggestedDaily!
            : 0.0);

    _enabled = limitCfg.isActive || initialVal > 0;
    _amountCtrl = TextEditingController(
      text: initialVal > 0
          ? ThousandsSeparatorInputFormatter.formatInitial(
              initialVal,
              isIdr: currency == 'IDR',
            )
          : '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(String currency, bool isId) async {
    final parsed = ThousandsSeparatorInputFormatter.parse(_amountCtrl.text) ?? 0.0;
    if (_enabled && parsed <= 0) {
      AstralithHaptics.error();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isId
                  ? 'Masukkan nominal batas harian lebih dari 0.'
                  : 'Enter a daily limit amount greater than 0.',
            ),
            backgroundColor: AstralithColors.errorRed,
          ),
        );
      return;
    }

    AstralithHaptics.success();
    await ref.read(dailyLimitProvider.notifier).setLimit(
          amount: parsed,
          currency: currency,
          enabled: _enabled && parsed > 0,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final p = AstralithPalette.of(context);
    final isId = state.user.languageCode == 'id';
    final currency = state.displayCurrency;
    final isIdr = currency == 'IDR';
    final todaySpend = state.todaySpending;
    final currentCfg = ref.watch(dailyLimitProvider);

    final presets = isIdr
        ? const <double>[50000, 100000, 150000, 250000, 500000]
        : const <double>[15, 25, 50, 100, 200];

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
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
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
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AstralithColors.solarYellowDeep.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const AstralithIcon(
                    AwesomeIcon.shieldTick,
                    size: 19,
                    color: AstralithColors.solarYellowDeep,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isId ? 'Batas Pengeluaran Harian' : 'Daily Spending Limit',
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Text(
                        isId
                            ? 'Terpakai hari ini: ${CurrencyFormatter.formatInline(todaySpend, currency: currency, languageCode: state.user.languageCode, compact: true)}'
                            : 'Spent today: ${CurrencyFormatter.formatInline(todaySpend, currency: currency, languageCode: state.user.languageCode, compact: true)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: _enabled,
                  activeColor: p.positiveGreen,
                  onChanged: (v) {
                    AstralithHaptics.light();
                    setState(() => _enabled = v);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountCtrl,
              enabled: _enabled,
              keyboardType: TextInputType.numberWithOptions(decimal: !isIdr),
              inputFormatters: [
                ThousandsSeparatorInputFormatter(allowDecimal: !isIdr),
              ],
              style: AstralithTheme.numericStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: _enabled ? p.ink : p.inkTertiary,
              ),
              decoration: InputDecoration(
                prefixText: isIdr ? 'Rp ' : '\$ ',
                prefixStyle: AstralithTheme.numericStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.inkSecondary,
                ),
                hintText: isIdr ? '100.000' : '25',
                hintStyle: TextStyle(color: p.inkTertiary),
                filled: true,
                fillColor: p.surfaceElevated,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: p.ink, width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Quick preset pills
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.suggestedDaily != null &&
                    widget.suggestedDaily! > 0)
                  _PresetChip(
                    label:
                        '${isId ? 'Saran' : 'Auto'} ${CurrencyFormatter.formatInline(widget.suggestedDaily!, currency: currency, languageCode: state.user.languageCode, compact: true)}',
                    highlight: true,
                    palette: p,
                    onTap: () {
                      AstralithHaptics.light();
                      setState(() {
                        _enabled = true;
                        _amountCtrl.text =
                            ThousandsSeparatorInputFormatter.formatInitial(
                          widget.suggestedDaily!.roundToDouble(),
                          isIdr: isIdr,
                        );
                      });
                    },
                  ),
                for (final amt in presets)
                  _PresetChip(
                    label: CurrencyFormatter.formatInline(
                      amt,
                      currency: currency,
                      languageCode: state.user.languageCode,
                      compact: true,
                    ),
                    palette: p,
                    onTap: () {
                      AstralithHaptics.light();
                      setState(() {
                        _enabled = true;
                        _amountCtrl.text =
                            ThousandsSeparatorInputFormatter.formatInitial(
                          amt,
                          isIdr: isIdr,
                        );
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (currentCfg.isActive) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        AstralithHaptics.medium();
                        await ref.read(dailyLimitProvider.notifier).clear();
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AstralithColors.errorRed,
                        side: BorderSide(
                          color: AstralithColors.errorRed.withOpacity(0.45),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        isId ? 'Matikan' : 'Disable',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () => _save(currency, isId),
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
                      isId ? 'Simpan Batas Harian' : 'Save Daily Limit',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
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
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.palette,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final AstralithPalette palette;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: highlight
              ? palette.positiveGreen.withOpacity(0.16)
              : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlight
                ? palette.positiveGreen.withOpacity(0.45)
                : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: highlight ? palette.positiveGreen : palette.ink,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Compact Daily Limit Progress Bar widget reusable across Home & Insights.
class DailyLimitProgressStrip extends StatelessWidget {
  const DailyLimitProgressStrip({
    super.key,
    required this.status,
    required this.displayCurrency,
    required this.languageCode,
    required this.hideAmounts,
    required this.onTap,
  });

  final DailyLimitStatus status;
  final String displayCurrency;
  final String languageCode;
  final bool hideAmounts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isId = languageCode == 'id';

    String fmt(double v) => hideAmounts
        ? (displayCurrency == 'IDR' ? 'Rp •••••' : '\$ ••••')
        : CurrencyFormatter.formatInline(
            v,
            currency: displayCurrency,
            languageCode: languageCode,
            compact: true,
          );

    if (!status.isActive) {
      return Material(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const AstralithIcon(
                  AwesomeIcon.shieldTick,
                  size: 16,
                  color: AstralithColors.solarYellowDeep,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isId
                        ? 'Atur Batas Harian biar jajan makin terkontrol'
                        : 'Set a Daily Limit to keep daily spending on track',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isId ? 'Atur' : 'Set',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final barColor = status.isExceeded
        ? AstralithColors.errorRed
        : status.isWarning
            ? AstralithColors.warningAmber
            : p.positiveGreen;
    final pct = (status.ratio * 100).round();

    return Material(
      color: p.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: status.isExceeded
                  ? AstralithColors.errorRed.withOpacity(0.45)
                  : p.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    isId ? 'Batas Harian' : 'Daily Limit',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: barColor.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status.isExceeded
                          ? (isId ? 'Lewat $pct%' : 'Over $pct%')
                          : '$pct%',
                      maxLines: 1,
                      style: TextStyle(
                        color: barColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${fmt(status.spentToday)} / ${fmt(status.limitDisplay)}',
                          maxLines: 1,
                          style: AstralithTheme.numericStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: status.ratio.clamp(0.0, 1.0),
                  minHeight: 5.5,
                  backgroundColor: p.border,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                status.isExceeded
                    ? (isId
                        ? 'Melebihi batas hari ini sebesar ${fmt(status.overage)}'
                        : 'Over today\'s limit by ${fmt(status.overage)}')
                    : (isId
                        ? 'Sisa aman hari ini: ${fmt(status.remaining)}'
                        : 'Left for today: ${fmt(status.remaining)}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: status.isExceeded
                      ? AstralithColors.errorRed
                      : p.inkSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
