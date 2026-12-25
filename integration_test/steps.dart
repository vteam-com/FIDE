import 'package:fide/app_bootstrap.dart';
import 'package:fide/main.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/project_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

int stepCount = 1;

void stepStart(String title) {
  print('------------------------------------------------');
  print('$stepCount: $title');
  stepCount++;
}

void stepStop() {
  print('================================================');
}

void substep(String subTitle) {
  print(' $subTitle');
}

/// Time between the frames [settleFor] pumps.
const Duration _settleFrame = Duration(milliseconds: 100);

/// Pumps frames for [duration] of real time, letting async work finish;
/// unlike `pumpAndSettle`, it ends while an animation keeps running, such
/// as the ring of a tab whose analysis runs.
Future<void> settleFor(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(_settleFrame);
  }
}

/// How often [waitForWidget] looks for its widget.
const Duration _waitPoll = Duration(milliseconds: 200);

/// Pumps frames until [finder] finds a widget, failing the test, with
/// [description] when given, after [timeout].
Future<void> waitForWidget(
  WidgetTester tester,
  Finder finder,
  Duration timeout, [
  String description = '',
]) async {
  final endTime = DateTime.now().add(timeout);

  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(_waitPoll);
    if (tester.any(finder)) {
      return;
    }
  }

  fail(
    'Widget${description.isNotEmpty ? ' ($description)' : ''} did not '
    'appear within ${timeout.inSeconds} seconds',
  );
}

/// Starts FIDE as main.dart does, its window then the app, its project
/// trees read inline and [overrides] applied, under a [RepaintBoundary]
/// keyed [key] when given; returns the container its providers live in,
/// disposed when the test ends.
Future<ProviderContainer> pumpFide(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Key? key,
}) async {
  final container = ProviderContainer(
    overrides: [
      projectTreeLoaderProvider.overrideWithValue(loadProjectTreeInline),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  await initializeWindowManager();
  final app = UncontrolledProviderScope(
    container: container,
    child: const FIDE(),
  );
  await tester.pumpWidget(
    key == null ? app : RepaintBoundary(key: key, child: app),
  );
  return container;
}
