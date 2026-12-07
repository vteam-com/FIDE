import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/task_durations_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// A container with the project at [projectPath] open.
  ProviderContainer open(String projectPath) {
    final container = ProviderContainer()
      ..read(currentProjectPathProvider.notifier).state = projectPath;
    addTearDown(container.dispose);
    return container;
  }

  test('keeps the durations of each project across launches', () async {
    const took = Duration(seconds: 90);
    await open('/a')
        .read(taskDurationsProvider.notifier)
        .record('log/build', took);

    final next = open('/a');
    next.read(taskDurationsProvider);
    await pumpEventQueue();
    expect(next.read(taskDurationsProvider), {'log/build': took});

    final other = open('/b');
    other.read(taskDurationsProvider);
    await pumpEventQueue();
    expect(other.read(taskDurationsProvider), isEmpty);
  });
}
