/// Barcode value helpers shared by the scanner, the catalog and serial
/// matching, so a scanned code compares the same way everywhere. The server
/// applies the same rules (`lib/barcode.ts` in the web repo).
library;

final _invisibleChars = RegExp('[\u0000-\u001f\u007f\u200b-\u200d\ufeff]');
final _upcA = RegExp(r'^\d{12}$');
final _ean13FromUpcA = RegExp(r'^0\d{12}$');
final _aimPrefix = RegExp(r'^\][a-z][0-9a-z]');
final _digit = RegExp(r'\d');

/// Strips what scanners add around the printed value: control characters
/// (GS1 group separators, CR/LF) and zero-width marks.
String normalizeScannedCode(String raw) => raw.replaceAll(_invisibleChars, '').trim();

/// Lower-cased lookup keys for an item code: the value without control or
/// zero-width characters, plus its UPC-A / EAN-13 twin (`0` + 12 digits).
Set<String> barcodeKeys(String value) {
  final key = normalizeScannedCode(value).toLowerCase();
  if (key.isEmpty) return const {};
  return {
    key,
    if (_upcA.hasMatch(key)) '0$key',
    if (_ean13FromUpcA.hasMatch(key)) key.substring(1),
  };
}

/// Lower-cased values a serial — stored or scanned — can be matched by:
/// itself, the code inside a verify-link QR saved as the serial
/// (`https://…/verify/AB12CD34` → `ab12cd34`) and the value without a
/// hardware reader's AIM prefix (`]C1356…` → `356…`).
Set<String> serialKeys(String value) {
  final key = normalizeScannedCode(value).toLowerCase();
  if (key.isEmpty) return const {};
  final keys = {key};
  final uri = key.startsWith('http://') || key.startsWith('https://') ? Uri.tryParse(key) : null;
  if (uri != null && !uri.hasQuery) {
    final last = uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (last != null && last.length >= 6 && _digit.hasMatch(last)) keys.add(last);
  }
  if (_aimPrefix.hasMatch(key) && key.length > 3) keys.add(key.substring(3));
  return keys;
}

/// Whether [scanned] refers to the stored serial [stored].
bool serialMatchesScan(String stored, String scanned) {
  final wanted = serialKeys(scanned);
  return serialKeys(stored).any(wanted.contains);
}
