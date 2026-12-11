import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/project_rename.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/build_checker.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/project_command_service.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    reader: ref.watch(fileContentReaderProvider),
    searcher: ref.watch(projectSearchServiceProvider),
    walker: ref.watch(projectFileWalkerProvider),
    documents: ref.watch(openDocumentsProvider.notifier),
    rename: (from, to) async => (await renameInProject(
      ref.read,
      from,
      to,
      isDirectory: ref.read(fileEntryServiceProvider).folderExists(from),
    )).keys,
    platform: () => ref.read(selectedPlatformProvider),
    onBuildErrors: (errors) =>
        ref.read(commandRunnerProvider.notifier).reportBuildErrors(errors),
  ),
);

/// Makes the [CodeEditAgent]s that edit a project for the AI panel, with
/// the hooks wiring them to FIDE: the files they write reload in the
/// editor, FIDE's quick fixes and the commands it allows run when the
/// model asks, files rename as the project tree does, and their work is
/// checked for compile errors.
class CodeEditAgentFactory {
  /// Creates a factory of agents asking [_model], reading files with
  /// [_reader], searching them with [_searcher], listing them with
  /// [_walker], reloading the ones they write in [_documents], renaming
  /// files with [_rename], running [_quickFixes] and the commands they ask
  /// for with [_commands], and checking their work with [_checker], a
  /// build being for the [_platform] selected, its errors reported to
  /// [_onBuildErrors].
  CodeEditAgentFactory({
    required this._model,
    required this._checker,
    required this._quickFixes,
    required this._commands,
    required this._reader,
    required this._searcher,
    required this._walker,
    required this._documents,
    required this._rename,
    required this._platform,
    required this._onBuildErrors,
  });

  final ChatModel _model;

  final BuildChecker _checker;

  final QuickFixRunner _quickFixes;

  final ProjectCommandService _commands;

  final FileContentReader _reader;

  final ProjectSearchService _searcher;

  final ProjectFileWalker _walker;

  final OpenDocumentsNotifier _documents;

  /// Renames the file or folder at the first absolute path to the second,
  /// imports following it, and lists the files it wrote.
  final Future<Iterable<String>> Function(String from, String to) _rename;

  final FlutterPlatform Function() _platform;

  final void Function(String errors) _onBuildErrors;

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

  /// The files of the project at [projectPath] an agent reads and writes.
  ProjectFileStore _files(String projectPath) => ProjectFileStore(
    projectPath,
    reader: _reader,
    searcher: _searcher,
    walker: _walker,
  );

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
      checkBuild: () => _checker.compileErrors(
        projectPath,
        platform,
        cancel,
        build: checksWithBuild,
        onBuildErrors: _onBuildErrors,
      ),
    );
  }
}
