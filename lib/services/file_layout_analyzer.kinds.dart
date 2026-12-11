part of 'file_layout_analyzer.dart';

/// The project's widgets, their states and its screens, by class name,
/// from the classes of all its libraries: widgets and states as
/// [WidgetKinds] tells them, screens as the widgets built on a scaffold,
/// opened as a route or named as one.
class _Kinds {
  _Kinds(Iterable<_Library> libraries) {
    final classes = [for (final library in libraries) ...library.classes];
    _widgets = WidgetKinds([
      for (final declaration in classes) DeclaredClass.of(declaration),
    ]);

    // What each widget builds, itself and through its states
    final builds = <String, Set<String>>{};
    final takesWidget = <String>{};
    for (final declaration in classes) {
      final name = nameOf(declaration);
      final isWidget = _widgets.isWidget(name);
      if (isWidget && _takesWidget(declaration)) takesWidget.add(name);
      final widget = isWidget ? name : _widgets.widgetOf(name);
      if (widget != null) {
        builds.putIfAbsent(widget, () => {}).addAll(_Creations.of(declaration));
      }
    }

    // A widget taking one to wrap a scaffold around is a scaffold too
    final scaffolds = {...CodeTaxonomy.scaffolds};
    var grew = true;
    while (grew) {
      grew = false;
      for (final name in takesWidget) {
        if (!scaffolds.contains(name) &&
            builds[name]!.any(scaffolds.contains)) {
          scaffolds.add(name);
          grew = true;
        }
      }
    }
    final routes = {for (final library in libraries) ...library.routes};
    screens = {
      for (final name in _widgets.widgets)
        if (!takesWidget.contains(name) &&
            (routes.contains(name) ||
                CodeTaxonomy.screenName.hasMatch(name) ||
                (builds[name]?.any(scaffolds.contains) ?? false)))
          name,
    };
  }

  /// The widgets that are screens: taking no widget to show, they are
  /// built on a scaffold, opened as a route or named as one.
  late final Set<String> screens;

  /// The project's widgets and their states.
  late final WidgetKinds _widgets;

  /// Whether [declaration] is a screen.
  bool isScreen(ClassDeclaration declaration) =>
      screens.contains(nameOf(declaration));

  /// Whether [declaration] is a widget.
  bool isWidget(ClassDeclaration declaration) =>
      _widgets.declaresWidget(declaration);

  /// Whether [declaration] is a widget or a widget's state.
  bool isWidgetOrState(ClassDeclaration declaration) =>
      _widgets.declaresWidgetOrState(declaration);

  /// The class [declaration] declares.
  static String nameOf(ClassDeclaration declaration) =>
      declaration.namePart.typeName.lexeme;

  /// Whether [declaration] has a field taking a widget, or a builder of
  /// one, to show: `Widget child`, `List<Widget> actions`, `WidgetBuilder`.
  bool _takesWidget(ClassDeclaration declaration) =>
      declaration.body.members.any(
        (member) => switch (member) {
          FieldDeclaration(
            isStatic: false,
            fields: VariableDeclarationList(:final type?),
          ) =>
            _namesWidget(type),
          _ => false,
        },
      );

  /// Whether [type] names a widget, or a builder of one, among the types
  /// it is made of.
  bool _namesWidget(TypeAnnotation type) {
    for (Token? token = type.beginToken; token != null; token = token.next) {
      final name = token.lexeme;
      if (token.type == TokenType.IDENTIFIER &&
          (_widgets.isWidget(name) ||
              CodeTaxonomy.frameworkWidgets.contains(name) ||
              CodeTaxonomy.widgetBuilders.contains(name))) {
        return true;
      }
      if (token == type.endToken) break;
    }
    return false;
  }
}
