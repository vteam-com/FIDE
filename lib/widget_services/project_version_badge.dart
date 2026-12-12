import 'package:fide/providers/app_providers.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's version from its pubspec.yaml (`v1.2.0+3`), beside
/// its name in the title bar, so windows open on copies of one project
/// tell apart; nothing when the pubspec has no version.
class ProjectVersionBadge extends ConsumerWidget {
  /// Creates the badge of the open project's version.
  const ProjectVersionBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(
      projectMetricsProvider.select((metrics) => metrics.versionLabel),
    );
    if (label == null) return const SizedBox.shrink();
    return BadgeStatus.info(key: const Key('keyProjectVersion'), text: label);
  }
}
