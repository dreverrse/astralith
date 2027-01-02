import 'dart:io';

import 'package:flutter/material.dart';

import 'hybrid_cdn_cache.dart';

/// Standard ISO/IEC 7810 ID-1 physical bank card ratio (85.60mm / 53.98mm).
const double kPhysicalCardAspectRatio = 1.586;

enum CardSkinCategory {
  all('all', 'Semua', 'All'),
  ewallet('ewallet', 'E-Wallet', 'E-Wallet'),
  digital('digital', 'Bank Digital', 'Digital Bank'),
  debit('debit', 'Debit', 'Debit'),
  credit('credit', 'Kredit', 'Credit'),
  coBrand('cobrand', 'Co-Brand', 'Co-Brand'),
  global('global', 'Global & Crypto', 'Global & Crypto'),
  cash('cash', 'Tunai & Saku', 'Cash & Pockets');

  const CardSkinCategory(this.id, this.labelId, this.labelEn);
  final String id;
  final String labelId;
  final String labelEn;

  String label(bool isId) => isId ? labelId : labelEn;

  static CardSkinCategory fromId(String? raw) {
    for (final c in values) {
      if (c.id == raw) return c;
    }
    return CardSkinCategory.debit;
  }
}

/// Real physical bank card skin entry backed by Hybrid CDN
/// (top popular cards bundled offline in `assets/card_skins/` + full catalog on CDN).
class CardSkinEntry {
  const CardSkinEntry({
    required this.id,
    required this.name,
    required this.bank,
    required this.category,
    required this.cdnPath,
    required this.isDarkSurface,
    required this.fallbackColors,
    this.currency = 'IDR',
    this.bundledAsset,
    this.keywords = const <String>[],
  });

  final String id;
  final String name;
  final String bank;
  final CardSkinCategory category;
  final String currency;
  final String cdnPath;
  final String? bundledAsset;

  /// True when the card background is predominantly dark (white UI text looks crisp).
  final bool isDarkSurface;

  /// Gradient colors shown immediately as placeholder before a CDN skin finishes caching.
  final List<Color> fallbackColors;
  final List<String> keywords;

  bool get isBundled => bundledAsset != null;

