import 'dart:math';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_declaration_line.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/models/unified_diff.dart';

part 'commit_digest.change_matcher.dart';
part 'commit_digest.digest_formatter.dart';

/// What the model reads of the changes a commit records, worked out by
/// code so a change of any size keeps its meaning within [maxChars]: the
/// files changed, the documentation added, the declarations added and
/// removed with the first sentence of their documentation, the
/// declarations renamed, the code moved unchanged, the tests added and
/// removed by name, then as much of the rest of the diff of each file as
/// the rest of the budget holds, shared between them.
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
    _matches = _ChangeMatcher(_diff.files);
  }

  /// The most the model reads.
  final int maxChars;

  /// The changes, read.
  final UnifiedDiff _diff;

  /// The code moved and the declarations renamed in [_diff].
  late final _ChangeMatcher _matches;

  /// The digest the model reads.
  String get text => _DigestFormatter(this).text;
}
