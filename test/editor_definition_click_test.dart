import 'package:fide/panels/center/editor/editor_definition_click.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var keyDown = false;
  late EditorDefinitionClick click;

  setUp(() {
    keyDown = false;
    click = EditorDefinitionClick(isKeyPressed: () => keyDown);
  });

  test('a primary click with the key down goes to the definition, once', () {
    keyDown = true;
    click.down(const PointerDownEvent(buttons: kPrimaryButton));

    expect(click.up(isSelectionCollapsed: true), isTrue);
    expect(click.up(isSelectionCollapsed: true), isFalse);
  });

  test('a drag selecting text with the key down does not', () {
    keyDown = true;
    click.down(const PointerDownEvent(buttons: kPrimaryButton));

    expect(click.up(isSelectionCollapsed: false), isFalse);
  });

  test('a click without the key, or another button, does not', () {
    click.down(const PointerDownEvent(buttons: kPrimaryButton));
    expect(click.up(isSelectionCollapsed: true), isFalse);

    keyDown = true;
    click.down(const PointerDownEvent(buttons: kSecondaryButton));
    expect(click.up(isSelectionCollapsed: true), isFalse);
  });
}
