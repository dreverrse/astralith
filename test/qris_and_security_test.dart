import 'package:astralith/services/qr_vault_service.dart';
import 'package:astralith/services/security_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QrisDynamicConverter', () {
    const sampleStatic =
        '00020101021126570011ID.DANA.WWW011893600915300000000102090000000010303UMI51440014ID.CO.QRIS.WWW0215ID10200000000010303UMI5204549953033605802ID5914ASTRALITH LABS6007JAKARTA6105121906304ABCD';

    test('computes standard CRC-16/CCITT-FALSE', () {
      expect(QrisDynamicConverter.crc16Ccitt('123456789'), '29B1');
    });

    test('converts static QRIS to dynamic with exact Tag 54 amount & valid CRC', () {
      final dyn = QrisDynamicConverter.toDynamicQris(
        staticPayload: sampleStatic,
        amountIdr: 150000,
      );
      expect(dyn.contains('010212'), isTrue);
      expect(dyn.contains('5406150000'), isTrue);
      final bodyWithoutCrc = dyn.substring(0, dyn.length - 4);
      final actualCrc = dyn.substring(dyn.length - 4);
      expect(actualCrc, QrisDynamicConverter.crc16Ccitt(bodyWithoutCrc));
    });

    test('extracts merchant name and city cleanly', () {
      final info = QrisDynamicConverter.extractMerchantInfo(sampleStatic);
      expect(info.merchantName, 'ASTRALITH LABS');
      expect(info.city, 'JAKARTA');
    });
  });

  group('SecurityService hardened PIN hashing', () {
    test('produces v2 stretched HMAC hash and verifies accurately', () {
      final sec = SecurityService();
      final hash = sec.hashPin('258096');
      expect(hash.startsWith('v2:'), isTrue);
      expect(sec.verifyPin('258096', hash), isTrue);
      expect(sec.verifyPin('000000', hash), isFalse);
    });
  });
}
