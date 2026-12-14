import 'package:fide/models/dead_parameter_kind.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';

/// A parameter of the project's own code whose function every call gives
/// the same value: none, so its default, or one constant. The flexibility
/// it offers is never used, so it can go, its value written where the
/// function reads it.
class DeadParameter {
  /// Creates the dead parameter [name] of [function], declared at
  /// [location], given [value] by each of its [callCount] calls, removed
  /// alone by [fix], or kept for the reason [noFix] says.
  const DeadParameter({
    required this.name,
    required this.function,
    required this.location,
    required this.kind,
    required this.value,
    required this.callCount,
    required this.functionKey,
    this.fix,
    this.noFix,
  });

  /// How many calls the function has, in `lib` and the tests.
  final int callCount;

  /// The function declaring it, as code calls it: `Badge()`,
  /// `Badge.small()`, `GitDiffStats.parseNumstat()`.
  final String function;

  /// The fix removing it alone, the function's other dead parameters
  /// kept; null when code can't, as [noFix] says.
  final SourceFix? fix;

  /// What tells the function's declaration apart from the others in the
  /// report, so its parameters share one fix.
  final String functionKey;

  /// Why code can't remove it; null when it can.
  final String? noFix;

  /// What every call gives it.
  final DeadParameterKind kind;

  /// Where it is declared: its file's absolute path and 1-based line.
  final SourceLocation location;

  /// The parameter's name.
  final String name;

  /// The value it always has, as code writes it: its default when never
  /// passed (`null` without one), else the constant every call passes.
  final String value;
}
