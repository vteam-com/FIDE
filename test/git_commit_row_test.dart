import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_commit_file.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/git_remote.dart';
import 'package:fide/panels/left/git_commit_row.dart';
import 'package:fide/providers/git_commit_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpRow(
    WidgetTester tester, {
    bool unpushed = false,
    bool expanded = false,
  }) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        gitRemoteProvider.overrideWith(
          (_, _) async => GitRemote.parse('git@github.com:o/r.git'),
        ),
        gitCommitFilesProvider.overrideWith(
          (_, _) async => [
            GitCommitFile(
              path: 'lib/main.dart',
              status: GitFileStatus.modified,
              stats: GitDiffStats(added: 3, removed: 1, isNewFile: false),
            ),
          ],
        ),
      ],
      child: MaterialApp(
        home: Material(
          child: CommitRow(
            GitCommit(
              hash: 'a3c6b33deadbeef',
              author: 'JP Duplessis',
              message: 'Git: name who made each commit',
              date: DateTime.now(),
              isUnpushed: unpushed,
            ),
            projectPath: '/repo',
            isExpanded: expanded,
            onToggle: () {},
          ),
        ),
      ),
    ),
  );

  testWidgets('shows who, the subject, when and the short hash', (
    tester,
  ) async {
    await pumpRow(tester);
    expect(find.text('JD'), findsOneWidget);
    expect(find.text('Git: name who made each commit'), findsOneWidget);
    expect(find.text('now · a3c6b33'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_circle_up), findsNothing);
    expect(find.text('JP Duplessis'), findsNothing);
  });

  testWidgets('marks a commit not pushed yet', (tester) async {
    await pumpRow(tester, unpushed: true);
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
  });

  testWidgets('opened, names the author, lists the files and links the '
      'remote', (tester) async {
    await pumpRow(tester, expanded: true);
    await tester.pumpAndSettle();
    expect(find.text('JP Duplessis'), findsOneWidget);
    expect(find.text('a3c6b33deadbeef'), findsOneWidget);
    expect(find.textContaining('main.dart'), findsWidgets);
    expect(find.byIcon(Icons.public), findsWidgets);
    expect(find.byTooltip('Open on GitHub'), findsWidgets);
  });
}
