import 'package:fide/models/dead_code_removal.dart';

/// The dead code `dart analyze` reports that code can remove
/// ([removals]), and the findings it leaves, saying why ([kept]).
class UnusedCode {
  /// Creates the findings of [removals] and [kept].
  const UnusedCode({this.removals = const [], this.kept = const []});

  /// Nothing reported.
  static const UnusedCode none = UnusedCode();

  /// The removals planned, each on its file's text as resolved.
  final List<DeadCodeRemoval> removals;

  /// Each finding left, with why, such as
  /// `lib/a.dart:3 _count: a parameter, which its callers pass`.
  final List<String> kept;
}
