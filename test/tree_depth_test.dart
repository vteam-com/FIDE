import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_depth.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a nested row fills the whole width, its content indented '
      'inside its fill', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TreeBranch(
            header: const TreeRow(icon: Icon(Icons.folder), name: 'lib'),
            isExpanded: true,
            children: [
              TreeBranch(
                header: const TreeRow(icon: Icon(Icons.folder), name: 'src'),
                isExpanded: true,
                children: const [
                  TreeRow(icon: Icon(Icons.description), name: 'a.dart'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    Rect rowOf(String name) => tester.getRect(
      find.ancestor(of: find.text(name), matching: find.byType(TreeRow)),
    );
    double nameLeft(String name) => tester.getTopLeft(find.text(name)).dx;

    expect(rowOf('a.dart').left, rowOf('lib').left);
    expect(rowOf('a.dart').width, rowOf('lib').width);
    expect(
      nameLeft('src') - nameLeft('lib'),
      moreOrLessEquals(TreeDepth.indentOf(1)),
    );
    expect(
      nameLeft('a.dart') - nameLeft('lib'),
      moreOrLessEquals(TreeDepth.indentOf(2)),
    );
  });
}
