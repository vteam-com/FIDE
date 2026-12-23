import 'package:fide/models/svg_size.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the width and height, in pixels or not', () {
    final size = SvgSize.of('<svg width="24px" height="12.5"/>');

    expect((size.width, size.height, size.viewBox), (24, 12.5, null));
  });

  test("falls back to the view box's size", () {
    final size = SvgSize.of('<svg viewBox="0 0 48,32"/>');

    expect((size.width, size.height, size.viewBox), (48, 32, '0 0 48,32'));
  });

  test('declares nothing when it is not XML', () {
    final size = SvgSize.of('<svg width="1"');

    expect((size.width, size.height), (null, null));
  });
}
