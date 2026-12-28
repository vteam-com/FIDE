import 'dart:async';

import 'package:fide/models/overview_check.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/providers/overview_progress_provider.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notifier_container.dart';

void main() {
  test('a check running again keeps its result, a failed one is over', () {
    const kind = OverviewMeasureKind.code;
    const first = OverviewCheck(kind, isRunning: true);
    const again = OverviewCheck(kind, isRunning: true, hasResult: true);
    const failed = OverviewCheck(kind, hasFailed: true);
    expect(first.isPending, isTrue);
    expect(again.isPending, isFalse);
    expect(failed.isPending, isFalse);
  });

  test('lists every check in order, counting one done as it ends', () async {
    final spelling = Completer<SpellingReport?>();
    final container = testContainer(
      overrides: [spellingProvider.overrideWith((_) => spelling.future)],
    );
    container.listen(overviewProgressProvider, (_, _) {});
    await pumpEventQueue();

    final running = container.read(overviewProgressProvider);
    expect(
      running.checks.map((check) => check.kind),
      OverviewMeasureKind.values,
    );
    expect(running.done, OverviewMeasureKind.values.length - 1);
    expect(running.isComplete, isFalse);

    spelling.complete(null);
    await pumpEventQueue();
    expect(container.read(overviewProgressProvider).isComplete, isTrue);
  });

  test('a check of several analyses waits for all of them', () async {
    final container = testContainer(
      overrides: [
        deadPackagesProvider.overrideWith((_) => Completer<Never>().future),
      ],
    );
    container.listen(overviewProgressProvider, (_, _) {});
    await pumpEventQueue();

    final pending = container
        .read(overviewProgressProvider)
        .checks
        .where((check) => check.isPending);
    expect(pending.map((check) => check.kind), [
      OverviewMeasureKind.packageHealth,
    ]);
  });
}
