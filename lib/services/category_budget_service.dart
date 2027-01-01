import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/utils/currency_formatter.dart';

/// Monthly budget cap assigned to a specific spending category.
class CategoryBudgetItem {
  const CategoryBudgetItem({
    required this.category,
    required this.monthlyLimit,
    required this.currency,
  });

  final String category;
  final double monthlyLimit;
  final String currency; // 'IDR' or 'USD'

  bool get isActive => monthlyLimit > 0;

  double limitInCurrency(String targetCurrency) {
    if (monthlyLimit <= 0) return 0;
    return CurrencyFormatter.convert(
      amount: monthlyLimit,
      fromCurrency: currency,
      toCurrency: targetCurrency,
    );
  }

  Map<String, dynamic> toJson() => {
        'category': category,
        'monthlyLimit': monthlyLimit,
        'currency': currency,
      };

  factory CategoryBudgetItem.fromJson(Map<String, dynamic> map) {
    return CategoryBudgetItem(
      category: (map['category'] as String?) ?? 'General',
      monthlyLimit: (map['monthlyLimit'] as num?)?.toDouble() ?? 0,
      currency: ((map['currency'] as String?) ?? 'IDR').toUpperCase(),
    );
  }
}

/// Encrypted local persistence for per-category monthly spending budgets.
class CategoryBudgetService {
  static const _kStorageKey = 'astralith_category_budgets_v1';

  /// Canonical expense categories selectable for monthly budgets.
  static const List<String> defaultCategories = [
    'Food & Dining',
    'Transport',
    'Shopping',
    'Utilities',
    'Subscriptions',
    'Health',
    'Entertainment',
    'Education',
    'General',
  ];

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<Map<String, CategoryBudgetItem>> loadAll() async {
    try {
      final raw = await _storage.read(key: _kStorageKey);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final out = <String, CategoryBudgetItem>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          final item = CategoryBudgetItem.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (item.isActive) {
            out[item.category] = item;
          }
        }
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveAll(Map<String, CategoryBudgetItem> items) async {
    final map = <String, dynamic>{
      for (final e in items.entries)
        if (e.value.isActive) e.key: e.value.toJson(),
    };
    await _storage.write(key: _kStorageKey, value: jsonEncode(map));
  }

  Future<void> clearAll() async {
    await _storage.delete(key: _kStorageKey);
  }
}
