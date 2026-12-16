import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const project = '/project';
  const path = '$project/lib/main.dart';

  /// The `publishDiagnostics` params of [file] with [diagnostics].
  Map<String, dynamic> published(
    String file,
    List<Map<String, dynamic>> diagnostics,
  ) => {'uri': Uri.file(file).toString(), 'diagnostics': diagnostics};

  const error = {
    'severity': 1,
    'message': 'Undefined name',
    'range': {
      'start': {'line': 0, 'character': 2},
      'end': {'line': 0, 'character': 5},
    },
  };

  late ServerDiagnostics diagnostics;
  late int changes;

  setUp(() {
    changes = 0;
    diagnostics = ServerDiagnostics(project)..addListener(() => changes++);
  });

  test('records each file by its path', () {
    diagnostics.publish(published(path, [error]));

    expect(diagnostics.of(path).single.message, 'Undefined name');
    expect(diagnostics.of(path).single.range['start'], {
      'line': 0,
      'character': 2,
    });
    expect(diagnostics.of('$project/lib/other.dart'), isEmpty);
    expect(changes, 1);
  });

  test('replaces the diagnostics of a file, and forgets them when none', () {
    diagnostics
      ..publish(published(path, [error, error]))
      ..publish(published(path, [error]));
    expect(diagnostics.of(path), hasLength(1));

    diagnostics.publish(published(path, []));
    expect(diagnostics.of(path), isEmpty);
    expect(changes, 3);
  });

  test('tells nothing when a file without diagnostics still has none', () {
    diagnostics.publish(published(path, []));

    expect(changes, 0);
  });

  test('reads a diagnostic without severity as an error', () {
    diagnostics.publish(
      published(path, [
        {'message': 'Oops', 'range': error['range']},
      ]),
    );

    expect(diagnostics.of(path).single.severity, 1);
  });

  test('skips what is not a file diagnostic', () {
    diagnostics
      ..publish({'uri': 'untitled:1', 'diagnostics': []})
      ..publish(
        published(path, [
          {'message': 'No range'},
        ]),
      );

    expect(diagnostics.of(path), isEmpty);
    expect(changes, 0);
  });

  test('analyzes the Dart files of the project only', () {
    expect(diagnostics.analyzes(path), isTrue);
    expect(diagnostics.analyzes('$project/pubspec.yaml'), isFalse);
    expect(diagnostics.analyzes('/elsewhere/lib/main.dart'), isFalse);
  });

  group('printed', () {
    /// The `publishDiagnostics` diagnostic of [severity] named [code].
    Map<String, dynamic> named(int severity, String? code) => {
      ...error,
      'severity': severity,
      'message': 'Undefined name.\nTry defining it.',
      'code': ?code,
    };

    test('prints each diagnostic of the project as dart analyze does', () {
      diagnostics
        ..publish(published(path, [named(1, 'undefined_identifier')]))
        ..publish(published('/elsewhere/a.dart', [named(1, 'other')]));

      final printed = diagnostics.printed!.single;

      expect(printed.tone, StatusTone.error);
      expect(printed.location, const SourceLocation(path, 1, column: 3));
      expect(printed.message, 'Undefined name. Try defining it.');
      expect(printed.code, 'undefined_identifier');
    });

    test('maps each severity dart analyze prints', () {
      diagnostics.publish(
        published(path, [named(2, 'a_warning'), named(3, 'an_info')]),
      );

      expect(
        [for (final d in diagnostics.printed!) d.tone],
        [StatusTone.warning, StatusTone.info],
      );
    });

    test('keeps the places a diagnostic points at', () {
      diagnostics.publish(
        published(path, [
          {
            ...named(1, 'duplicate_definition'),
            'relatedInformation': [
              {
                'message': 'The first definition of this name.',
                'location': {
                  'uri': Uri.file('$project/lib/d.dart').toString(),
                  'range': {
                    'start': {'line': 2, 'character': 4},
                    'end': {'line': 2, 'character': 7},
                  },
                },
              },
            ],
          },
        ]),
      );

      final context = diagnostics.printed!.single.contexts.single;

      expect(context.message, 'The first definition of this name.');
      expect(
        context.location,
        const SourceLocation('$project/lib/d.dart', 3, column: 5),
      );
    });

    test('refuses a hint or a diagnostic without a name', () {
      diagnostics.publish(published(path, [named(4, 'a_hint')]));
      expect(diagnostics.printed, isNull);

      diagnostics.publish(published(path, [named(1, null)]));
      expect(diagnostics.printed, isNull);
    });
  });

  group('AnalyzerStatus', () {
    test('has analyzed once done after it started, not before', () {
      final status = AnalyzerStatus()..report({'isAnalyzing': false});
      expect(status.hasAnalyzed, isFalse);

      status
        ..report({'isAnalyzing': true})
        ..report({'isAnalyzing': false});
      expect(status.hasAnalyzed, isTrue);
    });

    test('is idle once the analysis running ends', () async {
      final status = AnalyzerStatus()..report({'isAnalyzing': true});
      var isIdle = false;
      final idle = status.idle().then((_) => isIdle = true);

      await Future<void>.delayed(Duration.zero);
      expect(isIdle, isFalse);

      status.report({'isAnalyzing': false});
      await idle;
      expect(isIdle, isTrue);
      expect(status.isAnalyzing, isFalse);
    });
  });
}
