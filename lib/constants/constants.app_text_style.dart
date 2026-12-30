part of 'constants.dart';

/// Every text style of the app, in one place.
///
/// Styles come from the [AppFontSize] scale with a single emphasis weight.
/// Call sites pick a style here and may only add a state color with
/// `copyWith(color: …)`; size, weight, family and line height never vary
/// per site.
class AppTextStyle {
  /// The one emphasis weight: selected tabs, highlighted rows, titles.
  static const FontWeight _strong = FontWeight.w600;

  /// Real fixed-width font names first: the generic `monospace` alone
  /// falls back to the proportional system font on macOS.
  static const String _monoFamily = 'Menlo';

  /// Fallbacks for [_monoFamily] on other platforms.
  static const List<String> _monoFallback = [
    'Consolas',
    'DejaVu Sans Mono',
    'Courier New',
    'monospace',
  ];

  /// Line numbers drawn a little tighter than other text, so a long
  /// file's numbers take less of the gutter.
  static const double _lineNumberLetterSpacing = -1;

  /// Small text: badges, counters, tab labels, status bars, notes and
  /// buttons inside rows.
  static const TextStyle caption = TextStyle(fontSize: AppFontSize.caption);

  /// A tag's text (`BadgeStatus`): [caption] in [AppLineHeight.tight],
  /// so the tag's border hugs it, its leading shared evenly above and
  /// below, so digits and capitals, which have no descender, sit in the
  /// middle rather than high.
  static final TextStyle tag = caption.copyWith(
    height: AppLineHeight.tight,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A large tag's text, a card's headline value or a page's version:
  /// [title] in [AppLineHeight.tight], centered as [tag].
  static final TextStyle tagLarge = title.copyWith(
    height: AppLineHeight.tight,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// [caption] with digits all one width, for a time that ticks, so the
  /// text beside it doesn't move each second.
  static const TextStyle captionFigures = TextStyle(
    fontSize: AppFontSize.caption,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// [caption] emphasized: the selected tab, status labels, small
  /// headings.
  static const TextStyle captionStrong = TextStyle(
    fontSize: AppFontSize.caption,
    fontWeight: _strong,
  );

  /// The reading text: tree rows, text fields, paragraphs, menu entries
  /// and list titles.
  static const TextStyle body = TextStyle(fontSize: AppFontSize.body);

  /// [body] emphasized, such as the selected tree row or a section
  /// heading.
  static const TextStyle bodyStrong = TextStyle(
    fontSize: AppFontSize.body,
    fontWeight: _strong,
  );

  /// Dialog titles and headings inside text, such as markdown's.
  static const TextStyle title = TextStyle(
    fontSize: AppFontSize.title,
    fontWeight: _strong,
  );

  /// Headline of a message screen, or a card's headline value.
  static const TextStyle headline = TextStyle(fontSize: AppFontSize.headline);

  /// The app's name on the welcome screen.
  static const TextStyle display = TextStyle(fontSize: AppFontSize.display);

  /// Emphasis alone, merged into surrounding text such as markdown bold.
  static const TextStyle strong = TextStyle(fontWeight: _strong);

  /// Strike-through alone, merged into a deleted file's name.
  static const TextStyle struckThrough = TextStyle(
    decoration: TextDecoration.lineThrough,
  );

  /// Fixed-width text for the code editor, whose size the editor sets.
  static const TextStyle monospace = TextStyle(
    fontFamily: _monoFamily,
    fontFamilyFallback: _monoFallback,
  );

  /// The code editor's text: its size and line spacing, in CodeForge's
  /// own font and colors, set by FIDE so it knows how tall a line is.
  static const TextStyle editor = TextStyle(
    fontSize: AppFontSize.editor,
    height: AppLineHeight.code,
  );

  /// Fixed-width text for output, code snippets and paths that must line
  /// up in columns.
  static const TextStyle code = TextStyle(
    fontFamily: _monoFamily,
    fontFamilyFallback: _monoFallback,
    fontSize: AppFontSize.caption,
    height: AppLineHeight.compact,
  );

  /// Material's text theme with every role on this scale, so the stock
  /// widgets (buttons, menus, list tiles, dialogs, fields) draw no size of
  /// their own: [display], [headline] and [title] for the large roles,
  /// [body] for reading text and labeled buttons, [caption] for the small
  /// ones.
  static TextTheme textTheme(TextTheme base) => base.merge(
    const TextTheme(
      displayLarge: display,
      displayMedium: display,
      displaySmall: display,
      headlineLarge: headline,
      headlineMedium: headline,
      headlineSmall: title,
      titleLarge: title,
      titleMedium: bodyStrong,
      titleSmall: bodyStrong,
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: caption,
      labelLarge: bodyStrong,
      labelMedium: caption,
      labelSmall: caption,
    ),
  );

  /// Text drawn in a font file's own [family] at [fontSize] by the font
  /// viewer, in its [bold] and [italic] faces, [underline]d and
  /// [strikethrough] as toggled, in [color]. Its bold is the font's own bold
  /// face, not the UI's strong weight, as the viewer shows the font's faces.
  static TextStyle fontSample({
    required String family,
    required double fontSize,
    required Color color,
    bool bold = false,
    bool italic = false,
    bool underline = false,
    bool strikethrough = false,
  }) => TextStyle(
    fontFamily: family,
    fontSize: fontSize,
    color: color,
    fontWeight: bold ? FontWeight.bold : FontWeight.normal,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    decoration: TextDecoration.combine([
      if (underline) TextDecoration.underline,
      if (strikethrough) TextDecoration.lineThrough,
    ]),
    decorationColor: color,
  );

  /// Secondary lines: descriptions, details, metadata.
  static TextStyle secondary(BuildContext context) =>
      caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  /// Secondary reading text: [body] dimmed, such as a step not done yet
  /// or a project's version after its name.
  static TextStyle secondaryBody(BuildContext context) =>
      body.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  /// Secondary code: a value shown for reference, such as a detail's
  /// value or a translation's template text.
  static TextStyle secondaryCode(BuildContext context) =>
      code.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

  /// A clickable link inside text.
  static TextStyle link(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return TextStyle(
      color: primary,
      decoration: TextDecoration.underline,
      decorationColor: primary,
    );
  }

  /// The part of a search result that matched.
  static TextStyle match(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return TextStyle(
      backgroundColor: colorScheme.primaryContainer,
      color: colorScheme.onPrimaryContainer,
    );
  }

  /// The characters changed in a line a diff shows as modified, on a
  /// [tint] of the line's deleted or added color.
  static TextStyle diffChange(Color tint) => TextStyle(backgroundColor: tint);

  /// The line numbers of the code editor and of a diff, in the secondary
  /// text color: dimmer than the code, yet readable.
  static TextStyle lineNumber(BuildContext context) => TextStyle(
    letterSpacing: _lineNumberLetterSpacing,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// Syntax colors layered over the highlight.js theme in the code editor.
  static Map<String, TextStyle> codeTokens(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final keyword = isDark
        ? Colors.purple[AppShade.soft]
        : Colors.purple[AppShade.strong];
    final number = isDark
        ? Colors.blue[AppShade.soft]
        : Colors.blue[AppShade.strong];
    return {
      'root': TextStyle(
        backgroundColor: colorScheme.surface,
        color: colorScheme.onSurface,
      ),
      'comment': TextStyle(
        color: isDark
            ? Colors.green[AppShade.soft]
            : Colors.green[AppShade.deep],
      ),
      'keyword': TextStyle(color: keyword, fontWeight: _strong),
      'string': TextStyle(
        color: isDark ? Colors.red[AppShade.soft] : Colors.red[AppShade.strong],
      ),
      'number': TextStyle(color: number),
      // In the code's own color, never a translucent one
      'variable': TextStyle(color: colorScheme.onSurface),
      'title.class_': TextStyle(color: number, fontWeight: _strong),
      'title.function_': TextStyle(color: number),
      // In the code's own color: the bold sets operators apart
      'operator': strong,
    };
  }

  /// How wide [text] is on one line in [style], over the text style at
  /// [context] and at the user's text size, rounded up to a whole pixel,
  /// for a strip deciding what it has room for.
  static double widthOf(BuildContext context, String text, TextStyle style) =>
      TextPainter.computeWidth(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      ).ceilToDouble();

  const AppTextStyle._();
}
