import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/utils/wallet_brand_registry.dart';
import '../data/models/wallet_card.dart';

/// Surface material / texture finish for a realistic physical card.
enum CardFinish {
  brand('brand', 'Brand Asli', 'Signature'),
  abstractWaves('waves', 'Abstrak', 'Abstract'),
  topographic('topo', 'Topografi', 'Topo'),
  auroraMesh('aurora', 'Aurora', 'Aurora'),
  matte('matte', 'Matte', 'Matte'),
  brushedMetal('metal', 'Metal', 'Metal'),
  frostedGlass('glass', 'Kaca', 'Glass'),
  carbon('carbon', 'Carbon', 'Carbon'),
  holographic('holo', 'Holo', 'Holo');

  const CardFinish(this.id, this.labelId, this.labelEn);
  final String id;
  final String labelId;
  final String labelEn;

  String label(bool isId) => isId ? labelId : labelEn;

  static CardFinish fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return CardFinish.brand;
  }
}

/// Physical EMV smart chip finish.
enum CardChipStyle {
  gold('gold', 'Emas', 'Gold'),
  silver('silver', 'Silver', 'Silver'),
  obsidian('obsidian', 'Hitam', 'Black'),
  none('none', 'Tanpa Chip', 'No Chip');

  const CardChipStyle(this.id, this.labelId, this.labelEn);
  final String id;
  final String labelId;
  final String labelEn;

  String label(bool isId) => isId ? labelId : labelEn;

  static CardChipStyle fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return CardChipStyle.gold;
  }
}

/// Optional payment network mark rendered at bottom-right of the physical card.
enum CardNetworkBadge {
  auto('auto', 'Otomatis', 'Auto'),
  visa('visa', 'VISA', 'VISA'),
  mastercard('mastercard', 'Mastercard', 'Mastercard'),
  gpn('gpn', 'GPN', 'GPN'),
  debit('debit', 'DEBIT', 'DEBIT'),
  none('none', 'Tanpa', 'None');

  const CardNetworkBadge(this.id, this.labelId, this.labelEn);
  final String id;
  final String labelId;
  final String labelEn;

  String label(bool isId) => isId ? labelId : labelEn;

  static CardNetworkBadge fromId(String? raw) {
    for (final v in values) {
      if (v.id == raw) return v;
    }
    return CardNetworkBadge.auto;
  }
}

/// Curated luxury physical card color presets (plus 'brand_auto').
class CardPalettePreset {
  const CardPalettePreset({
    required this.id,
    required this.labelId,
    required this.labelEn,
    required this.gradient,
    required this.foreground,
  });

  final String id;
  final String labelId;
  final String labelEn;
  final List<Color> gradient;
  final Color foreground;

  String label(bool isId) => isId ? labelId : labelEn;

  static const String autoId = 'brand_auto';

