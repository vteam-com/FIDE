part of 'color_contrast_analyzer.dart';

/// An on-color of a scheme the code defines that does not read on its
/// fill, with the check telling it.
typedef _FailingPair = ({
  _SchemeDefinition definition,
  String fill,
  String on,
  ColorContrastCheck check,
});

/// The colors of the project judged in its theme, and how many could not
/// be.
typedef _Judgement = ({
  _ProjectTheme theme,
  List<ColorContrastCheck> checks,
  int unjudged,
});

/// Fixes the pairs of the color schemes a project defines that fall below
/// WCAG 2 level AA, by code alone, where their colors are written: the
/// fill or the on-color moved to its nearest shade that reads, its hue
/// kept, in the constant it comes from, so a brand color stays one color;
/// when that would be another color to the eye, the on-color made black or
/// white, whichever reads on the fill.
///
/// Each change is tried on the whole project first, in every theme, and
/// refused when another color would no longer read.
class _SchemeRemedy {
  const _SchemeRemedy(this._declarations, this._judge, this._projectPath);

  /// Most a color's tone (0 black, 100 white) moves and still looks the
  /// same color.
  static const double _maxToneShift = 10;

  /// How far a color's tone moves at each try.
  static const double _toneStep = 0.25;

  /// What an opaque `Color` literal starts with, before its red, green and
  /// blue digits.
  static const String _opaqueHex = '0xFF';

  final _DeclarationCollector _declarations;

  /// Judges the project's colors with those a fix gives.
  final _Judgement Function(_Recoloring) _judge;

  final String _projectPath;

  /// The checks of [judged], each finding the schemes' new colors solve
  /// given the edits writing them, the others what fixes them beside
  /// these.
  List<ColorContrastCheck> fix(_Judgement judged) {
    var recoloring = _Recoloring.none;
    var current = judged;
    final refused = <String>{};
    while (true) {
      final pair = current.theme
          .failingPairs()
          .where((pair) => !refused.contains(_placeOf(pair.check)))
          .firstOrNull;
      if (pair == null) break;
      final solved = _solving(pair, current, recoloring);
      if (solved == null) {
        refused.add(_placeOf(pair.check));
      } else {
        (recoloring, current) = solved;
      }
    }
    if (recoloring.edits.isEmpty) return judged.checks;
    final edits = recoloring.edits.values.toList();
    final left = <String, List<SourceEdit>>{};
    for (final check in current.checks) {
      if (!check.passes) (left[_placeOf(check)] ??= []).addAll(check.fix);
    }
    return [
      for (final check in judged.checks)
        check.passes ? check : check.fixedBy(left[_placeOf(check)] ?? edits),
    ];
  }

  /// The first change to [recoloring] making [pair] read with no color
  /// failing that did not in [current], with the project judged so; null
  /// when none does.
  (_Recoloring, _Judgement)? _solving(
    _FailingPair pair,
    _Judgement current,
    _Recoloring recoloring,
  ) {
    final failing = _failingPlaces(current)..remove(_placeOf(pair.check));
    for (final tried in _changesTo(pair, current.theme, recoloring)) {
      final judged = _judge(tried);
      if (failing.containsAll(_failingPlaces(judged))) return (tried, judged);
    }
    return null;
  }

