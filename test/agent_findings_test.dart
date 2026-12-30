import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_issues.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/package_update_issues.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_issues.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:flutter_test/flutter_test.dart';

const String _root = '/project';

/// A place in the project's `lib/a.dart`.
SourceLocation _at(int line) => SourceLocation('$_root/lib/a.dart', line);

/// The spelling of a project writing [words], each at its line.
SpellingReport _spelling(Map<int, String> words) => SpellingReport(
  rootPath: _root,
  wordsChecked: 100,
  distinctWords: 50,
  appDistinctWords: 50,
  findings: [
    for (final MapEntry(key: line, value: word) in words.entries)
      SpellingFinding(location: _at(line), word: word),
  ],
);

void main() {
  group('kinds', () {
    test('are named as a model writes them', () {
      expect(FindingKind.named('dead_code'), FindingKind.deadCode);
      expect(FindingKind.named(' Dead Code '), FindingKind.deadCode);
      expect(FindingKind.named('dead-code'), FindingKind.deadCode);
      expect(FindingKind.named('bugs'), isNull);
    });

    test('hold what each fCheck analyzer finds', () {
      expect(
        FindingKind.ofDomain(fcheck.AnalyzerDomain.localization),
        FindingKind.strings,
      );
      expect(
        FindingKind.ofDomain(fcheck.AnalyzerDomain.magicNumbers),
        FindingKind.codeStyle,
      );
      expect(FindingKind.ofDomain(null), FindingKind.codeStyle);
    });
  });

  group('project_findings', () {
    test('lists a word once, with its places, and how to read them', () {
      final issue = _spelling({
        1: 'avaiable',
        2: 'qwen',
        3: 'avaiable',
        5: 'avaiable',
        8: 'avaiable',
      }).issue!;

      expect(AgentReports.findings(FindingKind.spelling, [issue]).split('\n'), [
        'FIDE checked the whole project and found:',
        startsWith('(These are words no dictionary knows'),
        '- Spelling: 2 unknown words',
        '  avaiable: lib/a.dart:1, lib/a.dart:3, lib/a.dart:5, … and 1 more',
        '  qwen: lib/a.dart:2',
      ]);
    });

    test('names the quick fix, and samples each issue of every kind', () {
      final issue = QualityIssue(
        label: 'Dead code: 5 issues',
        rootPath: _root,
        quickFixes: const [QuickFix.removeDeadCode],
        findings: [
          for (var line = 1; line <= 5; line++)
            QualityFinding(location: _at(line), text: 'unused$line'),
        ],
      );

      final sampled = AgentReports.findings(FindingKind.all, [issue]);
      expect(
        sampled,
        contains(
          "- Dead code: 5 issues, fixed by FIDE's quick fix Remove Dead Code\n",
        ),
      );
      expect(sampled, contains('unused3: lib/a.dart:3'));
      expect(sampled, isNot(contains('unused4')));
      expect(sampled, endsWith('\n  … and 2 more'));

      expect(
        AgentReports.findings(FindingKind.deadCode, [issue]),
        contains('unused5: lib/a.dart:5'),
      );
    });

    test('says when FIDE finds none', () {
      expect(_spelling(const {}).issue, isNull);
      expect(
        AgentReports.findings(FindingKind.deadCode, const []),
        'FIDE checked the whole project and found none '
        '(code and parameters nothing uses).',
      );
    });
  });

  test('coverage tells its share, then what no test runs', () {
    final report = CoverageReport(
      rootPath: _root,
      measuredAt: DateTime(2026),
      files: [
        FileCoverage(
          path: '$_root/lib/a.dart',
          state: CoverageState.measured,
          lineHits: const {1: 1, 2: 0, 3: 0, 4: 1},
          gaps: [
            CoverageGap(
              location: _at(2),
              name: 'Cart.total',
              lines: const [2, 3],
              kind: CoverageGapKind.untested,
            ),
          ],
        ),
        FileCoverage(
          path: '$_root/lib/b.dart',
          state: CoverageState.notMeasured,
        ),
      ],
    );

    final listed = AgentReports.findings(FindingKind.coverage, report.issues);

    expect(listed, contains('- Coverage 50%\n'));
    expect(listed, contains('- Code no test runs: 1 declaration\n'));
    expect(listed, contains('  Cart.total, lines 2-3: lib/a.dart:2'));
    expect(listed, contains('  never loaded: lib/b.dart:1'));
    expect(CoverageReport(rootPath: _root, measuredAt: null).issues, isEmpty);
  });

  test('packages tells those to upgrade from those held back', () {
    const report = PubOutdated([
      PubOutdatedPackage(
        name: 'http',
        kind: PubOutdatedPackage.directKind,
        current: '1.0.0',
        resolvable: '1.2.0',
        latest: '1.2.0',
      ),
      PubOutdatedPackage(
        name: 'intl',
        kind: PubOutdatedPackage.directKind,
        current: '0.19.0',
        resolvable: '0.19.0',
        latest: '0.20.0',
      ),
      PubOutdatedPackage(
        name: 'path',
        kind: PubOutdatedPackage.directKind,
        current: '1.9.0',
        resolvable: '1.9.0',
        latest: '1.9.0',
      ),
    ]);

    final issues = report.updateIssues(
      _root,
      pubspecPath: '$_root/pubspec.yaml',
      lines: const {'http': 7, 'intl': 8},
    );

    final listed = AgentReports.findings(FindingKind.packages, issues);
    expect(
      listed,
      contains("1 package, fixed by FIDE's quick fix Upgrade Packages"),
    );
    expect(listed, contains('  http 1.0.0 → 1.2.0: pubspec.yaml:7'));
    expect(listed, contains('- Held Back: 1 package\n'));
    expect(listed, contains('  intl 0.19.0 → 0.20.0: pubspec.yaml:8'));
    expect(listed, isNot(contains('path')));
  });
}
