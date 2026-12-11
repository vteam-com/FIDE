import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/architecture_orientation_notifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('starts top down and restores the saved orientation', () async {
    final (notifier, notifierState) = notifierOf(
      architectureOrientationProvider,
    );
    await notifier.load();
    expect(notifierState(), ArchitectureOrientation.topDown);

    SharedPreferences.setMockInitialValues({
      PrefKeys.architectureOrientation: 'leftToRight',
    });
    final (restored, restoredState) = notifierOf(
      architectureOrientationProvider,
    );
    await restored.load();
    expect(restoredState(), ArchitectureOrientation.leftToRight);
  });

  test('select picks the arrangement and saves it', () async {
    final (notifier, notifierState) = notifierOf(
      architectureOrientationProvider,
    );

    await notifier.select(ArchitectureOrientation.folders);
    expect(notifierState(), ArchitectureOrientation.folders);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.architectureOrientation), 'folders');
  });
}
