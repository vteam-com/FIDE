import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_status.dart';
import 'package:fide/models/command_runs.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_process_runner.dart';
import 'git_test_support.dart';
import 'open_project_helper.dart';
import 'platform_test_support.dart';
import 'test_files.dart';

/// The Android app's Gradle file, identified as [id].
String _gradle(String id) =>
    'android {\n'
    '    defaultConfig {\n'
    '        applicationId = "$id"\n'
    '        applicationIdSuffix = ".dev"\n'
    '    }\n'
    '}\n';

/// The iOS app's Xcode project, identified as [id], its tests first.
String _xcode(String id) =>
    '    PRODUCT_BUNDLE_IDENTIFIER = $id.RunnerTests;\n'
    '    PRODUCT_BUNDLE_IDENTIFIER = "\$(BASE_ID)";\n'
    '    PRODUCT_BUNDLE_IDENTIFIER = $id;\n';

void main() {
  final project = useTempDir('fide_platform_editor');

  /// Writes the app `shop_app` on Android and iOS, whose identifiers are
  /// of two organizations.
  void writeApp() => writeFiles(project().path, {
    'pubspec.yaml': 'name: shop_app\n',
    '.metadata': appMetadata(['root', 'android', 'ios']),
    'android/app/build.gradle.kts': _gradle('com.acme.shop'),
    'ios/Runner.xcodeproj/project.pbxproj': _xcode('com.other.shopApp'),
  });

  String read(String path) =>
      File(p.join(project().path, path)).readAsStringSync();

  group('adding a platform', () {
    test('creates its folder alone, named as the app, of the organization '
        'of its other Apple app, and gets the packages', () async {
      writeApp();
      final runner = flutterRunner();
      final steps = <String>[];

      await diskPlatformEditor(runner)
          .add(project().path, FlutterPlatform.macos, onStep: steps.add);

      final [create, get] = runner.runs;
      expect(
        create.join(' '),
        startsWith(
          'flutter create --no-pub --org com.other --project-name shop_app '
          '--platforms macos ',
        ),
      );
      expect(get.join(' '), 'flutter pub get');
      expect(read('macos/created.txt'), 'macos');
      expect(read('.metadata'), contains('platform: macos'));
      // Neither the counter app's test nor what was created apart is left
      expect(entriesOf(project().path), [
        '.dart_tool',
        '.metadata',
        'android',
        'ios',
        'macos',
        'pubspec.yaml',
      ]);
      expect(entriesOf(p.join(project().path, '.dart_tool')), isEmpty);
      expect(steps, [
        RunStrings.creatingPlatform('macOS'),
        RunStrings.gettingPackages,
      ]);
    });

    test(
      'tells the new app its identifier, of the same family first',
      () async {
        writeApp();
        final runner = ScriptedProcessRunner(
          onRun: (command) {
            createAsFlutter(command);
            if (command case ['flutter', 'create', ..., final app]) {
              final org = command[command.indexOf('--org') + 1];
              writeFile(
                p.join(app, 'linux', 'CMakeLists.txt'),
                'set(APPLICATION_ID "$org.shop_app")\n',
              );
            }
          },
        );

        expect(
          await diskPlatformEditor(runner)
              .add(project().path, FlutterPlatform.linux),
          'com.acme.shop_app',
        );
      },
    );

    test('says how to turn on a platform Flutter has off, the project as it '
        'was', () async {
      writeApp();

      await expectLater(
        diskPlatformEditor(flutterRunner(off: {'web'}))
            .add(project().path, FlutterPlatform.web),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('flutter config --enable-web'),
          ),
        ),
      );

      expect(Directory(p.join(project().path, 'web')).existsSync(), isFalse);
      expect(read('.metadata'), isNot(contains('web')));
      expect(entriesOf(p.join(project().path, '.dart_tool')), isEmpty);
    });

    test('changes nothing once cancelled', () async {
      writeApp();
      final cancel = AiCancelToken()..cancel();

      await expectLater(
        diskPlatformEditor(flutterRunner())
            .add(project().path, FlutterPlatform.web, cancel: cancel),
        throwsA(isA<AiCancelledException>()),
      );

      expect(Directory(p.join(project().path, 'web')).existsSync(), isFalse);
    });

    test('never touches a platform there, nor a plugin', () async {
      writeApp();
      final runner = flutterRunner();
      final editor = diskPlatformEditor(runner);

      await expectLater(
        editor.add(project().path, FlutterPlatform.ios),
        throwsStateError,
      );
      writeFile(p.join(project().path, '.metadata'), 'project_type: plugin\n');
      await expectLater(
        editor.add(project().path, FlutterPlatform.web),
        throwsStateError,
      );
      await expectLater(
        editor.remove(project().path, FlutterPlatform.ios),
        throwsStateError,
      );

      expect(runner.runs, isEmpty);
      expect(entriesOf(p.join(project().path, 'ios')), ['Runner.xcodeproj']);
    });
  });

  group('removing a platform', () {
    test('deletes its folder and what the metadata says of it', () async {
      writeApp();

      await diskPlatformEditor(flutterRunner())
          .remove(project().path, FlutterPlatform.android);

      expect(entriesOf(project().path), ['.metadata', 'ios', 'pubspec.yaml']);
      expect(read('.metadata'), isNot(contains('android')));
      expect(read('.metadata'), contains('platform: ios'));
    });

    test('tells first which files Git has no copy of: ignored, new or '
        'edited, but for those a build writes again', () async {
      writeApp();
      final path = project().path;
      writeFile(
        p.join(path, '.gitignore'),
        'key.properties\n*.jks\nlocal.properties\nPods/\n',
      );
      initGitRepo(path);
      commitAll(path);
      final editor = diskPlatformEditor(flutterRunner());

      expect(
        (await editor.removalOf(path, FlutterPlatform.android)).isUndoable,
        isTrue,
      );

      writeFiles(path, {
        'android/key.properties': 'storePassword=x\n',
        'android/app/upload.jks': 'key',
        'android/local.properties': 'sdk.dir=/sdk\n',
        'android/.gradle/cache': '',
        'android/app/build.gradle.kts': _gradle('com.acme.edited'),
        'android/new.txt': 'new',
        'ios/Pods/Pod.h': '',
      });

      final removal = await editor.removalOf(path, FlutterPlatform.android);
      expect(removal.isUndoable, isFalse);
      expect(removal.lost, [
        'android/app/build.gradle.kts',
        'android/app/upload.jks',
        'android/key.properties',
        'android/new.txt',
      ]);
      expect(
        (await editor.removalOf(path, FlutterPlatform.ios)).isUndoable,
        isTrue,
      );
    });

    test('is never undoable outside Git', () async {
      writeApp();

      final removal = await diskPlatformEditor(flutterRunner())
          .removalOf(project().path, FlutterPlatform.ios);

      expect(removal.isInGit, isFalse);
      expect(removal.isUndoable, isFalse);
    });
  });

  group('the AI agent', () {
    /// Opens the app on Android and iOS in a repository lacking
    /// [untracked] alone, or in none when null ([gitRunner]), the app of
    /// [building] running.
    ProjectPlatformsNotifier opened({
      List<String>? untracked,
      FlutterPlatform? building,
    }) {
      writeApp();
      final container = ProviderContainer(
        overrides: [
          platformEditorProvider.overrideWithValue(
            diskPlatformEditor(flutterRunner(), git: gitRunner(untracked)),
          ),
          if (building != null)
            commandRunnerProvider.overrideWith(
              () => ToldCommandRunner(
                CommandRuns(
                  statuses: {building.runActionId: ActionStatus.running},
                ),
              ),
            ),
        ],
      );
      addTearDown(container.dispose);
      openProjectAt(container, project().path);
      return container.read(projectPlatformsProvider.notifier);
    }

    test('adds a platform, and removes one Git brings back', () async {
      final platforms = opened(untracked: []);

      expect(
        await platforms.addForAgent(FlutterPlatform.web, AiCancelToken()),
        contains(RunStrings.platformAdded('Web', null)),
      );
      expect(
        await platforms.removeForAgent(FlutterPlatform.ios),
        contains(RunStrings.platformRemoved('iOS')),
      );

      expect(entriesOf(project().path), contains('web'));
      expect(entriesOf(project().path), isNot(contains('ios')));
    });

    test('never removes a platform its build works on', () async {
      final platforms = opened(untracked: [], building: FlutterPlatform.ios);

      await expectLater(
        platforms.removeForAgent(FlutterPlatform.ios),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains(RunStrings.platformIsBusy),
          ),
        ),
      );
      expect(entriesOf(project().path), contains('ios'));

      await platforms.removeForAgent(FlutterPlatform.android);
      expect(entriesOf(project().path), isNot(contains('android')));
    });

    test('never removes files Git has no copy of, naming them', () async {
      for (final (untracked, reason) in [
        (['key.properties'], 'android/key.properties'),
        (null, RunStrings.nothingBringsItBack),
      ]) {
        await expectLater(
          opened(untracked: untracked).removeForAgent(FlutterPlatform.android),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              allOf(contains(reason), contains(RunStrings.removePlatform)),
            ),
          ),
        );
        expect(entriesOf(project().path), contains('android'));
      }
    });
  });
}
