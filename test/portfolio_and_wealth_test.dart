import 'package:astralith/data/models/manual_asset.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ManualAsset model & profit/loss math', () {
    test('serializes and computes profit/loss accurately', () {
      final asset = ManualAsset(
        id: 'prop_1',
        name: 'Rumah BSD',
        category: ManualAssetCategory.property,
        currentValueIdr: 1150000000,
        costBasisIdr: 1000000000,
        updatedAt: DateTime(2026, 12, 30),
        note: 'SHM',
      );
      expect(asset.profitLossIdr, 150000000);
      expect(asset.profitLossPercent, closeTo(15.0, 0.01));

      final restored = ManualAsset.fromMap(asset.toMap());
      expect(restored.id, 'prop_1');
      expect(restored.name, 'Rumah BSD');
      expect(restored.category, ManualAssetCategory.property);
      expect(restored.currentValueIdr, 1150000000);
      expect(restored.costBasisIdr, 1000000000);
      expect(restored.note, 'SHM');
    });
  });
}
