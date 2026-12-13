import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:path/path.dart' as p;

/// Checks a project for compile errors the way the AI agent needs: with
/// `dart analyze` (seconds) first, building it only when asked to and the
/// analyzer finds no error (a release build takes minutes).
class BuildChecker {
  /// Creates a checker analyzing with [_analyzer] and building with
  /// [_builds].
  const BuildChecker(this._analyzer, this._builds);

  final DartAnalyzer _analyzer;

  final FlutterBuildService _builds;

  /// What `dart analyze` finds under the absolute [path], a file or
  /// folder of the project at [projectPath], for the AI agent: the
  /// errors, then the warnings, then the infos, one `path:line: severity:
  /// message (code)` per line, at most [AppMetric.aiDiagnosticsListed],
  /// the others counted; a line saying so when it finds none. [cancel]
  /// stops the analysis.
  ///
  /// Throws when `dart analyze` can't analyze the project.
  Future<String> diagnosticsUnder(
    String projectPath,
    String path,
    AiCancelToken cancel,
  ) async {
    final analysis = await _analyzer.analyze(
      projectPath,
      stop: cancel.whenCancelled,
    );
    // Errors first, then warnings, then the infos
    const order = [StatusTone.error, StatusTone.warning];
    int rank(DartDiagnostic diagnostic) {
      final index = order.indexOf(diagnostic.tone);
      return index < 0 ? order.length : index;
    }

    final found = [
      for (final diagnostic in analysis.diagnostics)
        if (diagnostic.path == path || p.isWithin(path, diagnostic.path))
          diagnostic,
    ]..sort((a, b) => rank(a) - rank(b));
    final where = p.relative(path, from: projectPath);
    if (found.isEmpty) return 'dart analyze finds no problem in $where.';
    final listed = found.take(AppMetric.aiDiagnosticsListed);
    return [
      for (final diagnostic in listed)
        '${p.relative(diagnostic.path, from: projectPath)}:${diagnostic.line}: '
            '${_severityOf(diagnostic.tone)}: ${diagnostic.message} '
            '(${diagnostic.code})',
      if (found.length > listed.length)
        '… and ${found.length - listed.length} more.',
    ].join('\n');
  }

  /// How `dart analyze` names a finding of [tone].
  static String _severityOf(StatusTone tone) => switch (tone) {
    StatusTone.error => DataKeys.error,
    StatusTone.warning => 'warning',
    _ => 'info',
  };

  /// The compile errors of the project at [projectPath], one
  /// `path:line: message` per line, empty when there are none, as
  /// `dart analyze` finds them in seconds where a build takes minutes.
  /// When [build] is set, as when fixing a failed build whose errors may
  /// lie outside Dart, a project the analyzer finds no error in is built
  /// for [platform], its errors given to [onBuildErrors]; so is one the
  /// analyzer can't check. [cancel] stops the analysis.
  Future<String> compileErrors(
    String projectPath,
    FlutterPlatform platform,
    AiCancelToken cancel, {
    required bool build,
    required void Function(String errors) onBuildErrors,
  }) async {
    try {
      final analysis = await _analyzer.analyze(
        projectPath,
        stop: cancel.whenCancelled,
      );
      final errors = [
        for (final diagnostic in analysis.diagnostics)
          if (diagnostic.tone == StatusTone.error)
            '${p.relative(diagnostic.path, from: projectPath)}:'
                '${diagnostic.line}: ${diagnostic.message}',
      ];
      if (errors.isNotEmpty || !build) return errors.join('\n');
    } on Exception {
      // The build tells, unless the analysis was stopped
      cancel.throwIfCancelled();
    }
    final written = OutputLogChange();
    final exitCode = await _builds.build(
      projectPath,
      platform,
      BuildOutput(onOutput: written.addOutput, onError: written.addError),
    );
    final log = OutputLog.empty.apply(written);
    final buildErrors = exitCode == 0
        ? ''
        : (log.hasErrors ? log.errors : log.output);
    onBuildErrors(buildErrors);
    return buildErrors;
  }
}
