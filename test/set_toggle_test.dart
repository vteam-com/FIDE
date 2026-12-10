import 'package:fide/models/set_toggle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toggle adds what the set lacks and removes what it holds', () {
    final open = {'a'}
      ..toggle('b')
      ..toggle('a');
    expect(open, {'b'});
  });
}
