import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/core/utils/wallet_brand_registry.dart';
import 'package:astralith/data/models/wallet_card.dart';
import 'package:astralith/services/card_design_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final bcaCard = WalletCard(
    id: 'c_bca',
    userId: 'u1',
    label: 'BCA',
    lastFour: '4821',
    colorTheme: CardColorTheme.blue,
    balance: 500,
    currency: 'USD',
    isFrozen: false,
    isActive: true,
    createdAt: DateTime(2026, 1, 1),
  );

  group('CardVisualStyle', () {
    test('round-trips JSON serialization cleanly', () {
      const style = CardVisualStyle(
        finish: CardFinish.carbon,
        paletteId: 'obsidian_black',
        chipStyle: CardChipStyle.silver,
        networkBadge: CardNetworkBadge.mastercard,
        customTag: 'BLACK',
      );
      final restored = CardVisualStyle.fromJson(style.toJson());
      expect(restored.finish, CardFinish.carbon);
      expect(restored.paletteId, 'obsidian_black');
      expect(restored.chipStyle, CardChipStyle.silver);
      expect(restored.networkBadge, CardNetworkBadge.mastercard);
      expect(restored.customTag, 'BLACK');
    });

    test('resolves official brand colors when paletteId is auto', () {
      const style = CardVisualStyle();
      final brand = WalletBrandRegistry.match('BCA');
      expect(brand, isNotNull);
      final (grad, fg) = style.resolveColors(card: bcaCard, brand: brand);
      expect(grad, brand!.gradient);
      expect(fg, brand.foreground);
      expect(style.resolveEffectiveNetwork(brand), CardNetworkBadge.gpn);
    });

    test('overrides colors when custom luxury palette is selected', () {
      const style = CardVisualStyle(paletteId: 'champagne_gold');
      final brand = WalletBrandRegistry.match('BCA');
      final (grad, fg) = style.resolveColors(card: bcaCard, brand: brand);
      final gold = CardPalettePreset.byId('champagne_gold')!;
      expect(grad, gold.gradient);
      expect(fg, gold.foreground);
    });

    test('supports new abstract, topographic, and aurora card finishes', () {
      for (final finish in [
        CardFinish.abstractWaves,
        CardFinish.topographic,
        CardFinish.auroraMesh,
      ]) {
        final style = CardVisualStyle(finish: finish);
        final restored = CardVisualStyle.fromJson(style.toJson());
        expect(restored.finish, finish);
      }
      final gopay = WalletBrandRegistry.match('GoPay');
      final bca = WalletBrandRegistry.match('BCA');
      expect(
        const CardVisualStyle().resolveEffectiveFinish(gopay),
        CardFinish.abstractWaves,
      );
      expect(
        const CardVisualStyle().resolveEffectiveFinish(bca),
        CardFinish.topographic,
      );
    });
  });
}
