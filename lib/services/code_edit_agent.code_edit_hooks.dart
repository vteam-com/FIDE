part of 'code_edit_agent.dart';

/// Replaces the misspelled `word` with `correction` everywhere in the
/// project, completing with the absolute paths of the files written.
typedef SpellingCorrection = Future<Iterable<String>> Function(
  String word,
  String correction,
);

/// Adds a platform to the project, or removes it, completing with how it
/// went for the model; throws a [StateError] saying why when it can't.
typedef PlatformChange = Future<String> Function(FlutterPlatform platform);

/// Runs a FIDE quick fix on the project, completing with its outcome for
/// the model; with `analyzerOnly`, only on what `dart analyze` reports.
typedef QuickFixRun = Future<String> Function(
  QuickFix fix, {
  bool analyzerOnly,
});

/// Callbacks a [CodeEditAgent] runs as it works, so the caller can show
/// progress, refresh what the edits touch and rebuild the project.
class CodeEditHooks {
  /// Receives a one-line description of each skill the model runs,
  /// starting with the skill's icon.
  final void Function(String) onStep;

  /// Receives the text of the model's reply in progress as it streams
  /// in; null when nothing shows it.
  final ReplyText? onText;

  /// Runs after a skill writes the file at this absolute path.
  final Future<void> Function(String path) onFileWritten;

  /// Checks the project for compile errors, building it when the caller
  /// needs to; completes with the errors, empty when there are none.
  final Future<String> Function() checkBuild;

  /// Fixes by code the compile errors having a single right fix; throws a
  /// [StateError] saying why when it can't look for them. Null when the
  /// caller fixes none, every error then left to the model.
  final Future<CompileFixResult> Function()? fixCompileErrors;

  /// Runs a FIDE quick fix on the project and completes with its outcome
  /// for the model; null when the caller offers none.
  final QuickFixRun? runQuickFix;

  /// Runs a command in the absolute folder given, inside the project, and
  /// completes with how it went for the model; null when the caller runs
  /// none.
  final Future<String> Function(ProjectCommand command, String directory)?
  runCommand;

  /// Renames or moves the file or folder at the first absolute path to
  /// the second, both inside the project, as the project tree does: every
  /// import, export and part naming a Dart file it moves follows it.
  /// Completes with the absolute paths of the files it wrote; throws a
  /// [StateError] or [FileSystemException] when it can't. Null when the
  /// caller renames none.
  final Future<Iterable<String>> Function(String from, String to)? renameFile;

  /// Renames the declaration starting at a line and column (from 1) of a
  /// Dart file, by path relative to the project root, and every use of
  /// it, to a new name, through the project's resolved analysis, checked
  /// to compile. Completes with the absolute paths of the files it wrote;
  /// throws a [StateError] or [FormatException] saying why it can't. Null
  /// when the caller renames none.
  final SymbolRename? renameSymbol;

  /// Replaces a misspelled word with its correction everywhere in the
  /// project's code and text, as the Spelling card's Rename does. Completes
  /// with the absolute paths of the files it wrote; throws a [StateError]
  /// saying why it can't. Null when the caller corrects none.
  final SpellingCorrection? fixSpelling;

  /// Adds a platform to the project, as the Run & Debug tab's Add Platform
  /// does; null when the caller adds none.
  final PlatformChange? addPlatform;

  /// Removes a platform from the project, as the Run & Debug tab's Remove
  /// Platform does, but only one Git brings back whole, as nobody is asked;
  /// null when the caller removes none.
  final PlatformChange? removePlatform;

  /// What the agent reads of the project beyond its files: uses,
  /// diagnostics, FIDE's findings, Git changes and test runs. Null when the caller reads
  /// none of them.
  final AgentInsights? insights;

  /// Creates hooks from the caller's callbacks.
  const CodeEditHooks({
    required this.onStep,
    required this.onFileWritten,
    required this.checkBuild,
    this.fixCompileErrors,
    this.runQuickFix,
    this.runCommand,
    this.renameFile,
    this.renameSymbol,
    this.fixSpelling,
    this.addPlatform,
    this.removePlatform,
    this.onText,
    this.insights,
  });
}
