import 'package:astralith/data/models/recurring_bill.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RecurringBill (PRD Phase 3)', () {
    const sampleBill = RecurringBill(
      id: 'bill-test-1',
      title: 'Spotify Duo',
      amount: 14.99,
      currency: 'USD',
      cardId: 'card-blue-9031',
      dueDayOfMonth: 12,
      category: 'Subscriptions',
      frequency: RecurringFrequency.monthly,
      isActive: true,
      autoPost: true,
    );

    test('triggers auto-post only on or after due day when unpaid', () {
      expect(sampleBill.isDueForAutoPost(DateTime(2026, 12, 11)), isFalse);
      expect(sampleBill.isDueForAutoPost(DateTime(2026, 12, 12)), isTrue);
      expect(sampleBill.isDueForAutoPost(DateTime(2026, 12, 20)), isTrue);
    });

    test('prevents duplicate posting in the same billing month', () {
      final paid = sampleBill.copyWith(lastPostedMonth: '2026-12');
      expect(paid.isPaidForDate(DateTime(2026, 12, 15)), isTrue);
      expect(paid.isDueForAutoPost(DateTime(2026, 12, 15)), isFalse);
      // Next month should trigger again
      expect(paid.isPaidForDate(DateTime(2027, 1, 12)), isFalse);
      expect(paid.isDueForAutoPost(DateTime(2027, 1, 12)), isTrue);
    });

    test('calculates remaining days until next due date accurately', () {
      expect(sampleBill.daysUntilDue(DateTime(2026, 12, 5)), 7);
      expect(sampleBill.daysUntilDue(DateTime(2026, 12, 12)), 0);
      // After due day, rolls over to next month (Jan 12 = 28 days from Dec 15)
      expect(sampleBill.daysUntilDue(DateTime(2026, 12, 15)), 28);
    });

    test('round-trips map serialization cleanly', () {
      final map = sampleBill.copyWith(lastPostedMonth: '2026-12').toMap();
      final restored = RecurringBill.fromMap(map);
      expect(restored.id, sampleBill.id);
      expect(restored.frequency, RecurringFrequency.monthly);
      expect(restored.autoPost, isTrue);
      expect(restored.lastPostedMonth, '2026-12');
    });
  });
}
