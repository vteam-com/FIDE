import 'package:fide/services/git_service.dart';
import 'package:fide/widgets/commit_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpRow(WidgetTester tester, {required bool unpushed}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: CommitRow(
              GitCommit(
                hash: 'a3c6b33deadbeef',
                author: 'JP Duplessis',
                message: 'Git: name who made each commit',
                date: DateTime.now(),
                isUnpushed: unpushed,
              ),
            ),
          ),
        ),
      );

  testWidgets('shows who, the subject, when and the short hash', (
    tester,
  ) async {
    await pumpRow(tester, unpushed: false);
    expect(find.text('JD'), findsOneWidget);
    expect(find.text('Git: name who made each commit'), findsOneWidget);
    expect(find.text('now · a3c6b33'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_circle_up), findsNothing);
  });

  testWidgets('marks a commit not pushed yet', (tester) async {
    await pumpRow(tester, unpushed: true);
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
  });
}
