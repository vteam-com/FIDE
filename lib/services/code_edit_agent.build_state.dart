part of 'code_edit_agent.dart';

/// How a build stands once code repaired what it could of it.
class BuildState {
  /// Creates the state of a build failing with [errors], once [repaired]
  /// was done.
  const BuildState(this.errors, {this.repaired = const []});

  /// The errors left, one per line; empty when it builds.
  final String errors;

  /// What code repaired, a line each: `lib/a.dart:12: Change 'a' to 'b'`.
  final List<String> repaired;

  /// Whether nothing fails any more.
  bool get builds => errors.isEmpty;
}
