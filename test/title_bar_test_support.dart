import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/app_title_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test_support.dart';

/// The path of the project [demoProjectOverrides] open.
const demoProjectPath = '/demo';

/// The overrides opening the project at [demoProjectPath].
List<Override> get demoProjectOverrides => [
  projectLoadedProvider.overrideWith((_) => true),
  currentProjectPathProvider.overrideWith((_) => demoProjectPath),
];

/// Pumps the title bar, with no menus, with the demo project open
/// ([demoProjectOverrides]) and [overrides], or under [container], which
/// the test disposes after it.
Future<ProviderContainer> pumpTitleBar(
  WidgetTester tester, {
  List<Override> overrides = const [],
  ProviderContainer? container,
}) {
  if (container != null) addTearDown(container.dispose);
  return pumpApp(
    tester,
    const AppTitleBar(menus: []),
    overrides: [...demoProjectOverrides, ...overrides],
    container: container,
  );
}
