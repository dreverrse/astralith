import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum MarketAssetCategory { commodity, crypto, idStock, globalStock }

class MarketQuote {
  const MarketQuote({
    required this.symbol,
    required this.nameId,
    required this.nameEn,
    required this.category,
    required this.price,
    required this.currency,
    required this.changePercent,
    this.unitSuffix = '',
  });

  final String symbol;
  final String nameId;
  final String nameEn;
  final MarketAssetCategory category;
  final double price;
  final String currency; // 'USD' | 'IDR' | 'PTS'
  final double changePercent;
  final String unitSuffix;

  bool get isPositive => changePercent >= 0;

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'nameId': nameId,
        'nameEn': nameEn,
        'category': category.name,
        'price': price,
        'currency': currency,
        'changePercent': changePercent,
        'unitSuffix': unitSuffix,
      };

  factory MarketQuote.fromJson(Map<String, dynamic> map) {
    final catName = (map['category'] as String?) ?? 'crypto';
    final cat = MarketAssetCategory.values.firstWhere(
      (c) => c.name == catName,
      orElse: () => MarketAssetCategory.crypto,
    );
    return MarketQuote(
      symbol: (map['symbol'] as String?) ?? '',
      nameId: (map['nameId'] as String?) ?? '',
      nameEn: (map['nameEn'] as String?) ?? '',
      category: cat,
      price: (map['price'] as num?)?.toDouble() ?? 0,
      currency: (map['currency'] as String?) ?? 'USD',
      changePercent: (map['changePercent'] as num?)?.toDouble() ?? 0,
      unitSuffix: (map['unitSuffix'] as String?) ?? '',
    );
  }
}

class MarketSnapshot {
  const MarketSnapshot({
    required this.quotes,
    required this.usdIdrRate,
    required this.updatedAt,
    required this.isLive,
  });

  final List<MarketQuote> quotes;
  final double usdIdrRate;
  final DateTime updatedAt;
  final bool isLive;

