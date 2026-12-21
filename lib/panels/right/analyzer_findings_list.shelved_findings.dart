part of 'analyzer_findings_list.dart';

/// The findings of a section of an [AnalyzerFindingsList] no change is
/// offered for, folded under one row named [label], closed until opened,
/// as nothing in them waits on the user; [cards] built only while open.
class _ShelvedFindings extends StatefulWidget {
  /// Creates the row named [label] folding [cards].
  const _ShelvedFindings({required this.label, required this.cards});

  /// The findings' cards.
  final List<Widget> Function() cards;

  /// The row's name, telling how many findings it folds.
  final String label;

  @override
  State<_ShelvedFindings> createState() => _ShelvedFindingsState();
}

class _ShelvedFindingsState extends State<_ShelvedFindings> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) => TreeBranch.toggled(
    name: widget.label,
    isCode: false,
    isExpanded: _isOpen,
    onToggle: () => setState(() => _isOpen = !_isOpen),
    children: widget.cards,
  );
}
