import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/architecture_edge_style_notifier.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The buttons picking how the folder layers draw their edges, elbows or
/// curves, one choice wherever the folder layers show.
class ArchitectureEdgeStyleButtons extends ConsumerWidget {
  /// Creates the buttons.
  const ArchitectureEdgeStyleButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ChoiceButtons<ArchitectureEdgeStyle>(
        values: ArchitectureEdgeStyle.values,
        selected: ref.watch(architectureEdgeStyleProvider),
        icon: (style) => Icon(switch (style) {
          ArchitectureEdgeStyle.elbows => Icons.subdirectory_arrow_right,
          ArchitectureEdgeStyle.curves => Icons.gesture,
        }),
        label: (style) => switch (style) {
          ArchitectureEdgeStyle.elbows => QualityStrings.elbowEdges,
          ArchitectureEdgeStyle.curves => QualityStrings.curvedEdges,
        },
        onSelected: ref.read(architectureEdgeStyleProvider.notifier).select,
      );
}
