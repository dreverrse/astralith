import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../services/smart_quick_log_parser.dart';
import '../../state/astralith_providers.dart';

/// Smart Quick-Log Sheet: Responsive across all phone sizes & soft-keyboard heights.
/// Type or dictate natural Indonesian/English sentences (e.g. "Kopi 28rb pakai GoPay")
/// and save in 1 tap.
class SmartQuickLogSheet extends ConsumerStatefulWidget {
  const SmartQuickLogSheet({super.key});

  @override
  ConsumerState<SmartQuickLogSheet> createState() => _SmartQuickLogSheetState();
}

class _SmartQuickLogSheetState extends ConsumerState<SmartQuickLogSheet> {
  final _ctrl = TextEditingController();
  final _focusNode = FocusNode();
  bool _saving = false;
  WalletCard? _overrideCard;
  TransactionType? _overrideType;

  @override
  void dispose() {
    _ctrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _save(ParsedQuickLog parsed, {required bool isId}) async {
    final card = _overrideCard ?? parsed.matchedCard;
    if (!parsed.isValid || card == null || _saving) {
      AstralithHaptics.error();
      return;
    }

    setState(() => _saving = true);
    AstralithHaptics.medium();

    final type = _overrideType ?? parsed.type;
    await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: card.id,
          amountInDisplayCurrency: parsed.amount,
          type: type,
          merchantName: parsed.merchantName,
          category: parsed.category,
          note: 'Quick-Log: ${parsed.rawText.trim()}',
        );

    if (!mounted) return;
    AstralithHaptics.success();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isId
                ? 'Tersimpan: ${parsed.merchantName}'
                : 'Saved: ${parsed.merchantName}',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AstralithColors.vibrantGreen,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final isId = state.user.languageCode == 'id';
    final s = state.strings;
    final parsed = SmartQuickLogParser.parse(_ctrl.text, cards: state.cards);
    final effectiveType = _overrideType ?? parsed.type;
    final effectiveCard = _overrideCard ?? parsed.matchedCard;
    final brand = effectiveCard != null
        ? WalletBrandRegistry.match(effectiveCard.label)
        : null;
    final isIncome = effectiveType == TransactionType.income;

    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom;
    final availableHeight = (mq.size.height - bottomInset - mq.padding.top - 24)
        .clamp(280.0, mq.size.height * 0.88);

    final examples = isId
        ? const [
            'Kopi kenangan 28rb pakai GoPay',
            'Makan siang 45rb DANA',
            'Bensin 50k BCA',
            'Gaji masuk 6jt ke BCA',
          ]
        : const [
            'Coffee 5.50 via GoPay',
            'Lunch 18.00 DANA',
            'Fuel 35 BCA',
            'Salary 2500 BCA',
          ];

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: availableHeight,
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1A1A23), Color(0xFF101016)],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
              border: Border(
                top: BorderSide(
                  color: AstralithColors.solarYellow.withOpacity(0.32),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Pinned Handle + Header (always reachable & dismissible)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 14, 8),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AstralithColors.solarYellow
                                    .withOpacity(0.16),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: const AstralithIcon(
                                AwesomeIcon.sparkle,
                                size: 19,
                                color: AstralithColors.solarYellow,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isId
                                        ? 'Catat Kilat Cerdas'
                                        : 'Smart Quick-Log',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AstralithColors.pureWhite,
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    isId
                                        ? 'Ketik atau pakai mic keyboard — otomatis rapi'
                                        : 'Type or use keyboard mic — parsed offline',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Material(
                              color: Colors.white.withOpacity(0.07),
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () {
                                  AstralithHaptics.light();
                                  Navigator.of(context).pop();
                                },
                                child: const SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Center(
                                    child: AstralithIcon(
                                      AwesomeIcon.closeCircle,
                                      size: 18,
                                      color: AstralithColors.mutedDarkText,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Natural Language Input Box
                          TextField(
                            controller: _ctrl,
                            focusNode: _focusNode,
                            autofocus: true,
                            textInputAction: TextInputAction.done,
                            onChanged: (_) => setState(() {
                              _overrideCard = null;
                              _overrideType = null;
                            }),
                            onSubmitted: (_) => _save(parsed, isId: isId),
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: isId
                                  ? 'Contoh: Kopi 28rb pakai GoPay...'
                                  : 'e.g. Coffee 12 via GoPay...',
                              hintStyle: TextStyle(
                                color: Colors.white.withOpacity(0.36),
                                fontSize: 14,
                              ),
                              suffixIcon: _ctrl.text.isNotEmpty
                                  ? IconButton(
                                      onPressed: () {
                                        AstralithHaptics.light();
                                        _ctrl.clear();
                                        setState(() {
                                          _overrideCard = null;
                                          _overrideType = null;
                                        });
                                      },
                                      icon: const AstralithIcon(
                                        AwesomeIcon.closeCircle,
                                        size: 18,
                                        color: AstralithColors.mutedDarkText,
                                      ),
                                    )
                                  : null,
                              filled: true,
                              fillColor: const Color(0xFF14141C),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 13,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withOpacity(0.12),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(
                                  color: Colors.white.withOpacity(0.12),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: AstralithColors.solarYellow,
                                  width: 1.4,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Quick Example Chips with crisp touch feedback
                          SizedBox(
                            height: 34,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: examples.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 7),
                              itemBuilder: (_, idx) => Material(
                                color: Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    AstralithHaptics.light();
                                    _ctrl.text = examples[idx];
                                    _ctrl.selection = TextSelection.collapsed(
                                      offset: _ctrl.text.length,
                                    );
                                    setState(() {
                                      _overrideCard = null;
                                      _overrideType = null;
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.10),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      examples[idx],
                                      style: const TextStyle(
                                        color: AstralithColors.pureWhite,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Responsive Live Parsed Preview Card (ZERO overflow on any screen width)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: parsed.isValid
                                  ? (isIncome
                                          ? AstralithColors.vibrantGreen
                                          : AstralithColors.solarYellow)
                                      .withOpacity(0.09)
                                  : Colors.white.withOpacity(0.04),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: parsed.isValid
                                    ? (isIncome
                                            ? AstralithColors.vibrantGreen
                                            : AstralithColors.solarYellow)
                                        .withOpacity(0.35)
                                    : Colors.white.withOpacity(0.08),
                              ),
                            ),
                            child: !parsed.isValid
                                ? Text(
                                    isId
                                        ? 'Tulis nama + nominal (misal: "Bakso 22rb DANA") atau ketuk contoh di atas.'
                                        : 'Type item + amount (e.g. "Lunch 15 GoPay") or tap an example above.',
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 12.5,
                                    ),
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Material(
                                            color: (isIncome
                                                    ? AstralithColors
                                                        .vibrantGreen
                                                    : AstralithColors.novaCoral)
                                                .withOpacity(0.18),
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              onTap: () {
                                                AstralithHaptics.light();
                                                setState(() {
                                                  _overrideType = isIncome
                                                      ? TransactionType.expense
                                                      : TransactionType.income;
                                                });
                                              },
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  isIncome
                                                      ? (isId
                                                          ? 'PEMASUKAN ⇄'
                                                          : 'INCOME ⇄')
                                                      : (isId
                                                          ? 'PENGELUARAN ⇄'
                                                          : 'EXPENSE ⇄'),
                                                  style: TextStyle(
                                                    color: isIncome
                                                        ? AstralithColors
                                                            .vibrantGreen
                                                        : AstralithColors
                                                            .novaCoral,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 0.4,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withOpacity(0.08),
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                ),
                                                child: Text(
                                                  s.categoryLabel(
                                                    parsed.category,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AstralithColors
                                                        .pureWhite,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 132,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              alignment: Alignment.centerRight,
                                              child: Text(
                                                CurrencyFormatter
                                                    .formatTransactionRow(
                                                  parsed.amount,
                                                  currency:
                                                      state.displayCurrency,
                                                  isIncome: isIncome,
                                                  languageCode:
                                                      state.user.languageCode,
                                                ),
                                                style:
                                                    AstralithTheme.numericStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: isIncome
                                                      ? AstralithColors
                                                          .vibrantGreen
                                                      : AstralithColors
                                                          .pureWhite,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              parsed.merchantName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.pureWhite,
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (effectiveCard != null) ...[
                                            const SizedBox(width: 8),
                                            ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 145,
                                              ),
                                              child: Material(
                                                color: Colors.white
                                                    .withOpacity(0.09),
                                                borderRadius:
                                                    BorderRadius.circular(11),
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  onTap: () {
                                                    if (state.cards.length <=
                                                        1) {
                                                      return;
                                                    }
                                                    AstralithHaptics.light();
                                                    final curIdx =
                                                        state.cards.indexWhere(
                                                      (c) =>
                                                          c.id ==
                                                          effectiveCard.id,
                                                    );
                                                    final nextIdx =
                                                        (curIdx + 1) %
                                                            state.cards.length;
                                                    setState(
                                                      () => _overrideCard =
                                                          state.cards[nextIdx],
                                                    );
                                                  },
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 9,
                                                      vertical: 5,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        if (brand != null) ...[
                                                          WalletBrandBadge(
                                                            brand: brand,
                                                            size: 16,
                                                          ),
                                                          const SizedBox(
                                                            width: 5,
                                                          ),
                                                        ],
                                                        Flexible(
                                                          child: Text(
                                                            effectiveCard.label,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                              color: AstralithColors
                                                                  .pureWhite,
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                          ),

                          const SizedBox(height: 14),

                          ElevatedButton(
                            onPressed: parsed.isValid && !_saving
                                ? () => _save(parsed, isId: isId)
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AstralithColors.solarYellow,
                              foregroundColor: AstralithColors.obsidianBg,
                              disabledBackgroundColor:
                                  Colors.white.withOpacity(0.10),
                              disabledForegroundColor:
                                  AstralithColors.mutedDarkText,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AstralithColors.obsidianBg,
                                    ),
                                  )
                                : Text(
                                    isId
                                        ? 'Simpan Transaksi'
                                        : 'Save Transaction',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
