import 'package:fide/panels/center/editor/editor_gutter_click.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const numbersWidth = 30.0;

  bool click(Offset down, Offset up, {int buttons = kPrimaryButton}) {
    final tracker = EditorGutterClick()
      ..down(PointerDownEvent(position: down, buttons: buttons));
    return tracker.up(PointerUpEvent(position: up), numbersWidth: numbersWidth);
  }

  test('a click on the line numbers toggles a breakpoint', () {
    expect(click(const Offset(10, 40), const Offset(11, 40)), isTrue);
  });

  test('a click on the folding chevron or the code does not', () {
    expect(click(const Offset(35, 40), const Offset(35, 40)), isFalse);
    expect(click(const Offset(200, 40), const Offset(200, 40)), isFalse);
  });

  test('a drag or a secondary click does not', () {
    expect(click(const Offset(10, 40), const Offset(10, 120)), isFalse);
    expect(
      click(
        const Offset(10, 40),
        const Offset(10, 40),
        buttons: kSecondaryButton,
      ),
      isFalse,
    );
  });
}
