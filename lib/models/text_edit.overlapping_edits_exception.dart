part of 'text_edit.dart';

/// Two edits a fix planned change some of the same text, so applying
/// them would depend on their order: the fix is refused, saying so, and
/// no file is written.
class OverlappingEditsException implements Exception {
  /// Creates the refusal of [first] and [second], which overlap.
  const OverlappingEditsException(this.first, this.second);

  /// The edit applied first, in text order.
  final TextEdit first;

  /// The edit overlapping [first].
  final TextEdit second;

  /// Why the fix was refused, as people read it.
  static const String message =
      'Two of the changes this fix plans touch the same code, so it was '
      'not applied: no file changed';

  @override
  String toString() => message;
}
