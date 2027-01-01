import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/utils/thousands_input_formatter.dart';
import '../../core/widgets/asset_logo_badge.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../data/models/investment_holding.dart';
import '../../services/market_ticker_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';

/// Rich Asset Detail Screen inspired by sleek wealth trackers:
/// - Hero gradient card with large transparent ticker watermark + unrealized P&L + cost basis
/// - Current Value card with % pill, Today's change, Live price & Average buy price
/// - Side-by-side "+ Beli" & "Jual" pill buttons (live DCA averaging & partial/full sell)
/// - Interactive Area Price Chart (1B / 3B / 6B / 1T) with dashed "Average Buy Price" reference line!
class AssetDetailScreen extends ConsumerStatefulWidget {
  const AssetDetailScreen({
    super.key,
    required this.holdingId,
  });

  final String holdingId;

  @override
  ConsumerState<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends ConsumerState<AssetDetailScreen>
    with SingleTickerProviderStateMixin {
  static const _ranges = ['1B', '3B', '6B', '1T'];
  String _selectedRange = '3B';
  bool _loadingHistory = true;
  List<({DateTime time, double price})> _history = const [];
  int? _scrubIndex;
  late final AnimationController _chartDrawCtrl;

  @override
  void initState() {
    super.initState();
    _chartDrawCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadChart());
  }

  @override
  void dispose() {
    _chartDrawCtrl.dispose();
    super.dispose();
  }

  InvestmentHolding? _findHolding(List<InvestmentHolding> holdings) {
    for (final h in holdings) {
      if (h.id == widget.holdingId) return h;
    }
    return null;
  }

  Future<void> _loadChart() async {
    final holding = _findHolding(ref.read(portfolioProvider));
    if (holding == null) return;
    if (mounted) {
      setState(() {
        _loadingHistory = true;
        _scrubIndex = null;
      });
    }
    final pts = await MarketTickerService().fetchPriceHistory(
      symbol: holding.symbol,
      category: holding.category,
      rangeKey: _selectedRange,
    );
    if (!mounted) return;
    setState(() {
      _history = pts;
      _loadingHistory = false;
    });
    _chartDrawCtrl.forward(from: 0.0);
  }

  List<Color> _heroGradientFor(InvestmentHolding h) {
    switch (h.category) {
      case MarketAssetCategory.globalStock:
        return const [Color(0xFF3976BC), Color(0xFF1E5090), Color(0xFF14386B)];
      case MarketAssetCategory.idStock:
        return const [Color(0xFF168A5C), Color(0xFF0E6844), Color(0xFF094B31)];
      case MarketAssetCategory.crypto:
        return const [Color(0xFF6B4CE6), Color(0xFF4A2EB8), Color(0xFF2E1B7A)];
      case MarketAssetCategory.commodity:
        return const [Color(0xFFC28B22), Color(0xFF966712), Color(0xFF6B4608)];
    }
  }

