import 'dart:async';

import 'package:fide/models/project_metrics.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'open_project_helper.dart';

void main() {
  late Completer<SharedPreferences> prefs;
  late ProviderContainer container;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    prefs = Completer<SharedPreferences>();
    container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWith((_) => prefs.future)],
    );
  });

  tearDown(() => container.dispose());

  test('shows metrics while preferences load, then caches them', () async {
    openProjectAt(container, '/a');
    const metrics = ProjectMetrics(name: 'a');

    final update = container
        .read(projectMetricsProvider.notifier)
        .updateMetrics('/a', metrics);

    expect(container.read(projectMetricsProvider), same(metrics));
    prefs.complete(await SharedPreferences.getInstance());
    await update;
    expect(container.read(projectMetricsProvider), same(metrics));
  });

  test('loads the cached metrics of the project opened', () async {
    prefs.complete(await SharedPreferences.getInstance());
    openProjectAt(container, '/a');
    await container
        .read(projectMetricsProvider.notifier)
        .updateMetrics('/a', const ProjectMetrics(name: 'a'));

    openProjectAt(container, '/b');
    expect(container.read(projectMetricsProvider).name, isNull);

    openProjectAt(container, '/a');
    container.read(projectMetricsProvider);
    await pumpEventQueue();
    expect(container.read(projectMetricsProvider).name, 'a');
  });

  test('drops metrics that end after another project opened', () async {
    prefs.complete(await SharedPreferences.getInstance());
    openProjectAt(container, '/a');
    final metrics = container.read(projectMetricsProvider.notifier);

    openProjectAt(container, '/b');
    container.read(projectMetricsProvider);
    await metrics.updateMetrics('/a', const ProjectMetrics(name: 'a'));
    await container
        .read(projectMetricsProvider.notifier)
        .updateMetrics('/a', const ProjectMetrics(name: 'a'));

    expect(container.read(projectMetricsProvider).name, isNull);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getKeys().where((key) => key.endsWith('/b')), isEmpty);
  });
}
