import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A centered message for a panel or screen that has nothing to show, or
/// can't show what was asked: an optional [icon] and [title], the
/// [message], then an optional [child] such as a retry button.
class EmptyState extends StatelessWidget {
  /// Creates the placeholder for [message].
  const EmptyState({
    super.key,
    required this.message,
    this.icon,
    this.title,
    this.child,
  }) : isError = false;

  /// Creates the placeholder for a failure: [message] under the error
  /// icon and an optional [title], in the error color.
  const EmptyState.error({
    super.key,
    required this.message,
    this.title,
    this.child,
  }) : icon = null,
       isError = true;

  /// Content under [message], such as an action or a link.
  final Widget? child;

  /// Large glyph shown first; none when null, but for an error's.
  final IconData? icon;

  /// Whether the state is a failure, drawing [icon] and [title] in the
  /// error color.
  final bool isError;

  /// Why the panel is empty, or what to do to fill it.
  final String message;

  /// Headline above [message]; none when null.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = isError
        ? StatusTone.error.readableIn(theme.colorScheme)
        : muted;
    final title = this.title;
    final child = this.child;
    final icon = isError ? StatusTone.error.icon : this.icon;
    return Center(
      child: SingleChildScrollView(
        padding: AppPadding.panelContent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xLarge,
          children: [
            if (icon != null)
              Icon(icon, size: AppSize.emptyStateIllustration, color: accent),
            if (title != null)
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyle.headline.copyWith(color: accent),
              ),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyle.body.copyWith(color: muted),
            ),
            ?child,
          ],
        ),
      ),
    );
  }
}
