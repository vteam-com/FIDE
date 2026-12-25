import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_system_watcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';

import '../test/test_files.dart';
import 'steps.dart';

/// Longest the async startup chain may take to show the last file.
const Duration _startupTimeout = Duration(seconds: 20);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('startup reopens the most recent project and its last file', (
    WidgetTester tester,
  ) async {
    // Minimal Flutter project that passes ProjectService validation
    final project = tempDir('fide_startup_');
    File(path.join(project.path, 'pubspec.yaml')).writeAsStringSync(
      'name: startup\ndependencies:\n  flutter:\n    sdk: flutter\n',
    );
    Directory(path.join(project.path, 'lib')).createSync();
    final mainDart = path.join(project.path, 'lib', 'main.dart');
    File(mainDart).writeAsStringSync('void main() {}\n');

    SharedPreferences.setMockInitialValues({
      PrefKeys.mruFolders: [project.path],
      PrefKeys.lastOpenedFile: mainDart,
    });

    final container = await pumpFide(
      tester,
      overrides: [
        fileSystemWatcherProvider.overrideWith(
          (_) => FileSystemWatcher(watchEnabled: false),
        ),
      ],
    );

    // Startup awaits preferences and project loading between frames
    final openTab = find.descendant(
      of: find.byKey(const Key('keyMruForFiles')),
      matching: find.text('main.dart'),
    );
    await waitForWidget(tester, openTab, _startupTimeout, 'last file open');

    expect(container.read(currentProjectPathProvider), project.path);
    expect(container.read(mruFoldersProvider).first, project.path);
    expect(openTab, findsOneWidget);
  });
}
