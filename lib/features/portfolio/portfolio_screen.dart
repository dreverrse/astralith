import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/asset_logo_badge.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../data/models/manual_asset.dart';
import '../../services/market_ticker_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../home/widgets/market_ticker_banner.dart';
import 'asset_detail_screen.dart';
import 'widgets/wealth_accordion_cards.dart';

/// Focused Investments & Physical Assets Portfolio Screen:
/// - Clean Investment + Physical Assets Summary (no duplicate Cash/Bank/Savings stack from Home)
/// - Live Market Ticker (Stockbit IDX, Binance Crypto, US Stocks, Gold)
/// - Full Holdings List with official logos -> tap any asset to open AssetDetailScreen (+ Beli / Jual / Live Chart!)
/// - Full Physical Assets List (Properti, Kendaraan, Gadget, Perhiasan, Aset Lain).
class PortfolioScreen extends ConsumerStatefulWidget {
  const PortfolioScreen({super.key});

  @override
  ConsumerState<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends ConsumerState<PortfolioScreen> {
  Future<void> _confirmDeleteAsset({
    required String title,
    required String subtitle,
    required bool isId,
    required Future<void> Function() onConfirmed,
  }) async {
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
              ? 'Yakin ingin menghapus "$title ($subtitle)" secara permanen dari portofolio?'
              : 'Remove "$title ($subtitle)" permanently from your portfolio?',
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
    if (confirmed != true) return;
    await onConfirmed();
    AstralithHaptics.success();
  }

  void _openAddInvestmentSheet(String displayCurrency, String langCode) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddHoldingSheet(
        displayCurrency: displayCurrency,
        languageCode: langCode,
      ),
    );
  }

  void _openAddManualSheet(
    String displayCurrency,
    bool isId, {
    ManualAssetCategory initialCategory = ManualAssetCategory.property,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddManualAssetSheet(
        displayCurrency: displayCurrency,
        isId: isId,
        initialCategory: initialCategory,
      ),
    );
  }

  void _openAddTypeChooser(String displayCurrency, String langCode, bool isId) {
    AstralithHaptics.light();
    final p = AstralithPalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: p.borderStrong)),
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(ctx).padding.bottom + 24,
        ),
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
              isId ? 'Tambah Aset Portofolio' : 'Add Portfolio Asset',
              style: AstralithTheme.displayStyle(
                color: p.ink,
                fontSize: 18.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            _AddChooserTile(
              icon: Icons.trending_up_rounded,
              gradient: const [Color(0xFF2B6CB0), Color(0xFF1A4B8A)],
              title: isId
                  ? 'Investasi Harga Live'
                  : 'Live Market Investment',
              subtitle: isId
                  ? 'Saham IDX (Stockbit), Saham US, Kripto (Binance) & Emas'
                  : 'IDX & US Stocks, Crypto (Binance) & Gold',
              palette: p,
              onTap: () {
                Navigator.of(ctx).pop();
                _openAddInvestmentSheet(displayCurrency, langCode);
              },
            ),
            const SizedBox(height: 10),
            _AddChooserTile(
              icon: Icons.home_outlined,
              gradient: const [Color(0xFF6B59A7), Color(0xFF4F4085)],
              title: isId
                  ? 'Aset Fisik & Non-Likuid'
                  : 'Physical & Custom Asset',
              subtitle: isId
                  ? 'Properti, Kendaraan, Gadget, Perhiasan & Aset Lain'
                  : 'Property, Vehicles, Gadgets, Jewelry & Other',
              palette: p,
              onTap: () {
                Navigator.of(ctx).pop();
                _openAddManualSheet(displayCurrency, isId);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final holdings = ref.watch(portfolioProvider);
    final manualAssets = ref.watch(manualAssetsProvider);
    final market = ref.watch(marketTickerProvider);
    final privacy = ref.watch(privacyModeProvider);
    final p = AstralithPalette.of(context);

    if (state == null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Center(
          child: CircularProgressIndicator(color: p.pillActiveBg),
        ),
      );
    }

    final isId = state.user.languageCode == 'id';
    final displayCurrency = state.displayCurrency;
    final snap = market.snapshot;

    String fmt(double v, {bool compact = false}) {
      if (privacy) return PrivacyModeService.maskedAmount(displayCurrency);
      return CurrencyFormatter.formatInline(
        v,
        currency: displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    double totalPortfolioIdr = 0;
    double totalCostIdr = 0;
    for (final h in holdings) {
      totalPortfolioIdr += h.currentValueIdr(snap);
      totalCostIdr += h.costBasisIdr();
    }
    final pnlIdr = totalPortfolioIdr - totalCostIdr;
    final pnlPct = totalCostIdr > 0 ? (pnlIdr / totalCostIdr) * 100.0 : 0.0;

    final portfolioDisplay = CurrencyFormatter.convert(
      amount: totalPortfolioIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );
    final pnlDisplay = CurrencyFormatter.convert(
      amount: pnlIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );

    double totalManualIdr = 0;
    for (final a in manualAssets) {
      totalManualIdr += a.currentValueIdr;
    }
    final manualDisplay = CurrencyFormatter.convert(
      amount: totalManualIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );

    final sortedHoldings = [...holdings]
      ..sort((a, b) => b.currentValueIdr(snap).compareTo(a.currentValueIdr(snap)));
    final sortedManual = [...manualAssets]
      ..sort((a, b) => b.currentValueIdr.compareTo(a.currentValueIdr));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: p.bg,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () =>
              _openAddTypeChooser(displayCurrency, state.user.languageCode, isId),
          backgroundColor: p.pillActiveBg,
          foregroundColor: p.pillActiveInk,
          elevation: 2,
          icon: Icon(Icons.add_rounded, size: 20, color: p.pillActiveInk),
          label: Text(
            isId ? 'Tambah Aset' : 'Add Asset',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: Stack(
          children: [
            if (p.isDark) const Positioned.fill(child: AmbientAuroraBackdrop()),
            SafeArea(
              child: Column(
                children: [
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isId ? 'Portofolio & Pasar' : 'Portfolio & Market',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AstralithTheme.displayStyle(
                                  color: p.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                snap != null
                                    ? '${isId ? 'Harga live' : 'Live prices'} · ${DateFormat('HH:mm').format(snap.updatedAt)}'
                                    : (isId
                                        ? 'Sinkronisasi harga...'
                                        : 'Syncing prices...'),
                                style: TextStyle(
                                  color: p.inkSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: p.surface,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: market.isLoading
                                ? null
                                : () {
                                    AstralithHaptics.light();
                                    ref
                                        .read(marketTickerProvider.notifier)
                                        .refresh();
                                  },
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: p.border),
                              ),
                              alignment: Alignment.center,
                              child: market.isLoading
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: p.ink,
                                      ),
                                    )
                                  : AstralithIcon(
                                      AwesomeIcon.repeat,
                                      size: 17,
                                      color: p.ink,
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
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
                      children: [
                        // 1. Live Market Ticker
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: MarketTickerBanner(
                            displayCurrency: displayCurrency,
                            languageCode: state.user.languageCode,
                          ),
                        ),

                        // 2. Clean Investment Summary Card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF2D6EC0), Color(0xFF1A4B8A)],
                            ),
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2D6EC0)
                                    .withOpacity(p.isDark ? 0.28 : 0.24),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    isId
                                        ? 'Total Nilai Investasi'
                                        : 'Total Investments',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.80),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.24),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${pnlPct >= 0 ? '↑' : '↓'} ${pnlPct.abs().toStringAsFixed(1)}%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  fmt(portfolioDisplay),
                                  style: AstralithTheme.numericStyle(
                                    fontSize: 28,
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
                                      '${pnlDisplay >= 0 ? (isId ? 'Untung' : 'Profit') : (isId ? 'Rugi' : 'Loss')} ${fmt(pnlDisplay.abs())}',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.82),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (manualDisplay > 0)
                                    Text(
                                      '${isId ? 'Fisik' : 'Physical'}: ${fmt(manualDisplay, compact: true)}',
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.76),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        // 3. Investments Section
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isId
                                    ? 'Aset Investasi (${sortedHoldings.length})'
                                    : 'Investments (${sortedHoldings.length})',
                                style: AstralithTheme.displayStyle(
                                  color: p.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _openAddInvestmentSheet(
                                displayCurrency,
                                state.user.languageCode,
                              ),
                              child: Text(
                                isId ? '+ Tambah' : '+ Add',
                                style: TextStyle(
                                  color: AstralithColors.skyCyan,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        if (sortedHoldings.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: p.border),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.trending_up_rounded,
                                  size: 32,
                                  color: p.inkSecondary,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  isId
                                      ? 'Belum ada aset investasi'
                                      : 'No investments yet',
                                  style: TextStyle(
                                    color: p.ink,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isId
                                      ? 'Tambahkan saham IDX, saham US, kripto, atau emas untuk melihat grafik & profit live.'
                                      : 'Add IDX/US stocks, crypto, or gold to track live charts and P&L.',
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
                          Container(
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: p.border),
                              boxShadow: p.cardShadow,
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < sortedHoldings.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 68,
                                      color: p.divider,
                                    ),
                                  Builder(
                                    builder: (_) {
                                      final h = sortedHoldings[i];
                                      final valDisp = CurrencyFormatter.convert(
                                        amount: h.currentValueIdr(snap),
                                        fromCurrency: 'IDR',
                                        toCurrency: displayCurrency,
                                      );
                                      final hPnlPct = h.profitLossPercent(snap);
                                      final isPos = hPnlPct >= 0;
                                      return InkWell(
                                        borderRadius: BorderRadius.vertical(
                                          top: i == 0
                                              ? const Radius.circular(24)
                                              : Radius.zero,
                                          bottom: i == sortedHoldings.length - 1
                                              ? const Radius.circular(24)
                                              : Radius.zero,
                                        ),
                                        onTap: () {
                                          AstralithHaptics.light();
                                          Navigator.of(context).push(
                                            AstralithPageRoute(
                                              builder: (_) => AssetDetailScreen(
                                                holdingId: h.id,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 13,
                                          ),
                                          child: Row(
                                            children: [
                                              AssetLogoBadge(
                                                symbol: h.symbol,
                                                category: h.category,
                                                size: 42,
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
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: p.ink,
                                                        fontSize: 14.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${h.symbol} · ${h.quantity.toStringAsFixed(h.quantity == h.quantity.roundToDouble() ? 0 : 4)} ${h.unitLabel(isId: isId)}',
                                                      style: TextStyle(
                                                        color: p.inkSecondary,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    fmt(valDisp),
                                                    style: AstralithTheme
                                                        .numericStyle(
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: p.ink,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 7,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: (isPos
                                                              ? p.positiveGreen
                                                              : AstralithColors
                                                                  .novaCoral)
                                                          .withOpacity(0.14),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        8,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '${isPos ? '+' : ''}${hPnlPct.toStringAsFixed(1)}%',
                                                      style: AstralithTheme
                                                          .numericStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: isPos
                                                            ? p.positiveGreen
                                                            : AstralithColors
                                                                .novaCoral,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(width: 2),
                                              IconButton(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                tooltip: isId
                                                    ? 'Hapus Aset'
                                                    : 'Delete Asset',
                                                onPressed: () =>
                                                    _confirmDeleteAsset(
                                                  title: h.name,
                                                  subtitle: h.symbol,
                                                  isId: isId,
                                                  onConfirmed: () => ref
                                                      .read(portfolioProvider
                                                          .notifier)
                                                      .removeHolding(h.id),
                                                ),
                                                icon: const AstralithIcon(
                                                  AwesomeIcon.trash,
                                                  size: 15,
                                                  color:
                                                      AstralithColors.novaCoral,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),

                        // 4. Physical / Custom Assets Section (if any)
                        if (sortedManual.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isId
                                      ? 'Aset Fisik (${sortedManual.length})'
                                      : 'Physical Assets (${sortedManual.length})',
                                  style: AstralithTheme.displayStyle(
                                    color: p.ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _openAddManualSheet(displayCurrency, isId),
                                child: Text(
                                  isId ? '+ Tambah' : '+ Add',
                                  style: TextStyle(
                                    color: AstralithColors.skyCyan,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: p.border),
                              boxShadow: p.cardShadow,
                            ),
                            child: Column(
                              children: [
                                for (int i = 0; i < sortedManual.length; i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 66,
                                      color: p.divider,
                                    ),
                                  Builder(
                                    builder: (_) {
                                      final a = sortedManual[i];
                                      final vDisp = CurrencyFormatter.convert(
                                        amount: a.currentValueIdr,
                                        fromCurrency: 'IDR',
                                        toCurrency: displayCurrency,
                                      );
                                      return ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 4,
                                        ),
                                        leading: Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: a.category.cardGradient,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            a.category.iconData,
                                            size: 19,
                                            color: Colors.white,
                                          ),
                                        ),
                                        title: Text(
                                          a.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.ink,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        subtitle: Text(
                                          a.category.label(isId),
                                          style: TextStyle(
                                            color: p.inkSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              fmt(vDisp),
                                              style:
                                                  AstralithTheme.numericStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: p.ink,
                                              ),
                                            ),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              tooltip: isId
                                                  ? 'Hapus Aset'
                                                  : 'Delete Asset',
                                              onPressed: () =>
                                                  _confirmDeleteAsset(
                                                title: a.name,
                                                subtitle:
                                                    a.category.label(isId),
                                                isId: isId,
                                                onConfirmed: () => ref
                                                    .read(manualAssetsProvider
                                                        .notifier)
                                                    .removeAsset(a.id),
                                              ),
                                              icon: const AstralithIcon(
                                                AwesomeIcon.trash,
                                                size: 15,
                                                color:
                                                    AstralithColors.novaCoral,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddChooserTile extends StatelessWidget {
  const _AddChooserTile({
    required this.icon,
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final List<Color> gradient;
  final String title;
  final String subtitle;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradient),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 22, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: palette.inkSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.inkTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddHoldingSheet extends ConsumerStatefulWidget {
  const AddHoldingSheet({
    required this.displayCurrency,
    required this.languageCode,
  });

  final String displayCurrency;
  final String languageCode;

  @override
  ConsumerState<AddHoldingSheet> createState() => AddHoldingSheetState();
}

class AddHoldingSheetState extends ConsumerState<AddHoldingSheet> {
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
