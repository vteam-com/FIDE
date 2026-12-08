/// How much an entry of command output matters, from its first line.
enum OutputSeverity {
  /// A step or result: what a console shows by default.
  info,

  /// Something to look at that didn't stop the command.
  warning,

  /// Something that failed.
  error,
}
