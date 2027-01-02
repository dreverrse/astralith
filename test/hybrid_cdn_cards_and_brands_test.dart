import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/core/widgets/merchant_avatar.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/features/cards/widgets/physical_wallet_card.dart';
import 'package:astralith/services/brand_logo_service.dart';
import 'package:astralith/services/card_design_service.dart';
import 'package:astralith/services/card_skin_catalog_service.dart';
import 'package:astralith/services/hybrid_cdn_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Hybrid CDN Card Skins', () {
    test('CardVisualStyle persists skinId and supports clearSkin cleanly', () {
      const style = CardVisualStyle(skinId: 'bca_visa_black');
      expect(style.hasSkin, isTrue);

      final json = style.toJson();
      expect(json['skinId'], 'bca_visa_black');

      final restored = CardVisualStyle.fromJson(json);
      expect(restored.skinId, 'bca_visa_black');

      final cleared = restored.copyWith(clearSkin: true);
      expect(cleared.hasSkin, isFalse);
      expect(cleared.skinId, isNull);
    });

    test('CardVisualStyle remains backwards-compatible with legacy JSON', () {
      final legacy = CardVisualStyle.fromJson(const <String, dynamic>{
        'finish': 'carbon',
        'paletteId': 'obsidian_black',
        'chipStyle': 'gold',
        'networkBadge': 'visa',
        'customTag': 'MAIN',
      });
      expect(legacy.hasSkin, isFalse);
      expect(legacy.finish, CardFinish.carbon);
    });

    test('CardSkinCatalogService ships bundled bank & e-wallet cards + categories', () {
      expect(CardSkinCatalogService.all.length, greaterThanOrEqualTo(39));
      expect(kPhysicalCardAspectRatio, closeTo(1.586, 0.001));

      final gopay = CardSkinCatalogService.byId('gopay_classic');
      expect(gopay, isNotNull);
      expect(gopay!.category, CardSkinCategory.ewallet);
      expect(gopay.isBundled, isTrue);

      expect(CardSkinCategory.fromId('ewallet'), CardSkinCategory.ewallet);
      expect(CardSkinCategory.fromId('digital'), CardSkinCategory.digital);
      expect(CardSkinCategory.fromId('global'), CardSkinCategory.global);
      expect(CardSkinCategory.fromId('cash'), CardSkinCategory.cash);

      final bcaBlack = CardSkinCatalogService.byId('bca_visa_black');
      expect(bcaBlack, isNotNull);
      expect(bcaBlack!.bank, 'BCA');
      expect(bcaBlack.isBundled, isTrue);

      final mandiriMetal = CardSkinCatalogService.byId('mandiri_metal');
      expect(mandiriMetal, isNotNull);
      expect(mandiriMetal!.bank, 'Mandiri');
      expect(mandiriMetal.isBundled, isFalse);

      final bcaMatches = CardSkinCatalogService.search(query: 'bca');
      expect(bcaMatches.length, greaterThanOrEqualTo(10));

      final recommended = CardSkinCatalogService.search(
        preferredCardLabel: 'Mandiri Tabungan',
      );
      expect(recommended.first.bank, 'Mandiri');
    });

    test('HybridCdnCache builds jsDelivr primary and GitHub raw fallback URLs', () {
      final urls = HybridCdnCache.buildCdnUrls('cards/bca_visa_black.webp');
      expect(urls.length, 2);
      expect(urls[0], contains('cdn.jsdelivr.net'));
      expect(urls[0], endsWith('/cards/bca_visa_black.webp'));
      expect(urls[1], contains('raw.githubusercontent.com'));
      expect(urls[1], endsWith('/cards/bca_visa_black.webp'));
    });
  });

  group('Hybrid CDN Brand Logo Resolver', () {
    test('matches streaming, apps, coffee, food, retail, and utility brands', () {
      expect(BrandLogoService.match('Netflix Monthly')?.id, 'netflix');
      expect(BrandLogoService.match('YouTube Premium')?.id, 'youtube');
      expect(BrandLogoService.match('Tomorrow Coffee SCBD')?.id, 'tomorrow_coffee');
      expect(BrandLogoService.match('TOMORO COFFEE')?.id, 'tomorrow_coffee');
      expect(BrandLogoService.match('Kopi Kenangan')?.id, 'kopi_kenangan');
      expect(BrandLogoService.match('Fore Coffee')?.id, 'fore_coffee');
      expect(BrandLogoService.match('Mixue Ice Cream')?.id, 'mixue');
      expect(BrandLogoService.match('McDonalds Drive Thru')?.id, 'mcdonalds');
      expect(BrandLogoService.match('Indomaret Point')?.id, 'indomaret');
      expect(BrandLogoService.match('Cinema XXI PIM')?.id, 'cinema_xxi');
      expect(BrandLogoService.match('Token Listrik PLN')?.id, 'pln');
      expect(BrandLogoService.match('MyPertamina')?.id, 'pertamina');
      expect(BrandLogoService.match('ChatGPT Plus')?.id, 'openai');
      expect(BrandLogoService.match('Steam Wallet')?.id, 'steam');
      expect(BrandLogoService.match('Spotify Duo')?.id, 'spotify');
    });

    test('returns null cleanly for non-brand local merchants', () {
      expect(BrandLogoService.match('Warteg Bu Tini'), isNull);
      expect(BrandLogoService.match('Parkir Pasar'), isNull);
      expect(BrandLogoService.match(''), isNull);
    });
  });

  group('Widget Rendering with Real Card Skin & Brand Logo', () {
    testWidgets('PhysicalWalletCard renders real skin overlay with wallet label & balance',
        (tester) async {
      final card = WalletCard(
        id: 'card_1',
        userId: 'u1',
        label: 'BCA Utama',
        lastFour: '8821',
        colorTheme: CardColorTheme.blue,
        balance: 2500000,
        currency: 'IDR',
        isFrozen: false,
        isActive: true,
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                child: PhysicalWalletCard(
                  card: card,
                  style: const CardVisualStyle(skinId: 'bca_visa_black'),
                  holderName: 'ASTRALITH USER',
                  displayCurrency: 'IDR',
                  languageCode: 'id',
                  enableShimmer: false,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('BCA Utama'), findsOneWidget);
      expect(find.text('SALDO'), findsOneWidget);
    });

    testWidgets('MerchantAvatar renders cleanly for branded & unbranded merchants',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                MerchantAvatar(name: 'Tomorrow Coffee'),
                MerchantAvatar(name: 'Netflix'),
                MerchantAvatar(name: 'Warteg Bu Tini'),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(MerchantAvatar), findsNWidgets(3));
    });
  });
}
