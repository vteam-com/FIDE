import 'package:material_ui/material_ui.dart';

/// One pane of `SplitPanes`, [id] keeping its height and fold apart from
/// its neighbors' as panes come and go.
@immutable
class SplitPane {
  /// Creates the pane [id] showing [child] as it is: the sections in it
  /// stay boxes, and the pane can't fold.
  const SplitPane(this.id, this.child) : isSection = false;

  /// Creates the pane [id] that the `SectionPanel` [child] heads: its
  /// header is the pane's, its content fills the pane, and collapsing it
  /// folds the pane to its header, giving its room to the other panes.
  const SplitPane.section(this.id, this.child) : isSection = true;

  /// The pane's content.
  final Widget child;

  /// Names the pane within its split.
  final String id;

  /// Whether [child] is a `SectionPanel` heading the pane.
  final bool isSection;
}
