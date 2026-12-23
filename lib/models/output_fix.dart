/// A fix offered as a console's header button from what it shows: the
/// AI's Fix Build for a failed build, its Fix Errors for other errors,
/// or a fix code makes, such as the `dart analyze` output's Fix.
class OutputFix {
  /// Creates the fix named [label], started by [onPressed]; it asks the
  /// AI unless [usesAi] is false.
  const OutputFix(this.label, this.onPressed, {this.usesAi = true});

  /// The button's label.
  final String label;

  /// Starts the fix, such as handing the output to the AI.
  final void Function() onPressed;

  /// Whether the fix asks the AI, so its button is an `AiButton`.
  final bool usesAi;
}
