import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the Run & Debug tab shows, one at a time; each value's
/// `name` is how the choice is saved.
enum RunView implements SubTabView {
  /// The platform picked, what it needs, and its builds and runs.
  launch('Launch', Icons.rocket_launch_outlined),

  /// The app debugged: its stack, variables, watch expressions and
  /// breakpoints.
  debug('Debug', Icons.bug_report_outlined);

  const RunView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
