import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';

/// Generates a project's localization classes with `flutter gen-l10n`.
class L10nGenerator {
  final ProcessRunner _runner;

  final ArbService _arb;

  /// Creates a generator launching `flutter` through [_runner] and
  /// writing the template ARB file with [arb].
  const L10nGenerator(this._runner, {required this._arb});

  /// Runs `flutter gen-l10n` in the project at [projectPath], throwing with
  /// the tool's stderr on failure.
  Future<void> generateClasses(String projectPath) async {
    await _runner.runChecked(
      FlutterSdk.executable,
      [DataKeys.genL10n],
      workingDirectory: projectPath,
      failedAction: LocalizationStrings.generateLocalizationClassesAction,
    );
  }

  /// Writes [arb] as the template ARB file of the project at
  /// [projectPath], whose gen-l10n settings are [config], then generates
  /// the classes again so its new keys can be looked up.
  Future<void> writeTemplate(
    String projectPath,
    L10nConfig config,
    Map<String, dynamic> arb,
  ) async {
    await _arb.write(config.templatePathIn(projectPath), arb);
    await generateClasses(projectPath);
  }

  /// What [check] returns once the template ARB file of the project at
  /// [projectPath], whose gen-l10n settings are [config], holds [arb] and
  /// the classes are generated from it, as code looking up new keys
  /// needs to compile; when [check] throws, puts the template and the
  /// classes back.
  Future<T> withTemplate<T>(
    String projectPath,
    L10nConfig config,
    Map<String, dynamic> arb,
    Future<T> Function() check,
  ) async {
    final template = await FileSnapshot.take([
      config.templatePathIn(projectPath),
    ]);
    await writeTemplate(projectPath, config, arb);
    try {
      return await check();
    } on Exception {
      await template.restore();
      await generateClasses(projectPath);
      rethrow;
    }
  }
}
