import 'package:astralith/core/theme/astralith_colors.dart';
import 'package:astralith/data/models/recipient.dart';
import 'package:astralith/services/phone_contacts_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PhoneContactsService', () {
    test('normalizes +62 and 08 phone numbers to identical tail', () {
      expect(
        PhoneContactsService.normalizePhoneTail('+62 812-3456-7890'),
        PhoneContactsService.normalizePhoneTail('0812 3456 7890'),
      );
    });

    test('parses PhoneContact cleanly and extracts lastFour digits', () {
      final contact = PhoneContact.fromMap({
        'name': 'Budi Santoso',
        'phone': '+62 812-9876-5432',
        'lastFour': '',
      });
      expect(contact.name, 'Budi Santoso');
      expect(contact.lastFour, '5432');
    });

    test('detects already-synced recipients without duplicating contacts', () {
      final existing = [
        Recipient(
          id: 'r1',
          userId: 'u1',
          name: 'Budi Santoso',
          handle: '0812 9876 5432',
          bankName: 'Kontak HP',
          accountLastFour: '5432',
          colorTheme: CardColorTheme.blue,
          isFrequent: false,
          isOwnAccount: false,
        ),
      ];

      final sameWithPlus62 = PhoneContact.fromMap({
        'name': 'Budi',
        'phone': '+62 812-9876-5432',
        'lastFour': '5432',
      });
      final brandNew = PhoneContact.fromMap({
        'name': 'Siti Rahma',
        'phone': '0856-1122-3344',
        'lastFour': '3344',
      });

      expect(
        PhoneContactsService.isAlreadySynced(sameWithPlus62, existing),
        isTrue,
      );
      expect(
        PhoneContactsService.isAlreadySynced(brandNew, existing),
        isFalse,
      );
    });
  });
}
