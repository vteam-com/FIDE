// ignore_for_file: deprecated_member_use

import 'dart:isolate';

import 'package:diff_match_patch/diff_match_patch.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/pane_divider.dart';
import 'package:fide/widgets/previous_next_buttons.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/surface_header_band.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:material_ui/material_ui.dart';

part 'side_by_side_diff.diff_line.dart';
part 'side_by_side_diff.filler.dart';
part 'side_by_side_diff.geometry.dart';
part 'side_by_side_diff.minimap.dart';

/// Shows two versions of a text side by side, deleted lines in red,
/// added lines in green, and lines edited in place as one row with their
/// changed characters marked, with buttons to jump between changes and a
/// minimap of where the changes are; lines wider than their side scroll
/// sideways, or wrap while Wrap Lines is on.
class SideBySideDiff extends StatefulWidget {
  /// Creates a diff of [oldText] against [newText].
  const SideBySideDiff({
    super.key,
    required this.oldText,
    required this.newText,
  });

  /// Character code of the first encoded line; 0 is skipped because some
  /// tools treat the null character as a string terminator.
  static const int _firstLineCode = 1;

  /// Highest character code a line is encoded as: one UTF-16 code unit.
  static const int _lastLineCode = 0xFFFF;

  /// How many distinct lines can be encoded, one character each.
  static const int _maxDistinctLines =
      _lastLineCode - _firstLineCode + 1 - _surrogateCount;

  /// How many UTF-16 surrogate codes there are, from [_surrogatesStart].
  static const int _surrogateCount = 0x800;

  /// First UTF-16 surrogate code, skipped when encoding lines since a lone
  /// surrogate isn't a character.
  static const int _surrogatesStart = 0xD800;

  /// Combined length, in characters, of texts diffed right away; longer
  /// ones are diffed in a background isolate, so the UI never waits.
  static const int maxInlineDiffLength = 20000;

  /// The modified version, shown on the right.
  final String newText;

  /// The original version, shown on the left.
  final String oldText;

  /// Indexes in [lines] where each change starts: a deleted or added line
  /// that follows an unchanged line or the start of the text.
  static List<int> changeStarts(List<DiffLine> lines) => [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].type != DiffType.equal &&
          (i == 0 || lines[i - 1].type == DiffType.equal))
        i,
  ];

  /// Compares [oldText] and [newText] line by line and returns one row per
  /// unchanged, deleted, added or modified line, numbered on each side: a
  /// line edited in place stays one row, its changed characters marked.
  ///
  /// Runs on the calling isolate; [computeLinesInBackground] doesn't.
  static List<DiffLine> computeLines(String oldText, String newText) {
    final oldLines = oldText.isEmpty ? <String>[] : oldText.split('\n');
    final newLines = newText.split('\n');

    final diffLines = <DiffLine>[];
    int oldLineNum = 1;
    int newLineNum = 1;
    void add(int operation, String line) {
      if (operation == DIFF_DELETE) {
        diffLines.add(
          DiffLine(
            oldLine: '${oldLineNum++}',
            oldContent: line,
            newLine: '',
            newContent: '',
            type: DiffType.deletion,
          ),
        );
      } else if (operation == DIFF_INSERT) {
        diffLines.add(
          DiffLine(
            oldLine: '',
            oldContent: '',
            newLine: '${newLineNum++}',
            newContent: line,
            type: DiffType.addition,
          ),
        );
      } else {
        diffLines.add(
          DiffLine(
            oldLine: '${oldLineNum++}',
            oldContent: line,
            newLine: '${newLineNum++}',
            newContent: line,
            type: DiffType.equal,
          ),
        );
      }
    }

    if ({...oldLines, ...newLines}.length > _maxDistinctLines) {
      // Too many distinct lines to encode: shown as all replaced
      for (final line in oldLines) {
        add(DIFF_DELETE, line);
      }
      for (final line in newLines) {
        add(DIFF_INSERT, line);
      }
      return diffLines;
    }

    // Encode each distinct line as one character so diff_match_patch
    // compares whole lines instead of the characters inside them.
    final codes = <String, int>{};
    String encode(List<String> lines) => String.fromCharCodes(
      lines.map(
        (line) => codes.putIfAbsent(line, () => _lineCode(codes.length)),
      ),
    );
    final encodedOld = encode(oldLines);
    final encodedNew = encode(newLines);
    final linesByCode = {for (final e in codes.entries) e.value: e.key};
    for (final diff in DiffMatchPatch().diff(encodedOld, encodedNew)) {
      for (final code in diff.text.codeUnits) {
        add(diff.operation, linesByCode[code]!);
      }
    }
    return DiffLine.pairModified(diffLines);
  }

  /// [computeLines] run in a background isolate, so diffing long texts
  /// doesn't hold up the UI.
  static Future<List<DiffLine>> computeLinesInBackground(
    String oldText,
    String newText,
  ) => Isolate.run(() => computeLines(oldText, newText));

  @override
  State<SideBySideDiff> createState() => _SideBySideDiffState();

  /// The character encoding the line first seen at [index]: one UTF-16
  /// code unit, skipping the surrogates.
  static int _lineCode(int index) {
    final code = index + _firstLineCode;
    return code < _surrogatesStart ? code : code + _surrogateCount;
  }
}

