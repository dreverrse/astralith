import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../data/models/debt_record.dart';
import '../../data/models/investment_holding.dart';
import '../../services/market_ticker_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/market_ticker_banner.dart';

/// Investment Portfolio & Total Net Worth Tracker powered by live MarketTickerService prices.
class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key});

  static Color _accentFor(MarketAssetCategory cat, String symbol) {
    if (symbol == 'EMAS') return AstralithColors.solarYellow;
    if (symbol == 'BTC') return AstralithColors.warningAmber;
    if (symbol == 'ETH') return AstralithColors.astralViolet;
    return switch (cat) {
      MarketAssetCategory.commodity => AstralithColors.solarYellow,
      MarketAssetCategory.crypto => AstralithColors.warningAmber,
      MarketAssetCategory.idStock => AstralithColors.skyCyan,
      MarketAssetCategory.globalStock => AstralithColors.mintEmerald,
    };
  }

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

    // 2. Net Worth = Wallets + Savings + Investments - Unpaid Payables
    final walletTotal = state.totalActiveBalance;
    final savingsTotal = state.totalSavingsSavedDisplay;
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
                              style: TextStyle(
                                color: p.ink,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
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
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF21222E), Color(0xFF14141C)],
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AstralithColors.solarYellow.withOpacity(0.28),
                          ),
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
                                    color: AstralithColors.solarYellow
                                        .withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    isId
                                        ? 'TOTAL KEKAYAAN BERSIH'
                                        : 'TOTAL NET WORTH',
                                    style: const TextStyle(
                                      color: AstralithColors.solarYellow,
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
                                  color: AstralithColors.pureWhite,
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
                                    color: AstralithColors.vibrantGreen,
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
                                    color: AstralithColors.solarYellow,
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
                          color: const Color(0xFF1A1A22),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.08),
                          ),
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
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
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
                                        color: AstralithColors.pureWhite,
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
                                          ? AstralithColors.vibrantGreen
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
                                            ? AstralithColors.vibrantGreen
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
                                            ? AstralithColors.vibrantGreen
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
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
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
                            color: const Color(0xFF181820),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.07),
                            ),
                          ),
                          child: Column(
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.sparkle,
                                size: 32,
                                color: AstralithColors.solarYellow,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isId
                                    ? 'Belum ada aset investasi'
                                    : 'No investment holdings yet',
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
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
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...holdings.map((h) {
                          final accent = _accentFor(h.category, h.symbol);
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
                              color: const Color(0xFF1A1A22),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: accent.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  alignment: Alignment.center,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                      child: Text(
                                        h.symbol,
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        h.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$qtyStr ${h.unitLabel(isId: isId)}',
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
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
                                            color: AstralithColors.pureWhite,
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
                                              ? AstralithColors.vibrantGreen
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
                                      color: Colors.white.withOpacity(0.38),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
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
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AstralithTheme.numericStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AstralithColors.pureWhite,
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
  static const _presets = <({
    String symbol,
    String nameId,
    String nameEn,
    MarketAssetCategory cat,
  })>[
    (
      symbol: 'EMAS',
      nameId: 'Emas (gram)',
      nameEn: 'Gold (g)',
      cat: MarketAssetCategory.commodity,
    ),
    (
      symbol: 'PERAK',
      nameId: 'Perak (gram)',
      nameEn: 'Silver (g)',
      cat: MarketAssetCategory.commodity,
    ),
    (
      symbol: 'BTC',
      nameId: 'Bitcoin',
      nameEn: 'Bitcoin',
      cat: MarketAssetCategory.crypto,
    ),
    (
      symbol: 'ETH',
      nameId: 'Ethereum',
      nameEn: 'Ethereum',
      cat: MarketAssetCategory.crypto,
    ),
    (
      symbol: 'SOL',
      nameId: 'Solana',
      nameEn: 'Solana',
      cat: MarketAssetCategory.crypto,
    ),
    (
      symbol: 'BBCA',
      nameId: 'Bank BCA (lot)',
      nameEn: 'Bank BCA (lot)',
      cat: MarketAssetCategory.idStock,
    ),
    (
      symbol: 'BBRI',
      nameId: 'Bank BRI (lot)',
      nameEn: 'Bank BRI (lot)',
      cat: MarketAssetCategory.idStock,
    ),
    (
      symbol: 'BMRI',
      nameId: 'Bank Mandiri (lot)',
      nameEn: 'Bank Mandiri (lot)',
      cat: MarketAssetCategory.idStock,
    ),
    (
      symbol: 'TLKM',
      nameId: 'Telkom (lot)',
      nameEn: 'Telkom (lot)',
      cat: MarketAssetCategory.idStock,
    ),
    (
      symbol: 'ANTM',
      nameId: 'Antam (lot)',
      nameEn: 'Antam (lot)',
      cat: MarketAssetCategory.idStock,
    ),
    (
      symbol: 'NVDA',
      nameId: 'NVIDIA',
      nameEn: 'NVIDIA',
      cat: MarketAssetCategory.globalStock,
    ),
    (
      symbol: 'AAPL',
      nameId: 'Apple',
      nameEn: 'Apple',
      cat: MarketAssetCategory.globalStock,
    ),
  ];

  int _selectedIdx = 0;
  final _qtyCtrl = TextEditingController();
  final _buyPriceCtrl = TextEditingController();

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _buyPriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final preset = _presets[_selectedIdx];
    final qty =
        double.tryParse(_qtyCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    if (qty <= 0) {
      AstralithHaptics.error();
      return;
    }

    final snap = ref.read(marketTickerProvider).snapshot;
    final liveIdr = InvestmentHolding.liveUnitPriceIdr(
      symbol: preset.symbol,
      category: preset.cat,
      snapshot: snap,
    );

    final rawBuy =
        double.tryParse(_buyPriceCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'));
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

    final isId = widget.languageCode == 'id';
    await ref.read(portfolioProvider.notifier).addOrUpdateHolding(
          symbol: preset.symbol,
          name: isId ? preset.nameId : preset.nameEn,
          category: preset.cat,
          quantity: qty,
          avgBuyPriceIdr: buyIdr,
        );
    if (!mounted) return;
    AstralithHaptics.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isId = widget.languageCode == 'id';
    final preset = _presets[_selectedIdx];
    final snap = ref.watch(marketTickerProvider).snapshot;
    final liveIdr = InvestmentHolding.liveUnitPriceIdr(
      symbol: preset.symbol,
      category: preset.cat,
      snapshot: snap,
    );
    final liveDisp = liveIdr != null
        ? CurrencyFormatter.convert(
            amount: liveIdr,
            fromCurrency: 'IDR',
            toCurrency: widget.displayCurrency,
          )
        : null;

    final unitHint = preset.symbol == 'EMAS' || preset.symbol == 'PERAK'
        ? (isId ? 'Jumlah (gram), misal: 5' : 'Quantity (grams), e.g. 5')
        : preset.cat == MarketAssetCategory.idStock
            ? (isId
                ? 'Jumlah (lot, 1 lot = 100 lbr), misal: 10'
                : 'Quantity (lots, 1 lot = 100 sh)')
            : (isId ? 'Jumlah unit/koin, misal: 0.05' : 'Quantity, e.g. 0.05');

    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom;
    final maxH = (mq.size.height - bottomInset - mq.padding.top - 24)
        .clamp(280.0, mq.size.height * 0.88);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF171720),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AstralithTheme.sheetRadius),
              ),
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
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isId ? 'Tambah Aset Portofolio' : 'Add Portfolio Asset',
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: List.generate(_presets.length, (i) {
                        final p = _presets[i];
                        final sel = i == _selectedIdx;
                        return GestureDetector(
                          onTap: () {
                            AstralithHaptics.light();
                            setState(() => _selectedIdx = i);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: sel
                                  ? AstralithColors.solarYellow
                                  : Colors.white.withOpacity(0.07),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              p.symbol,
                              style: TextStyle(
                                color: sel
                                    ? AstralithColors.obsidianBg
                                    : AstralithColors.pureWhite,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    if (liveDisp != null)
                      Text(
                        '${isId ? 'Harga live saat ini' : 'Current live price'}: ${CurrencyFormatter.formatInline(liveDisp, currency: widget.displayCurrency, languageCode: widget.languageCode)}',
                        style: const TextStyle(
                          color: AstralithColors.solarYellow,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: const TextStyle(color: AstralithColors.pureWhite),
                      decoration: InputDecoration(
                        labelText: unitHint,
                        labelStyle: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: const Color(0xFF111118),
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
                      style: const TextStyle(color: AstralithColors.pureWhite),
                      decoration: InputDecoration(
                        labelText: isId
                            ? 'Harga beli rata-rata per unit (${widget.displayCurrency}, opsional)'
                            : 'Avg buy price per unit (${widget.displayCurrency}, optional)',
                        labelStyle: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 13,
                        ),
                        filled: true,
                        fillColor: const Color(0xFF111118),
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
                        backgroundColor: AstralithColors.solarYellow,
                        foregroundColor: AstralithColors.obsidianBg,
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
