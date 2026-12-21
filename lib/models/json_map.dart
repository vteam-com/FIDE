import 'dart:convert';

/// The JSON [text] read as an object, such as a configuration file or a
/// tool's report; null when it isn't JSON, so a file being written never
/// fails what reads it, or holds anything but an object; the twin of
/// `yamlMapOf`.
Map<String, dynamic>? jsonMapOf(String text) {
  try {
    final Object? decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}
