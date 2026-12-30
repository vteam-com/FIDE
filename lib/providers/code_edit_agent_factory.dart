import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/project_findings.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/providers/project_rename.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/build_checker.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/code_navigator.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/project_command_service.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/services/test_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// Provides the [BuildChecker] the AI agent checks its work with.
final buildCheckerProvider = Provider<BuildChecker>(
  (ref) => BuildChecker(
    ref.watch(dartAnalyzerProvider),
    ref.watch(flutterBuildServiceProvider),
  ),
);

/// Provides the [CodeEditAgentFactory] the AI panel's agents come from,
/// renaming files as the project tree does and keeping the last build's
/// errors in [commandRunnerProvider] ([lastBuildErrorsProvider]).
final codeEditAgentFactoryProvider = Provider<CodeEditAgentFactory>(
  (ref) => CodeEditAgentFactory(
    model: ref.watch(chatModelProvider),
    checker: ref.watch(buildCheckerProvider),
    quickFixes: ref.watch(quickFixRunnerProvider),
    commands: ref.watch(projectCommandServiceProvider),
    files: (root) => ref.read(projectFileStoreProvider(root)),
    documents: ref.watch(openDocumentsProvider.notifier),
    rename: (from, to) async => (await renameInProject(
      ref.read,
      from,
      to,
      isDirectory: ref.read(fileEntryServiceProvider).folderExists(from),
    )).keys,
    renameSymbol:
        (filePath, {required line, required column, required newName}) async =>
            (await renameDeclarationInProject(
              ref.read,
              filePath,
              line: line,
              column: column,
              newName: newName,
            )).keys,
    fixSpelling: (word, correction) async =>
        (await correctSpellingInProject(ref.read, word, correction)).keys,
    platforms: () => ref.read(projectPlatformsProvider.notifier),
    platform: () => ref.read(selectedPlatformProvider),
    navigator: () => ref.read(referenceFinderProvider),
    findings: ref.watch(projectFindingsProvider),
    git: ref.watch(gitDiffsProvider),
    tests: ref.watch(testRunnerProvider),
    onBuildErrors: (errors) =>
        ref.read(commandRunnerProvider.notifier).reportBuildErrors(errors),
  ),
);

/// Makes the [CodeEditAgent]s that edit a project for the AI panel, with
/// the hooks wiring them to FIDE: the files they write reload in the
/// editor, FIDE's quick fixes and the commands it allows run when the
/// model asks, files rename as the project tree does, their work is
/// checked for compile errors and by the tests, and they read the uses
/// the resolved analysis finds, what `dart analyze` and FIDE's own analyses
/// find and what Git says changed.
class CodeEditAgentFactory {
  /// Creates a factory of agents asking [_model], reading, searching and
  /// listing a project's files through [_files], reloading the ones they
  /// write in [_documents], renaming files with [_rename] and declarations
  /// with [_renameSymbol], correcting misspelled words with
  /// [_fixSpelling], adding and removing [_platforms], running
  /// [_quickFixes] and the commands they ask for with [_commands], and
  /// checking their work with [_checker], a build being for the [_platform]
  /// selected, its errors reported to [_onBuildErrors]; they find uses through the project's [_navigator],
  /// read what FIDE's analyses find with [_findings] and what changed with
  /// [_git], and run tests with [_tests].
  CodeEditAgentFactory({
    required this._model,
    required this._checker,
    required this._quickFixes,
    required this._commands,
    required this._files,
    required this._documents,
    required this._rename,
    required this._renameSymbol,
    required this._fixSpelling,
    required this._platforms,
    required this._platform,
    required this._onBuildErrors,
    required this._navigator,
    required this._findings,
    required this._git,
    required this._tests,
  });

  final ChatModel _model;

  final BuildChecker _checker;

  final QuickFixRunner _quickFixes;

  final ProjectCommandService _commands;

  /// The files of the project at a root an agent reads and writes.
  final ProjectFileStore Function(String projectPath) _files;

  final OpenDocumentsNotifier _documents;

  /// Renames the file or folder at the first absolute path to the second,
  /// imports following it, and lists the files it wrote.
  final Future<Iterable<String>> Function(String from, String to) _rename;

  /// Renames the declaration at a line and column of the Dart file at an
  /// absolute path, and its uses, to a new name, and lists the files it
  /// wrote.
  final Future<Iterable<String>> Function(
    String filePath, {
    required int line,
    required int column,
    required String newName,
  })
  _renameSymbol;

  /// Replaces a misspelled word with its correction everywhere, and lists
  /// the files it wrote.
  final SpellingCorrection _fixSpelling;

  /// Adds platforms to the open project and removes them.
  final ProjectPlatformsNotifier Function() _platforms;

  final FlutterPlatform Function() _platform;

  final void Function(String errors) _onBuildErrors;

  /// The open project's resolved analysis; null while none is open.
  final CodeNavigator? Function() _navigator;

  /// What FIDE's analyses find in the open project.
  final ProjectFindings _findings;

  final GitDiffs _git;

  final TestRunner _tests;

