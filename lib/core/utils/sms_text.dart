/// SMS text measurement and Bangladeshi phone numbers, for the live counter
/// while the user types and for disabling the Send button with a reason.
///
/// This mirrors the server's `lib/sms/segments.ts` and `lib/sms/phone.ts`
/// (`../store-management`). The server is authoritative: it renders the
/// message, measures what it sends and records what it sent. These functions
/// exist so the sheet can count as fast as the user types, without a request
/// per keystroke, and the same cases are pinned by tests on both sides
/// (`test/core_test.dart`, `tests/unit/mobile-sms.test.ts`).
///
/// Why it matters: a message of only GSM 03.38 characters carries 160 per
/// part (153 once split). One Bangla letter — or a `৳` — makes the whole
/// message UCS-2 at 70 per part (67 split), and the gateway charges per part.
library;

import 'package:flutter/widgets.dart';

/// The GSM 03.38 default alphabet: one septet each.
const _gsmBasic =
    '@£\$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞ'
    'ÆæßÉ !"#¤%&\'()*+,-./0123456789:;<=>?'
    '¡ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§'
    '¿abcdefghijklmnopqrstuvwxyzäöñüà';

/// The GSM 03.38 extension table: an escape plus the character, two septets.
const _gsmExtended = '^{}\\[~]|€\f';

final _gsmBasicSet = _gsmBasic.runes.toSet();
final _gsmExtendedSet = _gsmExtended.runes.toSet();

enum SmsEncoding { gsm7, unicode }

/// What the network will make of a message.
class SmsMeasurement {
  const SmsMeasurement({
    required this.encoding,
    required this.characters,
    required this.segments,
    required this.charactersPerSegment,
    required this.remaining,
    this.unicodeTrigger,
  });

  final SmsEncoding encoding;

  /// Characters as a person counts them, not UTF-16 code units.
  final int characters;

  /// Billable parts. An empty message is 0.
  final int segments;

  /// Capacity of one part at this encoding and part count.
  final int charactersPerSegment;

  /// Characters still free in the last part.
  final int remaining;

  /// The first character that forced unicode, when one did.
  final String? unicodeTrigger;

  bool get isUnicode => encoding == SmsEncoding.unicode;
}

const _limits = {
  SmsEncoding.gsm7: (single: 160, multi: 153),
  SmsEncoding.unicode: (single: 70, multi: 67),
};

int _unitCost(int rune, SmsEncoding encoding) {
  if (encoding == SmsEncoding.gsm7) return _gsmExtendedSet.contains(rune) ? 2 : 1;
  // UCS-2: anything outside the BMP (an emoji) is a surrogate pair.
  return rune > 0xffff ? 2 : 1;
}

/// Measure [text] the way the gateway will: alphabet, length, billable parts.
SmsMeasurement measureSms(String text) {
  final runes = text.runes.toList();
  var encoding = SmsEncoding.gsm7;
  String? trigger;
  for (final rune in runes) {
    if (!_gsmBasicSet.contains(rune) && !_gsmExtendedSet.contains(rune)) {
      encoding = SmsEncoding.unicode;
      trigger = String.fromCharCode(rune);
      break;
    }
  }

  final limits = _limits[encoding]!;
  var units = 0;
  for (final rune in runes) {
    units += _unitCost(rune, encoding);
  }

  if (units == 0) {
    return SmsMeasurement(
      encoding: encoding,
      characters: 0,
      segments: 0,
      charactersPerSegment: limits.single,
      remaining: limits.single,
      unicodeTrigger: trigger,
    );
  }

  var segments = 1;
  if (units > limits.single) {
    // Pack without splitting a character: a GSM escape pair and a surrogate
    // pair are each indivisible, so a part can finish one unit short.
    var used = 0;
    for (final rune in runes) {
      final cost = _unitCost(rune, encoding);
      if (used + cost > limits.multi) {
        segments++;
        used = cost;
      } else {
        used += cost;
      }
    }
  }

  final perSegment = segments > 1 ? limits.multi : limits.single;
  return SmsMeasurement(
    encoding: encoding,
    characters: runes.length,
    segments: segments,
    charactersPerSegment: perSegment,
    remaining: (segments * perSegment - units).clamp(0, perSegment),
    unicodeTrigger: trigger,
  );
}

// ── Phone numbers ─────────────────────────────────────────────────────────

/// Live BD mobile prefixes: 013 GP · 014 Banglalink · 015 Teletalk ·
/// 016 Airtel · 017 GP · 018 Robi · 019 Banglalink.
final _bdMobile = RegExp(r'^88(01[3-9]\d{8})$');

enum PhoneProblem { missing, invalid }

/// A party's phone number as the gateway needs it, or why it cannot be used.
class SmsRecipient {
  const SmsRecipient.ok(this.msisdn, this.display) : problem = null;
  const SmsRecipient.problem(this.problem) : msisdn = null, display = null;

  /// `8801XXXXXXXXX`, the shape the gateway expects.
  final String? msisdn;

  /// `01712-345678`, the shape the owner reads.
  final String? display;
  final PhoneProblem? problem;

  bool get ok => msisdn != null;
}

