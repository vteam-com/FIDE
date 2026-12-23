import 'package:fide/models/git_status.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/badge_sources.dart';
import 'package:fide/providers/file_layout_review_provider.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:fide/providers/repeated_settings_review_provider.dart';
import 'package:fide/providers/view_dialog_review_provider.dart';
import 'package:fide/services/idle_gate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_git.dart';
import 'notifier_container.dart';
import 'open_project_helper.dart';

/// How long the gate under test waits for the user to pause.
const Duration _pause = Duration(milliseconds: 10);

/// The folder of the project opened.
const String _projectPath = '/repo';

/// A packages' check finding nothing, running no `pub`.
class _NoUpdates extends PackageUpdatesNotifier {
  @override
  Future<PubOutdated?> build() async => null;
}

void main() {
  group('IdleGate', () {
    test('runs an action once the user pauses, not while touched', () async {
      final gate = IdleGate(_pause);
      addTearDown(gate.dispose);
      var runs = 0;
      gate.whenIdle(() => runs++);

      // Interaction keeps restarting the wait
      for (var touch = 0; touch < 3; touch++) {
        await Future<void>.delayed(_pause ~/ 2);
        gate.touch();
      }
      expect(runs, 0);

      await Future<void>.delayed(_pause * 2);
      expect(runs, 1);

      // Released actions never run again
      gate.touch();
      await Future<void>.delayed(_pause * 2);
      expect(runs, 1);
    });

    test('a dropped action never runs', () async {
      final gate = IdleGate(_pause);
      addTearDown(gate.dispose);
      var ran = false;
      gate.whenIdle(() => ran = true)();

      await Future<void>.delayed(_pause * 2);
      expect(ran, isFalse);
    });
  });

  group('badgeSourcesProvider', () {
    late ProviderContainer container;

    setUp(() {
      container = testContainer(
        overrides: [
          ...fakeGitOverrides(
            () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
          ),
          userIdleProvider.overrideWith((ref) {
            final gate = IdleGate(_pause);
            ref.onDispose(gate.dispose);
            return gate;
          }),
          projectOverviewProvider.overrideWith((_) async => null),
          spellingProvider.overrideWith((_) async => null),
          packageUpdatesProvider.overrideWith(_NoUpdates.new),
          fileLayoutReviewProvider.overrideWith((_) async => null),
          repeatedSettingsReviewProvider.overrideWith((_) async => null),
          viewDialogReviewProvider.overrideWith((_) async => null),
        ],
      );
      openProjectAt(container, _projectPath);
      container
        ..listen(badgeSourcesProvider, (_, _) {})
        ..listen(gitChangeCountProvider, (_, _) {});
    });

    test('the Git badge counts the changes once the user pauses, its tab '
        'never opened', () async {
      expect(
        container.read(gitRepoControllerProvider(_projectPath).exists),
        isFalse,
      );

      await Future<void>.delayed(_pause * 2);
      await container.read(gitRepoControllerProvider(_projectPath).future);
      await Future<void>.delayed(Duration.zero);

      expect(container.read(gitChangeCountProvider), 1);
      expect(container.read(fileLayoutReviewProvider.exists), isTrue);
      expect(container.read(spellingProvider.exists), isTrue);
    });

    test('closing the project before the pause starts nothing', () async {
      openProjectAt(container, null);

      await Future<void>.delayed(_pause * 2);

      expect(
        container.read(gitRepoControllerProvider(_projectPath).exists),
        isFalse,
      );
      expect(container.read(spellingProvider.exists), isFalse);
    });
  });
}
