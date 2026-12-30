import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum MarketAssetCategory { commodity, crypto, idStock, globalStock }

class MarketCatalogItem {
  const MarketCatalogItem({
    required this.symbol,
    required this.nameId,
    required this.nameEn,
    required this.category,
    required this.currency,
    this.yahooTicker,
    this.unitSuffix = '',
  });

  final String symbol;
  final String nameId;
  final String nameEn;
  final MarketAssetCategory category;
  final String currency; // 'IDR' | 'USD' | 'PTS'
  final String? yahooTicker;
  final String unitSuffix;

  String name(bool isId) => isId ? nameId : nameEn;
}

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

  MarketSnapshot withUpsertedQuote(MarketQuote quote) {
    final next = List<MarketQuote>.from(quotes);
    final idx = next.indexWhere(
      (q) => q.symbol.toUpperCase() == quote.symbol.toUpperCase(),
    );
    if (idx >= 0) {
      next[idx] = quote;
    } else {
      next.add(quote);
    }
    return MarketSnapshot(
      quotes: next,
      usdIdrRate: usdIdrRate,
      updatedAt: DateTime.now(),
      isLive: isLive,
    );
  }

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

/// Real-Time Universal Market Data & Search Service:
/// - ALL ~400+ live Binance spot USDT crypto coins (`data-api.binance.vision` + `api.binance.com`)
/// - ALL ~900+ Stockbit Indonesian IDX stocks (`*.JK` via Yahoo Finance Chart & Search)
/// - ALL US / Global Stocks & ETFs (NVIDIA, Apple, S&P 500, QQQ, etc.)
/// - Global Commodities (Gold, Silver, Platinum, Crude Oil, Copper, Natural Gas)
class MarketTickerService {
  static const _kCacheKey = 'astralith_market_ticker_cache_v3';
  static const double _gramsPerTroyOz = 31.1034768;
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  // In-memory cache of ALL live Binance USDT spot pairs (refreshed every 60s)
  static Map<String, ({double price, double changePct, double quoteVol})>
      _binanceAllCache = const {};
  static DateTime? _binanceCacheTime;

