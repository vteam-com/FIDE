import 'package:fide/models/outline_node.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/panels/right/architecture_info_section.dart';
import 'package:fide/panels/right/file_info_section.dart';
import 'package:fide/panels/right/line_issues_section.dart';
import 'package:fide/panels/right/recent_files_view.dart';
import 'package:fide/panels/right/symbol_info_section.dart';
import 'package:fide/panels/right/widget_preview_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/architecture_selection_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/class_previews_provider.dart';
import 'package:fide/providers/line_issues_provider.dart';
import 'package:fide/providers/outline_controller.dart';
import 'package:fide/providers/outline_providers.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Info tab, augmenting what is selected in the center panel: the
/// selected file's path, actions and, for an image, its details; for the
/// file selected in the Architecture view, its layer and imports
/// ([ArchitectureInfoSection]); the
/// quality issues found on the editor caret's line, with their fixes
/// ([LineIssuesSection]); the declaration under the editor's
/// cursor, with its callers and what it calls; the live preview of the
/// widget class it is in, when there is one; with nothing selected, the
/// files the project showed last ([RecentFilesView]). The project's
/// quality is verified in the Test tab's Quality view.
class InfoPanel extends ConsumerWidget {
  /// Creates the panel.
  const InfoPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentProjectPath = ref.watch(currentProjectPathProvider);
    final selection = _buildSelection(
      ref,
      hasProject: currentProjectPath != null,
    );
    if (selection.isEmpty) {
      return currentProjectPath == null
          ? const NoProjectPlaceholder()
          : const RecentFilesView();
    }
    return PanelScrollView(children: selection);
  }

  /// The sections about what is selected: the file, then, in an open
  /// project ([hasProject]), the issues on the caret's line, the
  /// declaration under the cursor in it and the previews of the widget
  /// class that declaration is in.
  List<Widget> _buildSelection(WidgetRef ref, {required bool hasProject}) {
    final path = ref.watch(detailedFilePathProvider);
    if (path == null) return const [];
    // The App Icons view's picked icon has no outline
    final isSelectedFile = ref.watch(
      selectedFileProvider.select((file) => file?.path == path),
    );
    final hasOutline =
        hasProject &&
        isSelectedFile &&
        ref.watch(outlineParserProvider(path)) != null;
    final (:symbol, :widgetClass) = hasOutline
        ? ref.watch(outlineControllerProvider(path).select(_selectionIn))
        : (symbol: null, widgetClass: null);
    final lineIssues = hasProject && isSelectedFile
        ? ref.watch(lineIssuesProvider(path))
        : const <QualityIssue>[];
    final className = widgetClass?.usedName;
    final previews = className == null
        ? const <IndexedPreview>[]
        : ref.watch(classPreviewsProvider((path: path, className: className)));
    final inArchitecture =
        ref.watch(centerViewProvider) == CenterView.architecture &&
        ref.watch(architectureSelectionProvider) == path;
    return [
      FileInfoSection(path: path),
      if (inArchitecture) ArchitectureInfoSection(file: path),
      if (lineIssues.isNotEmpty) LineIssuesSection(issues: lineIssues),
      if (symbol != null && symbol.kind.isCountable)
        SymbolInfoSection(path: path, node: symbol),
      if (className != null && previews.isNotEmpty)
        WidgetPreviewSection(
          path: path,
          className: className,
          previews: previews,
        ),
    ];
  }

  /// The declaration under the cursor in [outline] and the class it is
  /// or is in, compared by identity: moving the cursor within it changes
  /// neither.
  static ({OutlineNode? symbol, OutlineNode? widgetClass}) _selectionIn(
    OutlineState outline,
  ) {
    final symbol = outline.selected;
    return (
      symbol: symbol,
      widgetClass: symbol == null ? null : outline.classOf(symbol),
    );
  }
}
