import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/percent_of.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:path/path.dart' as p;

/// The spelling of the project's text: its words checked and those no
/// known word matches, as the Spelling card shows them, the app's (`lib`
/// and the English ARB, what users read) apart from the tests'.
class SpellingReport {
  /// Creates the report of [wordsChecked] words, [distinctWords] of them
  /// different and [appDistinctWords] of those in the app, with
  /// [findings], in the project at [rootPath].
  const SpellingReport({
    required this.rootPath,
    required this.wordsChecked,
    required this.distinctWords,
    required this.appDistinctWords,
    required this.findings,
  });

  /// Different words checked in the app, outside the tests: the base of
  /// the [score].
  final int appDistinctWords;

  /// Different words checked.
  final int distinctWords;

  /// Every occurrence of a word no known word matches.
  final List<SpellingFinding> findings;

  /// Root of the project, for showing paths relative to it.
  final String rootPath;

  /// Words checked, counted once per occurrence.
  final int wordsChecked;

  /// The distinct unknown words written in the app, wherever else they
  /// are too, in first-found order.
  List<String> get appMisspelled => {
    for (final finding in findings)
      if (!isInTests(finding)) finding.word,
  }.toList();

  /// The distinct unknown words, in first-found order.
  List<String> get misspelled => {for (final f in findings) f.word}.toList();

  /// The score: the share of the distinct words checked in the app that a
  /// known word matches, from 0 to [AppMetric.maxScore], as the app's text
  /// is what users read, rounded down as [percentOf] does, so only an
  /// app with every word known reads 100; an app with no words scores the
  /// maximum.
  int get score => percentOf(
    (appDistinctWords - appMisspelled.length).clamp(0, appDistinctWords),
    appDistinctWords,
  );

  /// The distinct unknown words written only in the tests, in first-found
  /// order.
  List<String> get testMisspelled {
    final app = appMisspelled.toSet();
    return [
      for (final word in misspelled)
        if (!app.contains(word)) word,
    ];
  }

  /// Whether [finding] is in the project's tests.
  bool isInTests(SpellingFinding finding) =>
      isTestPath(rootPath, finding.location.path);

  /// Whether the file at [path] is in the tests of the project at
  /// [rootPath].
  static bool isTestPath(String rootPath, String path) =>
      p.isWithin(p.join(rootPath, ProjectPaths.testFolder), path);
}
