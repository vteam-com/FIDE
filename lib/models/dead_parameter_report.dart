import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dead_parameter.dart';
import 'package:fide/models/source_fix.dart';

/// What the dead parameter analyzer finds in a project: the parameters
/// every call gives the same value, each with the fix removing it alone,
/// and the fix removing at once those of each function code can remove
/// together.
class DeadParameterReport {
  /// Creates the report of [parameters], fixed by [fixes], each the fix of
  /// one function by its [DeadParameter.functionKey].
  const DeadParameterReport({
    this.parameters = const [],
    this.fixes = const {},
  });

  /// No dead parameter, or a project the analyzer can't judge.
  static const DeadParameterReport none = DeadParameterReport();

  /// The fix of each function removing at once all its [removable] dead
  /// parameters, by [DeadParameter.functionKey]; its edits' paths are
  /// project-relative. A function whose removable parameters can't be
  /// removed together has none: each is still removed alone.
  final Map<String, SourceFix> fixes;

  /// The dead parameters, by file and line.
  final List<DeadParameter> parameters;

  /// The parameters code can remove.
  Iterable<DeadParameter> get removable =>
      parameters.where((parameter) => parameter.fix != null);

  /// The fixes of as many functions as one pass can make, none editing
  /// what another edits, as two functions' edits can meet: a call of one
  /// passing a call of the other; [parameters] counts the parameters
  /// they remove, [functions] the functions they change, [deferred] those
  /// left for a next pass.
  ({SourceFix fix, int parameters, int functions, int deferred}) get batch {
    final taken = <SourceFix>[];
    final keys = <String>{};
    var deferred = 0;
    for (final MapEntry(key: key, value: fix) in fixes.entries) {
      final meets = taken.any(
        (other) => other.edits.any(
          (edit) => fix.edits.any(
            (mine) =>
                mine.path == edit.path && mine != edit && mine.overlaps(edit),
          ),
        ),
      );
      if (meets) {
        deferred++;
      } else {
        taken.add(fix);
        keys.add(key);
      }
    }
    return (
      fix: SourceFix.all(QualityStrings.removeDeadParameters, taken),
      parameters: removable
          .where((parameter) => keys.contains(parameter.functionKey))
          .length,
      functions: taken.length,
      deferred: deferred,
    );
  }
}
