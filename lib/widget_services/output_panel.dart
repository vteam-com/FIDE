import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_location.dart';
import 'package:fide/models/output_entries.dart';
import 'package:fide/models/output_filter.dart';
import 'package:fide/models/output_fix.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/output_severity.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/hover_fill.dart';
import 'package:fide/widgets/line_blocks_selection_delegate.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/quick_fix_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'output_panel.line_block.dart';

/// Command output in a collapsible section, its lines in the order they
/// came, errors and warnings in their colors, with Copy, Wrap and Clear in
/// its header, led by its [fix]: Fix Build when the output is a failed
/// build's, Fix Errors when it shows other errors, such as a failed
/// test's or an exception the running app threw, Fix for what
/// `dart analyze` found; a [count] badges the header.
///
/// Its errors and warnings ([OutputEntries]) can be shown alone, each
/// with the lines continuing it and Show in Context, which shows it among
/// every line; a failed run's output opens on its errors.
/// `path:line:column` references to existing files, relative ones
/// resolved against the open project, are links that open the file at
/// that line.
///
/// A streaming [log] is read as it is kept: its lines, and the entry each
/// was read in as it came, so a new publication reads only its new lines.
class OutputPanel extends ConsumerStatefulWidget {
  /// Creates a section titled [title] showing [text].
  const OutputPanel({
    super.key,
    required this.title,
    this.isExpanded = false,
    required this.text,
    this.errorLines = const {},
    this.failed = false,
    required this.onClear,
    this.fix,
    this.count,
  }) : log = null;

  /// Creates a section titled [title] showing the lines of [log], such as
  /// a command's streaming output.
  const OutputPanel.log({
    super.key,
    required this.title,
    this.isExpanded = false,
    required OutputLog this.log,
    this.failed = false,
    required this.onClear,
    this.fix,
    this.count,
  }) : text = '',
       errorLines = const {};

  /// What the output found, such as `dart analyze`'s diagnostics, as the
  /// header's badge; none when null.
  final int? count;

  /// The indexes of the lines of [text] that came as errors (stderr).
  final Set<int> errorLines;

  /// Whether [text] is a failed run's: the section opens on its errors.
  final bool failed;

  /// Whether the section starts expanded.
  final bool isExpanded;

  /// Clears the output, as the header's Clear button does; the owner drops
  /// the text, which hides the section until there is output again.
  final VoidCallback onClear;

  /// The fix the header's button offers: the AI's Fix Build for a failed
  /// build or Fix Errors for other errors, or a fix code makes; no button
  /// when null.
  final OutputFix? fix;

  /// The log shown, in place of [text]; null when [text] is.
  final OutputLog? log;

  /// The command output shown, unless [log] is.
  final String text;

  /// The section heading.
  final String title;

  @override
  ConsumerState<OutputPanel> createState() => _OutputPanelState();
}

class _OutputPanelState extends ConsumerState<OutputPanel> {
  bool _wrapText = false;

  /// The entries picked to be shown alone, or every line.
  OutputFilter _filter = OutputFilter.all;

  /// The lines of the text.
  List<String> _lines = const [];

  /// The text's errors and warnings, and the severity of each line.
  OutputEntries _entries = OutputEntries.empty;

  /// The lines of the text in blocks, each its own paragraph, so a change
  /// lays out again only the blocks it touched; each keyed by its lines,
  /// their severities and how many blocks before it have the same, so a
  /// block keeps its paragraph wherever it moves.
  List<_BlockKey> _blocks = const [];

  /// The paragraph built for each block, by its key: a block unchanged
  /// keeps its widget, so the framework skips it; built again when the
  /// theme changes.
  Map<_BlockKey, Widget> _paragraphs = {};

  /// The key of each block's paragraph, to find it on screen.
  Map<_BlockKey, GlobalKey> _anchors = {};

  /// The line Show in Context asked to show, once every line is laid out.
  int? _reveal;

  /// Joins the blocks' lines again when a selection spans several.
  final LineBlocksSelectionDelegate _selection = LineBlocksSelectionDelegate();

