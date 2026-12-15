import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/widget_services/package_usage_section.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/markdown_text.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The review of a [package]: why it needs attention or is dead, what
/// weakens it
/// and what makes it sound (its last release, pub points, likes and
/// publisher), when the version in use was released and the SDKs it
/// requires, how much of it the project uses, whether its upgrade breaks the API or other packages hold it
/// back, then, when a newer version is out, what each release after its
/// current version changed, up to the latest, as its changelog tells.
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
    return Padding(
      padding: AppPadding.panelSections,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          for (final warning in package.warnings)
            StatusIndicator.tone(StatusTone.error, label: warning),
          if (dead != null)
            StatusIndicator.tone(
              StatusTone.warning,
              label: dead.isPlugin
                  ? 'No file of the project imports it, but as a plugin its '
                        'native code may be what the app needs'
                  : 'No file of the project imports it, and no tool runs it',
            ),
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
              label:
                  '${package.resolvable} is a breaking release: its changes '
                  'may need code changes',
            ),
          if (package.isLatestIncompatible)
            incompatibleNote(
              context,
              '${package.latest} ${AppStrings.mayNotBeMutuallyCompatible} '
              'with the other dependencies, which keep $name at '
              '${package.resolvable ?? current}',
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
                    message: 'Reading the changelog…',
                  ),
                  error: (error, _) => StatusIndicator.tone(
                    StatusTone.error,
                    label: ReadableError.failed('read the changelog', error),
                  ),
                ),
        ],
      ),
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
      return EmptyLabel('${package.name} has no changelog');
    }
    final changes = changelog.between(current, target);
    if (changes == null) {
      return EmptyLabel(
        'Versions $current and $target are not semantic versions',
      );
    }
    if (changes.isEmpty) {
      return EmptyLabel('The changelog names no release after $current');
    }
    return MarkdownText(
      data: changes.markdown,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }
}
