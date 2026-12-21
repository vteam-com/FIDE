import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';

/// What removing the dead code fCheck finds takes, by absolute path: the
/// files to [deleted], the new text of the files [edited], the
/// declarations [removed] from them, and each dead code finding [kept],
/// saying why.
class DeadCodePlan {
  /// Creates the plan deleting [deleted], writing [edited], removing
  /// [removed] and leaving [kept].
  const DeadCodePlan({
    required this.deleted,
    required this.edited,
    required this.removed,
    required this.kept,
  });

  /// Absolute paths of the files to delete.
  final Set<String> deleted;

  /// New text of each file to edit, by absolute path.
  final Map<String, String> edited;

  /// Each finding left, with why, such as `lib/a.dart:3 foo: an override`.
  final List<String> kept;

  /// Each declaration removed, as `path:line name`.
  final List<String> removed;

  /// Whether the plan changes nothing.
  bool get isEmpty => deleted.isEmpty && edited.isEmpty;

  /// One line saying what the plan removes, such as `Removed 2 files and
  /// 3 declarations`, and what it leaves.
  String get summary => [
    QualityStrings.removedFilesAndDeclarations(
      deleted.length.count(AppStrings.fileNoun),
      removed.length.count(AppStrings.declarationNoun),
    ),
    if (kept.isNotEmpty) QualityStrings.keptKept(kept.join('; ')),
  ].join('; ');
}
