import 'package:fide/models/git_status.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_git.dart';
import 'notifier_container.dart';
import 'open_project_helper.dart';

void main() {
  /// The folder of the project opened.
  const projectPath = '/repo';

  late ProviderContainer container;

  setUp(() {
    container = testContainer(
      overrides: fakeGitOverrides(
        () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
      ),
    );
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

  test('the Test badge never starts the quality analysis', () async {
    container.listen(qualityIssueCountProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(qualityIssueCountProvider), 0);
    expect(container.read(projectQualityProvider.exists), isFalse);
    expect(container.read(projectOverviewProvider.exists), isFalse);
  });

  test('the Strings badge never starts the spelling check', () async {
    container.listen(stringsTabCountProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(stringsTabCountProvider), 0);
    expect(container.read(spellingProvider.exists), isFalse);
    expect(container.read(projectOverviewProvider.exists), isFalse);
  });

  test('the Strings badge counts the app\'s unknown words, as the '
      'overview does, not those only the tests hold', () async {
    const report = SpellingReport(
      rootPath: projectPath,
      wordsChecked: 10,
      distinctWords: 5,
      appDistinctWords: 4,
      findings: [
        SpellingFinding(
          location: SourceLocation('$projectPath/lib/a.dart', 1),
          word: 'landsacpe',
        ),
        SpellingFinding(
          location: SourceLocation('$projectPath/test/a_test.dart', 1),
          word: 'fakeid',
        ),
      ],
    );
    final scoped = testContainer(
      overrides: [spellingProvider.overrideWith((_) async => report)],
    );
    scoped.listen(stringsTabCountProvider, (_, _) {});

    await scoped.read(spellingProvider.future);
    await Future<void>.delayed(Duration.zero);

    expect(scoped.read(stringsTabCountProvider), 1);
  });

  test('the Info ring never starts an analysis of the quality', () async {
    container.listen(projectQualityBusyProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    expect(container.read(projectQualityBusyProvider), isFalse);
    expect(container.read(dartAnalysisProvider.exists), isFalse);
    expect(container.read(healthIndicatorsProvider.exists), isFalse);
  });
}