  /// The changes to [recoloring] that make [pair] read, the least visible
  /// first.
  Iterable<_Recoloring> _changesTo(
    _FailingPair pair,
    _ProjectTheme theme,
    _Recoloring recoloring,
  ) sync* {
    final (:definition, :fill, :on, check: _) = pair;
    final fillColor = definition.roles[fill]!.opaque;
    final onColor = definition.roles[on]!;
    final fillIsDarker = fillColor.luminance < onColor.luminance;
    final shades = [
      if (definition.given[on] case final value? when onColor.isOpaque)
        if (_shadeOf(
              onColor,
              isDarker: !fillIsDarker,
              reads: (shade) => _reads(shade, fillColor),
            )
            case (final shade, final shift))
          (value, shade, shift),
      if (definition.given[fill] case final value?)
        if (_shadeOf(
              fillColor,
              isDarker: fillIsDarker,
              reads: (shade) => _reads(onColor, shade),
            )
            case (final shade, final shift))
          (value, shade, shift),
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    for (final (value, shade, _) in shades) {
      yield _reshaded(value, shade, theme, recoloring);
    }
    for (final name in _Remedy._byContrastOn(fillColor)) {
      final color = WcagColor(MaterialPalette.colors[name]!);
      if (!_reads(color, fillColor)) continue;
      final code = '${_ColorEvaluator._colors}.$name';
      yield switch (definition.given[on]) {
        final value? => recoloring.withColor(value, color, _edit(value, code)),
        null => recoloring.withRole(
          definition.given[fill]!,
          on,
          color,
          _edit(
            definition.given[fill]!,
            '${_textOf(definition.given[fill]!)}, $on: $code',
          ),
        ),
      };
    }
  }

  /// [recoloring] with the scheme's color [value] made [shade]: in the
  /// `Color` literal it comes from, wherever it is, else in its place.
  _Recoloring _reshaded(
    Expression value,
    WcagColor shade,
    _ProjectTheme theme,
    _Recoloring recoloring,
  ) {
    final code = '$_opaqueHex${shade.hex.substring(1)}';
    final source = theme.colors.resolve(value);
    if (_Call.of(source) case final call? when call.fullName == 'Color') {
      if (call.positional case [final IntegerLiteral literal]) {
        return recoloring.withColor(source, shade, _edit(literal, code));
      }
    }
    final isConst = _Remedy._unconstAround(value)?.isNotEmpty ?? true;
    return recoloring.withColor(
      value,
      shade,
      _edit(value, '${isConst ? '' : 'const '}Color($code)'),
    );
  }

  /// The edit replacing [node] by [code].
  SourceEdit _edit(Expression node, String code) =>
      _fileOf(node).edit(_projectPath, node.offset, node.end, code);

  /// The file [node] is in.
  ParsedSourceFile _fileOf(AstNode node) => _declarations.fileOf[node.root]!;

  /// The code of [node], as written.
  String _textOf(AstNode node) =>
      _fileOf(node).content.substring(node.offset, node.end);

  /// Where each color of [judged] falling short is.
  static Set<String> _failingPlaces(_Judgement judged) => {
    for (final check in judged.checks)
      if (!check.passes) _placeOf(check),
  };

  /// What makes [check] the same one whatever its colors: its place and
  /// what it judges, with the theme for a scheme's pair, as any other is
  /// judged in the theme it fares worst in.
  static String _placeOf(ColorContrastCheck check) => [
    check.path,
    check.line,
    check.element.name,
    check.foreground,
    check.background,
    if (check.element == ColorContrastElement.schemePair) check.theme,
  ].join(':');

  /// Whether text of the color [on] reads on [fill].
  static bool _reads(WcagColor on, WcagColor fill) =>
      on.over(fill).contrastWith(fill) >=
      ColorContrastElement.schemePair.minimum;

  /// The nearest shade of [color] that [reads], darker when [isDarker],
  /// else lighter, its hue kept, with how far its tone moved; null when it
  /// would look another color.
  static (WcagColor, double)? _shadeOf(
    WcagColor color, {
    required bool isDarker,
    required bool Function(WcagColor) reads,
  }) {
    final from = Hct.fromInt(color.argb);
    for (var shift = _toneStep; shift <= _maxToneShift; shift += _toneStep) {
      final tone = from.tone + (isDarker ? -shift : shift);
      final shade = WcagColor(Hct.from(from.hue, from.chroma, tone).toInt());
      if (reads(shade)) return (shade, shift);
    }
    return null;
  }
}