  static const List<CardPalettePreset> presets = [
    CardPalettePreset(
      id: autoId,
      labelId: 'Auto',
      labelEn: 'Auto',
      gradient: [Color(0xFF1F2430), Color(0xFF141720), Color(0xFF0A0C12)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'obsidian_black',
      labelId: 'Titanium',
      labelEn: 'Titanium',
      gradient: [Color(0xFF282A30), Color(0xFF15161A), Color(0xFF09090B)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'midnight_navy',
      labelId: 'Navy',
      labelEn: 'Navy',
      gradient: [Color(0xFF1A3A7A), Color(0xFF0E2352), Color(0xFF081433)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'emerald_reserve',
      labelId: 'Emerald',
      labelEn: 'Emerald',
      gradient: [Color(0xFF108A64), Color(0xFF095E45), Color(0xFF05382A)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'champagne_gold',
      labelId: 'Gold',
      labelEn: 'Gold',
      gradient: [Color(0xFFF3D58D), Color(0xFFD6A84E), Color(0xFF9C7228)],
      foreground: Color(0xFF1B1406),
    ),
    CardPalettePreset(
      id: 'rose_titanium',
      labelId: 'Rose',
      labelEn: 'Rose',
      gradient: [Color(0xFFE5A49B), Color(0xFFC4736D), Color(0xFF8C4646)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'royal_violet',
      labelId: 'Violet',
      labelEn: 'Violet',
      gradient: [Color(0xFF6B4CE6), Color(0xFF472BB0), Color(0xFF27146E)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'crimson_ruby',
      labelId: 'Ruby',
      labelEn: 'Ruby',
      gradient: [Color(0xFFD13548), Color(0xFF991D2F), Color(0xFF5D0F1C)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'pearl_silver',
      labelId: 'Silver',
      labelEn: 'Silver',
      gradient: [Color(0xFFF2F4F8), Color(0xFFD9DFE9), Color(0xFFB8C2D1)],
      foreground: Color(0xFF111318),
    ),
    CardPalettePreset(
      id: 'ocean_cyan',
      labelId: 'Ocean',
      labelEn: 'Ocean',
      gradient: [Color(0xFF00A8E8), Color(0xFF0077B6), Color(0xFF023E8A)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'aurora_midnight',
      labelId: 'Nebula',
      labelEn: 'Nebula',
      gradient: [Color(0xFF141B3A), Color(0xFF34226E), Color(0xFF0D4E6B)],
      foreground: Color(0xFFFFFFFF),
    ),
    CardPalettePreset(
      id: 'sunset_copper',
      labelId: 'Sunset',
      labelEn: 'Sunset',
      gradient: [Color(0xFFE86A58), Color(0xFFA83268), Color(0xFF3E184A)],
      foreground: Color(0xFFFFFFFF),
    ),
  ];

  static CardPalettePreset? byId(String? id) {
    if (id == null || id == autoId) return null;
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// Persisted custom visual appearance for a single WalletCard.
class CardVisualStyle {
  const CardVisualStyle({
    this.finish = CardFinish.brand,
    this.paletteId = CardPalettePreset.autoId,
    this.chipStyle = CardChipStyle.gold,
    this.networkBadge = CardNetworkBadge.auto,
    this.customTag = '',
    this.skinId,
  });

  final CardFinish finish;
  final String paletteId;
  final CardChipStyle chipStyle;
  final CardNetworkBadge networkBadge;
  final String customTag;

  /// Optional real physical card skin ID from [CardSkinCatalogService]
  /// (Hybrid CDN + bundled offline bank card artwork at 1.586:1 ratio).
  final String? skinId;

  bool get hasSkin => skinId != null && skinId!.trim().isNotEmpty;

  CardVisualStyle copyWith({
    CardFinish? finish,
    String? paletteId,
    CardChipStyle? chipStyle,
    CardNetworkBadge? networkBadge,
    String? customTag,
    String? skinId,
    bool clearSkin = false,
  }) {
    return CardVisualStyle(
      finish: finish ?? this.finish,
      paletteId: paletteId ?? this.paletteId,
      chipStyle: chipStyle ?? this.chipStyle,
      networkBadge: networkBadge ?? this.networkBadge,
      customTag: customTag ?? this.customTag,
      skinId: clearSkin ? null : (skinId ?? this.skinId),
    );
  }

  /// Resolves the final gradient colors & high-contrast foreground ink
  /// taking into account custom palette override, frozen state, official brand, and card theme.
  (List<Color>, Color) resolveColors({
    required WalletCard card,
    required WalletBrand? brand,
  }) {
    if (card.isFrozen) {
      return (
        const [Color(0xFF7CA7C2), Color(0xFF4B7591), Color(0xFF28485E)],
        const Color(0xFFFFFFFF),
      );
    }
    final custom = CardPalettePreset.byId(paletteId);
    if (custom != null) {
      return (custom.gradient, custom.foreground);
    }
    if (brand != null) {
      return (brand.gradient, brand.foreground);
    }
    return (
      [card.colorTheme.primary, card.colorTheme.secondary],
      card.colorTheme.onCard,
    );
  }

  /// Resolves the best default finish when user has kept `CardFinish.brand`.
  CardFinish resolveEffectiveFinish(WalletBrand? brand) {
    if (finish != CardFinish.brand) return finish;
    if (brand == null) return CardFinish.abstractWaves;
    return switch (brand.category) {
      WalletBrandCategory.bank => CardFinish.topographic,
      WalletBrandCategory.eWallet => CardFinish.abstractWaves,
      WalletBrandCategory.crypto => CardFinish.auroraMesh,
      WalletBrandCategory.cash => CardFinish.matte,
    };
  }

  /// Resolves whether to display the metallic EMV chip.
  bool get hasChip => chipStyle != CardChipStyle.none;

  /// Resolves the bottom-right network label/mark automatically from brand or custom choice.
  CardNetworkBadge resolveEffectiveNetwork(WalletBrand? brand) {
    if (networkBadge != CardNetworkBadge.auto) return networkBadge;
    if (brand == null) return CardNetworkBadge.debit;
    if (brand.id == 'visa') return CardNetworkBadge.visa;
    if (brand.id == 'mastercard') return CardNetworkBadge.mastercard;
    if (brand.category == WalletBrandCategory.bank) {
      if (brand.id == 'bca' ||
          brand.id == 'mandiri' ||
          brand.id == 'bri' ||
          brand.id == 'bni' ||
          brand.id == 'bsi') {
        return CardNetworkBadge.gpn;
      }
      if (brand.id == 'jago' || brand.id == 'jenius' || brand.id == 'blu') {
        return CardNetworkBadge.visa;
      }
      return CardNetworkBadge.debit;
    }
    return CardNetworkBadge.none;
  }

  Map<String, dynamic> toJson() => {
        'finish': finish.id,
        'paletteId': paletteId,
        'chipStyle': chipStyle.id,
        'networkBadge': networkBadge.id,
        'customTag': customTag,
        if (hasSkin) 'skinId': skinId,
      };

  factory CardVisualStyle.fromJson(Map<String, dynamic> map) {
    final rawSkin = map['skinId'] as String?;
    return CardVisualStyle(
      finish: CardFinish.fromId(map['finish'] as String?),
      paletteId: (map['paletteId'] as String?) ?? CardPalettePreset.autoId,
      chipStyle: CardChipStyle.fromId(map['chipStyle'] as String?),
      networkBadge: CardNetworkBadge.fromId(map['networkBadge'] as String?),
      customTag: (map['customTag'] as String?) ?? '',
      skinId: (rawSkin != null && rawSkin.trim().isNotEmpty)
          ? rawSkin.trim()
          : null,
    );
  }
}

/// Offline-first storage for per-card custom physical designs (zero DB schema changes).
class CardDesignService {
  static const _storageKey = 'astralith_card_designs_v1';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  Future<Map<String, CardVisualStyle>> loadAll() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const {};
      final out = <String, CardVisualStyle>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map<String, dynamic>) {
          out[entry.key] =
              CardVisualStyle.fromJson(entry.value as Map<String, dynamic>);
        }
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveAll(Map<String, CardVisualStyle> styles) async {
    try {
      final payload = {
        for (final e in styles.entries) e.key: e.value.toJson(),
      };
      await _storage.write(key: _storageKey, value: jsonEncode(payload));
    } catch (_) {
      // Ignore storage error gracefully
    }
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }
}
