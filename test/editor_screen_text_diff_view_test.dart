import 'package:fide/models/git_status.dart';
import 'package:fide/panels/center/editor/editor_screen_text_diff_view.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_git.dart';
import 'widget_test_support.dart';

void main() {
  const project = '/project';
  const committed = 'a\nb\nc\nd\ne\n';
  const modified = 'A\nb\nc\nd\nE\n';
  final stage = find.byTooltip('Stage Change');
  final unstage = find.byTooltip('Unstage Change');

  /// Pumps the diff of a file of which [diffs] tells what is staged.
  Future<void> pump(WidgetTester tester, FakeGitDiffs diffs) async {
    await pumpApp(
      tester,
      EditorScreenTextDiffView(
        filePath: '$project/a.txt',
        oldText: committed,
        newText: modified,
        onDiscardChange: (_) {},
      ),
      overrides: [
        currentProjectPathProvider.overrideWithValue(project),
        gitStatusReaderProvider.overrideWithValue(
          FakeGitStatusReader(
            () => GitStatus(staged: [], unstaged: ['a.txt'], untracked: []),
          ),
        ),
        gitHistoryProvider.overrideWithValue(const FakeGitHistory()),
        gitDiffStatsReaderProvider.overrideWithValue(FakeGitDiffStatsReader()),
        gitDiffsProvider.overrideWithValue(diffs),
        gitWorkTreeProvider.overrideWithValue(FakeGitWorkTree(diffs)),
      ],
    );
    await settle(tester);
  }

  testWidgets('a change is staged alone, then unstaged', (tester) async {
    final diffs = FakeGitDiffs()..stagedText = committed;
    await pump(tester, diffs);
    expect(stage, findsNWidgets(2));

    await tester.tap(stage.last);
    await settle(tester);
    expect(diffs.stagedText, 'a\nb\nc\nd\nE\n');
    expect(stage, findsOneWidget);

    await tester.tap(unstage);
    await settle(tester);
    expect(diffs.stagedText, committed);
    expect(stage, findsNWidgets(2));
    await tester.pumpAndSettle();
  });

  testWidgets('a file not in the index offers Discard Change alone', (
    tester,
  ) async {
    await pump(tester, FakeGitDiffs());

    expect(stage, findsNothing);
    expect(find.byTooltip('Discard Change'), findsNWidgets(2));
  });
}
