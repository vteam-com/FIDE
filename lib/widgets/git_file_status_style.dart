import 'package:fide/constants/constants.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// How a Git status looks in the trees: its color and name style.
///
/// Changes take the color of their [GitFileStatus.tone]; the other states
/// take the theme's [ColorScheme].
extension GitFileStatusStyle on GitFileStatus {
  /// Color for names and badges with this status; the theme's text color
  /// for clean files.
  Color color(ColorScheme colorScheme) =>
      tone?.color ??
      switch (this) {
        GitFileStatus.untracked => colorScheme.onSurfaceVariant,
        GitFileStatus.ignored => colorScheme.outline,
        // The changes have a tone, which the color above takes
        GitFileStatus.clean ||
        GitFileStatus.added ||
        GitFileStatus.modified ||
        GitFileStatus.deleted ||
        GitFileStatus.renamed ||
        GitFileStatus.copied ||
        GitFileStatus.updated => colorScheme.onSurface,
      };

  /// [color] made readable as text or a glyph on the surfaces of
  /// [colorScheme].
  Color foreground(ColorScheme colorScheme) =>
      AppTheme.readable(color(colorScheme), colorScheme);

  /// [base] styled for this status: colored, and struck through when
  /// deleted; [base] itself when clean.
  TextStyle textStyle(ColorScheme colorScheme, TextStyle base) {
    return switch (this) {
      GitFileStatus.deleted =>
        base
            .merge(AppTextStyle.struckThrough)
            .copyWith(color: foreground(colorScheme)),
      GitFileStatus.ignored ||
      GitFileStatus.untracked ||
      GitFileStatus.added ||
      GitFileStatus.modified ||
      GitFileStatus.renamed ||
      GitFileStatus.copied ||
      GitFileStatus.updated => base.copyWith(color: foreground(colorScheme)),
      GitFileStatus.clean => base,
    };
  }
}
