import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';

/// What a [label] names a Dart declaration as, for the AI agent, and the
/// broader [group] it belongs to.
enum CodeDeclarationKind {
  /// A class.
  type('class', group: typeGroup, plural: 'classes'),

  /// A mixin.
  mixin('mixin', group: typeGroup),

  /// An enum.
  enumeration('enum', group: typeGroup),

  /// An extension.
  extension('extension', group: typeGroup),

  /// An extension type.
  extensionType(EditorStrings.extensionType, group: typeGroup),

  /// A type alias.
  typedef('typedef', group: typeGroup),

  /// A top-level function.
  function('function', group: functionGroup),

  /// A getter, top-level or a member.
  getter('getter', group: functionGroup),

  /// A setter, top-level or a member.
  setter('setter', group: functionGroup),

  /// A top-level variable.
  variable('variable', group: variableGroup),

  /// A method.
  method('method', group: functionGroup),

  /// A field.
  field('field', group: variableGroup),

  /// A constructor.
  constructor('constructor'),

  /// A value of an enum.
  enumValue(EditorStrings.enumValue, group: variableGroup);

  /// The [group] of the types a project declares.
  static const String typeGroup = 'type';

  /// The [group] of the code a call runs: functions, methods, getters and
  /// setters, as a user means "function".
  static const String functionGroup = 'function';

  /// The [group] of the values a project names: variables, fields and enum
  /// values.
  static const String variableGroup = 'variable';

  /// What [matches] takes for every kind.
  static const String any = 'any';

  /// The word the model reads.
  final String label;

  /// The broader kind it belongs to, which the model may ask for; null
  /// when it belongs to none.
  final String? group;

  /// The plural of [label], when adding an `s` doesn't make it.
  final String? plural;

  const CodeDeclarationKind(this.label, {this.group, this.plural});

  /// [count] declarations of this kind, as `3 classes`.
  String counted(int count) => count.count(label, plural: plural);

  /// Whether [written], a kind as the model wrote it, takes this kind: its
  /// [label], its [group] or [any].
  bool matches(String written) {
    final kind = written.trim().toLowerCase();
    return kind == any || kind == label || kind == group;
  }
}
