import 'package:material_ui/material_ui.dart';

/// One of the views a side panel shows in turn, each a sub tab of its
/// `SubTabBar` named by its [label] after its [icon].
abstract interface class SubTabView {
  /// The view's name, as its sub tab's label.
  String get label;

  /// The view's sub tab's icon.
  IconData get icon;
}