  Map<String, dynamic> toJson() => {
        'quotes': quotes.map((q) => q.toJson()).toList(),
        'usdIdrRate': usdIdrRate,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory MarketSnapshot.fromJson(Map<String, dynamic> map) {
    final raw = (map['quotes'] as List?) ?? const [];
    return MarketSnapshot(
      quotes: raw
          .whereType<Map<String, dynamic>>()
          .map(MarketQuote.fromJson)
          .toList(),
      usdIdrRate: (map['usdIdrRate'] as num?)?.toDouble() ?? 16200.0,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      isLive: false,
    );
  }
}

/// Real-Time Public Market Data Service (Gold, BTC, ETH, IDX & Global Stocks)
/// Uses free keyless public endpoints (Binance 24hr + Yahoo Finance chart API)
/// with encrypted local cache fallback so the ticker works smoothly even offline.
class MarketTickerService {
  static const _kCacheKey = 'astralith_market_ticker_cache_v2';
  static const double _gramsPerTroyOz = 31.1034768;
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<MarketSnapshot?> loadCached() async {
    try {
      final raw = await _storage.read(key: _kCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final snap = MarketSnapshot.fromJson(decoded);
        if (snap.quotes.isNotEmpty) return snap;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveCache(MarketSnapshot snap) async {
    try {
      await _storage.write(key: _kCacheKey, value: jsonEncode(snap.toJson()));
    } catch (_) {}
  }

  Future<dynamic> _getJson(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'Mozilla/5.0');
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 7));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await res.transform(utf8.decoder).join();
      return jsonDecode(body);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<({double price, double changePct})?> _fetchYahoo(String encodedSym) async {
    final data = await _getJson(
      'https://query1.finance.yahoo.com/v8/finance/chart/$encodedSym?range=1d&interval=1d',
    );
    if (data is! Map<String, dynamic>) return null;
    final chart = data['chart'] as Map<String, dynamic>?;
    final results = chart?['result'] as List?;
    if (results == null || results.isEmpty) return null;
    final meta = (results.first as Map<String, dynamic>)['meta']
        as Map<String, dynamic>?;
    if (meta == null) return null;
    final price = (meta['regularMarketPrice'] as num?)?.toDouble();
    final prev = (meta['chartPreviousClose'] as num?)?.toDouble() ??
        (meta['previousClose'] as num?)?.toDouble();
    if (price == null || price <= 0) return null;
    final pct = (prev != null && prev > 0) ? ((price - prev) / prev) * 100.0 : 0.0;
    return (price: price, changePct: pct);
  }

  Future<Map<String, ({double price, double changePct})>> _fetchBinance() async {
    final out = <String, ({double price, double changePct})>{};
    final data = await _getJson(
      'https://api.binance.com/api/v3/ticker/24hr?symbols=%5B%22BTCUSDT%22,%22ETHUSDT%22,%22SOLUSDT%22,%22BNBUSDT%22,%22XRPUSDT%22,%22DOGEUSDT%22,%22PAXGUSDT%22%5D',
    );
    if (data is List) {
      for (final item in data) {
        if (item is Map<String, dynamic>) {
          final sym = item['symbol'] as String?;
          final p = double.tryParse('${item['lastPrice'] ?? ''}');
          final c = double.tryParse('${item['priceChangePercent'] ?? ''}') ?? 0.0;
          if (sym != null && p != null && p > 0) {
            out[sym] = (price: p, changePct: c);
          }
        }
      }
    }
    return out;
  }

  Future<MarketSnapshot?> fetchLive() async {
    final results = await Future.wait<dynamic>([
      _fetchBinance(), // 0
      _fetchYahoo('IDR%3DX'), // 1: USD/IDR
      _fetchYahoo('GC%3DF'), // 2: Gold
      _fetchYahoo('SI%3DF'), // 3: Silver
      _fetchYahoo('%5EJKSE'), // 4: IHSG
      _fetchYahoo('BBCA.JK'), // 5
      _fetchYahoo('BBRI.JK'), // 6
      _fetchYahoo('BMRI.JK'), // 7
      _fetchYahoo('TLKM.JK'), // 8
      _fetchYahoo('ASII.JK'), // 9
      _fetchYahoo('ANTM.JK'), // 10
      _fetchYahoo('NVDA'), // 11
      _fetchYahoo('AAPL'), // 12
      _fetchYahoo('MSFT'), // 13
      _fetchYahoo('TSLA'), // 14
      _fetchYahoo('GOOGL'), // 15
      _fetchYahoo('%5EGSPC'), // 16: S&P 500
    ]);

    final binance = results[0] as Map<String, ({double price, double changePct})>;
    final usdIdrRes = results[1] as ({double price, double changePct})?;
    final goldYahoo = results[2] as ({double price, double changePct})?;
    final silverYahoo = results[3] as ({double price, double changePct})?;
    final ihsg = results[4] as ({double price, double changePct})?;
    final bbca = results[5] as ({double price, double changePct})?;
    final bbri = results[6] as ({double price, double changePct})?;
    final bmri = results[7] as ({double price, double changePct})?;
    final tlkm = results[8] as ({double price, double changePct})?;
    final asii = results[9] as ({double price, double changePct})?;
    final antm = results[10] as ({double price, double changePct})?;
    final nvda = results[11] as ({double price, double changePct})?;
    final aapl = results[12] as ({double price, double changePct})?;
    final msft = results[13] as ({double price, double changePct})?;
    final tsla = results[14] as ({double price, double changePct})?;
    final googl = results[15] as ({double price, double changePct})?;
    final sp500 = results[16] as ({double price, double changePct})?;

    final usdIdr = usdIdrRes?.price ?? 16200.0;
    final quotes = <MarketQuote>[];

    void addIf(
      ({double price, double changePct})? item, {
      required String symbol,
      required String nameId,
      required String nameEn,
      required MarketAssetCategory category,
      required String currency,
      String unitSuffix = '',
    }) {
      if (item == null) return;
      quotes.add(
        MarketQuote(
          symbol: symbol,
          nameId: nameId,
          nameEn: nameEn,
          category: category,
          price: item.price,
          currency: currency,
          changePercent: item.changePct,
          unitSuffix: unitSuffix,
        ),
      );
    }

    // 1. Commodities (Gold & Silver)
    addIf(
      goldYahoo ?? binance['PAXGUSDT'],
      symbol: 'EMAS',
      nameId: 'Emas Spot',
      nameEn: 'Gold Spot',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      unitSuffix: '/oz',
    );
    addIf(
      silverYahoo,
      symbol: 'PERAK',
      nameId: 'Perak Spot',
      nameEn: 'Silver Spot',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      unitSuffix: '/oz',
    );

    // 2. Crypto (BTC, ETH, SOL, BNB, XRP, DOGE)
    addIf(
      binance['BTCUSDT'],
      symbol: 'BTC',
      nameId: 'Bitcoin',
      nameEn: 'Bitcoin',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );
    addIf(
      binance['ETHUSDT'],
      symbol: 'ETH',
      nameId: 'Ethereum',
      nameEn: 'Ethereum',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );
    addIf(
      binance['SOLUSDT'],
      symbol: 'SOL',
      nameId: 'Solana',
      nameEn: 'Solana',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );
    addIf(
      binance['BNBUSDT'],
      symbol: 'BNB',
      nameId: 'BNB Coin',
      nameEn: 'BNB Coin',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );
    addIf(
      binance['XRPUSDT'],
      symbol: 'XRP',
      nameId: 'Ripple XRP',
      nameEn: 'Ripple XRP',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );
    addIf(
      binance['DOGEUSDT'],
      symbol: 'DOGE',
      nameId: 'Dogecoin',
      nameEn: 'Dogecoin',
      category: MarketAssetCategory.crypto,
      currency: 'USD',
    );

    // 3. Indonesian Stocks (IDX)
    addIf(
      ihsg,
      symbol: 'IHSG',
      nameId: 'Indeks Harga Saham Gabungan',
      nameEn: 'IDX Composite',
      category: MarketAssetCategory.idStock,
      currency: 'PTS',
    );
    addIf(
      bbca,
      symbol: 'BBCA',
      nameId: 'Bank Central Asia',
      nameEn: 'Bank Central Asia',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );
    addIf(
      bbri,
      symbol: 'BBRI',
      nameId: 'Bank Rakyat Indonesia',
      nameEn: 'Bank Rakyat Indonesia',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );
    addIf(
      bmri,
      symbol: 'BMRI',
      nameId: 'Bank Mandiri',
      nameEn: 'Bank Mandiri',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );
    addIf(
      tlkm,
      symbol: 'TLKM',
      nameId: 'Telkom Indonesia',
      nameEn: 'Telkom Indonesia',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );
    addIf(
      asii,
      symbol: 'ASII',
      nameId: 'Astra International',
      nameEn: 'Astra International',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );
    addIf(
      antm,
      symbol: 'ANTM',
      nameId: 'Aneka Tambang',
      nameEn: 'Aneka Tambang',
      category: MarketAssetCategory.idStock,
      currency: 'IDR',
    );

    // 4. Global / US Stocks
    addIf(
      nvda,
      symbol: 'NVDA',
      nameId: 'NVIDIA Corp',
      nameEn: 'NVIDIA Corp',
      category: MarketAssetCategory.globalStock,
      currency: 'USD',
    );
    addIf(
      aapl,
      symbol: 'AAPL',
      nameId: 'Apple Inc.',
      nameEn: 'Apple Inc.',
      category: MarketAssetCategory.globalStock,
      currency: 'USD',
    );
    addIf(
      msft,
      symbol: 'MSFT',
      nameId: 'Microsoft',
      nameEn: 'Microsoft',
      category: MarketAssetCategory.globalStock,
      currency: 'USD',
    );
    addIf(
      tsla,
      symbol: 'TSLA',
      nameId: 'Tesla Inc.',
      nameEn: 'Tesla Inc.',
      category: MarketAssetCategory.globalStock,
      currency: 'USD',
    );
    addIf(
      googl,
      symbol: 'GOOGL',
      nameId: 'Alphabet Google',
      nameEn: 'Alphabet Google',
      category: MarketAssetCategory.globalStock,
      currency: 'USD',
    );
    addIf(
      sp500,
      symbol: 'S&P500',
      nameId: 'S&P 500 Index',
      nameEn: 'S&P 500 Index',
      category: MarketAssetCategory.globalStock,
      currency: 'PTS',
    );

    if (quotes.isEmpty) return null;

    final snap = MarketSnapshot(
      quotes: quotes,
      usdIdrRate: usdIdr,
      updatedAt: DateTime.now(),
      isLive: true,
    );
    await _saveCache(snap);
    return snap;
  }

  /// Helper to convert Gold USD/oz -> IDR per gram.
  static double goldIdrPerGram(double goldUsdPerOz, double usdIdrRate) {
    return (goldUsdPerOz / _gramsPerTroyOz) * usdIdrRate;
  }
}
