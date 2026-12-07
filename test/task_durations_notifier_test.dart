import 'dart:async';
import 'dart:convert';

import 'package:fide/constants/constants.dart';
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

  test('a run timed while the saved durations load keeps them', () async {
    SharedPreferences.setMockInitialValues({
      '${PrefKeys.taskDurationsPrefix}/a': jsonEncode({'log/clean': 4000}),
    });
    final prefs = Completer<SharedPreferences>();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWith((_) => prefs.future)],
    );
    addTearDown(container.dispose);
    container.read(currentProjectPathProvider.notifier).state = '/a';

    const took = Duration(seconds: 90);
    final record = container
        .read(taskDurationsProvider.notifier)
        .record('log/build', took);
    prefs.complete(await SharedPreferences.getInstance());
    await record;

    const durations = {'log/clean': Duration(seconds: 4), 'log/build': took};
    expect(container.read(taskDurationsProvider), durations);
    final next = open('/a')..read(taskDurationsProvider);
    await pumpEventQueue();
    expect(next.read(taskDurationsProvider), durations);
  });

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
