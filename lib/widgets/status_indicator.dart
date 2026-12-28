import 'package:fide/constants/constants.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/truncated_text.dart';
import 'package:material_ui/material_ui.dart';

/// An icon followed by an optional label, both in one color, marking a
/// status such as success, warning or error, with [details] under the
/// label's text when there are some.
class StatusIndicator extends StatelessWidget {
  /// Creates an indicator drawing [icon] alone, in [color].
  const StatusIndicator({super.key, required this.icon, required this.color})
    : label = null,
      tone = null,
      isTruncated = false,
      details = const [];

  /// Creates an indicator with the icon and color of [tone], then [label]
  /// when given, styled as every status text ([StatusToneStyle.toned]);
  /// [isTruncated] keeps it to one line, in full on hover
  /// ([TruncatedText]); [details] go under the label, lined up with it.
  StatusIndicator.tone(
    StatusTone this.tone, {
    super.key,
    this.label,
    this.isTruncated = false,
    this.details = const [],
  }) : icon = tone.icon,
       color = tone.color;

  /// Creates the indicator of an [action] that failed with [error], such
  /// as `read the changelog`, worded as every failure is
  /// ([ReadableError.failed]).
  StatusIndicator.failed(String action, Object error, {Key? key})
    : this.tone(
        StatusTone.error,
        key: key,
        label: ReadableError.failed(action, error),
      );

  /// Where the label's text starts: past the icon and the gap after it.
  static const double _labelStart = AppIconSize.medium + AppSpacing.medium;

  /// The color of the icon and text
  final Color color;

  /// What the status is about, a line each under [label], starting where
  /// its text starts, such as the files a failed check names.
  final List<Widget> details;

  /// The icon to display
  final IconData icon;

  /// Whether [label] is cut short on one line, in full on hover.
  final bool isTruncated;

  /// The text label to display next to the icon; icon only when null
  final String? label;

  /// The status the indicator shows, which styles [label]; null for an
  /// icon alone.
  final StatusTone? tone;

  @override
  Widget build(BuildContext context) {
    final indicator = _indicator(context);
    if (details.isEmpty) return indicator;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.tiny,
      children: [
        indicator,
        Padding(
          padding: const EdgeInsetsDirectional.only(start: _labelStart),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.tiny,
            children: details,
          ),
        ),
      ],
    );
  }

  /// The icon, then the label when there is one.
  Widget _indicator(BuildContext context) {
    final text = label;
    final tone = this.tone;
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.medium,
      children: [
        Icon(
          icon,
          size: AppIconSize.medium,
          color: AppTheme.readable(color, colorScheme),
        ),
        if (text != null && tone != null)
          Flexible(
            child: isTruncated
                ? TruncatedText(text, style: tone.toned(context))
                : Text(text, style: tone.toned(context)),
          ),
      ],
    );
  }
}
