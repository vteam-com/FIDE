import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The code editor's layout FIDE sets on CodeForge, so it knows where
/// lines and the gutter are: the light bulb's strip sits between the
/// gutter and the code, centered on the caret line.
class EditorMetrics {
  const EditorMetrics._();

  /// The width of a digit of the line numbers, in font sizes.
  static const double _digitWidth = 0.6;

  /// The margin around the line numbers, in font sizes: half each side.
  static const double _numberMargin = 1;

  /// The share of the room left on a line above the bulb: centered.
  static const double _centered = 0.5;

  /// The folding chevron's room beyond one font size.
  static const double _foldingExtra = 4;

  /// How tall a line of code is.
  static double get lineHeight =>
      AppTextStyle.editor.fontSize! * AppTextStyle.editor.height!;

  /// The light bulb's size, its strip's width.
  static const double bulbSize = AppSize.compactControl;

  /// The space before the code: the light bulb's strip.
  static const EdgeInsets codePadding = EdgeInsets.only(left: bulbSize);

  /// The gutter's width for a text of [lineCount] lines: its line
  /// numbers ([lineNumbersWidth]) and the folding chevron.
  static double gutterWidth(int lineCount) =>
      lineNumbersWidth(lineCount) +
      AppTextStyle.editor.fontSize! +
      _foldingExtra;

  /// The width of the gutter's line numbers for a text of [lineCount]
  /// lines: its widest number and its margin, where a click toggles a
  /// breakpoint, the folding chevron after it.
  static double lineNumbersWidth(int lineCount) {
    final fontSize = AppTextStyle.editor.fontSize!;
    final digits = '$lineCount'.length;
    return digits * fontSize * _digitWidth + fontSize * _numberMargin;
  }

  /// The light bulb's top for a caret whose top is at [caretTop]:
  /// centered on its line.
  static double bulbTop(double caretTop) =>
      caretTop + (lineHeight - bulbSize) * _centered;
}