/// Normalise a stored phone number to `8801XXXXXXXXX`.
///
/// Accepts the shapes a shop actually types — `+8801…`, `8801…`, `01…`, a
/// bare `1…`, separators, a `00` international prefix, Bangla digits — and
/// refuses anything that is not a live BD mobile number, so the button can be
/// disabled before the gateway bills for a dead number.
SmsRecipient smsRecipient(String? raw) {
  if (raw == null) return const SmsRecipient.problem(PhoneProblem.missing);
  const banglaDigits = '০১২৩৪৫৬৭৮৯';
  final ascii = raw.replaceAllMapped(
    RegExp('[$banglaDigits]'),
    (match) => '${banglaDigits.indexOf(match[0]!)}',
  );
  var digits = ascii.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return const SmsRecipient.problem(PhoneProblem.missing);

  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 10 && digits.startsWith('1')) digits = '0$digits';
  if (digits.length == 11 && digits.startsWith('0')) digits = '88$digits';

  final match = _bdMobile.firstMatch(digits);
  if (match == null) return const SmsRecipient.problem(PhoneProblem.invalid);
  final national = match.group(1)!;
  return SmsRecipient.ok(digits, '${national.substring(0, 5)}-${national.substring(5)}');
}

// ── Template preview ──────────────────────────────────────────────────────
// Mirrors `lib/sms/templates.ts` on the server, for the live example under
// the template editor. A real message is always rendered server-side from
// real records (`GET /sms/parties/:id/preview`); this only lets the owner see
// the length and wording change as they type.

/// Every placeholder the server can fill in, in the order the editor offers
/// them. The server sends the authoritative list with the settings.
const smsPlaceholders = ['store', 'name', 'due', 'date', 'storePhone'];

const _banglaDigits = '০১২৩৪৫৬৭৮৯';

const _banglaMonths = [
  'জানুয়ারি',
  'ফেব্রুয়ারি',
  'মার্চ',
  'এপ্রিল',
  'মে',
  'জুন',
  'জুলাই',
  'আগস্ট',
  'সেপ্টেম্বর',
  'অক্টোবর',
  'নভেম্বর',
  'ডিসেম্বর',
];

const _englishMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _toBanglaDigits(String value) =>
    value.replaceAllMapped(RegExp(r'\d'), (m) => _banglaDigits[int.parse(m[0]!)]);

/// Lakh / crore grouping, the way every price in Bangladesh is written.
String _groupLakh(int value) {
  final digits = value.abs().toString();
  if (digits.length <= 3) return digits;
  final last3 = digits.substring(digits.length - 3);
  final rest = digits
      .substring(0, digits.length - 3)
      .replaceAllMapped(RegExp(r'\B(?=(\d{2})+(?!\d))'), (m) => ',');
  return '$rest,$last3';
}

/// Money as the server writes it into an SMS (lib/sms/templates.ts): whole
/// taka as before (`Tk 1,250`), and the paisa only when there are some
/// (`Tk 42.50`).
///
/// Bangla gets the taka sign and Bangla digits. English gets `Tk`, because
/// `৳` is outside the GSM alphabet: one of those in an otherwise English
/// message drops its capacity from 160 characters to 70.
String smsMoney(num amount, String language) {
  final paisa = (amount.abs() * 100).round();
  final whole = _groupLakh(paisa ~/ 100);
  final grouped = paisa % 100 == 0 ? whole : '$whole.${(paisa % 100).toString().padLeft(2, '0')}';
  final sign = amount < 0 ? '-' : '';
  return language == 'bn' ? '৳$sign${_toBanglaDigits(grouped)}' : 'Tk $sign$grouped';
}

/// The date in the store's timezone (Asia/Dhaka) and the message's language.
String smsDate(DateTime when, String language) {
  final local = when.toUtc().add(const Duration(hours: 6));
  final day = local.day.toString().padLeft(2, '0');
  return language == 'bn'
      ? '${_toBanglaDigits(day)} ${_banglaMonths[local.month - 1]} ${_toBanglaDigits('${local.year}')}'
      : '$day ${_englishMonths[local.month - 1]} ${local.year}';
}

/// Fill [template] with the same sample facts the server previews with, so
/// the editor's example reads and measures like the real thing.
String smsSampleBody(
  String template,
  String language, {
  required String storeName,
  required String storePhone,
  DateTime? now,
}) {
  final values = {
    'store': storeName,
    'name': language == 'bn' ? 'করিম মিয়া' : 'Karim Mia',
    'total': smsMoney(3000, language),
    'received': smsMoney(500, language),
    'due': smsMoney(2500, language),
    'invoice': 'INV-A-42',
    'reference': 'RCP-0031',
    'date': smsDate(now ?? DateTime.now(), language),
    'payDate': smsDate((now ?? DateTime.now()).add(const Duration(days: 3)), language),
    'count': language == 'bn' ? '৫' : '5',
    'each': smsMoney(500, language),
    'every': language == 'bn' ? 'প্রতি মাসে' : 'every month',
    'item': 'Tenda N301',
    'claim': 'WC-1005',
    'storePhone': storePhone,
  };
  return template
      .replaceAllMapped(
        RegExp(r'\{([a-zA-Z]+)\}'),
        (match) => values[match[1]] ?? match[0]!,
      )
      .trim();
}

/// Insert `{name}` at the cursor (or over the selection) in [controller].
void insertSmsPlaceholder(TextEditingController controller, String placeholder) {
  final token = '{$placeholder}';
  final value = controller.value;
  final selection = value.selection;
  if (!selection.isValid) {
    controller.text = '${value.text}$token';
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
    return;
  }
  final text = value.text.replaceRange(selection.start, selection.end, token);
  controller.value = value.copyWith(
    text: text,
    selection: TextSelection.collapsed(offset: selection.start + token.length),
    composing: TextRange.empty,
  );
}
