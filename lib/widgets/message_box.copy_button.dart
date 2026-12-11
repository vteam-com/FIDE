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
  });

  /// The confirmation shown once copied.
  final String confirmation;

  /// [tooltip] unless the copy needs naming, such as among several.
  static const String defaultTooltip = 'Copy to clipboard';

  /// The text copied.
  final String text;

  /// Hover text naming what is copied.
  final String tooltip;
  @override
  Widget build(BuildContext context) {
    return CompactIconButton(
      icon: AppIcon.copy,
      tooltip: tooltip,
      onPressed: () =>
          MessageBox.copyToClipboard(context, text, confirmation: confirmation),
    );
  }
}