class _SideBySideDiffState extends State<SideBySideDiff> {
  /// Where each change starts in [_lines].
  List<int> _changeStarts = const [];

  /// Whether the texts are being diffed in the background.
  bool _computing = false;

  /// Unchanged lines kept in view above a change jumped to.
  static const int _contextLines = 3;

  /// Counts the diffs started, so a superseded one's result is dropped.
  int _generation = 0;

  /// Where each row sits down the diff, for the width and wrapping it was
  /// laid out with.
  _DiffGeometry _geometry = _DiffGeometry.uniform(0);

  /// The rows, text style, side width and wrapping [_geometry] was laid
  /// out for, so it is measured again only when one changes.
  (List<DiffLine>, TextStyle, double, bool)? _geometryKey;

  /// The horizontal scroller shared by both sides, so their columns stay
  /// in line.
  final ScrollController _horizontalController = ScrollController();

  /// The diff rows; null until the first diff is done.
  List<DiffLine>? _lines;
  final ScrollController _scrollController = ScrollController();

  /// The original and modified sides sharing a row's width.
  static const int _sides = 2;

  /// How many times wider than a monospace character a glyph can be
  /// (wide East Asian characters, emoji): a line of fewer characters than
  /// half what fits can neither wrap nor be the widest.
  static const int _widestGlyphRatio = 2;

  /// Width of the widest line on either side, unwrapped.
  double _widestLine = 0;

