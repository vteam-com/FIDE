import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/widget_services/package_cascade_list.dart';
import 'package:fide/widget_services/package_usage_section.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/markdown_text.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The review of a [package]: why it needs attention or is dead, what
/// weakens it and what makes it sound (its last release, pub points,
/// likes and publisher), when the version in use was released and the
/// SDKs it requires, how much of it the project uses, whether its upgrade
/// breaks the API and what it raises with it, who holds its latest
/// version back (another package, the Flutter SDK, an override, the SDK
/// installed) and what overriding it forces with it, then, when a newer
/// version is out, what each release after its current version changed,
/// up to the latest, as its changelog tells.
class PackageChangelogView extends ConsumerWidget {
  /// Creates the review of [package].
  const PackageChangelogView(this.package, {super.key});

  /// The package reviewed.
  final PubOutdatedPackage package;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = package.name;
    final current = package.current;
    final target = package.latest ?? package.resolvable;
    final health = ref.watch(packageHealthProvider).value?.of(name);
    final dead = ref.watch(deadPackagesProvider).value?.of(name);
    final resolution =
        ref.watch(lastValueOf(packageResolutionProvider)) ??
        PackageResolution.none;
    final upgrade = resolution.upgradeOf(name);
    final override = resolution.overrideOf(name);
    return Padding(
      padding: AppPadding.panelSections,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          for (final warning in package.warnings)
            StatusIndicator.tone(StatusTone.error, label: warning),
          if (dead != null)
            StatusIndicator.tone(StatusTone.warning, label: dead.reason),
          // In brief, a line per tone
          if (health != null)
            for (final (tone, lines) in [
              (StatusTone.warning, health.weaknesses),
              (StatusTone.success, health.strengths),
              (StatusTone.info, health.facts),
            ])
              if (lines.isNotEmpty)
                StatusIndicator.tone(
                  tone,
                  label: lines.join(AppStrings.factSeparator),
                ),
          if (dead == null) PackageUsageSection(name),
          if (package.canUpgrade && package.isBreaking)
            StatusIndicator.tone(
              StatusTone.warning,
              label: PackageStrings.resolvableIsABreakingReleaseIts(
                package.resolvable,
              ),
            ),
          // What its Upgrade raises with it, so one click does it all
          if (package.canUpgrade && !upgrade.isEmpty)
            PackageCascadeList(
              upgrade,
              heading: (count) => PackageStrings.upgradeRaisesWithIt(
                '${package.resolvable}',
                count,
              ),
            ),
          if (package.isLatestIncompatible)
            _heldBack(context, resolution.holds),
          if (resolution.holds.canOverride(package) && !override.isEmpty)
            PackageCascadeList(
              override,
              heading: (count) => PackageStrings.overrideForcesWithIt(
                '${package.latest}',
                count,
              ),
            ),
          if (current != null &&
              target != null &&
              package.hasUpdate &&
              ref.watch(projectMetricsProvider).isHostedPackage(name))
            ref
                .watch(packageChangelogProvider((name: name, version: target)))
                .when(
                  data: (changelog) =>
                      _changes(context, changelog, current, target),
                  loading: () => const LoadingPlaceholder(
                    message: PackageStrings.readingTheChangelog,
                  ),
                  error: (error, _) => StatusIndicator.tone(
                    StatusTone.error,
                    label: ReadableError.failed(
                      PackageStrings.readTheChangelog,
                      error,
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  /// Why the latest version is held back: who holds it, a line each
  /// under a heading, as [holds] tells; pub's own words when it can't.
  Widget _heldBack(BuildContext context, PackageHolds holds) {
    final reasons = holds.reasonsOf(package);
    final latest = '${package.latest}';
    final kept = package.resolvable ?? package.current;
    if (reasons.isEmpty) {
      return incompatibleNote(
        context,
        PackageStrings.latestMayNotBeMutuallyCompatibleWithTheOtherDependencies(
          latest,
          PackageStrings.mayNotBeMutuallyCompatible,
          package.name,
          kept,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.tiny,
      children: [
        incompatibleNote(
          context,
          PackageStrings.latestIsHeldBack(latest, package.name, kept),
        ),
        for (final reason in reasons) incompatibleNote(context, reason),
      ],
    );
  }

  /// [text] saying a newer version may not be compatible with the other
  /// dependencies, in orange, without the warning glyph: nothing the user
  /// must act on.
  static Widget incompatibleNote(BuildContext context, String text) =>
      Text(text, style: StatusTone.warning.toned(context));

  /// What [changelog] says the releases after [current] up to [target]
  /// changed.
  Widget _changes(
    BuildContext context,
    Changelog? changelog,
    String current,
    String target,
  ) {
    if (changelog == null) {
      return EmptyLabel(PackageStrings.packageNameHasNoChangelog(package.name));
    }
    final changes = changelog.between(current, target);
    if (changes == null) {
      return EmptyLabel(
        PackageStrings.versionsCurrentAndTargetAreNot(current, target),
      );
    }
    if (changes.isEmpty) {
      return EmptyLabel(
        PackageStrings.theChangelogNamesNoReleaseAfter(current),
      );
    }
    return MarkdownText(
      data: changes.markdown,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }
}
