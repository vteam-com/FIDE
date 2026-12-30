part of 'color_contrast_report.dart';

/// One element judged against WCAG 2 level AA: what is drawn, on what,
/// how far apart they are and, when it falls short, why.
class ColorContrastCheck {
  /// Creates the check at 1-based [line] of the file at absolute [path].
  ColorContrastCheck({
    required this.element,
    required String path,
    required int line,
    required this.foreground,
    required this.foregroundColor,
    required this.background,
    required this.backgroundColor,
    this.failure,
    this.theme,
    this.fix = const [],
  }) : location = SourceLocation(path, line);

  /// Tenths in one, to show a ratio with one decimal.
  static const int _tenths = 10;

  /// What the background is, as the code names it or where it comes from,
  /// such as `Colors.white` or `the surface`.
  final String background;

  /// The background's color in the theme judged.
  final WcagColor backgroundColor;

  /// What kind of element is judged, which sets the contrast it needs.
  final ColorContrastElement element;

  /// The edits that make the colors reach WCAG 2 level AA, of the file at
  /// [path] or of the one the color scheme takes them from; empty when
  /// they pass, or code can't tell the color that reads.
  final List<SourceEdit> fix;

  /// Whether code can fix the colors: [fix] holds the edits.
  bool get canFix => fix.isNotEmpty;

  /// Why the colors fall below WCAG 2 level AA; null when they pass.
  final ColorContrastKind? failure;

  /// What the foreground is, as the code names it, such as `Colors.grey`
  /// or the role `onPrimary`.
  final String foreground;

  /// The foreground's color in the theme judged, as drawn: a translucent
  /// one mixed with [backgroundColor].
  final WcagColor foregroundColor;

  /// 1-based line of the foreground in the file.
  int get line => location.line;

  /// Where the foreground is: the file, by absolute path, and the line.
  final SourceLocation location;

  /// Absolute path of the file.
  String get path => location.path;

  /// The theme judged, `light` or `dark`, the one the colors fare worst
  /// in; null when they are the same in every theme the app renders.
  final String? theme;

  /// The check in one sentence, such as `Colors.grey text (#9E9E9E) on
  /// Colors.white (#FFFFFF): 2.6:1, needs 4.5:1`.
  String get message {
    final noun = element.noun;
    final what = switch (failure) {
      _ when noun.isEmpty => '',
      ColorContrastKind.translucent => QualityStrings.nounFadedByItsOpacity(
        noun,
      ),
      _ => ' $noun',
    };
    final where = theme == null ? '' : QualityStrings.inTheThemeTheme(theme);
    return QualityStrings.foregroundOnBackgroundContrast(
      foreground,
      what,
      foregroundColor.hex,
      background,
      backgroundColor.hex,
      _ratio(ratio),
      _ratio(minimum),
      where,
    );
  }

  /// The check fixed by the edits [fix].
  ColorContrastCheck fixedBy(List<SourceEdit> fix) => ColorContrastCheck(
    element: element,
    path: path,
    line: line,
    foreground: foreground,
    foregroundColor: foregroundColor,
    background: background,
    backgroundColor: backgroundColor,
    failure: failure,
    theme: theme,
    fix: fix,
  );

  /// Least contrast the element needs.
  double get minimum => element.minimum;

  /// Whether the colors reach WCAG 2 level AA.
  bool get passes => failure == null;

  /// The contrast between the foreground, as drawn, and the background.
  double get ratio => foregroundColor.contrastWith(backgroundColor);

  /// [value] with one decimal, rounded down so a ratio just short of its
  /// minimum never shows as reaching it; whole numbers without one.
  static String _ratio(double value) {
    final tenths = (value * _tenths).floor();
    return tenths % _tenths == 0
        ? '${tenths ~/ _tenths}'
        : (tenths / _tenths).toStringAsFixed(1);
  }
}