  /// The rows and text style [_widestLine] was measured for.
  (List<DiffLine>, TextStyle)? _widestLineKey;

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
    return OutlinedSurface(
      padding: SurfacePadding.none,
      child: Column(
        children: [
          SurfaceHeaderBand(
            child: Row(
              children: [
                _buildHeaderLabel(AppStrings.original),
                _buildColumnDivider(AppSize.diffHeaderDividerHeight),
                _buildHeaderLabel(AppStrings.modified),
                _buildChangeNavigation(),
                CompactToggleButton(
                  icon: Icons.wrap_text,
                  tooltip: AppStrings.wrapLines,
                  isOn: _wrapLines,
                  onChanged: _setWrapLines,
                ),
              ],
            ),
          ),
          Expanded(
            child: lines == null
                ? const LoadingIndicator()
                : BusyBar.over(
                    busy: _computing,
                    child: LayoutBuilder(
                      builder: (context, constraints) =>
                          _buildBody(context, lines, constraints.maxWidth),
                    ),
                  ),
          ),
        ],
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
  Widget _buildBody(BuildContext context, List<DiffLine> lines, double width) {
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
      itemBuilder: (_ /* context */, index) => _buildRow(lines[index], index),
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
          label: reached == 0 ? count.count('change') : '$reached of $count',
          onPrevious: previous == null ? null : () => _jumpTo(previous),
          onNext: next == null ? null : () => _jumpTo(next),
          previousTooltip: 'Previous change',
          nextTooltip: 'Next change',
        );
      },
    );
  }

  /// The thin line, [height] tall, between the original and modified sides.
  Widget _buildColumnDivider(double height) {
    return SizedBox(height: height, child: const PaneDivider());
  }

  /// The bold title above one side of the diff.
  Widget _buildHeaderLabel(String label) {
    return Expanded(child: Text(label, style: AppTextStyle.captionStrong));
  }

  /// Diff row [index]: the original side, a divider and the modified
  /// side, the deleted side tinted red and the added one green, the side
  /// missing the line hatched; a modified line marks its changed
  /// characters more.
  Widget _buildRow(DiffLine line, int index) {
    final modified = line.type == DiffType.modification;
    final top = _geometry.topOf(index);
    return Row(
      children: [
        _buildSide(
          line.oldLine,
          line.oldContent,
          line.type == DiffType.deletion || modified ? StatusTone.error : null,
          modified ? line.oldChanges : null,
          top,
        ),
        const PaneDivider(),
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
                  StatusTone.error => AppStrings.diffDeletedMark,
                  StatusTone.success => AppStrings.diffAddedMark,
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
    final generation = ++_generation;
    final oldText = widget.oldText;
    final newText = widget.newText;
    if (oldText.length + newText.length <= SideBySideDiff.maxInlineDiffLength) {
      _computing = false;
      _show(SideBySideDiff.computeLines(oldText, newText));
      return;
    }
    _computing = true;
    SideBySideDiff.computeLinesInBackground(oldText, newText).then((lines) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _computing = false;
        _show(lines);
      });
    });
  }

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
    List<DiffLine> lines,
    TextStyle style,
    TextScaler scaler,
    double textWidth,
  ) {
    final narrowest = _textSize('M', style, scaler, null).width;
    // Lines short enough that they can't wrap nor be the widest, at any
    // glyph width, are never measured
    final fits = narrowest <= 0
        ? 0
        : textWidth ~/ (narrowest * _widestGlyphRatio);
    if (_widestLineKey != (lines, style)) {
      _widestLineKey = (lines, style);
      final longest = lines.fold(
        0,
        (most, line) => [
          most,
          line.oldContent.length,
          line.newContent.length,
        ].reduce((a, b) => a > b ? a : b),
      );
      var widest = 0.0;
      for (final line in lines) {
        for (final content in [line.oldContent, line.newContent]) {
          if (content.length * _widestGlyphRatio < longest) continue;
          final width = _textSize(content, style, scaler, null).width;
          if (width > widest) widest = width;
        }
      }
      _widestLine = widest;
    }
    final key = (lines, style, textWidth, _wrapLines);
    if (_geometryKey == key) return;
    _geometryKey = key;
    if (!_wrapLines) {
      _geometry = _DiffGeometry.uniform(lines.length);
      return;
    }
    final padding = AppPadding.listItem.vertical;
    double heightOf(String content) => content.length <= fits
        ? AppSize.diffRowHeight
        : _textSize(content, style, scaler, textWidth).height + padding;
    _geometry = _DiffGeometry.of([
      for (final line in lines)
        [
          AppSize.diffRowHeight,
          heightOf(line.oldContent),
          heightOf(line.newContent),
        ].reduce((a, b) => a > b ? a : b),
    ]);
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
  void _show(List<DiffLine> lines) {
    final isFirst = _lines == null;
    _lines = lines;
    _changeStarts = SideBySideDiff.changeStarts(lines);
    if (!isFirst || _changeStarts.isEmpty) return;
    final first = _changeStarts.first;
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (mounted) _jumpTo(first, animate: false);
    });
  }

  /// Width left for the code on one side of rows [rowsWidth] wide, after
  /// the divider, the side's padding, its line number and its mark.
  double _sideTextWidth(double rowsWidth) =>
      (rowsWidth - AppBorderWidth.thin) / _sides -
      AppPadding.listItem.horizontal -
      AppSize.diffLineNumberWidth -
      AppSize.diffMarkWidth;

  /// The size of [content] in [style], wrapped at [maxWidth] when given,
  /// as a [Text] showing it lays it out.
  Size _textSize(
    String content,
    TextStyle style,
    TextScaler scaler,
    double? maxWidth,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: content, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    final size = painter.size;
    painter.dispose();
    return size;
  }

  /// The background of a line changed with [tone], none when null: a
  /// tint of the tone's readable shade, bright enough to show in the dark
  /// theme, where the status colors themselves are dark.
  Color _tint(StatusTone? tone) =>
      tone
          ?.readableIn(Theme.of(context).colorScheme)
          .withValues(alpha: AppOpacity.diffLine) ??
      Colors.transparent;
}

/// Whether a diff line is unchanged, added or deleted.
enum DiffType {
  /// The line is the same in both versions.
  equal,

  /// The line is only in the modified version.
  addition,

  /// The line is only in the original version.
  deletion,

  /// The line is in both versions, a few of its characters changed.
  modification;

  /// The tone coloring the line, as Git's `+`/`-` badges do: success when
  /// added, error when deleted, null when unchanged.
  StatusTone? get tone => switch (this) {
    DiffType.equal => null,
    DiffType.addition => StatusTone.success,
    DiffType.deletion => StatusTone.error,
    DiffType.modification => StatusTone.warning,
  };
}
