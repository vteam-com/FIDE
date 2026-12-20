import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/coverage_fix_runner.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/quick_fix_controller.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'disk_services.dart';
import 'fake_source_writer.dart';

/// The project the report measured.
const String _root = '/demo';

/// The file holding the gaps.
const String _cardPath = '$_root/lib/card.dart';

/// The first line of the card's gap.
const int _gapStart = 10;

/// The last line of the card's gap.
const int _gapEnd = 14;

/// A line after the card's gap.
const int _afterGap = 20;

/// What the recording runner tells once it ran.
const String _ran = 'Ran the fix';

/// Records what it is asked to close, changing no file.
class _RecordingRunner extends CoverageFixRunner {
  _RecordingRunner()
    : super(
        edits: PlannedEdits((edit) => edit()),
        ignorer: const CoverageIgnorer(reader: diskReader),
        generator: const WidgetTestGenerator(),
        writer: FakeSourceWriter(),
        reloadWritten: (_) async {},
      );

  /// The gaps each Ignore in Coverage was given.
  final List<List<CoverageGap>> ignored = [];

  /// The files each Write Widget Tests was given.
  final List<Set<String>> widgetFiles = [];

  @override
  Future<ActionOutcome> ignore(
    List<CoverageGap> gaps,
    BlockingTask task,
  ) async {
    ignored.add(gaps);
    return const ActionOutcome.success(_ran);
  }

  @override
  Future<ActionOutcome> writeWidgetTests(
    String rootPath,
    Set<String> files,
    BlockingTask task,
  ) async {
    widgetFiles.add(files);
    return const ActionOutcome.success(_ran);
  }
}

/// Records the requests handed to the AI.
class _RecordingAiRequests implements AiRequests {
  /// Each request asked.
  final List<String> asked = [];

  @override
  void ask(String request) => asked.add(request);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records the quick fixes applied.
class _RecordingQuickFixes implements QuickFixController {
  /// Each quick fix applied.
  final List<QuickFix> applied = [];

