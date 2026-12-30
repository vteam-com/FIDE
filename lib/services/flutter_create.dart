import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';
import 'package:path/path.dart' as p;

/// Runs `flutter create`, which writes a new app's files: a whole project,
/// or, in a folder of its own, those of a platform another project adds.
class FlutterCreate {
  /// Creates the command launched through [_runner].
  const FlutterCreate(this._runner);

  final ProcessRunner _runner;

  /// Creates the app named [name] at [projectPath], whose parent folder
  /// exists, on [platforms]; its identifiers start with [organization]
  /// (Flutter's `com.example` when null), and its packages are resolved
  /// when [getsPackages].
  ///
  /// Throws an [Exception] with the command's stderr when it fails, or
  /// when it takes too long.
  Future<void> run(
    String projectPath, {
    required String name,
    required Iterable<FlutterPlatform> platforms,
    String? organization,
    bool getsPackages = true,
  }) async {
    const action = ProjectStrings.createFlutterProject;
    await _runner
        .runChecked(
          FlutterSdk.executable,
          [
            'create',
            if (!getsPackages) '--no-pub',
            if (organization != null) ...['--org', organization],
            '--project-name',
            name,
            '--platforms',
            platforms.map((platform) => platform.name).join(','),
            projectPath,
          ],
          workingDirectory: p.dirname(projectPath),
          failedAction: action,
        )
        .timeout(
          AppDuration.projectCreateTimeout,
          onTimeout: () => throw Exception(
            AppStrings.failed(
              action,
              ProjectStrings.flutterCreateCommandTimedOut,
            ),
          ),
        );
  }
}
