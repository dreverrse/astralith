import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Non-market / physical wealth asset categories for Net Worth stacked cards.
enum ManualAssetCategory {
  property,
  vehicle,
  gadget,
  jewelry,
  other;

  String label(bool isId) => switch (this) {
        ManualAssetCategory.property => isId ? 'Properti' : 'Property',
        ManualAssetCategory.vehicle => isId ? 'Kendaraan' : 'Vehicles',
        ManualAssetCategory.gadget => 'Gadget',
        ManualAssetCategory.jewelry => isId ? 'Perhiasan' : 'Jewelry',
        ManualAssetCategory.other => isId ? 'Aset lain' : 'Other Assets',
      };

  bool get isLiquid => false;

  List<Color> get cardGradient => switch (this) {
        ManualAssetCategory.property => const [
            Color(0xFF6B59A7),
            Color(0xFF4F4085),
          ],
        ManualAssetCategory.vehicle => const [
            Color(0xFFBC5852),
            Color(0xFF933D38),
          ],
        ManualAssetCategory.gadget => const [
            Color(0xFFC96A2A),
            Color(0xFF9A4D1A),
          ],
        ManualAssetCategory.jewelry => const [
            Color(0xFFAF5A73),
            Color(0xFF833A51),
          ],
        ManualAssetCategory.other => const [
            Color(0xFF9C7216),
            Color(0xFF74530C),
          ],
      };

  IconData get iconData => switch (this) {
        ManualAssetCategory.property => Icons.home_outlined,
        ManualAssetCategory.vehicle => Icons.directions_car_outlined,
        ManualAssetCategory.gadget => Icons.smartphone_rounded,
        ManualAssetCategory.jewelry => Icons.auto_awesome_outlined,
        ManualAssetCategory.other => Icons.inventory_2_outlined,
      };
}

class ManualAsset {
  const ManualAsset({
    required this.id,
    required this.name,
    required this.category,
    required this.currentValueIdr,
    required this.costBasisIdr,
    required this.updatedAt,
    this.note = '',
  });

  final String id;
  final String name;
  final ManualAssetCategory category;
  final double currentValueIdr;
  final double costBasisIdr;
  final DateTime updatedAt;
  final String note;

  double get profitLossIdr => currentValueIdr - costBasisIdr;

  double get profitLossPercent =>
      costBasisIdr > 0 ? (profitLossIdr / costBasisIdr) * 100.0 : 0.0;

  ManualAsset copyWith({
    String? name,
    ManualAssetCategory? category,
    double? currentValueIdr,
    double? costBasisIdr,
    DateTime? updatedAt,
    String? note,
  }) {
    return ManualAsset(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      currentValueIdr: currentValueIdr ?? this.currentValueIdr,
      costBasisIdr: costBasisIdr ?? this.costBasisIdr,
      updatedAt: updatedAt ?? this.updatedAt,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category.name,
        'currentValueIdr': currentValueIdr,
        'costBasisIdr': costBasisIdr,
        'updatedAt': updatedAt.toIso8601String(),
        'note': note,
      };

  factory ManualAsset.fromMap(Map<String, dynamic> map) {
    final catName = (map['category'] as String?) ?? 'other';
    final cat = ManualAssetCategory.values.firstWhere(
      (c) => c.name == catName,
      orElse: () => ManualAssetCategory.other,
    );
    final val = (map['currentValueIdr'] as num?)?.toDouble() ?? 0.0;
    final cost = (map['costBasisIdr'] as num?)?.toDouble() ?? val;
    return ManualAsset(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'Aset',
      category: cat,
      currentValueIdr: val,
      costBasisIdr: cost,
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      note: (map['note'] as String?) ?? '',
    );
  }
}

class ManualAssetService {
  static const _storageKey = 'astralith_manual_assets_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<List<ManualAsset>> loadAssets() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ManualAsset.fromMap)
          .where((a) => a.currentValueIdr > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAssets(List<ManualAsset> items) async {
    try {
      await _storage.write(
        key: _storageKey,
        value: jsonEncode(items.map((e) => e.toMap()).toList()),
      );
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }
}
