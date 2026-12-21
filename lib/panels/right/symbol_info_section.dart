import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/models/outline_node.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/outline_controller.dart';
import 'package:fide/providers/outline_providers.dart';
import 'package:fide/widget_services/search_result_row.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Info tab's section about [node], the declaration under the
/// editor's cursor in the file at [path], titled by its name (with its
/// class for a member): the places calling it and, for a function or
/// method, the project's declarations it calls, each opening the code
/// there.
class SymbolInfoSection extends ConsumerWidget {
  /// Creates the section about [node] of [path].
  const SymbolInfoSection({super.key, required this.path, required this.node});

  /// The declaration described.
  final OutlineNode node;

  /// The file declaring it, as an absolute path.
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only what the section shows: the cursor moving within the outline
    // changes neither
    final (:owner, :callers) = ref.watch(
      outlineControllerProvider(path).select(
        (outline) =>
            (owner: outline.classOf(node), callers: outline.consumersOf(node)),
      ),
    );
    final rootPath = ref.watch(currentProjectPathProvider);
    final name = owner == null || identical(owner, node)
        ? node.name
        : '${owner.usedName}.${node.name}';
    final callsOthers =
        node.kind == OutlineKind.function || node.kind == OutlineKind.method;
    return SectionPanel(
      title: name,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.large,
        children: [
          _buildCallers(callers, rootPath),
          if (callsOthers) _buildCallees(ref, rootPath),
        ],
      ),
    );
  }

  /// The places calling [node], [callers] once the outline found them.
  Widget _buildCallers(List<SearchResult>? callers, String? rootPath) {
    return _buildPlaces(
      EditorStrings.callers,
      callers,
      rootPath,
      pending: node.isOverride
          // Callers reach an override through the member it overrides
          ? EditorStrings.calledThroughTheMemberIt
          : EditorStrings.findingCallers,
      none: EditorStrings.nothingCallsIt,
    );
  }

  /// The declarations of the project [node] calls, found once the code is
  /// analyzed; nothing when it can't be, such as while unsaved edits
  /// moved it.
  Widget _buildCallees(WidgetRef ref, String? rootPath) {
    final callees = ref.watch(
      calleesProvider(SourceLocation(path, node.line, column: node.column)),
    );
    if (callees.hasError && !callees.hasValue) return const SizedBox.shrink();
    return _buildPlaces(
      EditorStrings.calls,
      callees.value,
      rootPath,
      pending: EditorStrings.findingCalls,
      none: EditorStrings.callsNothingTheProjectDeclares,
    );
  }

  /// The group titled [title] of [places], under a plain heading inside
  /// the symbol's box, never a box of its own, saying [pending] while they
  /// are null and [none] when there are none.
  Widget _buildPlaces(
    String title,
    List<SearchResult>? places,
    String? rootPath, {
    required String pending,
    required String none,
  }) {
    return TitledGroup(
      title,
      children: switch (places) {
        null => [EmptyLabel(pending)],
        [] => [EmptyLabel(none)],
        _ => [
          for (final place in places)
            SearchResultRow(result: place, rootPath: rootPath),
        ],
      },
    );
  }
}
