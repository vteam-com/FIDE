import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/models/file_location.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/line_blocks_selection_delegate.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Command output in a collapsible section, with Copy, Wrap and Clear in
/// its header, led by Fix Build when the output is a failed build's errors;
/// `path:line:column` references to existing files, relative
/// ones resolved against the open project, are links that open the file at
/// that line.
class OutputPanel extends ConsumerStatefulWidget {
  /// Creates a section titled [title] showing [text].
  const OutputPanel({
    super.key,
    required this.title,
    this.isExpanded = false,
    required this.text,
    required this.onClear,
    this.onFixBuild,
  });

  /// Whether the section starts expanded.
  final bool isExpanded;

  /// Clears the output, as the header's Clear button does; the owner drops
  /// the text, which hides the section until there is output again.
  final VoidCallback onClear;

  /// Hands the failed build to the AI to fix, as the header's Fix Build
  /// button does, the AI panel's [AiAction.fixBuild]; no button when null.
  final VoidCallback? onFixBuild;

  /// The command output shown.
  final String text;

  /// The section heading.
  final String title;

  @override
  ConsumerState<OutputPanel> createState() => _OutputPanelState();
}

class _OutputPanelState extends ConsumerState<OutputPanel> {
  bool _wrapText = false;

  /// The lines of the text in blocks, each its own paragraph, so a change
  /// lays out again only the blocks it touched; each keyed by its text and
  /// how many blocks before it have the same, so a block keeps its
  /// paragraph wherever it moves.
  List<({ValueKey<(String, int)> key, List<String> lines})> _blocks = const [];

  /// The paragraph built for each block, by its key: a block unchanged
  /// keeps its widget, so the framework skips it; built again when the
  /// theme changes.
  Map<ValueKey<(String, int)>, Widget> _paragraphs = {};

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
  }

  @override
  void didUpdateWidget(OutputPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) _update();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _paragraphs = {};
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
    return SectionPanel(
      title: widget.title,
      isExpanded: widget.isExpanded,
      rightWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.onFixBuild case final onFixBuild?)
            CompactIconButton(
              icon: AppIcon.ai,
              onPressed: onFixBuild,
              tooltip: AiAction.fixBuild.label,
            ),
          CopyButton(text: widget.text),
          CompactIconButton(
            onPressed: () => setState(() => _wrapText = !_wrapText),
            icon: _wrapText ? Icons.wrap_text : Icons.text_fields,
            tooltip: _wrapText
                ? 'Disable text wrapping'
                : 'Enable text wrapping',
          ),
          CompactIconButton(
            icon: Icons.backspace,
            onPressed: widget.onClear,
            tooltip: 'Clear output',
          ),
        ],
      ),

      // Inset as every section's content, so the output lines up with
      // the text in the sections around it
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: AppSize.terminalMaxHeight),
        child: SelectionArea(
          child: SingleChildScrollView(
            child: _wrapText
                ? _buildText()
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: _buildText(),
                  ),
          ),
        ),
      ),
    );
  }

  /// The output in monospace so columns line up, one paragraph per block;
  /// long lines wrap only when the panel gives it a bounded width.
  Widget _buildText() {
    final style = AppTextStyle.code.copyWith(
      color: Theme.of(context).colorScheme.onSurface,
    );
    final linkStyle = AppTextStyle.link(context);
    final paragraphs = {
      for (final block in _blocks)
        block.key:
            _paragraphs[block.key] ??
            // Console output reads left to right whatever the locale
            Text.rich(
              _spansOf(block.lines, linkStyle),
              key: block.key,
              style: style,
              textAlign: TextAlign.left,
              textDirection: TextDirection.ltr,
            ),
    };
    _paragraphs = paragraphs;
    return SelectionContainer(
      delegate: _selection,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [...paragraphs.values],
      ),
    );
  }

  /// [lines] with each file reference as an underlined link.
  TextSpan _spansOf(List<String> lines, TextStyle linkStyle) {
    final spans = <TextSpan>[];
    final plain = StringBuffer();
    void flush() {
      if (plain.isEmpty) return;
      spans.add(TextSpan(text: plain.toString()));
      plain.clear();
    }

    for (final (index, line) in lines.indexed) {
      if (index > 0) plain.writeln();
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

  /// Splits the current text into [_blocks] and finds its links, scanning
  /// only the lines not seen before; the recognizers of places still
  /// linked to are kept, the others disposed.
  void _update() {
    final lines = widget.text.split('\n');
    // The newline ending the last line starts no line of its own
    if (lines.last.isEmpty) lines.removeLast();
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
    _blocks = _blocksOf(lines);
  }

  /// [lines] in blocks, each ending after a line whose hash
  /// [AppMetric.outputBlockLines] divides, or once it holds
  /// [AppMetric.outputBlockMaxLines]: the ends follow the lines, so
  /// appending lines or dropping the oldest leaves the blocks between
  /// as they were.
  static List<({ValueKey<(String, int)> key, List<String> lines})> _blocksOf(
    List<String> lines,
  ) {
    final blocks = <({ValueKey<(String, int)> key, List<String> lines})>[];
    final seen = <String, int>{};
    var start = 0;
    for (var end = 1; end <= lines.length; end++) {
      final last = lines[end - 1];
      if (end < lines.length &&
          last.hashCode % AppMetric.outputBlockLines != 0 &&
          end - start < AppMetric.outputBlockMaxLines) {
        continue;
      }
      final block = lines.sublist(start, end);
      final text = block.join('\n');
      final copies = seen.update(text, (n) => n + 1, ifAbsent: () => 0);
      blocks.add((key: ValueKey((text, copies)), lines: block));
      start = end;
    }
    return blocks;
  }

  /// A recognizer opening [location].
  TapGestureRecognizer _recognizerOpening(FileLocation location) =>
      TapGestureRecognizer()
        ..onTap = () => openFileAtLine(
          ref,
          location.path,
          location.line,
          column: location.column,
        );

  /// The place [location] opens, the same for every reference to it.
  static (String, int, int) _target(FileLocation location) =>
      (location.path, location.line, location.column);
}
