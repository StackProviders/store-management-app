import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import 'print_language.dart';

// Display formats follow the app language (Bangla month names and digits in
// বাংলা). API dates (`isoDay`) are always ASCII.
// English uses intl's built-in default locale, which needs no initialization.
var _day = DateFormat('d MMM yyyy');
var _dayShort = DateFormat('d MMM');
var _month = DateFormat('MMM yyyy');
var _monthName = DateFormat('MMMM yyyy');
var _dayTime = DateFormat('d MMM yyyy, h:mm a');
var _time = DateFormat('h:mm a');
final _isoDay = DateFormat('yyyy-MM-dd');
var _dateLanguage = 'en';

/// Bangla needs its date symbols (initializeDateFormatting at startup);
/// without them dates stay in English rather than failing.
void setDateLanguage(String languageCode) {
  final code = languageCode == 'bn' ? 'bn' : 'en';
  if (code == _dateLanguage) return;
  final locale = code == 'bn' ? 'bn' : null;
  try {
    _day = DateFormat('d MMM yyyy', locale);
    _dayShort = DateFormat('d MMM', locale);
    _month = DateFormat('MMM yyyy', locale);
    _monthName = DateFormat('MMMM yyyy', locale);
    _dayTime = DateFormat('d MMM yyyy, h:mm a', locale);
    _time = DateFormat(code == 'bn' ? 'h:mm' : 'h:mm a', locale);
    _dateLanguage = code;
  } catch (_) {
    // Symbols not loaded: keep the previous formats.
  }
}

/// A memo's own date formats while one is drawn in another language
/// ([printLanguage]); null on the screens.
typedef _DateFormats = ({DateFormat day, DateFormat dayShort, DateFormat dayTime});
final _memoFormats = <String, _DateFormats>{};

_DateFormats? get _memo {
  final code = printLanguage;
  if (code == null) return null;
  return _memoFormats.putIfAbsent(code, () {
    _DateFormats make(String? locale) => (
          day: DateFormat('d MMM yyyy', locale),
          dayShort: DateFormat('d MMM', locale),
          dayTime: DateFormat('d MMM yyyy, h:mm a', locale),
        );
    try {
      return make(code == 'bn' ? 'bn' : null);
    } catch (_) {
      // Bangla symbols not loaded (tests): English rather than failing.
      return make(null);
    }
  });
}

String formatDate(DateTime? date) => date == null ? '—' : (_memo?.day ?? _day).format(date);
String formatDateShort(DateTime? date) => date == null ? '—' : (_memo?.dayShort ?? _dayShort).format(date);
String formatMonth(DateTime? date) => date == null ? '—' : _month.format(date);

/// The month in full, "December 2026", where it is a page's heading.
String formatMonthName(DateTime date) => _monthName.format(date);
String formatDateTime(DateTime? date) =>
    date == null ? '—' : (_dateLanguage == 'bn' ? '${_day.format(date)}, ${formatTime(date)}' : _dayTime.format(date));

/// In Bangla what a shop says, "বিকেল ৩:৩০" rather than "৩:৩০ PM", with the
/// same hours as the server's messages (`formatSmsDateTime`).
String formatTime(DateTime? date) => date == null ? '—' : (_dateLanguage == 'bn' ? '${_partOfDay(date.hour)} ${_time.format(date)}' : _time.format(date));

String _partOfDay(int hour) => switch (hour) {
      < 4 => 'রাত',
      < 6 => 'ভোর',
      < 12 => 'সকাল',
      < 15 => 'দুপুর',
      < 18 => 'বিকেল',
      < 20 => 'সন্ধ্যা',
      _ => 'রাত',
    };

/// On paper: a memo keeps the look its shop knows, "৩:৩০ PM".
String formatPrintDateTime(DateTime? date) => date == null ? '—' : (_memo?.dayTime ?? _dayTime).format(date);

/// `yyyy-MM-dd` for `from`/`to` query filters (store-local days).
String isoDay(DateTime date) => _isoDay.format(date);

