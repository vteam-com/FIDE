part of 'project_maintenance_service.dart';

/// Pub could not resolve the dependencies after an upgrade.
class VersionConflictException extends MaintenanceException {
  /// Creates a conflict explained by [summary], blaming [package] when pub
  /// names one.
  const VersionConflictException(super.summary, this.package);

  /// Pub's marker for a failed resolution.
  static const String versionSolvingFailed = 'version solving failed';

  /// What pub says when it doesn't explain the failure.
  static const String _unexplainedConflict = 'Dependency conflict detected';

  /// End of pub's progress lines, such as `Resolving dependencies...`,
  /// which don't explain the failure.
  static const String _progressSuffix = '...';

  /// The pattern of "X depends on both `<package>`" lines naming the
  /// package in conflict.
  static final RegExp _blamedPackage = RegExp(r'\S+ depends on both (\w+) ');

  /// The package pub blames, from "X depends on both `<package>`"; null
  /// when pub names none.
  final String? package;

  /// A conflict's one-line explanation, [MaintenanceException.message].
  String get summary => message;

  /// Whether pub's [error] output reports a failed resolution.
  static bool isConflict(String error) => error.contains(versionSolvingFailed);

  /// Summarizes pub's version-solving [error]: the reasoning ending with
  /// the failure marker, which pub writes before it (`Because a depends
  /// on c ^1.0.0 and b on c ^2.0.0, … So, … version solving failed.`),
  /// and the package named in "X depends on both `<package>`" when pub
  /// reports one.
  factory VersionConflictException.fromPubError(String error) {
    final lines = error.split('\n').map((line) => line.trim()).toList();
    final failureLine = lines.indexWhere(
      (line) => line.contains('$versionSolvingFailed.'),
    );
    var start = failureLine;
    while (start > 0 && _explains(lines[start - 1])) {
      start--;
    }
    return VersionConflictException(
      failureLine == -1
          ? _unexplainedConflict
          : lines.sublist(start, failureLine + 1).join(' '),
      _blamedPackage.firstMatch(error)?.group(1),
    );
  }

  /// Whether pub's output [line] is part of its reasoning: neither blank
  /// nor a progress line.
  static bool _explains(String line) =>
      line.isNotEmpty && !line.endsWith(_progressSuffix);
}
