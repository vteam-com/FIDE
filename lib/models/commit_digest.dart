import 'dart:math';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_declaration_line.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/generated_files.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/models/unified_diff.dart';

part 'commit_digest.change_matcher.dart';
part 'commit_digest.digest_formatter.dart';
part 'commit_digest.test_changes.dart';

/// What the model reads of the changes a commit records, worked out by
/// code so a change of any size keeps its meaning within [maxChars]: the
/// files changed, the documentation added, the declarations added and
/// removed with the first sentence of their documentation, the
/// declarations renamed, the code moved unchanged, the tests added and
/// removed by name, then as much of the rest of the diff of each file as
/// the rest of the budget holds, shared between them.
///
/// The files a tool writes ([GeneratedFiles]: a coverage report, a lock
/// file, generated code) are only named, last: an 816-line coverage
/// report read as code made the model write "Update coverage report" for
/// a commit adding tests. A change mostly adding tests says so first.
///
/// The head of a large diff is the first few files only, often the
/// least telling; this digest reads the whole of it. Code moved is told
/// as moved, never as code removed and added: read as added, a class
/// moved into the file of its widget reads as a new feature.
///
/// The diff is read by [UnifiedDiff], its moves and renames found by
/// `_ChangeMatcher`, and its [text] written by `_DigestFormatter`.
class CommitDigest {
  /// Digests [changes], `git diff --stat` followed by the unified diff,
  /// for a model reading at most [maxChars].
  CommitDigest(String changes, {required this.maxChars})
    : _diff = UnifiedDiff(changes) {
    for (final file in _diff.files) {
      (GeneratedFiles.isWrittenByTool(file.path) ? _toolWritten : _handWritten)
          .add(file);
    }
    _matches = _ChangeMatcher(_handWritten);
    int addedIn(Iterable<FileDiff> files) =>
        files.fold(0, (sum, file) => sum + file.added.length);
    final testLines = addedIn(_handWritten.where(_TestChanges.isTest));
    mostlyAddsTests =
        testLines > 0 && testLines >= addedIn(_handWritten) * _mostlyTestsShare;
  }

  /// Share of the hand-written lines added that, when tests, makes the
  /// change mostly tests: high, as a feature often comes with as many
  /// lines of tests as of code.
  static const double _mostlyTestsShare = 0.8;

  /// The most the model reads.
  final int maxChars;

  /// Whether most of the lines the change writes by hand are tests, at
  /// least [_mostlyTestsShare] of them.
  late final bool mostlyAddsTests;

  /// How many more lines of code the tests run by the coverage report the
  /// change writes again, fewer when negative; 0 without one.
  late final int linesRunGained = _TestChanges.linesRunGained(_toolWritten);

  /// The changes, read.
  final UnifiedDiff _diff;

  /// The files of [_diff] written by hand.
  final List<FileDiff> _handWritten = [];

  /// The files of [_diff] a tool writes.
  final List<FileDiff> _toolWritten = [];

  /// The code moved and the declarations renamed in [_handWritten].
  late final _ChangeMatcher _matches;

  /// The digest the model reads.
  String get text => _DigestFormatter(this).text;
}
