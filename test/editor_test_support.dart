import 'package:fide/constants/core_constants.dart';
import 'package:fide/panels/center/center_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test_support.dart';

/// A container for the editor, disposed after the test, with
/// [overrides]: no git, so the header shows no change counts, and no
/// saved preferences, such as the View as Markdown choice.
ProviderContainer editorContainer({List<Override> overrides = const []}) {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      gitDiffStatsProvider.overrideWith((_, _) async => null),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Lets the fonts a view loads for real from the assets arrive, then
/// relayouts for them.
Future<void> settleFonts(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(AppDuration.updateDebounce));
  await tester.pump();
}

/// Opens [path] in [container]'s editor and shows the center panel with
/// it, its fonts loaded.
Future<void> pumpEditor(
  WidgetTester tester,
  ProviderContainer container,
  String path,
) async {
  await tester.runAsync(
    () => container.read(openDocumentsProvider.notifier).open(path),
  );
  await pumpApp(tester, const CenterPanel(), container: container);
  await settleFonts(tester);
}
