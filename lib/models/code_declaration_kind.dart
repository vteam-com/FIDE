/// What a [label] names a Dart declaration as, for the AI agent.
enum CodeDeclarationKind {
  /// A class.
  type('class'),

  /// A mixin.
  mixin('mixin'),

  /// An enum.
  enumeration('enum'),

  /// An extension.
  extension('extension'),

  /// An extension type.
  extensionType('extension type'),

  /// A type alias.
  typedef('typedef'),

  /// A top-level function.
  function('function'),

  /// A getter, top-level or a member.
  getter('getter'),

  /// A setter, top-level or a member.
  setter('setter'),

  /// A top-level variable.
  variable('variable'),

  /// A method.
  method('method'),

  /// A field.
  field('field'),

  /// A constructor.
  constructor('constructor'),

  /// A value of an enum.
  enumValue('enum value');

  /// The word the model reads.
  final String label;

  const CodeDeclarationKind(this.label);
}
