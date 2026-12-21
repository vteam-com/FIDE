part of 'message_box.dart';

/// The button copying [text] to the clipboard, then confirming it with
/// [confirmation]; every copy action looks and reads alike.
class CopyButton extends StatelessWidget {
  /// Creates the button copying [text].
  const CopyButton({
    super.key,
    required this.text,
    this.tooltip = defaultTooltip,
    this.confirmation = MessageBox.copiedConfirmation,
  }) : label = null;

  /// Creates the button copying findings as [text], to share with another
  /// developer or an AI agent: Copy Findings, wherever findings are
  /// copied, labeled when [isLabeled] (among a dialog's buttons).
  const CopyButton.findings({
    super.key,
    required this.text,
    bool isLabeled = false,
  }) : tooltip = AppStrings.copyFindings,
       confirmation = AppStrings.findingsCopied,
       label = isLabeled ? AppStrings.copyFindings : null;

  /// The confirmation shown once copied.
  final String confirmation;

  /// [tooltip] unless the copy needs naming, such as among several.
  static const String defaultTooltip = AppStrings.copy;

  /// The button's label, when it shows one beside its icon (a
  /// [SecondaryButton]); a compact icon button otherwise.
  final String? label;

  /// The text copied, read when pressed: a console's whole log, joined
  /// for each of its updates, would cost on every rebuild.
  final String Function() text;

  /// Hover text naming what is copied.
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    void copy() =>
        MessageBox.copyToClipboard(context, text(), confirmation: confirmation);
    final label = this.label;
    if (label != null) {
      return SecondaryButton(icon: AppIcon.copy, label: label, onPressed: copy);
    }
    return CompactIconButton(
      icon: AppIcon.copy,
      tooltip: tooltip,
      onPressed: copy,
    );
  }
}
