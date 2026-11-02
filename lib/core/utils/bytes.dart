/// File sizes for download screens: "42.4 MB", "640 KB", "12 B".
///
/// Deliberately ASCII digits even in Bangla, like every other technical figure
/// the app shows next to a progress bar.
String formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}
