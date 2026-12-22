import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/asset_logo_badge.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../data/models/debt_record.dart';
import '../../services/market_ticker_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/market_ticker_banner.dart';

/// Investment Portfolio & Total Net Worth Tracker powered by live MarketTickerService prices.
class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appAsync = ref.watch(astralithProvider);
    final state = appAsync.valueOrNull;
    final holdings = ref.watch(portfolioProvider);
    final market = ref.watch(marketTickerProvider);
    final privacy = ref.watch(privacyModeProvider);

    if (state == null) {
      return const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
      );
    }

    final isId = state.user.languageCode == 'id';
    final displayCurrency = state.displayCurrency;
    final snap = market.snapshot;

    // 1. Live Investment Portfolio totals in IDR -> displayCurrency
    double totalPortfolioIdr = 0;
    double totalCostIdr = 0;
    for (final h in holdings) {
      totalPortfolioIdr += h.currentValueIdr(snap);
      totalCostIdr += h.costBasisIdr();
    }
    final portfolioPnlIdr = totalPortfolioIdr - totalCostIdr;
    final portfolioPnlPct =
        totalCostIdr > 0 ? (portfolioPnlIdr / totalCostIdr) * 100.0 : 0.0;

    final portfolioDisplay = CurrencyFormatter.convert(
      amount: totalPortfolioIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );
    final pnlDisplay = CurrencyFormatter.convert(
      amount: portfolioPnlIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );

    // 2. Net Worth = Wallets + Savings (+ standalone Emergency Fund) + Investments - Unpaid Payables
    final emergencyCfg = ref.watch(emergencyFundProvider);
    final hasActiveLinkedEmergencyCard = emergencyCfg.isLinkedToWallet &&
        state.cardsById.containsKey(emergencyCfg.linkedCardId);
    final standaloneEmergencyDisplay = emergencyCfg.standaloneBalanceInCurrency(
      displayCurrency,
      hasActiveLinkedCard: hasActiveLinkedEmergencyCard,
    );
    final walletTotal = state.totalActiveBalance;
    final savingsTotal =
        state.totalSavingsSavedDisplay + standaloneEmergencyDisplay;
    double payableTotal = 0;
    for (final d in state.debtRecords) {
      if (!d.isSettled && d.type == DebtType.payable) {
        payableTotal += CurrencyFormatter.convert(
          amount: d.remainingAmount,
          fromCurrency: d.currency,
          toCurrency: displayCurrency,
        );
      }
    }
    final netWorth = walletTotal + savingsTotal + portfolioDisplay - payableTotal;

    String fmt(double v, {bool compact = true}) {
      if (privacy) return PrivacyModeService.maskedAmount(displayCurrency);
      return CurrencyFormatter.formatInline(
        v,
        currency: displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    final p = AstralithPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          AstralithHaptics.light();
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _AddHoldingSheet(
              displayCurrency: displayCurrency,
              languageCode: state.user.languageCode,
            ),
          );
        },
        backgroundColor: AstralithColors.solarYellow,
        foregroundColor: AstralithColors.obsidianBg,
        icon: const AstralithIcon(
          AwesomeIcon.addCircle,
          size: 20,
          color: AstralithColors.obsidianBg,
        ),
        label: Text(
          isId ? 'Tambah Aset' : 'Add Asset',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientAuroraBackdrop()),
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: p.surface,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: p.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            AwesomeIcon.arrowLeft,
                            size: 19,
                            color: p.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isId
                                  ? 'Portofolio & Kekayaan'
                                  : 'Portfolio & Net Worth',
                              style: AstralithTheme.displayStyle(
                                color: p.ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              snap != null
                                  ? '${isId ? 'Harga live' : 'Live prices'} · ${DateFormat('HH:mm').format(snap.updatedAt)}'
                                  : (isId ? 'Sinkronisasi harga...' : 'Syncing prices...'),
                              style: TextStyle(
                                color: p.inkSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: market.isLoading
                            ? null
                            : () {
                                AstralithHaptics.light();
                                ref
                                    .read(marketTickerProvider.notifier)
                                    .refresh();
                              },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AstralithColors.glassFill,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AstralithColors.glassBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: market.isLoading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AstralithColors.solarYellow,
                                  ),
                                )
                              : const AstralithIcon(
                                  AwesomeIcon.repeat,
                                  size: 18,
                                  color: AstralithColors.solarYellow,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 100),
                    children: [
                      // 0. Live Market Ticker moved here from Home for a cleaner dashboard
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: MarketTickerBanner(
                          displayCurrency: displayCurrency,
                          languageCode: state.user.languageCode,
                        ),
                      ),
                      // 1. Total Net Worth Hero Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: p.border),
                          boxShadow: p.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AstralithColors.solarYellowDeep
                                        .withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    isId
                                        ? 'TOTAL KEKAYAAN BERSIH'
                                        : 'TOTAL NET WORTH',
                                    style: TextStyle(
                                      color: p.isDark
                                          ? AstralithColors.solarYellow
                                          : const Color(0xFF9A7200),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                fmt(netWorth, compact: false),
                                style: AstralithTheme.numericStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            // 4-part Net Worth Breakdown Grid
                            Row(
                              children: [
                                Expanded(
                                  child: _NetWorthPill(
                                    label: isId ? 'Dompet' : 'Wallets',
                                    value: fmt(walletTotal),
                                    color: AstralithColors.skyCyan,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _NetWorthPill(
                                    label: isId ? 'Tabungan' : 'Savings',
                                    value: fmt(savingsTotal),
                                    color: p.positiveGreen,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _NetWorthPill(
                                    label: isId ? 'Investasi' : 'Investments',
                                    value: fmt(portfolioDisplay),
                                    color: AstralithColors.solarYellowDeep,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _NetWorthPill(
                                    label: isId ? 'Hutang' : 'Debts',
                                    value: payableTotal > 0
                                        ? '-${fmt(payableTotal)}'
                                        : fmt(0),
                                    color: AstralithColors.novaCoral,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 2. Portfolio P&L Banner
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                          boxShadow: p.cardShadow,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isId
                                        ? 'Nilai Portofolio Live'
                                        : 'Live Portfolio Value',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      fmt(portfolioDisplay, compact: false),
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: p.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (holdings.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: (portfolioPnlIdr >= 0
                                          ? p.positiveGreen
                                          : AstralithColors.novaCoral)
                                      .withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '${portfolioPnlIdr >= 0 ? '+' : ''}${portfolioPnlPct.toStringAsFixed(1)}%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: portfolioPnlIdr >= 0
                                            ? p.positiveGreen
                                            : AstralithColors.novaCoral,
                                      ),
                                    ),
                                    Text(
                                      privacy
                                          ? '••••'
                                          : '${portfolioPnlIdr >= 0 ? '+' : '-'}${fmt(pnlDisplay.abs())}',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: portfolioPnlIdr >= 0
                                            ? p.positiveGreen
                                            : AstralithColors.novaCoral,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      Text(
                        isId
                            ? 'ASET INVESTASI (${holdings.length})'
                            : 'HOLDINGS (${holdings.length})',
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                        ),
                      ),
                      const SizedBox(height: 10),

                      if (holdings.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.border),
                            boxShadow: p.cardShadow,
                          ),
                          child: Column(
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.chartTrend,
                                size: 32,
                                color: AstralithColors.solarYellowDeep,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isId
                                    ? 'Belum ada aset investasi'
                                    : 'No investment holdings yet',
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isId
                                    ? 'Catat Emas (gram), BTC/ETH, atau saham IDX (lot) & Global untuk pantau nilai + P&L live otomatis.'
                                    : 'Add Gold (g), BTC/ETH, or IDX/US stocks to track live value and P&L automatically.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...holdings.map((h) {
                          final valIdr = h.currentValueIdr(snap);
                          final valDisp = CurrencyFormatter.convert(
                            amount: valIdr,
                            fromCurrency: 'IDR',
                            toCurrency: displayCurrency,
                          );
                          final pnlPct = h.profitLossPercent(snap);
                          final isProfit = pnlPct >= 0;
                          final qtyStr = h.quantity == h.quantity.roundToDouble()
                              ? h.quantity.toStringAsFixed(0)
                              : h.quantity
                                  .toStringAsFixed(4)
                                  .replaceAll(RegExp(r'0+$'), '')
                                  .replaceAll(RegExp(r'\.$'), '');

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: p.border),
                              boxShadow: p.cardShadow,
                            ),
                            child: Row(
                              children: [
                                AssetLogoBadge(
                                  symbol: h.symbol,
                                  category: h.category,
                                  size: 44,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            h.symbol,
                                            style: TextStyle(
                                              color: p.ink,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              h.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: p.inkSecondary,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$qtyStr ${h.unitLabel(isId: isId)}',
                                        style: TextStyle(
                                          color: p.inkSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerRight,
                                        child: Text(
                                          fmt(valDisp),
                                          style: AstralithTheme.numericStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: p.ink,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${isProfit ? '+' : ''}${pnlPct.toStringAsFixed(1)}%',
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: isProfit
                                              ? p.positiveGreen
                                              : AstralithColors.novaCoral,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () {
                                    AstralithHaptics.light();
                                    ref
                                        .read(portfolioProvider.notifier)
                                        .removeHolding(h.id);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: AstralithIcon(
                                      AwesomeIcon.trash,
                                      size: 16,
                                      color: p.inkTertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NetWorthPill extends StatelessWidget {
  const _NetWorthPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: p.inkSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            height: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: AstralithTheme.numericStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: p.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddHoldingSheet extends ConsumerStatefulWidget {
  const _AddHoldingSheet({
    required this.displayCurrency,
    required this.languageCode,
  });

  final String displayCurrency;
  final String languageCode;

  @override
  ConsumerState<_AddHoldingSheet> createState() => _AddHoldingSheetState();
}

class _AddHoldingSheetState extends ConsumerState<_AddHoldingSheet> {
  final _marketService = MarketTickerService();
  final _searchCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _buyPriceCtrl = TextEditingController();

  MarketAssetCategory? _categoryFilter; // null = All
  String _query = '';
  bool _searching = false;
  bool _fetchingQuote = false;
  List<MarketQuote> _liveSearchResults = const [];
  Timer? _debounce;

  // Currently selected asset (default: BBCA or EMAS)
  String _selSymbol = 'BBCA';
  String _selName = 'Bank Central Asia';
  MarketAssetCategory _selCategory = MarketAssetCategory.idStock;
  MarketQuote? _selLiveQuote;

  @override
  void initState() {
    super.initState();
    _selectAsset(
      symbol: 'BBCA',
      name: 'Bank Central Asia',
      category: MarketAssetCategory.idStock,
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _qtyCtrl.dispose();
    _buyPriceCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    setState(() => _query = raw);
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _liveSearchResults = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 360), () async {
      final results = await _marketService.searchAssets(
        query: trimmed,
        category: _categoryFilter,
      );
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _liveSearchResults = results;
        _searching = false;
      });
    });
  }

  Future<void> _selectAsset({
    required String symbol,
    required String name,
    required MarketAssetCategory category,
    MarketQuote? knownQuote,
  }) async {
    final snap = ref.read(marketTickerProvider).snapshot;
    final snapQuote = knownQuote ??
        snap?.quotes
            .where((q) => q.symbol.toUpperCase() == symbol.toUpperCase())
            .firstOrNull;

    setState(() {
      _selSymbol = symbol.toUpperCase();
      _selName = name;
      _selCategory = category;
      _selLiveQuote = snapQuote;
      _fetchingQuote = snapQuote == null;
    });

    if (snapQuote != null) {
      ref.read(marketTickerProvider.notifier).upsertQuote(snapQuote);
      return;
    }

    final fetched = await _marketService.fetchSingleQuote(
      symbol: symbol,
      category: category,
      fallbackName: name,
    );
    if (!mounted || _selSymbol != symbol.toUpperCase()) return;
    setState(() {
      _selLiveQuote = fetched;
      _fetchingQuote = false;
    });
    if (fetched != null) {
      ref.read(marketTickerProvider.notifier).upsertQuote(fetched);
    }
  }

  double? _resolveLiveUnitPriceIdr(MarketSnapshot? snap) {
    final rate = snap?.usdIdrRate ?? 16200.0;
    final q = _selLiveQuote ??
        snap?.quotes
            .where((x) => x.symbol.toUpperCase() == _selSymbol.toUpperCase())
            .firstOrNull;
    if (q == null) return null;
    if (_selSymbol == 'EMAS' || _selSymbol == 'PERAK') {
      return MarketTickerService.goldIdrPerGram(q.price, rate);
    }
    if (_selCategory == MarketAssetCategory.idStock) {
      return q.price * 100.0; // 1 lot = 100 shares
    }
    if (q.currency == 'IDR') return q.price;
    return q.price * rate;
  }

  Future<void> _submit() async {
    final qty =
        double.tryParse(_qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    if (qty <= 0) {
      AstralithHaptics.error();
      return;
    }

    final snap = ref.read(marketTickerProvider).snapshot;
    if (_selLiveQuote != null) {
      ref.read(marketTickerProvider.notifier).upsertQuote(_selLiveQuote!);
    }
    final liveIdr = _resolveLiveUnitPriceIdr(snap);

    final rawBuy = double.tryParse(
      _buyPriceCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'),
    );
    double buyIdr;
    if (rawBuy != null && rawBuy > 0) {
      buyIdr = CurrencyFormatter.convert(
        amount: rawBuy,
        fromCurrency: widget.displayCurrency,
        toCurrency: 'IDR',
      );
    } else {
      buyIdr = liveIdr ?? 100000;
    }

    await ref.read(portfolioProvider.notifier).addOrUpdateHolding(
          symbol: _selSymbol,
          name: _selName,
          category: _selCategory,
          quantity: qty,
          avgBuyPriceIdr: buyIdr,
        );
    // Refresh live ticker so this new asset's real price stays synced
    ref.read(marketTickerProvider.notifier).refresh(silent: true);
    if (!mounted) return;
    AstralithHaptics.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.languageCode == 'id';
    final snap = ref.watch(marketTickerProvider).snapshot;
    final usdIdrRate = snap?.usdIdrRate ?? 16200.0;
    final liveIdr = _resolveLiveUnitPriceIdr(snap);
    final liveDisp = liveIdr != null
        ? CurrencyFormatter.convert(
            amount: liveIdr,
            fromCurrency: 'IDR',
            toCurrency: widget.displayCurrency,
          )
        : null;

    final qLower = _query.trim().toLowerCase();
    // Merge live universal search results + curated catalog (deduped)
    final displayed = <({
      String symbol,
      String name,
      MarketAssetCategory cat,
      MarketQuote? quote,
    })>[];
    final seen = <String>{};

    for (final q in _liveSearchResults) {
      if (_categoryFilter != null && q.category != _categoryFilter) continue;
      if (seen.add('${q.category.name}:${q.symbol.toUpperCase()}')) {
        displayed.add((
          symbol: q.symbol,
          name: isId ? q.nameId : q.nameEn,
          cat: q.category,
          quote: q,
        ));
      }
    }

    for (final c in MarketTickerService.popularCatalog) {
      if (_categoryFilter != null && c.category != _categoryFilter) continue;
      if (qLower.isNotEmpty &&
          !c.symbol.toLowerCase().contains(qLower) &&
          !c.nameId.toLowerCase().contains(qLower) &&
          !c.nameEn.toLowerCase().contains(qLower)) {
        continue;
      }
      if (seen.add('${c.category.name}:${c.symbol.toUpperCase()}')) {
        final matchQ = snap?.quotes
            .where((q) => q.symbol.toUpperCase() == c.symbol.toUpperCase())
            .firstOrNull;
        displayed.add((
          symbol: c.symbol,
          name: c.name(isId),
          cat: c.category,
          quote: matchQ,
        ));
      }
    }

    final unitHint = _selSymbol == 'EMAS' || _selSymbol == 'PERAK'
        ? (isId ? 'Jumlah (gram), misal: 5' : 'Quantity (grams), e.g. 5')
        : _selCategory == MarketAssetCategory.idStock
            ? (isId
                ? 'Jumlah (lot, 1 lot = 100 lbr), misal: 10'
                : 'Quantity (lots, 1 lot = 100 sh)')
            : (isId
                ? 'Jumlah unit/koin, misal: 0.25'
                : 'Quantity (coins/shares), e.g. 0.25');

    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom;
    final maxH = (mq.size.height - bottomInset - mq.padding.top - 16)
        .clamp(320.0, mq.size.height * 0.92);

    final p = AstralithPalette.of(context);
    final filterTabs = <(MarketAssetCategory?, String)>[
      (null, isId ? 'Semua' : 'All'),
      (MarketAssetCategory.idStock, isId ? 'Saham IDX' : 'IDX Stocks'),
      (MarketAssetCategory.crypto, isId ? 'Kripto' : 'Crypto'),
      (MarketAssetCategory.globalStock, isId ? 'Global' : 'Global'),
      (MarketAssetCategory.commodity, isId ? 'Komoditas' : 'Commodities'),
    ];

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                    Text(
                      isId ? 'Tambah Aset Portofolio' : 'Add Portfolio Asset',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isId
                          ? 'Semua saham IDX (Stockbit), kripto Binance, saham US & komoditas'
                          : 'All IDX stocks, Binance crypto, US/Global stocks & commodities',
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 1. Live Universal Search Field
                    TextField(
                      controller: _searchCtrl,
                      onChanged: _onSearchChanged,
                      style: TextStyle(color: p.ink, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: isId
                            ? 'Cari kode/nama (BBCA, BREN, PEPE, SUI, NVDA...)'
                            : 'Search ticker or name (BBCA, SUI, NVDA...)',
                        hintStyle:
                            TextStyle(color: p.inkTertiary, fontSize: 13),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(11),
                          child: AstralithIcon(
                            AwesomeIcon.search,
                            size: 17,
                            color: p.inkSecondary,
                          ),
                        ),
                        suffixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AstralithColors.solarYellow,
                                  ),
                                ),
                              )
                            : (_query.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: p.inkSecondary,
                                    ),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null),
                        isDense: true,
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(color: p.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 2. Category Filter Tabs
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: filterTabs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final (cat, label) = filterTabs[idx];
                          final active = _categoryFilter == cat;
                          return GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              setState(() => _categoryFilter = cat);
                              if (_query.trim().isNotEmpty) {
                                _onSearchChanged(_query);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: active
                                    ? p.pillActiveBg
                                    : p.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: active
                                      ? Colors.transparent
                                      : p.border,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: active
                                      ? p.pillActiveInk
                                      : p.inkSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 3. Scrollable Asset Selector List with REAL Official Logos
                    Container(
                      height: 178,
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      child: displayed.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  _searching
                                      ? (isId
                                          ? 'Mencari di Stockbit IDX, Binance & Global...'
                                          : 'Searching IDX, Binance & Global markets...')
                                      : (isId
                                          ? 'Aset tidak ditemukan. Coba ketik kode ticker resmi (misal BREN, SUI, META).'
                                          : 'No asset found. Try typing the exact ticker symbol.'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: p.inkSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: displayed.length.clamp(0, 50),
                              separatorBuilder: (_, __) => Divider(
                                height: 1,
                                indent: 56,
                                color: p.divider,
                              ),
                              itemBuilder: (_, idx) {
                                final item = displayed[idx];
                                final isSel = item.symbol.toUpperCase() ==
                                        _selSymbol &&
                                    item.cat == _selCategory;
                                final catTag = switch (item.cat) {
                                  MarketAssetCategory.idStock => 'IDX',
                                  MarketAssetCategory.crypto => 'Binance',
                                  MarketAssetCategory.globalStock => 'US',
                                  MarketAssetCategory.commodity =>
                                    isId ? 'Komoditas' : 'Comm',
                                };
                                final q = item.quote;
                                return InkWell(
                                  onTap: () {
                                    AstralithHaptics.light();
                                    _selectAsset(
                                      symbol: item.symbol,
                                      name: item.name,
                                      category: item.cat,
                                      knownQuote: q,
                                    );
                                  },
                                  child: Container(
                                    color: isSel
                                        ? p.pillActiveBg.withOpacity(
                                            p.isDark ? 0.14 : 0.08,
                                          )
                                        : Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        AssetLogoBadge(
                                          symbol: item.symbol,
                                          category: item.cat,
                                          size: 34,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    item.symbol,
                                                    style: TextStyle(
                                                      color: p.ink,
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 5,
                                                      vertical: 1.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: p.surface,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        6,
                                                      ),
                                                      border: Border.all(
                                                        color: p.border,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      catTag,
                                                      style: TextStyle(
                                                        color: p.inkSecondary,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: p.inkSecondary,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (q != null) ...[
                                          const SizedBox(width: 8),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                MarketTickerBanner
                                                    .formatMarketPrice(
                                                  q,
                                                  displayCurrency:
                                                      widget.displayCurrency,
                                                  usdIdrRate: usdIdrRate,
                                                  isId: isId,
                                                ),
                                                style:
                                                    AstralithTheme.numericStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: p.ink,
                                                ),
                                              ),
                                              Text(
                                                '${q.isPositive ? '+' : ''}${q.changePercent.toStringAsFixed(1)}%',
                                                style:
                                                    AstralithTheme.numericStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: q.isPositive
                                                      ? p.positiveGreen
                                                      : AstralithColors
                                                          .novaCoral,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (isSel) ...[
                                          const SizedBox(width: 6),
                                          Icon(
                                            Icons.check_circle_rounded,
                                            size: 18,
                                            color: p.positiveGreen,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    const SizedBox(height: 12),

                    // 4. Selected Asset Summary Banner with Official Logo & Live Price
                    Container(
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
                          AssetLogoBadge(
                            symbol: _selSymbol,
                            category: _selCategory,
                            size: 36,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_selSymbol · $_selName',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (_fetchingQuote)
                                  Text(
                                    isId
                                        ? 'Mengambil harga live...'
                                        : 'Fetching live price...',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 11.5,
                                    ),
                                  )
                                else if (liveDisp != null)
                                  Text(
                                    '${isId ? 'Harga live' : 'Live price'}: ${CurrencyFormatter.formatInline(liveDisp, currency: widget.displayCurrency, languageCode: widget.languageCode)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.isDark
                                          ? AstralithColors.solarYellow
                                          : const Color(0xFF9A7200),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                else
                                  Text(
                                    isId
                                        ? 'Masukkan harga beli manual di bawah'
                                        : 'Enter buy price below',
                                    style: TextStyle(
                                      color: p.inkSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),
                    TextField(
                      controller: _qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: p.ink),
                      decoration: InputDecoration(
                        labelText: unitHint,
                        labelStyle: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _buyPriceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: p.ink),
                      decoration: InputDecoration(
                        labelText: isId
                            ? 'Harga beli rata-rata per unit (${widget.displayCurrency}, opsional)'
                            : 'Avg buy price per unit (${widget.displayCurrency}, optional)',
                        labelStyle: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: p.surfaceElevated,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.pillActiveBg,
                        foregroundColor: p.pillActiveInk,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      child: Text(
                        isId ? 'Simpan ke Portofolio' : 'Save to Portfolio',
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
          ),
        ),
      ),
    );
  }
}