/// "Today", "Yesterday", or a date — for list section headers.
String relativeDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return currentL10n.rangeToday;
  if (diff == 1) return _dateLanguage == 'bn' ? 'গতকাল' : 'Yesterday';
  return formatDate(date);
}

String timeAgo(DateTime? date) {
  if (date == null) return '—';
  final diff = DateTime.now().difference(date);
  final bn = _dateLanguage == 'bn';
  String n(int v) => bn ? _bnDigits(v) : '$v';
  if (diff.inSeconds < 60) return bn ? 'এইমাত্র' : 'just now';
  if (diff.inMinutes < 60) return bn ? '${n(diff.inMinutes)} মিনিট আগে' : '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return bn ? '${n(diff.inHours)} ঘণ্টা আগে' : '${diff.inHours}h ago';
  if (diff.inDays < 7) return bn ? '${n(diff.inDays)} দিন আগে' : '${diff.inDays}d ago';
  // Older than a week still reads as an age: "how long ago" is what these
  // lists are for, and the exact date is a tap away on the record itself.
  if (diff.inDays < 30) {
    final weeks = diff.inDays ~/ 7;
    return bn ? '${n(weeks)} সপ্তাহ আগে' : '${weeks}w ago';
  }
  if (diff.inDays < 365) {
    final months = diff.inDays ~/ 30;
    return bn ? '${n(months)} মাস আগে' : '${months}mo ago';
  }
  final years = diff.inDays ~/ 365;
  return bn ? '${n(years)} বছর আগে' : '${years}y ago';
}

String _bnDigits(int value) => '$value'.replaceAllMapped(RegExp('[0-9]'), (m) => String.fromCharCode(0x09E6 + int.parse(m[0]!)));

/// Which preset a [DateRangeValue] is, so its label follows the app language.
enum DateRangePreset { all, today, yesterday, last7, last30, thisMonth, lastMonth, thisYear, custom }

/// A date range filter with presets used on lists and reports.
class DateRangeValue {
  const DateRangeValue({this.from, this.to, this.preset = DateRangePreset.custom, this.customLabel});

  final DateTime? from;
  final DateTime? to;
  final DateRangePreset preset;
  /// Optional label for a custom range (otherwise its dates are shown).
  final String? customLabel;

  /// Display label in the current language (custom ranges show their dates).
  String get label {
    final l10n = currentL10n;
    return switch (preset) {
      DateRangePreset.all => l10n.rangeAllTime,
      DateRangePreset.today => l10n.rangeToday,
      DateRangePreset.yesterday => l10n.rangeYesterday,
      DateRangePreset.last7 => l10n.rangeLast7Days,
      DateRangePreset.last30 => l10n.rangeLast30Days,
      DateRangePreset.thisMonth => l10n.rangeThisMonth,
      DateRangePreset.lastMonth => l10n.rangeLastMonth,
      DateRangePreset.thisYear => l10n.rangeThisYear,
      DateRangePreset.custom => customLabel ?? (from == null ? l10n.rangeAllTime : '${formatDateShort(from)} – ${formatDateShort(to ?? from)}'),
    };
  }

  /// Stable identity for reload keys (independent of the display language).
  String get key => '${preset.name}|${from == null ? '' : isoDay(from!)}|${to == null ? '' : isoDay(to!)}';

  bool get isAll => from == null && to == null;

  Map<String, String> toQuery() => {
        if (from != null) 'from': isoDay(from!),
        if (to != null) 'to': isoDay(to!),
      };

  static DateRangeValue all() => const DateRangeValue(preset: DateRangePreset.all);

