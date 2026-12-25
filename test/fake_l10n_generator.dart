import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/process_runner.dart';

import 'disk_services.dart';

/// `flutter gen-l10n` run without Flutter: counts its runs and does
/// [onGenerate] for each, nothing when not given.
class FakeL10nGenerator extends L10nGenerator {
  /// A generator doing [onGenerate] on each run.
  FakeL10nGenerator({this.onGenerate})
    : super(const ProcessRunner(), arb: diskArb);

  /// What each run does, given the project's path.
  final Future<void> Function(String projectPath)? onGenerate;

  /// How many times the classes were generated.
  int runs = 0;

  @override
  Future<void> generateClasses(String projectPath) async {
    runs++;
    await onGenerate?.call(projectPath);
  }
}
