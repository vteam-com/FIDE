import 'dart:io';

import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/local_model_notifier.dart';
import 'package:fide/services/ai_assistant.dart';
import 'package:fide/services/app_icon_fixer.dart';
import 'package:fide/services/app_quit.dart';
import 'package:fide/services/app_updater.dart';
import 'package:fide/services/arb_key_remover.dart';
import 'package:fide/services/arb_migrator.dart';
import 'package:fide/services/arb_service.dart';
import 'package:fide/services/arb_translator.dart';
import 'package:fide/services/asset_categorizer.dart';
import 'package:fide/services/audio_file_service.dart';
import 'package:fide/services/build_artifacts_inspector.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/cocoa_pods_migrator.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/color_contrast_analyzer.dart';
import 'package:fide/services/commit_message_writer.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/desktop_shell.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/file_mover.dart';
import 'package:fide/services/file_system_watcher.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/font_file_loader.dart';
import 'package:fide/services/git_service.dart';
import 'package:fide/services/health_checker.dart';
import 'package:fide/services/l10n_generator.dart';
import 'package:fide/services/locale_files.dart';
import 'package:fide/services/localization_setup.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/ollama_client.dart';
import 'package:fide/services/ollama_installer.dart';
import 'package:fide/services/ollama_model_catalog.dart';
import 'package:fide/services/package_changelog_service.dart';
import 'package:fide/services/package_health_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_analyzer.dart';
import 'package:fide/services/project_categorizer.dart';
import 'package:fide/services/project_command_service.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_creation_service.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:fide/services/project_overview_service.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:fide/services/project_service.dart';
import 'package:fide/services/project_template.dart';
import 'package:fide/services/project_tree_reader.dart';
import 'package:fide/services/pubspec_sorter.dart';
import 'package:fide/services/spelling_analyzer.dart';
import 'package:fide/services/string_constants_extractor.dart';
import 'package:fide/services/string_localizer.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Asks the user for a folder; null when they cancel.
typedef FolderPicker = Future<String?> Function();

/// Finds the user's documents directory.
typedef DocumentsDirectoryFinder = Future<Directory> Function();

/// Provides the [LoginShellEnvironment] the app shares, so the login
/// shell is read once per run: every launched process gets the variables
/// its [LoginShellEnvironment.load] reads.
final loginShellEnvironmentProvider = Provider<LoginShellEnvironment>(
  (_) => LoginShellEnvironment(),
);

/// Provides the [ProcessRunner] every service uses to launch commands, in
/// the login shell's environment; override in tests to fake external
/// tools.
final processRunnerProvider = Provider<ProcessRunner>(
  (ref) => ProcessRunner.withEnvironment(
    ref.read(loginShellEnvironmentProvider).load,
  ),
);

/// Provides the [ProjectFileWalker] services list a project's files with.
final projectFileWalkerProvider = Provider<ProjectFileWalker>(
  (_) => const ProjectFileWalker(),
);

/// The operating system FIDE runs on, as [Platform.operatingSystem]
/// names it; override in tests to drive another platform's behaviour.
final hostOperatingSystemProvider = Provider<String>(
  (_) => Platform.operatingSystem,
);

/// Provides the [DesktopShell] of the platform FIDE runs on, chosen once.
final desktopShellProvider = Provider<DesktopShell>(
  (ref) => DesktopShell.forOperatingSystem(
    ref.read(hostOperatingSystemProvider),
    ref.read(processRunnerProvider),
  ),
);

/// Provides the [ProjectConfigReader] services read a project's pubspec,
/// `l10n.yaml` and platform folders with.
final projectConfigReaderProvider = Provider<ProjectConfigReader>(
  (_) => const ProjectConfigReader(),
);

/// The desktop platform FIDE runs on, which decides what it can build;
/// null on an OS Flutter does not target.
final hostPlatformProvider = Provider<FlutterPlatform?>(
  (ref) => FlutterPlatform.fromId(ref.read(hostOperatingSystemProvider)),
);

/// Provides the shared [GitService]; override in tests to stub Git commands.
final gitServiceProvider = Provider<GitService>(
  (ref) => GitService(
    ref.read(processRunnerProvider),
    reader: ref.read(fileContentReaderProvider),
    entries: ref.read(fileEntryServiceProvider),
  ),
);

