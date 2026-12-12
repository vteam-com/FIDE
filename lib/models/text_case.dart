/// Changes the case of a word's first letter, as identifiers and labels
/// built from words need.
extension TextCase on String {
  /// This text with its first letter in uppercase.
  String get capitalized =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';

  /// Whether this text starts with a capital letter, as a type's name
  /// does, after the `_` of a private name.
  bool get isCapitalized {
    final name = startsWith('_') ? substring(1) : this;
    return name.isNotEmpty && name[0] != name[0].toLowerCase();
  }

  /// This text with its first letter in lowercase.
  String get uncapitalized =>
      isEmpty ? this : '${this[0].toLowerCase()}${substring(1)}';
}
