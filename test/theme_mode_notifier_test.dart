import 'dart:async';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/theme_mode_notifier.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'load restores the saved mode and keeps the default without one',
    () async {
      final (notifier, notifierState) = notifierOf(themeModeProvider);
      await notifier.load();
      expect(notifierState(), ThemeMode.system);

      SharedPreferences.setMockInitialValues({PrefKeys.themeMode: 'dark'});
      final (restored, restoredState) = notifierOf(themeModeProvider);
      await restored.load();
      expect(restoredState(), ThemeMode.dark);
    },
  );

  test('select applies the mode and saves it', () async {
    final (notifier, notifierState) = notifierOf(themeModeProvider);

    await notifier.select(ThemeMode.light);

    expect(notifierState(), ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PrefKeys.themeMode), 'light');
  });

  group('PersistedNotifier', () {
    test('keeps the value shown when the preferences fail', () async {
      final (notifier, notifierState) = notifierOf(
        themeModeProvider,
        prefs: Future.error(PlatformException(code: 'no preferences')),
      );

      await notifier.load();
      await notifier.select(ThemeMode.dark);

      expect(notifierState(), ThemeMode.dark);
    });

    test('a load ending after a new value keeps the new value', () async {
      SharedPreferences.setMockInitialValues({PrefKeys.themeMode: 'dark'});
      final prefs = Completer<SharedPreferences>();
      final (notifier, notifierState) = notifierOf(
        themeModeProvider,
        prefs: prefs.future,
      );

      final load = notifier.load();
      final select = notifier.select(ThemeMode.light);
      prefs.complete(await SharedPreferences.getInstance());
      await (load, select).wait;

      expect(notifierState(), ThemeMode.light);
    });

    test('ignores a saved value it cannot decode', () async {
      SharedPreferences.setMockInitialValues({PrefKeys.themeMode: 'sepia'});
      final (notifier, notifierState) = notifierOf(themeModeProvider);

      await notifier.load();

      expect(notifierState(), ThemeMode.system);
    });
  });
}
