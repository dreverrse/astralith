import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../services/market_ticker_service.dart';
import '../../../state/astralith_providers.dart';

/// Real-Time Continuous Scrolling Market Ticker Banner (Gold, BTC, ETH, IDX & US Stocks)
/// Sits directly under SpendingSummaryWidget on Home; tap to open full Market Watchlist.
class MarketTickerBanner extends ConsumerStatefulWidget {
  const MarketTickerBanner({
    super.key,
    required this.displayCurrency,
    required this.languageCode,
  });

  final String displayCurrency;
  final String languageCode;

  @override
  ConsumerState<MarketTickerBanner> createState() => _MarketTickerBannerState();
}

class _MarketTickerBannerState extends ConsumerState<MarketTickerBanner>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollCtrl = ScrollController();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  bool _isUserTouching = false;

  static const double _pxPerSecond = 34.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dtSec = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;

    if (_isUserTouching || !_scrollCtrl.hasClients || dtSec <= 0 || dtSec > 0.2) {
      return;
    }
    final pos = _scrollCtrl.position;
    if (pos.maxScrollExtent <= 0) return;

    // Seamless infinite marquee: content is duplicated 2x, so wrap at half width
    final halfWidth = pos.maxScrollExtent / 2;
    double next = pos.pixels + (_pxPerSecond * dtSec);
    if (halfWidth > 10 && next >= halfWidth) {
      next -= halfWidth;
    }
    _scrollCtrl.jumpTo(next);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  static Color _dotColor(MarketAssetCategory cat, String symbol) {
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

  static String formatMarketPrice(
    MarketQuote q, {
    required String displayCurrency,
    required double usdIdrRate,
    required bool isId,
  }) {
    if (q.symbol == 'EMAS') {
      if (displayCurrency == 'IDR') {
        final perGram = MarketTickerService.goldIdrPerGram(q.price, usdIdrRate);
        final f = NumberFormat('#,##0', 'id_ID').format(perGram.round());
        return 'Rp$f/g';
      }
      final f = NumberFormat('#,##0', 'en_US').format(q.price.round());
      return '\$$f/oz';
    }
    if (q.currency == 'IDR') {
      final f = NumberFormat('#,##0', 'id_ID').format(q.price.round());
      return 'Rp$f';
    }
    if (q.currency == 'PTS') {
      return NumberFormat('#,##0', isId ? 'id_ID' : 'en_US')
          .format(q.price.round());
    }
    // USD assets (BTC, ETH, NVDA, AAPL, MSFT)
    if (q.price >= 1000) {
      final f = NumberFormat('#,##0', 'en_US').format(q.price.round());
      return '\$$f';
    }
    final f = NumberFormat('#,##0.00', 'en_US').format(q.price);
    return '\$$f';
  }

  void _openWatchlistSheet(BuildContext context, MarketSnapshot snap) {
    AstralithHaptics.light();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MarketWatchlistSheet(
        displayCurrency: widget.displayCurrency,
        languageCode: widget.languageCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final market = ref.watch(marketTickerProvider);
    final isId = widget.languageCode == 'id';
    final snap = market.snapshot;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: snap != null ? () => _openWatchlistSheet(context, snap) : null,
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A20),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.09)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              // Compact Live Pill on left
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                height: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  border: Border(
                    right: BorderSide(color: Colors.white.withOpacity(0.08)),
                  ),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: snap?.isLive == true
                            ? AstralithColors.vibrantGreen
                            : AstralithColors.solarYellow,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isId ? 'PASAR' : 'LIVE',
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),

              // Continuous Marquee Area
              Expanded(
                child: snap == null || snap.quotes.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            if (market.isLoading)
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: AstralithColors.solarYellow,
                                ),
                              ),
                            if (market.isLoading) const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                market.isLoading
                                    ? (isId
                                        ? 'Memuat harga Emas, BTC, ETH & Saham...'
                                        : 'Loading Gold, BTC, ETH & Stocks...')
                                    : (isId
                                        ? 'Ketuk untuk muat harga pasar live'
                                        : 'Tap to load live market prices'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Listener(
                        onPointerDown: (_) => _isUserTouching = true,
                        onPointerUp: (_) => _isUserTouching = false,
                        onPointerCancel: (_) => _isUserTouching = false,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Colors.transparent,
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                            ],
                            stops: [0.0, 0.05, 0.95, 1.0],
                          ).createShader(bounds),
                          blendMode: BlendMode.dstIn,
                          child: ListView.builder(
                            controller: _scrollCtrl,
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            itemCount: snap.quotes.length * 2,
                            itemBuilder: (_, idx) {
                              final q = snap.quotes[idx % snap.quotes.length];
                              final priceStr = formatMarketPrice(
                                q,
                                displayCurrency: widget.displayCurrency,
                                usdIdrRate: snap.usdIdrRate,
                                isId: isId,
                              );
                              final sign = q.isPositive ? '+' : '';
                              final pctStr =
                                  '$sign${q.changePercent.toStringAsFixed(1)}%';
                              final deltaColor = q.isPositive
                                  ? AstralithColors.vibrantGreen
                                  : AstralithColors.novaCoral;

                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _dotColor(q.category, q.symbol),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      q.symbol == 'EMAS' && !isId
                                          ? 'GOLD'
                                          : q.symbol,
                                      style: const TextStyle(
                                        color: AstralithColors.pureWhite,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      priceStr,
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white.withOpacity(0.86),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      pctStr,
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: deltaColor,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MarketWatchlistSheet extends ConsumerWidget {
  const _MarketWatchlistSheet({
    required this.displayCurrency,
    required this.languageCode,
  });

  final String displayCurrency;
  final String languageCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketTickerProvider);
    final snap = market.snapshot;
    final isId = languageCode == 'id';
    final screenH = MediaQuery.sizeOf(context).height;

    final quotes = snap?.quotes ?? const <MarketQuote>[];
    final commoditiesAndCrypto = quotes
        .where(
          (q) =>
              q.category == MarketAssetCategory.commodity ||
              q.category == MarketAssetCategory.crypto,
        )
        .toList();
    final idStocks = quotes
        .where((q) => q.category == MarketAssetCategory.idStock)
        .toList();
    final globalStocks = quotes
        .where((q) => q.category == MarketAssetCategory.globalStock)
        .toList();

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenH * 0.86,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF191920), Color(0xFF101015)],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isId ? 'Pasar Real-Time' : 'Live Market Watch',
                                  style: const TextStyle(
                                    color: AstralithColors.pureWhite,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                if (snap != null)
                                  Text(
                                    '${isId ? 'Diperbarui' : 'Updated'} ${DateFormat('HH:mm:ss').format(snap.updatedAt)} · USD/IDR Rp${NumberFormat('#,##0', 'id_ID').format(snap.usdIdrRate.round())}',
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
                            color: Colors.white.withOpacity(0.08),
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
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: Center(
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
                                          size: 17,
                                          color: AstralithColors.solarYellow,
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
                Divider(height: 1, color: Colors.white.withOpacity(0.08)),
                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (commoditiesAndCrypto.isNotEmpty) ...[
                          _GroupHeader(
                            title: isId
                                ? 'Emas & Kripto'
                                : 'Commodities & Crypto',
                          ),
                          ...commoditiesAndCrypto.map(
                            (q) => _WatchlistRow(
                              quote: q,
                              displayCurrency: displayCurrency,
                              usdIdrRate: snap?.usdIdrRate ?? 16200,
                              isId: isId,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (idStocks.isNotEmpty) ...[
                          _GroupHeader(
                            title: isId
                                ? 'Saham Indonesia (IDX)'
                                : 'Indonesian Stocks (IDX)',
                          ),
                          ...idStocks.map(
                            (q) => _WatchlistRow(
                              quote: q,
                              displayCurrency: displayCurrency,
                              usdIdrRate: snap?.usdIdrRate ?? 16200,
                              isId: isId,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (globalStocks.isNotEmpty) ...[
                          _GroupHeader(
                            title: isId
                                ? 'Saham Global (AS)'
                                : 'Global Stocks (US)',
                          ),
                          ...globalStocks.map(
                            (q) => _WatchlistRow(
                              quote: q,
                              displayCurrency: displayCurrency,
                              usdIdrRate: snap?.usdIdrRate ?? 16200,
                              isId: isId,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: AstralithColors.mutedDarkText,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _WatchlistRow extends StatelessWidget {
  const _WatchlistRow({
    required this.quote,
    required this.displayCurrency,
    required this.usdIdrRate,
    required this.isId,
  });

  final MarketQuote quote;
  final String displayCurrency;
  final double usdIdrRate;
  final bool isId;

  @override
  Widget build(BuildContext context) {
    final accent = _MarketTickerBannerState._dotColor(
      quote.category,
      quote.symbol,
    );
    final priceStr = _MarketTickerBannerState.formatMarketPrice(
      quote,
      displayCurrency: displayCurrency,
      usdIdrRate: usdIdrRate,
      isId: isId,
    );
    final sign = quote.isPositive ? '+' : '';
    final deltaColor = quote.isPositive
        ? AstralithColors.vibrantGreen
        : AstralithColors.novaCoral;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C23),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  quote.symbol == 'EMAS' && !isId ? 'XAU' : quote.symbol,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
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
                  quote.symbol == 'EMAS' && !isId ? 'GOLD' : quote.symbol,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  isId ? quote.nameId : quote.nameEn,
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
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                priceStr,
                style: AstralithTheme.numericStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AstralithColors.pureWhite,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: deltaColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$sign${quote.changePercent.toStringAsFixed(2)}%',
                  style: AstralithTheme.numericStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: deltaColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