  /// Rich curated popular catalog (Stockbit IDX LQ45/Bluechip, Binance Top Crypto,
  /// US/Global Tech & ETFs, Commodities) shown before the user types a search query.
  static const List<MarketCatalogItem> popularCatalog = [
    // ==================== COMMODITIES ====================
    MarketCatalogItem(
      symbol: 'EMAS',
      nameId: 'Emas Spot (Antam/Global)',
      nameEn: 'Gold Spot',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'GC%3DF',
      unitSuffix: '/oz',
    ),
    MarketCatalogItem(
      symbol: 'PERAK',
      nameId: 'Perak Spot',
      nameEn: 'Silver Spot',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'SI%3DF',
      unitSuffix: '/oz',
    ),
    MarketCatalogItem(
      symbol: 'PLATINUM',
      nameId: 'Platinum Spot',
      nameEn: 'Platinum Spot',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'PL%3DF',
      unitSuffix: '/oz',
    ),
    MarketCatalogItem(
      symbol: 'OIL',
      nameId: 'Minyak Mentah WTI',
      nameEn: 'Crude Oil WTI',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'CL%3DF',
      unitSuffix: '/bbl',
    ),
    MarketCatalogItem(
      symbol: 'COPPER',
      nameId: 'Tembaga',
      nameEn: 'Copper Futures',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'HG%3DF',
    ),
    MarketCatalogItem(
      symbol: 'NATGAS',
      nameId: 'Gas Alam',
      nameEn: 'Natural Gas',
      category: MarketAssetCategory.commodity,
      currency: 'USD',
      yahooTicker: 'NG%3DF',
    ),

    // ==================== CRYPTO (BINANCE TOP COINS) ====================
    MarketCatalogItem(symbol: 'BTC', nameId: 'Bitcoin', nameEn: 'Bitcoin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ETH', nameId: 'Ethereum', nameEn: 'Ethereum', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'SOL', nameId: 'Solana', nameEn: 'Solana', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'BNB', nameId: 'BNB Coin', nameEn: 'BNB Coin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'XRP', nameId: 'Ripple XRP', nameEn: 'Ripple XRP', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'DOGE', nameId: 'Dogecoin', nameEn: 'Dogecoin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ADA', nameId: 'Cardano', nameEn: 'Cardano', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'SUI', nameId: 'Sui Network', nameEn: 'Sui Network', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'TON', nameId: 'Toncoin', nameEn: 'Toncoin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'AVAX', nameId: 'Avalanche', nameEn: 'Avalanche', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'TRX', nameId: 'TRON', nameEn: 'TRON', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'LINK', nameId: 'Chainlink', nameEn: 'Chainlink', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'DOT', nameId: 'Polkadot', nameEn: 'Polkadot', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'SHIB', nameId: 'Shiba Inu', nameEn: 'Shiba Inu', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'PEPE', nameId: 'Pepe Coin', nameEn: 'Pepe Coin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'LTC', nameId: 'Litecoin', nameEn: 'Litecoin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'UNI', nameId: 'Uniswap', nameEn: 'Uniswap', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'NEAR', nameId: 'NEAR Protocol', nameEn: 'NEAR Protocol', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'APT', nameId: 'Aptos', nameEn: 'Aptos', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ARB', nameId: 'Arbitrum', nameEn: 'Arbitrum', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'OP', nameId: 'Optimism', nameEn: 'Optimism', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'POL', nameId: 'Polygon POL', nameEn: 'Polygon POL', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'AAVE', nameId: 'Aave', nameEn: 'Aave', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'HBAR', nameId: 'Hedera', nameEn: 'Hedera', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'XLM', nameId: 'Stellar', nameEn: 'Stellar', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'BCH', nameId: 'Bitcoin Cash', nameEn: 'Bitcoin Cash', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ATOM', nameId: 'Cosmos', nameEn: 'Cosmos', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'INJ', nameId: 'Injective', nameEn: 'Injective', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'RENDER', nameId: 'Render', nameEn: 'Render', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'FET', nameId: 'ASI Alliance', nameEn: 'ASI Alliance', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'TAO', nameId: 'Bittensor', nameEn: 'Bittensor', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ENA', nameId: 'Ethena', nameEn: 'Ethena', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'ONDO', nameId: 'Ondo Finance', nameEn: 'Ondo Finance', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'JUP', nameId: 'Jupiter', nameEn: 'Jupiter', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'WIF', nameId: 'dogwifhat', nameEn: 'dogwifhat', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'BONK', nameId: 'Bonk', nameEn: 'Bonk', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'WLD', nameId: 'Worldcoin', nameEn: 'Worldcoin', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'USDT', nameId: 'Tether USDT', nameEn: 'Tether USDT', category: MarketAssetCategory.crypto, currency: 'USD'),
    MarketCatalogItem(symbol: 'USDC', nameId: 'USD Coin', nameEn: 'USD Coin', category: MarketAssetCategory.crypto, currency: 'USD'),

    // ==================== SAHAM INDONESIA (STOCKBIT / IDX) ====================
    MarketCatalogItem(symbol: 'BBCA', nameId: 'Bank Central Asia', nameEn: 'Bank Central Asia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BBRI', nameId: 'Bank Rakyat Indonesia', nameEn: 'Bank Rakyat Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BMRI', nameId: 'Bank Mandiri', nameEn: 'Bank Mandiri', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BBNI', nameId: 'Bank Negara Indonesia', nameEn: 'Bank Negara Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BRIS', nameId: 'Bank Syariah Indonesia', nameEn: 'Bank Syariah Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'TLKM', nameId: 'Telkom Indonesia', nameEn: 'Telkom Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ASII', nameId: 'Astra International', nameEn: 'Astra International', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ANTM', nameId: 'Aneka Tambang', nameEn: 'Aneka Tambang', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BREN', nameId: 'Barito Renewables', nameEn: 'Barito Renewables', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'AMMN', nameId: 'Amman Mineral', nameEn: 'Amman Mineral', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'TPIA', nameId: 'Chandra Asri Pacific', nameEn: 'Chandra Asri Pacific', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BYAN', nameId: 'Bayan Resources', nameEn: 'Bayan Resources', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'GOTO', nameId: 'GoTo Gojek Tokopedia', nameEn: 'GoTo Gojek Tokopedia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ARTO', nameId: 'Bank Jago', nameEn: 'Bank Jago', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ADRO', nameId: 'Alamtri Resources', nameEn: 'Alamtri Resources', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'PTBA', nameId: 'Bukit Asam', nameEn: 'Bukit Asam', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ITMG', nameId: 'Indo Tambangraya', nameEn: 'Indo Tambangraya', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'UNTR', nameId: 'United Tractors', nameEn: 'United Tractors', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ICBP', nameId: 'Indofood CBP', nameEn: 'Indofood CBP', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'INDF', nameId: 'Indofood Sukses', nameEn: 'Indofood Sukses', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'UNVR', nameId: 'Unilever Indonesia', nameEn: 'Unilever Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'KLBF', nameId: 'Kalbe Farma', nameEn: 'Kalbe Farma', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'MDKA', nameId: 'Merdeka Copper Gold', nameEn: 'Merdeka Copper Gold', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'INCO', nameId: 'Vale Indonesia', nameEn: 'Vale Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'CUAN', nameId: 'Petrindo Jaya Kreasi', nameEn: 'Petrindo Jaya Kreasi', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'PTRO', nameId: 'Petrosea', nameEn: 'Petrosea', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'PANI', nameId: 'Pantai Indah Kapuk Dua', nameEn: 'Pantai Indah Kapuk Dua', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BUMI', nameId: 'Bumi Resources', nameEn: 'Bumi Resources', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'PGAS', nameId: 'Perusahaan Gas Negara', nameEn: 'Perusahaan Gas Negara', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'AMRT', nameId: 'Sumber Alfaria Trijaya', nameEn: 'Sumber Alfaria Trijaya', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'MAPI', nameId: 'Mitra Adiperkasa', nameEn: 'Mitra Adiperkasa', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ACES', nameId: 'Aspirasi Hidup Indonesia', nameEn: 'Aspirasi Hidup Indonesia', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'MYOR', nameId: 'Mayora Indah', nameEn: 'Mayora Indah', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'SIDO', nameId: 'Industri Jamu Sido Muncul', nameEn: 'Sido Muncul', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'CPIN', nameId: 'Charoen Pokphand', nameEn: 'Charoen Pokphand', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'EXCL', nameId: 'XL Axiata', nameEn: 'XL Axiata', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'ISAT', nameId: 'Indosat Ooredoo', nameEn: 'Indosat Ooredoo', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BBTN', nameId: 'Bank Tabungan Negara', nameEn: 'Bank Tabungan Negara', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BNGA', nameId: 'Bank CIMB Niaga', nameEn: 'Bank CIMB Niaga', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'NISP', nameId: 'Bank OCBC NISP', nameEn: 'Bank OCBC NISP', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'BSDE', nameId: 'Bumi Serpong Damai', nameEn: 'Bumi Serpong Damai', category: MarketAssetCategory.idStock, currency: 'IDR'),
    MarketCatalogItem(symbol: 'CTRA', nameId: 'Ciputra Development', nameEn: 'Ciputra Development', category: MarketAssetCategory.idStock, currency: 'IDR'),

    // ==================== GLOBAL / US STOCKS & ETFs ====================
    MarketCatalogItem(symbol: 'NVDA', nameId: 'NVIDIA Corp', nameEn: 'NVIDIA Corp', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'AAPL', nameId: 'Apple Inc.', nameEn: 'Apple Inc.', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'MSFT', nameId: 'Microsoft Corp', nameEn: 'Microsoft Corp', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'GOOGL', nameId: 'Alphabet Google', nameEn: 'Alphabet Google', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'AMZN', nameId: 'Amazon.com', nameEn: 'Amazon.com', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'META', nameId: 'Meta Platforms', nameEn: 'Meta Platforms', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'TSLA', nameId: 'Tesla Inc.', nameEn: 'Tesla Inc.', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'NFLX', nameId: 'Netflix Inc.', nameEn: 'Netflix Inc.', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'AMD', nameId: 'AMD Inc.', nameEn: 'AMD Inc.', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'AVGO', nameId: 'Broadcom Inc.', nameEn: 'Broadcom Inc.', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'TSM', nameId: 'TSMC', nameEn: 'TSMC', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'PLTR', nameId: 'Palantir', nameEn: 'Palantir', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'COIN', nameId: 'Coinbase Global', nameEn: 'Coinbase Global', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'MSTR', nameId: 'Strategy (MicroStrategy)', nameEn: 'Strategy (MSTR)', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'SPY', nameId: 'SPDR S&P 500 ETF', nameEn: 'SPDR S&P 500 ETF', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'QQQ', nameId: 'Invesco Nasdaq 100 ETF', nameEn: 'Invesco Nasdaq 100 ETF', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'VOO', nameId: 'Vanguard S&P 500 ETF', nameEn: 'Vanguard S&P 500 ETF', category: MarketAssetCategory.globalStock, currency: 'USD'),
    MarketCatalogItem(symbol: 'IBIT', nameId: 'iShares Bitcoin ETF', nameEn: 'iShares Bitcoin ETF', category: MarketAssetCategory.globalStock, currency: 'USD'),
  ];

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

  Future<dynamic> _getJson(String url, {int timeoutSec = 7}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'Mozilla/5.0 (Linux; Android 14)');
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(Duration(seconds: timeoutSec));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await res.transform(utf8.decoder).join();
      return jsonDecode(body);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<({double price, double changePct})?> _fetchYahoo(
    String encodedSym,
  ) async {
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
    final pct =
        (prev != null && prev > 0) ? ((price - prev) / prev) * 100.0 : 0.0;
    return (price: price, changePct: pct);
  }

  /// Fetches ALL active USDT spot pairs from Binance global public CDN (`data-api.binance.vision`)
  /// with automatic fallback to `api.binance.com`. Cached in-memory for 60 seconds.
  Future<Map<String, ({double price, double changePct, double quoteVol})>>
      _fetchBinanceAllUsdt({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _binanceAllCache.isNotEmpty &&
        _binanceCacheTime != null &&
        now.difference(_binanceCacheTime!).inSeconds < 60) {
      return _binanceAllCache;
    }

    dynamic data = await _getJson(
      'https://data-api.binance.vision/api/v3/ticker/24hr',
      timeoutSec: 9,
    );
    data ??= await _getJson(
      'https://api.binance.com/api/v3/ticker/24hr',
      timeoutSec: 8,
    );

    final out = <String, ({double price, double changePct, double quoteVol})>{};
    if (data is List) {
      for (final item in data) {
        if (item is Map<String, dynamic>) {
          final pair = (item['symbol'] as String?) ?? '';
          if (!pair.endsWith('USDT') || pair.length <= 4) continue;
          final base = pair.substring(0, pair.length - 4);
          final p = double.tryParse('${item['lastPrice'] ?? ''}');
          final c =
              double.tryParse('${item['priceChangePercent'] ?? ''}') ?? 0.0;
          final vol =
              double.tryParse('${item['quoteVolume'] ?? ''}') ?? 0.0;
          if (p != null && p > 0) {
            out[base] = (price: p, changePct: c, quoteVol: vol);
          }
        }
      }
    }
    // Always include USDT/USDC pegged references cleanly
    out.putIfAbsent(
      'USDT',
      () => (price: 1.0, changePct: 0.0, quoteVol: 1e12),
    );
    out.putIfAbsent(
      'USDC',
      () => (price: 1.0, changePct: 0.0, quoteVol: 1e11),
    );

    if (out.length > 2) {
      _binanceAllCache = out;
      _binanceCacheTime = now;
    }
    return _binanceAllCache.isNotEmpty ? _binanceAllCache : out;
  }

  /// Live universal search across ALL Binance crypto (~400+ pairs),
  /// ALL Stockbit IDX stocks (~900+ tickers), ALL US/Global stocks & ETFs, and Commodities!
  Future<List<MarketQuote>> searchAssets({
    required String query,
    MarketAssetCategory? category,
  }) async {
    final cleanQ = query.trim().toUpperCase();
    final lowerQ = query.trim().toLowerCase();
    final results = <MarketQuote>[];
    final seen = <String>{};

    void addQuote(MarketQuote q) {
      final k = '${q.category.name}:${q.symbol.toUpperCase()}';
      if (seen.add(k)) results.add(q);
    }

    // 1. Search ALL Binance live USDT spot coins (~400+ coins!)
    if (category == null || category == MarketAssetCategory.crypto) {
      final binanceAll = await _fetchBinanceAllUsdt();
      final knownNames = <String, String>{
        for (final c in popularCatalog)
          if (c.category == MarketAssetCategory.crypto) c.symbol: c.nameEn,
      };
      final matches = <({String sym, double price, double pct, double vol})>[];
      for (final e in binanceAll.entries) {
        final sym = e.key;
        final fullName = (knownNames[sym] ?? sym).toLowerCase();
        if (cleanQ.isEmpty ||
            sym.contains(cleanQ) ||
            fullName.contains(lowerQ)) {
          matches.add((
            sym: sym,
            price: e.value.price,
            pct: e.value.changePct,
            vol: e.value.quoteVol,
          ));
        }
      }
      matches.sort((a, b) {
        // Exact match first, then startsWith, then 24h trading volume
        final aExact = a.sym == cleanQ ? 1 : 0;
        final bExact = b.sym == cleanQ ? 1 : 0;
        if (aExact != bExact) return bExact.compareTo(aExact);
        final aStart = a.sym.startsWith(cleanQ) ? 1 : 0;
        final bStart = b.sym.startsWith(cleanQ) ? 1 : 0;
        if (aStart != bStart) return bStart.compareTo(aStart);
        return b.vol.compareTo(a.vol);
      });
      for (final m in matches.take(cleanQ.isEmpty ? 30 : 25)) {
        final label = knownNames[m.sym] ?? '${m.sym} (Binance)';
        addQuote(
          MarketQuote(
            symbol: m.sym,
            nameId: label,
            nameEn: label,
            category: MarketAssetCategory.crypto,
            price: m.price,
            currency: 'USD',
            changePercent: m.pct,
          ),
        );
      }
    }

    // 2. Search ALL Stockbit IDX & Global Stocks via Yahoo Finance Live Search API
    if (cleanQ.isNotEmpty &&
        (category == null ||
            category == MarketAssetCategory.idStock ||
            category == MarketAssetCategory.globalStock)) {
      final queriesToTry = <String>[
        if (category == MarketAssetCategory.idStock &&
            RegExp(r'^[A-Z]{4}$').hasMatch(cleanQ))
          '$cleanQ.JK',
        cleanQ,
      ];

      final yahooMatches =
          <({String sym, String name, MarketAssetCategory cat})>[];

      for (final qStr in queriesToTry) {
        final encoded = Uri.encodeQueryComponent(qStr);
        final data = await _getJson(
          'https://query1.finance.yahoo.com/v1/finance/search?q=$encoded&quotesCount=18&newsCount=0',
        );
        if (data is Map<String, dynamic> && data['quotes'] is List) {
          for (final raw in (data['quotes'] as List)) {
            if (raw is! Map<String, dynamic>) continue;
            final rawSym = (raw['symbol'] as String?)?.toUpperCase() ?? '';
            final qType = (raw['quoteType'] as String?)?.toUpperCase() ?? '';
            if (rawSym.isEmpty) continue;
            if (qType != 'EQUITY' && qType != 'ETF' && qType != 'INDEX') {
              continue;
            }
            final isJk = rawSym.endsWith('.JK');
            if (category == MarketAssetCategory.idStock && !isJk) continue;
            if (category == MarketAssetCategory.globalStock && isJk) continue;
            // Skip non-US foreign exchanges other than .JK to keep results crisp
            if (!isJk && rawSym.contains('.')) continue;

            final cleanSym = isJk ? rawSym.replaceAll('.JK', '') : rawSym;
            final name = (raw['shortname'] as String?) ??
                (raw['longname'] as String?) ??
                cleanSym;
            yahooMatches.add((
              sym: cleanSym,
              name: name,
              cat: isJk
                  ? MarketAssetCategory.idStock
                  : MarketAssetCategory.globalStock,
            ));
          }
        }
      }

      // Direct Stockbit IDX 4-letter fallback (e.g. user types "BREN", "PANI", "RATU")
      if ((category == null || category == MarketAssetCategory.idStock) &&
          RegExp(r'^[A-Z]{4}$').hasMatch(cleanQ) &&
          !yahooMatches.any(
            (m) => m.sym == cleanQ && m.cat == MarketAssetCategory.idStock,
          )) {
        yahooMatches.insert(
          0,
          (sym: cleanQ, name: '$cleanQ (IDX)', cat: MarketAssetCategory.idStock),
        );
      }

      // Fetch live prices for top 8 matched tickers in parallel
      final topYahoo = <({String sym, String name, MarketAssetCategory cat})>[];
      final ySeen = <String>{};
      for (final m in yahooMatches) {
        if (ySeen.add('${m.cat.name}:${m.sym}')) {
          topYahoo.add(m);
          if (topYahoo.length >= 8) break;
        }
      }

      final priceRes = await Future.wait(
        topYahoo.map((m) {
          final ticker = m.cat == MarketAssetCategory.idStock
              ? '${m.sym}.JK'
              : m.sym;
          return _fetchYahoo(Uri.encodeComponent(ticker));
        }),
      );

      for (int i = 0; i < topYahoo.length; i++) {
        final m = topYahoo[i];
        final p = priceRes[i];
        if (p == null) continue;
        addQuote(
          MarketQuote(
            symbol: m.sym,
            nameId: m.name,
            nameEn: m.name,
            category: m.cat,
            price: p.price,
            currency: m.cat == MarketAssetCategory.idStock ? 'IDR' : 'USD',
            changePercent: p.changePct,
          ),
        );
      }
    }

    // 3. Commodities match
    if (category == null || category == MarketAssetCategory.commodity) {
      for (final item in popularCatalog) {
        if (item.category != MarketAssetCategory.commodity) continue;
        if (cleanQ.isEmpty ||
            item.symbol.contains(cleanQ) ||
            item.nameId.toLowerCase().contains(lowerQ) ||
            item.nameEn.toLowerCase().contains(lowerQ)) {
          final res = item.yahooTicker != null
              ? await _fetchYahoo(item.yahooTicker!)
              : null;
          if (res != null) {
            addQuote(
              MarketQuote(
                symbol: item.symbol,
                nameId: item.nameId,
                nameEn: item.nameEn,
                category: item.category,
                price: res.price,
                currency: item.currency,
                changePercent: res.changePct,
                unitSuffix: item.unitSuffix,
              ),
            );
          }
        }
      }
    }

    return results;
  }

  /// Fetches the live quote for any single asset symbol on demand.
  Future<MarketQuote?> fetchSingleQuote({
    required String symbol,
    required MarketAssetCategory category,
    String? fallbackName,
  }) async {
    final sym = symbol.toUpperCase().replaceAll('.JK', '').trim();
    if (category == MarketAssetCategory.crypto) {
      final all = await _fetchBinanceAllUsdt();
      final hit = all[sym];
      if (hit != null) {
        return MarketQuote(
          symbol: sym,
          nameId: fallbackName ?? sym,
          nameEn: fallbackName ?? sym,
          category: category,
          price: hit.price,
          currency: 'USD',
          changePercent: hit.changePct,
        );
      }
      final y = await _fetchYahoo('$sym-USD');
      if (y != null) {
        return MarketQuote(
          symbol: sym,
          nameId: fallbackName ?? sym,
          nameEn: fallbackName ?? sym,
          category: category,
          price: y.price,
          currency: 'USD',
          changePercent: y.changePct,
        );
      }
      return null;
    }

    final catItem = popularCatalog
        .where((c) => c.symbol == sym && c.category == category)
        .firstOrNull;
    final ticker = catItem?.yahooTicker ??
        (category == MarketAssetCategory.idStock
            ? '$sym.JK'
            : Uri.encodeComponent(sym));
    final y = await _fetchYahoo(ticker);
    if (y == null) return null;
    return MarketQuote(
      symbol: sym,
      nameId: catItem?.nameId ?? fallbackName ?? sym,
      nameEn: catItem?.nameEn ?? fallbackName ?? sym,
      category: category,
      price: y.price,
      currency: category == MarketAssetCategory.idStock ? 'IDR' : 'USD',
      changePercent: y.changePct,
      unitSuffix: catItem?.unitSuffix ?? '',
    );
  }

  /// Fetches live prices for the core watchlist PLUS all extra user portfolio holdings!
  Future<MarketSnapshot?> fetchLive({
    List<({String symbol, MarketAssetCategory category, String name})>
        extraAssets = const [],
  }) async {
    // Core default tickers (Commodities + Top IDX Stockbit + Top US Stocks)
    const defaultYahooTargets = <({
      String sym,
      String ticker,
      String nameId,
      String nameEn,
      MarketAssetCategory cat,
      String currency,
      String unitSuffix,
    })>[
      (sym: 'EMAS', ticker: 'GC%3DF', nameId: 'Emas Spot', nameEn: 'Gold Spot', cat: MarketAssetCategory.commodity, currency: 'USD', unitSuffix: '/oz'),
      (sym: 'PERAK', ticker: 'SI%3DF', nameId: 'Perak Spot', nameEn: 'Silver Spot', cat: MarketAssetCategory.commodity, currency: 'USD', unitSuffix: '/oz'),
      (sym: 'IHSG', ticker: '%5EJKSE', nameId: 'Indeks Harga Saham Gabungan', nameEn: 'IDX Composite', cat: MarketAssetCategory.idStock, currency: 'PTS', unitSuffix: ''),
      (sym: 'BBCA', ticker: 'BBCA.JK', nameId: 'Bank Central Asia', nameEn: 'Bank Central Asia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'BBRI', ticker: 'BBRI.JK', nameId: 'Bank Rakyat Indonesia', nameEn: 'Bank Rakyat Indonesia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'BMRI', ticker: 'BMRI.JK', nameId: 'Bank Mandiri', nameEn: 'Bank Mandiri', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'BBNI', ticker: 'BBNI.JK', nameId: 'Bank Negara Indonesia', nameEn: 'Bank Negara Indonesia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'BRIS', ticker: 'BRIS.JK', nameId: 'Bank Syariah Indonesia', nameEn: 'Bank Syariah Indonesia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'TLKM', ticker: 'TLKM.JK', nameId: 'Telkom Indonesia', nameEn: 'Telkom Indonesia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'ASII', ticker: 'ASII.JK', nameId: 'Astra International', nameEn: 'Astra International', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'ANTM', ticker: 'ANTM.JK', nameId: 'Aneka Tambang', nameEn: 'Aneka Tambang', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'BREN', ticker: 'BREN.JK', nameId: 'Barito Renewables', nameEn: 'Barito Renewables', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'GOTO', ticker: 'GOTO.JK', nameId: 'GoTo Gojek Tokopedia', nameEn: 'GoTo Gojek Tokopedia', cat: MarketAssetCategory.idStock, currency: 'IDR', unitSuffix: ''),
      (sym: 'NVDA', ticker: 'NVDA', nameId: 'NVIDIA Corp', nameEn: 'NVIDIA Corp', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'AAPL', ticker: 'AAPL', nameId: 'Apple Inc.', nameEn: 'Apple Inc.', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'MSFT', ticker: 'MSFT', nameId: 'Microsoft Corp', nameEn: 'Microsoft Corp', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'TSLA', ticker: 'TSLA', nameId: 'Tesla Inc.', nameEn: 'Tesla Inc.', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'GOOGL', ticker: 'GOOGL', nameId: 'Alphabet Google', nameEn: 'Alphabet Google', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'META', ticker: 'META', nameId: 'Meta Platforms', nameEn: 'Meta Platforms', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'AMZN', ticker: 'AMZN', nameId: 'Amazon.com', nameEn: 'Amazon.com', cat: MarketAssetCategory.globalStock, currency: 'USD', unitSuffix: ''),
      (sym: 'S&P500', ticker: '%5EGSPC', nameId: 'S&P 500 Index', nameEn: 'S&P 500 Index', cat: MarketAssetCategory.globalStock, currency: 'PTS', unitSuffix: ''),
    ];

    final existingSyms = defaultYahooTargets.map((e) => e.sym).toSet();
    final extraYahoo = <({
      String sym,
      String ticker,
      String name,
      MarketAssetCategory cat,
      String currency,
      String unitSuffix,
    })>[];
    final extraCryptoSyms = <String, String>{};

    for (final ex in extraAssets) {
      final sym = ex.symbol.toUpperCase().replaceAll('.JK', '').trim();
      if (sym.isEmpty) continue;
      if (ex.category == MarketAssetCategory.crypto) {
        extraCryptoSyms[sym] = ex.name;
        continue;
      }
      if (existingSyms.contains(sym)) continue;
      existingSyms.add(sym);
      final catItem = popularCatalog
          .where((c) => c.symbol == sym && c.category == ex.category)
          .firstOrNull;
      extraYahoo.add((
        sym: sym,
        ticker: catItem?.yahooTicker ??
            (ex.category == MarketAssetCategory.idStock
                ? '$sym.JK'
                : Uri.encodeComponent(sym)),
        name: ex.name,
        cat: ex.category,
        currency: ex.category == MarketAssetCategory.idStock ? 'IDR' : 'USD',
        unitSuffix: catItem?.unitSuffix ?? '',
      ));
    }

    final binanceFut = _fetchBinanceAllUsdt(force: true);
    final usdIdrFut = _fetchYahoo('IDR%3DX');
    final defaultYahooFuts =
        defaultYahooTargets.map((t) => _fetchYahoo(t.ticker)).toList();
    final extraYahooFuts =
        extraYahoo.map((t) => _fetchYahoo(t.ticker)).toList();

    final binanceAll = await binanceFut;
    final usdIdrRes = await usdIdrFut;
    final defaultYahooRes = await Future.wait(defaultYahooFuts);
    final extraYahooRes = await Future.wait(extraYahooFuts);

    final usdIdr = usdIdrRes?.price ?? 16200.0;
    final quotes = <MarketQuote>[];
    final addedSyms = <String>{};

    void addQ(MarketQuote q) {
      if (addedSyms.add(q.symbol.toUpperCase())) quotes.add(q);
    }

    // 1. Commodities first
    for (int i = 0; i < 2; i++) {
      final t = defaultYahooTargets[i];
      final res = defaultYahooRes[i];
      if (res != null) {
        addQ(
          MarketQuote(
            symbol: t.sym,
            nameId: t.nameId,
            nameEn: t.nameEn,
            category: t.cat,
            price: res.price,
            currency: t.currency,
            changePercent: res.changePct,
            unitSuffix: t.unitSuffix,
          ),
        );
      } else if (t.sym == 'EMAS' && binanceAll['PAXG'] != null) {
        final paxg = binanceAll['PAXG']!;
        addQ(
          MarketQuote(
            symbol: 'EMAS',
            nameId: 'Emas Spot',
            nameEn: 'Gold Spot',
            category: MarketAssetCategory.commodity,
            price: paxg.price,
            currency: 'USD',
            changePercent: paxg.changePct,
            unitSuffix: '/oz',
          ),
        );
      }
    }

    // 2. Top 20 Binance Crypto + ANY extra crypto coins the user holds in portfolio!
    const topCryptoSyms = [
      'BTC', 'ETH', 'SOL', 'BNB', 'XRP', 'DOGE', 'ADA', 'SUI', 'TON', 'AVAX',
      'TRX', 'LINK', 'DOT', 'PEPE', 'SHIB', 'LTC', 'UNI', 'NEAR', 'APT', 'AAVE',
    ];
    final knownCryptoNames = <String, String>{
      for (final c in popularCatalog)
        if (c.category == MarketAssetCategory.crypto) c.symbol: c.nameEn,
    };
    for (final sym in [...topCryptoSyms, ...extraCryptoSyms.keys]) {
      final hit = binanceAll[sym];
      if (hit == null) continue;
      final label = knownCryptoNames[sym] ?? extraCryptoSyms[sym] ?? sym;
      addQ(
        MarketQuote(
          symbol: sym,
          nameId: label,
          nameEn: label,
          category: MarketAssetCategory.crypto,
          price: hit.price,
          currency: 'USD',
          changePercent: hit.changePct,
        ),
      );
    }

    // 3. Default IDX Stockbit + Global US Stocks
    for (int i = 2; i < defaultYahooTargets.length; i++) {
      final t = defaultYahooTargets[i];
      final res = defaultYahooRes[i];
      if (res == null) continue;
      addQ(
        MarketQuote(
          symbol: t.sym,
          nameId: t.nameId,
          nameEn: t.nameEn,
          category: t.cat,
          price: res.price,
          currency: t.currency,
          changePercent: res.changePct,
          unitSuffix: t.unitSuffix,
        ),
      );
    }

    // 4. Extra user portfolio holdings (any Stockbit IDX or Global stock!)
    for (int i = 0; i < extraYahoo.length; i++) {
      final t = extraYahoo[i];
      final res = extraYahooRes[i];
      if (res == null) continue;
      addQ(
        MarketQuote(
          symbol: t.sym,
          nameId: t.name,
          nameEn: t.name,
          category: t.cat,
          price: res.price,
          currency: t.currency,
          changePercent: res.changePct,
          unitSuffix: t.unitSuffix,
        ),
      );
    }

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

  /// Fetches real historical price series for the interactive Asset Detail chart
  /// (`1B` = 1 month, `3B` = 3 months, `6B` = 6 months, `1T` = 1 year).
  /// Returns points in the asset's native quote price (USD for global/crypto/gold, IDR for IDX).
  Future<List<({DateTime time, double price})>> fetchPriceHistory({
    required String symbol,
    required MarketAssetCategory category,
    required String rangeKey, // '1B' | '3B' | '6B' | '1T'
  }) async {
    final sym = symbol.trim().toUpperCase();
    try {
      if (category == MarketAssetCategory.crypto) {
        final (interval, limit) = switch (rangeKey) {
          '1B' => ('1d', 30),
          '3B' => ('1d', 90),
          '6B' => ('1d', 180),
          _ => ('3d', 122),
        };
        dynamic raw = await _getJson(
          'https://data-api.binance.vision/api/v3/klines?symbol=${sym}USDT&interval=$interval&limit=$limit',
          timeoutSec: 8,
        );
        raw ??= await _getJson(
          'https://api.binance.com/api/v3/klines?symbol=${sym}USDT&interval=$interval&limit=$limit',
          timeoutSec: 7,
        );
        if (raw is List && raw.isNotEmpty) {
          final pts = <({DateTime time, double price})>[];
          for (final row in raw) {
            if (row is List && row.length >= 5) {
              final ms = (row[0] as num?)?.toInt();
              final close = double.tryParse(row[4].toString());
              if (ms != null && close != null && close > 0) {
                pts.add((
                  time: DateTime.fromMillisecondsSinceEpoch(ms),
                  price: close,
                ));
              }
            }
          }
          if (pts.length >= 2) return pts;
        }
      } else {
        String yahooSym = sym;
        for (final item in popularCatalog) {
          if (item.symbol.toUpperCase() == sym && item.yahooTicker != null) {
            yahooSym = item.yahooTicker!;
            break;
          }
        }
        if (yahooSym == sym && category == MarketAssetCategory.idStock) {
          yahooSym = sym.endsWith('.JK') ? sym : '$sym.JK';
        } else if (sym == 'EMAS') {
          yahooSym = 'GC=F';
        } else if (sym == 'PERAK') {
          yahooSym = 'SI=F';
        }

        final (yRange, yInterval) = switch (rangeKey) {
          '1B' => ('1mo', '1d'),
          '3B' => ('3mo', '1d'),
          '6B' => ('6mo', '1d'),
          _ => ('1y', '1wk'),
        };
        final encoded = Uri.encodeComponent(yahooSym);
        final data = await _getJson(
          'https://query1.finance.yahoo.com/v8/finance/chart/$encoded?range=$yRange&interval=$yInterval',
          timeoutSec: 8,
        );
        if (data is Map<String, dynamic>) {
          final chart = data['chart'] as Map<String, dynamic>?;
          final results = chart?['result'] as List?;
          if (results != null && results.isNotEmpty) {
            final first = results.first as Map<String, dynamic>;
            final timestamps = (first['timestamp'] as List?) ?? const [];
            final indicators = first['indicators'] as Map<String, dynamic>?;
            final quotes = (indicators?['quote'] as List?) ?? const [];
            final closes = quotes.isNotEmpty
                ? (((quotes.first as Map<String, dynamic>)['close'] as List?) ??
                    const [])
                : const [];
            final pts = <({DateTime time, double price})>[];
            final len = timestamps.length < closes.length
                ? timestamps.length
                : closes.length;
            for (int i = 0; i < len; i++) {
              final sec = (timestamps[i] as num?)?.toInt();
              final val = (closes[i] as num?)?.toDouble();
              if (sec != null && val != null && val > 0) {
                pts.add((
                  time: DateTime.fromMillisecondsSinceEpoch(sec * 1000),
                  price: val,
                ));
              }
            }
            if (pts.length >= 2) return pts;
          }
        }
      }
    } catch (_) {
      // Fallback handled by UI
    }
    return const [];
  }
}