  /// Converts a raw MarketTickerService history point price into the exact unit price
  /// displayed on the "Harga sekarang" / "Rata-rata beli" rows.
  double _displayUnitPriceFromRaw({
    required double rawQuotePrice,
    required InvestmentHolding holding,
    required double usdIdrRate,
    required String displayCurrency,
  }) {
    if (holding.symbol == 'EMAS' || holding.symbol == 'PERAK') {
      final idrPerGram = MarketTickerService.goldIdrPerGram(
        rawQuotePrice,
        usdIdrRate,
      );
      return CurrencyFormatter.convert(
        amount: idrPerGram,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
    }
    if (holding.category == MarketAssetCategory.idStock) {
      return CurrencyFormatter.convert(
        amount: rawQuotePrice,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
    }
    // Crypto & Global stocks: keep native USD for crisp unit quote like "$341.43"
    return rawQuotePrice;
  }

  /// Generates a clean deterministic fallback series when offline so the chart stays visual.
  List<({DateTime time, double price})> _buildFallbackSeries({
    required double currentUnit,
    required double avgUnit,
    required int seed,
  }) {
    final days = switch (_selectedRange) {
      '1B' => 30,
      '3B' => 90,
      '6B' => 180,
      _ => 365,
    };
    final now = DateTime.now();
    final start = avgUnit > 0 ? avgUnit : currentUnit * 0.94;
    final count = 36;
    final rng = math.Random(seed ^ _selectedRange.hashCode);
    final pts = <({DateTime time, double price})>[];
    for (int i = 0; i < count; i++) {
      final t = i / (count - 1);
      final base = start + (currentUnit - start) * t;
      final wave = math.sin(t * math.pi * 4.5 + (seed % 7)) * 0.035 +
          (rng.nextDouble() - 0.5) * 0.03;
      final val = i == count - 1 ? currentUnit : (base * (1 + wave)).clamp(0.0001, double.infinity);
      final dt = now.subtract(Duration(days: ((1 - t) * days).round()));
      pts.add((time: dt, price: val));
    }
    return pts;
  }

  String _formatShortDate(DateTime dt, bool isId) {
    const idMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    const enMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = (isId ? idMonths : enMonths)[dt.month - 1];
    return '${dt.day} $m';
  }

  String _rangeLabel(String key, bool isId) => switch (key) {
        '1B' => isId ? '1 bln' : '1 mo',
        '3B' => isId ? '3 bln' : '3 mo',
        '6B' => isId ? '6 bln' : '6 mo',
        _ => isId ? '1 thn' : '1 yr',
      };

  Future<void> _openBuyMoreSheet(
    InvestmentHolding holding,
    MarketSnapshot? snap,
    String displayCurrency,
    bool isId,
  ) async {
    final qtyCtrl = TextEditingController();
    final liveIdr = InvestmentHolding.liveUnitPriceIdr(
          symbol: holding.symbol,
          category: holding.category,
          snapshot: snap,
        ) ??
        holding.avgBuyPriceIdr;
    final liveRate = snap?.usdIdrRate ?? CurrencyFormatter.usdToIdrRate;
    final liveDisp = CurrencyFormatter.convert(
      amount: liveIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
      customUsdToIdrRate: liveRate,
    );
    final priceCtrl = TextEditingController(
      text: ThousandsSeparatorInputFormatter.formatInitial(
        liveDisp,
        isIdr: displayCurrency == 'IDR',
      ),
    );
    final unit = holding.unitLabel(isId: isId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = AstralithPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SafeArea(
            top: false,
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
                  '${isId ? 'Beli Tambahan' : 'Buy More'} · ${holding.symbol}',
                  style: AstralithTheme.displayStyle(
                    color: p.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isId
                      ? 'Rata-rata harga beli akan dihitung ulang otomatis (DCA).'
                      : 'Average buy price will recalculate automatically (DCA).',
                  style: TextStyle(color: p.inkSecondary, fontSize: 12),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: qtyCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: isId
                        ? 'Jumlah ($unit)'
                        : 'Quantity ($unit)',
                    hintText: '1',
                    labelStyle: TextStyle(color: p.inkSecondary),
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [ThousandsSeparatorInputFormatter()],
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: isId
                        ? 'Harga beli per $unit ($displayCurrency)'
                        : 'Buy price per $unit ($displayCurrency)',
                    labelStyle: TextStyle(color: p.inkSecondary),
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.border),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final qty = double.tryParse(
                          qtyCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0;
                    if (qty <= 0) {
                      AstralithHaptics.error();
                      return;
                    }
                    final dispPrice = ThousandsSeparatorInputFormatter.parse(
                          priceCtrl.text,
                        ) ??
                        liveDisp;
                    final buyIdr = CurrencyFormatter.convert(
                      amount: dispPrice,
                      fromCurrency: displayCurrency,
                      toCurrency: 'IDR',
                      customUsdToIdrRate: liveRate,
                    );
                    await ref
                        .read(portfolioProvider.notifier)
                        .addOrUpdateHolding(
                          symbol: holding.symbol,
                          name: holding.name,
                          category: holding.category,
                          quantity: qty,
                          avgBuyPriceIdr: buyIdr > 0 ? buyIdr : liveIdr,
                        );
                    AstralithHaptics.success();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.pillActiveBg,
                    foregroundColor: p.pillActiveInk,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    isId ? '+ Tambah Porsi' : '+ Confirm Buy',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    qtyCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _openSellSheet(
    InvestmentHolding holding,
    bool isId,
  ) async {
    final qtyCtrl = TextEditingController();
    final unit = holding.unitLabel(isId: isId);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = AstralithPalette.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: p.borderStrong)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SafeArea(
            top: false,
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
                  '${isId ? 'Jual Aset' : 'Sell Asset'} · ${holding.symbol}',
                  style: AstralithTheme.displayStyle(
                    color: p.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isId
                      ? 'Dimiliki: ${holding.quantity.toStringAsFixed(holding.quantity == holding.quantity.roundToDouble() ? 0 : 4)} $unit'
                      : 'Owned: ${holding.quantity.toStringAsFixed(holding.quantity == holding.quantity.roundToDouble() ? 0 : 4)} $unit',
                  style: TextStyle(color: p.inkSecondary, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final pct in const [0.25, 0.50, 0.75, 1.0])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              final val = holding.quantity * pct;
                              qtyCtrl.text = val == val.roundToDouble()
                                  ? val.round().toString()
                                  : val
                                      .toStringAsFixed(4)
                                      .replaceAll(RegExp(r'0+$'), '')
                                      .replaceAll(RegExp(r'\.$'), '');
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
                                '${(pct * 100).round()}%',
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: isId
                        ? 'Jumlah dijual ($unit)'
                        : 'Quantity to sell ($unit)',
                    labelStyle: TextStyle(color: p.inkSecondary),
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.border),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final sellQty = double.tryParse(
                          qtyCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0;
                    if (sellQty <= 0) {
                      AstralithHaptics.error();
                      return;
                    }
                    final soldAll = sellQty >= holding.quantity - 1e-8;
                    await ref.read(portfolioProvider.notifier).sellHolding(
                          id: holding.id,
                          sellQuantity: sellQty,
                        );
                    AstralithHaptics.success();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (soldAll && mounted) Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AstralithColors.novaCoral,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    isId ? 'Konfirmasi Jual' : 'Confirm Sell',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    qtyCtrl.dispose();
  }

  Future<void> _confirmDeleteHolding(
    InvestmentHolding holding,
    bool isId,
  ) async {
    AstralithHaptics.medium();
    final p = AstralithPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.borderStrong),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AstralithColors.errorRed.withOpacity(0.14),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const AstralithIcon(
                AwesomeIcon.trash,
                size: 16,
                color: AstralithColors.errorRed,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isId ? 'Hapus Aset?' : 'Delete Asset?',
                style: TextStyle(
                  color: p.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          isId
              ? 'Yakin ingin menghapus "${holding.name} (${holding.symbol})" dari portofolio?'
              : 'Remove "${holding.name} (${holding.symbol})" permanently from your portfolio?',
          style: TextStyle(
            color: p.inkSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              isId ? 'Batal' : 'Cancel',
              style: TextStyle(
                color: p.inkSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.errorRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              isId ? 'Hapus Aset' : 'Delete Asset',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(portfolioProvider.notifier).removeHolding(holding.id);
    AstralithHaptics.success();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final appState = ref.watch(astralithProvider).valueOrNull;
    final holdings = ref.watch(portfolioProvider);
    final market = ref.watch(marketTickerProvider);
    final privacy = ref.watch(privacyModeProvider);

    final holding = _findHolding(holdings);
    if (appState == null || holding == null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Kembali', style: TextStyle(color: p.ink)),
          ),
        ),
      );
    }

    final isId = appState.user.languageCode == 'id';
    final displayCurrency = appState.displayCurrency;
    final snap = market.snapshot;
    final usdIdrRate = snap?.usdIdrRate ?? CurrencyFormatter.usdToIdrRate;

    MarketQuote? quote;
    if (snap != null) {
      for (final q in snap.quotes) {
        if (q.symbol.toUpperCase() == holding.symbol.toUpperCase()) {
          quote = q;
          break;
        }
      }
    }

    final curValIdr = holding.currentValueIdr(snap);
    final costIdr = holding.costBasisIdr();
    final pnlIdr = curValIdr - costIdr;
    final pnlPct = costIdr > 0 ? (pnlIdr / costIdr) * 100.0 : 0.0;

    final curValDisp = CurrencyFormatter.convert(
      amount: curValIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
      customUsdToIdrRate: usdIdrRate,
    );
    final costDisp = CurrencyFormatter.convert(
      amount: costIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
      customUsdToIdrRate: usdIdrRate,
    );
    final pnlDisp = curValDisp - costDisp;

    final dayChangePct = quote?.changePercent ?? 0.0;
    final dayChangeDisp = curValDisp * (dayChangePct / 100.0);

    // Native quote unit display (USD for US stocks & crypto; IDR/displayCurrency for Gold & IDX)
    final isUsdNative = holding.category == MarketAssetCategory.globalStock ||
        holding.category == MarketAssetCategory.crypto;
    final double liveUnitDisplay;
    final double avgUnitDisplay;
    if (isUsdNative) {
      liveUnitDisplay = quote != null && quote.price > 0
          ? quote.price
          : (holding.avgBuyPriceIdr / usdIdrRate);
      avgUnitDisplay = holding.avgBuyPriceIdr / usdIdrRate;
    } else if (holding.category == MarketAssetCategory.idStock) {
      final liveLotIdr = InvestmentHolding.liveUnitPriceIdr(
            symbol: holding.symbol,
            category: holding.category,
            snapshot: snap,
          ) ??
          holding.avgBuyPriceIdr;
      // Per share price (lot / 100) for clean readability
      liveUnitDisplay = CurrencyFormatter.convert(
        amount: liveLotIdr / 100.0,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
      avgUnitDisplay = CurrencyFormatter.convert(
        amount: holding.avgBuyPriceIdr / 100.0,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
    } else {
      final liveGramIdr = InvestmentHolding.liveUnitPriceIdr(
            symbol: holding.symbol,
            category: holding.category,
            snapshot: snap,
          ) ??
          holding.avgBuyPriceIdr;
      liveUnitDisplay = CurrencyFormatter.convert(
        amount: liveGramIdr,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
      avgUnitDisplay = CurrencyFormatter.convert(
        amount: holding.avgBuyPriceIdr,
        fromCurrency: 'IDR',
        toCurrency: displayCurrency,
        customUsdToIdrRate: usdIdrRate,
      );
    }

    String fmtVal(double v, {bool showPlus = false}) {
      if (privacy) return PrivacyModeService.maskedAmount(displayCurrency);
      final sign = showPlus && v > 0 ? '+' : '';
      return '$sign${CurrencyFormatter.formatInline(v, currency: displayCurrency, languageCode: appState.user.languageCode)}';
    }

    String fmtUnit(double v) {
      if (isUsdNative) {
        final dec = v >= 100 ? 2 : (v >= 1 ? 2 : 4);
        return '\$${v.toStringAsFixed(dec)}';
      }
      return CurrencyFormatter.formatInline(
        v,
        currency: displayCurrency,
        languageCode: appState.user.languageCode,
      );
    }

    // Map live history into display unit space (or clean fallback curve)
    final chartPoints = _history.length >= 2
        ? _history
            .map(
              (pt) => (
                time: pt.time,
                price: _displayUnitPriceFromRaw(
                  rawQuotePrice: pt.price,
                  holding: holding,
                  usdIdrRate: usdIdrRate,
                  displayCurrency: displayCurrency,
                ),
              ),
            )
            .toList()
        : _buildFallbackSeries(
            currentUnit: liveUnitDisplay,
            avgUnit: avgUnitDisplay,
            seed: holding.symbol.hashCode,
          );

    final firstChartPrice = chartPoints.first.price;
    final lastChartPrice = chartPoints.last.price;
    final rangePct = firstChartPrice > 0
        ? ((lastChartPrice - firstChartPrice) / firstChartPrice) * 100.0
        : 0.0;
    final chartPositive = rangePct >= 0;
    final chartColor = chartPositive
        ? (p.isDark ? AstralithColors.mintEmerald : const Color(0xFF0E8F3E))
        : AstralithColors.novaCoral;

    final heroGrad = _heroGradientFor(holding);
    final updatedTimeStr = snap != null
        ? '${isId ? 'hari ini' : 'today'} ${DateFormat('HH.mm').format(snap.updatedAt)}'
        : '';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Column(
            children: [
              // Clean Top Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Row(
                  children: [
                    Material(
                      color: p.surface,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          AstralithHaptics.light();
                          Navigator.of(context).pop();
                        },
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: p.border),
                          ),
                          alignment: Alignment.center,
                          child: AstralithIcon(
                            AwesomeIcon.arrowLeft,
                            size: 18,
                            color: p.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    AssetLogoBadge(
                      symbol: holding.symbol,
                      category: holding.category,
                      size: 32,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            holding.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AstralithTheme.displayStyle(
                              color: p.ink,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${holding.symbol} · ${holding.quantity.toStringAsFixed(holding.quantity == holding.quantity.roundToDouble() ? 0 : 4)} ${holding.unitLabel(isId: isId)}',
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: isId ? 'Hapus Aset' : 'Delete Asset',
                      child: Material(
                        color: AstralithColors.errorRed
                            .withOpacity(p.isDark ? 0.14 : 0.09),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _confirmDeleteHolding(holding, isId),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    AstralithColors.errorRed.withOpacity(0.32),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const AstralithIcon(
                              AwesomeIcon.trash,
                              size: 16,
                              color: AstralithColors.errorRed,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                  children: [
                    // 1. HERO GRADIENT CARD WITH WATERMARK TICKER (Matches ref1.jpg!)
                    Container(
                      height: 158,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: heroGrad,
                        ),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: heroGrad.first.withOpacity(
                              p.isDark ? 0.28 : 0.26,
                            ),
                            blurRadius: 22,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Stack(
                          children: [
                            // Large Watermark Ticker in top-right
                            Positioned(
                              right: 16,
                              top: 8,
                              child: Text(
                                holding.symbol.toUpperCase(),
                                style: AstralithTheme.displayStyle(
                                  color: Colors.white.withOpacity(0.14),
                                  fontSize: 56,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1.5,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Spacer(),
                                  Text(
                                    pnlDisp >= 0
                                        ? (isId
                                            ? 'Untung belum terealisasi'
                                            : 'Unrealized profit')
                                        : (isId
                                            ? 'Rugi belum terealisasi'
                                            : 'Unrealized loss'),
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.78),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '${fmtVal(pnlDisp, showPlus: true)} (${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%)',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${isId ? 'Modal' : 'Cost'} ${fmtVal(costDisp)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.76),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (updatedTimeStr.isNotEmpty)
                                        Text(
                                          updatedTimeStr,
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.68),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 2. CURRENT VALUE CARD (Matches ref1.jpg!)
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
                          Text(
                            isId ? 'Nilai sekarang' : 'Current value',
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    fmtVal(curValDisp),
                                    style: AstralithTheme.numericStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      color: p.ink,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: (pnlPct >= 0
                                          ? p.positiveGreen
                                          : AstralithColors.novaCoral)
                                      .withOpacity(p.isDark ? 0.18 : 0.13),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%',
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: pnlPct >= 0
                                        ? p.positiveGreen
                                        : AstralithColors.novaCoral,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isId
                                ? '${pnlDisp >= 0 ? 'Untung' : 'Rugi'} ${fmtVal(pnlDisp.abs())} dari modal ${fmtVal(costDisp)}'
                                : '${pnlDisp >= 0 ? 'Profit' : 'Loss'} ${fmtVal(pnlDisp.abs())} from ${fmtVal(costDisp)} cost',
                            style: TextStyle(
                              color: p.inkSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Divider(height: 1, color: p.divider),
                          const SizedBox(height: 12),
                          _StatDetailRow(
                            label: isId ? 'Hari ini' : 'Today',
                            value:
                                '${fmtVal(dayChangeDisp, showPlus: true)} (${dayChangePct >= 0 ? '+' : ''}${dayChangePct.toStringAsFixed(1)}%)',
                            valueColor: dayChangePct >= 0
                                ? p.positiveGreen
                                : AstralithColors.novaCoral,
                            palette: p,
                          ),
                          const SizedBox(height: 9),
                          _StatDetailRow(
                            label: isId ? 'Harga sekarang' : 'Current price',
                            value: fmtUnit(liveUnitDisplay),
                            palette: p,
                          ),
                          const SizedBox(height: 9),
                          _StatDetailRow(
                            label: isId ? 'Rata-rata beli' : 'Average buy',
                            value: fmtUnit(avgUnitDisplay),
                            palette: p,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 3. SIDE-BY-SIDE "+ Beli" & "Jual" PILL BUTTONS (Matches ref1.jpg!)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              AstralithHaptics.light();
                              _openBuyMoreSheet(
                                holding,
                                snap,
                                displayCurrency,
                                isId,
                              );
                            },
                            icon: Icon(
                              Icons.add_rounded,
                              size: 19,
                              color: p.pillActiveInk,
                            ),
                            label: Text(
                              isId ? 'Beli' : 'Buy',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.pillActiveBg,
                              foregroundColor: p.pillActiveInk,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              AstralithHaptics.light();
                              _openSellSheet(holding, isId);
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: p.surface,
                              foregroundColor: p.ink,
                              side: BorderSide(color: p.borderStrong),
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              isId ? 'Jual' : 'Sell',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // 4. INTERACTIVE PRICE AREA CHART CARD WITH DASHED AVG BUY LINE (Matches ref1.jpg!)
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: p.border),
                        boxShadow: p.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                _scrubIndex != null &&
                                        _scrubIndex! < chartPoints.length
                                    ? '${fmtUnit(chartPoints[_scrubIndex!].price)} · ${_formatShortDate(chartPoints[_scrubIndex!].time, isId)}'
                                    : (isId ? 'Harga' : 'Price'),
                                style: TextStyle(
                                  color: p.ink,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              if (_loadingHistory)
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: p.inkSecondary,
                                  ),
                                )
                              else
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${rangePct >= 0 ? '+' : ''}${rangePct.toStringAsFixed(1)}%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: chartColor,
                                      ),
                                    ),
                                    Text(
                                      ' · ${_rangeLabel(_selectedRange, isId)}',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Interactive Scrubbable Area Chart with Revolut (1375534182) glow-draw
                          // & Family (1644004465) haptic vertical scrub guide
                          SizedBox(
                            height: 174,
                            child: LayoutBuilder(
                              builder: (_, constraints) {
                                final w = constraints.maxWidth;
                                return GestureDetector(
                                  onHorizontalDragUpdate: (d) {
                                    if (chartPoints.isEmpty || w <= 0) return;
                                    final idx = ((d.localPosition.dx / w) *
                                            (chartPoints.length - 1))
                                        .round()
                                        .clamp(0, chartPoints.length - 1);
                                    if (idx != _scrubIndex) {
                                      AstralithHaptics.light();
                                      setState(() => _scrubIndex = idx);
                                    }
                                  },
                                  onHorizontalDragEnd: (_) =>
                                      setState(() => _scrubIndex = null),
                                  onTapUp: (_) =>
                                      setState(() => _scrubIndex = null),
                                  child: AnimatedBuilder(
                                    animation: _chartDrawCtrl,
                                    builder: (_, __) => CustomPaint(
                                      size: Size(w, 174),
                                      painter: _AssetPriceAreaChartPainter(
                                        points: chartPoints
                                            .map((e) => e.price)
                                            .toList(),
                                        avgBuyPrice: avgUnitDisplay,
                                        lineColor: chartColor,
                                        dashColor: p.inkTertiary,
                                        badgeBg: p.surfaceElevated,
                                        badgeInk: p.inkSecondary,
                                        avgLabel:
                                            '↓ ${isId ? 'Rata-rata beli' : 'Avg buy'} ${fmtUnit(avgUnitDisplay)}',
                                        scrubIndex: _scrubIndex,
                                        drawProgress: MediaQuery
                                                .disableAnimationsOf(context)
                                            ? 1.0
                                            : Curves.easeOutCubic
                                                .transform(_chartDrawCtrl.value),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Date Axis Labels (Start · Mid · Today)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _formatShortDate(chartPoints.first.time, isId),
                                style: TextStyle(
                                  color: p.inkTertiary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _formatShortDate(
                                  chartPoints[chartPoints.length ~/ 2].time,
                                  isId,
                                ),
                                style: TextStyle(
                                  color: p.inkTertiary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                isId ? 'Hari ini' : 'Today',
                                style: TextStyle(
                                  color: p.inkTertiary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Timeframe Pills (1B · 3B · 6B · 1T)
                          Row(
                            children: _ranges.map((r) {
                              final active = _selectedRange == r;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    if (active) return;
                                    AstralithHaptics.light();
                                    setState(() => _selectedRange = r);
                                    _loadChart();
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 170),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? p.surfaceElevated
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: active
                                            ? p.borderStrong
                                            : Colors.transparent,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      r,
                                      style: TextStyle(
                                        color: active ? p.ink : p.inkSecondary,
                                        fontSize: 12.5,
                                        fontWeight: active
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 5. Destructive Delete Asset Button with Confirmation Alert
                    Material(
                      color: AstralithColors.errorRed
                          .withOpacity(p.isDark ? 0.12 : 0.08),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _confirmDeleteHolding(holding, isId),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color:
                                  AstralithColors.errorRed.withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const AstralithIcon(
                                AwesomeIcon.trash,
                                size: 17,
                                color: AstralithColors.errorRed,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isId ? 'Hapus Aset' : 'Delete Asset',
                                style: const TextStyle(
                                  color: AstralithColors.errorRed,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatDetailRow extends StatelessWidget {
  const _StatDetailRow({
    required this.label,
    required this.value,
    required this.palette,
    this.valueColor,
  });

  final String label;
  final String value;
  final AstralithPalette palette;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.inkSecondary,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: AstralithTheme.numericStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor ?? palette.ink,
          ),
        ),
      ],
    );
  }
}

class _AssetPriceAreaChartPainter extends CustomPainter {
  const _AssetPriceAreaChartPainter({
    required this.points,
    required this.avgBuyPrice,
    required this.lineColor,
    required this.dashColor,
    required this.badgeBg,
    required this.badgeInk,
    required this.avgLabel,
    this.scrubIndex,
    this.drawProgress = 1.0,
  });

  final List<double> points;
  final double avgBuyPrice;
  final Color lineColor;
  final Color dashColor;
  final Color badgeBg;
  final Color badgeInk;
  final String avgLabel;
  final int? scrubIndex;
  final double drawProgress;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    double minV = points.first;
    double maxV = points.first;
    for (final v in points) {
      if (v < minV) minV = v;
      if (v > maxV) maxV = v;
    }
    if (avgBuyPrice > 0) {
      if (avgBuyPrice < minV) minV = avgBuyPrice;
      if (avgBuyPrice > maxV) maxV = avgBuyPrice;
    }
    final range = (maxV - minV).abs();
    final pad = range > 0 ? range * 0.14 : (maxV.abs() * 0.1 + 1.0);
    final lo = minV - pad;
    final hi = maxV + pad;
    final span = hi - lo;

    const topPad = 10.0;
    const bottomPad = 16.0;
    final chartH = size.height - topPad - bottomPad;

    double yFor(double v) => topPad + chartH * (1 - ((v - lo) / span));
    double xFor(int i) => (i / (points.length - 1)) * (size.width - 8);

    // 1. Line & Area Paths
    final linePath = Path();
    final areaPath = Path();
    for (int i = 0; i < points.length; i++) {
      final x = xFor(i);
      final y = yFor(points[i]);
      if (i == 0) {
        linePath.moveTo(x, y);
        areaPath.moveTo(x, size.height - bottomPad);
        areaPath.lineTo(x, y);
      } else {
        final prevX = xFor(i - 1);
        final prevY = yFor(points[i - 1]);
        final ctrlX = (prevX + x) / 2;
        linePath.cubicTo(ctrlX, prevY, ctrlX, y, x, y);
        areaPath.cubicTo(ctrlX, prevY, ctrlX, y, x, y);
      }
    }
    areaPath.lineTo(xFor(points.length - 1), size.height - bottomPad);
    areaPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withOpacity(0.26),
          lineColor.withOpacity(0.02),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH));

    final revealWidth = (size.width * drawProgress.clamp(0.02, 1.0));
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, revealWidth, size.height));
    canvas.drawPath(areaPath, fillPaint);

    // Subtle Revolut-style outer glow behind line path
    final glowPaint = Paint()
      ..color = lineColor.withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, glowPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);
    canvas.restore();

    // 2. Dashed Average Buy Reference Line + Pill Label
    if (avgBuyPrice > 0) {
      final avgY = yFor(avgBuyPrice).clamp(topPad + 18, size.height - bottomPad);
      final dashPaint = Paint()
        ..color = dashColor.withOpacity(0.55)
        ..strokeWidth = 1.2;
      double dx = 0;
      while (dx < size.width - 8) {
        canvas.drawLine(
          Offset(dx, avgY),
          Offset(math.min(dx + 4.5, size.width - 8), avgY),
          dashPaint,
        );
        dx += 8.5;
      }

      final tp = TextPainter(
        text: TextSpan(
          text: avgLabel,
          style: TextStyle(
            color: badgeInk,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width * 0.72);

      final pillW = tp.width + 14;
      final pillH = tp.height + 6;
      final pillX = (size.width - pillW - 4).clamp(4.0, size.width - pillW);
      final pillY = (avgY - pillH - 4).clamp(2.0, size.height - pillH - 2);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pillX, pillY, pillW, pillH),
        const Radius.circular(8),
      );
      canvas.drawRRect(rrect, Paint()..color = badgeBg.withOpacity(0.92));
      tp.paint(canvas, Offset(pillX + 7, pillY + 3));
    }

    // 3. Highlight Dot + Family-style vertical scrub guide line
    final dotIdx = scrubIndex ?? (points.length - 1);
    final dotPos = Offset(xFor(dotIdx), yFor(points[dotIdx]));
    if (scrubIndex != null) {
      canvas.drawLine(
        Offset(dotPos.dx, topPad),
        Offset(dotPos.dx, size.height - bottomPad),
        Paint()
          ..color = lineColor.withOpacity(0.45)
          ..strokeWidth = 1.3,
      );
    }
    canvas.drawCircle(
      dotPos,
      8.5,
      Paint()..color = lineColor.withOpacity(0.24),
    );
    canvas.drawCircle(dotPos, 4.5, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _AssetPriceAreaChartPainter old) =>
      old.points != points ||
      old.avgBuyPrice != avgBuyPrice ||
      old.lineColor != lineColor ||
      old.scrubIndex != scrubIndex ||
      old.drawProgress != drawProgress;
}
