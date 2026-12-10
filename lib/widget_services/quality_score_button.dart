import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's quality score, always beside its name in the title
/// bar: a light bulb first while something needs fixing, the score's
/// badge, the most pressing issue as tooltip; pressing it shows the
/// overview and the Info tab. Nothing until the quality is known.
class QualityScoreButton extends ConsumerWidget {
  /// Creates the button showing the open project's quality.
  const QualityScoreButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality = ref.watch(projectQualityProvider);
    if (quality == null) return const SizedBox.shrink();
    return Tooltip(
      message: quality.summary,
      child: TextButton(
        onPressed: () => showProjectQuality(ref.read),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tiny),
          minimumSize: const Size(
            AppSize.compactControl,
            AppSize.compactControl,
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tiny,
          children: [
            if (quality.needsAttention)
              Icon(
                AppIcon.lightBulb,
                key: const Key('keyQualityBulb'),
                color: StatusTone.warning.readableIn(
                  Theme.of(context).colorScheme,
                ),
              ),
            BadgeStatus.score(quality.score),
          ],
        ),
      ),
    );
  }
}
