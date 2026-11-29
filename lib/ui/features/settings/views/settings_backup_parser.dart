import 'dart:convert';

/// Parses a JSON settings backup into the raw preference map.
///
/// Returns the raw preference map, which is validated again (per key and
/// value type) by `PreferencesService.importSettings`. Throws a
/// [FormatException] for empty text or JSON values that are not objects.
Map<String, Object?> parseSettingsBackup(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Empty settings backup');
  }
  final decoded = jsonDecode(trimmed);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Settings backup must be a JSON object');
  }
  return decoded.cast<String, Object?>();
}
