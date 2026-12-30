import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/diff_row.dart';
import 'package:fide/models/diff_type.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/unified_diff.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/line_diff.dart';
import 'package:fide/services/staged_changes.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/diff_sides_box.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/pane_divider.dart';
import 'package:fide/widgets/previous_next_buttons.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

part 'side_by_side_diff.filler.dart';
part 'side_by_side_diff.geometry.dart';
part 'side_by_side_diff.measure.dart';
part 'side_by_side_diff.minimap.dart';

/// Shows two versions of a text side by side, deleted lines in red,
/// added lines in green, and lines edited in place as one row with their
/// changed characters marked, with buttons to jump between changes and a
/// minimap of where the changes are; lines wider than their side scroll
/// sideways, or wrap while Wrap Lines is on. Given [onDiscardChange], each
/// change offers Discard Change in a gutter between the sides, as VS Code
/// and JetBrains IDEs do; given what is [staged] too, Stage Change, or
/// Unstage Change once it is.
class SideBySideDiff extends StatefulWidget {
  /// Creates a diff of [oldText] against [newText].
  const SideBySideDiff({
    super.key,
    required this.oldText,
    required this.newText,
    this.onDiscardChange,
    this.staged,
    this.onStageChange,
  });

  /// The modified version, shown on the right.
  final String newText;

  /// The original version, shown on the left.
  final String oldText;

  /// Applies the edit of [newText] putting a change back as [oldText] has
  /// it; no change can be discarded when null.
  final ValueChanged<TextEdit>? onDiscardChange;

  /// Stages the text given it, the staged one with a change more
  /// (`isStaging`) or one less.
  final void Function(String text, {required bool isStaging})? onStageChange;

  /// What is staged of the changes; null while unknown, or when they
  /// can't be staged one at a time, none then offering it.
  final StagedChanges? staged;

  @override
  State<SideBySideDiff> createState() => _SideBySideDiffState();
}

class _SideBySideDiffState extends State<SideBySideDiff> {
  /// [_changeStarts], to tell a row starting a change.
  Set<int> _changeStartSet = const {};

  /// Where each change starts in [_lines].
  List<int> _changeStarts = const [];

  /// Whether the texts are being diffed in the background.
  bool _computing = false;

  /// Unchanged lines kept in view above a change jumped to.
  static const int _contextLines = 3;

  /// The diffs started, so a superseded one's result is dropped.
  final Generations _generations = Generations();

  /// Where each row sits down the diff, for the width and wrapping it was
  /// laid out with.
  _DiffGeometry _geometry = _DiffGeometry.uniform(0);

  /// The rows, text style, side width and wrapping [_geometry] was laid
  /// out for, so it is measured again only when one changes.
  (List<DiffRow>, TextStyle, double, bool)? _geometryKey;

  /// The horizontal scroller shared by both sides, so their columns stay
  /// in line.
  final ScrollController _horizontalController = ScrollController();

  /// The diff rows; null until the first diff is done.
  List<DiffRow>? _lines;
  final ScrollController _scrollController = ScrollController();

  /// The original and modified sides sharing a row's width.
  static const int _sides = 2;

  /// Width of the widest line on either side, unwrapped.
  double _widestLine = 0;

  /// The rows and text style [_widestLine] was measured for.
  (List<DiffRow>, TextStyle)? _widestLineKey;

  /// Whether long lines wrap instead of scrolling sideways.
  bool _wrapLines = false;
  @override
  void initState() {
    super.initState();
    _computeLines();
  }

