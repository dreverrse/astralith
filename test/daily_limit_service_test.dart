import 'package:astralith/services/daily_limit_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DailyLimitConfig', () {
    test('inactive by default or when amount <= 0', () {
      const def = DailyLimitConfig();
      expect(def.isActive, isFalse);
      expect(def.amountInCurrency('IDR'), 0.0);

      const zeroEnabled = DailyLimitConfig(enabled: true, amount: 0);
      expect(zeroEnabled.isActive, isFalse);
    });

    test('serializes and converts currency cleanly', () {
      const cfg = DailyLimitConfig(
        enabled: true,
        amount: 162000,
        currency: 'IDR',
      );
      expect(cfg.isActive, isTrue);

      final roundTrip = DailyLimitConfig.fromJson(cfg.toJson());
      expect(roundTrip.enabled, isTrue);
      expect(roundTrip.amount, 162000);
      expect(roundTrip.currency, 'IDR');

      expect(roundTrip.amountInCurrency('IDR'), 162000);
      expect(roundTrip.amountInCurrency('USD'), greaterThan(0));
    });
  });

  group('DailyLimitStatus', () {
    test('computes safe remaining state below 80%', () {
      const status = DailyLimitStatus(
        isActive: true,
        limitDisplay: 100000,
        spentToday: 40000,
      );
      expect(status.remaining, 60000);
      expect(status.overage, 0);
      expect(status.ratio, closeTo(0.4, 0.0001));
      expect(status.isWarning, isFalse);
      expect(status.isExceeded, isFalse);
    });

    test('triggers warning between 80% and 100%', () {
      const status = DailyLimitStatus(
        isActive: true,
        limitDisplay: 100000,
        spentToday: 85000,
      );
      expect(status.remaining, 15000);
      expect(status.overage, 0);
      expect(status.isWarning, isTrue);
      expect(status.isExceeded, isFalse);
    });

    test('triggers exceeded and computes overage above 100%', () {
      const status = DailyLimitStatus(
        isActive: true,
        limitDisplay: 100000,
        spentToday: 135000,
      );
      expect(status.remaining, 0);
      expect(status.overage, 35000);
      expect(status.ratio, closeTo(1.35, 0.0001));
      expect(status.isWarning, isFalse);
      expect(status.isExceeded, isTrue);
    });
  });
}
