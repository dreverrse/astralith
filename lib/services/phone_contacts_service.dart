import 'package:flutter/services.dart';
import '../data/models/recipient.dart';

/// Represents a contact read from the user's Android address book (opt-in only).
class PhoneContact {
  const PhoneContact({
    required this.name,
    required this.phone,
    required this.lastFour,
  });

  final String name;
  final String phone;
  final String lastFour;

  /// Canonical digits-only tail for reliable matching across `+62` / `08` formats.
  String get normalizedTail => PhoneContactsService.normalizePhoneTail(phone);

  String get uniqueKey => '${name.trim().toLowerCase()}_$normalizedTail';

  factory PhoneContact.fromMap(Map<Object?, Object?> map) {
    final name = (map['name']?.toString() ?? '').trim();
    final phone = (map['phone']?.toString() ?? '').trim();
    final rawLastFour = (map['lastFour']?.toString() ?? '').trim();
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final lastFour = rawLastFour.length >= 4
        ? rawLastFour.substring(rawLastFour.length - 4)
        : (digits.length >= 4 ? digits.substring(digits.length - 4) : '0000');
    return PhoneContact(
      name: name,
      phone: phone,
      lastFour: lastFour,
    );
  }
}

/// Privacy-first native Android Phone Contacts Bridge (`com.astralith/contacts`).
/// Only reads contacts when the user explicitly taps "Sinkron Kontak HP" and
/// grants Android `READ_CONTACTS` runtime permission.
class PhoneContactsService {
  PhoneContactsService._();
  static final PhoneContactsService instance = PhoneContactsService._();

  static const _channel = MethodChannel('com.astralith/contacts');

  Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<PhoneContact>> fetchContacts() async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>('getContacts');
      if (raw == null || raw.isEmpty) return const [];
      final out = <PhoneContact>[];
      final seen = <String>{};
      for (final item in raw) {
        if (item is Map<Object?, Object?>) {
          final c = PhoneContact.fromMap(item);
          if (c.name.isEmpty || c.phone.isEmpty) continue;
          if (seen.add(c.uniqueKey)) {
            out.add(c);
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Normalizes international/local Indonesian phone formats (`+62 812-3456-7890`
  /// and `0812 3456 7890`) to the same trailing digit signature for deduplication.
  static String normalizePhoneTail(String rawPhone) {
    var digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('62') && digits.length > 9) {
      digits = '0${digits.substring(2)}';
    }
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  /// Checks whether [contact] already exists in the user's Astralith recipients list.
  static bool isAlreadySynced(
    PhoneContact contact,
    List<Recipient> existingRecipients,
  ) {
    final targetName = contact.name.trim().toLowerCase();
    final targetTail = contact.normalizedTail;
    for (final rec in existingRecipients) {
      if (rec.isOwnAccount) continue;
      final recHandleTail = normalizePhoneTail(rec.handle ?? '');
      if (targetTail.isNotEmpty &&
          recHandleTail.isNotEmpty &&
          recHandleTail == targetTail) {
        return true;
      }
      if (rec.name.trim().toLowerCase() == targetName &&
          rec.accountLastFour == contact.lastFour) {
        return true;
      }
    }
    return false;
  }
}
