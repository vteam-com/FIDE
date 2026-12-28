import 'package:fide/theme/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How long [settle] lets real work run between frames.
const _settleStep = Duration(milliseconds: 20);

/// How long [settle] waits for its condition at most, by default.
const _settleWithin = Duration(seconds: 2);

/// The frames [settle] waits when given no condition.
const _settleAttemptsDefault = 10;

/// Lets real file and isolate work run, frame by frame, until [until]
/// holds or about [within] has passed (two seconds when not given).
Future<void> settle(
  WidgetTester tester, {
  bool Function()? until,
  Duration within = _settleWithin,
}) async {
  final attempts = within.inMicroseconds ~/ _settleStep.inMicroseconds;
  for (var attempt = 0; attempt < attempts; attempt++) {
    await tester.runAsync(() => Future<void>.delayed(_settleStep));
    await tester.pump();
    if (until?.call() ?? attempt > _settleAttemptsDefault) return;
  }
}

/// The texts copied to the clipboard until the test ends, oldest first,
/// kept from the real one.
List<String> recordClipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add(
          (call.arguments as Map<Object?, Object?>)['text']! as String,
        );
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

/// [child] in a [MaterialApp] themed as FIDE ([theme], the light one by
/// default), under a [Scaffold].
Widget appOf(Widget child, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? AppTheme.lightTheme,
  home: Scaffold(body: child),
);

/// Pumps [child] as the app shows it ([appOf]), within [container] when
/// given, else a provider scope of its own with [overrides], and returns
/// the container its providers live in. Pumps once: the caller settles.
Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  ProviderContainer? container,
  ThemeData? theme,
}) async {
  final app = appOf(child, theme: theme);
  await tester.pumpWidget(
    container == null
        ? ProviderScope(overrides: overrides, child: app)
        : UncontrolledProviderScope(container: container, child: app),
  );
  return container ??
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

/// Pumps an empty app ([pumpApp], with [overrides] or within [container])
/// and returns a context inside it and a [WidgetRef] of its providers, to
/// call what the app's widgets call.
Future<(BuildContext, WidgetRef)> pumpContext(
  WidgetTester tester, {
  List<Override> overrides = const [],
  ProviderContainer? container,
}) async {
  late (BuildContext, WidgetRef) captured;
  await pumpApp(
    tester,
    Consumer(
      builder: (context, ref, _) {
        captured = (context, ref);
        return const SizedBox.shrink();
      },
    ),
    overrides: overrides,
    container: container,
  );
  return captured;
}