/// Provides the HTTP client network services send requests through;
/// override in tests with a `MockClient`.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Provides the [PackageChangelogService] reading what a package's
/// releases changed, from the pub cache or pub.dev.
final packageChangelogServiceProvider = Provider<PackageChangelogService>(
  (ref) => PackageChangelogService(ref.read(httpClientProvider)),
);

/// Provides the [PackageHealthService] reading how sound a project's
/// packages are, from the pub cache and pub.dev.
final packageHealthServiceProvider = Provider<PackageHealthService>(
  (ref) => PackageHealthService(ref.read(httpClientProvider)),
);

/// Provides the [AppUpdater] keeping FIDE up to date; null in a debug or
/// profile build, as when FIDE runs from its source code, which Git
/// updates.
final appUpdaterProvider = Provider<AppUpdater?>(
  (ref) => kReleaseMode
      ? AppUpdater.forOperatingSystem(
          ref.read(hostOperatingSystemProvider),
          ref.read(httpClientProvider),
          ref.read(processRunnerProvider),
          executable: Platform.resolvedExecutable,
          processId: pid,
        )
      : null,
);

/// Quits FIDE, as [quitApp] does; override in tests, which can't exit.
final quitAppProvider = Provider<Future<void> Function()>((_) => quitApp);

/// FIDE's version, such as `1.2.0`, as its build names it.
final appVersionProvider = FutureProvider<String>(
  (_) async => (await PackageInfo.fromPlatform()).version,
);

/// Provides the shared [OllamaModelCatalog], which picks the local model
/// and says whether it can call tools: it prefers the model picked in
/// [localModelProvider].
final ollamaModelCatalogProvider = Provider<OllamaModelCatalog>((ref) {
  final catalog = OllamaModelCatalog(ref.read(httpClientProvider));
  ref.listen(
    localModelProvider,
    (_ /*previous*/, tag) => catalog.preferred = tag,
    fireImmediately: true,
  );
  return catalog;
});

/// Provides the shared [OllamaClient], asking the model
/// [ollamaModelCatalogProvider] picks, which starts Ollama when it is
/// stopped, so every AI feature works whether the AI panel was opened or
/// not.
final ollamaClientProvider = Provider<OllamaClient>((ref) {
  final client = OllamaClient.withModels(
    ref.read(ollamaModelCatalogProvider),
    ref.read(httpClientProvider),
    startServer: ref.read(ollamaInstallerProvider).startIfStopped,
  );
  ref.onDispose(client.dispose);
  return client;
});

/// Provides the [ChatModel] every AI feature asks; override in tests with
/// a fake model.
final chatModelProvider = Provider<ChatModel>(
  (ref) => ref.read(ollamaClientProvider),
);

/// Provides the [AiAssistant] answering the AI panel's suggestions and
/// reviews.
final aiAssistantProvider = Provider<AiAssistant>(
  (ref) => AiAssistant(ref.read(chatModelProvider)),
);

/// Provides the [CommitMessageWriter] behind the Git panel's AI commit
/// message.
final commitMessageWriterProvider = Provider<CommitMessageWriter>(
  (ref) => CommitMessageWriter(ref.read(chatModelProvider)),
);

/// Provides the [ProjectTemplate] scaffolding the new-project wizard's
/// starter files.
final projectTemplateProvider = Provider<ProjectTemplate>(
  (ref) => ProjectTemplate(ref.read(chatModelProvider)),
);

/// Provides the [CodeReview] that runs fcheck for the AI reviews, the
/// overview and the quick fixes.
final codeReviewProvider = Provider<CodeReview>((_) => const CodeReview());

