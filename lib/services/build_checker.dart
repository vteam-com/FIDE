import 'package:fide/models/build_failure.dart';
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

  /// What `dart analyze` finds under [path], a file or folder relative to
  /// the project at [projectPath]; [cancel] stops the analysis.
  ///
  /// Throws when `dart analyze` can't analyze the project.
  Future<List<DartDiagnostic>> diagnosticsUnder(
    String projectPath,
    String path,
    AiCancelToken cancel,
  ) async {
    final analysis = await _analyzer.analyze(
      projectPath,
      stop: cancel.whenCancelled,
    );
    final under = p.join(projectPath, path);
    return [
      for (final diagnostic in analysis.diagnostics)
        if (p.equals(diagnostic.path, under) ||
            p.isWithin(under, diagnostic.path))
          diagnostic,
    ];
  }

  /// The compile errors of the project at [projectPath], one
  /// `path:line: message` per line, empty when there are none, as
  /// `dart analyze` finds them in seconds where a build takes minutes.
  /// When [build] is set, as when fixing a failed build whose errors may
  /// lie outside Dart, a project the analyzer finds no error in is built
  /// for [platform], its errors given to [onBuildErrors]; so is one the
  /// analyzer can't check. A build's errors come back read by code
  /// ([BuildFailure]): without the tool's noise, headed by the platform
  /// project they lie in. [cancel] stops the analysis.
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
            '${diagnostic.location.shownIn(projectPath)}: '
                '${diagnostic.message}',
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
        : (log.errors.isNotEmpty ? log.errors : log.output);
    onBuildErrors(buildErrors);
    // The model reads the errors alone, and where they lie
    final failure = BuildFailure.read(buildErrors, projectPath: projectPath);
    return failure.isEmpty ? buildErrors : failure.forModel;
  }
}
