/// A field of a `StatelessWidgetCode`: its constructor sets it through a
/// `this.` parameter.
class WidgetFieldCode {
  /// Creates the field [name] of [type], documented by [doc].
  const WidgetFieldCode({
    required this.name,
    required this.type,
    required this.doc,
    this.isPositional = false,
    this.isRequired = false,
  });

  /// The field's documentation, without its `///`.
  final String doc;

  /// Whether the constructor takes the field before its named parameters.
  final bool isPositional;

  /// Whether the field's named parameter is `required`.
  final bool isRequired;

  /// The field's name.
  final String name;

  /// The field's type, as written in code.
  final String type;
}
