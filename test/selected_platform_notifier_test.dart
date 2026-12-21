import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';

import 'dart:io';

import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';
import 'open_project_helper.dart';

/// A project folder holding the folders of [platforms], deleted after the
/// test.
String _projectWith(Set<FlutterPlatform> platforms) {
  final project = Directory.systemTemp.createTempSync('fide_platforms_');
  addTearDown(() => project.deleteSync(recursive: true));
  for (final platform in platforms) {
    Directory(p.join(project.path, platform.name)).createSync();
  }
  return project.path;
}

/// A container on a macOS computer, its platform pick at [selected].
Future<ProviderContainer> _onMacWith(FlutterPlatform selected) async {
  final container = ProviderContainer(
    overrides: [hostPlatformProvider.overrideWithValue(FlutterPlatform.macos)],
  );
  addTearDown(container.dispose);
  await container.read(selectedPlatformProvider.notifier).select(selected);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('load restores the saved target, else keeps the default', () async {
    final (fresh, freshState) = notifierOf(selectedPlatformProvider);
    await fresh.load();
    expect(freshState(), SelectedPlatformNotifier.defaultPlatform);

    SharedPreferences.setMockInitialValues({
      PrefKeys.selectedPlatform: FlutterPlatform.macos.name,
    });
    final (restored, restoredState) = notifierOf(selectedPlatformProvider);
    await restored.load();
    expect(restoredState(), FlutterPlatform.macos);
  });

  test('select saves the target for the next launch', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(selectedPlatformProvider.notifier)
        .select(FlutterPlatform.linux);

    expect(container.read(selectedPlatformProvider), FlutterPlatform.linux);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.selectedPlatform), 'linux');
  });

  group('runnableOf', () {
    test("prefers the computer's own desktop, then web", () {
      expect(
        SelectedPlatformNotifier.runnableOf({
          FlutterPlatform.android,
          FlutterPlatform.web,
          FlutterPlatform.macos,
        }, FlutterPlatform.macos),
        FlutterPlatform.macos,
      );
      expect(
        SelectedPlatformNotifier.runnableOf({
          FlutterPlatform.android,
          FlutterPlatform.web,
        }, FlutterPlatform.macos),
        FlutterPlatform.web,
      );
    });

    test("leaves out what the computer can't build", () {
      expect(
        SelectedPlatformNotifier.runnableOf({
          FlutterPlatform.ios,
          FlutterPlatform.windows,
        }, FlutterPlatform.linux),
        isNull,
      );
      expect(
        SelectedPlatformNotifier.runnableOf({
          FlutterPlatform.ios,
        }, FlutterPlatform.macos),
        FlutterPlatform.ios,
      );
    });
  });

  test('a project opening on a platform it lacks shows one it runs, '
      'unsaved', () async {
    final container = await _onMacWith(FlutterPlatform.android);

    openProjectAt(
      container,
      _projectWith({FlutterPlatform.ios, FlutterPlatform.macos}),
    );

    expect(container.read(selectedPlatformProvider), FlutterPlatform.macos);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.selectedPlatform), 'android');
  });

  test('a project running on the platform picked keeps it', () async {
    final container = await _onMacWith(FlutterPlatform.ios);

    openProjectAt(
      container,
      _projectWith({FlutterPlatform.ios, FlutterPlatform.macos}),
    );

    expect(container.read(selectedPlatformProvider), FlutterPlatform.ios);
  });

  test('a project running on none keeps the platform picked, which says '
      'why', () async {
    final container = await _onMacWith(FlutterPlatform.android);

    openProjectAt(container, _projectWith({FlutterPlatform.windows}));

    expect(container.read(selectedPlatformProvider), FlutterPlatform.android);
  });
}
