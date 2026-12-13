import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_baseline.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/widgets/quality_change_line.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The score before the task.
const int _before = 82;

/// The score once the analyses ran again after the task.
const int _after = 87;

/// The quality score the analyses read.
final SettableProvider<int> _score = settableProvider((_) => _before);

/// Whether the quality's analyses run.
final SettableProvider<bool> _busy = settableProvider((_) => false);

/// A container whose quality and its analyses' run are [_score] and
/// [_busy].
ProviderContainer _container() => ProviderContainer(
  overrides: [
    projectQualityProvider.overrideWith(
      (ref) => ProjectQuality(score: ref.watch(_score), issues: const []),
    ),
    projectQualityBusyProvider.overrideWith((ref) => ref.watch(_busy)),
  ],
);

/// Pumps the line under [container], comparing with the quality as it is.
Future<void> _pumpLine(WidgetTester tester, ProviderContainer container) {
  addTearDown(container.dispose);
  final baseline = QualityBaseline(
    score: container.read(projectQualityProvider)?.score,
    savedRevision: container.read(savedFilesRevisionProvider),
  );
  return tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: Scaffold(body: QualityChangeLine(baseline))),
    ),
  );
}

void main() {
  testWidgets('a task writing no file tells no change', (tester) async {
    final container = _container();
    await _pumpLine(tester, container);

    expect(find.text(AppStrings.quality), findsNothing);
    await tester.pump(AppDuration.qualityRecheckWait);
  });

  testWidgets('the score after waits for the analyses the task\'s saves '
      'run again', (tester) async {
    final container = _container();
    await _pumpLine(tester, container);
    container.read(savedFilesRevisionProvider.notifier).bump();
    await tester.pump();

    expect(find.text('$_before%'), findsOneWidget);
    expect(find.text(AppStrings.pendingValue), findsOneWidget);

    container.read(_busy.notifier).set(true);
    await tester.pump();
    container.read(_score.notifier).set(_after);
    container.read(_busy.notifier).set(false);
    await tester.pump();

    expect(find.text('$_before%'), findsOneWidget);
    expect(find.text('$_after%'), findsOneWidget);
    expect(find.text(AppStrings.pendingValue), findsNothing);
    await tester.pump(AppDuration.qualityRecheckWait);
  });

  testWidgets('with no analysis run again in time, the score is taken as '
      'it is', (tester) async {
    final container = _container();
    await _pumpLine(tester, container);
    container.read(savedFilesRevisionProvider.notifier).bump();
    await tester.pump();
    expect(find.text(AppStrings.pendingValue), findsOneWidget);

    await tester.pump(AppDuration.qualityRecheckWait);

    expect(find.text('$_before%'), findsNWidgets(2));
    expect(find.text(AppStrings.pendingValue), findsNothing);
  });
}
