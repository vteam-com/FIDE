import 'package:fide/models/health_check.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pub_semver/pub_semver.dart';

/// An app's pubspec.yaml allowing [dart] and, when given, [flutter].
String _pubspec(String dart, {String? flutter, bool isApp = true}) =>
    '''
name: demo
${isApp ? "publish_to: 'none'" : ''}
environment:
  sdk: $dart
${flutter == null ? '' : '  flutter: "$flutter"'}

dependencies:
  http: ^1.0.0
''';

/// A pubspec.lock whose packages need Dart [dart] and Flutter [flutter].
String _lock(String dart, {String? flutter}) =>
    '''
packages:
  http:
    dependency: "direct main"
    source: hosted
    version: "1.6.0"
sdks:
  dart: "$dart"
${flutter == null ? '' : '  flutter: "$flutter"'}
''';

void main() {
  group('SdkFloor', () {
    test('finds the SDKs the packages need more of, at their line', () {
      final floor = SdkFloor.of(
        _pubspec('^3.4.0', flutter: '>=3.22.0'),
        _lock('>=3.13.0 <4.0.0', flutter: '>=3.47.0'),
      );

      expect(
        floor.gaps.map((gap) => (gap.name, gap.declared, '${gap.needed}')),
        [('Dart', '^3.4.0', '3.13.0'), ('Flutter', '>=3.22.0', '3.47.0')],
      );
      expect(floor.gaps.map((gap) => gap.line), [4, 5]);
    });

    test('a prerelease floor pub writes needs the stable SDK', () {
      final [gap] = SdkFloor.of(
        _pubspec('^3.10.0'),
        _lock('>=3.13.0-0 <4.0.0'),
      ).gaps;

      expect(SdkFloor.raised(gap), '^3.13.0');
      expect(
        SdkFloor.of(_pubspec('^3.13.0'), _lock('>=3.13.0-0 <4.0.0')).gaps,
        isEmpty,
      );
    });

    test('none when the pubspec already asks as much', () {
      expect(
        SdkFloor.of(_pubspec('^3.13.0'), _lock('>=3.13.0 <4.0.0')).gaps,
        isEmpty,
      );
    });

    test('a Flutter constraint the app lacks is one to add', () {
      final [gap] = SdkFloor.of(
        _pubspec('^3.13.0'),
        _lock('>=3.13.0 <4.0.0', flutter: '>=3.47.0'),
      ).gaps;

      expect((gap.name, gap.declared, gap.line), ('Flutter', null, 3));
      expect(SdkFloor.raised(gap), '>=3.47.0');
    });

    test('only an app: a package for others keeps a low bound', () {
      expect(
        SdkFloor.of(
          _pubspec('^3.4.0', isApp: false),
          _lock('>=3.13.0 <4.0.0'),
        ).gaps,
        isEmpty,
      );
      expect(SdkFloor.of(_pubspec('^3.4.0'), null).gaps, isEmpty);
      expect(SdkFloor.of('not: [yaml', _lock('>=3.13.0')).gaps, isEmpty);
    });

    test('raises each constraint in its own style', () {
      SdkGap gap(String? declared) => (
        key: 'sdk',
        name: 'Dart',
        declared: declared,
        needed: Version(3, 13, 0),
        line: 1,
      );

      expect(SdkFloor.raised(gap('^3.4.0')), '^3.13.0');
      expect(SdkFloor.raised(gap('>=3.4.0 <4.0.0')), '>=3.13.0 <4.0.0');
      expect(SdkFloor.raised(gap('>=3.4.0')), '>=3.13.0');
      expect(SdkFloor.raised(gap('3.4.x')), '>=3.13.0');

      final pubspec = _pubspec('^3.4.0', flutter: '>=3.22.0');
      final raised = SdkFloor.raise(
        pubspec,
        SdkFloor.of(
          pubspec,
          _lock('>=3.13.0 <4.0.0', flutter: '>=3.47.0'),
        ).gaps,
      );
      expect(raised, contains('sdk: ^3.13.0'));
      expect(raised, contains('flutter: ">=3.47.0"'));
      // The rest kept as it was
      expect(raised, contains("publish_to: 'none'"));
      expect(raised, contains('http: ^1.0.0'));
    });
  });

  test('the health check offers the fix, at the pubspec lines', () {
    final gaps = SdkFloor.of(_pubspec('^3.4.0'), _lock('>=3.13.0 <4.0.0')).gaps;
    final [issue] = HealthIndicators(
      hasPubspecLock: true,
      sdkGaps: gaps,
    ).issues('/demo');

    expect(issue.label, HealthCheck.sdkBelowPackages.issueLabel(1));
    expect(issue.quickFixes, [QuickFix.raiseSdkConstraint]);
    expect(issue.aiVerb, isNull);
    expect(issue.findings.single.location.path, '/demo/pubspec.yaml');
    expect(issue.findings.single.location.line, 4);
    expect(
      issue.findings.single.text,
      'Dart: pubspec.yaml allows ^3.4.0, the packages need 3.13.0 or later',
    );
  });

  test('the fix tells what it raised, or that nothing was below', () async {
    final gaps = SdkFloor.of(_pubspec('^3.4.0'), _lock('>=3.13.0 <4.0.0')).gaps;
    QuickFixRequest request() => QuickFixRequest(
      projectPath: '/demo',
      analyze: () => throw UnimplementedError(),
      confirm: (_) async => true,
    );

    final outcome = await RaiseSdkConstraintHandler((_) async => gaps)
        .run(request());
    expect(outcome.summary, 'Raised Dart to ^3.13.0');
    expect(outcome.changedFiles, ['/demo/pubspec.yaml']);

    final none = await RaiseSdkConstraintHandler((_) async => const [])
        .run(request());
    expect(none.changedFiles, isEmpty);
  });
}
