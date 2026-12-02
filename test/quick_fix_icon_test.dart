import 'package:fide/models/quick_fix.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gives every quick fix a glyph', () {
    for (final fix in QuickFix.values) {
      expect(() => fix.icon, returnsNormally, reason: fix.label);
    }
  });
}
