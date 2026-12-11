import 'package:fide/constants/constants.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('load restores the saved target, else keeps the default', () async {
    final (fresh, freshState) = notifierOf(selectedPlatformProvider);
    await fresh.load();
    expect(freshState(), SelectedPlatformNotifier.defaultPlatform);

    SharedPreferences.setMockInitialValues({
      PrefKeys.selectedPlatform: FlutterPlatform.macos.name,
    });
    final (restored, restoredState) = notifierOf(selectedPlatformProvider);
    await restored.load();
    expect(restoredState(), FlutterPlatform.macos);
  });

  test('select saves the target for the next launch', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await container
        .read(selectedPlatformProvider.notifier)
        .select(FlutterPlatform.linux);

    expect(container.read(selectedPlatformProvider), FlutterPlatform.linux);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.selectedPlatform), 'linux');
  });
}
