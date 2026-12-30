part of 'code_edit_agent.dart';

/// Reads the arguments the model calls a skill with.
extension SkillArguments on Map<String, dynamic> {
  /// The string argument [name].
  ///
  /// Throws a [FormatException] when the model left it out.
  String required(String name) {
    final value = this[name];
    if (value == null) throw FormatException('Missing argument "$name"');
    return value.toString();
  }
}
