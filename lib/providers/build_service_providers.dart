/// The providers of the Flutter and Dart SDK tools: builds, tests, `dart
/// analyze`, formatting and the project's commands.
library;

import 'package:fide/providers/git_service_providers.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/affected_test_runner.dart';
import 'package:fide/services/app_icon_fixer.dart';
import 'package:fide/services/app_identifier_reader.dart';
import 'package:fide/services/build_artifacts_inspector.dart';
import 'package:fide/services/build_fixer.dart';
import 'package:fide/services/cocoa_pods_migrator.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/flutter_create.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/platform_editor.dart';
import 'package:fide/services/project_command_service.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [DartAnalyzer] running `dart analyze` for the project's
/// quality.
final dartAnalyzerProvider = Provider<DartAnalyzer>(
  (ref) => DartAnalyzer(
    ref.watch(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Provides the [ProjectCommandService] running the commands the AI agent
/// asks for, `dart` being the one bundled with Flutter.
final projectCommandServiceProvider = Provider<ProjectCommandService>(
  (ref) => ProjectCommandService(
    ref.watch(processRunnerProvider),
    ref.watch(projectFileWalkerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Runs the fixes of the failed builds whose cause code knows.
final buildFixerProvider = Provider<BuildFixer>(
  (ref) => BuildFixer(
    ref.watch(processRunnerProvider),
    ref.watch(desktopShellProvider),
  ),
);

/// Provides the [PlatformEditor] adding platforms to a project and
/// removing them.
final platformEditorProvider = Provider<PlatformEditor>((ref) {
  final config = ref.watch(projectConfigReaderProvider);
  return PlatformEditor(
    FlutterCreate(ref.watch(processRunnerProvider)),
    ref.watch(gitRunnerProvider),
    identifiers: AppIdentifierReader(config),
    config: config,
    entries: ref.watch(fileEntryServiceProvider),
    maintenance: ref.watch(projectMaintenanceServiceProvider),
  );
});

/// Provides the [FlutterBuildService] that runs build, clean and pod commands.
final flutterBuildServiceProvider = Provider<FlutterBuildService>(
  (ref) => FlutterBuildService(ref.watch(processRunnerProvider)),
);

/// Provides the [TestSuiteInspector] the Test panel finds tests with.
final testSuiteInspectorProvider = Provider<TestSuiteInspector>(
  (ref) => TestSuiteInspector(ref.watch(projectFileWalkerProvider)),
);

/// Provides the [TestRunner] behind the Test panel's actions.
final testRunnerProvider = Provider<TestRunner>(
  (ref) => TestRunner(
    ref.watch(flutterBuildServiceProvider),
    ref.watch(testSuiteInspectorProvider),
  ),
);

/// Provides the [AffectedTestRunner] behind the Test panel's Run Affected
/// Tests.
final affectedTestRunnerProvider = Provider<AffectedTestRunner>(
  (ref) => AffectedTestRunner(
    ref.watch(testRunnerProvider),
    ref.watch(gitStatusReaderProvider),
  ),
);

/// Provides the [BuildArtifactsInspector] the Execute panel reads build
/// output with.
final buildArtifactsInspectorProvider = Provider<BuildArtifactsInspector>(
  (_) => const BuildArtifactsInspector(),
);

/// Provides the [AppIconFixer] behind the App Icons view's fixes.
final appIconFixerProvider = Provider<AppIconFixer>(
  (ref) => AppIconFixer(ref.watch(projectConfigReaderProvider)),
);

/// Provides the [CodeFormatter] behind the editor's Format action.
final codeFormatterProvider = Provider<CodeFormatter>(
  (ref) => CodeFormatter(
    ref.watch(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Provides the [ProjectMaintenanceService] for dependency and cleanup chores.
final projectMaintenanceServiceProvider = Provider<ProjectMaintenanceService>(
  (ref) => ProjectMaintenanceService(
    ref.watch(processRunnerProvider),
    config: ref.watch(projectConfigReaderProvider),
  ),
);

/// Provides the [FlutterSdk] probe for the installed Flutter and Dart versions.
final flutterSdkProvider = Provider<FlutterSdk>(
  (ref) => FlutterSdk(ref.watch(processRunnerProvider)),
);

/// The Dart tool bundled with Flutter, resolved once for every tool that
/// launches `dart`.
final bundledDartProvider = FutureProvider<String>(
  (ref) async => FlutterSdk.dartIn(await ref.watch(dartSdkPathProvider.future)),
);

/// Root of the Dart SDK bundled with Flutter, looked up once per session
/// (each lookup runs `flutter --version`); null when Flutter isn't found.
/// Analyses read it through [requireDartSdkPath].
final dartSdkPathProvider = FutureProvider<String?>(
  (ref) => ref.watch(flutterSdkProvider).dartSdkPath(),
);

/// The root of the Dart SDK bundled with Flutter, as [dartSdkPathProvider]
/// finds it; throws a [FlutterSdkNotFoundException] when Flutter isn't
/// found, looking again on the next call, in case it was installed
/// meanwhile.
Future<String> requireDartSdkPath(Ref ref) async {
  final path = await ref.read(dartSdkPathProvider.future);
  if (path != null) return path;
  if (ref.mounted) ref.invalidate(dartSdkPathProvider);
  throw const FlutterSdkNotFoundException();
}

/// Provides the [CocoaPodsMigrator] moving iOS and macOS apps to Swift
/// Package Manager.
final cocoaPodsMigratorProvider = Provider<CocoaPodsMigrator>(
  (ref) => CocoaPodsMigrator(
    ref.watch(processRunnerProvider),
    ref.watch(projectConfigReaderProvider),
    ref.watch(projectFileWalkerProvider),
  ),
);

/// Provides the [DartFixer] behind the quick fixes `dart fix` applies.
final dartFixerProvider = Provider<DartFixer>(
  (ref) => DartFixer(
    ref.read(processRunnerProvider),
    ref.read(codeFormatterProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);