  /// Whether each path seen so far exists, so streaming output doesn't
  /// hit the disk again for every new line.
  final Map<String, bool> _pathExists = {};

  /// The references in each line of the text, offsets counted from the
  /// line's start: streaming output scans only its new lines, even once
  /// the log drops its oldest ones and every line moves.
  Map<String, List<FileLocation>> _lineLinks = {};

  /// The recognizer opening each place the text links to, kept while the
  /// text links to it.
  Map<(String, int, int), TapGestureRecognizer> _recognizers = {};

  @override
  void initState() {
    super.initState();
    _update();
    if (widget.failed) _filter = OutputFilter.errors;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _paragraphs = {};
  }

  @override
  void didUpdateWidget(OutputPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.log != widget.log ||
        oldWidget.text != widget.text ||
        oldWidget.errorLines != widget.errorLines) {
      _update();
    }
    // A run that failed opens on its errors, the next one on every line
    if (widget.failed != oldWidget.failed) {
      _filter = widget.failed ? OutputFilter.errors : OutputFilter.all;
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = _shownFilter;
    return SectionPanel(
      title: widget.title,
      count: widget.count,
      isExpanded: widget.isExpanded,
      rightWidget: HeaderActions(
        children: [
          ?_buildFilters(filter),
          if (widget.fix case final fix?)
            QuickFixButton(
              icon: AppIcon.fix,
              label: fix.label,
              usesAi: fix.usesAi,
              besideQuickFix: false,
              onPressed: fix.onPressed,
            ),
          CopyButton(text: () => _shownText(filter)),
          CompactToggleButton(
            icon: AppIcon.wrap,
            tooltip: AppStrings.wrapLines,
            isOn: _wrapText,
            onChanged: (wrap) => setState(() => _wrapText = wrap),
          ),
          CompactIconButton(
            icon: AppIcon.clear,
            onPressed: widget.onClear,
            tooltip: RunStrings.clearOutput,
          ),
        ],
      ),

      // Inset as every section's content, so the output lines up with
      // the text in the sections around it
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxHeight: AppSize.sectionListMaxHeight,
        ),
        child: SelectionArea(
          child: SingleChildScrollView(
            child: _wrapText
                ? _buildText(filter)
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _buildText(filter),
                  ),
          ),
        ),
      ),
    );
  }

  /// The filter shown: the one picked, or every line once it has no
  /// entry left, such as when a new run starts.
  OutputFilter get _shownFilter {
    final severity = _filter.severity;
    if (severity == null || _entries.countOf(severity) == 0) {
      return OutputFilter.all;
    }
    return _filter;
  }

  /// The filters, each with its count, [shown] selected; none while the
  /// output has neither errors nor warnings.
  Widget? _buildFilters(OutputFilter shown) {
    int countOf(OutputFilter filter) => switch (filter.severity) {
      null => _lines.length,
      final severity => _entries.countOf(severity),
    };
    final filters = [
      for (final filter in OutputFilter.values)
        if (countOf(filter) > 0) filter,
    ];
    // All Output alone filters nothing
    if (filters.every((filter) => filter.severity == null)) return null;
    return ChoiceButtons<OutputFilter>(
      values: filters,
      selected: shown,
      icon: (filter) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tiny,
        children: [
          Icon(filter.severity?.tone?.icon ?? Icons.notes),
          Text('${countOf(filter)}'),
        ],
      ),
      label: (filter) => filter.label,
      onSelected: (filter) => setState(() => _filter = filter),
    );
  }

  /// The output [filter] shows, as Copy copies it: every line, or each
  /// entry shown, a blank line between them.
  String _shownText(OutputFilter filter) {
    final severity = filter.severity;
    if (severity == null) return widget.log?.text ?? widget.text;
    return [
      for (final (:start, :end) in _entries.rangesOf(severity))
        _lines.sublist(start, end).join('\n'),
    ].join('\n\n');
  }

  /// The output [filter] shows, in monospace so columns line up; long
  /// lines wrap only when the panel gives it a bounded width.
  Widget _buildText(OutputFilter filter) {
    final style = AppTextStyle.code.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
    );
    final linkStyle = AppTextStyle.link(context);
    final severity = filter.severity;
    return SelectionContainer(
      delegate: _selection,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: severity == null
            ? _buildBlocks(style, linkStyle)
            : [
                for (final (:start, :end) in _entries.rangesOf(severity))
                  _buildEntry(start, end, style, linkStyle),
              ],
      ),
    );
  }

  /// One paragraph per block of every line, unchanged blocks keeping
  /// their widgets.
  List<Widget> _buildBlocks(TextStyle style, TextStyle linkStyle) {
    final anchors = <_BlockKey, GlobalKey>{};
    final paragraphs = {
      for (final block in _blocks)
        block:
            _paragraphs[block] ??
            _paragraph(
              block.value.$1.start,
              block.value.$1.end,
              style,
              linkStyle,
              key: anchors[block] = _anchors[block] ?? GlobalKey(),
            ),
    };
    for (final key in paragraphs.keys) {
      anchors[key] ??= _anchors[key]!;
    }
    _paragraphs = paragraphs;
    _anchors = anchors;
    if (_reveal case final line?) {
      _reveal = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealLine(line));
    }
    return [...paragraphs.values];
  }

  /// The entry from line [start] to [end], filled on hover, with Show in
  /// Context at its end.
  Widget _buildEntry(int start, int end, TextStyle style, TextStyle linkStyle) {
    final text = _paragraph(start, end, style, linkStyle);
    return HoverFill(
      child: Row(
        mainAxisSize: _wrapText ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.medium,
        children: [
          if (_wrapText) Expanded(child: text) else text,
          CompactIconButton(
            icon: AppIcon.showInContext,
            tooltip: RunStrings.showInContext,
            onPressed: () => setState(() {
              _filter = OutputFilter.all;
              _reveal = start;
            }),
          ),
        ],
      ),
    );
  }

  /// The paragraph of lines [start] to [end], keyed by [key]; console
  /// output reads left to right whatever the locale.
  Widget _paragraph(
    int start,
    int end,
    TextStyle style,
    TextStyle linkStyle, {
    Key? key,
  }) => Text.rich(
    _spansOf(start, end, style, linkStyle),
    key: key,
    style: style,
    textAlign: TextAlign.left,
    textDirection: TextDirection.ltr,
  );

  /// Lines [start] to [end] with each file reference as an underlined
  /// link, errors and warnings in their colors, on [style].
  TextSpan _spansOf(int start, int end, TextStyle style, TextStyle linkStyle) {
    final colorScheme = Theme.of(context).colorScheme;
    Color? colorOf(OutputSeverity severity) =>
        severity.tone?.readableIn(colorScheme);
    final spans = <TextSpan>[];
    final plain = StringBuffer();
    Color? color;
    void flush() {
      if (plain.isEmpty) return;
      spans.add(
        TextSpan(
          text: plain.toString(),
          style: color == null ? null : style.copyWith(color: color),
        ),
      );
      plain.clear();
    }

    for (var index = start; index < end; index++) {
      final line = _lines[index];
      // The newline ends the line before, in its color
      if (index > start) plain.writeln();
      final lineColor = colorOf(_entries.severities[index]);
      if (lineColor != color) {
        flush();
        color = lineColor;
      }
      var offset = 0;
      for (final location in _lineLinks[line] ?? const <FileLocation>[]) {
        plain.write(line.substring(offset, location.start));
        flush();
        spans.add(
          TextSpan(
            text: line.substring(location.start, location.end),
            style: linkStyle,
            recognizer: _recognizers[_target(location)],
            mouseCursor: SystemMouseCursors.click,
          ),
        );
        offset = location.end;
      }
      plain.write(line.substring(offset));
    }
    flush();
    return TextSpan(children: spans);
  }

  /// Scrolls every line's view to show [line], and the lines continuing
  /// its entry.
  void _revealLine(int line) {
    if (!mounted) return;
    for (final key in _blocks) {
      final block = key.value.$1;
      if (line < block.start || line >= block.end) continue;
      final paragraph = _paragraphIn(_anchors[key]?.currentContext);
      if (paragraph == null) return;
      var offset = 0;
      for (var index = block.start; index < line; index++) {
        offset += _lines[index].length + 1;
      }
      final position = TextPosition(offset: offset);
      final top = paragraph.getOffsetForCaret(position, Rect.zero).dy;
      final lineHeight = paragraph.getFullHeightForCaret(position);
      final end = _entries.starts.firstWhere(
        (start) => start > line,
        orElse: () => _lines.length,
      );
      paragraph.showOnScreen(
        rect: Rect.fromLTWH(0, top, 1, lineHeight * (end - line)),
        duration: AppDuration.expand,
      );
      return;
    }
  }

  /// The paragraph [context] lays out, or null.
  static RenderParagraph? _paragraphIn(BuildContext? context) {
    RenderParagraph? found;
    void visit(Element element) {
      if (found != null) return;
      final renderObject = element.renderObject;
      if (renderObject is RenderParagraph) {
        found = renderObject;
        return;
      }
      element.visitChildren(visit);
    }

    if (context is Element) visit(context);
    return found;
  }

  /// Reads the lines and entries of the current log, or splits the
  /// current text into them, cuts them into [_blocks] and finds their
  /// links, scanning only the lines not seen before; the recognizers of
  /// places still linked to are kept, the others disposed.
  void _update() {
    final log = widget.log;
    final List<String> lines;
    if (log != null) {
      lines = log.lines;
    } else {
      lines = widget.text.split('\n');
      // The newline ending the last line starts no line of its own
      if (lines.last.isEmpty) lines.removeLast();
    }
    final baseDir = ref.read(currentProjectPathProvider);
    final lineLinks = <String, List<FileLocation>>{};
    final recognizers = <(String, int, int), TapGestureRecognizer>{};
    for (final line in lines) {
      if (lineLinks.containsKey(line)) continue;
      final found = lineLinks[line] =
          _lineLinks[line] ??
          FileLocation.findAll(
            line,
            baseDir: baseDir,
            exists: (path) => _pathExists.putIfAbsent(
              path,
              () => ref.read(fileEntryServiceProvider).exists(path),
            ),
          );
      for (final location in found) {
        final target = _target(location);
        recognizers[target] ??=
            _recognizers.remove(target) ?? _recognizerOpening(location);
      }
    }
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _lineLinks = lineLinks;
    _recognizers = recognizers;
    _lines = lines;
    _entries =
        log?.entries ?? OutputEntries.of(lines, errorLines: widget.errorLines);
    _blocks = _blocksOf(lines, _entries.severities);
  }

  /// [lines] in blocks, each ending after a line whose hash
  /// [AppMetric.outputBlockLines] divides, or once it holds
  /// [AppMetric.outputBlockMaxLines]: the ends follow the lines, so
  /// appending lines or dropping the oldest leaves the blocks between
  /// as they were; each keyed by its lines and their [severities],
  /// compared line by line rather than joined.
  static List<_BlockKey> _blocksOf(
    List<String> lines,
    List<OutputSeverity> severities,
  ) {
    final blocks = <_BlockKey>[];
    final seen = <_LineBlock, int>{};
    var start = 0;
    for (var end = 1; end <= lines.length; end++) {
      final last = lines[end - 1];
      if (end < lines.length &&
          last.hashCode % AppMetric.outputBlockLines != 0 &&
          end - start < AppMetric.outputBlockMaxLines) {
        continue;
      }
      final block = _LineBlock(lines, severities, start, end);
      final copies = seen.update(block, (n) => n + 1, ifAbsent: () => 0);
      blocks.add(ValueKey((block, copies)));
      start = end;
    }
    return blocks;
  }

  /// A recognizer opening [location].
  TapGestureRecognizer _recognizerOpening(FileLocation location) =>
      TapGestureRecognizer()
        ..onTap = () => openFileAtLine(
          ref.read,
          location.location.path,
          location.location.line,
          column: location.column,
        );

  /// The place [location] opens, the same for every reference to it.
  static (String, int, int) _target(FileLocation location) =>
      (location.location.path, location.location.line, location.column);
}
