import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/models/investment_holding.dart';

/// Persists user's investment portfolio holdings offline in encrypted storage.
class PortfolioService {
  static const _storageKey = 'astralith_portfolio_holdings_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<List<InvestmentHolding>> loadHoldings() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(InvestmentHolding.fromMap)
          .where((h) => h.quantity > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveHoldings(List<InvestmentHolding> holdings) async {
    try {
      final payload = jsonEncode(holdings.map((e) => e.toMap()).toList());
      await _storage.write(key: _storageKey, value: payload);
    } catch (_) {
      // Ignore storage failures gracefully
    }
  }

  Future<void> clearHoldings() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }
}
