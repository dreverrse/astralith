import 'package:astralith/services/qr_vault_service.dart';
import 'package:astralith/services/security_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QrisDynamicConverter', () {
    const sampleStaticRaw =
        '00020101021126570011ID.DANA.WWW011893600915300000000102090000000010303UMI51440014ID.CO.QRIS.WWW0215ID10200000000010303UMI5204549953033605802ID5914ASTRALITH LABS6007JAKARTA6105121906304ABCD';

    test('computes standard CRC-16/CCITT-FALSE', () {
      expect(QrisDynamicConverter.crc16Ccitt('123456789'), '29B1');
    });

    test('converts static QRIS to dynamic with exact Tag 54 amount & valid CRC', () {
      final dyn = QrisDynamicConverter.toDynamicQris(
        staticPayload: sampleStaticRaw,
        amountIdr: 150000,
      );
      expect(dyn.contains('010212'), isTrue);
      expect(dyn.contains('5406150000'), isTrue);
      final bodyWithoutCrc = dyn.substring(0, dyn.length - 4);
      final actualCrc = dyn.substring(dyn.length - 4);
      expect(actualCrc, QrisDynamicConverter.crc16Ccitt(bodyWithoutCrc));
      expect(QrisDynamicConverter.validateQris(dyn).valid, isTrue);
    });

    test('supports fixed and percentage service fees (Tags 55/56/57)', () {
      final withFixed = QrisDynamicConverter.toDynamicQris(
        staticPayload: sampleStaticRaw,
        amountIdr: 50000,
        feeType: QrisFeeType.fixed,
        feeValue: 1500,
      );
      expect(withFixed.contains('540550000'), isTrue);
      expect(withFixed.contains('550202'), isTrue);
      expect(withFixed.contains('56041500'), isTrue);
      expect(QrisDynamicConverter.validateQris(withFixed).valid, isTrue);

      final parsedFixed = QrisDynamicConverter.parseQrisInfo(withFixed);
      expect(parsedFixed.isDynamic, isTrue);
      expect(parsedFixed.originalAmount, 50000);
      expect(parsedFixed.feeType, QrisFeeType.fixed);
      expect(parsedFixed.feeValue, 1500);

      final withPct = QrisDynamicConverter.toDynamicQris(
        staticPayload: sampleStaticRaw,
        amountIdr: 75000,
        feeType: QrisFeeType.percentage,
        feeValue: 2.5,
      );
      expect(withPct.contains('550203'), isTrue);
      expect(withPct.contains('57032.5'), isTrue);
      expect(QrisDynamicConverter.validateQris(withPct).valid, isTrue);

      final parsedPct = QrisDynamicConverter.parseQrisInfo(withPct);
      expect(parsedPct.feeType, QrisFeeType.percentage);
      expect(parsedPct.feeValue, 2.5);
    });

    test('converts dynamic QRIS cleanly back to valid static QRIS', () {
      final dyn = QrisDynamicConverter.toDynamicQris(
        staticPayload: sampleStaticRaw,
        amountIdr: 88000,
        feeType: QrisFeeType.fixed,
        feeValue: 2000,
      );
      expect(QrisDynamicConverter.parseQrisInfo(dyn).isDynamic, isTrue);

      final stat = QrisDynamicConverter.toStaticQris(dyn);
      expect(stat.contains('010211'), isTrue);
      expect(stat.contains('540588000'), isFalse);
      expect(stat.contains('550202'), isFalse);
      expect(stat.contains('56042000'), isFalse);

      final validation = QrisDynamicConverter.validateQris(stat);
      expect(validation.valid, isTrue);
      expect(validation.isCrcValid, isTrue);

      final parsed = QrisDynamicConverter.parseQrisInfo(stat);
      expect(parsed.isDynamic, isFalse);
      expect(parsed.originalAmount, isNull);
      expect(parsed.feeType, QrisFeeType.none);
    });

    test('extracts merchant name, city, NMID & issuer logo keyword cleanly', () {
      final info = QrisDynamicConverter.extractMerchantInfo(sampleStaticRaw);
      expect(info.merchantName, 'ASTRALITH LABS');
      expect(info.city, 'JAKARTA');

      final parsed = QrisDynamicConverter.parseQrisInfo(sampleStaticRaw);
      expect(parsed.providerLabel, 'DANA');
      expect(parsed.brandKeyword, 'dana');
      expect(parsed.nmid, 'ID1020000000001');
      expect(parsed.mcc, '5499');
    });

    test('rejects tampered CRC in strict validator', () {
      final res = QrisDynamicConverter.validateQris(sampleStaticRaw);
      expect(res.valid, isFalse);
      expect(res.isCrcValid, isFalse);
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
