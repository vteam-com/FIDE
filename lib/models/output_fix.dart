/// A fix the AI makes from what a console shows, offered as its header's
/// AI button: Fix Build for a failed build, Fix Errors for other errors.
class OutputFix {
  /// Creates the fix named [label], handing the output to the AI through
  /// [onPressed].
  const OutputFix(this.label, this.onPressed);

  /// The button's label.
  final String label;

  /// Hands the output to the AI to fix.
  final void Function() onPressed;
}
