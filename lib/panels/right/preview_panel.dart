import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_changed_exception.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/preview_item.dart';
import 'package:fide/models/preview_scope.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/panels/right/preview_card.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/preview_code_actions.dart';
import 'package:fide/providers/preview_controller.dart';
import 'package:fide/providers/preview_scope_notifier.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/services/preview_project_scanner.dart';
import 'package:fide/widget_services/image_backdrop_buttons.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widget_services/preview_viewport.dart';
import 'package:fide/widgets/bullet_list.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:fide/widgets/theme_mode_buttons.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_depth.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:fide/widgets/viewer_toolbar.dart';
import 'package:fide/widgets/zoom_buttons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The Preview tab: the live widget previews of the selected Dart file,
/// rendered by the project's preview host and updated as files are saved,
/// with a button generating them, by code, for its widgets without; or
/// every preview of the project, collapsed, the one expanded rendered.
class PreviewPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const PreviewPanel({super.key});

  @override
  ConsumerState<PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends ConsumerState<PreviewPanel> {
  /// Tree level of a project preview's row, one under its file's, and of
  /// its frames, which keep the panel's width.
  static const int _previewDepth = 1;

  /// The previews' zoom, held as a scale so [ZoomLabel] shows and resets
  /// it as it does for the other zoomable views.
  final TransformationController _zoom = TransformationController();

  /// The query filtering the project's previews.
  final TextEditingController _filter = TextEditingController();

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_onZoomChanged);
    _filter.addListener(_onZoomChanged);
    ref.read(previewScopeProvider.notifier).load();
  }

  @override
  void dispose() {
    _zoom.dispose();
    _filter.dispose();
    super.dispose();
  }

  /// The panel's icon, as its tab shows it.
  static final IconData? _icon = RightPanelTab.preview.icon;

  /// The controller running the previews.
  PreviewController get _controller =>
      ref.read(previewControllerProvider.notifier);

  /// The actions writing the previews' changes to the code.
  PreviewCodeActions get _codeActions =>
      ref.read(previewCodeActionsProvider.notifier);

  double get _scale => _zoom.value.getMaxScaleOnAxis();

  /// Rebuilds for a new zoom or filter.
  void _onZoomChanged() => setState(() {});

  void _zoomTo(double scale) =>
      _zoom.value = Matrix4.diagonal3Values(scale, scale, AppZoom.actualSize);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(previewControllerProvider);
    final generation = ref.watch(previewCodeActionsProvider);
    return Column(
      children: [
        _buildToolbar(state),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              configurePreviewViewport(
                ref,
                context,
                constraints.maxWidth,
                _scale,
              );
              // The Preview tab's ring shows the host starting or reloading
              return _buildWithLibrary(state, _buildBody(state, generation));
            },
          ),
        ),
      ],
    );
  }

  /// The scope, brightness and backdrop controls, then the zoom and
  /// restart ones, wrapping onto further lines in a narrow panel.
  Widget _buildToolbar(PreviewState state) {
    return ViewerToolbar(
      leading: [
        ChoiceButtons<PreviewScope>(
          values: PreviewScope.values,
          selected: ref.watch(previewScopeProvider),
          icon: (scope) => Icon(scope.icon),
          label: (scope) => scope.label,
          onSelected: ref.read(previewScopeProvider.notifier).select,
        ),
        ThemeModeButtons(
          selected: state.brightness,
          onSelected: _controller.setBrightness,
        ),
        const ImageBackdropButtons(),
      ],
      trailing: [
        ZoomButtons.canvas(
          controller: _zoom,
          onZoomOut: () => _zoomTo(AppZoom.smaller(_scale)),
          onZoomIn: () => _zoomTo(AppZoom.larger(_scale)),
        ),
        CompactIconButton.header(
          icon: AppIcon.restart,
          tooltip: EditorStrings.restartPreviews,
          onPressed: state.isBusy ? null : _controller.restart,
        ),
      ],
    );
  }

  /// [body] under the row of the library whose previews show for the part
  /// file selected, which opens it; [body] alone for any other file.
  Widget _buildWithLibrary(PreviewState state, Widget body) {
    final library = state.libraryPath;
    if (library == null || state.scope == PreviewScope.project) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TreeRow.filePath(
          library,
          rootPath: ref.watch(currentProjectPathProvider),
          onTap: () => openFile(ref.read, library),
        ),
        Expanded(child: body),
      ],
    );
  }

  /// What the panel shows for [state]'s scope and status, with the
  /// previews [generation] is writing.
  Widget _buildBody(PreviewState state, PreviewGenerationState generation) {
    if (state.scope == PreviewScope.project) return _buildProject(state);
    switch (state.status) {
      case PreviewStatus.noFile:
        return EmptyState(
          icon: _icon,
          message: EditorStrings.selectDartFileToPreview,
        );
      case PreviewStatus.part:
        return EmptyState(
          icon: _icon,
          message: EditorStrings.partFileToPreview,
        );
      case PreviewStatus.noPreviews:
        return _buildGenerate(state, generation);
      case PreviewStatus.starting when state.items.isEmpty:
        return const EmptyState(message: EditorStrings.previewsStarting);
      case PreviewStatus.starting ||
          PreviewStatus.reloading ||
          PreviewStatus.ready ||
          PreviewStatus.failed:
        return _buildPreviews(state, generation);
    }
  }

  /// The previews, grouped, after the failure, if any, and before the
  /// widgets still without one and the errors the previews reported.
  Widget _buildPreviews(PreviewState state, PreviewGenerationState generation) {
    final groups = {for (final item in state.items) item.group};
    final missing = _generatable(state, generation);
    final path = state.previewPath ?? '';
    final failure = _buildFailure(state);
    final unpreviewable = _buildUnpreviewable(state, generation);
    final logs = _buildLogs(state);
    return PanelScrollView.builder(
      sections: [
        if (failure != null) [(_) => failure],
        for (final group in groups)
          [
            if (groups.length > 1) (_) => SectionTitle(group),
            for (final (index, item) in state.items.indexed)
              if (item.group == group) (_) => _buildCard(path, item, index),
          ],
        if (missing > 0 && !generation.isGenerating)
          [
            (_) => Align(
              alignment: Alignment.centerLeft,
              child: CompactTextButton(
                icon: AppIcon.fix,
                label: _generateLabel,
                tooltip: EditorStrings.addPreviewsFor(
                  missing.count(AppStrings.widgetNoun),
                ),
                onPressed: _generate,
              ),
            ),
          ],
        if (unpreviewable != null) [(_) => unpreviewable],
        if (logs != null) [(_) => logs],
      ],
    );
  }

  /// Every preview of the project by file, collapsed but the one expanded,
  /// which alone is rendered, over the filter.
  Widget _buildProject(PreviewState state) {
    final files = state.projectFiles;
    if (files.isEmpty) {
      return state.isScanning
          ? const EmptyState(message: EditorStrings.findingTheProjectsPreviews)
          : EmptyState(
              icon: _icon,
              title: EditorStrings.noPreviews,
              message: EditorStrings.theProjectsLibFolderHas,
            );
    }
    final root = ref.watch(currentProjectPathProvider);
    final query = _filter.text.trim().toLowerCase();
    final failure = _buildFailure(state);
    final logs = _buildLogs(state);
    return Column(
      children: [
        Expanded(
          child: PanelScrollView.builder(
            sections: [
              if (failure != null) [(_) => failure],
              for (final file in files)
                _buildProjectFile(state, file, root, query),
              if (logs != null) [(_) => logs],
            ],
          ),
        ),
        FilterField(
          controller: _filter,
          hintText: EditorStrings.filterPreviews,
        ),
      ],
    );
  }

  /// Builders of [file]'s row, which opens it, then of a row per preview
  /// matching [query], the one expanded showing its frames; none when no
  /// preview matches.
  List<WidgetBuilder> _buildProjectFile(
    PreviewState state,
    PreviewFileScan file,
    String? root,
    String query,
  ) {
    final fileMatches = PathText.shownPath(
      file.path,
      root,
    ).toLowerCase().contains(query);
    final previews = [
      for (final preview in file.scan.previews)
        if (fileMatches || preview.label.toLowerCase().contains(query)) preview,
    ];
    if (previews.isEmpty) return const [];
    return [
      (_) => TreeRow.filePath(
        file.path,
        rootPath: root,
        onTap: () => openFile(ref.read, file.path),
      ),
      for (final preview in previews)
        (_) => _buildPreview(state, file.path, preview.label),
    ];
  }

  /// The branch of preview [label] of [path], toggling it, one level
  /// under its file; open, it shows its frames, its busy bar telling
  /// while they start.
  Widget _buildPreview(PreviewState state, String path, String label) {
    final isExpanded = state.expanded == (path: path, label: label);
    return TreeDepth(
      depth: _previewDepth,
      child: TreeBranch.toggled(
        name: label,
        isCode: false,
        isExpanded: isExpanded,
        onToggle: () => _controller.toggle(path, label),
        children: () => [
          if (isExpanded)
            for (final (index, item) in state.items.indexed)
              // Indented as their row, not a level under it: frames need
              // the panel's width
              TreeDepth(
                depth: _previewDepth,
                child: TreeIndent(child: _buildCard(path, item, index)),
              ),
        ],
      ),
    );
  }

  /// Why the previews failed; null when they didn't, or once cleared. The
  /// toolbar's Restart Previews retries.
  Widget? _buildFailure(PreviewState state) {
    if (state.status != PreviewStatus.failed || state.message.isEmpty) {
      return null;
    }
    return OutputPanel(
      title: EditorStrings.previewFailed,
      text: state.message,
      isExpanded: true,
      onClear: _controller.clearFailure,
    );
  }

  /// The errors the previews reported; null without any.
  Widget? _buildLogs(PreviewState state) {
    if (state.logs.isEmpty) return null;
    return OutputPanel(
      title: EditorStrings.previewErrors,
      text: state.logs.join('\n\n'),
      onClear: _controller.clearLogs,
    );
  }

  /// The card of [item], the preview at [index], declared in [path], with
  /// a size fix when its code doesn't set its size and can.
  Widget _buildCard(String path, PreviewItem item, int index) {
    final state = ref.read(previewControllerProvider);
    final canFix =
        state.scan.annotationOf(item.function, item.annotation)?.canSetSize ??
        false;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.medium),
      child: PreviewCard(
        path: path,
        item: item,
        index: index,
        zoom: _scale,
        onFixSize: canFix
            ? (frame) => _reporting(
                EditorStrings.fixPreviewSizeTask,
                () => _codeActions.fixSize(path, item, frame),
              )
            : null,
      ),
    );
  }

  /// For a file without previews: generating them for its widgets, by
  /// code, and the widgets it couldn't preview.
  Widget _buildGenerate(PreviewState state, PreviewGenerationState generation) {
    final widgets = state.scan.widgets;
    if (widgets.isEmpty) {
      return EmptyState(
        icon: _icon,
        message: EditorStrings.noWidgetToPreview(
          _fileName(state, capitalized: true),
        ),
      );
    }
    final unpreviewable = _buildUnpreviewable(state, generation);
    return EmptyState(
      icon: _icon,
      title: EditorStrings.noPreviews,
      message: widgets.length == 1
          ? EditorStrings.noPreviewYet(widgets.single.name)
          : EditorStrings.noPreviewsYetIn(
              widgets.length.count(AppStrings.widgetNoun),
              _fileName(state),
            ),
      child: Column(
        spacing: AppSpacing.medium,
        children: [
          if (_generatable(state, generation) > 0)
            PrimaryButton(
              label: _generateLabel,
              icon: AppIcon.fix,
              // The Preview tab's ring shows the previews being written
              onPressed: generation.isGenerating ? null : _generate,
            ),
          ?unpreviewable,
        ],
      ),
    );
  }

  /// How the panel names the file whose previews show: by its name for
  /// the library of a part, else as this file, [capitalized] to start a
  /// sentence.
  static String _fileName(PreviewState state, {bool capitalized = false}) {
    final library = state.libraryPath;
    if (library != null) return p.basename(library);
    return capitalized
        ? EditorStrings.thisFileCapitalized
        : EditorStrings.thisFile;
  }

  /// The label of the action adding the file's missing previews.
  static const String _generateLabel = EditorStrings.generatePreviews;

  /// How many widgets of the file without a preview code can preview.
  static int _generatable(
    PreviewState state,
    PreviewGenerationState generation,
  ) =>
      state.scan.widgetsWithoutPreview.length -
      generation.unpreviewableIn(state.scan).length;

  /// The widgets code couldn't preview, each with the argument it couldn't
  /// build; null when there are none.
  static Widget? _buildUnpreviewable(
    PreviewState state,
    PreviewGenerationState generation,
  ) {
    final skipped = generation.unpreviewableIn(state.scan);
    if (skipped.isEmpty) return null;
    return BulletList([
      for (final skip in skipped)
        skip.type.isEmpty
            ? EditorStrings.widgetFideCantBuildItsArguments(skip.widget)
            : EditorStrings.widgetFideCantBuildItsType(skip.widget, skip.type),
    ]);
  }

  /// Generates the previews code can write.
  void _generate() => _reporting(
    EditorStrings.generatePreviewsTask,
    _codeActions.generatePreviews,
  );

  /// Runs [edit], writing the file's previews, telling the user when it
  /// fails to [action]: the file can't be read, parsed or written, or
  /// changed meanwhile.
  Future<void> _reporting(
    String action,
    Future<Object?> Function() edit,
  ) async {
    void tell(Object error) {
      if (mounted) {
        MessageBox.showError(context, ReadableError.failed(action, error));
      }
    }

    try {
      await edit();
    } on IOException catch (e) {
      tell(e);
    } on FormatException catch (e) {
      tell(e);
    } on FileChangedException catch (e) {
      tell(e);
    }
  }
}
