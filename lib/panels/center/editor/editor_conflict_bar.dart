import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/merge_conflict.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/panels/center/editor/editor_navigator.dart';
import 'package:fide/panels/center/editor/editor_session.dart';
import 'package:fide/widgets/button_wrap.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/previous_next_buttons.dart';
import 'package:material_ui/material_ui.dart';

/// The bar atop the code of a file holding merge conflicts, nothing
/// without one: it steps through them and resolves the one at the caret,
/// or the next one, with the lines of either branch or of both, or at
/// once those made of imports alone. Each resolution is one edit to undo.
class EditorConflictBar extends StatefulWidget {
  /// Creates the bar resolving the conflicts of [session]'s text, shown
  /// through [navigator].
  const EditorConflictBar({
    super.key,
    required this.session,
    required this.navigator,
  });

  /// Goes to a conflict.
  final EditorNavigator navigator;

  /// The text holding the conflicts.
  final EditorSession session;

  @override
  State<EditorConflictBar> createState() => _EditorConflictBarState();
}

class _EditorConflictBarState extends State<EditorConflictBar> {
  /// The conflicts of the text at [_version].
  List<MergeConflict> _conflicts = const [];

  /// The file and version of the text [_conflicts] were read from, as a
  /// caret move changes neither.
  (String, int)? _version;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (_, _) {
      _read();
      if (_conflicts.isEmpty) return const SizedBox.shrink();
      return _buildBar();
    },
  );

  /// Goes to the conflict left at the caret or after it, or, with none
  /// left, tells what remains to do.
  void _afterResolving() {
    _read();
    if (_conflicts.isEmpty) {
      MessageBox.showSuccess(context, GitStrings.conflictsResolved);
    } else {
      _goTo(_current);
    }
  }

  /// The bar of the [_conflicts], at least one.
  Widget _buildBar() {
    final current = _current;
    final conflict = _conflicts[current];
    final imports = _importEdits;
    return HeaderBar(
      child: ButtonWrap(
        children: [
          PreviousNextButtons(
            label: GitStrings.conflictPosition(
              AppStrings.positionOf(current + 1, _conflicts.length),
            ),
            onPrevious: current == 0 ? null : () => _goTo(current - 1),
            onNext: current == _conflicts.length - 1
                ? null
                : () => _goTo(current + 1),
            previousTooltip: GitStrings.previousConflict,
            nextTooltip: GitStrings.nextConflict,
          ),
          for (final (choice, label, tooltip) in [
            (
              ConflictChoice.ours,
              GitStrings.keepOurs,
              GitStrings.keepLinesOf(conflict.oursLabel),
            ),
            (
              ConflictChoice.theirs,
              GitStrings.keepTheirs,
              GitStrings.keepLinesOf(conflict.theirsLabel),
            ),
            (
              ConflictChoice.both,
              GitStrings.keepBoth,
              GitStrings.keepBothTooltip,
            ),
          ])
            CompactTextButton(
              label: label,
              tooltip: tooltip,
              onPressed: () {
                widget.session.applyEdit(conflict.resolvedWith(choice));
                _afterResolving();
              },
            ),
          if (imports.isNotEmpty)
            CompactTextButton(
              icon: AppIcon.fix,
              label: GitStrings.mergeImports,
              tooltip: GitStrings.mergeImportsTooltip(
                imports.length.count(GitStrings.conflictNoun),
              ),
              onPressed: () {
                // From the last, so the offsets before it hold
                imports.reversed.forEach(widget.session.applyEdit);
                _afterResolving();
              },
            ),
        ],
      ),
    );
  }

  /// The conflict at the caret, else the next one, else the last.
  int get _current {
    final caret = widget.session.code.selection.extentOffset;
    final next = _conflicts.indexWhere((conflict) => caret < conflict.end);
    return next == -1 ? _conflicts.length - 1 : next;
  }

  /// Shows the conflict at [index], the caret on its first line.
  void _goTo(int index) {
    if (widget.navigator.select(_conflicts[index].line)) {
      widget.navigator.revealAndFocusAfterFrame();
    }
  }

  /// The edits merging the imports of the conflicts made of them alone.
  List<TextEdit> get _importEdits => isDartPath(widget.session.filePath)
      ? [for (final conflict in _conflicts) ?conflict.importsMerged]
      : const [];

  /// Reads the [_conflicts] again when the text changed.
  void _read() {
    final session = widget.session;
    final version = (session.filePath, session.code.contentVersion);
    if (version == _version) return;
    _version = version;
    _conflicts = session.isUnreadable
        ? const []
        : MergeConflict.allIn(session.code.text);
  }
}
