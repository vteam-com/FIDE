import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the Test tab shows, one at a time.
enum TestView implements SubTabView {
  /// The test runs and their output.
  tests('Tests', Icons.play_circle_outline),

  /// The coverage of the last full run, and the path to complete it.
  coverage('Coverage', Icons.track_changes);

  const TestView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
