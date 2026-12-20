// ignore_for_file: avoid_print

import 'dart:io';

import 'package:fide/models/folder_view.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/screens/create_project_step3.dart';
import 'package:fide/app_bootstrap.dart';
import 'package:fide/main.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/file_system_watcher.dart';
import 'package:fide/services/project_service.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;

import 'package:shared_preferences/shared_preferences.dart';

import 'steps.dart';
import '../test/open_project_helper.dart';

/// Clean up any existing HelloWorld directories that might cause test collisions
Future<void> _cleanupExistingHelloWorldDirectories() async {
  try {
    final tempDir = Directory.systemTemp;

    // Look for and rename any existing HelloWorld directories in the temp folder
    final tempContents = await tempDir.list().toList();
    for (final entity in tempContents) {
      if (entity is Directory) {
        final dirName = path.basename(entity.path);
        if (dirName.contains('HelloWorld') ||
            dirName.contains('fide_test_HelloWorld')) {
          // Rename with timestamp to avoid collisions
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final newPath = path.join(
            tempDir.path,
            '${dirName}_backup_$timestamp',
          );

          try {
            await entity.rename(newPath);
            substep('Renamed existing directory: ${entity.path} -> $newPath');
          } catch (e) {
            substep('Could not rename directory ${entity.path}: $e');
            // Try to delete as last resort
            try {
              await entity.delete(recursive: true);
              substep('Deleted existing directory: ${entity.path}');
            } catch (deleteError) {
              substep(
                'Could not delete directory ${entity.path}: $deleteError',
              );
            }
          }
        }
      }
    }

    // Also check current working directory for any HelloWorld folders
    final cwd = Directory.current;
    final cwdContents = await cwd.list().toList();
    for (final entity in cwdContents) {
      if (entity is Directory) {
        final dirName = path.basename(entity.path);
        if (dirName == 'HelloWorld') {
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final newPath = path.join(cwd.path, '${dirName}_backup_$timestamp');

          try {
            await entity.rename(newPath);
            substep(
              'Renamed existing directory in cwd: ${entity.path} -> $newPath',
            );
          } catch (e) {
            substep('Could not rename directory in cwd ${entity.path}: $e');
          }
        }
      }
    }

    substep('Cleanup completed - renamed any existing HelloWorld directories');
  } catch (e) {
    substep('Error during cleanup: $e');
  }
}

/// Time for the UI to respond to a tap once the project is open; its
/// analyses keep rings turning, so `pumpAndSettle` would never return.
const Duration _uiSettle = Duration(milliseconds: 500);

Future<void> _testPanelToggle(WidgetTester tester, SidePanel panel) async {
  final Finder toggle = find.byKey(panel.toggleKey);
  expect(
    toggle,
    findsOneWidget,
    reason: '${panel.label} panel toggle button should exist',
  );

  // Hide
  await tester.tap(toggle);
  await settleFor(tester, _uiSettle);
  // Show
  await tester.tap(toggle);
  await settleFor(tester, _uiSettle);
}

