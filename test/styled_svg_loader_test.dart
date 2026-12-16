import 'dart:io';

import 'package:fide/widgets/any_image.styled_svg_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loaders of the same file path are equal, so the cache hits', () {
    final a = StyledSvgLoader.file(File('/p/icon.svg'));
    final b = StyledSvgLoader.file(File('/p/icon.svg'));

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == StyledSvgLoader.file(File('/p/other.svg')), isFalse);
  });
}
