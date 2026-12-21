import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/architecture/architecture_role_style.dart';
import 'package:fide/providers/architecture_navigation.dart';
import 'package:fide/providers/architecture_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/open_in_fide_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Info tab's sections about the [file] selected in the Architecture
/// view, under its file's own: its layer with fCheck's findings about it
/// and Close, clearing the selection, then the files it imports and those
/// importing it, each picked in the graph, which glides to it, or opened.
class ArchitectureInfoSection extends ConsumerWidget {
  /// Creates the sections about [file].
  const ArchitectureInfoSection({super.key, required this.file});

  /// The file selected in the graph.
  final String file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final graph = ref.watch(lastValueOf(architectureGraphProvider));
    if (graph == null) return const SizedBox.shrink();
    final layer = graph.layers[file];
    final issues = graph.issues[file] ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sectionGap,
      children: [
        SectionPanel(
          title: graph.isLayered && layer != null
              ? QualityStrings.layerNumber(layer)
              : QualityStrings.unlayered,
          icon: CenterView.architecture.icon,
          isExpanded: true,
          rightWidget: CompactIconButton(
            icon: AppIcon.close,
            tooltip: AppStrings.close,
            onPressed: () => selectInArchitecture(ref.read, null),
          ),
          child: issues.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final issue in issues)
                      StatusIndicator.tone(StatusTone.warning, label: issue),
                  ],
                ),
        ),
        _section(
          context,
          ref,
          graph,
          title: QualityStrings.imports,
          role: ArchitectureRole.callee,
          files: graph.callees[file] ?? const [],
        ),
        _section(
          context,
          ref,
          graph,
          title: QualityStrings.importedBy,
          role: ArchitectureRole.caller,
          files: graph.callers[file] ?? const [],
        ),
      ],
    );
  }

  /// The [files] of [graph] related to [file] in [role], under [title]
  /// marked with the role's color: pressing one picks it in the graph,
  /// its button opens it.
  Widget _section(
    BuildContext context,
    WidgetRef ref,
    ArchitectureGraph graph, {
    required String title,
    required ArchitectureRole role,
    required List<String> files,
  }) {
    return SectionPanel(
      title: title,
      count: files.length,
      isExpanded: true,
      rightWidget: Icon(
        role == ArchitectureRole.callee ? Icons.east : Icons.west,
        size: AppIconSize.small,
        color: role.color(Theme.of(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final related in files)
            TreeRow(
              icon: FileIconUtils.ofPath(related),
              name: p.basename(related),
              path: related,
              rootPath: graph.rootPath,
              note: graph.isLayered
                  ? QualityStrings.layerNumber(graph.layers[related])
                  : null,
              onTap: () =>
                  selectInArchitecture(ref.read, related, reveal: true),
              actions: [OpenInFideButton(path: related)],
            ),
        ],
      ),
    );
  }
}
