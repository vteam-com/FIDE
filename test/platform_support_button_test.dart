import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/blocking_task_dialog.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/command_runs.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/panels/left/execute_panel.dart';
import 'package:fide/providers/app_icon_review_provider.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'open_project_helper.dart';
import 'platform_test_support.dart';
import 'test_files.dart';
import 'widget_test_support.dart';

void main() {
  final project = useTempDir('fide_platform_button');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    writeFiles(project().path, {
      'pubspec.yaml': 'name: shop\n',
      '.metadata': appMetadata(['root', 'macos', 'android']),
      'macos/Runner/Info.plist': '',
      'android/build.gradle.kts': '',
    });
  });

  /// Whether the project has [platform]'s folder.
  bool has(FlutterPlatform platform) =>
      Directory(p.join(project().path, platform.name)).existsSync();

  /// Pumps the Run & Debug tab of the project on a Mac, [platform] picked,
  /// its commands as [runs] tells them, in a repository lacking [untracked]
  /// alone, or in none when null ([gitRunner]).
  Future<ProviderContainer> pumpTab(
    WidgetTester tester,
    FlutterPlatform platform, {
    CommandRuns? runs,
    List<String>? untracked = const [],
  }) async {
    final container = await pumpApp(
      tester,
      ExecutePanel(projectPath: project().path),
      overrides: [
        hostPlatformProvider.overrideWithValue(FlutterPlatform.macos),
        appIconReviewProvider.overrideWith((_) async => null),
        platformEditorProvider.overrideWithValue(
          diskPlatformEditor(flutterRunner(), git: gitRunner(untracked)),
        ),
        if (runs != null)
          commandRunnerProvider.overrideWith(() => ToldCommandRunner(runs)),
      ],
    );
    openProjectAt(container, project().path);
    await container.read(selectedPlatformProvider.notifier).select(platform);
    await tester.pumpAndSettle();
    return container;
  }

  /// Taps the button labeled [label], then lets its work run until [until].
  Future<void> tapAndWait(
    WidgetTester tester,
    String label,
    Finder until,
  ) async {
    await tester.tap(find.text(label).last);
    await settle(tester, until: () => until.evaluate().isNotEmpty);
    expect(until, findsWidgets);
  }

  testWidgets('a platform the project lacks is added at a click, its '
      'actions then ready', (tester) async {
    final container = await pumpTab(tester, FlutterPlatform.web);
    expect(find.text('The project has no Web folder.'), findsOneWidget);
    expect(find.text(RunStrings.removePlatform), findsNothing);
    expect(find.text(RunStrings.lastBuild), findsNothing);

    await tapAndWait(
      tester,
      RunStrings.addPlatform,
      find.text(RunStrings.platformAdded('Web', null)),
    );
    await tester.tap(find.text(AppStrings.close));
    await tester.pumpAndSettle();

    expect(has(FlutterPlatform.web), isTrue);
    expect(
      container.read(projectPlatformsProvider),
      contains(FlutterPlatform.web),
    );
    expect(find.text(RunStrings.addPlatform), findsNothing);
    expect(find.text(RunStrings.removePlatform), findsOneWidget);
    expect(find.text('The project has no Web folder.'), findsNothing);
  });

  testWidgets('a platform the computer cannot build says so, and is added '
      'all the same', (tester) async {
    await pumpTab(tester, FlutterPlatform.windows);

    expect(
      find.text(
        'The project has no Windows folder.\n'
        'You cannot build Windows apps from macOS.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('a platform is removed once confirmed, naming the files Git '
      'has no copy of', (tester) async {
    await pumpTab(
      tester,
      FlutterPlatform.android,
      untracked: ['key.properties', 'local.properties'],
    );

    await tapAndWait(
      tester,
      RunStrings.removePlatform,
      find.textContaining('android/key.properties'),
    );
    await tester.tap(find.text(AppStrings.cancel));
    await settle(
      tester,
      until: () => find.byType(BlockingTaskDialog).evaluate().isEmpty,
    );
    expect(has(FlutterPlatform.android), isTrue);

    await tapAndWait(
      tester,
      RunStrings.removePlatform,
      find.textContaining('android/key.properties'),
    );
    await tapAndWait(
      tester,
      AppStrings.remove,
      find.text(RunStrings.platformRemoved('Android')),
    );
    await tester.tap(find.text(AppStrings.close));
    await tester.pumpAndSettle();

    expect(has(FlutterPlatform.android), isFalse);
    expect(has(FlutterPlatform.macos), isTrue);
    expect(find.text(RunStrings.addPlatform), findsOneWidget);
  });

  for (final (untracked, told, where) in [
    (const <String>[], RunStrings.gitBringsItBack, 'in Git'),
    (null, RunStrings.nothingBringsItBack, 'outside Git'),
  ]) {
    testWidgets('a platform $where says what brings it back', (tester) async {
      await pumpTab(tester, FlutterPlatform.android, untracked: untracked);

      await tapAndWait(
        tester,
        RunStrings.removePlatform,
        find.textContaining(told),
      );
    });
  }

  testWidgets('a platform whose app runs is not removed under it', (
    tester,
  ) async {
    await pumpTab(
      tester,
      FlutterPlatform.macos,
      runs: CommandRuns(
        statuses: {FlutterPlatform.macos.debugActionId: ActionStatus.live},
      ),
    );

    expect(
      tester.widget<SecondaryButton>(find.byType(SecondaryButton)).onPressed,
      isNull,
    );
    expect(find.byTooltip(RunStrings.platformIsBusy), findsOneWidget);
  });
}
