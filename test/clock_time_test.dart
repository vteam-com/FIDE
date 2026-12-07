import 'package:fide/models/clock_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('labels a time to the second, with hours only past one', () {
    expect(const Duration(seconds: 42).elapsedLabel, '0:42');
    expect(const Duration(minutes: 12, seconds: 5).elapsedLabel, '12:05');
    expect(
      const Duration(hours: 1, minutes: 2, seconds: 5).elapsedLabel,
      '1:02:05',
    );
  });
}
