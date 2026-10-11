/// Compares dotted numeric versions ("1.4.0" vs "1.10.2"). Build suffixes
/// ("+27", "-beta") are ignored, matching `compareVersions` on the server
/// (lib/api/mobile/config.ts). Returns -1, 0 or 1.
int compareVersions(String a, String b) {
  List<int> parse(String v) => v.split('+').first.split('-').first.split('.').map((p) => int.tryParse(p.trim()) ?? 0).toList();
  final left = parse(a);
  final right = parse(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l > r ? 1 : -1;
  }
  return 0;
}