  @override
  void dispose() {
    _horizontalController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SideBySideDiff oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.oldText != widget.oldText ||
        oldWidget.newText != widget.newText) {
      _computeLines();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = _lines;
    return DiffSidesBox(
      gutterWidth: _gutterWidth,
      endWidth: AppSize.diffMinimapWidth,
      actions: [
        _buildChangeNavigation(),
        CompactToggleButton(
          icon: AppIcon.wrap,
          tooltip: AppStrings.wrapLines,
          isOn: _wrapLines,
          onChanged: _setWrapLines,
        ),
      ],
      child: lines == null
          ? const LoadingPlaceholder()
          : BusyBar.over(
              busy: _computing,
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _buildBody(context, lines, constraints.maxWidth),
              ),
            ),
    );
  }

  /// The line shown just under the context lines at the top of the view:
  /// where a jumped-to change sits; past the last line once scrolled to the
  /// bottom, as every change left is then in view and Next can't scroll.
  int get _anchorLine {
    if (!_scrollController.hasClients) return _contextLines;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent) {
      return _lines?.length ?? _contextLines;
    }
    // Half a row down, so a row mostly scrolled past no longer counts
    final halfRow = AppSize.diffRowHeight / _sides;
    return _geometry.rowAt(position.pixels + halfRow) + _contextLines;
  }

  /// The rows of [lines] across [width], then the minimap: lines too wide
  /// for their side scroll sideways together, pinning the line numbers,
  /// tints and the vertical scroller, unless [_wrapLines] wraps them.
  Widget _buildBody(BuildContext context, List<DiffRow> lines, double width) {
    final rowsWidth = width - AppSize.diffMinimapWidth;
    final textWidth = _sideTextWidth(rowsWidth);
    final style = DefaultTextStyle.of(context).style.merge(AppTextStyle.code);
    final scaler = MediaQuery.textScalerOf(context);
    _layOut(lines, style, scaler, textWidth);
    final overflow = _wrapLines
        ? 0.0
        : (_widestLine - textWidth).clamp(0.0, double.infinity);
    final geometry = _geometry;
    final list = ListView.builder(
      controller: _scrollController,
      itemExtent: _wrapLines ? null : AppSize.diffRowHeight,
      itemExtentBuilder: _wrapLines
          ? (index, _ /* dimensions */) => geometry.heightOf(index)
          : null,
      itemCount: lines.length,
      itemBuilder: (_ /* context */, index) =>
          _buildRow(lines, lines[index], index),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          // The list scrolls sideways as wide as the widest line, moved
          // back as far so it stays in place: only the text in each row
          // follows the scroller
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: ListenableBuilder(
              listenable: _horizontalController,
              builder: (_ /* context */, child) => Transform.translate(
                offset: Offset(_horizontalOffset, 0),
                child: child,
              ),
              child: SizedBox(
                width: rowsWidth + overflow,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(end: overflow),
                  child: list,
                ),
              ),
            ),
          ),
        ),
        _DiffMinimap(
          lines: lines,
          geometry: geometry,
          controller: _scrollController,
        ),
      ],
    );
  }

  /// The buttons of the change starting at row [index] of [lines]: Stage
  /// Change, or Unstage Change once it is staged, and Discard Change.
  Widget _buildChangeActions(List<DiffRow> lines, int index) {
    final onDiscardChange = widget.onDiscardChange;
    final staged = widget.staged;
    final onStageChange = widget.onStageChange;
    final isStaged = staged != null && staged.isStaged(lines, index);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (final button in [
          if (staged != null && onStageChange != null)
            CompactIconButton(
              icon: isStaged ? AppIcon.remove : AppIcon.add,
              tooltip: isStaged
                  ? GitStrings.unstageChange
                  : GitStrings.stageChange,
              onPressed: () => onStageChange(
                isStaged
                    ? staged.unstaging(lines, index)
                    : staged.staging(lines, index),
                isStaging: !isStaged,
              ),
            ),
          if (onDiscardChange != null)
            CompactIconButton(
              icon: AppIcon.discard,
              tooltip: EditorStrings.discardChange,
              onPressed: () =>
                  onDiscardChange(LineDiff.discardChange(lines, index)),
            ),
        ])
          SizedBox(width: AppSize.diffGutterWidth, child: button),
      ],
    );
  }

  /// The previous / next change buttons and which change is in view, or
  /// the count of changes above the first; they update as the view
  /// scrolls.
  Widget _buildChangeNavigation() {
    return ListenableBuilder(
      listenable: _scrollController,
      builder: (_ /* context */, _ /* child */) {
        final previous = _previousChange;
        final next = _nextChange;
        final count = _changeStarts.length;
        final reached = _changeStarts.where((s) => s <= _anchorLine).length;
        return PreviousNextButtons(
          label: reached == 0
              ? count.count(AppStrings.changeNoun)
              : AppStrings.positionOf(reached, count),
          onPrevious: previous == null ? null : () => _jumpTo(previous),
          onNext: next == null ? null : () => _jumpTo(next),
          previousTooltip: EditorStrings.previousChange,
          nextTooltip: EditorStrings.nextChange,
        );
      },
    );
  }

  /// Diff row [index] of [lines]: the original side, a divider, the
  /// gutter while changes have buttons, and the modified side, the
  /// deleted side tinted red and the added one green, the side missing the
  /// line hatched; a modified line marks its changed characters more.
  Widget _buildRow(List<DiffRow> lines, DiffRow line, int index) {
    final modified = line.type == DiffType.modification;
    final top = _geometry.topOf(index);
    return Row(
      // A wrapped row's button beside its first line
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSide(
          line.oldLine,
          line.oldContent,
          line.type == DiffType.deletion || modified ? StatusTone.error : null,
          modified ? line.oldChanges : null,
          top,
        ),
        const PaneDivider(),
        if (_gutterWidth > 0)
          SizedBox(
            width: _gutterWidth,
            height: AppSize.diffRowHeight,
            child: _changeStartSet.contains(index)
                ? _buildChangeActions(lines, index)
                : null,
          ),
        _buildSide(
          line.newLine,
          line.newContent,
          line.type == DiffType.addition || modified
              ? StatusTone.success
              : null,
          modified ? line.newChanges : null,
          top,
        ),
      ],
    );
  }

  /// One side of a diff row, [top] down the diff: hatched when this
  /// version lacks the line, else the dimmed [lineNumber], the change's
  /// `−` or `+` mark, then [content] in the theme's text color on a tint of
  /// [tone], as the text would not read at AA in a status color on it.
  /// When [changes] is given (a modified line), those characters are
  /// marked more strongly. A long line wraps while [_wrapLines] is on,
  /// else it is clipped, following the horizontal scroller.
  Widget _buildSide(
    String lineNumber,
    String content,
    StatusTone? tone,
    List<TextRange>? changes,
    double top,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    if (lineNumber.isEmpty) {
      return Expanded(
        child: CustomPaint(
          painter: _DiffFillerPainter(
            top: top,
            color: colorScheme.onSurface.withValues(alpha: AppOpacity.selected),
          ),
          child: const SizedBox.expand(),
        ),
      );
    }
    final dimmed = AppTextStyle.code.merge(AppTextStyle.lineNumber(context));
    final style = AppTextStyle.code;
    final text = Text.rich(
      changes == null
          ? TextSpan(text: content)
          : _markChanges(content, changes, tone),
      softWrap: _wrapLines,
      overflow: TextOverflow.visible,
      style: style.copyWith(color: colorScheme.onSurface),
    );
    return Expanded(
      child: Container(
        color: _tint(tone),
        padding: AppPadding.listItem,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          // A wrapped line's number and mark beside its first line
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: AppSize.diffLineNumberWidth,
              child: Text(
                lineNumber,
                style: dimmed,
                textAlign: TextAlign.right,
              ),
            ),
            SizedBox(
              width: AppSize.diffMarkWidth,
              child: Text(
                switch (tone) {
                  StatusTone.error => EditorStrings.diffDeletedMark,
                  StatusTone.success => DiffLine.addedSign,
                  _ => '',
                },
                style: dimmed,
                textAlign: TextAlign.center,
              ),
            ),
            Expanded(
              child: _wrapLines
                  ? text
                  : ClipRect(
                      child: ListenableBuilder(
                        listenable: _horizontalController,
                        builder: (_ /* context */, child) =>
                            Transform.translate(
                              offset: Offset(-_horizontalOffset, 0),
                              child: child,
                            ),
                        child: text,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Diffs the texts and finds where each change starts: right away when
  /// they are short, else in the background, keeping the rows shown until
  /// then and dropping the result if newer texts came meanwhile.
  void _computeLines() {
    final generation = _generations.start();
    final oldText = widget.oldText;
    final newText = widget.newText;
    if (LineDiff.isInline([oldText, newText])) {
      _computing = false;
      _show(LineDiff.computeLines(oldText, newText));
      return;
    }
    _computing = true;
    LineDiff.computeLinesInBackground(oldText, newText).then((lines) {
      if (!mounted || !_generations.holds(generation)) return;
      setState(() {
        _computing = false;
        _show(lines);
      });
    });
  }

  /// Width of the gutter holding each change's buttons: room for both
  /// while changes can be staged, so it stays as wide as they become
  /// known.
  double get _gutterWidth => widget.onStageChange != null
      ? AppSize.diffStagingGutterWidth
      : widget.onDiscardChange != null
      ? AppSize.diffGutterWidth
      : 0;

  /// How far the shared horizontal scroller has moved the lines left.
  double get _horizontalOffset =>
      _horizontalController.hasClients ? _horizontalController.offset : 0;

  /// Scrolls so the change starting at line [index] shows below a few
  /// unchanged lines of context, gliding there unless [animate] is false.
  void _jumpTo(int index, {bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final offset = _geometry
        .topOf(index - _contextLines)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (!animate) {
      _scrollController.jumpTo(offset);
      return;
    }
    _scrollController.animateTo(
      offset,
      duration: AppDuration.editorScroll,
      curve: Curves.easeOut,
    );
  }

  /// Measures what laying out [lines] needs, unless already measured for
  /// the same rows, [style] and [textWidth]: the widest line, to scroll
  /// as far, and while [_wrapLines] is on, each row's height, as tall as
  /// its side wrapping to the most lines.
  void _layOut(
    List<DiffRow> lines,
    TextStyle style,
    TextScaler scaler,
    double textWidth,
  ) {
    final measure = _DiffMeasure(style, scaler, Directionality.of(context));
    if (_widestLineKey != (lines, style)) {
      _widestLineKey = (lines, style);
      _widestLine = _DiffGeometry.widestLineOf(lines, measure);
    }
    final key = (lines, style, textWidth, _wrapLines);
    if (_geometryKey == key) return;
    _geometryKey = key;
    _geometry = _wrapLines
        ? _DiffGeometry.wrapped(lines, measure, textWidth)
        : _DiffGeometry.uniform(lines.length);
  }

  /// [content] split so each range of [changes] shows on a stronger tint
  /// of [tone].
  TextSpan _markChanges(
    String content,
    List<TextRange> changes,
    StatusTone? tone,
  ) {
    final mark = AppTextStyle.diffChange(
      tone
              ?.readableIn(Theme.of(context).colorScheme)
              .withValues(alpha: AppOpacity.diffChange) ??
          Colors.transparent,
    );
    final spans = <TextSpan>[];
    var at = 0;
    for (final change in changes) {
      if (change.start > at) {
        spans.add(TextSpan(text: content.substring(at, change.start)));
      }
      spans.add(TextSpan(text: change.textInside(content), style: mark));
      at = change.end;
    }
    if (at < content.length) spans.add(TextSpan(text: content.substring(at)));
    return TextSpan(children: spans);
  }

  /// The first change below the anchor line, or null at the last one.
  int? get _nextChange {
    final anchor = _anchorLine;
    for (final start in _changeStarts) {
      if (start > anchor) return start;
    }
    return null;
  }

  /// The last change above the anchor line, or null at the first one.
  int? get _previousChange {
    final anchor = _anchorLine;
    for (final start in _changeStarts.reversed) {
      if (start < anchor) return start;
    }
    return null;
  }

  /// Turns Wrap Lines on or off, keeping the row atop the view there.
  void _setWrapLines(bool wrap) {
    final row = _scrollController.hasClients
        ? _geometry.rowAt(_scrollController.offset)
        : 0;
    setState(() => _wrapLines = wrap);
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      _scrollController.jumpTo(
        _geometry
            .topOf(row)
            .clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  /// Shows [lines] as the diff; the first diff shown opens on its first
  /// change, so the user needn't press Next to reach it, while a later one
  /// keeps the place the user scrolled to.
  void _show(List<DiffRow> lines) {
    final isFirst = _lines == null;
    _lines = lines;
    _changeStarts = LineDiff.changeStarts(lines);
    _changeStartSet = _changeStarts.toSet();
    if (!isFirst || _changeStarts.isEmpty) return;
    final first = _changeStarts.first;
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (mounted) _jumpTo(first, animate: false);
    });
  }

  /// Width left for the code on one side of rows [rowsWidth] wide, after
  /// the divider, the changes' gutter, the side's
  /// padding, its line number and its mark.
  double _sideTextWidth(double rowsWidth) =>
      (rowsWidth - AppBorderWidth.thin - _gutterWidth) / _sides -
      AppPadding.listItem.horizontal -
      AppSize.diffLineNumberWidth -
      AppSize.diffMarkWidth;

  /// The background of a line changed with [tone], none when null: a
  /// tint of the tone's readable shade, bright enough to show in the dark
  /// theme, where the status colors themselves are dark.
  Color _tint(StatusTone? tone) =>
      tone
          ?.readableIn(Theme.of(context).colorScheme)
          .withValues(alpha: AppOpacity.diffLine) ??
      Colors.transparent;
}
