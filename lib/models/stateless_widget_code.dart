import 'package:fide/models/widget_field_code.dart';

export 'package:fide/models/widget_field_code.dart';

/// The source of a new `StatelessWidget` file a fix writes: its
/// directives, then the class, its `const` constructor taking [fields],
/// each a `final` field, and its `build` method.
class StatelessWidgetCode {
  /// Creates the widget [name], documented by [doc], its constructor by
  /// [constructorDoc], its `build` method's body [buildBody].
  const StatelessWidgetCode({
    required this.name,
    required this.doc,
    required this.constructorDoc,
    required this.buildBody,
    this.directives = const [],
    this.fields = const [],
    this.contextName = defaultContextName,
  });

  /// The name `build`'s `BuildContext` parameter takes by default.
  static const String defaultContextName = 'context';

  /// The indent of a member in the class.
  static const String _indent = '  ';

  /// What follows `build`'s parameters, such as `=> const Text('Hi');`
  /// or a block.
  final String buildBody;

  /// The constructor's documentation, without its `///`.
  final String constructorDoc;

  /// The name of `build`'s `BuildContext` parameter.
  final String contextName;

  /// The directive lines the file starts with, as written.
  final List<String> directives;

  /// The class's documentation, without its `///`.
  final String doc;

  /// The fields, in their order: the positional ones first in the
  /// constructor, then the named ones.
  final List<WidgetFieldCode> fields;

  /// The class's name.
  final String name;

  /// The file's text, ending with a line break.
  String get source {
    final named = [
      'super.key',
      for (final field in fields.where((field) => !field.isPositional))
        '${field.isRequired ? 'required ' : ''}this.${field.name}',
    ];
    final parameters = [
      for (final field in fields.where((field) => field.isPositional))
        'this.${field.name}',
      '{${named.join(', ')}}',
    ].join(', ');
    return [
      ...directives,
      '',
      '/// $doc',
      'class $name extends StatelessWidget {',
      '$_indent/// $constructorDoc',
      '${_indent}const $name($parameters);',
      for (final field in fields) ...[
        '',
        '$_indent/// ${field.doc}',
        '${_indent}final ${field.type} ${field.name};',
      ],
      '',
      '$_indent@override',
      '${_indent}Widget build(BuildContext $contextName) $buildBody',
      '}',
      '',
    ].join('\n');
  }
}
