import 'package:fide/models/git_status.dart';
import 'package:fide/panels/left/git_panel.dart';
import 'package:fide/providers/git_commit_draft_controller.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/commit_message_writer.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_chat_model.dart';
import 'fake_git.dart';
import 'open_project_helper.dart';

/// A model whose replies only end when cancelled, as a slow local model
/// the user stops.
class _StoppableModel extends FakeChatModel {
  @override
  Future<String> generate(
    String prompt,
    Duration timeout, {
    bool think = false,
    AiCancelToken? cancel,
    ReplyText? onText,
  }) async {
    await cancel!.whenCancelled;
    throw const AiCancelledException();
  }
}

void main() {
  testWidgets('the AI commit message shows a spinning Stop, which stops it', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeGitOverrides(
            () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
            stagedDiff: 'diff',
          ),
          commitMessageWriterProvider.overrideWithValue(
            CommitMessageWriter(_StoppableModel()),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: GitPanel(projectPath: '/repo')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final aiButton = find.byTooltip('Write Commit Message');

    await tester.tap(aiButton);
    await tester.pump();
    final stop = find.byTooltip('Stop (Esc)');
    expect(stop, findsOneWidget);
    expect(aiButton, findsNothing);
    // One ring, around Stop: the task's only progress indicator
    expect(
      find.descendant(
        of: find.byType(TaskButton),
        matching: find.byType(LoadingIndicator),
      ),
      findsOneWidget,
    );
    expect(find.byType(LoadingIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(stop);
    await tester.pumpAndSettle();
    expect(stop, findsNothing);
    expect(aiButton, findsOneWidget);
  });

  testWidgets('the commit message survives switching tabs', (tester) async {
    const panel = MaterialApp(
      home: Scaffold(body: GitPanel(projectPath: '/repo')),
    );
    const otherTab = MaterialApp(home: Scaffold(body: SizedBox()));
    final container = ProviderContainer(
      overrides: fakeGitOverrides(
        () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
      ),
    );
    addTearDown(container.dispose);
    openProjectAt(container, '/repo');
    Widget scoped(Widget child) =>
        UncontrolledProviderScope(container: container, child: child);

    await tester.pumpWidget(scoped(panel));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Draft: kept');
    await tester.pumpWidget(scoped(otherTab));
    await tester.pumpWidget(scoped(panel));
    await tester.pumpAndSettle();

    expect(find.text('Draft: kept'), findsOneWidget);

    // Another project opening drops the first one's draft
    openProjectAt(container, '/other');
    await tester.pumpWidget(scoped(otherTab));
    await tester.pump();
    expect(container.read(gitCommitDraftProvider('/repo').exists), isFalse);
    expect(container.read(gitRepoControllerProvider('/repo').exists), isFalse);
  });
}
