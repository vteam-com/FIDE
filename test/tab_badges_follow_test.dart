import 'package:fide/models/git_status.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_git.dart';
import 'open_project_helper.dart';

void main() {
  /// The folder of the project opened.
  const projectPath = '/repo';

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: fakeGitOverrides(
        () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
      ),
    );
    addTearDown(container.dispose);
    openProjectAt(container, projectPath);
  });

  test('the Git badges never start reading the repository', () async {
    container
      ..listen(gitChangeCountProvider, (_, _) {})
      ..listen(gitPendingPushProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(gitChangeCountProvider), 0);
    expect(container.read(gitPendingPushProvider), isFalse);
    expect(
      container.read(gitRepoControllerProvider(projectPath).exists),
      isFalse,
    );
  });

  test('the Git badge counts the changes once the panel read them', () async {
    container.listen(gitChangeCountProvider, (_, _) {});

    await container.read(gitRepoControllerProvider(projectPath).future);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(gitChangeCountProvider), 1);
  });

  test('the Strings badge never starts the spelling check', () async {
    container.listen(stringsTabCountProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(stringsTabCountProvider), 0);
    expect(container.read(spellingProvider.exists), isFalse);
    expect(container.read(projectOverviewProvider.exists), isFalse);
  });

  test('the Info ring never starts an analysis of the quality', () async {
    container.listen(projectQualityBusyProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(projectQualityBusyProvider), isFalse);
    expect(container.read(dartAnalysisProvider.exists), isFalse);
    expect(container.read(healthIndicatorsProvider.exists), isFalse);
  });
}
