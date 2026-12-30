import 'package:fide/models/text_edit.dart';

/// A fix the Dart language server offers for a diagnostic, one of several
/// as a rule, the right one among them for the caller to tell.
class OfferedFix {
  /// Creates the fix of [kind], shown as [title], making [edits].
  const OfferedFix({
    required this.kind,
    required this.title,
    required this.edits,
  });

  /// What the server names each of its fixes' kinds with first.
  static const String kindPrefix = 'quickfix.';

  /// What the fix does, as the server names it past [kindPrefix], such as
  /// `remove.const`.
  final String kind;

  /// What the fix does, for people: `Remove 'const'`.
  final String title;

  /// The edits it makes, by the absolute path of the file edited.
  final Map<String, List<TextEdit>> edits;
}
