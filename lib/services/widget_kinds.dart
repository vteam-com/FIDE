import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/declared_class.dart';

/// Tells a widget from a widget's `State`, one way for every part of
/// FIDE: by the classes it extends, never by its name.
///
/// In resolved code ([isWidgetElement], and `WidgetStates` for states) the analyzer
/// gives every supertype. In parsed code ([WidgetKinds.new]), the classes
/// of the project resolve one another by name, up to a class outside the
/// project: a widget extends one of [CodeTaxonomy.frameworkWidgets], a
/// `State` one of [CodeTaxonomy.frameworkStates], directly or through
/// the project's own classes.
class WidgetKinds {
  /// The kinds of [classes], the classes of a project or of the files
  /// read, which resolve one another by name.
  WidgetKinds(Iterable<DeclaredClass> classes) {
    final byName = {for (final type in classes) type.name: type};
    for (final type in byName.values) {
      switch (_rootOf(type, byName)) {
        case final root? when CodeTaxonomy.frameworkWidgets.contains(root):
          widgets.add(type.name);
        case final root? when CodeTaxonomy.frameworkStates.contains(root):
          _states[type.name] = type.typeArgument;
        default:
      }
    }
  }

  /// The kinds of the classes [units] declare.
  factory WidgetKinds.ofUnits(Iterable<CompilationUnit> units) =>
      WidgetKinds([for (final unit in units) ...DeclaredClass.allIn(unit)]);

  /// The widget each `State` is the state of, by name; null when its
  /// superclass names none.
  final Map<String, String?> _states = {};

  /// The names of the classes that are widgets.
  final Set<String> widgets = {};

  /// The names of the classes that are a widget's `State`.
  Iterable<String> get states => _states.keys;

  /// Whether the class [name] is a widget.
  bool isWidget(String name) => widgets.contains(name);

  /// Whether the class [name] is a widget's `State`.
  bool isState(String name) => _states.containsKey(name);

  /// Whether the class [name] is a widget or a widget's `State`.
  bool isWidgetOrState(String name) => isWidget(name) || isState(name);

  /// Whether [declaration] is a widget.
  bool declaresWidget(ClassDeclaration declaration) =>
      isWidget(declaration.namePart.typeName.lexeme);

  /// Whether [declaration] is a widget or a widget's `State`.
  bool declaresWidgetOrState(ClassDeclaration declaration) =>
      isWidgetOrState(declaration.namePart.typeName.lexeme);

  /// The widget the `State` [name] is the state of; null when [name] is
  /// no `State` or names none.
  String? widgetOf(String name) => _states[name];

  /// The framework class or the class outside [byName] [type] extends,
  /// directly or through the classes of [byName]; null when it extends
  /// none, or a cycle. A framework class the project declares again, as
  /// a test's stand-in, ends the chain too.
  static String? _rootOf(
    DeclaredClass type,
    Map<String, DeclaredClass> byName,
  ) {
    final seen = <String>{type.name};
    var current = type;
    while (true) {
      final superclass = current.superclass;
      if (superclass == null) return null;
      if (_isFrameworkRoot(superclass)) return superclass;
      final next = byName[superclass];
      if (next == null) return superclass;
      if (!seen.add(next.name)) return null;
      current = next;
    }
  }

  /// Whether [name] is a framework class widgets or `State`s extend.
  static bool _isFrameworkRoot(String name) =>
      CodeTaxonomy.frameworkWidgets.contains(name) ||
      CodeTaxonomy.frameworkStates.contains(name);

  /// Whether [element], resolved, is a widget: it is Flutter's `Widget`
  /// or has it among its supertypes.
  static bool isWidgetElement(InterfaceElement? element) =>
      element != null &&
      (element.name == CodeTaxonomy.widgetClass ||
          element.allSupertypes.any(
            (type) => type.element.name == CodeTaxonomy.widgetClass,
          ));

  /// Whether [type], resolved, is a widget.
  static bool isWidgetType(InterfaceType type) => isWidgetElement(type.element);
}
