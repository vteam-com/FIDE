/// A value the debugger shows: a variable, a field, an element or a
/// watch expression, with what it holds.
class DebugVariable {
  /// Creates the variable [name] showing [value], whose fields
  /// [childrenId] lists when it has any.
  const DebugVariable(this.name, this.value, {this.childrenId});

  /// The id of the object whose fields, elements or entries the variable
  /// opens on; null for a value without, such as a number.
  final String? childrenId;

  /// The variable's name, a field's, an index or a map key.
  final String name;

  /// What it holds, as the debugger writes it: `3`, `"text"`,
  /// `List (2)`.
  final String value;
}
