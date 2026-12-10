import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A dialog's question, such as a confirmation's: the question first, the
/// explanation following it dimmed under it.
class DialogQuestion extends StatelessWidget {
  /// Creates the question read from [message].
  const DialogQuestion(this.message, {super.key});

  /// The question, then what explains it.
  final String message;

  @override
  Widget build(BuildContext context) {
    final (question, detail) = split(message);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.medium,
      children: [
        Text(question),
        if (detail.isNotEmpty)
          Text(detail, style: AppTextStyle.secondary(context)),
      ],
    );
  }

  /// [message] cut after its question: the question, and what follows it,
  /// empty when it asks nothing or nothing follows.
  static (String, String) split(String message) {
    const mark = '? ';
    final end = message.indexOf(mark);
    if (end < 0) return (message, '');
    return (
      message.substring(0, end + 1),
      message.substring(end + mark.length).trim(),
    );
  }
}
