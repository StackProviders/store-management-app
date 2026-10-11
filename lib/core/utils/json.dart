/// Lenient accessors for API JSON. The server contract is documented in
/// ../store-management/docs/mobile-api/API_CONTRACT.md; these helpers keep
/// parsing tolerant of nulls and number/string drift.
typedef Json = Map<String, dynamic>;

extension JsonRead on Json {
  String str(String key, [String fallback = '']) {
    final value = this[key];
    if (value == null) return fallback;
    return value.toString();
  }

  String? strOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  int integer(String key, [int fallback = 0]) {
    final value = this[key];
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value) ?? num.tryParse(value)?.round() ?? fallback;
    return fallback;
  }

  int? intOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  double dbl(String key, [double fallback = 0]) {
    final value = this[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  bool boolean(String key, [bool fallback = false]) {
    final value = this[key];
    if (value is bool) return value;
    if (value is String) return value == 'true';
    return fallback;
  }

  DateTime? date(String key) {
    final value = this[key];
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  Json obj(String key) {
    final value = this[key];
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  Json? objOrNull(String key) {
    final value = this[key];
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  List<Json> objList(String key) {
    final value = this[key];
    if (value is List) {
      return value.whereType<Map<dynamic, dynamic>>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }

  List<String> strList(String key) {
    final value = this[key];
    if (value is List) return value.where((e) => e != null).map((e) => e.toString()).toList();
    return const [];
  }
}

/// Drops nulls so PATCH/POST bodies only carry what the user set.
Json compactJson(Json input) {
  final out = <String, dynamic>{};
  input.forEach((key, value) {
    if (value != null) out[key] = value;
  });
  return out;
}
