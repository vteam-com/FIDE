import 'package:fide/panels/center/editor/editor_code_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('builds the styles once per theme', () {
    final light = ThemeData.light();
    final dark = ThemeData.dark();
    final cache = EditorCodeTheme();

    final first = cache.of(light);
    expect(cache.of(light), same(first));

    final other = cache.of(dark);
    expect(other, isNot(same(first)));
    expect(cache.of(dark), same(other));
  });
}
