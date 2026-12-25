import 'dart:convert';

/// The indentation FIDE writes JSON with, and assumes of a JSON file whose
/// own can't be told: two spaces, as `dart format` writes ARB files and VS
/// Code its settings.
const String jsonIndent = '  ';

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

/// The JSON [text] read as an object, such as a server's answer that must
/// be one; the throwing twin of [jsonMapOf].
///
/// Throws a [FormatException] when [text] isn't JSON or holds anything but
/// an object.
Map<String, dynamic> jsonObjectOf(String text) {
  final Object? decoded = jsonDecode(text);
  if (decoded is! Map<String, dynamic>) {
    throw FormatException(
      'Expected a JSON object, got ${decoded.runtimeType}',
      text,
    );
  }
  return decoded;
}
