import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_name_use.dart';
import 'package:fide/models/package_usage.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// How much the project uses the package [package], in its review: how
/// many files import it, how many of its names they use and how many of
/// its lines those reach, telling whether rewriting it would be small;
/// then each name used, opening the places using it.
class PackageUsageSection extends ConsumerStatefulWidget {
  /// Creates the usage of [package].
  const PackageUsageSection(this.package, {super.key});

  /// The package's name.
  final String package;

  @override
  ConsumerState<PackageUsageSection> createState() =>
      _PackageUsageSectionState();
}

class _PackageUsageSectionState extends ConsumerState<PackageUsageSection> {
  /// The names whose places are shown.
  final Set<String> _open = {};

  @override
  Widget build(BuildContext context) {
    final projectPath = ref.watch(currentProjectPathProvider);
    return ref
        .watch(packageUsageProvider(widget.package))
        .when(
          data: (usage) => usage == null || projectPath == null
              ? const SizedBox.shrink()
              : _usage(usage, projectPath),
          loading: () => const LoadingPlaceholder(
            message: PackageStrings.readingPackageUsage,
          ),
          error: (error, _) => StatusIndicator.tone(
            StatusTone.error,
            label: ReadableError.failed(
              PackageStrings.readWhereItIsUsed,
              error,
            ),
          ),
        );
  }

  /// [usage] in brief, then each name it lists.
  Widget _usage(PackageUsage usage, String projectPath) {
    if (usage.isUnused) {
      return StatusIndicator.tone(
        StatusTone.info,
        label: AppStrings.noFileImportsIt,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusIndicator.tone(
          StatusTone.info,
          label: [
            PackageStrings.usedIn(
              usage.files.length.count(AppStrings.fileNoun),
            ),
            PackageStrings.namesCountOfItsNames(
              usage.names.length,
              usage.exportedNames.count(AppStrings.nameNoun),
            ),
            PackageStrings.reachingReachedLinesOfItsLines(
              usage.reachedLines,
              usage.totalLines.count(AppStrings.lineNoun),
            ),
          ].join(AppStrings.factSeparator),
        ),
        for (final name in usage.names) _name(name, projectPath),
      ],
    );
  }

  /// The row of [use], opening the places using it.
  Widget _name(PackageNameUse use, String projectPath) {
    final isOpen = _open.contains(use.name);
    return TreeBranch.toggled(
      name: use.name,
      count: use.places.length,
      isExpanded: isOpen,
      onToggle: () => setState(() => _open.toggle(use.name)),
      children: () => [
        for (final place in use.places)
          FileLocationRow(
            name: p.relative(place.path, from: projectPath),
            path: place.path,
            line: place.line,
            rootPath: projectPath,
          ),
      ],
    );
  }
}
