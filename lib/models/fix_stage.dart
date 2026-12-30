/// When a compile error is fixed among the others, the first stage having
/// a fix going first, as its errors hide or cause those of the next: code
/// that doesn't parse, then libraries not imported, then names.
enum FixStage {
  /// The code doesn't parse.
  syntax(revealsErrors: true),

  /// A library is missing, or isn't where the code imports it from.
  imports(revealsErrors: true),

  /// A name or what is done with it.
  names(revealsErrors: false);

  const FixStage({required this.revealsErrors});

  /// Whether a right fix may leave errors that weren't told before, as the
  /// analysis tells nothing of code using a type it doesn't know; else a
  /// new error tells the fix was wrong.
  final bool revealsErrors;
}
