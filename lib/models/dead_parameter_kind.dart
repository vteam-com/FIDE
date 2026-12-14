/// Why a parameter is dead: what every call of its function gives it.
enum DeadParameterKind {
  /// An optional parameter no call passes: its default is all it ever
  /// gets.
  neverPassed,

  /// A parameter every call passes the same constant.
  sameValue,
}
