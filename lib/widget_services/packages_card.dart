import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's packages in brief, on the overview and atop the
/// Packages tab alike: how many it declares and, checked on pub.dev as the
/// project opens, how many to review (in the error tone when one is
/// discontinued, retracted or under a security advisory), how many are
/// weak (stale or short of pub points), the lowest Dart and Flutter SDKs
/// their versions in use allow the project, and how many newer versions
/// may not be mutually compatible yet, which is no alarm.
class PackagesCard extends ConsumerWidget {
  /// Creates the card, ending with [action]; the Packages tab's
  /// description, without box, title or headline, when [isDescription].
  const PackagesCard({super.key, this.action, this.isDescription = false});

  /// Whether the card describes the Packages tab it heads.
  final bool isDescription;

  /// Button at the end of the card, such as the overview's Review opening
  /// the Packages tab; none when null.
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(projectMetricsProvider);
    final direct = metrics.dependencies.length;
    final dev = metrics.devDependencies.length;
    final updates = ref.watch(packageUpdatesProvider);
    final review = updates.value?.toReview;
    final incompatible = updates.value?.incompatible.length ?? 0;
    final urgent = review?.where((package) => package.needsAttention).length;
    final health = ref.watch(packageHealthProvider).value;
    final weak = health?.weak.length ?? 0;
    return StatCard(
      icon: LeftPanelTab.packages.icon,
      title: LeftPanelTab.packages.label,
      value: StatCard.text((direct + dev).localized),
      rows: [
        switch ((review, urgent)) {
          (final review?, final urgent?) when review.isNotEmpty =>
            StatusIndicator.tone(
              urgent > 0 ? StatusTone.error : StatusTone.warning,
              label: '${review.length.count('package')} to review',
            ),
          (_?, _) => StatusIndicator.tone(
            StatusTone.success,
            label: 'All up to date',
          ),
          _ when updates.hasError => StatusIndicator.tone(
            StatusTone.info,
            label: 'Could not check for updates',
          ),
          _ => StatusIndicator.tone(
            StatusTone.info,
            label: 'Checking for updates…',
          ),
        },
        if (weak > 0)
          StatusIndicator.tone(
            StatusTone.warning,
            label:
                '${weak.count('weak package')}: stale or short of pub '
                'points',
          ),
      ],
      details: [
        '${direct.localized} dependencies, ${dev.localized} dev',
        ?_needs(health),
        // Told, not counted: nothing to do until the others move
        if (incompatible > 0)
          '${incompatible.count('newer version')} '
              '${AppStrings.mayNotBeMutuallyCompatible}',
      ],
      action: action,
      isDescription: isDescription,
    );
  }

  /// The lowest Dart and Flutter SDKs [health]'s packages allow the
  /// project, each naming the package demanding it, in one line such as
  /// `Needs Dart 3.13.0+, Flutter 3.47.0+ (cupertino_ui)`; null when none
  /// is known.
  static String? _needs(PackagesHealth? health) {
    final sdks = [
      ('Dart', health?.dartRequired),
      ('Flutter', health?.flutterRequired),
    ];
    final known = [
      for (final (sdk, required) in sdks)
        if (required != null) (sdk: sdk, required: required),
    ];
    if (known.isEmpty) return null;
    // One package demanding both: named once, at the end
    final byOne = known.map((n) => n.required.package).toSet().length == 1;
    final parts = [
      for (final (:sdk, :required) in known)
        byOne
            ? '$sdk ${required.version}+'
            : '$sdk ${required.version}+ (${required.package})',
    ];
    return 'Needs ${parts.join(', ')}'
        '${byOne ? ' (${known.first.required.package})' : ''}';
  }
}
