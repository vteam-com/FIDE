import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/palette_entry.dart';
import 'package:fide/models/palette_search.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/dimmed_label.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/lazy_row_reveal.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The palette of Go to File and Run Command: a query box over the project
/// files and the commands that best match it ([PaletteSearch]), so what a
/// name finds needs no menu, panel nor mode. Up and Down move the
/// selection, Enter picks it and Escape closes the palette.
class QuickOpenDialog extends StatefulWidget {
  /// Creates the palette over [files] of the project at [rootPath], and
  /// [commands].
  const QuickOpenDialog({
    super.key,
    required this.rootPath,
    required this.files,
    required this.commands,
  });

  /// Commands to search, in the order listed while the query is empty,
  /// after the files.
  final List<PaletteCommand> commands;

  /// Files to search, none when only commands are, in the order listed while the query is empty.
  final List<String> files;

  /// Project root; results show their folder relative to it.
  final String rootPath;

  @override
  State<QuickOpenDialog> createState() => _QuickOpenDialogState();

  /// Shows the palette over [files] and [commands]; resolves to the one
  /// chosen, null when dismissed.
  static Future<PaletteEntry?> show(
    BuildContext context, {
    required String rootPath,
    required List<String> files,
    required List<PaletteCommand> commands,
  }) {
    return showDialog<PaletteEntry>(
      context: context,
      builder: (_ /*context*/) =>
          QuickOpenDialog(rootPath: rootPath, files: files, commands: commands),
    );
  }
}

class _QuickOpenDialogState extends State<QuickOpenDialog> {
  final TextEditingController _controller = TextEditingController();

  late List<PaletteEntry> _results = _rank('');

  /// Scrolls the results, to reveal a selected row not built yet.
  final ScrollController _scrollController = ScrollController();

  /// The files and commands, read once for every query typed.
  late final PaletteSearch _search = PaletteSearch(
    files: widget.files,
    rootPath: widget.rootPath,
    commands: widget.commands,
  );

  int _selected = 0;

  /// Key of the selected row, to scroll it into view.
  final GlobalKey _selectedKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasFiles = widget.files.isNotEmpty;
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(
        AppSpacing.huge,
        AppSize.titleBarHeight,
        AppSpacing.huge,
        AppSpacing.huge,
      ),
      child: SizedBox(
        width: AppSize.contentWidth,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                _moveSelection(1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                _moveSelection(-1),
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: AppPadding.panelContent,
                child: AppTextField(
                  controller: _controller,
                  hintText: hasFiles
                      ? EditorStrings.searchFilesAndCommands
                      : EditorStrings.searchCommands,
                  icon: hasFiles ? AppIcon.goToFile : AppIcon.command,
                  autofocus: true,
                  onChanged: _onQueryChanged,
                  onSubmitted: (_) => _open(),
                ),
              ),
              if (_results.isEmpty)
                // Padded by itself
                EmptyState(
                  message: hasFiles
                      ? EditorStrings.noMatchingFilesOrCommands
                      : EditorStrings.noMatchingCommands,
                )
              else
                SectionList.builder(
                  controller: _scrollController,
                  itemCount: _results.length,
                  itemBuilder: (_ /*context*/, index) => _row(index),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Moves the selection by [delta] rows, wrapping around, and scrolls the
  /// new row into view.
  void _moveSelection(int delta) {
    if (_results.isEmpty) return;
    final previous = _selected;
    setState(() => _selected = (_selected + delta) % _results.length);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final rowContext = _selectedKey.currentContext;
      if (rowContext == null) {
        // Out of the rows built, such as the first after the last
        revealLazyRow(
          key: _selectedKey,
          controller: _scrollController,
          indexOf: () => _selected,
          rowCount: () => _results.length,
          isMounted: () => mounted,
        );
        return;
      }
      Scrollable.ensureVisible(
        rowContext,
        alignmentPolicy: _selected > previous
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  /// Finds the results of [query] and selects the best one.
  void _onQueryChanged(String query) {
    setState(() {
      _results = _rank(query);
      _selected = 0;
    });
  }

  /// Closes the palette with the result at [index], the selected one when
  /// null.
  void _open([int? index]) {
    if (_results.isEmpty) return;
    Navigator.of(context).pop(_results[index ?? _selected]);
  }

  /// The files and commands best matching [query].
  List<PaletteEntry> _rank(String query) =>
      _search.find(query, limit: AppMetric.quickOpenMaxResults);

  /// The row for result [index]: a file's icon and relative path, or a
  /// command's name, where else it is offered and its keys.
  Widget _row(int index) {
    final isSelected = index == _selected;
    final key = isSelected ? _selectedKey : null;
    void open() => _open(index);
    return switch (_results[index]) {
      PaletteFile(:final path) => TreeRow.filePath(
        path,
        key: key,
        rootPath: widget.rootPath,
        highlighted: isSelected,
        onTap: open,
      ),
      PaletteCommand(:final label, :final group, :final icon, :final keys) =>
        TreeRow(
          key: key,
          icon: Icon(icon ?? AppIcon.command),
          name: label,
          detail: group,
          highlighted: isSelected,
          trailing: [if (keys != null) DimmedLabel(keys)],
          onTap: open,
        ),
    };
  }
}