/// Provides the [DartAnalyzer] running `dart analyze` for the project's
/// quality.
final dartAnalyzerProvider = Provider<DartAnalyzer>(
  (ref) => DartAnalyzer(
    ref.read(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Provides the [ProjectCommandService] running the commands the AI agent
/// asks for, `dart` being the one bundled with Flutter.
final projectCommandServiceProvider = Provider<ProjectCommandService>(
  (ref) => ProjectCommandService(
    ref.read(processRunnerProvider),
    ref.read(projectFileWalkerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Provides the [OllamaInstaller] that installs and starts the local model.
final ollamaInstallerProvider = Provider<OllamaInstaller>(
  (ref) => OllamaInstaller(
    ref.read(processRunnerProvider),
    operatingSystem: ref.read(hostOperatingSystemProvider),
  ),
);

/// Provides the [L10nGenerator] running `flutter gen-l10n` for every
/// service that rewrites ARB files.
final l10nGeneratorProvider = Provider<L10nGenerator>(
  (ref) => L10nGenerator(
    ref.read(processRunnerProvider),
    arb: ref.read(arbServiceProvider),
  ),
);

/// Provides the shared [LocalizationSetup] for project l10n setup.
final localizationSetupProvider = Provider<LocalizationSetup>(
  (ref) => LocalizationSetup(
    ref.read(processRunnerProvider),
    ref.read(projectConfigReaderProvider),
    ref.read(l10nGeneratorProvider),
    localeFiles: ref.read(localeFilesProvider),
    files: ref.read(fileContentReaderProvider),
    entries: ref.read(fileEntryServiceProvider),
    walker: ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [LocaleFiles] that write and remove a project's locale
/// files.
final localeFilesProvider = Provider<LocaleFiles>(
  (ref) => LocaleFiles(
    arb: ref.read(arbServiceProvider),
    entries: ref.read(fileEntryServiceProvider),
  ),
);

/// Provides the [StringLocalizer] behind the Localize Strings quick fix.
final stringLocalizerProvider = Provider<StringLocalizer>(
  (ref) => StringLocalizer(
    ref.read(projectConfigReaderProvider),
    ref.read(l10nGeneratorProvider),
    ref.read(codeFormatterProvider),
    arb: ref.read(arbServiceProvider),
  ),
);

/// Provides the [ArbMigrator] behind the Migrate to ARB quick fix.
final arbMigratorProvider = Provider<ArbMigrator>(
  (ref) => ArbMigrator(
    ref.read(dartAnalyzerProvider),
    ref.read(projectConfigReaderProvider),
    ref.read(l10nGeneratorProvider),
    ref.read(codeFormatterProvider),
    arb: ref.read(arbServiceProvider),
    walker: ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [ArbKeyRemover] behind the Remove Unused Keys quick fix.
final arbKeyRemoverProvider = Provider<ArbKeyRemover>(
  (ref) => ArbKeyRemover(
    ref.read(projectConfigReaderProvider),
    ref.read(l10nGeneratorProvider),
    arb: ref.read(arbServiceProvider),
  ),
);

/// Provides the [ArbTranslator] behind Translate with AI and the
/// Localization panel's per-key translation.
final arbTranslatorProvider = Provider<ArbTranslator>(
  (ref) => ArbTranslator(
    ref.read(chatModelProvider),
    ref.read(projectConfigReaderProvider),
    ref.read(l10nGeneratorProvider),
    arb: ref.read(arbServiceProvider),
  ),
);

/// Provides the [StringConstantsExtractor] behind the Make string
/// constants quick fix.
final stringConstantsExtractorProvider = Provider<StringConstantsExtractor>(
  (ref) => StringConstantsExtractor(
    ref.read(codeFormatterProvider),
    ref.read(projectConfigReaderProvider),
  ),
);

/// Provides the [FlutterBuildService] that runs build, clean and pod commands.
final flutterBuildServiceProvider = Provider<FlutterBuildService>(
  (ref) => FlutterBuildService(ref.read(processRunnerProvider)),
);

/// Provides the [TestSuiteInspector] the Test panel finds tests with.
final testSuiteInspectorProvider = Provider<TestSuiteInspector>(
  (ref) => TestSuiteInspector(ref.read(projectFileWalkerProvider)),
);

/// Provides the [TestRunner] behind the Test panel's actions.
final testRunnerProvider = Provider<TestRunner>(
  (ref) => TestRunner(
    ref.read(flutterBuildServiceProvider),
    ref.read(testSuiteInspectorProvider),
  ),
);

/// Provides the [BuildArtifactsInspector] the Execute panel reads build
/// output with.
final buildArtifactsInspectorProvider = Provider<BuildArtifactsInspector>(
  (_) => const BuildArtifactsInspector(),
);

/// Provides the [AppIconFixer] behind the App Icons view's fixes.
final appIconFixerProvider = Provider<AppIconFixer>(
  (ref) => AppIconFixer(ref.read(projectConfigReaderProvider)),
);

/// Provides the [CodeFormatter] behind the editor's Format action.
final codeFormatterProvider = Provider<CodeFormatter>(
  (ref) => CodeFormatter(
    ref.read(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
  ),
);

/// Provides the [AudioFileService] the audio editor loads and saves sounds
/// with.
final audioFileServiceProvider = Provider<AudioFileService>(
  (ref) => AudioFileService(ref.read(processRunnerProvider)),
);

/// Provides the [FileContentReader] that loads files as text for the
/// editor and the outline.
final fileContentReaderProvider = Provider<FileContentReader>(
  (_) => const FileContentReader(),
);

/// Provides the [FileMover] the File Layout review moves files with,
/// reading them as the editor does.
final fileMoverProvider = Provider<FileMover>(
  (ref) => FileMover(
    reader: ref.read(fileContentReaderProvider),
    listDartFiles: ref.read(projectFileWalkerProvider).dartFiles,
  ),
);

/// Provides the [FileEntryService] the tree panels create, rename and delete
/// entries with.
final fileEntryServiceProvider = Provider<FileEntryService>(
  (_) => const FileEntryService(),
);

/// Provides the [ColorContrastAnalyzer] behind the color contrast issue of
/// the project's quality.
final colorContrastAnalyzerProvider = Provider<ColorContrastAnalyzer>(
  (_) => const ColorContrastAnalyzer(),
);

/// Provides the [SpellingAnalyzer] behind the Spelling card: FIDE's own
/// check, a testing ground before fCheck may take it.
final spellingAnalyzerProvider = Provider<SpellingAnalyzer>(
  (_) => const SpellingAnalyzer(),
);

/// Provides the [HealthChecker] behind the health issues of the project's
/// quality.
final healthCheckerProvider = Provider<HealthChecker>(
  (ref) => HealthChecker(ref.read(projectFileWalkerProvider)),
);

/// Provides the [ProjectAnalyzer] that computes Info panel metrics.
final projectAnalyzerProvider = Provider<ProjectAnalyzer>(
  (ref) => ProjectAnalyzer(
    ref.read(projectConfigReaderProvider),
    ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [ProjectCreationService] the new-project wizard runs.
final projectCreationServiceProvider = Provider<ProjectCreationService>(
  (ref) => ProjectCreationService(
    ref.read(processRunnerProvider),
    ref.read(gitServiceProvider),
    ref.read(localizationSetupProvider),
    ref.read(l10nGeneratorProvider),
    ref.read(projectTemplateProvider),
    config: ref.read(projectConfigReaderProvider),
    arb: ref.read(arbServiceProvider),
  ),
);

/// Provides the [ProjectMaintenanceService] for dependency and cleanup chores.
final projectMaintenanceServiceProvider = Provider<ProjectMaintenanceService>(
  (ref) => ProjectMaintenanceService(
    ref.read(processRunnerProvider),
    config: ref.read(projectConfigReaderProvider),
  ),
);

/// Provides the [FlutterSdk] probe for the installed Flutter and Dart versions.
final flutterSdkProvider = Provider<FlutterSdk>(
  (ref) => FlutterSdk(ref.read(processRunnerProvider)),
);

/// The Dart tool bundled with Flutter, resolved once for every tool that
/// launches `dart`.
final bundledDartProvider = FutureProvider<String>(
  (ref) async => FlutterSdk.dartIn(await ref.read(dartSdkPathProvider.future)),
);

/// Root of the Dart SDK bundled with Flutter, looked up once per session
/// (each lookup runs `flutter --version`); null when Flutter isn't found.
/// Analyses read it through [requireDartSdkPath].
final dartSdkPathProvider = FutureProvider<String?>(
  (ref) => ref.read(flutterSdkProvider).dartSdkPath(),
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

/// Provides the shared [ArbService] for reading and writing ARB files.
final arbServiceProvider = Provider<ArbService>(
  (ref) => ArbService(
    ref.read(projectConfigReaderProvider),
    ref.read(fileContentReaderProvider),
    ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [CocoaPodsMigrator] moving iOS and macOS apps to Swift
/// Package Manager.
final cocoaPodsMigratorProvider = Provider<CocoaPodsMigrator>(
  (ref) => CocoaPodsMigrator(
    ref.read(processRunnerProvider),
    ref.read(projectConfigReaderProvider),
    ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [ProjectOverviewService] behind the center panel's project
/// overview.
final projectOverviewServiceProvider = Provider<ProjectOverviewService>(
  (ref) => ProjectOverviewService(
    ref.read(codeReviewProvider),
    ref.read(arbServiceProvider),
    ref.read(projectConfigReaderProvider),
    ref.read(cocoaPodsMigratorProvider),
  ),
);

/// Provides how `ProjectService` loads a project's file tree; tests override
/// it with [loadProjectTreeInline].
final projectTreeLoaderProvider = Provider<ProjectTreeLoader>(
  (_) => loadProjectTreeInIsolate,
);

/// Parent directory the new-project wizard starts in; null means the user's
/// documents directory.
final newProjectParentDirectoryProvider = Provider<String?>((_) => null);

/// Provides the [FolderPicker] the Open Project actions ask for a folder
/// with; override in tests to answer without a dialog.
final folderPickerProvider = Provider<FolderPicker>((_) => _pickFolderPath);

/// Shows the platform's folder picker and returns the chosen folder's path;
/// null when the user cancels. On desktop the picker answers with a `file`
/// URI, whose path FIDE works with.
Future<String?> _pickFolderPath() async =>
    (await FilePicker.pickDirectory())?.toFilePath();

/// Provides the [DocumentsDirectoryFinder] the new-project wizard starts
/// in without a configured parent; override in tests to skip the platform.
final documentsDirectoryProvider = Provider<DocumentsDirectoryFinder>(
  (_) => getApplicationDocumentsDirectory,
);

/// Provides the [ProjectTreeReader] panels and the watcher read folders
/// with.
final projectTreeReaderProvider = Provider<ProjectTreeReader>(
  (_) => const ProjectTreeReader(),
);

/// Provides the [ProjectSearchService] behind the Search panel.
final projectSearchServiceProvider = Provider<ProjectSearchService>(
  (ref) => ProjectSearchService(reader: ref.read(fileContentReaderProvider)),
);

/// Provides the [ProjectCategorizer] behind the Organized view.
final projectCategorizerProvider = Provider<ProjectCategorizer>(
  (ref) => ProjectCategorizer(
    ref.read(projectTreeReaderProvider),
    ref.read(assetCategorizerProvider),
    contents: ref.read(fileContentReaderProvider),
    entries: ref.read(fileEntryServiceProvider),
  ),
);

/// Provides the [PubspecSorter] behind the Sort Dependencies quick fix.
final pubspecSorterProvider = Provider<PubspecSorter>(
  (ref) => PubspecSorter(
    files: ref.read(fileContentReaderProvider),
    walker: ref.read(projectFileWalkerProvider),
  ),
);

/// Provides the [FontFileLoader] the font preview registers font files
/// with, keeping the families registered for the whole session.
final fontFileLoaderProvider = Provider<FontFileLoader>(
  (ref) => FontFileLoader(
    reader: ref.read(fileContentReaderProvider),
    entries: ref.read(fileEntryServiceProvider),
  ),
);

/// Provides the [AssetCategorizer] grouping the Organized view's assets.
final assetCategorizerProvider = Provider<AssetCategorizer>(
  (ref) => AssetCategorizer(
    ref.read(projectTreeReaderProvider),
    ref.read(projectConfigReaderProvider),
  ),
);

/// Provides the [FileSystemWatcher] used for incremental project tree updates.
final fileSystemWatcherProvider = Provider<FileSystemWatcher>((ref) {
  final watcher = FileSystemWatcher(
    reader: ref.read(projectTreeReaderProvider),
  );
  ref.onDispose(watcher.dispose);
  return watcher;
});
