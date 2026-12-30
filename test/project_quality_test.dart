import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/color_contrast_report.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_process_runner.dart';

/// `dart analyze` reporting an error and two warnings, piped as FIDE
/// runs it, then an info as a terminal shows it.
const String _report = '''
Analyzing demo...

  error - lib/a.dart:2:23 - The operator '-' isn't defined for the type 'String'. Try defining the operator '-'. - undefined_operator
warning - lib/a.dart:1:8 - Unused import: 'dart:io'. Try removing the import directive. - unused_import
warning - lib/b.dart:9:1 - The member 'state' can only be used within instance members of subclasses of 'Notifier'. - invalid_use_of_protected_member
   info • lib/c.dart:4:3 • Unnecessary 'this.' qualifier. • unnecessary_this

4 issues found.''';

/// The command [DartAnalyzer] runs.
const String _command = 'dart analyze';

/// A report of [count] grey texts on white in `/demo/lib/a.dart`.
ColorContrastReport _greyTexts(int count) => ColorContrastReport(
  fileCount: 1,
  checks: [
    for (var line = 1; line <= count; line++)
      ColorContrastCheck(
        element: ColorContrastElement.text,
        failure: ColorContrastKind.lowContrast,
        path: '/demo/lib/a.dart',
        line: line,
        foreground: 'Colors.grey',
        foregroundColor: const WcagColor(0xFF9E9E9E),
        background: 'Colors.white',
        backgroundColor: const WcagColor(0xFFFFFFFF),
      ),
  ],
);

