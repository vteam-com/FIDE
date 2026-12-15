import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// How a [StatusTone] looks, giving every badge, toast and indicator of
/// that meaning the same icon and color.
extension StatusToneStyle on StatusTone {
  /// The semantic color, the same in both themes: the fill of badges,
  /// messages and destructive buttons; text and glyphs drawn straight on
  /// a surface take [readableIn] instead.
  Color get color => switch (this) {
    StatusTone.success => AppColor.success,
    StatusTone.warning => AppColor.warning,
    StatusTone.error => AppColor.error,
    StatusTone.info => AppColor.info,
    StatusTone.neutral => AppColor.neutral,
  };

  /// [color] made readable as text or a glyph drawn straight on a surface
  /// of [colorScheme]; fills such as badges keep [color] itself.
  Color readableIn(ColorScheme colorScheme) =>
      AppTheme.readable(color, colorScheme);

  /// [color] made readable as a glyph drawn straight on the workspace
  /// gradient, such as the title bar's ([AppTheme.glyphOnWorkspace]).
  Color glyphOnWorkspace(ColorScheme colorScheme) =>
      AppTheme.glyphOnWorkspace(color, colorScheme);

  /// [style] (an `AppTextStyle`, [AppTextStyle.caption] by default) in
  /// this tone's color, readable on the surface of [context]: a warning
  /// or an error written straight on a panel.
  TextStyle toned(
    BuildContext context, [
    TextStyle style = AppTextStyle.caption,
  ]) => style.copyWith(color: readableIn(Theme.of(context).colorScheme));

  /// The glyph marking this tone.
  IconData get icon => switch (this) {
    StatusTone.success => Icons.check_circle,
    StatusTone.warning => Icons.warning,
    StatusTone.error => Icons.error,
    StatusTone.info => Icons.info,
    StatusTone.neutral => Icons.help,
  };
}
