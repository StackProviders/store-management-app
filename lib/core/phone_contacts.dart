import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_platform.dart';
import 'shop_types.dart' show normalizeBdMobile;
import 'utils/money.dart' show toWesternDigits;

/// One number in the phone's own contacts.
class PhoneContact {
  const PhoneContact(this.name, this.phone);
  final String name;

  /// As the party form keeps one: "01711223344", or as it was saved when it
  /// is not a Bangladeshi mobile number.
  final String phone;
}

/// The phone refused to show its contacts.
class ContactsRefused implements Exception {}

/// The phone's contacts (PhoneContacts.kt), read when asked for and never
/// kept or sent anywhere.
class PhoneContacts {
  static const _channel = MethodChannel('mystore/contacts');

  /// Every contact with a number, by name. Asks for the permission the first
  /// time; throws [ContactsRefused] without it.
  Future<List<PhoneContact>> all() async {
    final List<Object?> rows;
    try {
      rows = await _channel.invokeListMethod<Object?>('all') ?? const [];
    } on PlatformException catch (error) {
      if (error.code == 'NO_PERMISSION') throw ContactsRefused();
      rethrow;
    }
    // The same number comes once for each app that saved it.
    final seen = <String>{};
    return [
      for (final row in rows.cast<Map<Object?, Object?>>())
        if (PhoneContact('${row['name']}', _clean('${row['phone']}')) case final contact when seen.add('${contact.name}|${contact.phone}')) contact,
    ];
  }

  static String _clean(String number) => normalizeBdMobile(number) ?? toWesternDigits(number).trim();
}

/// Only the Android app: a computer has no contacts to read.
final phoneContactsSupportedProvider = Provider<bool>((_) => AppPlatform.isAndroid);
final phoneContactsProvider = Provider<PhoneContacts>((_) => PhoneContacts());