  static DateRangeValue today() {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day);
    return DateRangeValue(from: d, to: d, preset: DateRangePreset.today);
  }

  static DateRangeValue yesterday() {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
    return DateRangeValue(from: d, to: d, preset: DateRangePreset.yesterday);
  }

  static DateRangeValue lastDays(int days, [DateRangePreset? preset]) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    return DateRangeValue(
      from: end.subtract(Duration(days: days - 1)),
      to: end,
      preset: preset ?? (days == 7 ? DateRangePreset.last7 : (days == 30 ? DateRangePreset.last30 : DateRangePreset.custom)),
    );
  }

  static DateRangeValue thisMonth() {
    final now = DateTime.now();
    return DateRangeValue(from: DateTime(now.year, now.month), to: DateTime(now.year, now.month, now.day), preset: DateRangePreset.thisMonth);
  }

  static DateRangeValue lastMonth() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 1);
    final end = DateTime(now.year, now.month, 0);
    return DateRangeValue(from: start, to: end, preset: DateRangePreset.lastMonth);
  }

  static DateRangeValue thisYear() {
    final now = DateTime.now();
    return DateRangeValue(from: DateTime(now.year), to: DateTime(now.year, now.month, now.day), preset: DateRangePreset.thisYear);
  }

  /// The named range whose days are exactly [from]–[to], or a custom range.
  ///
  /// A report notification carries the days it counted, never the name of a
  /// range, because "today" means a different day by the time a summary sent
  /// last night is read in the morning. Matching the dates back to a preset
  /// is what lets the chip read "Today" or "Last month" instead of two dates,
  /// and it stays honest while it does: yesterday's summary opens on
  /// Yesterday, not on Today.
  ///
  /// Calendar names are preferred over rolling windows, which on the last day
  /// of a 30-day month cover the same days and would otherwise win by order.
  static DateRangeValue named(DateTime from, DateTime to) {
    final start = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    final candidates = [today(), yesterday(), thisMonth(), lastMonth(), thisYear(), lastDays(7), lastDays(30)];
    for (final candidate in candidates) {
      if (candidate.from == start && candidate.to == end) return candidate;
    }
    return DateRangeValue(from: start, to: end);
  }

  static List<DateRangeValue> presets() => [
        all(),
        today(),
        yesterday(),
        lastDays(7),
        lastDays(30),
        thisMonth(),
        lastMonth(),
        thisYear(),
      ];
}

// ── The store's clock ─────────────────────────────────────────────────────
// A promised payment time means a time in the shop, not on whatever timezone
// the phone happens to be set to. The shops are in Bangladesh, which the
// server also treats as fixed +06:00 with no DST (`lib/sms/templates.ts`,
// `lib/api/mobile/validate.ts`). So: such a moment travels as UTC, and is
// chosen and shown as the shop's wall clock. On a phone set to Dhaka the two
// agree anyway; on one set to anything else — a traveller, an emulator on UTC
// — the shop's reading is still what everyone sees.

/// Bangladesh Standard Time. Fixed: there is no daylight saving.
const storeUtcOffset = Duration(hours: 6);

/// A UTC moment as the shop's wall clock, for a picker or for display.
///
/// The returned value carries the shop's hour and minute in its own fields,
/// so the ordinary formatters print the shop's reading whatever the device is
/// set to.
DateTime storeWallClock(DateTime moment) => moment.toUtc().add(storeUtcOffset);

/// The shop's wall clock back to the UTC moment it names.
DateTime fromStoreWallClock(DateTime wallClock) =>
    DateTime.utc(wallClock.year, wallClock.month, wallClock.day, wallClock.hour, wallClock.minute)
        .subtract(storeUtcOffset);

/// The next 12:00 noon in the shop's day, as UTC.
///
/// The default a shop offers when it takes a promise to pay: midday, today if
/// midday has not passed and tomorrow if it has, so the default is never a
/// moment already gone.
DateTime nextStoreNoon([DateTime? from]) {
  final now = storeWallClock(from ?? DateTime.now());
  final noonToday = DateTime.utc(now.year, now.month, now.day, 12);
  final wall = now.isBefore(noonToday) ? noonToday : noonToday.add(const Duration(days: 1));
  return wall.subtract(storeUtcOffset);
}

/// A promised moment as the shop reads it: `12 Nov 2026, 12:00 PM`.
String formatStoreDateTime(DateTime? moment) =>
    moment == null ? '—' : formatDateTime(storeWallClock(moment));

/// Just the shop's date part of a moment.
String formatStoreDate(DateTime? moment) => moment == null ? '—' : formatDate(storeWallClock(moment));