void main() {
  group('ColorContrastIssues', () {
    test('lists every color below AA in one issue, with how to fix it', () {
      final issue = _greyTexts(2).issue('/demo')!;

      expect(
        issue.label,
        'Color contrast: -${2 * AppMetric.colorContrastPoints}% '
        '(2 colors below WCAG AA)',
      );
      expect(
        issue.findings.first.text,
        'Colors.grey text (#9E9E9E) on Colors.white (#FFFFFF): 2.6:1, '
        'needs 4.5:1',
      );
      expect(issue.shownPath(issue.findings.first), 'lib/a.dart');
      expect(issue.fixRequest, contains('onSurfaceVariant'));
    });

    test('caps what the colors cost, and a clean project has no issue', () {
      expect(
        _greyTexts(AppMetric.colorContrastPointsMax + 1).deduction,
        AppMetric.colorContrastPointsMax,
      );
      expect(_greyTexts(0).issue('/demo'), isNull);
      expect(_greyTexts(0).deduction, 0);
    });
  });

  group('DartAnalysis', () {
    test('lists one issue per severity, errors first', () {
      final analysis = DartAnalysis.parse(_report, rootPath: '/demo');
      final issues = analysis.issues;

      expect(analysis.output, _report);
      expect(issues.map((issue) => issue.label), [
        'Dart analyzer: -${AppMetric.dartErrorPoints}% (1 error)',
        'Dart analyzer: -${2 * AppMetric.dartWarningPoints}% (2 warnings)',
        'Dart analyzer: -${AppMetric.dartInfoPoints}% (1 info)',
      ]);
      expect(
        analysis.deduction,
        AppMetric.dartErrorPoints +
            2 * AppMetric.dartWarningPoints +
            AppMetric.dartInfoPoints,
      );
      expect(issues.first.tone, StatusTone.error);
      expect(
        issues.first.findings.single.text,
        "The operator '-' isn't defined for the type 'String'. Try defining "
        "the operator '-'. (undefined_operator)",
      );
      final warnings = issues[1];
      expect(warnings.findings.map((finding) => finding.location.line), [1, 9]);
      expect(warnings.findings.last.location.path, '/demo/lib/b.dart');
      expect(warnings.shownPath(warnings.findings.last), 'lib/b.dart');
      expect(warnings.fixRequest, contains("lib/b.dart:9: The member 'state'"));
      expect(issues.last.findings.single.location.path, '/demo/lib/c.dart');
    });

    test('caps what each severity costs', () {
      final errors = [
        for (var line = 1; line <= AppMetric.dartErrorPointsMax; line++)
          '  error - lib/a.dart:$line:1 - Broken. - some_error',
      ].join('\n');

      expect(
        DartAnalysis.parse(errors, rootPath: '/demo').deduction,
        AppMetric.dartErrorPointsMax,
      );
    });

    test('offers Sort Dependencies for unsorted pubspec dependencies', () {
      const unsorted =
          'info - pubspec.yaml:65:3 - Dependencies not sorted alphabetically. '
          'Try sorting the dependencies alphabetically (A to Z). - '
          'sort_pub_dependencies';

      final sortOnly = DartAnalysis.parse(unsorted, rootPath: '/demo').issues;
      final mixed = DartAnalysis.parse(
        '$_report\n$unsorted',
        rootPath: '/demo',
      ).issues;
      final clean = DartAnalysis.parse(_report, rootPath: '/demo').issues;

      expect(sortOnly.single.quickFixes, [QuickFix.sortDependencies]);
      // Code clears every finding: nothing is left for the AI
      expect(sortOnly.single.fixRequest, isNull);
      expect(mixed.last.quickFixes, [QuickFix.sortDependencies]);
      expect(mixed.last.fixRequest, isNotNull);
      expect(clean.last.quickFixes, isEmpty);
    });

    test('offers Add Types for missing type annotations', () {
      const untyped =
          'info - lib/a.dart:3:3 - Missing type annotation. Try adding a type '
          'annotation. - always_specify_types';

      final issues = DartAnalysis.parse(untyped, rootPath: '/demo').issues;

      expect(issues.single.quickFixes, [QuickFix.specifyTypes]);
      expect(issues.single.fixRequest, isNull);
    });

    test('offers Remove Unused Imports for unused imports', () {
      const unused =
          "warning - lib/main.dart:2:8 - Unused import: 'package:demo/a.dart'. "
          'Try removing the import directive. - unused_import';

      final issues = DartAnalysis.parse(unused, rootPath: '/demo').issues;

      expect(issues.single.quickFixes, [QuickFix.removeUnusedImports]);
      expect(issues.single.fixRequest, isNull);
    });

    test('offers Apply Dart Fixes for the codes dart fix fixes', () {
      const finals =
          "error - lib/a.dart:3:12 - Can't have modifier 'final' here. Try "
          "removing 'final'. - extraneous_modifier";
      const unused =
          "warning - lib/main.dart:2:8 - Unused import: 'package:demo/a.dart'. "
          'Try removing the import directive. - unused_import';
      final analysis = DartAnalysis.parse(
        '$finals\n$unused\n$_report',
        rootPath: '/demo',
      );

      final unknown = analysis.issues.first;
      final known = analysis.withFixableCodes({
        'extraneous_modifier',
        'unused_import',
      }).issues;

      // Before a dry run tells, code tries the errors, the AI beside it
      expect(unknown.quickFixes, [QuickFix.fixCompileErrors]);
      expect(unknown.fixRequest, isNotNull);
      // The other error is no dart fix's: code tries it, then the AI
      expect(known.first.quickFixes, [
        QuickFix.fixCompileErrors,
        QuickFix.applyDartFixes,
      ]);
      expect(known.first.fixRequest, isNotNull);
      // unused_import has a fix of its own, never offered twice
      expect(known[1].quickFixes, [QuickFix.removeUnusedImports]);
    });

    test('offers no AI when dart fix clears every finding', () {
      const finals =
          "error - lib/a.dart:3:12 - Can't have modifier 'final' here. Try "
          "removing 'final'. - extraneous_modifier";

      final issues = DartAnalysis.parse(
        finals,
        rootPath: '/demo',
      ).withFixableCodes({'extraneous_modifier'}).issues;

      expect(issues.single.quickFixes, [QuickFix.applyDartFixes]);
      expect(issues.single.fixRequest, isNull);
    });

    test('offers code, never the AI, for the dead code dart fix leaves', () {
      // What story's dart analyze printed: constants a removed caption left
      const story = '''
warning - lib/screens/pages/page_art_annotation_overlay.dart:12:14 - The declaration '_markerTagFontSize' isn't referenced. Try removing the declaration of '_markerTagFontSize'. - unused_element
warning - lib/screens/pages/page_art_annotation_overlay.dart:34:18 - The declaration '_markerTagPadding' isn't referenced. Try removing the declaration of '_markerTagPadding'. - unused_element
   info - lib/models/book.dart:140:17 - Unnecessary 'this.' qualifier. Try removing 'this.'. - unnecessary_this
   info - lib/services/ai/onnx_diffusion_engine.dart:152:5 - Use 'const' for final variables initialized to a constant value. Try replacing 'final' with 'const'. - prefer_const_declarations
''';

      final [warnings, infos] = DartAnalysis.parse(story, rootPath: '/story')
          .withFixableCodes({'unnecessary_this', 'prefer_const_declarations'})
          .issues;

      expect(warnings.quickFixes, [QuickFix.removeDeadCode]);
      expect(warnings.fixRequest, isNull);
      expect(infos.quickFixes, [QuickFix.applyDartFixes]);
      expect(infos.fixRequest, isNull);
    });

    test('a clean project has no issue', () {
      expect(
        DartAnalysis.parse(
          'Analyzing demo...\nNo issues found!',
          rootPath: '/demo',
        ).issues,
        isEmpty,
      );
    });
  });

  group('DartAnalyzer', () {
    test('reads the output whatever problems it found', () async {
      final runner = ScriptedProcessRunner(
        results: {_command: ProcessResult(0, 3, _report, '')},
      );

      final analysis = await DartAnalyzer(runner).analyze('/demo');

      expect(analysis.diagnostics, hasLength(4));
      expect(analysis.output, _report);
      expect(runner.commands, [_command]);
    });

    test('fails with what dart printed when it did not analyze', () {
      final runner = ScriptedProcessRunner(
        results: {_command: ProcessResult(0, 64, '', 'no SDK')},
      );

      expect(
        DartAnalyzer(runner).analyze('/demo'),
        throwsA(predicate((error) => '$error'.contains('no SDK'))),
      );
    });
  });

  group('ProjectQuality', () {
    test('a perfect score without issues needs no attention', () {
      const quality = ProjectQuality(score: AppMetric.maxScore, issues: []);

      expect(quality.needsAttention, false);
      expect(quality.summary, 'Quality ${AppMetric.maxScore}%');
    });

    test('any issue needs attention, the first one summarized', () {
      const quality = ProjectQuality(
        score: AppMetric.maxScore,
        issues: [
          QualityIssue(label: 'Dart analyzer: 1 error'),
          QualityIssue(label: 'Missing pubspec.lock'),
        ],
      );

      expect(quality.needsAttention, true);
      expect(
        quality.summary,
        'Quality ${AppMetric.maxScore}%\nDart analyzer: 1 error (+1 more)',
      );
    });

    test('information alone needs no attention', () {
      const quality = ProjectQuality(
        score: AppMetric.maxScore,
        issues: [QualityIssue(label: '7 large files', tone: StatusTone.info)],
      );

      expect(quality.needsAttention, false);
    });

    test('an analysis run again finding the same leaves it equal', () {
      ProjectQuality analyzed(int score) => ProjectQuality(
        score: score,
        issues: DartAnalysis.parse(_report, rootPath: '/demo').issues,
      );
      final first = analyzed(AppMetric.maxScore);

      expect(analyzed(AppMetric.maxScore), first);
      expect(analyzed(AppMetric.maxScore).hashCode, first.hashCode);
      expect(analyzed(AppMetric.warningScoreThreshold), isNot(first));
      expect(
        ProjectQuality(
          score: AppMetric.maxScore,
          issues: DartAnalysis.parse(
            _report.replaceFirst('lib/b.dart:9', 'lib/b.dart:10'),
            rootPath: '/demo',
          ).issues,
        ),
        isNot(first),
      );
    });

    test('a lower score needs attention', () {
      expect(
        const ProjectQuality(
          score: AppMetric.warningScoreThreshold,
          issues: [],
        ).needsAttention,
        true,
      );
    });
  });
}
