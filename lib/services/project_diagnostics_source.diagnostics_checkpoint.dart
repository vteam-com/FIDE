import 'package:fide/services/project_diagnostics_source.dart';

/// What a `dart analyze` run had seen of the [ProjectDiagnosticsSource]
/// running as it started, if any: after it, the source's diagnostics
/// stand in for the next run as long as no file it can't read again at
/// once was written since.
class DiagnosticsCheckpoint {
  /// Creates the checkpoint of [source] with [lateWrites] counted.
  const DiagnosticsCheckpoint(this.source, this.lateWrites);

  /// The checkpoint of [source] as it is, null when none runs.
  DiagnosticsCheckpoint.of(ProjectDiagnosticsSource? source)
    : this(source, source?.lateWrites ?? 0);

  /// The source running as the run started, null when none was.
  final ProjectDiagnosticsSource? source;

  /// The [ProjectDiagnosticsSource.lateWrites] of [source] then.
  final int lateWrites;

  /// Whether [current] read again every file written since the run
  /// started: [source] wrote none it couldn't read again since, or
  /// [current] started after it, having read every file as it started,
  /// and none since.
  bool isCurrentFor(ProjectDiagnosticsSource current) =>
      current.lateWrites == (identical(source, current) ? lateWrites : 0);
}
