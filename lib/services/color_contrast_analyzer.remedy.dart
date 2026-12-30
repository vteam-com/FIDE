part of 'color_contrast_analyzer.dart';

/// The edits making a text or icon color below WCAG 2 level AA read, made
/// by code alone: on a role of the color scheme, that role's on-color,
/// read from the theme of the `BuildContext` in scope; on a fill the same
/// in every theme, black or white, whichever reads on it. Either is
/// checked to reach the contrast needed in every theme judged.
class _Remedy {
  const _Remedy(this._theme, this._kinds, this._file, this._projectPath);

  /// What the scheme's surface roles start with, such as
  /// `surfaceContainerHigh`, all drawn on with the surface's on-colors.
  static const String _surface = 'surface';

  /// What the dimmed on-colors end with, such as `onSurfaceVariant`, which
  /// a faded color becomes.
  static const String _dimmed = 'Variant';

  /// The fixed colors a fill the same in every theme is drawn on with.
  static const List<String> _fixedColors = ['black', 'white'];

  /// What reaches the color scheme from a `BuildContext`, before its name.
  static const String _schemeOf = 'Theme.of';

  final ParsedSourceFile _file;

  final WidgetKinds _kinds;

  final String _projectPath;

  final _ProjectTheme _theme;

  /// The edits making [foreground], drawn as [samples], reach [minimum]
  /// in every theme, dimmed when [isFaded]; empty when code can't tell
  /// which color reads, or can't write it there.
  List<SourceEdit> of(
    Expression foreground,
    List<_Sample> samples, {
    required double minimum,
    required bool isFaded,
  }) {
    final role = samples.first.backdrop.role;
    if (role != null &&
        samples.every((sample) => sample.backdrop.role == role)) {
      return _onRole(foreground, samples, role, minimum, isFaded);
    }
    final fill = samples.first.backdrop.color;
    if (samples.any((sample) => sample.backdrop.color != fill)) return const [];
    for (final name in _byContrastOn(fill)) {
      final color = WcagColor(MaterialPalette.colors[name]!);
      if (color.contrastWith(fill) >= minimum) {
        return [
          _file.edit(
            _projectPath,
            foreground.offset,
            foreground.end,
            '${_ColorEvaluator._colors}.$name',
          ),
        ];
      }
    }
    return const [];
  }

  /// The fixed colors, the one reading best on [fill] first.
  static List<String> _byContrastOn(WcagColor fill) {
    double contrast(String name) =>
        WcagColor(MaterialPalette.colors[name]!).contrastWith(fill);
    return [..._fixedColors]
      ..sort((a, b) => contrast(b).compareTo(contrast(a)));
  }

  /// The edits drawing [foreground] with the first on-color of [role]
  /// reaching [minimum] in every one of [samples]' themes, the dimmed ones
  /// first when [isFaded].
  List<SourceEdit> _onRole(
    Expression foreground,
    List<_Sample> samples,
    String role,
    double minimum,
    bool isFaded,
  ) {
    final onColor = _onColorsOf(role, isFaded).where((name) {
      return samples.every((sample) {
        final color = _theme.schemeOf(sample.isDark)[name];
        return color != null &&
            color.contrastWith(sample.backdrop.color) >= minimum;
      });
    }).firstOrNull;
    final context = onColor == null ? null : _contextAt(foreground);
    final unconst = context == null ? null : _unconstAround(foreground);
    if (unconst == null) return const [];
    return [
      _file.edit(
        _projectPath,
        foreground.offset,
        foreground.end,
        '$_schemeOf($context).${CodeTaxonomy.colorSchemeProperty}.$onColor',
      ),
      for (final edit in unconst)
        _file.edit(_projectPath, edit.offset, edit.end, edit.replacement),
    ];
  }

  /// The on-colors drawn on [role], the dimmed ones first when [isFaded]:
  /// the surface's for each surface role.
  static List<String> _onColorsOf(String role, bool isFaded) {
    final fill = ColorRoles.pairs.any((pair) => pair.$1 == role)
        ? role
        : role.startsWith(_surface)
        ? _surface
        : null;
    final onColors = [
      for (final (paired, onColor) in ColorRoles.pairs)
        if (paired == fill) onColor,
    ];
    if (!isFaded) return onColors;
    return [
      ...onColors.where((name) => name.endsWith(_dimmed)),
      ...onColors.where((name) => !name.endsWith(_dimmed)),
    ];
  }

  /// The name of the `BuildContext` in scope at [node]: a parameter of the
  /// function or method around it, or a `State`'s own `context` in one of
  /// its methods; null when none is.
  String? _contextAt(AstNode node) {
    var inMethod = false;
    for (var current = node.parent; current != null; current = current.parent) {
      final parameters = switch (current) {
        FunctionExpression(:final parameters) => parameters,
        MethodDeclaration(:final parameters) => parameters,
        _ => null,
      };
      for (final parameter in parameters?.parameters ?? <FormalParameter>[]) {
        if (_contextNameOf(parameter) case final name?) return name;
      }
      if (current is MethodDeclaration) {
        if (current.isStatic) return null;
        inMethod = true;
      }
      if (current is ClassDeclaration) {
        return inMethod && _kinds.isState(current.namePart.typeName.lexeme)
            ? CodeTaxonomy.contextName
            : null;
      }
    }
    return null;
  }

  /// The name of [parameter] when it is a `BuildContext`: typed so, or
  /// untyped and named `context`, as a builder's is.
  static String? _contextNameOf(FormalParameter parameter) {
    if (parameter is! RegularFormalParameter ||
        parameter.functionTypedSuffix != null) {
      return null;
    }
    final name = parameter.name?.lexeme;
    final type = parameter.type?.toSource();
    return type == CodeTaxonomy.buildContextClass ||
            (type == null && name == CodeTaxonomy.contextName)
        ? name
        : null;
  }

  /// The edits dropping each `const` around [foreground], as a color read
  /// from the theme is not constant; null when it is in a place that must
  /// stay constant, such as a constant's value or a default value.
  static List<TextEdit>? _unconstAround(Expression foreground) {
    final edits = <TextEdit>[];
    for (
      AstNode? current = foreground.parent;
      current != null;
      current = current.parent
    ) {
      switch (current) {
        case InstanceCreationExpression(:final keyword?)
            when keyword.keyword == Keyword.CONST:
          edits.add(TextEdit.remove(keyword.offset, keyword.next!.offset));
        case TypedLiteral(:final constKeyword?):
          edits.add(
            TextEdit.remove(constKeyword.offset, constKeyword.next!.offset),
          );
        case VariableDeclarationList(:final isConst) when isConst:
          return null;
        case FormalParameterDefaultClause() ||
            Annotation() ||
            ConstantPattern() ||
            EnumConstantDeclaration():
          return null;
        case FunctionBody() || CompilationUnitMember():
          return edits;
      }
    }
    return edits;
  }
}
