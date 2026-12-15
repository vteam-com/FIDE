/// How the debugger resumes a paused app: a step, or on until the next
/// breakpoint.
enum DebugStep {
  /// Runs until the next breakpoint.
  resume,

  /// Runs to the next line of the function paused, over the calls.
  over,

  /// Runs into the call on the line paused.
  into,

  /// Runs until the function paused returns.
  out,
}
