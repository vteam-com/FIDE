import 'package:fide/widgets/listenable_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('rebuilds only when the value it selects changes', (
    tester,
  ) async {
    final files = ValueNotifier<Map<String, bool>>(const {});
    addTearDown(files.dispose);
    var builds = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListenableSelector<bool?>(
          listenable: files,
          select: () => files.value['a'],
          builder: (_, done) {
            builds++;
            return Text('$done');
          },
        ),
      ),
    );
    expect(builds, 1);

    // Another file's change leaves it as it was
    files.value = {'b': true};
    await tester.pump();
    expect(builds, 1);

    files.value = {'b': true, 'a': false};
    await tester.pump();
    expect(builds, 2);
    expect(find.text('false'), findsOneWidget);
  });
}
