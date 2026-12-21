import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/widgets/stat_card.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The open project's packages in brief, atop the Packages tab, which it
/// describes without box, title or headline: how many it declares and, checked on pub.dev as the
/// project opens, how many to review (in the error tone when one is
/// discontinued, retracted or under a security advisory), how many are
/// weak (stale or short of pub points), the Dart and Flutter SDKs
/// pubspec.yaml requires beside the oldest its packages accept, and how
/// many newer versions may not be mutually compatible yet, which is no
/// alarm, and how many are dead, nothing of the project using them.
class PackagesCard extends ConsumerWidget {
  /// Creates the Packages tab's description.
  const PackagesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(projectMetricsProvider);
    final direct = metrics.dependencies.length;
    final dev = metrics.devDependencies.length;
    final updates = ref.watch(packageUpdatesProvider);
    // Counted as the tab lists them, so the card and the badge agree
    final lists = ref.watch(packageListsProvider);
    final incompatible = lists?.incompatible.length ?? 0;
    final health = ref.watch(packageHealthProvider).value;
    final weak = health?.weak.length ?? 0;
    final dead = ref.watch(deadPackagesProvider).value?.packages.length ?? 0;
    return StatCard(
      icon: LeftPanelTab.packages.icon,
      title: LeftPanelTab.packages.label,
      value: StatCard.text((direct + dev).localized),
      rows: [
        switch (lists) {
          PackageLists(:final toReview, :final isUrgent)
              when toReview.isNotEmpty =>
            StatusIndicator.tone(
              isUrgent ? StatusTone.error : StatusTone.warning,
              label: AppStrings.packagesToReview(
                toReview.length.count(AppStrings.packageNoun),
              ),
            ),
          _? => StatusIndicator.tone(
            StatusTone.success,
            label: AppStrings.allUpToDate,
          ),
          _ when updates.hasError => StatusIndicator.tone(
            StatusTone.info,
            label: PackageStrings.couldNotCheckForUpdates,
          ),
          _ => StatusIndicator.tone(
            StatusTone.info,
            label: PackageStrings.checkingForUpdates,
          ),
        },
        if (dead > 0)
          StatusIndicator.tone(
            StatusTone.warning,
            label: PackageStrings.deadPackagesNothingUsesDead(
              dead.count(PackageStrings.deadPackage),
              dead.choose('it', 'them'),
            ),
          ),
        if (weak > 0)
          StatusIndicator.tone(
            StatusTone.warning,
            label: PackageStrings.weakPackagesStaleOrShortOfPub(
              weak.count(PackageStrings.weakPackage),
            ),
          ),
      ],
      details: [
        PackageStrings.dependenciesLocalizedDev(
          direct.count('dependency', plural: 'dependencies'),
          dev.localized,
        ),
        ..._sdks(health),
        // Told, not counted: nothing to do until the others move
        if (incompatible > 0)
          '${incompatible.count('newer version')} '
              '${PackageStrings.mayNotBeMutuallyCompatible}',
      ],
      isDescription: true,
    );
  }

  /// The SDKs [health]'s project asks for beside those its packages
  /// accept, so the two read apart: `pubspec.yaml requires Dart 3.14.0+,
  /// Flutter 3.50.0+`, the project's own choice, then `Packages accept
  /// Dart 3.13.0+, Flutter 3.47.0+ (cupertino_ui)`, the oldest its
  /// packages work with, each naming the package demanding it, a package
  /// demanding both named once; a line only when known. pubspec.yaml
  /// asking less than its packages accept is the SDK constraint health
  /// check's to tell.
  static List<String> _sdks(PackagesHealth? health) {
    final sdks = health?.sdks ?? const [];
    final required = [
      for (final (:name, :allowed, needed: _) in sdks)
        if (allowed != null) '$name $allowed+',
    ];
    final needed = [
      for (final (:name, allowed: _, :needed) in sdks)
        if (needed != null) (name: name, needed: needed),
    ];
    final byOne = needed.map((sdk) => sdk.needed.package).toSet().length == 1;
    final accepted = [
      for (final (:name, :needed) in needed)
        byOne
            ? '$name ${needed.version}+'
            : '$name ${needed.version}+ (${needed.package})',
    ];
    return [
      if (required.isNotEmpty)
        PackageStrings.pubspecRequires(required.join(', ')),
      if (accepted.isNotEmpty)
        PackageStrings.packagesAcceptAcceptedValue(
          accepted.join(', '),
          byOne ? ' (${needed.first.needed.package})' : '',
        ),
    ];
  }
}
