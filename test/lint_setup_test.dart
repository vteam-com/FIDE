import 'package:fide/models/health_check.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/lint_setup.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/services/analyzer_fixer.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Flutter app's pubspec.yaml, declaring `flutter_lints` when
/// [withLints].
Pubspec _flutterApp({bool withLints = false}) => Pubspec.parse('''
name: demo
dependencies:
  flutter:
    sdk: flutter
${withLints ? 'dev_dependencies:\n  flutter_lints: ^6.0.0' : ''}
''');

/// A plain Dart package's pubspec.yaml.
final Pubspec _dartPackage = Pubspec.parse('name: tool\n');

/// What `dart analyze` finds in the project before and after the fix.
const DartAnalysis _analysis = DartAnalysis(
  rootPath: '/demo',
  diagnostics: [],
  output: '',
);

/// An [AnalyzerFixer] whose `dart fix` proposes fixes for [proposed],
/// changing [changed].
class _FakeFixer implements AnalyzerFixer {
  _FakeFixer(this.proposed, this.changed);

  /// The codes the dry run proposes fixes for.
  final Set<String> proposed;

  /// The files applying the fixes changes.
  final List<String> changed;

  /// The codes each fix ran for.
  final List<Set<String>> applied = [];

  @override
  Future<AnalyzerFixResult> fix(
    String projectPath, {
    required Set<String> Function(Set<String> fixable) select,
    Set<String> tidy = const {},
    AiCancelToken? cancel,
    void Function(String step)? onProgress,
  }) async {
    final codes = select(proposed);
    if (codes.isNotEmpty) applied.add(codes);
    return (
      changedFiles: codes.isEmpty ? const <String>[] : changed,
      before: _analysis,
      after: _analysis,
    );
  }
}

void main() {
  group('LintSetup', () {
    test('a project without options or rules has no lint rules', () {
      for (final options in [
        null,
        '',
        '# only a comment\n',
        'analyzer:\n  exclude:\n    - build/**\n',
        'linter:\n  rules:\n',
      ]) {
        expect(
          LintSetup.of(_flutterApp(), options).hasRules,
          isFalse,
          reason: '$options',
        );
      }
    });

    test('an include or rules of its own turn lints on', () {
      for (final options in [
        'include: package:flutter_lints/flutter.yaml\n',
        'include:\n  - package:lints/recommended.yaml\n',
        'linter:\n  rules:\n    - avoid_print\n',
        'linter:\n  rules:\n    avoid_print: true\n',
        // Being edited: dart analyze reports it, no other issue
        'linter: [\n',
      ]) {
        expect(
          LintSetup.of(_flutterApp(), options).hasRules,
          isTrue,
          reason: options,
        );
      }
    });

    test('recommends flutter_lints for Flutter, lints for Dart', () {
      final flutter = LintSetup.of(_flutterApp(), null);
      final dart = LintSetup.of(_dartPackage, null);

      expect(flutter.package, LintSetup.flutterLints);
      expect(flutter.include, 'package:flutter_lints/flutter.yaml');
      expect(dart.package, LintSetup.dartLints);
      expect(dart.include, 'package:lints/recommended.yaml');
      expect(flutter.isDeclaredIn(_flutterApp()), isFalse);
      expect(flutter.isDeclaredIn(_flutterApp(withLints: true)), isTrue);
    });

    test('includes the rules after the header comment, keeping the rest', () {
      final setup = LintSetup.of(_flutterApp(), null);

      expect(
        setup.withInclude(null),
        'include: package:flutter_lints/flutter.yaml\n',
      );
      expect(
        setup.withInclude('# Header\n\nanalyzer:\n  errors:\n'),
        '# Header\n\n'
        'include: package:flutter_lints/flutter.yaml\n\n'
        'analyzer:\n  errors:\n',
      );
      expect(
        setup.withInclude('# Only comments'),
        '# Only comments\n\ninclude: package:flutter_lints/flutter.yaml\n',
      );
    });
  });

  test('the health check offers Add Lint Rules, no AI', () {
    final [issue] = const HealthIndicators(
      hasPubspecLock: true,
      hasLintRules: false,
    ).issues('/demo');

    expect(issue.label, HealthCheck.noLintRules.issueLabel(1));
    expect(issue.quickFixes, [QuickFix.addLintRules]);
    expect(issue.aiVerb, isNull);
  });

  group('AddLintRulesHandler', () {
    QuickFixRequest request() => QuickFixRequest(
      projectPath: '/demo',
      analyze: () => throw UnimplementedError(),
      confirm: (_) async => true,
    );

    test('adds the rules, then applies dart fix but claimed codes', () async {
      final fixer = _FakeFixer(
        {'prefer_const_constructors', 'unused_import'},
        ['/demo/lib/main.dart'],
      );

      final outcome = await AddLintRulesHandler(
        (_) async => LintSetup.flutterLints,
        fixer,
      ).run(request());

      expect(outcome.summary, 'Added flutter_lints · dart fix fixed 1 file');
      expect(fixer.applied, [
        {'prefer_const_constructors'},
      ]);
      expect(outcome.changedFiles, [
        '/demo/analysis_options.yaml',
        '/demo/pubspec.yaml',
        '/demo/pubspec.lock',
        '/demo/lib/main.dart',
      ]);
    });

    test('runs no dart fix when nothing is fixable', () async {
      final fixer = _FakeFixer({}, const []);

      final outcome = await AddLintRulesHandler(
        (_) async => LintSetup.flutterLints,
        fixer,
      ).run(request());

      expect(outcome.summary, 'Added flutter_lints');
      expect(fixer.applied, isEmpty);
    });

    test('changes nothing when the project lints already', () async {
      final fixer = _FakeFixer({'unused_import'}, const []);

      final outcome = await AddLintRulesHandler(
        (_) async => null,
        fixer,
      ).run(request());

      expect(outcome.changedFiles, isEmpty);
      expect(fixer.applied, isEmpty);
    });
  });
}
