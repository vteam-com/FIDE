import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/panels/left/git_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/services/git_porcelain.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_git.dart';

/// Changed files in the repository.
const int _fileCount = 40;

/// [_fileCount] files changed and not staged.
GitStatus _changedFiles() => GitStatus(
  staged: [],
  unstaged: [for (var i = 0; i < _fileCount; i++) 'file$i.dart'],
  untracked: [],
);

/// The Git panel of the repository at `/repo` whose status [status]
/// builds, by default [_changedFiles].
Widget _panel([GitStatus Function() status = _changedFiles]) => ProviderScope(
  overrides: fakeGitOverrides(status),
  child: const MaterialApp(
    home: Scaffold(body: GitPanel(projectPath: '/repo')),
  ),
);

void main() {
  testWidgets('a moved file is one row, with where it moved from', (
    tester,
  ) async {
    await tester.pumpWidget(
      _panel(() {
        final status = GitStatus(staged: [], unstaged: [], untracked: []);
        GitPorcelain.classify(' D', 'lib/widgets/home.dart', status);
        GitPorcelain.classify('??', 'lib/views/home.dart', status);
        return status..addMove('lib/widgets/home.dart', 'lib/views/home.dart');
      }),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FileNameWidget), findsOneWidget);
    expect(find.text('Untracked'), findsNothing);
    expect(find.text('home.dart'), findsOneWidget);
    expect(find.text(' ← lib/widgets/home.dart'), findsOneWidget);
    expect(
      find.byTooltip('lib/views/home.dart\n\nMoved from lib/widgets/home.dart'),
      findsOneWidget,
    );
  });

  testWidgets('a conflict shows in its pane, above, and blocks Commit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _panel(() {
        final status = GitStatus(staged: [], unstaged: [], untracked: []);
        GitPorcelain.classify('UU', 'lib/a.dart', status);
        GitPorcelain.classify('M ', 'lib/b.dart', status);
        return status;
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Conflicts'), findsOneWidget);
    expect(find.text('a.dart'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Conflicts')).dy,
      lessThan(tester.getTopLeft(find.text('Staged Changes')).dy),
    );
    expect(find.byTooltip('Stage'), findsWidgets);
    expect(find.byTooltip('Discard Changes'), findsNothing);
    final commit = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Commit'),
        matching: find.bySubtype<FilledButton>(),
      ),
    );
    expect(commit.onPressed, isNull);
    expect(
      find.byTooltip(AppStrings.resolveConflictsBeforeCommit),
      findsOneWidget,
    );
  });

  testWidgets(
    'without a conflict, no Conflicts pane and Commit enabled once a message is typed',
    (tester) async {
      await tester.pumpWidget(
        _panel(() {
          final status = GitStatus(staged: [], unstaged: [], untracked: []);
          GitPorcelain.classify('M ', 'lib/b.dart', status);
          return status;
        }),
      );
      await tester.pumpAndSettle();

      expect(find.text('Conflicts'), findsNothing);
      FilledButton commit() => tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Commit'),
          matching: find.bySubtype<FilledButton>(),
        ),
      );
      // Without a message there is nothing to commit
      expect(commit().onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Fix b');
      await tester.pump();
      expect(commit().onPressed, isNotNull);
    },
  );

  testWidgets('selecting a file rebuilds its row, not every changed file', (
    tester,
  ) async {
    await tester.pumpWidget(_panel());
    await tester.pumpAndSettle();
    // Only the rows in view are built, not every changed file
    expect(
      find.byType(FileNameWidget, skipOffstage: false).evaluate().length,
      lessThan(_fileCount),
    );

    var rebuiltRows = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is FileNameWidget) rebuiltRows++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    await tester.tap(find.text('file1.dart'));
    await tester.pump();
    // The row selected
    expect(rebuiltRows, 1);

    rebuiltRows = 0;
    await tester.tap(find.text('file2.dart'));
    await tester.pump();
    // The row selected and the one it leaves
    expect(rebuiltRows, 2);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(GitPanel)),
    );
    expect(container.read(selectedFileProvider)?.path, '/repo/file2.dart');
  });
}
