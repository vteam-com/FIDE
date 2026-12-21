part of 'declaration_finder.dart';

/// Why [DeclarationFinder.single] found no one declaration of a name: none,
/// several or only constructors, said to the AI agent's model, which then
/// asks again; a [FormatException], so the agent reports it as a failed
/// call.
class UnresolvedNameException extends FormatException {
  /// Creates the exception telling the model [message].
  const UnresolvedNameException(super.message);
}
