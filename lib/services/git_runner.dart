import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/tool_version.dart';
import 'package:fide/services/git_porcelain.dart';
import 'package:fide/services/process_runner.dart';

part 'git_runner.git_exception.dart';

/// Runs `git` commands for the Git services (`GitStatusReader`,
/// `GitHistory`, `GitDiffs`, `GitDiffStatsReader`, `GitWorkTree`): a
/// failing mutation throws a [GitException] with git's stderr, a failing
/// read answers null, so each caller picks what it falls back to.
class GitRunner {
  /// Creates a runner launching git through [_process].
  const GitRunner(this._process);

  /// The separator of `-z` output records.
  static const String nul = '\x00';

  final ProcessRunner _process;

  /// The non-empty records of `-z` [output].
  static Set<String> records(String? output) =>
      (output ?? '').split(nul).where((record) => record.isNotEmpty).toSet();

  /// Raw stdout bytes of `git` with [args] in [directory]; null when it
  /// fails or can't run: for binary output such as `git show` of an image.
  Future<Uint8List?> bytesOf(String directory, List<String> args) =>
      _process.bytesOf(DataKeys.git, args, workingDirectory: directory);

  /// Runs `git` with [args] in [directory] and returns its result when it
  /// exits 0.
  ///
  /// Throws a [GitException] naming the command with git's stderr when it
  /// fails, or the error when it can't be started.
  Future<ProcessResult> checked(String directory, List<String> args) =>
      _succeeding(
        args,
        () => _process.run(DataKeys.git, args, workingDirectory: directory),
      );

  /// Whether [file] is tracked in the repository at [directory].
  ///
  /// Deliberately not [succeeds]: when git can't run this throws an
  /// [IOException], so a caller deleting untracked files never mistakes
  /// every file for an untracked one.
  Future<bool> isTracked(String directory, String file) async {
    final result = await _process.run(DataKeys.git, [
      'ls-files',
      '--error-unmatch',
      file,
    ], workingDirectory: directory);
    return result.exitCode == 0;
  }

  /// Runs `git` with [args] in [directory], [input] written to its stdin,
  /// and returns its stdout, trimmed.
  ///
  /// Throws a [GitException] when git fails.
  Future<String> outputWithInput(
    String directory,
    List<String> args,
    String input,
  ) async {
    final result = await _succeeding(
      args,
      () => _process.runWithInput(
        DataKeys.git,
        args,
        input,
        workingDirectory: directory,
      ),
    );
    return result.stdout.toString().trim();
  }

  /// Runs a mutating `git` command with [args] in [directory].
  ///
  /// Throws a [GitException] when git fails.
  Future<void> mutate(String directory, List<String> args) async {
    await checked(directory, args);
  }

  /// Stdout of `git` with [args] in [directory], with [environment] set on
  /// top of the inherited one; null when git fails or can't run.
  Future<String?> outputOf(
    String directory,
    List<String> args, {
    Map<String, String> environment = const {},
  }) => _process.outputOf(
    DataKeys.git,
    args,
    workingDirectory: directory,
    environment: environment,
  );

  /// The line counts per file, a rename's at its new path, of what `git`
  /// with [command], a `diff` or a `show`, tells in [directory], with
  /// [environment] set as [outputOf] sets it; null when git fails or can't
  /// run.
  Future<Map<String, GitDiffStats>?> numstatOf(
    String directory,
    List<String> command, {
    Map<String, String> environment = const {},
  }) async {
    final output = await outputOf(directory, [
      ...command,
      '--numstat',
      '-z',
    ], environment: environment);
    return output == null
        ? null
        : GitDiffStats.parseNumstat(output, recordSeparator: nul);
  }

  /// Paths, relative to [directory], of the files under it that a clone
  /// of its repository carries, or would once they are committed: the
  /// tracked ones and the untracked ones `.gitignore` doesn't leave out;
  /// null when [directory] is in no repository or git can't run.
  Future<Set<String>?> carriedFiles(String directory) async {
    final output = await outputOf(directory, [
      'ls-files',
      '--cached',
      '--others',
      '--exclude-standard',
      '-z',
    ]);
    return output == null ? null : records(output);
  }

  /// Paths, relative to [directory], of the files under it whose content
  /// Git holds no copy of, so deleting them loses it for good: the
  /// untracked ones, those `.gitignore` leaves out included, and the
  /// tracked ones changed since they were staged or committed; null when
  /// [directory] is in no repository or git can't run.
  Future<Set<String>?> uncopiedFiles(String directory) async {
    final untracked = await outputOf(directory, ['ls-files', '--others', '-z']);
    final changed = await outputOf(directory, [
      'diff',
      '--name-only',
      '--relative',
      '-z',
    ]);
    return untracked == null || changed == null
        ? null
        : {...records(untracked), ...records(changed)};
  }

  /// Whether `git` with [args] in [directory] runs and exits 0.
  Future<bool> succeeds(String directory, List<String> args) =>
      _process.succeeds(DataKeys.git, args, workingDirectory: directory);

  /// Installed Git version (e.g. `2.39.3`); null when Git isn't available,
  /// [unknownVersion] when its version output can't be parsed.
  Future<String?> version() async {
    final output = await _process.outputOf(DataKeys.git, [
      '--version',
    ], runInShell: true);
    if (output == null) return null;
    return GitPorcelain.parseVersion(output) ?? unknownVersion;
  }

  /// The result of `git` with [args] as [run] runs it, once it exits 0.
  ///
  /// Throws a [GitException] naming the command, with git's stderr when it
  /// fails, or the error when it can't be started.
  static Future<ProcessResult> _succeeding(
    List<String> args,
    Future<ProcessResult> Function() run,
  ) async {
    final command = '${DataKeys.git} ${args.join(' ')}';
    try {
      final result = await run();
      if (result.exitCode == 0) return result;
      throw GitException(command, '${result.stderr}');
    } on IOException catch (e) {
      throw GitException(command, ReadableError.describe(e));
    }
  }
}
