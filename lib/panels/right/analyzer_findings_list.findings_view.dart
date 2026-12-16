part of 'analyzer_findings_list.dart';

/// The rows of an [AnalyzerFindingsList], each a section of the panel,
/// built as they scroll into view; once a file is asked for through
/// [analyzerRevealPathProvider] ([revealed]), its first card, row
/// [revealRow], is scrolled into view, and the request is dropped.
class _FindingsView extends ConsumerStatefulWidget {
  /// Creates the view of [rows], revealing row [revealRow] for the file
  /// [revealed].
  const _FindingsView({
    required this.rows,
    required this.revealed,
    required this.revealRow,
  });

  /// The file asked to be revealed, by absolute path; null when none is.
  final String? revealed;

  /// The row of the first card in [revealed]; null when none is.
  final int? revealRow;

  /// The builders of the rows, top to bottom.
  final List<WidgetBuilder> rows;

  @override
  ConsumerState<_FindingsView> createState() => _FindingsViewState();
}

class _FindingsViewState extends ConsumerState<_FindingsView> {
  /// Scrolls the rows, to jump near a row not built yet.
  final ScrollController _controller = ScrollController();

  /// Marks the row revealed last, kept across builds, so the card it
  /// wraps keeps its state.
  final GlobalKey _revealKey = GlobalKey();

  /// The row revealed last; null before any is.
  int? _revealRow;

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_FindingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revealed != oldWidget.revealed) _reveal();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final revealRow = _revealRow;
    return PanelScrollView.builder(
      controller: _controller,
      sections: [
        for (final (index, row) in widget.rows.indexed)
          [
            index == revealRow
                ? (context) =>
                      KeyedSubtree(key: _revealKey, child: row(context))
                : row,
          ],
      ],
    );
  }

  /// Scrolls the first card in the file asked for into view once laid
  /// out, then drops the request, unless another came meanwhile.
  void _reveal() {
    final revealed = widget.revealed;
    if (revealed == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_ /* timeStamp */) {
      if (mounted && ref.read(analyzerRevealPathProvider) == revealed) {
        ref.read(analyzerRevealPathProvider.notifier).set(null);
      }
    });
    final row = widget.revealRow;
    if (row == null) return;
    _revealRow = row;
    revealLazyRow(
      key: _revealKey,
      controller: _controller,
      indexOf: () => row,
      rowCount: () => widget.rows.length,
      isMounted: () => mounted,
    );
  }
}
