import 'package:flutter_test/flutter_test.dart';

int stepCount = 1;

void stepStart(String title) {
  print('------------------------------------------------');
  print('$stepCount: $title');
  stepCount++;
}

void stepStop() {
  print('================================================');
}

void substep(String subTitle) {
  print(' $subTitle');
}

/// Time between the frames [settleFor] pumps.
const Duration _settleFrame = Duration(milliseconds: 100);

/// Pumps frames for [duration] of real time, letting async work finish;
/// unlike `pumpAndSettle`, it ends while an animation keeps running, such
/// as the ring of a tab whose analysis runs.
Future<void> settleFor(WidgetTester tester, Duration duration) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(_settleFrame);
  }
}
