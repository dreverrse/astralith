import '../../services/market_ticker_service.dart';

class InvestmentHolding {
  const InvestmentHolding({
    required this.id,
    required this.symbol,
    required this.name,
    required this.category,
    required this.quantity,
    required this.avgBuyPriceIdr,
    required this.updatedAt,
  });

  final String id;
  final String symbol; // e.g. 'EMAS', 'BTC', 'BBCA', 'NVDA'
  final String name;
  final MarketAssetCategory category;

  /// Quantity in user-friendly units:
  /// - EMAS / PERAK: grams
  /// - IDX Stocks (BBCA, BBRI, etc.): lots (1 lot = 100 shares)
  /// - Crypto & Global Stocks: coins / shares
  final double quantity;

  /// Average buy price per single unit (per gram / per lot / per coin / per share) in IDR
  final double avgBuyPriceIdr;
  final DateTime updatedAt;

  String unitLabel({required bool isId}) {
    if (symbol == 'EMAS' || symbol == 'PERAK') return isId ? 'gram' : 'g';
    if (category == MarketAssetCategory.idStock) return 'lot';
    if (category == MarketAssetCategory.crypto) return symbol;
    return isId ? 'lembar' : 'sh';
  }

  /// Computes live unit price in IDR from the real-time MarketSnapshot.
  static double? liveUnitPriceIdr({
    required String symbol,
    required MarketAssetCategory category,
    required MarketSnapshot? snapshot,
  }) {
    if (snapshot == null) return null;
    final quote = snapshot.quotes.where((q) => q.symbol == symbol).firstOrNull;
    if (quote == null) return null;

    final rate = snapshot.usdIdrRate;
    if (symbol == 'EMAS' || symbol == 'PERAK') {
      // Price per gram in IDR
      return MarketTickerService.goldIdrPerGram(quote.price, rate);
    }
    if (category == MarketAssetCategory.idStock) {
      // IDX price is per share in IDR; 1 lot = 100 shares
      return quote.price * 100.0;
    }
    if (quote.currency == 'IDR') return quote.price;
    // USD crypto & US stocks -> IDR
    return quote.price * rate;
  }

  double currentValueIdr(MarketSnapshot? snapshot) {
    final unit = liveUnitPriceIdr(
          symbol: symbol,
          category: category,
          snapshot: snapshot,
        ) ??
        avgBuyPriceIdr;
    return quantity * unit;
  }

  double costBasisIdr() => quantity * avgBuyPriceIdr;

  double profitLossIdr(MarketSnapshot? snapshot) =>
      currentValueIdr(snapshot) - costBasisIdr();

  double profitLossPercent(MarketSnapshot? snapshot) {
    final cost = costBasisIdr();
    if (cost <= 0) return 0;
    return (profitLossIdr(snapshot) / cost) * 100.0;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'symbol': symbol,
        'name': name,
        'category': category.name,
        'quantity': quantity,
        'avgBuyPriceIdr': avgBuyPriceIdr,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory InvestmentHolding.fromMap(Map<String, dynamic> map) {
    final catName = (map['category'] as String?) ?? 'commodity';
    final cat = MarketAssetCategory.values.firstWhere(
      (e) => e.name == catName,
      orElse: () => MarketAssetCategory.commodity,
    );
    return InvestmentHolding(
      id: (map['id'] as String?) ?? '',
      symbol: (map['symbol'] as String?) ?? 'EMAS',
      name: (map['name'] as String?) ?? 'Emas',
      category: cat,
      quantity: (map['quantity'] as num?)?.toDouble() ?? 0,
      avgBuyPriceIdr: (map['avgBuyPriceIdr'] as num?)?.toDouble() ?? 0,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }

  InvestmentHolding copyWith({
    double? quantity,
    double? avgBuyPriceIdr,
    DateTime? updatedAt,
  }) {
    return InvestmentHolding(
      id: id,
      symbol: symbol,
      name: name,
      category: category,
      quantity: quantity ?? this.quantity,
      avgBuyPriceIdr: avgBuyPriceIdr ?? this.avgBuyPriceIdr,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