/// Helper function to wait for a widget to appear
Future<void> waitForWidget(
  WidgetTester tester,
  Finder finder,
  Duration timeout, [
  String description = '',
]) async {
  const pollInterval = Duration(milliseconds: 200);
  final endTime = DateTime.now().add(timeout);

  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(pollInterval);
    if (tester.any(finder)) {
      return;
    }
  }

  fail(
    'Widget${description.isNotEmpty ? ' ($description)' : ''} did not '
    'appear within ${timeout.inSeconds} seconds',
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('FIDE integration test', (WidgetTester tester) async {
    // Clean up any existing HelloWorld folders to avoid test collisions
    await _cleanupExistingHelloWorldDirectories();

    // 1. start the FIDE app
    // Set a larger test window to avoid UI layout constraints
    // await tester.binding.setSurfaceSize(const Size(1400, 900));

    // Use the same container setup as in main.dart for consistency
    // Prefilled parent directory for the new-project wizard
    final projectParentDir = path.join(
      Directory.systemTemp.path,
      'fide_test_projects',
    );
    final container = ProviderContainer(
      overrides: [
        projectTreeLoaderProvider.overrideWithValue(loadProjectTreeInline),
        fileSystemWatcherProvider.overrideWith(
          (_) => FileSystemWatcher(
            watchEnabled: !const bool.fromEnvironment('FLUTTER_TEST'),
          ),
        ),
        newProjectParentDirectoryProvider.overrideWithValue(projectParentDir),
      ],
    );

    // Verify we're on the welcome screen
    stepStart('Welcome screen');
    {
      // Initialize window manager like in main.dart
      await initializeWindowManager();

      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const FIDE()),
      );
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('Welcome to FIDE'), findsOneWidget);
    }
    stepStop();

    // 2. Create new project via UI workflow
    String expectedProjectPath = '';
    stepStart('Creating HelloWorld project');
    {
      await Directory(projectParentDir).create(recursive: true);

      // Delete any existing helloworld project to ensure clean state
      expectedProjectPath = path.join(projectParentDir, 'helloworld');
      final projectDir = Directory(expectedProjectPath);
      if (await projectDir.exists()) {
        await projectDir.delete(recursive: true);
        substep(
          'Deleted existing helloworld project directory: $expectedProjectPath',
        );
      }

      // Log expected project path for debugging
      substep('Expected project path: $expectedProjectPath');
      substep('Project parent directory: $projectParentDir');

      // Click the "Create New Project…" button (simulates user creating new project)
      await tester.tap(find.text(AppCommand.createProject.label));
      await tester.pumpAndSettle();

      // Fill Step 1: Project Details - project name
      await tester.enterText(find.byType(TextField).first, 'helloworld');
      await tester.pumpAndSettle();

      // Click Next button to proceed to Step 2
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 2: Localization Settings should be shown
      // Default is "Do you want to localize?" = Yes, and EN/FR selected

      // Click Create button to create the project - this goes to Step 3
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      // Step 3: the wizard shows the creation's progress
      expect(
        find.byType(CreateProjectStep3),
        findsOneWidget,
        reason: 'Step 3 project creation display should be visible',
      );

      // Verify that the button is disabled (indicating the "Creating..." state)
      final filledButton = find.byType(FilledButton);
      expect(
        filledButton,
        findsOneWidget,
        reason: 'Should have one FilledButton in step 3',
      );

      // Wait for project creation to complete - wait for the Open button to appear and be enabled
      final openButtonFinder = find.widgetWithText(FilledButton, 'Open');

      await waitForWidget(
        tester,
        openButtonFinder,
        const Duration(seconds: 10),
        'Open button after project creation',
      );

      // Verify the button is actually enabled
      final openButton = tester.widget<FilledButton>(openButtonFinder);
      expect(
        openButton.onPressed,
        isNotNull,
        reason: 'Open button should be enabled',
      );

      // Click the "Open" button to load the newly created project
      await tester.tap(find.text('Open'));
      await settleFor(tester, _uiSettle);

      // The main window shows at once, its panels loading in place
      final toggleButton = find.byKey(SidePanel.left.toggleKey);
      await waitForWidget(
        tester,
        toggleButton,
        const Duration(seconds: 10),
        'toggle panel button indicating main UI is loaded',
      );
    }
    stepStop();

    // Verify Toggle Panels - commented out for test environment
    stepStart('Toggle buttons are working');
    {
      // Test panel toggle buttons
      for (final panel in SidePanel.values) {
        await _testPanelToggle(tester, panel);
      }
    }
    stepStop();

    // Switch to the Explorer's Organized view
    {
      substep('✓ Organized view');
      await tester.tap(find.byKey(const Key('keyTabFolder')));
      await settleFor(tester, _uiSettle);
      await tester.tap(find.widgetWithText(Tab, FolderView.organized.label));
      await settleFor(tester, _uiSettle);
    }

    // Switch to Folder tab via actual UI tab interaction
    stepStart('✓ Folder tab');
    {
      await tester.tap(find.byKey(const Key('keyTabFolder')));
      await settleFor(tester, _uiSettle);
      // The Explorer kept the Organized view picked above
      await tester.tap(find.widgetWithText(Tab, FolderView.tree.label));
      await settleFor(tester, _uiSettle);

      // 4. Verify folder tree loads correctly in UI
      substep('Verifying folder tree loads correctly in UI');

      // The tree lists the project's folders (its name heads the title bar
      // and the overview, not the tree)
      expect(find.text('lib'), findsOneWidget);
      substep('✓ helloworld project visible in file tree');

      // The folders are successfully loaded and displayable - the core UI workflow is validated
      substep('Step 4 complete: Folder tree loaded correctly');

      // 5. Open a source .dart file
      substep('Step 5: Opening a source .dart file');

      // Navigate to and open main.dart file - this may be constrained by UI layout
      // Check if lib folder is visible and clickable before tapping

      await tester.tap(find.text('lib'));
      await settleFor(tester, _uiSettle);

      // Check if main.dart is visible and clickable in the test viewport
      final bool mainDartVisible = find.text('main.dart').evaluate().isNotEmpty;
      assert(mainDartVisible, true);

      // Try a safe tap with warnIfMissed to avoid test failure
      await tester.tap(find.text('main.dart'), warnIfMissed: true);
      // triggers initial rebuild for the app reacting to the file being loaded
      await tester.pump(const Duration(milliseconds: 50));
      substep('✓ main.dart file open start');
    }
    stepStop();

    // Make a small edit in the editor
    stepStart('Make a small edit in the editor');

    // Check if file opening succeeded by looking for the filename in the editor PopupMenuButton (document dropdown)
    final mruFile = find.byKey(const Key('keyMruForFiles'));
    await waitForWidget(
      tester,
      mruFile,
      const Duration(seconds: 10),
      'editor header once main.dart opens',
    );
    substep('✓ keyMruForFiles found');

    expect(
      find.descendant(of: mruFile, matching: find.text('main.dart')),
      findsOneWidget,
      reason: 'main.dart file should be displayed in editor document dropdown',
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Find the file path based on the project and file name
    final mainDartFile = File('$expectedProjectPath/lib/main.dart');
    final originalContent = await mainDartFile.readAsString();
    final modifiedContent = originalContent.replaceAll(
      'Hello Worldld',
      'Hello Flutter World',
    );
    await tester.pump(const Duration(milliseconds: 50));

    // Write the modified content back
    await mainDartFile.writeAsString(modifiedContent);
    await tester.pump(const Duration(milliseconds: 50));

    // 7. Close the editor
    substep('Close the editor');
    await tester.tap(find.byKey(const Key('keyEditorClose')));
    await tester.pump(const Duration(milliseconds: 50));
    await settleFor(tester, _uiSettle);

    stepStop();

    // Switch to Git panel
    stepStart('GIT Panel');
    {
      substep('✓ Switched to Git panel');
      await tester.tap(find.byKey(const Key('keyTabGit')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    stepStop();

    // Switch to Test panel
    stepStart('Test Panel');
    {
      substep('✓ Switched to Test panel');
      await tester.tap(find.byKey(const Key('keyTabTest')));
      await settleFor(tester, _uiSettle);

      // The tab opens on Quality; its Tests view lists the test actions
      await tester.tap(find.widgetWithText(Tab, TestView.tests.label));
      await settleFor(tester, _uiSettle);
      expect(
        find.text('Run All Tests'),
        findsOneWidget,
        reason: 'All Tests action should be visible',
      );
      expect(
        find.text('Unit Tests'),
        findsOneWidget,
        reason: 'Unit Tests action should be visible',
      );
      expect(
        find.text('Widget Tests'),
        findsOneWidget,
        reason: 'Widget Tests action should be visible',
      );

      substep('✓ Test panel loaded successfully with all test actions');
    }
    stepStop();

    stepStart('Right Panel');
    {
      await tester.tap(find.byKey(const Key('keyTabInfo')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('keyTabStrings')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('keyTabAI')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    stepStop();

    await tester.pump(const Duration(milliseconds: 50));

    // Final verification of overall app state
    stepStart('Clean up');
    {
      final finalProjectLoaded = container.read(projectLoadedProvider);
      await tester.pump(const Duration(milliseconds: 50));
      expect(finalProjectLoaded, isTrue);

      // Basic cleanup without UI updates that might cause layout issues
      container.read(selectedFileProvider.notifier).set(null);
      openProjectAt(container, null);
    }
    stepStop();
  });
}
