import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/architecture_edge_style_notifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('starts with elbows, then keeps the style picked', () async {
    final notifier = ArchitectureEdgeStyleNotifier(
      SharedPreferences.getInstance(),
    );
    await notifier.load();
    expect(stateOf(notifier), ArchitectureEdgeStyle.elbows);

    await notifier.select(ArchitectureEdgeStyle.curves);
    final restored = ArchitectureEdgeStyleNotifier(
      SharedPreferences.getInstance(),
    );
    await restored.load();
    expect(stateOf(restored), ArchitectureEdgeStyle.curves);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.architectureEdgeStyle), 'curves');
  });
}
