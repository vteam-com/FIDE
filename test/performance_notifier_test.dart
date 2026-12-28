import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/app_frame.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/performance_state.dart';
import 'package:fide/models/rebuilt_widget.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/performance_notifier.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/performance_monitor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';
import 'open_project_helper.dart';

/// A monitor telling the frames the test draws.
class _FakeMonitor implements PerformanceMonitor {
  final StreamController<AppFrame> _frames =
      StreamController<AppFrame>.broadcast();
  final StreamController<FrameRebuilds> _rebuilds =
      StreamController<FrameRebuilds>.broadcast();

  final List<bool> counts = [];
  bool disposed = false;

  @override
  Stream<AppFrame> get frames => _frames.stream;

  @override
  Stream<FrameRebuilds> get rebuilds => _rebuilds.stream;

  /// Draws the frame [number], [rebuilt] told before it as an app does.
  void draw(int number, [List<RebuiltWidget> rebuilt = const []]) {
    _rebuilds.add((number: number, rebuilt: rebuilt));
    _frames.add(
      AppFrame(
        number: number,
        build: const Duration(milliseconds: 1),
        raster: const Duration(milliseconds: 1),
      ),
    );
  }

  @override
  Future<void> countRebuilds({required bool on}) async => counts.add(on);

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  const platform = FlutterPlatform.macos;
  const text = RebuiltWidget(
    name: 'Text',
    location: SourceLocation('/p/lib/a.dart', 3),
    count: 1,
  );
  late List<_FakeMonitor> monitors;
  late List<String> addresses;
  late ProviderContainer container;
  final debugged = settableProvider<String?>((_ /*ref*/) => null);
  final profiled = settableProvider<String?>((_ /*ref*/) => null);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    monitors = [];
    addresses = [];
    container = testContainer(
      overrides: [
        performanceConnectorProvider.overrideWithValue((uri, _ /*root*/) async {
          addresses.add(uri);
          monitors.add(_FakeMonitor());
          return monitors.last;
        }),
        debugTargetProvider.overrideWith((ref, _) => ref.watch(debugged)),
        profileTargetProvider.overrideWith((ref, _) => ref.watch(profiled)),
      ],
    );
    openProjectAt(container, '/p');
    container.listen(performanceProvider(platform), (_, _) {});
  });

  PerformanceState performance() =>
      container.read(performanceProvider(platform));

  PerformanceNotifier notifier() =>
      container.read(performanceProvider(platform).notifier);

  /// Runs the app at the addresses given.
  Future<void> run({String? debug, String? profile}) async {
    container.read(debugged.notifier).set(debug);
    container.read(profiled.notifier).set(profile);
    await pumpEventQueue();
  }

  test('records nothing until asked to, then each frame with the widgets '
      'rebuilt for it, and keeps them once stopped', () async {
    await run(debug: 'ws://debug');
    expect(performance().isAttached, isTrue);
    monitors.single.draw(1, [text]);
    await pumpEventQueue();
    expect(performance().frames, isEmpty);

    await notifier().setRecording(on: true);
    monitors.single
      ..draw(2, [text])
      ..draw(3);
    await pumpEventQueue();
    await notifier().setRecording(on: false);

    expect(monitors.single.counts, [true, false]);
    expect(performance().isRecording, isFalse);
    expect([for (final frame in performance().frames) frame.number], [2, 3]);
    expect(performance().rebuilt, [text]);

    notifier().pick(3);
    expect(performance().rebuilt, isEmpty);
    notifier().pick(3);
    expect(performance().picked, isNull);

    notifier().clear();
    expect(performance().frames, isEmpty);
  });

  test('keeps the last frames only', () async {
    await run(debug: 'ws://debug');
    await notifier().setRecording(on: true);
    for (var i = 0; i <= AppMetric.performanceFramesMax; i++) {
      monitors.single.draw(i);
    }
    await pumpEventQueue();
    await notifier().setRecording(on: false);

    expect(performance().frames, hasLength(AppMetric.performanceFramesMax));
    expect(performance().frames.first.number, 1);
  });

  test('an app profiled is measured without counting rebuilds, one '
      'debugged before it, and none once both stopped', () async {
    await run(profile: 'ws://profile');
    expect(performance().countsRebuilds, isFalse);
    await notifier().setRecording(on: true);
    expect(monitors.single.counts, isEmpty);

    await run(debug: 'ws://debug', profile: 'ws://profile');
    expect(addresses.last, 'ws://debug');
    expect(monitors.first.disposed, isTrue);
    expect(performance().countsRebuilds, isTrue);
    expect(performance().isRecording, isFalse);

    await run();
    expect(monitors.last.disposed, isTrue);
    expect(performance(), const PerformanceState());
  });
}
