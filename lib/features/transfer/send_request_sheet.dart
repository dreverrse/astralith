import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/inline_calculator.dart';
import '../../core/utils/wallet_brand_registry.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/merchant_avatar.dart';
import '../../core/widgets/open_ui_motion.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/spring_pressable.dart';
import '../../core/widgets/wallet_brand_badge.dart';
import '../../data/models/recipient.dart';
import '../../data/models/transaction_record.dart';
import '../../data/models/wallet_card.dart';
import '../../state/astralith_providers.dart';
import 'transaction_success_screen.dart';
import 'widgets/swipe_to_confirm_wrapper.dart';

enum TransferMode { send, request, cashExpense, cashIncome }

/// Pure-white Send / Request & Built-in Inline Calculator Sheet (PRD Sections 5.4 & 6)
class SendRequestSheet extends ConsumerStatefulWidget {
  const SendRequestSheet({
    super.key,
    required this.initialMode,
    this.recipient,
    this.destinationCard,
  });

  final TransferMode initialMode;
  final Recipient? recipient;

  /// Optional live destination wallet card for direct Wallet-to-Wallet transfers.
  final WalletCard? destinationCard;

  @override
  ConsumerState<SendRequestSheet> createState() => _SendRequestSheetState();
}

class _SendRequestSheetState extends ConsumerState<SendRequestSheet>
    with SingleTickerProviderStateMixin {
  late TransferMode _mode;
  String _expression = '';
  String? _selectedCardId;
  String? _destinationCardId;
  String _category = 'Transfer';
  final _noteCtrl = TextEditingController();
  bool _showNoteField = false;
  double _swipeProgress = 0.0;
  bool _alreadyBuzzedInsufficient = false;
  int _insufficientShakeTrigger = 0;
  int _prevExprLen = 0;

  late final AnimationController _handAnimController;
  late final Animation<double> _handSlideAnim;

  static const _quickCategories = [
    'Transfer',
    'Food & Dining',
    'Transport',
    'Shopping',
    'Utilities',
    'Tech & Gear',
    'Subscriptions',
    'Health',
    'Travel',
    'Cash',
    'Freelance',
    'Income',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    if (_mode == TransferMode.cashExpense) {
      _category = 'Food & Dining';
      _showNoteField = true;
    } else if (_mode == TransferMode.cashIncome) {
      _category = 'Income';
      _showNoteField = true;
    }

    final state = ref.read(astralithProvider).valueOrNull;
    if (state != null && state.cards.isNotEmpty) {
      final destCardId =
          widget.destinationCard?.id ?? widget.recipient?.linkedCardId;
      if (destCardId != null && state.cardsById.containsKey(destCardId)) {
        _destinationCardId = destCardId;
      }
      if (_mode == TransferMode.request &&
          (widget.destinationCard != null ||
              widget.recipient?.isOwnAccount == true) &&
          destCardId != null &&
          state.cardsById.containsKey(destCardId)) {
        _selectedCardId = destCardId;
      } else {
        // Pick first non-frozen active card (preferring a different card when transferring between own wallets)
        final preferred = state.cards.firstWhere(
          (c) => !c.isFrozen && c.isActive && c.id != destCardId,
          orElse: () => state.cards.firstWhere(
            (c) => !c.isFrozen && c.id != destCardId,
            orElse: () => state.cards.firstWhere(
              (c) => !c.isFrozen,
              orElse: () => state.cards.first,
            ),
          ),
        );
        _selectedCardId = preferred.id;
      }
    }

    _handAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _handSlideAnim = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _handAnimController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _handAnimController.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  bool get _isCashFlow =>
      _mode == TransferMode.cashExpense || _mode == TransferMode.cashIncome;

  bool get _isOwnWalletTransfer =>
      !_isCashFlow &&
      (_destinationCardId != null ||
          widget.destinationCard != null ||
          widget.recipient?.isOwnAccount == true);

  bool get _isOutgoing =>
      _mode == TransferMode.send || _mode == TransferMode.cashExpense;

  void _onNumpadInput(String token) {
    AstralithHaptics.light();
    setState(() {
      _prevExprLen = _expression.length;
      _expression = InlineCalculator.appendInput(_expression, token);
    });
  }

  void _applyCalculatedResult(double value) {
    AstralithHaptics.medium();
    setState(() {
      _expression = InlineCalculator.formatCompactResult(value);
    });
  }

  Future<void> _confirmAndCommit(
    AstralithState state,
    WalletCard selectedCard,
    double finalAmount,
  ) async {
    final s = state.strings;
    final rec = widget.recipient;
    final destCard = _destinationCardId != null
        ? state.cardsById[_destinationCardId]
        : null;

    final TransactionType txType;
    final String merchantName;
    final String statusLabel;
    String? destinationCardId;

    if (_mode == TransferMode.cashExpense) {
      txType = TransactionType.expense;
      merchantName = _noteCtrl.text.trim().isNotEmpty
          ? _noteCtrl.text.trim()
          : s.categoryLabel(_category);
      statusLabel = s.cashExpenseLogged;
    } else if (_mode == TransferMode.cashIncome) {
      txType = TransactionType.income;
      merchantName = _noteCtrl.text.trim().isNotEmpty
          ? _noteCtrl.text.trim()
          : s.categoryLabel(_category);
      statusLabel = s.cashIncomeLogged;
    } else if (_mode == TransferMode.request && _isOwnWalletTransfer) {
      final targetTopUp = destCard ?? selectedCard;
      txType = TransactionType.income;
      merchantName = _noteCtrl.text.trim().isNotEmpty
          ? _noteCtrl.text.trim()
          : 'Top Up ${targetTopUp.label}';
      statusLabel = s.topUpLogged(targetTopUp.label);
    } else if (_mode == TransferMode.request) {
      txType = TransactionType.income;
      merchantName = rec?.name ?? 'Transfer';
      statusLabel = s.requestedFrom(rec?.firstName ?? 'Contact');
    } else if (_isOwnWalletTransfer && destCard != null) {
      txType = TransactionType.transfer;
      merchantName = '${selectedCard.label} → ${destCard.label}';
      statusLabel = s.transferredTo(destCard.label);
      destinationCardId = destCard.id;
    } else if (rec != null && rec.isOwnAccount) {
      txType = TransactionType.transfer;
      merchantName = '${selectedCard.label} → ${rec.name}';
      statusLabel = s.transferredTo(rec.name);
      destinationCardId = rec.linkedCardId;
    } else {
      txType = TransactionType.expense;
      merchantName = rec?.name ?? 'Transfer';
      statusLabel = s.sentTo(rec?.firstName ?? 'Contact');
    }

    final effectiveSourceId =
        (_mode == TransferMode.request && _isOwnWalletTransfer && destCard != null)
            ? destCard.id
            : selectedCard.id;

    final budgetAlert = await ref.read(astralithProvider.notifier).commitTransaction(
          sourceCardId: effectiveSourceId,
          amountInDisplayCurrency: finalAmount,
          type: txType,
          merchantName: merchantName,
          category: _category,
          recipientId: rec?.id,
          destinationCardId: destinationCardId,
          note: _noteCtrl.text.trim(),
        );

    if (!mounted) return;

    String? warningBanner;
    if (budgetAlert != null) {
      final pct = (budgetAlert.ratio * 100).round();
      warningBanner =
          '${budgetAlert.card.label}: ${budgetAlert.isExceeded ? s.budgetExceeded100 : s.budgetWarning80} ($pct%)';
    } else if (txType == TransactionType.expense) {
      final dailyCfg = ref.read(dailyLimitProvider);
      if (dailyCfg.isActive) {
        final limitDisp = dailyCfg.amountInCurrency(state.displayCurrency);
        final newToday = state.todaySpending + finalAmount;
        if (limitDisp > 0 && newToday >= limitDisp * 0.8) {
          final pct = ((newToday / limitDisp) * 100).round();
          final isId = state.user.languageCode == 'id';
          warningBanner = newToday >= limitDisp
              ? (isId
                  ? 'Batas Harian terlewati ($pct%)'
                  : 'Daily Limit exceeded ($pct%)')
              : (isId
                  ? 'Batas Harian mendekati limit ($pct%)'
                  : 'Daily Limit almost reached ($pct%)');
        }
      }
    }

    Navigator.of(context).push(
      RadialRevealPageRoute(
        centerAlignment: const Alignment(0.0, -0.15),
        builder: (_) => TransactionSuccessScreen(
          amount: finalAmount,
          currency: state.displayCurrency,
          languageCode: state.user.languageCode,
          statusLabel: statusLabel,
          tapToCloseLabel: s.tapAnywhereToClose,
          budgetWarningBanner: warningBanner,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null || state.cards.isEmpty) return const SizedBox.shrink();

    final s = state.strings;
    final selectedCard = state.cardsById[_selectedCardId] ?? state.cards.first;
    final availableDisplay = CurrencyFormatter.convert(
      amount: selectedCard.balance,
      fromCurrency: selectedCard.currency,
      toCurrency: state.displayCurrency,
    );

    final isDivZero = InlineCalculator.isDivisionByZero(_expression);
    final evaluated = isDivZero ? null : InlineCalculator.evaluate(_expression);
    final hasOp = InlineCalculator.hasOperator(_expression);
    final effectiveAmount = (evaluated != null && evaluated > 0) ? evaluated : 0.0;

    final destCard = _destinationCardId != null
        ? state.cardsById[_destinationCardId]
        : null;
    final isFrozenBlocked = (_isOutgoing && selectedCard.isFrozen) ||
        (_mode == TransferMode.send &&
            _isOwnWalletTransfer &&
            destCard != null &&
            destCard.isFrozen);
    final isSameCardTransfer = _mode == TransferMode.send &&
        _isOwnWalletTransfer &&
        destCard != null &&
        destCard.id == selectedCard.id;
    final isInsufficient =
        _isOutgoing && effectiveAmount > availableDisplay + 0.001;

    if (isInsufficient && !_alreadyBuzzedInsufficient) {
      _alreadyBuzzedInsufficient = true;
      _insufficientShakeTrigger++;
      AstralithHaptics.error();
    } else if (!isInsufficient) {
      _alreadyBuzzedInsufficient = false;
    }

    final canConfirm = effectiveAmount > 0 &&
        !isInsufficient &&
        !isFrozenBlocked &&
        !isSameCardTransfer &&
        !isDivZero;

    final crossedConfirm = _swipeProgress >= 0.60;
    final symbol = CurrencyFormatter.compactSymbolFor(state.displayCurrency);
    final dailyCfg = ref.watch(dailyLimitProvider);
    final dailyLimitDisp = dailyCfg.isActive
        ? dailyCfg.amountInCurrency(state.displayCurrency)
        : 0.0;
    final isExpenseFlow = _mode == TransferMode.cashExpense ||
        (_mode == TransferMode.send && !_isOwnWalletTransfer);
    final projectedTodaySpend = state.todaySpending + effectiveAmount;
    final exceedsDailyLimit = isExpenseFlow &&
        dailyLimitDisp > 0 &&
        effectiveAmount > 0 &&
        projectedTodaySpend > dailyLimitDisp;
    final isId = state.user.languageCode == 'id';

    final p = AstralithPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          top: 56,
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SwipeToConfirmSheet(
          enabled: canConfirm,
          onProgressChanged: (prog) => setState(() => _swipeProgress = prog),
          onConfirmed: () =>
              _confirmAndCommit(state, selectedCard, effectiveAmount),
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x3D000000),
                  blurRadius: 28,
                  offset: Offset(0, -8),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 14),

                // 1. Smooth Sliding Mode Switcher
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 296),
                  child: SmoothSegmentedControl(
                    isLightSurface: !p.isDark,
                    height: 42,
                    labels: _isCashFlow
                        ? [s.recordExpense, s.recordIncome]
                        : [
                            s.transferOut,
                            widget.recipient?.isOwnAccount == true
                                ? s.topUpLabel
                                : s.transferIn,
                          ],
                    awesomeIcons: _isCashFlow
                        ? const [
                            AwesomeIcon.minusCircle,
                            AwesomeIcon.addCircle,
                          ]
                        : const [
                            AwesomeIcon.swap,
                            AwesomeIcon.receive,
                          ],
                    selectedIndex: _isCashFlow
                        ? (_mode == TransferMode.cashIncome ? 1 : 0)
                        : (_mode == TransferMode.request ? 1 : 0),
                    onChanged: (idx) {
                      setState(() {
                        if (_isCashFlow) {
                          _mode = idx == 1
                              ? TransferMode.cashIncome
                              : TransferMode.cashExpense;
                          if (_mode == TransferMode.cashIncome &&
                              (_category == 'Food & Dining' ||
                                  _category == 'Transfer')) {
                            _category = 'Income';
                          } else if (_mode == TransferMode.cashExpense &&
                              (_category == 'Income' ||
                                  _category == 'Freelance')) {
                            _category = 'Food & Dining';
                          }
                        } else {
                          _mode =
                              idx == 1 ? TransferMode.request : TransferMode.send;
                          final destId = widget.recipient?.linkedCardId;
                          if (widget.recipient?.isOwnAccount == true &&
                              destId != null) {
                            if (_mode == TransferMode.request &&
                                state.cardsById.containsKey(destId)) {
                              _selectedCardId = destId;
                            } else if (_mode == TransferMode.send &&
                                _selectedCardId == destId) {
                              final other = state.cards.where(
                                (c) => !c.isFrozen && c.id != destId,
                              );
                              if (other.isNotEmpty) {
                                _selectedCardId = other.first.id;
                              }
                            }
                          }
                        }
                      });
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // 2. Context Selector: Dedicated 2-Way Wallet-to-Wallet Bar OR Standard Selector
                if (_isOwnWalletTransfer &&
                    _mode == TransferMode.send &&
                    destCard != null)
                  Row(
                    children: [
                      Expanded(
                        child: _WalletRoutePill(
                          tag: isId ? 'DARI' : 'FROM',
                          card: selectedCard,
                          displayCurrency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                          palette: p,
                          onTap: () {
                            AstralithHaptics.light();
                            _showCardPicker(
                              context,
                              state,
                              isDestination: false,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      // 1-tap swap Source <-> Destination wallets
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.medium();
                          setState(() {
                            final oldSrc = _selectedCardId;
                            _selectedCardId = _destinationCardId;
                            _destinationCardId = oldSrc;
                          });
                        },
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AstralithColors.skyCyan
                                .withOpacity(p.isDark ? 0.20 : 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.skyCyan.withOpacity(0.45),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const AstralithIcon(
                            AwesomeIcon.swap,
                            size: 16,
                            color: AstralithColors.skyCyan,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _WalletRoutePill(
                          tag: isId ? 'KE' : 'TO',
                          card: destCard,
                          displayCurrency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                          palette: p,
                          onTap: () {
                            AstralithHaptics.light();
                            _showCardPicker(
                              context,
                              state,
                              isDestination: true,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _showNoteField = !_showNoteField);
                        },
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _showNoteField || _noteCtrl.text.isNotEmpty
                                ? p.pillActiveBg
                                : p.surfaceElevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.border),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            AwesomeIcon.note,
                            size: 16,
                            color: _showNoteField || _noteCtrl.text.isNotEmpty
                                ? p.pillActiveInk
                                : p.ink,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            _showCardPicker(
                              context,
                              state,
                              isDestination: _mode == TransferMode.request &&
                                  _isOwnWalletTransfer,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: p.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Builder(
                                  builder: (_) {
                                    final shownCard = (_mode ==
                                                TransferMode.request &&
                                            _isOwnWalletTransfer &&
                                            destCard != null)
                                        ? destCard
                                        : selectedCard;
                                    final brand = WalletBrandRegistry.match(
                                      shownCard.label,
                                    );
                                    if (brand != null) {
                                      return WalletBrandBadge(
                                        brand: brand,
                                        size: 20,
                                        onColoredSurface: false,
                                      );
                                    }
                                    return Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: shownCard.colorTheme.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _mode == TransferMode.request &&
                                            _isOwnWalletTransfer
                                        ? '+ ${(destCard ?? selectedCard).label} (${state.displayCurrency})'
                                        : widget.recipient != null
                                            ? '${selectedCard.label} → ${widget.recipient!.firstName} (${state.displayCurrency})'
                                            : '${selectedCard.label} (${state.displayCurrency})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                AstralithIcon(
                                  AwesomeIcon.arrowDown,
                                  color: p.ink,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          setState(() => _showNoteField = !_showNoteField);
                        },
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: _showNoteField || _noteCtrl.text.isNotEmpty
                                ? p.pillActiveBg
                                : p.surfaceElevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.border),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            AwesomeIcon.note,
                            size: 17,
                            color: _showNoteField || _noteCtrl.text.isNotEmpty
                                ? p.pillActiveInk
                                : p.ink,
                          ),
                        ),
                      ),
                    ],
                  ),

                if (_showNoteField) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 13.5,
                    ),
                    decoration: InputDecoration(
                      hintText: _isCashFlow ? s.txTitleHint : s.addNoteHint,
                      hintStyle: TextStyle(
                        color: p.inkTertiary,
                        fontSize: 13,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 10, right: 6),
                        child: Icon(
                          MerchantAvatar.visualFor(
                                _noteCtrl.text.trim().isNotEmpty
                                    ? _noteCtrl.text.trim()
                                    : _category,
                                _category,
                              )?.icon ??
                              Icons.receipt_long_rounded,
                          size: 18,
                          color: MerchantAvatar.visualFor(
                                _noteCtrl.text.trim().isNotEmpty
                                    ? _noteCtrl.text.trim()
                                    : _category,
                                _category,
                              )?.color ??
                              p.inkSecondary,
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: p.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Sleek Horizontal Category Picker with Colored Icons (Makan, Transport, Belanja, dll.)
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _quickCategories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final cat = _quickCategories[idx];
                        final selected = _category == cat;
                        final visual = MerchantAvatar.visualFor(cat, cat);
                        final accent = visual?.color ?? p.inkSecondary;
                        return GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            setState(() => _category = cat);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? accent.withOpacity(p.isDark ? 0.24 : 0.16)
                                  : p.surfaceElevated,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? accent.withOpacity(0.75)
                                    : p.border,
                                width: selected ? 1.2 : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  visual?.icon ?? Icons.receipt_long_rounded,
                                  size: 15,
                                  color: selected ? accent : p.inkSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  s.categoryLabel(cat),
                                  style: TextStyle(
                                    color: selected ? p.ink : p.inkSecondary,
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 22),

                // 3. Large Nominal Display with Wise (1806648599) rolling digits & Family (1602154056) error shake
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(width: 34),
                    Expanded(
                      child: OpenUiShake(
                        trigger: _insufficientShakeTrigger,
                        amplitude: 9.0,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '$symbol ',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w700,
                                  color: (crossedConfirm
                                          ? p.positiveGreen
                                          : isInsufficient
                                              ? AstralithColors.errorRed
                                              : p.ink)
                                      .withOpacity(0.82),
                                ),
                              ),
                              OpenUiRollingText(
                                text: InlineCalculator.formatDisplay(_expression),
                                goingUp: _expression.length >= _prevExprLen,
                                duration: const Duration(milliseconds: 210),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w800,
                                  color: crossedConfirm
                                      ? p.positiveGreen
                                      : isInsufficient
                                          ? AstralithColors.errorRed
                                          : p.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 34,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: canConfirm ? 1.0 : 0.0,
                        child: MerchantAvatar(
                          name: _noteCtrl.text.trim().isNotEmpty
                              ? _noteCtrl.text.trim()
                              : (widget.recipient?.name ?? _category),
                          category: _category,
                          size: 34,
                          dotColor: selectedCard.colorTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // 4. Real-time Inline Calculator Result Pill (= 286) with elastic pop
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: Tween<double>(begin: 0.78, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: (hasOp && evaluated != null && !isDivZero)
                      ? Padding(
                          key: ValueKey('pill_$evaluated'),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SpringPressable(
                            onTap: () => _applyCalculatedResult(evaluated),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: p.pillActiveBg,
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.18),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Text(
                                '= ${InlineCalculator.formatDisplayResult(evaluated)}',
                                style: AstralithTheme.numericStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: p.pillActiveInk,
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox(height: 6),
                ),

                // Available Balance Subtext
                Text(
                  isFrozenBlocked
                      ? s.cardFrozenWarning
                      : isInsufficient
                          ? '${s.insufficientBalance} · ${s.available} ${CurrencyFormatter.formatInline(availableDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}'
                          : '${s.available} ${CurrencyFormatter.formatInline(availableDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: (isInsufficient || isFrozenBlocked)
                        ? AstralithColors.errorRed
                        : p.inkSecondary,
                    fontSize: 13.5,
                    fontWeight: (isInsufficient || isFrozenBlocked)
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),

                if (exceedsDailyLimit && !isInsufficient && !isFrozenBlocked) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AstralithColors.warningAmber.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AstralithColors.warningAmber.withOpacity(0.55),
                      ),
                    ),
                    child: Text(
                      isId
                          ? '⚠️ Melewati batas harian (${CurrencyFormatter.formatInline(projectedTodaySpend, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)} / ${CurrencyFormatter.formatInline(dailyLimitDisp, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)})'
                          : '⚠️ Exceeds daily limit (${CurrencyFormatter.formatInline(projectedTodaySpend, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)} / ${CurrencyFormatter.formatInline(dailyLimitDisp, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)})',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.isDark
                            ? AstralithColors.warningAmber
                            : const Color(0xFFB46900),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // Swipe-right-to-confirm hint banner
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: canConfirm ? 1.0 : 0.28,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: crossedConfirm
                          ? AstralithColors.vibrantGreen.withOpacity(0.16)
                          : p.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: crossedConfirm
                            ? AstralithColors.vibrantGreen.withOpacity(0.45)
                            : p.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedBuilder(
                          animation: _handSlideAnim,
                          builder: (_, child) => Transform.translate(
                            offset: Offset(
                              canConfirm ? _handSlideAnim.value : 0,
                              0,
                            ),
                            child: child,
                          ),
                          child: AstralithIcon(
                            AwesomeIcon.arrowRight,
                            size: 17,
                            color: crossedConfirm ? p.positiveGreen : p.ink,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            _isCashFlow
                                ? (crossedConfirm
                                    ? s.releaseToConfirm
                                    : s.swipeRightToSave)
                                : (crossedConfirm
                                    ? s.releaseToTransfer
                                    : s.swipeRightToTransfer),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: crossedConfirm ? p.positiveGreen : p.ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 5. Inline Arithmetic Operator Row (+, −, ×, ÷)
                Row(
                  children: ['+', '-', '×', '÷'].map((op) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: _NumpadPillButton(
                          label: op == '-' ? '−' : op,
                          isOperator: true,
                          onTap: () => _onNumpadInput(op),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 10),

                // 6. Custom Soft-Gray Pill Numpad (0-9, ., backspace)
                _buildNumpadRow(['1', '2', '3']),
                const SizedBox(height: 8),
                _buildNumpadRow(['4', '5', '6']),
                const SizedBox(height: 8),
                _buildNumpadRow(['7', '8', '9']),
                const SizedBox(height: 8),
                _buildNumpadRow(['.', '0', 'BACKSPACE']),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumpadRow(List<String> keys) {
    return Row(
      children: keys.map((key) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: _NumpadPillButton(
              label: key == '.' ? ',' : key,
              isBackspace: key == 'BACKSPACE',
              onTap: () => _onNumpadInput(key),
              onLongPress: key == 'BACKSPACE'
                  ? () {
                      AstralithHaptics.medium();
                      setState(() => _expression = '');
                    }
                  : null,
            ),
          ),
        );
      }).toList(),
    );
  }

  void _showCardPicker(
    BuildContext context,
    AstralithState state, {
    bool isDestination = false,
  }) {
    final s = state.strings;
    final p = AstralithPalette.of(context);
    final isId = state.user.languageCode == 'id';
    final pickerTitle = isDestination
        ? (isId ? 'Pilih Dompet Tujuan' : 'Select Destination Wallet')
        : (_isOwnWalletTransfer && _mode == TransferMode.send
            ? (isId ? 'Pilih Dompet Asal' : 'Select Source Wallet')
            : s.chooseWallet);
    final showSearch = state.cards.length > 5;
    final searchCtrl = TextEditingController();

    bool isBlockedCard(WalletCard card) {
      final isOppositeEnd = _mode == TransferMode.send &&
          _isOwnWalletTransfer &&
          (isDestination
              ? card.id == _selectedCardId
              : card.id == _destinationCardId);
      final frozenBlocked = ((_isOutgoing || isDestination) && card.isFrozen);
      return frozenBlocked || isOppositeEnd;
    }

    // Sort active usable wallets first, blocked/frozen wallets cleanly at bottom
    final sortedCards = [...state.cards]..sort((a, b) {
        final aBlocked = isBlockedCard(a);
        final bBlocked = isBlockedCard(b);
        if (aBlocked != bBlocked) return aBlocked ? 1 : -1;
        return 0;
      });

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final query = searchCtrl.text.trim().toLowerCase();
          final filteredCards = query.isEmpty
              ? sortedCards
              : sortedCards
                  .where(
                    (c) =>
                        c.label.toLowerCase().contains(query) ||
                        c.lastFour.toLowerCase().contains(query),
                  )
                  .toList();
          final kbBottom = MediaQuery.viewInsetsOf(sheetCtx).bottom;
          final maxSheetH = MediaQuery.sizeOf(sheetCtx).height * 0.76;

          return Padding(
            padding: EdgeInsets.only(bottom: kbBottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxSheetH),
              child: Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AstralithTheme.sheetRadius),
                  ),
                  border: Border(top: BorderSide(color: p.borderStrong)),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Pinned Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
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
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          pickerTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: p.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(color: p.border),
                                        ),
                                        child: Text(
                                          '${state.cards.length}',
                                          style: AstralithTheme.numericStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: p.inkSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Quick Currency Switcher right inside context selector
                                GestureDetector(
                                  onTap: () {
                                    final next =
                                        state.displayCurrency == 'USD'
                                            ? 'IDR'
                                            : 'USD';
                                    ref
                                        .read(astralithProvider.notifier)
                                        .setPrimaryCurrency(next);
                                    Navigator.of(sheetCtx).pop();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.surfaceElevated,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: p.border),
                                    ),
                                    child: Text(
                                      '${state.displayCurrency} ⇄',
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (showSearch) ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: searchCtrl,
                                onChanged: (_) => setSheetState(() {}),
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: InputDecoration(
                                  hintText: isId
                                      ? 'Cari dompet... (BCA, GoPay, DANA)'
                                      : 'Search wallet... (BCA, GoPay, Wise)',
                                  hintStyle: TextStyle(
                                    color: p.inkTertiary,
                                    fontSize: 13.5,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    size: 19,
                                    color: p.inkSecondary,
                                  ),
                                  suffixIcon: query.isNotEmpty
                                      ? IconButton(
                                          onPressed: () {
                                            searchCtrl.clear();
                                            setSheetState(() {});
                                          },
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: p.inkSecondary,
                                          ),
                                        )
                                      : null,
                                  isDense: true,
                                  filled: true,
                                  fillColor: p.surfaceElevated,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: p.border),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(
                                      color: p.ink.withOpacity(0.45),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      Divider(height: 1, color: p.divider),

                      // Smooth Scrollable Wallet List (handles 6..50+ cards effortlessly!)
                      Flexible(
                        child: filteredCards.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 28,
                                ),
                                child: Text(
                                  isId
                                      ? 'Dompet "$query" tidak ditemukan.'
                                      : 'No wallet matching "$query".',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                physics: const BouncingScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(16, 10, 16, 20),
                                itemCount: filteredCards.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 6),
                                itemBuilder: (_, idx) {
                                  final card = filteredCards[idx];
                                  final isOppositeEnd =
                                      _mode == TransferMode.send &&
                                          _isOwnWalletTransfer &&
                                          (isDestination
                                              ? card.id == _selectedCardId
                                              : card.id == _destinationCardId);
                                  final frozenBlocked =
                                      ((_isOutgoing || isDestination) &&
                                          card.isFrozen);
                                  final blocked =
                                      frozenBlocked || isOppositeEnd;
                                  final bal = CurrencyFormatter.convert(
                                    amount: card.balance,
                                    fromCurrency: card.currency,
                                    toCurrency: state.displayCurrency,
                                  );
                                  final isSelected = isDestination
                                      ? card.id == _destinationCardId
                                      : card.id == _selectedCardId;
                                  final brand =
                                      WalletBrandRegistry.match(card.label);

                                  return Opacity(
                                    opacity: blocked ? 0.45 : 1.0,
                                    child: Material(
                                      color: isSelected
                                          ? p.positiveGreen.withOpacity(
                                              p.isDark ? 0.12 : 0.08,
                                            )
                                          : p.surfaceElevated,
                                      borderRadius: BorderRadius.circular(16),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        borderRadius:
                                            BorderRadius.circular(16),
                                        onTap: blocked
                                            ? () => AstralithHaptics.error()
                                            : () {
                                                AstralithHaptics.light();
                                                setState(() {
                                                  if (isDestination) {
                                                    _destinationCardId =
                                                        card.id;
                                                  } else {
                                                    _selectedCardId = card.id;
                                                  }
                                                });
                                                Navigator.of(sheetCtx).pop();
                                              },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 11,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: isSelected
                                                  ? p.positiveGreen
                                                      .withOpacity(0.55)
                                                  : p.border,
                                              width: isSelected ? 1.2 : 1.0,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              if (frozenBlocked)
                                                Container(
                                                  width: 42,
                                                  height: 32,
                                                  decoration: BoxDecoration(
                                                    color: AstralithColors
                                                        .frozenOverlay,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      10,
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: const AstralithIcon(
                                                    AwesomeIcon.snow,
                                                    size: 16,
                                                    color: AstralithColors
                                                        .expenseInk,
                                                  ),
                                                )
                                              else if (brand != null)
                                                SizedBox(
                                                  width: 42,
                                                  child: Center(
                                                    child: WalletBrandBadge(
                                                      brand: brand,
                                                      size: 30,
                                                      onColoredSurface: false,
                                                    ),
                                                  ),
                                                )
                                              else
                                                Container(
                                                  width: 42,
                                                  height: 32,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        card.colorTheme.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      10,
                                                    ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: AstralithIcon(
                                                    AwesomeIcon.wallet,
                                                    size: 16,
                                                    color:
                                                        card.colorTheme.onCard,
                                                  ),
                                                ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      card.label,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: p.ink,
                                                        fontSize: 14.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      isOppositeEnd
                                                          ? (isDestination
                                                              ? (isId
                                                                  ? 'Dompet asal'
                                                                  : 'Source wallet')
                                                              : (isId
                                                                  ? 'Dompet tujuan'
                                                                  : 'Destination wallet'))
                                                          : frozenBlocked
                                                              ? s.frozenBadge
                                                              : CurrencyFormatter
                                                                  .formatInline(
                                                                  bal,
                                                                  currency: state
                                                                      .displayCurrency,
                                                                  languageCode:
                                                                      state.user
                                                                          .languageCode,
                                                                  compact: true,
                                                                ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: frozenBlocked
                                                            ? AstralithColors
                                                                .errorRed
                                                            : p.inkSecondary,
                                                        fontSize: 12.5,
                                                        fontWeight: blocked
                                                            ? FontWeight.w700
                                                            : FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (isSelected) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  width: 24,
                                                  height: 24,
                                                  decoration: BoxDecoration(
                                                    color: p.positiveGreen,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  alignment: Alignment.center,
                                                  child:
                                                      const OpenUiAnimatedCheckmark(
                                                    size: 14,
                                                    color: Colors.white,
                                                    strokeWidth: 2.2,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(searchCtrl.dispose);
  }
}

/// Compact pill showing either Source ("DARI") or Destination ("KE") wallet with live balance.
class _WalletRoutePill extends StatelessWidget {
  const _WalletRoutePill({
    required this.tag,
    required this.card,
    required this.displayCurrency,
    required this.languageCode,
    required this.palette,
    required this.onTap,
  });

  final String tag;
  final WalletCard card;
  final String displayCurrency;
  final String languageCode;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bal = CurrencyFormatter.convert(
      amount: card.balance,
      fromCurrency: card.currency,
      toCurrency: displayCurrency,
    );
    final balStr = CurrencyFormatter.formatInline(
      bal,
      currency: displayCurrency,
      languageCode: languageCode,
      compact: true,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: card.isFrozen
                ? AstralithColors.errorRed.withOpacity(0.55)
                : palette.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  tag,
                  style: TextStyle(
                    color: palette.inkTertiary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 14,
                  color: palette.inkSecondary,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              card.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                balStr,
                maxLines: 1,
                style: AstralithTheme.numericStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: palette.inkSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumpadPillButton extends StatelessWidget {
  const _NumpadPillButton({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.isOperator = false,
    this.isBackspace = false,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isOperator;
  final bool isBackspace;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return SpringPressable(
      pressedScale: 0.91,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        height: isOperator ? 42 : 52,
        decoration: BoxDecoration(
          color: isOperator ? p.surfaceMuted : p.surfaceElevated,
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.center,
        child: isBackspace
            ? AstralithIcon(
                AwesomeIcon.backspace,
                color: p.ink,
                size: 21,
              )
            : Text(
                label,
                style: AstralithTheme.numericStyle(
                  fontSize: isOperator ? 20 : 22,
                  fontWeight: isOperator ? FontWeight.w700 : FontWeight.w600,
                  color: p.ink,
                ),
              ),
      ),
    );
  }
}