  factory CardSkinEntry.fromJson(Map<String, dynamic> map) {
    final rawColors = map['fallbackColors'];
    final parsedColors = <Color>[];
    if (rawColors is List) {
      for (final item in rawColors) {
        if (item is int) {
          parsedColors.add(Color(item));
        } else if (item is String) {
          final cleaned = item.replaceFirst('#', '');
          final val = int.tryParse(
            cleaned.length == 6 ? 'FF$cleaned' : cleaned,
            radix: 16,
          );
          if (val != null) parsedColors.add(Color(val));
        }
      }
    }
    final rawKw = map['keywords'];
    final kw = <String>[];
    if (rawKw is List) {
      for (final k in rawKw) {
        if (k is String && k.trim().isNotEmpty) kw.add(k.trim().toLowerCase());
      }
    }
    return CardSkinEntry(
      id: (map['id'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      bank: (map['bank'] as String? ?? '').trim(),
      category: CardSkinCategory.fromId(map['category'] as String?),
      currency: (map['currency'] as String? ?? 'IDR').trim(),
      cdnPath: (map['cdnPath'] as String? ?? '').trim(),
      bundledAsset: map['bundledAsset'] as String?,
      isDarkSurface: map['isDarkSurface'] as bool? ?? true,
      fallbackColors: parsedColors.length >= 2
          ? parsedColors
          : const <Color>[Color(0xFF1F2430), Color(0xFF0E1118)],
      keywords: kw,
    );
  }
}

/// Hybrid CDN Card Skin Catalog:
/// - Ships with 35 curated, Gemini-cleaned official Indonesian bank card designs
///   (16 flagship designs bundled offline in `assets/card_skins/`, all 35 on CDN).
/// - Dynamically merges new cards from `cdn/catalog.json` so hundreds of additional
///   designs can be published anytime without updating the APK.
class CardSkinCatalogService {
  CardSkinCatalogService._();

  static const List<CardSkinEntry> seedEntries = <CardSkinEntry>[
    // ==================== E-WALLET POPULER (BUNDLED OFFLINE) ====================
    CardSkinEntry(
      id: 'gopay_classic',
      name: 'GoPay',
      bank: 'GoPay',
      category: CardSkinCategory.ewallet,
      cdnPath: 'cards_hd_v2/gopay_classic.webp',
      bundledAsset: 'assets/card_skins/gopay_classic.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF00AED6), Color(0xFF00739E)],
      keywords: <String>['gopay', 'gojek', 'ewallet', 'dompet digital', 'qris'],
    ),
    CardSkinEntry(
      id: 'ovo_classic',
      name: 'OVO',
      bank: 'OVO',
      category: CardSkinCategory.ewallet,
      cdnPath: 'cards_hd_v2/ovo_classic.webp',
      bundledAsset: 'assets/card_skins/ovo_classic.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF6E44D9), Color(0xFF3B1E8A)],
      keywords: <String>['ovo', 'ewallet', 'dompet digital', 'qris'],
    ),
    CardSkinEntry(
      id: 'dana_classic',
      name: 'DANA',
      bank: 'DANA',
      category: CardSkinCategory.ewallet,
      cdnPath: 'cards_hd_v2/dana_classic.webp',
      bundledAsset: 'assets/card_skins/dana_classic.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1EA1FF), Color(0xFF0A67C2)],
      keywords: <String>['dana', 'ewallet', 'dompet digital', 'qris'],
    ),
    CardSkinEntry(
      id: 'shopeepay_classic',
      name: 'ShopeePay',
      bank: 'ShopeePay',
      category: CardSkinCategory.ewallet,
      cdnPath: 'cards_hd_v2/shopeepay_classic.webp',
      bundledAsset: 'assets/card_skins/shopeepay_classic.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFFFF6536), Color(0xFFD93214)],
      keywords: <String>['shopeepay', 'shopee', 'spay', 'ewallet', 'qris'],
    ),

    // ==================== BCA ====================
    CardSkinEntry(
      id: 'bca_paspor_blue_gpn',
      name: 'BCA Paspor Blue GPN',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_paspor_blue_gpn.webp',
      bundledAsset: 'assets/card_skins/bca_paspor_blue_gpn.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF0B7CC0), Color(0xFF064A86)],
      keywords: <String>['bca', 'paspor', 'blue', 'biru', 'debit', 'gpn', 'tahapan'],
    ),
    CardSkinEntry(
      id: 'bca_paspor_gold_gpn',
      name: 'BCA Paspor Gold GPN',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_paspor_gold_gpn.webp',
      bundledAsset: 'assets/card_skins/bca_paspor_gold_gpn.webp',
      isDarkSurface: false,
      fallbackColors: <Color>[Color(0xFFD7B256), Color(0xFFA68129)],
      keywords: <String>['bca', 'paspor', 'gold', 'emas', 'debit', 'gpn'],
    ),
    CardSkinEntry(
      id: 'bca_paspor_platinum_gpn',
      name: 'BCA Paspor Platinum GPN',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_paspor_platinum_gpn.webp',
      bundledAsset: 'assets/card_skins/bca_paspor_platinum_gpn.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF343840), Color(0xFF14161A)],
      keywords: <String>['bca', 'paspor', 'platinum', 'debit', 'gpn', 'hitam'],
    ),
    CardSkinEntry(
      id: 'bca_debit_mc_blue',
      name: 'BCA Paspor Blue Mastercard',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_debit_mc_blue.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1CA2E8), Color(0xFF0A6FB8)],
      keywords: <String>['bca', 'paspor', 'blue', 'mastercard', 'debit'],
    ),
    CardSkinEntry(
      id: 'bca_xpresi_blue',
      name: 'BCA Tahapan Xpresi Blue',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_xpresi_blue.webp',
      bundledAsset: 'assets/card_skins/bca_xpresi_blue.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF2855C8), Color(0xFF1A3A96)],
      keywords: <String>['bca', 'xpresi', 'tahapan', 'blue', 'debit', 'mastercard'],
    ),
    CardSkinEntry(
      id: 'bca_xpresi_green',
      name: 'BCA Tahapan Xpresi Green',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_xpresi_green.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF2CA89D), Color(0xFF197A73)],
      keywords: <String>['bca', 'xpresi', 'green', 'hijau', 'debit'],
    ),
    CardSkinEntry(
      id: 'bca_xpresi_grafis',
      name: 'BCA Tahapan Xpresi Grafis',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_xpresi_grafis.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1B3A8A), Color(0xFF102259)],
      keywords: <String>['bca', 'xpresi', 'grafis', 'debit'],
    ),
    CardSkinEntry(
      id: 'bca_xpresi_sapphire',
      name: 'BCA Tahapan Xpresi Sapphire',
      bank: 'BCA',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/bca_xpresi_sapphire.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF002D9C), Color(0xFF00195C)],
      keywords: <String>['bca', 'xpresi', 'sapphire', 'biru', 'debit'],
    ),
    CardSkinEntry(
      id: 'bca_visa_black',
      name: 'BCA Black Visa Signature',
      bank: 'BCA',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bca_visa_black.webp',
      bundledAsset: 'assets/card_skins/bca_visa_black.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF2A2C30), Color(0xFF0B0C0E)],
      keywords: <String>['bca', 'black', 'visa', 'signature', 'kredit', 'credit'],
    ),
    CardSkinEntry(
      id: 'bca_mc_black',
      name: 'BCA Mastercard Black',
      bank: 'BCA',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bca_mc_black.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF2B2D32), Color(0xFF0D0E10)],
      keywords: <String>['bca', 'black', 'mastercard', 'titanium', 'kredit'],
    ),
    CardSkinEntry(
      id: 'bca_everyday',
      name: 'BCA Everyday Card',
      bank: 'BCA',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bca_everyday.webp',
      bundledAsset: 'assets/card_skins/bca_everyday.webp',
      isDarkSurface: false,
      fallbackColors: <Color>[Color(0xFFE6E9EE), Color(0xFFC5CCD6)],
      keywords: <String>['bca', 'everyday', 'silver', 'kredit', 'card'],
    ),
    CardSkinEntry(
      id: 'bca_amex',
      name: 'BCA AMEX Platinum',
      bank: 'BCA',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bca_amex.webp',
      bundledAsset: 'assets/card_skins/bca_amex.webp',
      isDarkSurface: false,
      fallbackColors: <Color>[Color(0xFFDDE1E6), Color(0xFFB5BCC6)],
      keywords: <String>['bca', 'amex', 'american express', 'platinum', 'kredit'],
    ),
    CardSkinEntry(
      id: 'bca_blibli_tiket',
      name: 'BCA Blibli Tiket Mastercard',
      bank: 'BCA',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/bca_blibli_tiket.webp',
      bundledAsset: 'assets/card_skins/bca_blibli_tiket.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF0048A8), Color(0xFF00246B)],
      keywords: <String>['bca', 'blibli', 'tiket', 'mastercard', 'cobrand'],
    ),
    CardSkinEntry(
      id: 'bca_kki',
      name: 'BCA KKI',
      bank: 'BCA',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bca_kki.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF003B9E), Color(0xFF001B54)],
      keywords: <String>['bca', 'kki', 'kartu kredit indonesia', 'biru'],
    ),
    CardSkinEntry(
      id: 'bca_sq_infinite',
      name: 'BCA KrisFlyer Visa Infinite',
      bank: 'BCA',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/bca_sq_infinite.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1F2326), Color(0xFF0E1012)],
      keywords: <String>['bca', 'sq', 'krisflyer', 'singapore airlines', 'infinite', 'visa'],
    ),

    // ==================== MANDIRI ====================
    CardSkinEntry(
      id: 'mandiri_visa_gold',
      name: 'Mandiri Debit Visa Gold',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_visa_gold.webp',
      bundledAsset: 'assets/card_skins/mandiri_visa_gold.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF7D6122), Color(0xFF3A2B0D)],
      keywords: <String>['mandiri', 'debit', 'visa', 'gold', 'emas'],
    ),
    CardSkinEntry(
      id: 'mandiri_visa_platinum',
      name: 'Mandiri Debit Visa Platinum',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_visa_platinum.webp',
      bundledAsset: 'assets/card_skins/mandiri_visa_platinum.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF5D6268), Color(0xFF2B2E33)],
      keywords: <String>['mandiri', 'debit', 'visa', 'platinum'],
    ),
    CardSkinEntry(
      id: 'mandiri_gpn_silver',
      name: 'Mandiri Debit GPN Silver',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_gpn_silver.webp',
      bundledAsset: 'assets/card_skins/mandiri_gpn_silver.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF6B7076), Color(0xFF36393F)],
      keywords: <String>['mandiri', 'debit', 'gpn', 'silver', 'jaipong'],
    ),
    CardSkinEntry(
      id: 'mandiri_gpn_gold',
      name: 'Mandiri Debit GPN Gold',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_gpn_gold.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF74581F), Color(0xFF2B1F09)],
      keywords: <String>['mandiri', 'debit', 'gpn', 'gold'],
    ),
    CardSkinEntry(
      id: 'mandiri_gpn_platinum',
      name: 'Mandiri Debit GPN Platinum',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_gpn_platinum.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF2E2A2B), Color(0xFF100E0F)],
      keywords: <String>['mandiri', 'debit', 'gpn', 'platinum', 'saman'],
    ),
    CardSkinEntry(
      id: 'mandiri_virtual',
      name: 'Mandiri Debit Virtual',
      bank: 'Mandiri',
      category: CardSkinCategory.debit,
      cdnPath: 'cards_hd_v2/mandiri_virtual.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF6F747A), Color(0xFF3E4147)],
      keywords: <String>['mandiri', 'virtual', 'debit', 'livin', 'visa'],
    ),
    CardSkinEntry(
      id: 'mandiri_livin_everyday',
      name: "Mandiri Livin' Everyday",
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_livin_everyday.webp',
      bundledAsset: 'assets/card_skins/mandiri_livin_everyday.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1A2218), Color(0xFF0A0D0A)],
      keywords: <String>['mandiri', 'livin', 'everyday', 'kredit', 'mastercard'],
    ),
    CardSkinEntry(
      id: 'mandiri_visa_signature',
      name: 'Mandiri Visa Signature',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_visa_signature.webp',
      bundledAsset: 'assets/card_skins/mandiri_visa_signature.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF47423B), Color(0xFF1B1916)],
      keywords: <String>['mandiri', 'visa', 'signature', 'kredit'],
    ),
    CardSkinEntry(
      id: 'mandiri_visa_platinum_cc',
      name: 'Mandiri Visa Platinum',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_visa_platinum_cc.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF4B4D4B), Color(0xFF1D1E1D)],
      keywords: <String>['mandiri', 'visa', 'platinum', 'kredit'],
    ),
    CardSkinEntry(
      id: 'mandiri_visa_infinite',
      name: 'Mandiri Visa Infinite',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_visa_infinite.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF3E3524), Color(0xFF15120C)],
      keywords: <String>['mandiri', 'visa', 'infinite', 'kredit'],
    ),
    CardSkinEntry(
      id: 'mandiri_prioritas',
      name: 'Mandiri Prioritas Mastercard',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_prioritas.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF3D3F42), Color(0xFF17181A)],
      keywords: <String>['mandiri', 'prioritas', 'mastercard', 'kredit'],
    ),
    CardSkinEntry(
      id: 'mandiri_metal',
      name: 'Mandiri Private World Elite',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_metal.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1F2124), Color(0xFF090A0B)],
      keywords: <String>['mandiri', 'private', 'metal', 'world elite', 'wayang'],
    ),
    CardSkinEntry(
      id: 'mandiri_skyz',
      name: 'Mandiri Skyz Titanium',
      bank: 'Mandiri',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/mandiri_skyz.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF8C3B19), Color(0xFF3D1708)],
      keywords: <String>['mandiri', 'skyz', 'titanium', 'travel', 'mastercard'],
    ),
    CardSkinEntry(
      id: 'mandiri_shopee',
      name: 'Mandiri Shopee Platinum',
      bank: 'Mandiri',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/mandiri_shopee.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFFE0522D), Color(0xFF7B2638)],
      keywords: <String>['mandiri', 'shopee', 'visa', 'platinum', 'cobrand'],
    ),
    CardSkinEntry(
      id: 'mandiri_marriott',
      name: 'Mandiri Marriott Bonvoy',
      bank: 'Mandiri',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/mandiri_marriott.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF0C2D5E), Color(0xFF061634)],
      keywords: <String>['mandiri', 'marriott', 'bonvoy', 'hotel', 'travel'],
    ),

    // ==================== BNI ====================
    CardSkinEntry(
      id: 'bni_mc_gold',
      name: 'BNI Mastercard Gold',
      bank: 'BNI',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/bni_mc_gold.webp',
      bundledAsset: 'assets/card_skins/bni_mc_gold.webp',
      isDarkSurface: false,
      fallbackColors: <Color>[Color(0xFFD9A91D), Color(0xFFA67C0E)],
      keywords: <String>['bni', 'gold', 'mastercard', 'kredit', 'taplus'],
    ),
    CardSkinEntry(
      id: 'bni_garuda_signature',
      name: 'Garuda BNI Visa Signature',
      bank: 'BNI',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/bni_garuda_signature.webp',
      bundledAsset: 'assets/card_skins/bni_garuda_signature.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF563B1E), Color(0xFF1F1308)],
      keywords: <String>['bni', 'garuda', 'visa', 'signature', 'travel', 'cobrand'],
    ),
    CardSkinEntry(
      id: 'bni_mapclub',
      name: 'BNI MAPCLUB Visa Platinum',
      bank: 'BNI',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/bni_mapclub.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFFB51B28), Color(0xFF7D0F19)],
      keywords: <String>['bni', 'mapclub', 'visa', 'platinum', 'cobrand'],
    ),

    // ==================== OCBC ====================
    CardSkinEntry(
      id: 'ocbc_1st',
      name: 'OCBC 1st Mastercard',
      bank: 'OCBC',
      category: CardSkinCategory.credit,
      cdnPath: 'cards_hd_v2/ocbc_1st.webp',
      bundledAsset: 'assets/card_skins/ocbc_1st.webp',
      isDarkSurface: false,
      fallbackColors: <Color>[Color(0xFFDADEE3), Color(0xFFB5BCC4)],
      keywords: <String>['ocbc', 'nisp', '1st', 'mastercard', 'kredit'],
    ),
    CardSkinEntry(
      id: 'ocbc_starwars',
      name: 'OCBC Star Wars Platinum',
      bank: 'OCBC',
      category: CardSkinCategory.coBrand,
      cdnPath: 'cards_hd_v2/ocbc_starwars.webp',
      isDarkSurface: true,
      fallbackColors: <Color>[Color(0xFF1B1C20), Color(0xFF0A0A0D)],
      keywords: <String>['ocbc', 'star wars', 'darth vader', 'platinum', 'cobrand'],
    ),
  ];

  static final List<CardSkinEntry> _entries =
      List<CardSkinEntry>.from(seedEntries);
  static final Map<String, CardSkinEntry> _byId = <String, CardSkinEntry>{
    for (final e in seedEntries) e.id: e,
  };
  static bool _manifestSynced = false;

  static List<CardSkinEntry> get all => List<CardSkinEntry>.unmodifiable(_entries);

  static CardSkinEntry? byId(String? id) {
    if (id == null || id.trim().isEmpty) return null;
    return _byId[id.trim()];
  }

  /// Syncs remote `catalog.json` from the Hybrid CDN so newly published cards
  /// appear automatically without requiring an app update.
  static Future<bool> refreshFromCdn({bool force = false}) async {
    if (_manifestSynced && !force) return false;
    final json = await HybridCdnCache.fetchJsonManifest('catalog.json');
    if (json == null) return false;
    final rawCards = json['cards'];
    if (rawCards is! List) return false;

    var added = false;
    for (final item in rawCards) {
      if (item is! Map<String, dynamic>) continue;
      final parsed = CardSkinEntry.fromJson(item);
      if (parsed.id.isEmpty || parsed.cdnPath.isEmpty) continue;
      if (!_byId.containsKey(parsed.id)) {
        _byId[parsed.id] = parsed;
        _entries.add(parsed);
        added = true;
      }
    }
    _manifestSynced = true;
    return added;
  }

  /// Resolves a non-bundled CDN skin file on disk (returns null for bundled
  /// assets, which are loaded synchronously via `AssetImage`).
  static Future<File?> resolveSkinFile(CardSkinEntry entry) {
    if (entry.isBundled) return Future<File?>.value(null);
    return HybridCdnCache.resolveCdnAsset(entry.cdnPath);
  }

  /// Filters catalog by category and search query, floating bank-matched
  /// recommendations to the top when [preferredCardLabel] is given.
  static List<CardSkinEntry> search({
    String query = '',
    CardSkinCategory category = CardSkinCategory.all,
    String? preferredCardLabel,
  }) {
    final q = query.trim().toLowerCase();
    final filtered = _entries.where((entry) {
      if (category != CardSkinCategory.all && entry.category != category) {
        return false;
      }
      if (q.isEmpty) return true;
      if (entry.name.toLowerCase().contains(q)) return true;
      if (entry.bank.toLowerCase().contains(q)) return true;
      return entry.keywords.any((k) => k.contains(q));
    }).toList();

    final pref = preferredCardLabel?.trim().toLowerCase() ?? '';
    if (pref.isNotEmpty && q.isEmpty) {
      filtered.sort((a, b) {
        final aHit = _matchesPreferred(a, pref) ? 0 : 1;
        final bHit = _matchesPreferred(b, pref) ? 0 : 1;
        if (aHit != bHit) return aHit.compareTo(bHit);
        return 0;
      });
    }
    return filtered;
  }

  static bool _matchesPreferred(CardSkinEntry entry, String lowerLabel) {
    final bank = entry.bank.toLowerCase();
    if (lowerLabel.contains(bank)) return true;
    for (final kw in entry.keywords) {
      if (kw.length >= 3 && lowerLabel.contains(kw)) return true;
    }
    return false;
  }
}
