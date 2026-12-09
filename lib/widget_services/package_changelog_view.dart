import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/markdown_text.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The review of an outdated [package]: why it needs attention, whether
/// its upgrade breaks the API or other packages hold it back, then what
/// each release after its current version changed, up to the latest, as
/// its changelog tells.
class PackageChangelogView extends ConsumerWidget {
  /// Creates the review of [package].
  const PackageChangelogView(this.package, {super.key});

  /// The package reviewed.
  final PubOutdatedPackage package;

  /// Whether the project takes the package named [name] from pub.dev, as
  /// its pubspec.yaml declares it; true for a package it doesn't declare.
  /// A path, git or SDK package has no changelog there, or another's.
  static bool isHosted(WidgetRef ref, String name) {
    final metrics = ref.watch(projectMetricsProvider);
    final version = metrics.dependencies[name] ?? metrics.devDependencies[name];
    return version?.isHosted ?? true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = package.name;
    final current = package.current;
    final target = package.latest ?? package.resolvable;
    return Padding(
      padding: AppPadding.panelSections,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          for (final warning in package.warnings)
            StatusIndicator.tone(StatusTone.error, label: warning),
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
          if (current != null && target != null && isHosted(ref, name))
            ref
                .watch(packageChangelogProvider((name: name, version: target)))
                .when(
                  data: (changelog) =>
                      _changes(context, changelog, current, target),
                  loading: () =>
                      const LoadingIndicator(message: 'Reading the changelog…'),
                  error: (error, _) => StatusIndicator.tone(
                    StatusTone.error,
                    label: 'Could not read the changelog: $error',
                  ),
                ),
        ],
      ),
    );
  }

  /// [text] saying a newer version may not be compatible with the other
  /// dependencies, in orange, without the warning glyph: nothing the user
  /// must act on.
  static Widget incompatibleNote(BuildContext context, String text) => Text(
    text,
    style: StatusIndicator.labelStyle(
      StatusTone.warning.color,
      Theme.of(context).colorScheme,
    ),
  );

  /// What [changelog] says the releases after [current] up to [target]
  /// changed.
  Widget _changes(
    BuildContext context,
    Changelog? changelog,
    String current,
    String target,
  ) {
    final Changelog? changes;
    try {
      changes = changelog?.between(current, target);
    } on FormatException {
      return EmptyLabel(
        'Versions $current and $target are not semantic versions',
      );
    }
    if (changes == null) return EmptyLabel('${package.name} has no changelog');
    if (changes.isEmpty) {
      return EmptyLabel('The changelog names no release after $current');
    }
    return MarkdownText(
      data: changes.markdown,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }
}