  @override
  Future<void> apply(
    QuickFix fix, {
    required QuickFixConfirmation confirm,
    required QuickFixNotice notify,
    QuickFixBlocker? block,
  }) async => applied.add(fix);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The gap of [kind] named [name] in the card's file.
CoverageGap _gap(CoverageGapKind kind, {String name = 'Card'}) => CoverageGap(
  location: const SourceLocation(_cardPath, _gapStart),
  name: name,
  lines: const [_gapStart, _gapEnd],
  kind: kind,
);

/// A report of the card's file holding [gaps].
CoverageReport _report(List<CoverageGap> gaps) => CoverageReport(
  rootPath: _root,
  measuredAt: DateTime(2026),
  files: [
    FileCoverage(path: _cardPath, state: CoverageState.measured, gaps: gaps),
  ],
);

void main() {
  group('CoverageActions.gapAt', () {
    final gap = _gap(CoverageGapKind.untested);
    final report = _report([gap]);

    test('finds the gap a line is in, from its start to its last line', () {
      expect(CoverageActions.gapAt(report, _cardPath, _gapStart), gap);
      expect(CoverageActions.gapAt(report, _cardPath, _gapEnd), gap);
      expect(
        CoverageActions.gapAt(report, '$_root/lib/../lib/card.dart', _gapEnd),
        gap,
      );
    });

    test('finds none outside a gap, in another file or without report', () {
      expect(CoverageActions.gapAt(report, _cardPath, _afterGap), isNull);
      expect(CoverageActions.gapAt(report, '$_root/lib/a.dart', 1), isNull);
      expect(CoverageActions.gapAt(null, _cardPath, _gapStart), isNull);
    });
  });

  group('CoverageActions.close', () {
    late BuildContext context;
    late WidgetRef ref;
    late _RecordingRunner runner;
    late _RecordingAiRequests requests;
    late _RecordingQuickFixes quickFixes;

    Future<void> pumpApp(WidgetTester tester, {bool withProject = true}) {
      runner = _RecordingRunner();
      requests = _RecordingAiRequests();
      quickFixes = _RecordingQuickFixes();
      return tester.pumpWidget(
        ProviderScope(
          overrides: [
            coverageFixRunnerProvider.overrideWithValue(
              withProject ? runner : null,
            ),
            aiRequestsProvider.overrideWithValue(requests),
            quickFixControllerProvider.overrideWithValue(quickFixes),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (built, builtRef, _) {
                context = built;
                ref = builtRef;
                return const Scaffold(body: Text('The app'));
              },
            ),
          ),
        ),
      );
    }

    /// Closes [gaps] of [kind] from the card's report.
    Future<void> close(CoverageGapKind kind, List<CoverageGap> gaps) =>
        CoverageActions.close(context, ref, _report(gaps), kind, gaps);

    testWidgets('removes unused code with Remove Dead Code', (tester) async {
      await pumpApp(tester);

      await close(CoverageGapKind.unused, [_gap(CoverageGapKind.unused)]);

      expect(quickFixes.applied, [QuickFix.removeDeadCode]);
    });

    testWidgets('asks the AI for a test of each gap no test runs, in the '
        "test mirroring its file", (tester) async {
      await pumpApp(tester);
      final gaps = [
        _gap(CoverageGapKind.untested),
        _gap(CoverageGapKind.untested, name: 'CardTitle'),
      ];

      await close(CoverageGapKind.untested, gaps);

      expect(requests.asked, hasLength(gaps.length));
      expect(requests.asked.first, contains('`Card` in lib/card.dart'));
      expect(requests.asked.first, contains('test/card_test.dart'));
      expect(requests.asked.last, contains('`CardTitle`'));
    });

    testWidgets('ignores entry points in coverage once confirmed, then shows '
        'the outcome', (tester) async {
      await pumpApp(tester);
      final gaps = [_gap(CoverageGapKind.entryPoint, name: 'main')];
      final label = CoverageGapKind.entryPoint.actionLabel;

      final closing = close(CoverageGapKind.entryPoint, gaps);
      await tester.pump();
      expect(
        find.textContaining('Wraps main in lib/card.dart'),
        findsOneWidget,
      );
      expect(runner.ignored, isEmpty);

      await tester.tap(find.text(label).last);
      await tester.pump();
      await tester.pump();
      expect(runner.ignored, [gaps]);
      expect(find.text(_ran), findsOneWidget);

      await tester.tap(find.text(AppStrings.close));
      await tester.pumpAndSettle();
      await closing;
    });

    testWidgets('writes no widget test when the user cancels', (tester) async {
      await pumpApp(tester);
      final gaps = [_gap(CoverageGapKind.untestedWidget)];

      final closing = close(CoverageGapKind.untestedWidget, gaps);
      await tester.pump();
      expect(find.textContaining('Writes a test pumping'), findsOneWidget);

      await tester.tap(find.text(AppStrings.cancel));
      await tester.pumpAndSettle();
      await closing;
      expect(runner.widgetFiles, isEmpty);
    });

    testWidgets('writes the widget tests of the files of the gaps once '
        'confirmed', (tester) async {
      await pumpApp(tester);
      final gaps = [
        _gap(CoverageGapKind.untestedWidget),
        _gap(CoverageGapKind.untestedWidget, name: 'CardTitle'),
      ];

      final closing = close(CoverageGapKind.untestedWidget, gaps);
      await tester.pump();
      await tester.tap(
        find.text(CoverageGapKind.untestedWidget.actionLabel).last,
      );
      await tester.pump();
      await tester.pump();
      expect(runner.widgetFiles, [
        {_cardPath},
      ]);

      await tester.tap(find.text(AppStrings.close));
      await tester.pumpAndSettle();
      await closing;
    });

    testWidgets('does nothing without a project', (tester) async {
      await pumpApp(tester, withProject: false);

      await close(CoverageGapKind.entryPoint, [
        _gap(CoverageGapKind.entryPoint),
      ]);
      await tester.pump();

      expect(find.byType(BlockingTaskDialog), findsNothing);
    });
  });
}