  /// An agent that edits the project at [projectPath], reporting each of
  /// its steps to [onStep] and its replies as they stream in to [onText],
  /// checking its work for compile errors, with a build for the platform
  /// selected in the Execute panel when [checksWithBuild] is set, and
  /// running FIDE's quick fixes and the commands it allows when the model
  /// asks; [cancel] stops it and the fixes and commands it runs.
  CodeEditAgent create(
    String projectPath,
    AiCancelToken cancel, {
    required bool checksWithBuild,
    required void Function(String step) onStep,
    required ReplyText onText,
  }) => CodeEditAgent(
    _model,
    files: _files(projectPath),
    cancelToken: cancel,
    hooks: _hooks(
      projectPath,
      cancel,
      checksWithBuild: checksWithBuild,
      onStep: onStep,
      onText: onText,
    ),
  );

  /// Every tool FIDE may offer the model, as the agents offer them, for
  /// the AI panel to list; built, never run, so the project at
  /// [projectPath] may be none.
  SkillCatalog catalog(String projectPath) {
    final hooks = _hooks(
      projectPath,
      AiCancelToken(),
      checksWithBuild: false,
      onStep: (_) {},
      onText: null,
    );
    return AgentSkills(
      AgentFileTools(_files(projectPath), hooks),
      hooks,
    ).catalog;
  }

  /// The hooks of an agent editing the project at [projectPath], stopped
  /// by [cancel]; see [create].
  CodeEditHooks _hooks(
    String projectPath,
    AiCancelToken cancel, {
    required bool checksWithBuild,
    required void Function(String step) onStep,
    required ReplyText? onText,
  }) {
    final platform = _platform();
    return CodeEditHooks(
      onStep: onStep,
      onText: onText,
      onFileWritten: (path) => _documents.reloadWritten([path]),
      // FIDE's own fixes, run without asking, for the model to call
      runQuickFix: (fix) async {
        try {
          final outcome = await _quickFixes.run(
            projectPath,
            fix,
            onProgress: onStep,
            cancel: cancel,
          );
          if (outcome == null) return '${fix.label} was cancelled.';
          await _documents.reloadWritten(outcome.changedFiles);
          return outcome.summary;
        } on Exception catch (e) {
          return '${fix.label} failed: ${ReadableError.describe(e)}';
        }
      },
      // The files a command changes reload like those the agent writes
      runCommand: (command, directory) async {
        final outcome = await _commands.run(
          command,
          projectPath: projectPath,
          directory: directory,
          stop: cancel.whenCancelled,
        );
        if (outcome.changedFiles.isNotEmpty) {
          await _documents.reloadWritten(outcome.changedFiles);
        }
        return outcome.summary;
      },
      // The project tree's rename, which reloads what it writes
      renameFile: _rename,
      // The outline's rename, which reloads what it writes; its refusal,
      // such as a name taken, told to the model
      renameSymbol:
          (path, {required line, required column, required newName}) =>
              _readable(
                () => _renameSymbol(
                  p.join(projectPath, path),
                  line: line,
                  column: column,
                  newName: newName,
                ),
                cancel,
              ),
      // The Spelling card's rename, which reloads what it writes
      fixSpelling: (word, correction) =>
          _readable(() => _fixSpelling(word, correction), cancel),
      // The Run & Debug tab's Add Platform and Remove Platform
      addPlatform: (platform) => _platforms().addForAgent(platform, cancel),
      removePlatform: (platform) => _platforms().removeForAgent(platform),
      checkBuild: () => _checker.compileErrors(
        projectPath,
        platform,
        cancel,
        build: checksWithBuild,
        onBuildErrors: _onBuildErrors,
      ),
      insights: _insights(projectPath, cancel),
    );
  }

  /// What an agent editing the project at [projectPath], stopped by
  /// [cancel], reads beyond its files; see [AgentInsights].
  AgentInsights _insights(String projectPath, AiCancelToken cancel) =>
      AgentInsights(
        findReferences: (path, line, column) => _readable(() async {
          final navigator = _navigator();
          if (navigator == null) throw StateError(AppStrings.noProjectIsOpen);
          return navigator.find(
            filePath: p.join(projectPath, path),
            line: line,
            column: column,
          );
        }, cancel),
        diagnostics: (path) => _readable(
          () => _checker.diagnosticsUnder(projectPath, path, cancel),
          cancel,
        ),
        findings: (kind) => _readable(() => _findings.of(kind), cancel),
        gitChanges: (path) => _git.changesUnder(
          projectPath,
          path,
          commits: AppMetric.aiGitCommitsListed,
        ),
        runTests: (path) => _tests.runCollected(projectPath, path),
      );

  /// What [read] completes with; its failure, unless [cancel] stopped it,
  /// as a [StateError] saying why, which the agent tells the model, which
  /// may then search instead.
  static Future<T> _readable<T>(
    Future<T> Function() read,
    AiCancelToken cancel,
  ) async {
    try {
      return await read();
    } on Exception catch (e) {
      cancel.throwIfCancelled();
      throw StateError(ReadableError.describe(e));
    }
  }
}
