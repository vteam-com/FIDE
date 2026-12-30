part of 'quick_fix_handler.dart';

/// What a [QuickFixHandler] works from: the project, its fresh analysis,
/// made only when the handler asks for it, and the caller's hooks.
class QuickFixRequest {
  /// Creates the request to fix the project at [projectPath], analyzed by
  /// `analyze` the first time [metrics] is asked for.
  QuickFixRequest({
    required this.projectPath,
    required this._analyze,
    required this.confirm,
    this.onProgress,
    this.cancel,
    this.onFileStart,
    this.onFilesDone,
    this.analyzerOnly = false,
  });

  /// Whether to fix only what `dart analyze` reports, as a request to fix
  /// its warnings asks, leaving what fCheck alone finds.
  final bool analyzerOnly;

  /// Receives the absolute path of each file the fix starts changing.
  final void Function(String path)? onFileStart;

  /// Receives the absolute paths of the files the fix is done with,
  /// changed when succeeded is true, left as they were when false.
  final void Function(Iterable<String> paths, {required bool succeeded})?
  onFilesDone;

  /// Root of the project to fix.
  final String projectPath;

  /// Asks the user to confirm the fix, explained by the message; true
  /// when the fix runs unasked.
  final Future<bool> Function(String message) confirm;

  /// Receives each long step, such as a batch of translations.
  final void Function(String)? onProgress;

  /// Stops the fix's model requests.
  final AiCancelToken? cancel;

  /// Analyzes the project, for [metrics].
  final Future<fcheck.ProjectMetrics> Function() _analyze;

  /// The analysis [metrics] made, shared by its later calls.
  Future<fcheck.ProjectMetrics>? _metrics;

  /// fCheck's fresh analysis of the project, made on the first call and
  /// shared by the later ones, so a fix reading none costs none.
  Future<fcheck.ProjectMetrics> metrics() => _metrics ??= _analyze();
}
