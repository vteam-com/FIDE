import 'package:fide/models/source_fix.dart';

/// What naming a project's magic numbers does: the [fix] replacing each
/// number with a constant of its file, how many numbers it [replaced] and
/// [constants] it declares, and the numbers it leaves, counted by reason.
class MagicNumberPlan {
  /// Creates the plan making [fix].
  const MagicNumberPlan({
    required this.fix,
    required this.replaced,
    required this.constants,
    this.skipped = const {},
  });

  /// The constants the fix declares.
  final int constants;

  /// The edits: each number replaced, each file's constants declared.
  final SourceFix fix;

  /// The numbers the fix replaces with a constant.
  final int replaced;

  /// The numbers left as they are, counted by why: `not analyzed`.
  final Map<String, int> skipped;
}
